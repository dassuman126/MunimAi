import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/theme/app_theme.dart';
import 'core/tour/tour_controller.dart';
import 'core/tour/tour_overlay.dart';
import 'data/services/notification_service.dart';
import 'features/accounts/accounts_screen.dart';
import 'features/analytics/analytics_screen.dart';
import 'features/auth/auth_screen.dart';
import 'features/import/bank_statement_import_screen.dart';
import 'features/notifications/notifications_screen.dart';
import 'features/onboarding/app_tour_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/onboarding/splash_screen.dart';
import 'features/planner/accountant_hub_screen.dart';
import 'features/security/lock_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/tools/wealth_debt_tax_screen.dart';
import 'providers/auth_provider.dart';
import 'providers/settings_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  runApp(const ProviderScope(child: MunimAiApp()));
}

final _routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const _RootGate(),
      ),
      GoRoute(
        path: '/auth',
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: '/accounts',
        builder: (context, state) => const AccountsScreen(),
      ),
      GoRoute(
        path: '/bank-import',
        builder: (context, state) => const BankStatementImportScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/accountant-hub',
        builder: (context, state) => const AccountantHubScreen(),
      ),
      GoRoute(
        path: '/wealth-tax',
        builder: (context, state) => const WealthDebtTaxScreen(),
      ),
      GoRoute(
        path: '/tour',
        builder: (context, state) => const AppTourScreen(),
      ),
      GoRoute(
        path: '/analytics',
        builder: (context, state) => const AnalyticsScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});

class MunimAiApp extends ConsumerWidget {
  const MunimAiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final router = ref.watch(_routerProvider);
    ref.read(tourProvider.notifier).attachNavigation(
          router: router,
          onSwitchTab: (_) {},
        );

    return MaterialApp.router(
      title: 'MunimAI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: settings.themeMode,
      locale: Locale(settings.localeCode),
      supportedLocales: const [
        Locale('en'),
        Locale('hi'),
        Locale('bn'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) => TourOverlayHost(
        router: router,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}

class _RootGate extends ConsumerStatefulWidget {
  const _RootGate();

  @override
  ConsumerState<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends ConsumerState<_RootGate> {
  bool _splashDone = false;

  @override
  Widget build(BuildContext context) {
    if (!_splashDone) {
      return SplashScreen(
        onFinished: () {
          if (mounted) setState(() => _splashDone = true);
        },
      );
    }

    final settings = ref.watch(settingsProvider);
    final auth = ref.watch(authProvider);

    if (!settings.onboardingDone) {
      return const OnboardingScreen();
    }
    if (auth.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!auth.isAuthenticated) {
      return const AuthScreen();
    }
    if (settings.appLockEnabled && !settings.isUnlocked) {
      return const LockScreen();
    }
    if (auth.isBlocked) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.block_rounded, size: 56, color: AppColors.expense),
                const SizedBox(height: 12),
                Text(
                  'Account Temporarily Blocked',
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  auth.user?.blockReason ??
                      'Your subscription or account was blocked by an administrator. Your local ledger remains safe on this device.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () => ref.read(authProvider.notifier).syncWithBackend(),
                  child: const Text('Check Status Again'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => ref.read(authProvider.notifier).logout(),
                  child: const Text('Sign Out / Switch Account'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return const AppShell();
  }
}
