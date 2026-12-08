import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/l10n/app_strings.dart';
import '../domain/models/finance_models.dart';

class SettingsState {
  final ThemeMode themeMode;
  final String localeCode; // en, hi, bn
  final bool onboardingDone;
  final SubscriptionTier tier;
  final AiProviderType aiProvider;
  final String aiModel;
  final bool appLockEnabled;
  final bool biometricEnabled;
  final bool budgetAlertsEnabled;
  final bool dailyNudgeEnabled;
  final int dailyAiCount;
  final String dailyAiDate;
  final int freeDailyLimit;
  final bool aiCloudConsentGiven;
  final String activeLedgerScope; // 'all' | 'personal' | 'family' | 'business'
  final Map<String, bool> enabledModules;
  final bool isUnlocked;
  final bool tourCompleted;
  final int tourStepIndex;

  const SettingsState({
    this.themeMode = ThemeMode.system,
    this.localeCode = 'en',
    this.onboardingDone = false,
    this.tier = SubscriptionTier.free,
    this.aiProvider = AiProviderType.free,
    this.aiModel = 'munim-ondevice-v1',
    this.appLockEnabled = false,
    this.biometricEnabled = false,
    this.budgetAlertsEnabled = true,
    this.dailyNudgeEnabled = true,
    this.dailyAiCount = 0,
    this.dailyAiDate = '',
    this.freeDailyLimit = 10,
    this.aiCloudConsentGiven = false,
    this.activeLedgerScope = 'all',
    this.enabledModules = const {},
    this.isUnlocked = true,
    this.tourCompleted = false,
    this.tourStepIndex = 0,
  });

  bool isModuleEnabled(String key, {bool fallback = true}) =>
      enabledModules[key] ?? fallback;

  bool get isPro => tier != SubscriptionTier.free;
  bool get isProProfessional => tier == SubscriptionTier.proProfessional;

