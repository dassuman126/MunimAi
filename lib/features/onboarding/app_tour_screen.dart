import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tour/tour_controller.dart';
import '../../core/tour/tour_finger_pointer.dart';
import '../../core/widgets/munim_logo.dart';
import '../../providers/auth_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

class AppTourScreen extends ConsumerStatefulWidget {
  const AppTourScreen({super.key});

  @override
  ConsumerState<AppTourScreen> createState() => _AppTourScreenState();
}

class _AppTourScreenState extends ConsumerState<AppTourScreen> {
  Future<void> _launchLiveTour({int fromStep = 0}) async {
    final settings = ref.read(settingsProvider);
    final auth = ref.read(authProvider);

    if (!settings.onboardingDone) {
      await ref.read(financeProvider.notifier).seedDemoData();
      await ref.read(settingsProvider.notifier).completeOnboarding();
    }
    if (!auth.isAuthenticated) {
      await ref.read(authProvider.notifier).continueAsGuestDemo();
    }

    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
    await ref.read(tourProvider.notifier).start(fromStep: fromStep);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final finance = ref.watch(financeProvider);
    final fColors = Theme.of(context).extension<FinanceColors>();
    final muted = fColors?.muted ??
        Theme.of(context).textTheme.bodySmall?.color ??
        Colors.grey;
    final total = munimLiveTourSteps.length;
    final savedIdx = settings.tourStepIndex.clamp(0, total - 1);

    return Scaffold(
      appBar: AppBar(
        title: const MunimBrandTitle(title: 'MunimAI App Tour'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // Hero card with logo + animated pointing finger preview
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.aiGradient,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const MunimLogo(size: 52),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Interactive Finger-Guided Tour',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Walks through every page & button live with an animated finger pointer.',
                            style: TextStyle(color: Colors.white70, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    const SizedBox(
                      width: 56,
                      height: 56,
                      child: TourFingerPointer(
                        direction: FingerDirection.left,
                        size: 38,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primary,
                        ),
                        onPressed: () => _launchLiveTour(
                          fromStep: settings.tourCompleted ? 0 : savedIdx,
                        ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          settings.tourCompleted
                              ? 'Replay Full Tour ($total Steps)'
                              : (savedIdx > 0
                                  ? 'Resume Tour (Step ${savedIdx + 1}/$total)'
                                  : 'Start Live Guided Tour'),
                        ),
                      ),
                    ),
                  ],
                ),
                if (savedIdx > 0 && !settings.tourCompleted) ...[
                  const SizedBox(height: 6),
                  Center(
                    child: TextButton(
                      onPressed: () => _launchLiveTour(fromStep: 0),
                      child: const Text(
                        'Restart from Step 1',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (finance.tourPracticeCount > 0) ...[
            const SizedBox(height: 12),
            Card(
              color: AppColors.expense.withValues(alpha: 0.08),
              child: ListTile(
                leading: const Icon(Icons.cleaning_services_outlined, color: AppColors.expense),
                title: Text(
                  '${finance.tourPracticeCount} Practice Entry(s) Found',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text('Tagged source = tour. Safe to delete without touching your real ledger.'),
                trailing: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.expense,
                    minimumSize: const Size(84, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () async {
                    final removed = await ref
                        .read(financeProvider.notifier)
                        .deleteTourPracticeEntries();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Deleted $removed practice entry(s).')),
                      );
                    }
                  },
                  child: const Text('Delete'),
                ),
              ),
            ),
          ],

          const SizedBox(height: 18),
          Text(
            'Highlights: Personal, Family & Business Spaces',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Tap any step below to jump straight to that page and highlight its controls.',
            style: TextStyle(fontSize: 12.5, color: muted),
          ),
          const SizedBox(height: 10),

          for (var i = 0; i < munimLiveTourSteps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  onTap: () => _launchLiveTour(fromStep: i),
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundColor: (settings.tourCompleted || i < savedIdx)
                        ? AppColors.income.withValues(alpha: 0.16)
                        : AppColors.primary.withValues(alpha: 0.12),
                    child: (settings.tourCompleted || i < savedIdx)
                        ? const Icon(Icons.check, size: 17, color: AppColors.income)
                        : Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                  ),
                  title: Text(
                    munimLiveTourSteps[i].title,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(
                    '${munimLiveTourSteps[i].pageLabel} · ${munimLiveTourSteps[i].description}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  trailing: const Icon(Icons.touch_app_outlined, color: AppColors.primary, size: 20),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
