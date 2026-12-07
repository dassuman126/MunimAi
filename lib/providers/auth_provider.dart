import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../data/db/app_database.dart';
import '../data/services/google_drive_backup_service.dart';
import '../data/services/notification_service.dart';
import '../data/services/supabase_service.dart';
import '../domain/models/finance_models.dart';
import 'settings_provider.dart';

class AuthState {
  final bool isLoading;
  final UserProfile? user;
  final List<AdminNotificationItem> notifications;
  final DateTime? lastDriveBackupAt;
  final String? error;

  const AuthState({
    this.isLoading = true,
    this.user,
    this.notifications = const [],
    this.lastDriveBackupAt,
    this.error,
  });

  bool get isAuthenticated => user != null;
  bool get isBlocked => user?.isBlocked ?? false;
  int get unreadNotifications => notifications.where((n) => !n.isRead).length;

  AuthState copyWith({
    bool? isLoading,
    UserProfile? user,
    bool clearUser = false,
    List<AdminNotificationItem>? notifications,
    DateTime? lastDriveBackupAt,
    String? error,
    bool clearError = false,
  }) =>
      AuthState(
        isLoading: isLoading ?? this.isLoading,
        user: clearUser ? null : (user ?? this.user),
        notifications: notifications ?? this.notifications,
        lastDriveBackupAt: lastDriveBackupAt ?? this.lastDriveBackupAt,
        error: clearError ? null : (error ?? this.error),
      );
}

class AuthNotifier extends StateNotifier<AuthState> {
  final Ref _ref;
  final _storage = const FlutterSecureStorage();
  final _uuid = const Uuid();

  AuthNotifier(this._ref) : super(const AuthState()) {
    init();
  }

  Future<void> init() async {
    await SupabaseService.instance.loadConfig();
    final prefs = await SharedPreferences.getInstance();
    final savedUserJson = prefs.getString('current_user_profile');
    final savedBackupStr = prefs.getString('last_drive_backup_at');
    final cachedNotifs = await AppDatabase.instance.getNotifications();

    UserProfile? profile;
    if (savedUserJson != null) {
      try {
        profile = UserProfile.fromJson(
          jsonDecode(savedUserJson) as Map<String, dynamic>,
        );
      } catch (_) {}
    }

    state = state.copyWith(
      isLoading: false,
      user: profile,
      notifications: cachedNotifs,
      lastDriveBackupAt: savedBackupStr != null
          ? DateTime.tryParse(savedBackupStr)
          : null,
    );

    if (profile != null) {
      await syncWithBackend();
    }
  }

  Future<void> _persistCurrentUser(UserProfile? user) async {
    final prefs = await SharedPreferences.getInstance();
    if (user == null) {
      await prefs.remove('current_user_profile');
    } else {
      await prefs.setString('current_user_profile', jsonEncode(user.toJson()));
    }
  }

