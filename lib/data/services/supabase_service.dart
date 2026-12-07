import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/finance_models.dart';

/// Privacy-first Supabase REST/Auth client.
/// IMPORTANT: Never transmits or stores user transactions, balances, budgets, or goals.
/// Only stores user profile metadata, subscription tier, block status, AI usage count,
/// admin notifications, and support tickets.
class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  static const _envUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ukruituaknhckawmengx.supabase.co',
  );
  static const _envAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVrcnVpdHVha25oY2thd21lbmd4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYyMDE3NzEsImV4cCI6MjExMTc3Nzc3MX0.z0atRkYjHk7X10Q4wVltkNAgPqVJvQYtI3kVpPj9SaQ',
  );

  String _url = _envUrl;
  String _anonKey = _envAnonKey;
  String? _accessToken;

  bool get isConfigured => _url.trim().isNotEmpty && _anonKey.trim().isNotEmpty;
  String get currentUrl => _url;
  String get currentAnonKey => _anonKey;

  Future<void> loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('supabase_url') ?? '';
    final savedKey = prefs.getString('supabase_anon_key') ?? '';
    if (savedUrl.isNotEmpty) _url = savedUrl;
    if (savedKey.isNotEmpty) _anonKey = savedKey;
    _accessToken = prefs.getString('supabase_access_token');
  }

  Future<void> saveConfig(String url, String anonKey) async {
    _url = url.trim().replaceAll(RegExp(r'/+$'), '');
    _anonKey = anonKey.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('supabase_url', _url);
    await prefs.setString('supabase_anon_key', _anonKey);
  }

  Map<String, String> get _headers => {
        'apikey': _anonKey,
        'Authorization': 'Bearer ${_accessToken ?? _anonKey}',
        'Content-Type': 'application/json',
      };

  Future<UserProfile?> signUp({
    required String email,
    required String password,
    required String username,
    required String fullName,
  }) async {
    if (!isConfigured) return null;
    final res = await http
        .post(
          Uri.parse('$_url/auth/v1/signup'),
          headers: {'apikey': _anonKey, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email,
            'password': password,
            'data': {'username': username, 'full_name': fullName},
          }),
        )
        .timeout(const Duration(seconds: 20));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(_extractError(res.body, 'Registration failed'));
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    _accessToken = data['access_token'] as String?;
    if (_accessToken != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('supabase_access_token', _accessToken!);
    }

    final userObj = (data['user'] as Map<String, dynamic>?) ?? data;
    final uid = userObj['id'] as String? ?? 'usr_${DateTime.now().millisecondsSinceEpoch}';
    final profile = UserProfile(
      id: uid,
      username: username,
      email: email,
      fullName: fullName,
      authProvider: 'password',
      createdAt: DateTime.now(),
    );
    await upsertProfile(profile);
    return profile;
  }

  Future<UserProfile?> signInWithPassword({
    required String identifier,
    required String password,
    String? resolvedEmail,
  }) async {
    if (!isConfigured) return null;

    final email = (resolvedEmail ?? identifier).trim().toLowerCase();
    if (!email.contains('@')) {
      throw Exception(
        'Please sign in with your registered Email address on a new device.',
      );
    }

    final res = await http
        .post(
          Uri.parse('$_url/auth/v1/token?grant_type=password'),
          headers: {'apikey': _anonKey, 'Content-Type': 'application/json'},
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(const Duration(seconds: 20));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(_extractError(res.body, 'Invalid login credentials'));
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    _accessToken = data['access_token'] as String?;
    if (_accessToken != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('supabase_access_token', _accessToken!);
    }

    final userObj = data['user'] as Map<String, dynamic>;
    final uid = userObj['id'] as String;
    final fetched = await fetchProfile(uid);
    if (fetched != null) return fetched;

    final meta = (userObj['user_metadata'] as Map<String, dynamic>?) ?? {};
    final profile = UserProfile(
      id: uid,
      username: (meta['username'] as String?) ?? email.split('@').first,
      email: email,
      fullName: (meta['full_name'] as String?) ?? email.split('@').first,
      authProvider: 'password',
      createdAt: DateTime.now(),
    );
    await upsertProfile(profile);
    return profile;
  }

  Future<UserProfile?> signInWithGoogle({
    required String email,
    required String fullName,
    String? idToken,
  }) async {
    if (!isConfigured) return null;

    String uid = 'gmail_${email.hashCode.abs()}';
    if (idToken != null && idToken.isNotEmpty) {
      try {
        final res = await http
            .post(
              Uri.parse('$_url/auth/v1/token?grant_type=id_token'),
              headers: {'apikey': _anonKey, 'Content-Type': 'application/json'},
              body: jsonEncode({'provider': 'google', 'id_token': idToken}),
            )
            .timeout(const Duration(seconds: 15));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          _accessToken = data['access_token'] as String?;
          uid = (data['user']?['id'] as String?) ?? uid;
          if (_accessToken != null) {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('supabase_access_token', _accessToken!);
          }
        }
      } catch (_) {
        // Fallback to profile sync by email if Supabase Google OAuth provider isn't enabled yet
      }
    }

    final existingByEmail = await fetchProfileByEmail(email);
    if (existingByEmail != null) return existingByEmail;

    final profile = UserProfile(
      id: uid,
      username: email.split('@').first,
      email: email,
      fullName: fullName.isEmpty ? email.split('@').first : fullName,
      authProvider: 'gmail',
      createdAt: DateTime.now(),
    );
    await upsertProfile(profile);
    return profile;
  }

  Future<void> upsertProfile(UserProfile profile) async {
    if (!isConfigured) return;
    await http
        .post(
          Uri.parse('$_url/rest/v1/user_profiles?on_conflict=id'),
          headers: {
            ..._headers,
            'Prefer': 'resolution=merge-duplicates',
          },
          body: jsonEncode({
            ...profile.toJson(),
            'last_active_at': DateTime.now().toIso8601String(),
          }),
        )
        .timeout(const Duration(seconds: 15));
  }

  Future<UserProfile?> fetchProfile(String userId) async {
    if (!isConfigured) return null;
    final res = await http
        .get(
          Uri.parse('$_url/rest/v1/user_profiles?id=eq.${Uri.encodeComponent(userId)}&select=*'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final list = jsonDecode(res.body) as List<dynamic>;
      if (list.isNotEmpty) {
        return UserProfile.fromJson(list.first as Map<String, dynamic>);
      }
    }
    return null;
  }

  Future<UserProfile?> fetchProfileByEmail(String email) async {
    if (!isConfigured) return null;
    final res = await http
        .get(
          Uri.parse('$_url/rest/v1/user_profiles?email=eq.${Uri.encodeComponent(email)}&select=*'),
          headers: _headers,
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final list = jsonDecode(res.body) as List<dynamic>;
      if (list.isNotEmpty) {
        return UserProfile.fromJson(list.first as Map<String, dynamic>);
      }
    }
    return null;
  }

  Future<void> reportAiUsage({
    required String userId,
    required int aiChatsToday,
    required String aiEngine,
  }) async {
    if (!isConfigured) return;
    try {
      await http
          .patch(
            Uri.parse('$_url/rest/v1/user_profiles?id=eq.${Uri.encodeComponent(userId)}'),
            headers: _headers,
            body: jsonEncode({
              'ai_chats_today': aiChatsToday,
              'ai_engine': aiEngine,
              'last_active_at': DateTime.now().toIso8601String(),
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  Future<List<AdminNotificationItem>> fetchNotifications(UserProfile? user) async {
    if (!isConfigured) return [];
    try {
      final res = await http
          .get(
            Uri.parse('$_url/rest/v1/admin_notifications?order=created_at.desc&limit=40'),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 15));
      if (res.statusCode < 200 || res.statusCode >= 300) return [];
      final list = jsonDecode(res.body) as List<dynamic>;
      final items = list
          .map((e) => AdminNotificationItem.fromMap(e as Map<String, dynamic>))
          .where((n) {
        if (n.targetAudience == 'all') return true;
        if (user == null) return false;
        if (n.targetAudience == 'free') return user.plan == SubscriptionTier.free;
        if (n.targetAudience == 'pro') return user.plan != SubscriptionTier.free;
        if (n.targetAudience == 'user') {
          return n.targetUserId == user.id || n.targetUserId == user.email;
        }
        return true;
      }).toList();
      return items;
    } catch (_) {
      return [];
    }
  }

  Future<int?> fetchFreeDailyLimit() async {
    if (!isConfigured) return null;
    try {
      final res = await http
          .get(
            Uri.parse("$_url/rest/v1/app_config?key=eq.free_daily_limit&select=value"),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final list = jsonDecode(res.body) as List<dynamic>;
        if (list.isNotEmpty) {
          return int.tryParse(list.first['value'].toString());
        }
      }
    } catch (_) {}
    return null;
  }

  /// Fetches ONLY non-secret public module toggle flags from app_config.
  Future<Map<String, bool>> fetchEnabledModules() async {
    if (!isConfigured) return const {};
    try {
      final res = await http
          .get(
            Uri.parse("$_url/rest/v1/app_config?key=eq.enabled_modules_json&select=value"),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final list = jsonDecode(res.body) as List<dynamic>;
        if (list.isNotEmpty) {
          final parsed = jsonDecode(list.first['value'].toString()) as Map<String, dynamic>;
          return parsed.map((k, v) => MapEntry(k, v == true));
        }
      }
    } catch (_) {}
    return const {};
  }

  Future<void> submitSupportTicket({
    required String userId,
    required String email,
    required String subject,
    required String message,
  }) async {
    if (!isConfigured) {
      throw Exception('Connect Supabase in Settings to send support tickets.');
    }
    final res = await http
        .post(
          Uri.parse('$_url/rest/v1/support_tickets'),
          headers: _headers,
          body: jsonEncode({
            'user_id': userId,
            'email': email,
            'subject': subject,
            'message': message,
            'status': 'open',
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(_extractError(res.body, 'Failed to submit support ticket'));
    }
  }

  Future<String> callHostedAiProxy({
    required String prompt,
    required String summaryContext,
    String endpointBase = 'https://munim-admin.vercel.app',
  }) async {
    if (_accessToken == null || _accessToken!.isEmpty) {
      throw Exception('Sign in with your Supabase account to use Hosted AI.');
    }
    final res = await http
        .post(
          Uri.parse('$endpointBase/api/ai/chat'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $_accessToken',
          },
          body: jsonEncode({
            'prompt': prompt,
            'summaryContext': summaryContext,
          }),
        )
        .timeout(const Duration(seconds: 30));

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return (data['reply'] as String?) ?? 'No response.';
    }
    throw Exception(data['error']?.toString() ?? 'Hosted AI error');
  }

  Future<void> signOut() async {
    _accessToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('supabase_access_token');
  }

  String _extractError(String body, String fallback) {
    try {
      final map = jsonDecode(body) as Map<String, dynamic>;
      return (map['error_description'] ?? map['msg'] ?? map['message'] ?? fallback)
          .toString();
    } catch (_) {
      return fallback;
    }
  }
}
