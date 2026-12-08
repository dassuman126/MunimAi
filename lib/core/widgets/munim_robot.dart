import 'dart:math' as math;

import 'package:flutter/material.dart';

/// What the robot is doing. Drive it from the chat state:
/// sending -> thinking, streaming reply -> speaking, otherwise idle.
enum RobotMood { idle, thinking, speaking, happy }

/// Animated MunimAI assistant robot. No packages, drawn with CustomPaint.
/// Idle: floats, blinks, antenna pulses. Thinking: eyes scan, antenna pulses
/// fast. Speaking: mouth bars move. Happy: ^ ^ eyes and a waving arm.
/// Tapping it while idle makes it wave for 1.5 seconds.
class MunimRobot extends StatefulWidget {
  const MunimRobot({
    super.key,
    this.size = 120,
    this.mood = RobotMood.idle,
    this.onTap,
  });

  final double size;
  final RobotMood mood;
  final VoidCallback? onTap;

  @override
  State<MunimRobot> createState() => _MunimRobotState();
}

class _MunimRobotState extends State<MunimRobot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  bool _waving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respect the system "remove animations" setting.
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _handleTap() {
    widget.onTap?.call();
    if (widget.mood != RobotMood.idle || _waving) return;
    setState(() => _waving = true);
    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _waving = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mood = _waving ? RobotMood.happy : widget.mood;
    return Semantics(
      label: 'MunimAI assistant',
      button: true,
      child: GestureDetector(
        onTap: _handleTap,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(
              size: Size.square(widget.size),
              painter: _RobotPainter(t: _c.value, mood: mood),
            ),
          ),
        ),
      ),
    );
  }
}

class _RobotPainter extends CustomPainter {
  _RobotPainter({required this.t, required this.mood});

  /// 0..1 over a 4 second loop. Every motion uses a whole number of cycles
  /// per loop, so the animation repeats without a jump.
  final double t;
  final RobotMood mood;

  static const Color _eye = Color(0xFF5EEAD4);
  static const Color _navy = Color(0xFF071A1F);
  static const Color _gold = Color(0xFFF5B73B);
  static const Color _teal = Color(0xFF14B8A6);
  static const Color _tealDeep = Color(0xFF0B6B5C);
  static const Color _body = Color(0xFF0E8F80);
  static const double _tau = math.pi * 2;

  double get _eyeOpen {
    for (final w in const [
      [0.30, 0.35],
      [0.78, 0.84],
    ]) {
      if (t > w[0] && t < w[1]) {
        final x = (t - w[0]) / (w[1] - w[0]);
        return 1 - math.sin(math.pi * x);
      }
    }
    return 1;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);

    final bob = math.sin(t * _tau) * 2;

    // Ground shadow grows as the robot floats lower.
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(50, 96),
        width: 34 + bob * 2,
        height: 5,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.18),
    );

    canvas.translate(0, bob - 2);

    // Antenna with pulse ring.
    final pulse = (t * (mood == RobotMood.thinking ? 4 : 2)) % 1.0;
    canvas.drawCircle(
      const Offset(50, 12),
      4 + 6 * pulse,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = _gold.withValues(alpha: 0.5 * (1 - pulse)),
    );
    canvas.drawLine(
      const Offset(50, 24),
      const Offset(50, 14),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(const Offset(50, 12), 4, Paint()..color = _gold);

    // Ears.
    final ear = Paint()..color = _tealDeep;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(18, 38, 4, 14),
        const Radius.circular(2),
      ),
      ear,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(78, 38, 4, 14),
        const Radius.circular(2),
      ),
      ear,
    );

    // Head and face plate.
    const headRect = Rect.fromLTWH(22, 24, 56, 42);
    canvas.drawRRect(
      RRect.fromRectAndRadius(headRect, const Radius.circular(16)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_teal, _tealDeep],
        ).createShader(headRect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(28, 31, 44, 28),
        const Radius.circular(10),
      ),
      Paint()..color = _navy,
    );

    // Eyes.
    final eyeFill = Paint()..color = _eye;
    final eyeLine = Paint()
      ..color = _eye
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final scan =
        mood == RobotMood.thinking ? math.sin(t * _tau * 2) * 3.5 : 0.0;
    for (final cx in const [40.0, 60.0]) {
      if (mood == RobotMood.happy) {
        canvas.drawPath(
          Path()
            ..moveTo(cx - 4.5, 47)
            ..quadraticBezierTo(cx, 40, cx + 4.5, 47),
          eyeLine,
        );
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(cx + scan, 45),
              width: 9,
              height: 10 * _eyeOpen + 1.5,
            ),
            const Radius.circular(4.5),
          ),
          eyeFill,
        );
      }
    }

    // Mouth.
    final mouth = Paint()
      ..color = _eye
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    switch (mood) {
      case RobotMood.speaking:
        for (var i = -1; i <= 1; i++) {
          final h = 2 + 5 * math.sin(t * _tau * 6 + i * 1.3).abs();
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(50.0 + i * 5, 54),
                width: 3,
                height: h,
              ),
              const Radius.circular(1.5),
            ),
            eyeFill,
          );
        }
      case RobotMood.thinking:
        canvas.drawLine(const Offset(46, 54), const Offset(54, 54), mouth);
      case RobotMood.happy:
        canvas.drawPath(
          Path()
            ..moveTo(43, 52)
            ..quadraticBezierTo(50, 60, 57, 52),
          mouth,
        );
      case RobotMood.idle:
        canvas.drawPath(
          Path()
            ..moveTo(45, 53)
            ..quadraticBezierTo(50, 56, 55, 53),
          mouth,
        );
    }

    // Body with chest light.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(33, 70, 34, 20),
        const Radius.circular(10),
      ),
      Paint()..color = _body,
    );
    canvas.drawCircle(const Offset(50, 80), 3, Paint()..color = _gold);

    // Arms. The right arm waves when happy.
    final arm = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final hand = Paint()..color = Colors.white;
    canvas.drawLine(const Offset(34, 76), const Offset(26, 82), arm);
    canvas.drawCircle(const Offset(26, 82), 3.5, hand);

    var rightHand = const Offset(74, 82);
    if (mood == RobotMood.happy) {
      final a = -math.pi / 3 + math.sin(t * _tau * 3) * 0.5;
      rightHand = Offset(66 + 14 * math.cos(a), 76 + 14 * math.sin(a));
    }
    canvas.drawLine(const Offset(66, 76), rightHand, arm);
    canvas.drawCircle(rightHand, 3.5, hand);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_RobotPainter old) => old.t != t || old.mood != mood;
}
