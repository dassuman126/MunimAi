import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );
    try {
      await _plugin.initialize(settings);
      _initialized = true;
    } catch (_) {
      // Safe fallback on unsupported test environments
    }
  }

  Future<void> requestPermissions() async {
    await init();
    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
    } catch (_) {}
  }

  Future<void> showBudgetAlert({
    required String categoryName,
    required int percentUsed,
  }) async {
    await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'munim_budget_alerts',
        'Budget & Bill Alerts',
        channelDescription: 'Smart alerts when budgets hit 80% or 100%',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    final title = percentUsed >= 100
        ? 'Budget Exceeded: $categoryName'
        : 'Budget Nudge: $categoryName at $percentUsed%';
    final body = percentUsed >= 100
        ? 'MunimAI noticed you crossed 100% of your $categoryName budget this month.'
        : 'You have used $percentUsed% of your $categoryName monthly budget.';

    try {
      await _plugin.show(categoryName.hashCode & 0x7fffffff, title, body, details);
    } catch (_) {}
  }

  Future<void> showSmartNudge({required String title, required String body}) async {
    await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'munim_smart_nudges',
        'MunimAI Financial Nudges',
        channelDescription: 'Daily tips, bill reminders, and weekly summaries',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
      iOS: DarwinNotificationDetails(),
    );
    try {
      await _plugin.show(title.hashCode & 0x7fffffff, title, body, details);
    } catch (_) {}
  }

  Future<void> showAdminNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    await init();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'munim_admin_broadcasts',
        'MunimAI Announcements',
        channelDescription: 'Important updates and messages from MunimAI',
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    try {
      await _plugin.show(id & 0x7fffffff, title, body, details);
    } catch (_) {}
  }
}
