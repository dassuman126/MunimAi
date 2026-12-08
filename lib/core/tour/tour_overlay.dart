import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/finance_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/munim_logo.dart';
import 'tour_controller.dart';
import 'tour_finger_pointer.dart';

class TourOverlayHost extends ConsumerStatefulWidget {
  const TourOverlayHost({
    super.key,
    required this.child,
    required this.router,
  });

  final Widget child;
  final GoRouter router;

  @override
  ConsumerState<TourOverlayHost> createState() => _TourOverlayHostState();
}

class _TourOverlayHostState extends ConsumerState<TourOverlayHost> {
  Rect? _targetRect;
  int _lastRevision = -1;

  void _measureTarget(LiveTourStep step) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Wait briefly for route/tab animations and list layout
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (!mounted) return;
      final ctx = step.targetKey?.currentContext;
      if (ctx != null && ctx.mounted) {
        try {
          await Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 240),
            alignment: 0.35,
          );
        } catch (_) {}
      }
      if (!mounted) return;
      final updatedCtx = step.targetKey?.currentContext;
      final renderObj = updatedCtx?.findRenderObject();
      if (renderObj is RenderBox && renderObj.hasSize && renderObj.attached) {
        final topLeft = renderObj.localToGlobal(Offset.zero);
        final rect = topLeft & renderObj.size;
        setState(() {
          _targetRect = rect.inflate(6);
        });
      } else {
        setState(() => _targetRect = null);
      }
    });
  }

  void _showChecklistSheet(BuildContext context, int currentIdx) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.9,
        builder: (_, ctrl) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
              child: Row(
                children: [
                  const MunimLogo(size: 26),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Tour Checklist (Every Page & Button)',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                controller: ctrl,
                itemCount: munimLiveTourSteps.length,
                itemBuilder: (_, i) {
                  final s = munimLiveTourSteps[i];
                  final done = i < currentIdx;
                  final active = i == currentIdx;
                  return ListTile(
                    leading: CircleAvatar(
                      radius: 14,
                      backgroundColor: active
                          ? AppColors.primary
                          : (done
                              ? AppColors.income.withValues(alpha: 0.18)
                              : Colors.grey.withValues(alpha: 0.15)),
                      child: done
                          ? const Icon(Icons.check, size: 16, color: AppColors.income)
                          : Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : null,
                              ),
                            ),
                    ),
                    title: Text(
                      s.title,
                      style: TextStyle(
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                    subtitle: Text(s.pageLabel, style: const TextStyle(fontSize: 11.5)),
                    trailing: active
                        ? const Icon(Icons.my_location, size: 18, color: AppColors.primary)
                        : const Icon(Icons.chevron_right, size: 18),
                    onTap: () {
                      Navigator.pop(ctx);
                      ref.read(tourProvider.notifier).goToStep(i);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tour = ref.watch(tourProvider);
    final practiceCount = ref.watch(financeProvider.select((f) => f.tourPracticeCount));

    if (tour.isActive && tour.revision != _lastRevision) {
      _lastRevision = tour.revision;
      _measureTarget(tour.currentStep);
    } else if (!tour.isActive && _lastRevision != -1) {
      _lastRevision = -1;
      _targetRect = null;
    }

    return Stack(
      children: [
        widget.child,
        if (tour.isActive)
          _TourScrimAndCard(
            tour: tour,
            targetRect: _targetRect,
            practiceCount: practiceCount,
            onNext: () => ref.read(tourProvider.notifier).next(),
            onBack: () => ref.read(tourProvider.notifier).back(),
            onSkip: () => ref.read(tourProvider.notifier).finish(completed: false),
            onFinish: () async {
              await ref.read(tourProvider.notifier).finish(completed: true);
              if (context.mounted && practiceCount > 0) {
                final clear = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Tour Complete!'),
                    content: Text(
                      'You created $practiceCount practice entry(s) during the tour. Remove them so your real ledger stays clean?',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Keep Them'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Delete Practice Entries'),
                      ),
                    ],
                  ),
                );
                if (clear == true) {
                  await ref.read(financeProvider.notifier).deleteTourPracticeEntries();
                }
              }
            },
            onOpenChecklist: () => _showChecklistSheet(context, tour.stepIndex),
          ),
      ],
    );
  }
}

