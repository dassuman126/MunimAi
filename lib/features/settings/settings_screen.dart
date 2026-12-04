import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/services/export_report_service.dart';
import '../../data/services/google_drive_backup_service.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/security_service.dart';
import '../../data/services/supabase_service.dart';
import '../../domain/models/finance_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/finance_provider.dart';
import '../../providers/settings_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const Map<AiProviderType, List<String>> _modelsByProvider = {
    AiProviderType.free: ['munim-ondevice-v1'],
    AiProviderType.gemini: ['gemini-2.5-flash', 'gemini-2.5-pro', 'gemini-2.0-flash'],
    AiProviderType.claude: ['claude-3-5-haiku-latest', 'claude-sonnet-4-20250514'],
    AiProviderType.openai: ['gpt-4o-mini', 'gpt-4o'],
    AiProviderType.openrouter: [
      'google/gemini-2.0-flash-exp:free',
      'meta-llama/llama-3.3-70b-instruct:free',
    ],
  };

  Future<void> _configureApiKeyDialog(AiProviderType provider) async {
    final existing = await SecurityService.instance.getApiKey(provider);
    if (!mounted) return;
    final ctrl = TextEditingController(text: existing ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${provider.name.toUpperCase()} API Key'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Stored encrypted on your device using FlutterSecureStorage. Never shared anywhere else.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'API Key',
                hintText: 'Paste key...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save Encrypted')),
        ],
      ),
    );

    if (saved == true) {
      await SecurityService.instance.saveApiKey(provider, ctrl.text);
      if (ctrl.text.trim().isNotEmpty) {
        final defaultModel = _modelsByProvider[provider]!.first;
        await ref.read(settingsProvider.notifier).setAiProvider(provider, defaultModel);
        await ref.read(settingsProvider.notifier).setTier(SubscriptionTier.proByok);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${provider.name.toUpperCase()} key saved securely.')),
        );
      }
    }
  }

  Future<void> _setupPinDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set 4-Digit App PIN'),
        content: TextField(
          controller: ctrl,
          maxLength: 4,
          keyboardType: TextInputType.number,
          obscureText: true,
          decoration: const InputDecoration(hintText: 'e.g. 1234'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Enable Lock')),
        ],
      ),
    );

    if (ok == true && ctrl.text.trim().length == 4) {
      await SecurityService.instance.savePin(ctrl.text.trim());
      final canBio = await SecurityService.instance.canUseBiometrics();
      await ref.read(settingsProvider.notifier).setAppLock(true, biometric: canBio);
    }
  }

  Future<bool> _ensureProOrPrompt(String featureName) async {
    if (ref.read(settingsProvider).isPro) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Pro Feature: $featureName'),
        content: Text(
          '$featureName is included in MunimAI Pro. Activate Pro demo or choose a Pro tier below.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Activate Pro Demo'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(settingsProvider.notifier).setTier(SubscriptionTier.proHosted);
      await ref.read(authProvider.notifier).syncPlanChange(SubscriptionTier.proHosted);
      return true;
    }
    return false;
  }

  Future<void> _backupToGoogleDrive() async {
    if (!await _ensureProOrPrompt('Google Drive Cloud Backup')) return;
    try {
      final info = await GoogleDriveBackupService.instance.backupToGoogleDrive();
      await ref.read(authProvider.notifier).recordDriveBackupTime(info.modifiedTime);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backed up to Google Drive (${(info.sizeBytes / 1024).toStringAsFixed(1)} KB)!',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Google Drive backup unavailable without Google OAuth client ID ($e). Use Local JSON Backup below to save/share to Drive/Gmail.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _restoreFromGoogleDrive() async {
    if (!await _ensureProOrPrompt('Google Drive Restore')) return;
    try {
      final count = await GoogleDriveBackupService.instance.restoreFromGoogleDrive();
      await ref.read(financeProvider.notifier).refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restored $count records from Google Drive!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    }
  }

  Future<void> _supportTicketDialog() async {
    final subjectCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Contact Support'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: subjectCtrl,
              decoration: const InputDecoration(labelText: 'Subject'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: msgCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Describe your issue'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit')),
        ],
      ),
    );

    if (ok == true && subjectCtrl.text.trim().isNotEmpty && msgCtrl.text.trim().isNotEmpty) {
      final user = ref.read(authProvider).user;
      try {
        await SupabaseService.instance.submitSupportTicket(
          userId: user?.id ?? 'guest',
          email: user?.email ?? 'guest@munimai.app',
          subject: subjectCtrl.text.trim(),
          message: msgCtrl.text.trim(),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Support ticket sent to Admin Console!')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
          );
        }
      }
    }
  }

  Future<void> _supabaseConfigDialog() async {
    final urlCtrl = TextEditingController(text: SupabaseService.instance.currentUrl);
    final keyCtrl = TextEditingController(text: SupabaseService.instance.currentAnonKey);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supabase Admin Sync Config'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Only profile, subscription & notification metadata syncs here. Transaction data never leaves your device.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: urlCtrl,
              decoration: const InputDecoration(
                labelText: 'Supabase Project URL',
                hintText: 'https://xxxx.supabase.co',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: keyCtrl,
              decoration: const InputDecoration(labelText: 'Supabase Anon Key'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      await SupabaseService.instance.saveConfig(urlCtrl.text, keyCtrl.text);
      await ref.read(authProvider.notifier).syncWithBackend();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Supabase config saved & synced.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final finance = ref.watch(financeProvider);
    final auth = ref.watch(authProvider);
    final strings = ref.watch(stringsProvider);

    final models = _modelsByProvider[settings.aiProvider] ?? ['munim-ondevice-v1'];
    final currentModel = models.contains(settings.aiModel) ? settings.aiModel : models.first;

    return Scaffold(
      appBar: AppBar(title: Text(strings.settings)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          // User Account Card
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                child: Text(
                  auth.user?.initials ?? 'M',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary),
                ),
              ),
              title: Text(
                auth.user?.fullName ?? 'Not signed in',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                auth.user != null
                    ? '@${auth.user!.username} • ${auth.user!.email}${auth.isBlocked ? ' • BLOCKED' : ''}'
                    : 'Sign in with Gmail or Username/Password',
              ),
              trailing: auth.user != null
                  ? TextButton(
                      onPressed: () => ref.read(authProvider.notifier).logout(),
                      child: const Text('Sign Out'),
                    )
                  : ElevatedButton(
                      style: ElevatedButton.styleFrom(minimumSize: const Size(84, 38)),
                      onPressed: () => context.push('/auth'),
                      child: const Text('Sign In'),
                    ),
            ),
          ),
          const SizedBox(height: 14),
          // Plan & Tier card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.aiGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      settings.tier == SubscriptionTier.free
                          ? 'MunimAI Free (₹0)'
                          : settings.tier == SubscriptionTier.proByok
                              ? 'MunimAI Pro • BYO Key'
                              : 'MunimAI Pro Hosted (₹30/mo)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Icon(Icons.workspace_premium, color: Colors.white),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  settings.tier == SubscriptionTier.free
                      ? '10 AI messages/day • Unlimited offline ledger, budgets, charts & CSV export.'
                      : 'Unlimited AI chat, long-term goal memory, PDF reports & multi-provider models.',
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Free (₹0)'),
                      selected: settings.tier == SubscriptionTier.free,
                      onSelected: (_) async {
                        await ref.read(settingsProvider.notifier).setTier(SubscriptionTier.free);
                        await ref.read(authProvider.notifier).syncPlanChange(SubscriptionTier.free);
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Pro BYO Key'),
                      selected: settings.tier == SubscriptionTier.proByok,
                      onSelected: (_) async {
                        await ref.read(settingsProvider.notifier).setTier(SubscriptionTier.proByok);
                        await ref.read(authProvider.notifier).syncPlanChange(SubscriptionTier.proByok);
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Pro Hosted ₹30/mo'),
                      selected: settings.tier == SubscriptionTier.proHosted,
                      onSelected: (_) async {
                        await ref.read(settingsProvider.notifier).setTier(SubscriptionTier.proHosted);
                        await ref.read(authProvider.notifier).syncPlanChange(SubscriptionTier.proHosted);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // AI Provider & Keys
          Text('AI Accountant Engine', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  DropdownButtonFormField<AiProviderType>(
                    initialValue: settings.aiProvider,
                    decoration: const InputDecoration(labelText: 'AI Provider'),
                    items: AiProviderType.values.map((p) {
                      final label = switch (p) {
                        AiProviderType.free => 'Free On-Device Accountant',
                        AiProviderType.gemini => 'Google Gemini (BYOK)',
                        AiProviderType.claude => 'Anthropic Claude (BYOK)',
                        AiProviderType.openai => 'OpenAI ChatGPT (BYOK)',
                        AiProviderType.openrouter => 'OpenRouter (BYOK)',
                      };
                      return DropdownMenuItem(value: p, child: Text(label));
                    }).toList(),
                    onChanged: (p) {
                      if (p != null) {
                        ref
                            .read(settingsProvider.notifier)
                            .setAiProvider(p, _modelsByProvider[p]!.first);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: currentModel,
                    decoration: const InputDecoration(labelText: 'Model'),
                    items: models
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (m) {
                      if (m != null) {
                        ref
                            .read(settingsProvider.notifier)
                            .setAiProvider(settings.aiProvider, m);
                      }
                    },
                  ),
                  if (settings.aiProvider != AiProviderType.free) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => _configureApiKeyDialog(settings.aiProvider),
                      icon: const Icon(Icons.vpn_key_outlined),
                      label: Text('Set / Update ${settings.aiProvider.name.toUpperCase()} Key'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Appearance & Language
          Text('Appearance & Language', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Theme', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('System')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (s) =>
                        ref.read(settingsProvider.notifier).setThemeMode(s.first),
                  ),
                  const SizedBox(height: 14),
                  const Text('Language', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Security & Notifications
          Text('Security & Smart Alerts', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('App Lock (PIN / Biometric)'),
                  subtitle: const Text('Require PIN or fingerprint on launch'),
                  value: settings.appLockEnabled,
                  onChanged: (v) async {
                    if (v) {
                      await _setupPinDialog();
                    } else {
                      await SecurityService.instance.clearPin();
                      await ref.read(settingsProvider.notifier).setAppLock(false);
                    }
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Budget 80% / 100% Alerts'),
                  value: settings.budgetAlertsEnabled,
                  onChanged: (v) async {
                    if (v) await NotificationService.instance.requestPermissions();
                    await ref.read(settingsProvider.notifier).setNotifications(budgetAlerts: v);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Daily Spend & Bill Reminders'),
                  value: settings.dailyNudgeEnabled,
                  onChanged: (v) async {
                    if (v) await NotificationService.instance.requestPermissions();
                    await ref.read(settingsProvider.notifier).setNotifications(dailyNudge: v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Backup & Reports
          Text('Pro Cloud Backup, Reports & Support', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud_upload_outlined, color: AppColors.primary),
                  title: const Text('Pro: Backup Ledger to Gmail / Google Drive'),
                  subtitle: Text(
                    auth.lastDriveBackupAt != null
                        ? 'Last backed up: ${Formatters.fullDate(auth.lastDriveBackupAt!)}'
                        : 'Stores private ledger backup only in your own Google Drive',
                  ),
                  onTap: _backupToGoogleDrive,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cloud_download_outlined, color: AppColors.secondary),
                  title: const Text('Pro: Restore from Google Drive'),
                  onTap: _restoreFromGoogleDrive,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.save_alt_outlined),
                  title: const Text('Save / Share Local JSON Backup'),
                  onTap: () => GoogleDriveBackupService.instance.exportLocalJsonBackup(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_page_outlined),
                  title: const Text('Restore from JSON Backup File'),
                  onTap: () async {
                    final count = await GoogleDriveBackupService.instance.importLocalJsonBackup();
                    if (count != null) {
                      await ref.read(financeProvider.notifier).refresh();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Restored $count records from JSON backup!')),
                        );
                      }
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.table_view_outlined, color: AppColors.primary),
                  title: const Text('Import Bank Statement (Excel / CSV)'),
                  subtitle: const Text('Supports all Indian Nationalized Banks'),
                  onTap: () => context.push('/bank-import'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined, color: AppColors.secondary),
                  title: const Text('Export AI Monthly PDF Report'),
                  onTap: () => ExportReportService.generateAndPreviewMonthlyPdf(
                    summary: finance.buildSummary(),
                    monthTransactions: finance.monthTransactions,
                    categoryMap: finance.categoryMap,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.download_outlined, color: AppColors.primary),
                  title: const Text('Export Ledger Backup (CSV)'),
                  onTap: () => ExportReportService.exportCsvAndShare(
                    transactions: finance.transactions,
                    categoryMap: finance.categoryMap,
                    accountMap: finance.accountMap,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.support_agent_outlined, color: AppColors.secondary),
                  title: const Text('Contact Support'),
                  onTap: _supportTicketDialog,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cloud_sync_outlined),
                  title: const Text('Supabase Backend Connection'),
                  subtitle: Text(
                    SupabaseService.instance.isConfigured
                        ? 'Connected: ${SupabaseService.instance.currentUrl}'
                        : 'Demo / Offline mode (tap to link Supabase)',
                  ),
                  onTap: _supabaseConfigDialog,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.auto_fix_high_outlined),
                  title: const Text('Load Sample Data'),
                  onTap: () async {
                    await ref.read(financeProvider.notifier).seedDemoData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Sample ledger data loaded.')),
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_forever_outlined, color: AppColors.expense),
                  title: const Text('Clear All Transactions & Data',
                      style: TextStyle(color: AppColors.expense)),
                  onTap: () async {
                    await ref.read(financeProvider.notifier).resetAllData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Ledger cleared.')),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
