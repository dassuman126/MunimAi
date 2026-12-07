import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/widgets/munim_logo.dart';

/// Animated splash for MunimAI.
///
/// Timeline (2.8s): glow fades in -> logo tile pops -> M draws itself ->
/// gold spark pops -> rings pulse -> wordmark slides up -> tagline and
/// loading bar. Calls [onFinished] when done.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  );

  late final Animation<double> _glow = _iv(0.0, 0.35, Curves.easeOut);
  late final Animation<double> _tile = _iv(0.05, 0.35, Curves.easeOutBack);
  late final Animation<double> _draw = _iv(0.25, 0.60, Curves.easeInOutCubic);
  late final Animation<double> _spark = _iv(0.55, 0.72, Curves.elasticOut);
  late final Animation<double> _rings = _iv(0.55, 1.0, Curves.easeOut);
  late final Animation<double> _word = _iv(0.55, 0.80, Curves.easeOutCubic);
  late final Animation<double> _tag = _iv(0.70, 0.90, Curves.easeOut);
  late final Animation<double> _bar = _iv(0.30, 1.0, Curves.easeInOut);

  Animation<double> _iv(double a, double b, Curve curve) => CurvedAnimation(
        parent: _c,
        curve: Interval(a, b, curve: curve),
      );

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF071A1F),
      body: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          return Stack(
            fit: StackFit.expand,
            children: [
              // Background glow behind the logo.
              Opacity(
                opacity: _glow.value,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0, -0.2),
                      radius: 0.9,
                      colors: [Color(0xFF0E4B47), Color(0xFF071A1F)],
                    ),
                  ),
                ),
              ),
              // Expanding rings.
              CustomPaint(painter: _RingsPainter(_rings.value)),
              // Logo + wordmark.
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.scale(
                      scale: _tile.value.clamp(0.0, 1.2),
                      child: Opacity(
                        opacity: _tile.value.clamp(0.0, 1.0),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(32),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF14B8A6)
                                    .withValues(alpha: 0.35 * _glow.value),
                                blurRadius: 40,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: CustomPaint(
                            size: const Size.square(120),
                            painter: MunimLogoPainter(
                              progress: _draw.value,
                              dot: _spark.value,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Opacity(
                      opacity: _word.value.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, 16 * (1 - _word.value)),
                        child: const Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Munim',
                                style: TextStyle(color: Colors.white),
                              ),
                              TextSpan(
                                text: 'AI',
                                style: TextStyle(color: Color(0xFFF5B73B)),
                              ),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Opacity(
                      opacity: _tag.value.clamp(0.0, 1.0),
                      child: Text(
                        'Your personal AI accountant',
                        style: TextStyle(
                          fontSize: 14,
                          letterSpacing: 1.2,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Loading bar.
              Positioned(
                left: 0,
                right: 0,
                bottom: 72,
                child: Opacity(
                  opacity: _tag.value.clamp(0.0, 1.0),
                  child: Center(
                    child: SizedBox(
                      width: 120,
                      height: 4,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: _bar.value,
                          backgroundColor: Colors.white.withValues(alpha: 0.12),
                          valueColor: const AlwaysStoppedAnimation(
                            Color(0xFF14B8A6),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final center = Offset(size.width / 2, size.height / 2 - 40);
    final maxR = math.min(size.width, size.height) * 0.75;
    for (var i = 0; i < 3; i++) {
      final p = ((t * 1.6) - i * 0.25).clamp(0.0, 1.0);
      if (p <= 0) continue;
      canvas.drawCircle(
        center,
        70 + (maxR - 70) * p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF14B8A6).withValues(alpha: 0.25 * (1 - p)),
      );
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.t != t;
}
