import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_logo.dart';
import '../../providers/auth_provider.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final fColors = Theme.of(context).extension<FinanceColors>()!;

    return Scaffold(
      appBar: AppBar(
        title: const MunimBrandTitle(title: 'Notifications'),
        actions: [
          IconButton(
            tooltip: 'Sync',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(authProvider.notifier).syncWithBackend(),
          ),
          if (auth.notifications.isNotEmpty)
            TextButton(
              onPressed: () =>
                  ref.read(authProvider.notifier).markAllNotificationsRead(),
              child: const Text('Mark read'),
            ),
        ],
      ),
      body: auth.notifications.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.notifications_none_rounded, size: 54, color: fColors.muted),
                    const SizedBox(height: 12),
                    Text(
                      'No announcements yet',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Admin broadcasts and subscription updates will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: fColors.muted),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: auth.notifications.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (ctx, i) {
                final n = auth.notifications[i];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: (n.isRead ? fColors.muted : AppColors.primary)
                          .withValues(alpha: 0.14),
                      child: Icon(
                        Icons.campaign_outlined,
                        color: n.isRead ? fColors.muted : AppColors.primary,
                      ),
                    ),
                    title: Text(
                      n.title,
                      style: TextStyle(
                        fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 4),
                        Text(n.body),
                        const SizedBox(height: 6),
                        Text(
                          Formatters.fullDate(n.createdAt),
                          style: TextStyle(fontSize: 11, color: fColors.muted),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
