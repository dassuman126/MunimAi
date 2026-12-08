import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tour/tour_controller.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/munim_logo.dart';
import '../../data/services/ai_provider.dart';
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
    AiProviderType.gemini: [
      'gemini-2.5-flash',
      'gemini-2.0-flash',
      'gemini-2.5-pro',
      'gemini-flash-latest',
    ],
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

    final keyText = ctrl.text;
    ctrl.dispose();
    if (saved == true) {
      await SecurityService.instance.saveApiKey(provider, keyText);
      if (keyText.trim().isNotEmpty) {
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

  Future<void> _testAiConnection() async {
    final settings = ref.read(settingsProvider);
    final apiKey = await SecurityService.instance.getApiKey(settings.aiProvider);
    if (apiKey == null || apiKey.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Please enter your ${settings.aiProvider.name.toUpperCase()} API key first.')),
        );
      }
      return;
    }
    try {
      final provider = AiProviderFactory.create(
        type: settings.aiProvider,
        apiKey: apiKey,
        model: settings.aiModel,
      );
      final summary = ref.read(financeProvider).buildSummary();
      await provider.sendMessage(
        prompt: 'Reply with "OK" in 2 words.',
        summary: summary,
        history: const [],
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ ${provider.displayName} connected successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Connection failed: $e')),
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

    final pinVal = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && pinVal.length == 4) {
      await SecurityService.instance.savePin(pinVal);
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

  void _showProUpgradeSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Compare Plans & Upgrade',
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Free Plan (₹0): Offline ledger, Personal/Family/Business spaces, Budgets, Goals, Monthly Close & 10 free AI messages/day.',
                style: TextStyle(fontSize: 12),
              ),
              const Divider(height: 22),
              const Text(
                'MunimAI Pro (BYOK ₹0 w/ own key · Hosted ₹30/mo or ₹299/yr)',
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary, fontSize: 15),
              ),
              const SizedBox(height: 8),
              for (final p in const [
                'Unlimited Voice AI (English, हिन्दी, বাংলা) & Accountant Chat',
                '30-Day Cash Flow Forecast & Low-Balance Shortfall Alerts',
                'Debt Payoff Planner (Avalanche vs Snowball savings simulator)',
                'Wealth Portfolio Tracker (FD, RD, PPF, EPF, MF, Stocks + XIRR)',
                'Tax Assistant & ITR Stage 1 (Import Form 16, AIS & Form 26AS)',
                'Old vs New Regime Comparator (FY25 Sec 80C & FY26 Sec 123)',
                'AIS Mismatch Flags, Suggested ITR Form & CA/Portal Tax Summary',
                'PDF, Excel & CSV Bank Statement Import (12 Nationalized + Private Banks)',
                'Camera Bill Scanner (ML Kit OCR) & Play-Protect-safe Batch SMS Paste',
                'Family & Multi-Space Ledger + Automated Goal Planner',
                'AES-256-GCM + PBKDF2 Encrypted Google Drive & Local Backups',
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle, size: 16, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(child: Text(p, style: const TextStyle(fontSize: 12.5))),
                    ],
                  ),
                ),
              const Divider(height: 24),
              const Text(
                'MunimAI Pro Professional (₹149/mo) — Everything in Pro + Business',
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.secondary, fontSize: 15),
              ),
              const SizedBox(height: 8),
              for (final p in const [
                'GST & TDS Invoicing, Payment Status (Paid/Unpaid/Overdue) & WhatsApp Reminders',
                'TDS Tracker matched automatically with Form 26AS variance alerts',
                'Advance Tax Estimates (Sec 208 Q1–Q4: Jun/Sep/Dec/Mar) & Push Reminders',
                'One-Tap CA Year-End & ITR Audit Pack (Complete PDF Report)',
                'Business vs Personal Tagging, Income/Expense Book & Profit & Loss',
                'GST Threshold Alert (₹20L/₹40L) & GSTR-1 / GSTR-3B Net Return Summary',
                'Presumptive Tax (Sec 44AD 6%/8% & Sec 44ADA 50%) vs Actual Books Comparison',
                'Claimable Expense Flags & Missing-Receipt Audit Warnings',
                'Asset Register with WDV Depreciation Schedule',
                '30-Day Business Cash Flow Forecast with Pending Receivables',
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.workspace_premium, size: 16, color: AppColors.secondary),
                      const SizedBox(width: 8),
                      Expanded(child: Text(p, style: const TextStyle(fontSize: 12.5))),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        await ref.read(settingsProvider.notifier).setTier(SubscriptionTier.proHosted);
                        await ref.read(authProvider.notifier).syncPlanChange(SubscriptionTier.proHosted);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Upgrade Pro ₹30/mo'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        await ref.read(settingsProvider.notifier).setTier(SubscriptionTier.proProfessional);
                        await ref.read(authProvider.notifier).syncPlanChange(SubscriptionTier.proProfessional);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Pro Business ₹149'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _promptBackupPassphrase({required bool isBackup}) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isBackup ? 'AES-256 Backup Passphrase' : 'Enter Backup Passphrase'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isBackup
                  ? 'Your ledger will be encrypted on-device with AES-256-GCM before leaving this phone.'
                  : 'Enter the passphrase used when creating this encrypted backup.',
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Passphrase (min 4 chars)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continue')),
        ],
      ),
    );
    final pass = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && pass.length >= 4) {
      return pass;
    }
    return null;
  }

  Future<void> _backupToGoogleDrive() async {
    if (!await _ensureProOrPrompt('AES-256 Encrypted Drive Backup')) return;
    final pass = await _promptBackupPassphrase(isBackup: true);
    if (pass == null) return;
    try {
      final info = await GoogleDriveBackupService.instance.backupToGoogleDrive(
        passphrase: pass,
      );
      await ref.read(authProvider.notifier).recordDriveBackupTime(info.modifiedTime);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'AES-256 encrypted backup uploaded to Google Drive (${(info.sizeBytes / 1024).toStringAsFixed(1)} KB)!',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Google Drive backup requires Google OAuth client ID ($e). Use Encrypted Local Backup below.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _restoreFromGoogleDrive() async {
    if (!await _ensureProOrPrompt('Google Drive Restore')) return;
    try {
      final count = await GoogleDriveBackupService.instance.restoreFromGoogleDrive(
        promptPassphrase: () => _promptBackupPassphrase(isBackup: false),
      );
      await ref.read(financeProvider.notifier).refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Decrypted & restored $count records from Google Drive!')),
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

    final subject = subjectCtrl.text.trim();
    final msg = msgCtrl.text.trim();
    subjectCtrl.dispose();
    msgCtrl.dispose();
    if (ok == true && subject.isNotEmpty && msg.isNotEmpty) {
      final user = ref.read(authProvider).user;
      try {
        await SupabaseService.instance.submitSupportTicket(
          userId: user?.id ?? 'guest',
          email: user?.email ?? 'guest@munimai.app',
          subject: subject,
          message: msg,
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
    final url = urlCtrl.text;
    final key = keyCtrl.text;
    urlCtrl.dispose();
    keyCtrl.dispose();
    if (ok == true) {
      await SupabaseService.instance.saveConfig(url, key);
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
      appBar: AppBar(title: MunimBrandTitle(title: strings.settings)),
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
            key: TourKeys.settingsAiCard,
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
                              : settings.tier == SubscriptionTier.proProfessional
                                  ? 'MunimAI Pro Professional (₹149/mo)'
                                  : 'MunimAI Pro Hosted (₹30/mo · ₹299/yr)',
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
                      ? '${settings.freeDailyLimit} AI msgs/day • Unlimited offline ledger, budgets, charts & CSV export.'
                      : 'Unlimited AI, AES-256 Drive backup, Forecast, Debt/Tax prep & PDF import.',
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
                    ChoiceChip(
                      label: const Text('Pro Professional ₹149'),
                      selected: settings.tier == SubscriptionTier.proProfessional,
                      onSelected: (_) async {
                        await ref.read(settingsProvider.notifier).setTier(SubscriptionTier.proProfessional);
                        await ref.read(authProvider.notifier).syncPlanChange(SubscriptionTier.proProfessional);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Included in Pro: Unlimited Voice/Chat AI · Forecast & Shortfall Alerts · Debt Avalanche/Snowball · Wealth XIRR · Form 16/AIS/26AS ITR Prep · PDF/Excel/CSV Bank Import · Family Ledger · Bill OCR & SMS Paste · AES-256 Drive Backup.\n'
                  'Pro Professional adds: GST/TDS Invoices + WhatsApp Reminders · 26AS Match · Advance Tax Q1–Q4 · 44AD/44ADA P&L · Asset Depreciation · CA Year-End Pack.',
                  style: TextStyle(color: Colors.white70, fontSize: 11.5, height: 1.35),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white54),
                  ),
                  onPressed: _showProUpgradeSheet,
                  icon: const Icon(Icons.list_alt_rounded, size: 17),
                  label: const Text('See Full Pro & Professional Benefits'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const MunimLogo(size: 32),
                  title: const Text('Interactive Guided Tour (with Finger Guide)'),
                  subtitle: Text(
                    settings.tourCompleted
                        ? 'Completed • Tap to replay every page & button'
                        : 'Step ${settings.tourStepIndex + 1} of ${munimLiveTourSteps.length} • Tap to launch',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/tour'),
                ),
                if (finance.tourPracticeCount > 0) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.cleaning_services_outlined, color: AppColors.expense),
                    title: Text('Delete ${finance.tourPracticeCount} Practice Tour Entries'),
                    subtitle: const Text('Removes entries tagged source = tour only'),
                    onTap: () async {
                      final n = await ref.read(financeProvider.notifier).deleteTourPracticeEntries();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Removed $n practice tour entry(s).')),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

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
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _configureApiKeyDialog(settings.aiProvider),
                            icon: const Icon(Icons.vpn_key_outlined, size: 17),
                            label: Text('Set ${settings.aiProvider.name.toUpperCase()} Key'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(110, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          onPressed: _testAiConnection,
                          child: const Text('Test'),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      settings.aiProvider == AiProviderType.free &&
                              settings.tier == SubscriptionTier.free
                          ? 'On-device mode: 0 bytes leave your phone. ${settings.remainingFreeMessages}/${settings.freeDailyLimit} free chats left today.'
                          : 'Privacy: only category totals & trends leave your phone (merchant names stay private).',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ),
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
                  title: const Text('Cloud AI Summary Consent'),
                  subtitle: const Text('Allow sending summarized totals off-device to Gemini / GPT / Claude / Hosted AI'),
                  value: settings.aiCloudConsentGiven,
                  onChanged: (v) =>
                      ref.read(settingsProvider.notifier).setAiCloudConsent(v),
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
                  title: const Text('Save / Share AES-256 Encrypted Backup'),
                  onTap: () async {
                    final pass = await _promptBackupPassphrase(isBackup: true);
                    if (pass == null) return;
                    await GoogleDriveBackupService.instance.exportEncryptedBackup(
                      passphrase: pass,
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_page_outlined),
                  title: const Text('Restore from Encrypted / JSON Backup File'),
                  onTap: () async {
                    try {
                      final count = await GoogleDriveBackupService.instance.importBackupFile(
                        promptPassphrase: () => _promptBackupPassphrase(isBackup: false),
                      );
                      if (count != null) {
                        await ref.read(financeProvider.notifier).refresh();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Restored $count records from backup!')),
                          );
                        }
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Restore failed: $e')),
                        );
                      }
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.account_balance_outlined, color: AppColors.primary),
                  title: const Text('Accountant Hub (Forecast, Bills & Reconcile)'),
                  onTap: () => context.push('/accountant-hub'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.calculate_outlined, color: AppColors.secondary),
                  title: const Text('Wealth, Debt Payoff, ITR & Pro Business'),
                  onTap: () => context.push('/wealth-tax'),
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
          const SizedBox(height: 20),
          Center(
            child: Column(
              children: [
                const MunimLogo(size: 40),
                const SizedBox(height: 6),
                const Text(
                  'MunimAI · Personal AI Accountant',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                Text(
                  'Private on-device ledger',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
