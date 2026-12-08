import 'package:flutter/material.dart';

/// MunimAI logo: an "M" monogram on a teal tile with a gold spark.
/// [progress] draws the M stroke (0..1), [dot] scales the gold spark (0..1+).
class MunimLogoPainter extends CustomPainter {
  const MunimLogoPainter({
    this.progress = 1,
    this.dot = 1,
    this.showTile = true,
  });

  final double progress;
  final double dot;
  final bool showTile;

  static const Color teal = Color(0xFF14B8A6);
  static const Color tealDeep = Color(0xFF0B6B5C);
  static const Color gold = Color(0xFFF5B73B);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);

    if (showTile) {
      const rect = Rect.fromLTWH(0, 0, 100, 100);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(26)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [teal, tealDeep],
          ).createShader(rect),
      );
      // Soft top-left highlight.
      canvas.drawCircle(
        const Offset(18, 12),
        46,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.18),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(
            Rect.fromCircle(center: const Offset(18, 12), radius: 46),
          ),
      );
    }

    final m = Path()
      ..moveTo(24, 72)
      ..lineTo(24, 32)
      ..lineTo(50, 58)
      ..lineTo(76, 32)
      ..lineTo(76, 72);

    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final t = progress.clamp(0.0, 1.0);
    for (final metric in m.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * t), stroke);
    }

    if (dot > 0) {
      canvas.drawCircle(
        const Offset(80, 20),
        6 * dot,
        Paint()..color = gold,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(MunimLogoPainter old) =>
      old.progress != progress || old.dot != dot || old.showTile != showTile;
}

/// Static logo for use anywhere in the app (login, settings, about).
class MunimLogo extends StatelessWidget {
  const MunimLogo({super.key, this.size = 96, this.showTile = true});

  final double size;
  final bool showTile;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: MunimLogoPainter(showTile: showTile),
    );
  }
}

/// Consistent AppBar title with the MunimAI logo mark.
class MunimBrandTitle extends StatelessWidget {
  const MunimBrandTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.logoSize = 28,
  });

  final String title;
  final String? subtitle;
  final double logoSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MunimLogo(size: logoSize),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, overflow: TextOverflow.ellipsis),
              if (subtitle != null)
                Text(
                  subtitle!,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
