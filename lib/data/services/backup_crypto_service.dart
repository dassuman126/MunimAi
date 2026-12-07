import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';

/// Client-side AES-256-GCM + PBKDF2-HMAC-SHA256 backup encryption.
/// Keys and passphrases never leave the user's device.
class BackupCryptoService {
  BackupCryptoService._();
  static final BackupCryptoService instance = BackupCryptoService._();

  static const String formatTag = 'munim_aes256_gcm_v1';
  static const int defaultIterations = 100000;

  final _aesGcm = AesGcm.with256bits();
  final _random = Random.secure();

  List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => _random.nextInt(256));

  Future<SecretKey> _deriveKey(
    String passphrase,
    List<int> salt,
    int iterations,
  ) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: iterations,
      bits: 256,
    );
    return pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(passphrase)),
      nonce: salt,
    );
  }

  Future<Map<String, dynamic>> encryptPayload(
    Map<String, dynamic> payload,
    String passphrase,
  ) async {
    if (passphrase.trim().length < 4) {
      throw Exception('Backup passphrase must be at least 4 characters.');
    }
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final key = await _deriveKey(passphrase, salt, defaultIterations);
    final plainBytes = utf8.encode(jsonEncode(payload));

    final box = await _aesGcm.encrypt(
      plainBytes,
      secretKey: key,
      nonce: nonce,
    );

    return {
      'format': formatTag,
      'kdf': 'pbkdf2_sha256',
      'iterations': defaultIterations,
      'created_at': DateTime.now().toIso8601String(),
      'salt_b64': base64Encode(salt),
      'nonce_b64': base64Encode(box.nonce),
      'cipher_b64': base64Encode(box.cipherText),
      'mac_b64': base64Encode(box.mac.bytes),
    };
  }

  bool isEncryptedEnvelope(Map<String, dynamic> json) =>
      json['format'] == formatTag;

  Future<Map<String, dynamic>> decryptPayload(
    Map<String, dynamic> envelope,
    String? passphrase,
  ) async {
    if (!isEncryptedEnvelope(envelope)) {
      return envelope;
    }
    if (passphrase == null || passphrase.isEmpty) {
      throw Exception('Passphrase is required to decrypt this backup.');
    }
    final salt = base64Decode(envelope['salt_b64'] as String);
    final nonce = base64Decode(envelope['nonce_b64'] as String);
    final cipherText = base64Decode(envelope['cipher_b64'] as String);
    final macBytes = base64Decode(envelope['mac_b64'] as String);
    final iterations =
        (envelope['iterations'] as num?)?.toInt() ?? defaultIterations;

    final key = await _deriveKey(passphrase, salt, iterations);
    final box = SecretBox(cipherText, nonce: nonce, mac: Mac(macBytes));

    try {
      final clearBytes = await _aesGcm.decrypt(box, secretKey: key);
      return jsonDecode(utf8.decode(clearBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Incorrect passphrase or corrupted encrypted backup.');
    }
  }
}