  Future<bool> register({
    required String fullName,
    required String username,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final cleanUser = username.trim().toLowerCase();
      final cleanEmail = email.trim().toLowerCase();
      UserProfile? profile;

      if (SupabaseService.instance.isConfigured) {
        profile = await SupabaseService.instance.signUp(
          email: cleanEmail,
          password: password,
          username: cleanUser,
          fullName: fullName.trim(),
        );
      }

      profile ??= UserProfile(
        id: 'usr_${_uuid.v4()}',
        username: cleanUser,
        email: cleanEmail,
        fullName: fullName.trim(),
        authProvider: 'password',
        plan: _ref.read(settingsProvider).tier,
        createdAt: DateTime.now(),
      );

      // Save local credential record so offline/demo login works seamlessly
      await _saveLocalCredential(
        username: cleanUser,
        email: cleanEmail,
        password: password,
        profile: profile,
      );

      await _persistCurrentUser(profile);
      state = state.copyWith(isLoading: false, user: profile);
      await syncWithBackend();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> loginWithCredentials({
    required String identifier,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final key = identifier.trim().toLowerCase();
      UserProfile? profile;

      if (SupabaseService.instance.isConfigured) {
        final localHint = !key.contains('@')
            ? (await _verifyLocalCredential(key, password))?.email
            : null;
        profile = await SupabaseService.instance.signInWithPassword(
          identifier: key,
          password: password,
          resolvedEmail: localHint,
        );
      } else {
        profile = await _verifyLocalCredential(key, password);
        if (profile == null) {
          throw Exception(
            'Invalid username/email or password. Please register first.',
          );
        }
      }

      if (profile == null) {
        throw Exception('Login failed');
      }

      await _persistCurrentUser(profile);
      state = state.copyWith(isLoading: false, user: profile);
      await _applyProfileToSettings(profile);
      await syncWithBackend();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> loginWithGoogle({String? manualGmailFallback}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      String email;
      String fullName;
      String? idToken;

      if (manualGmailFallback != null && manualGmailFallback.trim().isNotEmpty) {
        email = manualGmailFallback.trim().toLowerCase();
        fullName = email.split('@').first;
      } else {
        final session =
            await GoogleDriveBackupService.instance.signInWithGoogle();
        email = session.email.toLowerCase();
        fullName = session.displayName;
        idToken = session.idToken;
      }

      UserProfile? profile;
      if (SupabaseService.instance.isConfigured) {
        profile = await SupabaseService.instance.signInWithGoogle(
          email: email,
          fullName: fullName,
          idToken: idToken,
        );
      }

      profile ??= UserProfile(
        id: 'gmail_${email.hashCode.abs()}',
        username: email.split('@').first,
        email: email,
        fullName: fullName,
        authProvider: 'gmail',
        plan: _ref.read(settingsProvider).tier,
        createdAt: DateTime.now(),
      );

      await _persistCurrentUser(profile);
      state = state.copyWith(isLoading: false, user: profile);
      await _applyProfileToSettings(profile);
      await syncWithBackend();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<void> continueAsGuestDemo() async {
    final profile = UserProfile(
      id: 'demo_user',
      username: 'demo_user',
      email: 'demo@munimai.app',
      fullName: 'Demo User',
      authProvider: 'local',
      plan: _ref.read(settingsProvider).tier,
      createdAt: DateTime.now(),
    );
    await _persistCurrentUser(profile);
    state = state.copyWith(isLoading: false, user: profile, clearError: true);
  }

  Future<void> logout() async {
    await SupabaseService.instance.signOut();
    try {
      await GoogleDriveBackupService.instance.signOutGoogle();
    } catch (_) {}
    await _persistCurrentUser(null);
    state = state.copyWith(clearUser: true, clearError: true);
  }

  Future<void> syncWithBackend() async {
    final user = state.user;
    if (user == null) return;

    if (!SupabaseService.instance.isConfigured) {
      final cached = await AppDatabase.instance.getNotifications();
      state = state.copyWith(notifications: cached);
      return;
    }

    try {
      final remote = await SupabaseService.instance.fetchProfile(user.id) ??
          await SupabaseService.instance.fetchProfileByEmail(user.email);
      if (remote != null) {
        await _persistCurrentUser(remote);
        state = state.copyWith(user: remote);
        await _applyProfileToSettings(remote);
      } else {
        await SupabaseService.instance.upsertProfile(user);
      }

      final limit = await SupabaseService.instance.fetchFreeDailyLimit();
      if (limit != null) {
        await _ref.read(settingsProvider.notifier).setFreeDailyLimit(limit);
      }

      final modules = await SupabaseService.instance.fetchEnabledModules();
      if (modules.isNotEmpty) {
        _ref.read(settingsProvider.notifier).setEnabledModules(modules);
      }

      final remoteNotifs =
          await SupabaseService.instance.fetchNotifications(state.user);
      if (remoteNotifs.isNotEmpty) {
        final existingIds = state.notifications.map((n) => n.id).toSet();
        await AppDatabase.instance.upsertNotifications(remoteNotifs);
        final merged = await AppDatabase.instance.getNotifications();
        state = state.copyWith(notifications: merged);

        for (final n in remoteNotifs) {
          if (!existingIds.contains(n.id)) {
            await NotificationService.instance.showAdminNotification(
              id: n.id.hashCode,
              title: n.title,
              body: n.body,
            );
          }
        }
      }
    } catch (_) {}
  }

  Future<void> syncPlanChange(SubscriptionTier tier) async {
    final u = state.user;
    if (u == null) return;
    final updated = UserProfile(
      id: u.id,
      username: u.username,
      email: u.email,
      fullName: u.fullName,
      authProvider: u.authProvider,
      plan: tier,
      isBlocked: u.isBlocked,
      blockReason: u.blockReason,
      aiChatsToday: u.aiChatsToday,
      aiEngine: _ref.read(settingsProvider).aiProvider.name,
      createdAt: u.createdAt,
    );
    await _persistCurrentUser(updated);
    state = state.copyWith(user: updated);
    await SupabaseService.instance.upsertProfile(updated);
  }

  Future<void> markAllNotificationsRead() async {
    await AppDatabase.instance.markAllNotificationsRead();
    final updated = await AppDatabase.instance.getNotifications();
    state = state.copyWith(notifications: updated);
  }

  Future<void> recordDriveBackupTime(DateTime dt) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_drive_backup_at', dt.toIso8601String());
    state = state.copyWith(lastDriveBackupAt: dt);
  }

  Future<void> _applyProfileToSettings(UserProfile p) async {
    final currentTier = _ref.read(settingsProvider).tier;
    if (currentTier != p.plan) {
      await _ref.read(settingsProvider.notifier).setTier(p.plan);
    }
  }

  Future<void> _saveLocalCredential({
    required String username,
    required String email,
    required String password,
    required UserProfile profile,
  }) async {
    final raw = await _storage.read(key: 'local_users_map');
    final Map<String, dynamic> map =
        raw != null ? (jsonDecode(raw) as Map<String, dynamic>) : {};
    final entry = {
      'password': password,
      'profile': profile.toJson(),
    };
    map[username] = entry;
    map[email] = entry;
    await _storage.write(key: 'local_users_map', value: jsonEncode(map));
  }

  Future<UserProfile?> _verifyLocalCredential(
    String identifier,
    String password,
  ) async {
    final raw = await _storage.read(key: 'local_users_map');
    if (raw == null) return null;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final entry = map[identifier] as Map<String, dynamic>?;
    if (entry == null) return null;
    if (entry['password'] != password) return null;
    return UserProfile.fromJson(entry['profile'] as Map<String, dynamic>);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(ref),
);
