import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/munim_logo.dart';

class AppTourScreen extends StatefulWidget {
  const AppTourScreen({super.key});

  @override
  State<AppTourScreen> createState() => _AppTourScreenState();
}

class _AppTourScreenState extends State<AppTourScreen> {
  final _ctrl = PageController();
  int _page = 0;

  static const _slides = [
    _TourStep(
      icon: Icons.account_balance_wallet_outlined,
      color: AppColors.primary,
      badge: 'STEP 1 · ACCOUNTS & SPACES',
      title: 'Personal, Family & Business Spaces',
      summary:
          'Manage Bank, UPI, Cash & Credit Cards on one screen. Switch between All, Personal, Family Ledger & Business without mixing expenses.',
      bullets: [
        'Self-transfers & card bill payments auto-excluded from expense totals',
        'Duplicate entry detector & learned merchant category rules',
        '100% private SQLite storage on your phone — zero financial data on servers',
      ],
    ),
    _TourStep(
      icon: Icons.mic_rounded,
      color: AppColors.secondary,
      badge: 'STEP 2 · VOICE, OCR & IMPORTS',
      title: 'Log Transactions in 3 Seconds',
      summary:
          'Speak in English, Hindi/Hinglish, or Bengali, paste batch SMS alerts, scan bills with Camera OCR, or import Indian bank Excel/CSV/PDF statements.',
      bullets: [
        'Voice AI supports en_IN, hi_IN & bn_IN ("Swiggy pe 350 kharch kiya UPI se")',
        '12 Indian Nationalized Banks + private bank CSV, XLSX & PDF statement parser',
        'Play-Protect-clean: no intrusive READ_SMS permission requested',
      ],
    ),
    _TourStep(
      icon: Icons.radar_rounded,
      color: Color(0xFF0F9D75),
      badge: 'STEP 3 · ACCOUNTANT HUB',
      title: 'Safe-to-Spend & 30-Day Cash Forecast',
      summary:
          'Know exactly how much you can safely spend today after upcoming bills, catch negative balance shortfalls early, and spot hidden fees.',
      bullets: [
        'Safe-to-Spend Today = (Liquid Bank+UPI+Cash − Due Bills) / Days Remaining',
        '30-day Cash Flow Forecast with shortfall date alerts & Bill Calendar',
        'Monthly Close report with Top Movers, Leak Finder & 3 Next Actions',
      ],
    ),
    _TourStep(
      icon: Icons.calculate_outlined,
      color: Color(0xFF5B5BD6),
      badge: 'STEP 4 · WEALTH, DEBT & ITR HELP',
      title: 'Investments (XIRR), Debt & Stage-1 Tax Prep',
      summary:
          'Track FD, PPF, Mutual Funds & Stocks with XIRR, crush loans faster via Avalanche vs Snowball, and compare Old vs New ITR regimes.',
      bullets: [
        'Import Form 16, AIS (.json/.pdf) & Form 26AS locally — never asks portal passwords',
        'Supports FY 2025-26 (Sec 80C) and FY 2026-27+ (Section 123 ex-80C)',
        'Automatic AIS & Form 26AS mismatch flags + suggested ITR form',
      ],
    ),
    _TourStep(
      icon: Icons.workspace_premium_outlined,
      color: Color(0xFFD97706),
      badge: 'STEP 5 · PRO PROFESSIONAL & ENCRYPTED BACKUP',
      title: 'Invoicing, GST/TDS, CA Pack & AES-256 Vault',
      summary:
          'Built for freelancers, shop owners & CAs: GST/TDS invoices with WhatsApp reminders, Advance Tax Q1–Q4 alerts, 44AD/44ADA P&L, and encrypted Drive backups.',
      bullets: [
        'One-tap CA Year-End Pack PDF (P&L, GST GSTR-1/3B, TDS 26AS, Assets, ITR)',
        'GST threshold alert (₹20L/₹40L) & missing-receipt audit warnings',
        'Client-side AES-256-GCM + PBKDF2 encrypted Google Drive & local JSON backup',
      ],
    ),
  ];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fColors = Theme.of(context).extension<FinanceColors>();
    final mutedColor = fColors?.muted ?? Theme.of(context).textTheme.bodySmall?.color ?? Colors.grey;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            MunimLogo(size: 28),
            SizedBox(width: 10),
            Text('MunimAI App Tour'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _ctrl,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) {
                final s = _slides[i];
                return ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: s.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        s.badge,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: s.color,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: Container(
                        width: 92,
                        height: 92,
                        decoration: BoxDecoration(
                          color: s.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: Icon(s.icon, size: 46, color: s.color),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      s.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.summary,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: mutedColor, height: 1.45),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 22),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            for (final b in s.bullets)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.check_circle_rounded,
                                        size: 18, color: s.color),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        b,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    _slides.length,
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
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (_page > 0)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _ctrl.previousPage(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                          ),
                          child: const Text('Back'),
                        ),
                      ),
                    if (_page > 0) const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () {
                          if (_page < _slides.length - 1) {
                            _ctrl.nextPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut,
                            );
                          } else {
                            Navigator.pop(context);
                          }
                        },
                        child: Text(
                          _page < _slides.length - 1 ? 'Next Feature' : 'Got It!',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TourStep {
  final IconData icon;
  final Color color;
  final String badge;
  final String title;
  final String summary;
  final List<String> bullets;

  const _TourStep({
    required this.icon,
    required this.color,
    required this.badge,
    required this.title,
    required this.summary,
    required this.bullets,
  });
}
