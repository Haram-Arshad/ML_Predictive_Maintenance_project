import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Logo mark: impeller ring with a water drop in the middle.
/// Colour defaults to the theme's accent colour.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 120,
    this.rotation = 0,
    this.color,
  });

  final double size;
  final double rotation;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MarkPainter(rotation: rotation, color: c)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.rotation, required this.color});

  final double rotation;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    canvas.drawCircle(
      c,
      r * 0.66,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.08
        ..color = color,
    );

    final tooth = Paint()..color = color;
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(rotation + i * math.pi / 4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(r * 0.84, 0), width: r * 0.2, height: r * 0.15),
          Radius.circular(r * 0.05),
        ),
        tooth,
      );
      canvas.restore();
    }

    final drop = Path()
      ..moveTo(c.dx, c.dy - r * 0.34)
      ..cubicTo(c.dx + r * 0.30, c.dy - r * 0.02, c.dx + r * 0.24,
          c.dy + r * 0.30, c.dx, c.dy + r * 0.30)
      ..cubicTo(c.dx - r * 0.24, c.dy + r * 0.30, c.dx - r * 0.30,
          c.dy - r * 0.02, c.dx, c.dy - r * 0.34);
    canvas.drawPath(drop, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) =>
      old.rotation != rotation || old.color != color;
}

/// "PUMP" wordmark with an optional small subtitle.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({
    super.key,
    this.size = 34,
    this.color,
    this.subtitle = true,
  });

  final double size;
  final Color? color;
  final bool subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'PUMP',
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.w800,
            letterSpacing: size * 0.3,
            color: color ?? scheme.onSurface,
            decoration: TextDecoration.none,
          ),
        ),
        if (subtitle)
          Text(
            'ANOMALY MONITOR',
            style: TextStyle(
              fontSize: size * 0.3,
              fontWeight: FontWeight.w600,
              letterSpacing: size * 0.12,
              color: scheme.primary,
              decoration: TextDecoration.none,
            ),
          ),
      ],
    );
  }
}