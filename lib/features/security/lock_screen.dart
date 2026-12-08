import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/munim_logo.dart';
import '../../data/services/security_service.dart';
import '../../providers/settings_provider.dart';

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String _pin = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
  }

  Future<void> _tryBiometric() async {
    final settings = ref.read(settingsProvider);
    if (!settings.biometricEnabled) return;
    final ok = await SecurityService.instance.authenticateBiometric();
    if (ok && mounted) {
      ref.read(settingsProvider.notifier).unlockApp();
    }
  }

  Future<void> _onDigit(String d) async {
    if (_pin.length >= 4) return;
    setState(() {
      _pin += d;
      _error = null;
    });
    if (_pin.length == 4) {
      final stored = await SecurityService.instance.getPin();
      if (stored == null || stored == _pin) {
        if (mounted) ref.read(settingsProvider.notifier).unlockApp();
      } else {
        setState(() {
          _pin = '';
          _error = 'Incorrect PIN. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final muted = Theme.of(context).extension<FinanceColors>()!.muted;

    return Scaffold(
      body: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                const MunimLogo(size: 72),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: const BoxDecoration(
                      color: AppColors.secondary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.lock_outline, color: Colors.white, size: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('MunimAI Locked', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              _error ?? 'Enter your 4-digit PIN',
              style: TextStyle(color: _error != null ? AppColors.expense : muted),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                4,
                (i) => Container(
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _pin.length
                        ? AppColors.primary
                        : AppColors.primary.withValues(alpha: 0.2),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 36),
            for (final row in [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: row.map((d) => _PinKey(label: d, onTap: () => _onDigit(d))).toList(),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (settings.biometricEnabled)
                    _PinIconKey(icon: Icons.fingerprint, onTap: _tryBiometric)
                  else
                    const SizedBox(width: 84),
                  _PinKey(label: '0', onTap: () => _onDigit('0')),
                  _PinIconKey(
                    icon: Icons.backspace_outlined,
                    onTap: () {
                      if (_pin.isNotEmpty) {
                        setState(() => _pin = _pin.substring(0, _pin.length - 1));
                      }
                    },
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

class _PinKey extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PinKey({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(40),
        child: Container(
          width: 68,
          height: 68,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).cardTheme.color,
            border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

class _PinIconKey extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _PinIconKey({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(40),
        child: SizedBox(
          width: 68,
          height: 68,
          child: Icon(icon, size: 28),
        ),
      ),
    );
  }
}