  int get remainingFreeMessages {
    if (isPro) return 9999;
    final today = _todayKey();
    final used = dailyAiDate == today ? dailyAiCount : 0;
    return (freeDailyLimit - used).clamp(0, freeDailyLimit);
  }

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  SettingsState copyWith({
    ThemeMode? themeMode,
    String? localeCode,
    bool? onboardingDone,
    SubscriptionTier? tier,
    AiProviderType? aiProvider,
    String? aiModel,
    bool? appLockEnabled,
    bool? biometricEnabled,
    bool? budgetAlertsEnabled,
    bool? dailyNudgeEnabled,
    int? dailyAiCount,
    String? dailyAiDate,
    int? freeDailyLimit,
    bool? aiCloudConsentGiven,
    String? activeLedgerScope,
    Map<String, bool>? enabledModules,
    bool? isUnlocked,
    bool? tourCompleted,
    int? tourStepIndex,
  }) =>
      SettingsState(
        themeMode: themeMode ?? this.themeMode,
        localeCode: localeCode ?? this.localeCode,
        onboardingDone: onboardingDone ?? this.onboardingDone,
        tier: tier ?? this.tier,
        aiProvider: aiProvider ?? this.aiProvider,
        aiModel: aiModel ?? this.aiModel,
        appLockEnabled: appLockEnabled ?? this.appLockEnabled,
        biometricEnabled: biometricEnabled ?? this.biometricEnabled,
        budgetAlertsEnabled: budgetAlertsEnabled ?? this.budgetAlertsEnabled,
        dailyNudgeEnabled: dailyNudgeEnabled ?? this.dailyNudgeEnabled,
        dailyAiCount: dailyAiCount ?? this.dailyAiCount,
        dailyAiDate: dailyAiDate ?? this.dailyAiDate,
        freeDailyLimit: freeDailyLimit ?? this.freeDailyLimit,
        aiCloudConsentGiven: aiCloudConsentGiven ?? this.aiCloudConsentGiven,
        activeLedgerScope: activeLedgerScope ?? this.activeLedgerScope,
        enabledModules: enabledModules ?? this.enabledModules,
        isUnlocked: isUnlocked ?? this.isUnlocked,
        tourCompleted: tourCompleted ?? this.tourCompleted,
        tourStepIndex: tourStepIndex ?? this.tourStepIndex,
      );
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier() : super(const SettingsState()) {
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final themeIndex = prefs.getInt('theme_mode') ?? 0;
    final locale = prefs.getString('locale') ?? 'en';
    final onboarding = prefs.getBool('onboarding_done') ?? false;
    final tierStr = prefs.getString('tier') ?? 'free';
    final providerStr = prefs.getString('ai_provider') ?? 'free';
    final model = prefs.getString('ai_model') ?? 'gemini-2.5-flash';
    final lock = prefs.getBool('app_lock') ?? false;
    final bio = prefs.getBool('bio_lock') ?? false;
    final budgetAlerts = prefs.getBool('budget_alerts') ?? true;
    final dailyNudge = prefs.getBool('daily_nudge') ?? true;
    final aiCount = prefs.getInt('daily_ai_count') ?? 0;
    final aiDate = prefs.getString('daily_ai_date') ?? '';
    final dailyLimit = prefs.getInt('free_daily_limit') ?? 10;
    final aiConsent = prefs.getBool('ai_cloud_consent') ?? false;
    final scope = prefs.getString('active_ledger_scope') ?? 'all';
    final tourDone = prefs.getBool('tour_completed') ?? false;
    final tourIdx = prefs.getInt('tour_step_index') ?? 0;

    state = SettingsState(
      themeMode: ThemeMode.values[themeIndex.clamp(0, 2)],
      localeCode: locale,
      onboardingDone: onboarding,
      tier: SubscriptionTier.values.firstWhere(
        (e) => e.name == tierStr,
        orElse: () => SubscriptionTier.free,
      ),
      aiProvider: AiProviderType.values.firstWhere(
        (e) => e.name == providerStr,
        orElse: () => AiProviderType.free,
      ),
      aiModel: model,
      appLockEnabled: lock,
      biometricEnabled: bio,
      budgetAlertsEnabled: budgetAlerts,
      dailyNudgeEnabled: dailyNudge,
      dailyAiCount: aiCount,
      dailyAiDate: aiDate,
      freeDailyLimit: dailyLimit,
      aiCloudConsentGiven: aiConsent,
      activeLedgerScope: scope,
      isUnlocked: !lock,
      tourCompleted: tourDone,
      tourStepIndex: tourIdx,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_mode', mode.index);
  }

  Future<void> setLocale(String code) async {
    state = state.copyWith(localeCode: code);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locale', code);
  }

  Future<void> completeOnboarding() async {
    state = state.copyWith(onboardingDone: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_done', true);
  }

  Future<void> setTier(SubscriptionTier tier) async {
    state = state.copyWith(tier: tier);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tier', tier.name);
  }

  Future<void> setAiProvider(AiProviderType provider, String model) async {
    state = state.copyWith(aiProvider: provider, aiModel: model);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('ai_provider', provider.name);
    await prefs.setString('ai_model', model);
  }

  Future<void> setAppLock(bool enabled, {bool? biometric}) async {
    state = state.copyWith(
      appLockEnabled: enabled,
      biometricEnabled: biometric ?? state.biometricEnabled,
      isUnlocked: true,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('app_lock', enabled);
    if (biometric != null) await prefs.setBool('bio_lock', biometric);
  }

  void unlockApp() {
    state = state.copyWith(isUnlocked: true);
  }

  Future<void> setNotifications({bool? budgetAlerts, bool? dailyNudge}) async {
    state = state.copyWith(
      budgetAlertsEnabled: budgetAlerts ?? state.budgetAlertsEnabled,
      dailyNudgeEnabled: dailyNudge ?? state.dailyNudgeEnabled,
    );
    final prefs = await SharedPreferences.getInstance();
    if (budgetAlerts != null) await prefs.setBool('budget_alerts', budgetAlerts);
    if (dailyNudge != null) await prefs.setBool('daily_nudge', dailyNudge);
  }

  Future<void> incrementDailyAiCount() async {
    final today = SettingsState._todayKey();
    final newCount = state.dailyAiDate == today ? state.dailyAiCount + 1 : 1;
    state = state.copyWith(dailyAiCount: newCount, dailyAiDate: today);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('daily_ai_count', newCount);
    await prefs.setString('daily_ai_date', today);
  }

  Future<void> setFreeDailyLimit(int limit) async {
    final clamped = limit.clamp(1, 500);
    state = state.copyWith(freeDailyLimit: clamped);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('free_daily_limit', clamped);
  }

  Future<void> setAiCloudConsent(bool given) async {
    state = state.copyWith(aiCloudConsentGiven: given);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('ai_cloud_consent', given);
  }

  Future<void> setActiveLedgerScope(String scope) async {
    state = state.copyWith(activeLedgerScope: scope);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('active_ledger_scope', scope);
  }

  void setEnabledModules(Map<String, bool> modules) {
    state = state.copyWith(enabledModules: modules);
  }

  Future<void> setTourProgress({int? stepIndex, bool? completed}) async {
    state = state.copyWith(
      tourStepIndex: stepIndex ?? state.tourStepIndex,
      tourCompleted: completed ?? state.tourCompleted,
    );
    final prefs = await SharedPreferences.getInstance();
    if (stepIndex != null) await prefs.setInt('tour_step_index', stepIndex);
    if (completed != null) await prefs.setBool('tour_completed', completed);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>(
  (ref) => SettingsNotifier(),
);

final stringsProvider = Provider<AppStrings>((ref) {
  final locale = ref.watch(settingsProvider.select((s) => s.localeCode));
  return AppStrings(locale);
});
