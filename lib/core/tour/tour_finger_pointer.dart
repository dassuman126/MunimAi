import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum FingerDirection { up, down, left, right }

/// Animated pointing finger indicator used by the interactive app tour.
/// Draws an illustrated hand with an extended index finger + pulsing tap rings.
class TourFingerPointer extends StatefulWidget {
  const TourFingerPointer({
    super.key,
    this.direction = FingerDirection.up,
    this.size = 54,
  });

  final FingerDirection direction;
  final double size;

  @override
  State<TourFingerPointer> createState() => _TourFingerPointerState();
}

class _TourFingerPointerState extends State<TourFingerPointer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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

  @override
  Widget build(BuildContext context) {
    final angle = switch (widget.direction) {
      FingerDirection.up => 0.0,
      FingerDirection.right => math.pi / 2,
      FingerDirection.down => math.pi,
      FingerDirection.left => -math.pi / 2,
    };

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final bob = math.sin(_c.value * math.pi * 2) * 5.0;
          final pulse = _c.value;
          final offset = switch (widget.direction) {
            FingerDirection.up => Offset(0, -bob),
            FingerDirection.down => Offset(0, bob),
            FingerDirection.left => Offset(-bob, 0),
            FingerDirection.right => Offset(bob, 0),
          };
          return SizedBox(
            width: widget.size * 1.45,
            height: widget.size * 1.45,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Pulsing tap ring at fingertip
                Transform.translate(
                  offset: switch (widget.direction) {
                    FingerDirection.up => Offset(0, -widget.size * 0.42),
                    FingerDirection.down => Offset(0, widget.size * 0.42),
                    FingerDirection.left => Offset(-widget.size * 0.42, 0),
                    FingerDirection.right => Offset(widget.size * 0.42, 0),
                  },
                  child: Container(
                    width: 14 + 26 * pulse,
                    height: 14 + 26 * pulse,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFF5B73B)
                            .withValues(alpha: (1 - pulse) * 0.85),
                        width: 2.5,
                      ),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: offset,
                  child: Transform.rotate(
                    angle: angle,
                    child: CustomPaint(
                      size: Size.square(widget.size),
                      painter: _FingerHandPainter(),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FingerHandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);

    // Subtle drop shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    // Hand silhouette pointing upward (index finger tip near (50, 8))
    final hand = Path()
      ..moveTo(43, 46)
      ..lineTo(43, 16)
      ..quadraticBezierTo(43, 8, 50, 8)
      ..quadraticBezierTo(57, 8, 57, 16)
      ..lineTo(57, 42)
      ..quadraticBezierTo(63, 38, 67, 42)
      ..lineTo(68, 48)
      ..quadraticBezierTo(74, 44, 78, 49)
      ..lineTo(78, 55)
      ..quadraticBezierTo(84, 52, 86, 58)
      ..lineTo(84, 74)
      ..quadraticBezierTo(82, 88, 66, 90)
      ..lineTo(40, 90)
      ..quadraticBezierTo(28, 88, 24, 76)
      ..lineTo(18, 58)
      ..quadraticBezierTo(16, 50, 23, 48)
      ..quadraticBezierTo(29, 46, 34, 54)
      ..lineTo(43, 46)
      ..close();

    canvas.save();
    canvas.translate(2, 4);
    canvas.drawPath(hand, shadowPaint);
    canvas.restore();

    // Warm ivory/skin fill with MunimAI teal wrist cuff
    canvas.drawPath(
      hand,
      Paint()..color = const Color(0xFFFFF4E6),
    );
    canvas.drawPath(
      hand,
      Paint()
        ..color = const Color(0xFF071A1F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // Fingernail highlight
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(46.2, 11.5, 7.6, 8),
        const Radius.circular(3.5),
      ),
      Paint()..color = AppColors.primary.withValues(alpha: 0.25),
    );

    // Knuckle crease lines
    final crease = Paint()
      ..color = const Color(0xFF071A1F).withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(57, 46), const Offset(57, 56), crease);
    canvas.drawLine(const Offset(68, 50), const Offset(68, 59), crease);
    canvas.drawLine(const Offset(78, 55), const Offset(77, 63), crease);

    // Wrist cuff accent
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 84, 38, 11),
        const Radius.circular(5),
      ),
      Paint()..color = AppColors.primary,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 84, 38, 11),
        const Radius.circular(5),
      ),
      Paint()
        ..color = const Color(0xFF071A1F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
