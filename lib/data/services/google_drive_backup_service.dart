import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../db/app_database.dart';
import 'backup_crypto_service.dart';

class GoogleUserSession {
  final String email;
  final String displayName;
  final String? idToken;
  final GoogleSignInAccount account;

  const GoogleUserSession({
    required this.email,
    required this.displayName,
    required this.idToken,
    required this.account,
  });
}

class DriveBackupInfo {
  final String fileId;
  final String name;
  final DateTime modifiedTime;
  final int sizeBytes;

  const DriveBackupInfo({
    required this.fileId,
    required this.name,
    required this.modifiedTime,
    required this.sizeBytes,
  });
}

/// Handles Gmail / Google Sign-In and Pro AES-256 encrypted Google Drive (AppData) backup & restore.
class GoogleDriveBackupService {
  GoogleDriveBackupService._();
  static final GoogleDriveBackupService instance = GoogleDriveBackupService._();

  static const String _backupFileName = 'munim_ai_backup_enc.json';
  static const List<String> _driveScopes = [
    'email',
    'profile',
    'https://www.googleapis.com/auth/drive.appdata',
  ];

  bool _initialized = false;
  GoogleSignInAccount? _currentAccount;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    const serverClientId = String.fromEnvironment(
      'GOOGLE_WEB_CLIENT_ID',
      defaultValue: '',
    );
    await GoogleSignIn.instance.initialize(
      serverClientId: serverClientId.isEmpty ? null : serverClientId,
    );
    _initialized = true;
  }

  Future<GoogleUserSession> signInWithGoogle() async {
    await _ensureInitialized();
    final account = await GoogleSignIn.instance.authenticate(
      scopeHint: _driveScopes,
    );
    _currentAccount = account;
    return GoogleUserSession(
      email: account.email,
      displayName: account.displayName ?? account.email.split('@').first,
      idToken: account.authentication.idToken,
      account: account,
    );
  }

  Future<void> signOutGoogle() async {
    await _ensureInitialized();
    _currentAccount = null;
    await GoogleSignIn.instance.signOut();
  }

  Future<Map<String, String>> _getDriveAuthHeaders() async {
    await _ensureInitialized();
    var account = _currentAccount;
    if (account == null) {
      account = await GoogleSignIn.instance.attemptLightweightAuthentication();
      account ??= await GoogleSignIn.instance.authenticate(
        scopeHint: _driveScopes,
      );
      _currentAccount = account;
    }

    final authHeaders = await account.authorizationClient.authorizationHeaders(
      _driveScopes,
      promptIfNecessary: true,
    );
    if (authHeaders == null || !authHeaders.containsKey('Authorization')) {
      throw Exception('Google Drive permission was not granted.');
    }
    return authHeaders;
  }

  Future<DriveBackupInfo?> findLatestDriveBackup() async {
    final headers = await _getDriveAuthHeaders();
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'spaces': 'appDataFolder',
      'q': "(name = '$_backupFileName' or name = 'munim_ai_backup.json') and trashed = false",
      'fields': 'files(id, name, modifiedTime, size)',
      'orderBy': 'modifiedTime desc',
      'pageSize': '1',
    });

    final res = await http.get(uri, headers: headers).timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Google Drive lookup failed (${res.statusCode})');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final files = data['files'] as List<dynamic>? ?? [];
    if (files.isEmpty) return null;
    final f = files.first as Map<String, dynamic>;
    return DriveBackupInfo(
      fileId: f['id'] as String,
      name: f['name'] as String? ?? _backupFileName,
      modifiedTime: DateTime.tryParse(f['modifiedTime'] as String? ?? '') ??
          DateTime.now(),
      sizeBytes: int.tryParse(f['size']?.toString() ?? '0') ?? 0,
    );
  }

  Future<DriveBackupInfo> backupToGoogleDrive({
    required String passphrase,
  }) async {
    final headers = await _getDriveAuthHeaders();
    final rawPayload = await AppDatabase.instance.exportBackupPayload();
    final encrypted = await BackupCryptoService.instance.encryptPayload(
      rawPayload,
      passphrase,
    );
    final jsonBytes = utf8.encode(jsonEncode(encrypted));
    final existing = await findLatestDriveBackup();

    const boundary = 'munim_ai_drive_boundary_v1';
    final metaMap = existing == null
        ? {'name': _backupFileName, 'parents': ['appDataFolder']}
        : {'name': _backupFileName};

    final bodyBuilder = BytesBuilder()
      ..add(utf8.encode('--$boundary\r\n'))
      ..add(utf8.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'))
      ..add(utf8.encode(jsonEncode(metaMap)))
      ..add(utf8.encode('\r\n--$boundary\r\n'))
      ..add(utf8.encode('Content-Type: application/json\r\n\r\n'))
      ..add(jsonBytes)
      ..add(utf8.encode('\r\n--$boundary--\r\n'));

    final uri = existing == null
        ? Uri.parse(
            'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,name,modifiedTime,size',
          )
        : Uri.parse(
            'https://www.googleapis.com/upload/drive/v3/files/${existing.fileId}?uploadType=multipart&fields=id,name,modifiedTime,size',
          );

    final reqHeaders = {
      ...headers,
      'Content-Type': 'multipart/related; boundary=$boundary',
    };

    final res = existing == null
        ? await http
            .post(uri, headers: reqHeaders, body: bodyBuilder.takeBytes())
            .timeout(const Duration(seconds: 30))
        : await http
            .patch(uri, headers: reqHeaders, body: bodyBuilder.takeBytes())
            .timeout(const Duration(seconds: 30));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Google Drive upload failed (${res.statusCode}): ${res.body}');
    }
    final f = jsonDecode(res.body) as Map<String, dynamic>;
    return DriveBackupInfo(
      fileId: f['id'] as String,
      name: f['name'] as String? ?? _backupFileName,
      modifiedTime: DateTime.tryParse(f['modifiedTime'] as String? ?? '') ??
          DateTime.now(),
      sizeBytes: int.tryParse(f['size']?.toString() ?? '${jsonBytes.length}') ??
          jsonBytes.length,
    );
  }

  Future<int> restoreFromGoogleDrive({
    required Future<String?> Function() promptPassphrase,
  }) async {
    final headers = await _getDriveAuthHeaders();
    final info = await findLatestDriveBackup();
    if (info == null) {
      throw Exception('No MunimAI backup found in your Google Drive.');
    }

    final uri = Uri.parse(
      'https://www.googleapis.com/drive/v3/files/${info.fileId}?alt=media',
    );
    final res = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Google Drive download failed (${res.statusCode})');
    }
    final rawJson = jsonDecode(res.body) as Map<String, dynamic>;
    final pass = BackupCryptoService.instance.isEncryptedEnvelope(rawJson)
        ? await promptPassphrase()
        : null;
    if (BackupCryptoService.instance.isEncryptedEnvelope(rawJson) &&
        (pass == null || pass.isEmpty)) {
      throw Exception('Restore cancelled: passphrase required.');
    }
    final payload = await BackupCryptoService.instance.decryptPayload(
      rawJson,
      pass,
    );
    return AppDatabase.instance.restoreBackupPayload(payload);
  }

  /// Encrypted AES-256 local JSON backup to device share sheet
  Future<File> exportEncryptedBackup({required String passphrase}) async {
    final payload = await AppDatabase.instance.exportBackupPayload();
    final encrypted = await BackupCryptoService.instance.encryptPayload(
      payload,
      passphrase,
    );
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/munim_ai_encrypted_${DateTime.now().millisecondsSinceEpoch}.json',
    );
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(encrypted));
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'MunimAI AES-256 Encrypted Ledger Backup',
    );
    return file;
  }

  Future<int?> importBackupFile({
    required Future<String?> Function() promptPassphrase,
  }) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json', 'munimbak'],
    );
    if (result == null || result.files.isEmpty) return null;
    final path = result.files.first.path;
    if (path == null) return null;
    final content = await File(path).readAsString();
    final rawJson = jsonDecode(content) as Map<String, dynamic>;
    final pass = BackupCryptoService.instance.isEncryptedEnvelope(rawJson)
        ? await promptPassphrase()
        : null;
    if (BackupCryptoService.instance.isEncryptedEnvelope(rawJson) &&
        (pass == null || pass.isEmpty)) {
      return null;
    }
    final payload = await BackupCryptoService.instance.decryptPayload(
      rawJson,
      pass,
    );
    return AppDatabase.instance.restoreBackupPayload(payload);
  }
}