class _TourScrimAndCard extends StatelessWidget {
  const _TourScrimAndCard({
    required this.tour,
    required this.targetRect,
    required this.practiceCount,
    required this.onNext,
    required this.onBack,
    required this.onSkip,
    required this.onFinish,
    required this.onOpenChecklist,
  });

  final TourState tour;
  final Rect? targetRect;
  final int practiceCount;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final VoidCallback onSkip;
  final VoidCallback onFinish;
  final VoidCallback onOpenChecklist;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final padding = MediaQuery.of(context).padding;
    final step = tour.currentStep;
    final total = munimLiveTourSteps.length;
    final isLast = tour.stepIndex >= total - 1;
    final scrimColor = const Color(0xFF071A1F).withValues(alpha: 0.72);

    // Clamp spotlight inside screen bounds
    final rect = targetRect != null
        ? Rect.fromLTRB(
            targetRect!.left.clamp(0.0, screen.width),
            targetRect!.top.clamp(0.0, screen.height),
            targetRect!.right.clamp(0.0, screen.width),
            targetRect!.bottom.clamp(0.0, screen.height),
          )
        : null;

    // Decide whether coach card goes below or above the spotlight
    final bool targetInTopHalf = rect == null || rect.center.dy < screen.height * 0.48;
    final double cardTop = targetInTopHalf
        ? ((rect?.bottom ?? screen.height * 0.32) + 56).clamp(
            padding.top + 16,
            screen.height - 255 - padding.bottom,
          )
        : (padding.top + 14);

    // Finger direction and coordinates pointing straight at the target center
    final FingerDirection fingerDir =
        targetInTopHalf ? FingerDirection.up : FingerDirection.down;
    final double fingerLeft = rect != null
        ? (rect.center.dx - 39).clamp(12.0, screen.width - 90)
        : (screen.width / 2 - 39);
    final double fingerTop = rect != null
        ? (targetInTopHalf
            ? (rect.bottom - 10).clamp(0.0, screen.height - 84)
            : (rect.top - 68).clamp(padding.top, screen.height - 84))
        : (cardTop - 68);

    return Positioned.fill(
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // 4-rect scrim lets taps inside `rect` pass right through to the real button!
            if (rect == null)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: Container(color: scrimColor),
                ),
              )
            else ...[
              // Top scrim
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: rect.top,
                child: Container(color: scrimColor),
              ),
              // Bottom scrim
              Positioned(
                left: 0,
                right: 0,
                top: rect.bottom,
                bottom: 0,
                child: Container(color: scrimColor),
              ),
              // Left scrim
              Positioned(
                left: 0,
                top: rect.top,
                width: rect.left,
                height: rect.height,
                child: Container(color: scrimColor),
              ),
              // Right scrim
              Positioned(
                left: rect.right,
                right: 0,
                top: rect.top,
                height: rect.height,
                child: Container(color: scrimColor),
              ),
              // Glowing spotlight border
              Positioned(
                left: rect.left,
                top: rect.top,
                width: rect.width,
                height: rect.height,
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFF5B73B),
                        width: 2.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.45),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],

            // Animated pointing finger image
            Positioned(
              left: fingerLeft,
              top: fingerTop,
              child: TourFingerPointer(direction: fingerDir, size: 54),
            ),

            // Coach Card
            Positioned(
              left: 16,
              right: 16,
              top: cardTop,
              child: Card(
                elevation: 10,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                  side: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const MunimLogo(size: 24),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              step.pageLabel.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: onOpenChecklist,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Step ${tour.stepIndex + 1} of $total',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (tour.stepIndex + 1) / total,
                          minHeight: 4,
                          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        step.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        step.description,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.38,
                          color: Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        step.actionHint,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          TextButton(
                            onPressed: onSkip,
                            child: const Text('Skip'),
                          ),
                          IconButton(
                            tooltip: 'Checklist',
                            icon: const Icon(Icons.checklist_rounded, size: 20),
                            onPressed: onOpenChecklist,
                          ),
                          const Spacer(),
                          if (tour.stepIndex > 0)
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(64, 40),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              onPressed: onBack,
                              child: const Text('Back'),
                            ),
                          if (tour.stepIndex > 0) const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(88, 40),
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                            ),
                            onPressed: isLast ? onFinish : onNext,
                            child: Text(isLast ? 'Finish' : 'Next'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
