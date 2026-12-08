import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/munim_logo.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';
import 'app_tour_screen.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _controller = PageController();
  int _page = 0;
  bool _loadSampleData = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_loadSampleData) {
      await ref.read(financeProvider.notifier).seedDemoData();
    }
    await ref.read(settingsProvider.notifier).completeOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final financeColors = Theme.of(context).extension<FinanceColors>()!;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const MunimLogo(size: 36),
                      const SizedBox(width: 10),
                      Text(
                        'MunimAI',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AppTourScreen()),
                        ),
                        child: const Text('App Tour'),
                      ),
                      TextButton(
                        onPressed: _finish,
                        child: const Text('Skip'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _Slide(
                    icon: Icons.account_balance_wallet_rounded,
                    color: AppColors.primary,
                    useLogo: true,
                    title: 'Your Offline-First Expense Ledger',
                    subtitle:
                        'Track cash, bank, UPI, and credit cards in seconds. Parse bank SMS alerts or attach receipts — your data stays privately on your device.',
                  ),
                  _Slide(
                    icon: Icons.auto_awesome_rounded,
                    color: AppColors.secondary,
                    title: 'Meet MunimAI, Your AI Accountant',
                    subtitle:
                        'Get real-time budget alerts, 50/30/20 salary plans, subscription leak checks, and ask questions grounded in your own numbers. Use Free mode or plug in your own API key.',
                  ),
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          decoration: BoxDecoration(
                            gradient: AppColors.aiGradient,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: const Icon(Icons.tune_rounded, color: Colors.white, size: 42),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Personalise MunimAI',
                          style: Theme.of(context).textTheme.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Choose your language and starting workspace.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: financeColors.muted,
                              ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        Wrap(
                          spacing: 10,
                          children: [
                            ChoiceChip(
                              label: const Text('English'),
                              selected: settings.localeCode == 'en',
                              onSelected: (_) =>
                                  ref.read(settingsProvider.notifier).setLocale('en'),
                            ),
                            ChoiceChip(
                              label: const Text('हिन्दी'),
                              selected: settings.localeCode == 'hi',
                              onSelected: (_) =>
                                  ref.read(settingsProvider.notifier).setLocale('hi'),
                            ),
                            ChoiceChip(
                              label: const Text('বাংলা'),
                              selected: settings.localeCode == 'bn',
                              onSelected: (_) =>
                                  ref.read(settingsProvider.notifier).setLocale('bn'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Card(
                          child: SwitchListTile(
                            value: _loadSampleData,
                            onChanged: (v) => setState(() => _loadSampleData = v),
                            title: const Text(
                              'Load sample ledger data',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: const Text(
                              'Pre-fills sample transactions, budgets & goals so you can explore charts right away.',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      3,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _page == i ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _page == i
                              ? AppColors.primary
                              : AppColors.primary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      if (_page < 2) {
                        _controller.nextPage(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                        );
                      } else {
                        _finish();
                      }
                    },
                    child: Text(_page < 2 ? 'Continue' : 'Start Using MunimAI'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool useLogo;

  const _Slide({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.useLogo = false,
  });

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).extension<FinanceColors>()!.muted;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (useLogo)
            const MunimLogo(size: 108)
          else
            Container(
              width: 108,
              height: 108,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(32),
              ),
              child: Icon(icon, size: 52, color: color),
            ),
          const SizedBox(height: 32),
          Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: muted,
                  height: 1.5,
                ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
