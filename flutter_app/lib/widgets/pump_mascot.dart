import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'status_indicator.dart';

/// Animated pump character. Mood follows [status]. Tap it to make it jump and talk.
/// The speech bubble sits at the top-left of the pump, in the app's card style.
class PumpMascot extends StatefulWidget {
  const PumpMascot({
    super.key,
    required this.status,
    this.height = 220,
    this.talks = true,
  });

  final String status;
  final double height;
  final bool talks;

  @override
  State<PumpMascot> createState() => _PumpMascotState();
}

class _PumpMascotState extends State<PumpMascot>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _time = 0;
  double _angle = 0;
  double _speed = 1.5;
  double _tapAt = -10;
  double _bubbleUntil = 3.5; // greets once at start
  int _taps = 0;

  // short lines: the bubble sits beside the pump, so space is small
  static const Map<String, List<String>> _lines = {
    'normal': ['All good!', 'Running smooth', 'Feeling great'],
    'warning': ['Feeling a bit off', 'Something looks odd', 'Keep an eye on me'],
    'alarm': ['Something is wrong!', 'Check me now!', 'Readings too high!'],
  };
  static const List<String> _sleepy = ['Zzz... waiting', 'Run bridge.py'];

  double get _targetSpeed {
    switch (widget.status) {
      case 'normal':
        return 1.5;
      case 'warning':
        return 4.5;
      case 'alarm':
        return 9.0;
      default:
        return 0.3;
    }
  }

  String get _message {
    final list = _lines[widget.status] ?? _sleepy;
    return list[_taps % list.length];
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didUpdateWidget(covariant PumpMascot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
      _bubbleUntil = _time + 3.5; // say something when the mood changes
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _speed += (_targetSpeed - _speed) * math.min(1.0, dt * 3);
    setState(() {
      _time = elapsed.inMicroseconds / 1e6;
      _angle += dt * _speed;
    });
  }

  void _onTap() {
    setState(() {
      _tapAt = _time;
      _taps++;
      _bubbleUntil = _time + 3.0;
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final w = h * (240 / 220);
    final tap = ((_time - _tapAt) / 0.6).clamp(0.0, 1.0);
    final showBubble = widget.talks && _time < _bubbleUntil;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _onTap,
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _PumpPainter(
                  status: widget.status,
                  time: _time,
                  angle: _angle,
                  tap: tap,
                ),
              ),
            ),
            // bubble at the top-left of the pump: free space, clear of the pipe
            Positioned(
              right: w * 0.70,
              top: h * 0.03,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: showBubble ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: AnimatedScale(
                    scale: showBubble ? 1 : 0.85,
                    alignment: Alignment.centerRight,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    child: _Bubble(text: _message),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Speech bubble in the app's card style: surface colour + thin accent border.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.text});

  final String text;

  static const double _tail = 7;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 108),
      child: CustomPaint(
        painter: _BubblePainter(
          fill: scheme.surface,
          border: scheme.primary.withValues(alpha: 0.55),
          tail: _tail,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 7, _tail + 10, 7),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.25,
              color: scheme.onSurface,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded bubble + right-pointing tail drawn as ONE path (no seam in the border).
class _BubblePainter extends CustomPainter {
  _BubblePainter({
    required this.fill,
    required this.border,
    required this.tail,
  });

  final Color fill;
  final Color border;
  final double tail;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width - tail, size.height),
      const Radius.circular(14),
    );
    final tailY = math.min(20.0, size.height / 2);
    final path = Path.combine(
      PathOperation.union,
      Path()..addRRect(body),
      Path()
        ..moveTo(size.width - tail - 1, tailY - 6)
        ..lineTo(size.width, tailY)
        ..lineTo(size.width - tail - 1, tailY + 6)
        ..close(),
    );

    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.35), 4, false);
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = border,
    );
  }

  @override
  bool shouldRepaint(covariant _BubblePainter old) =>
      old.fill != fill || old.border != border || old.tail != tail;
}

Color _shade(Color c, double amount) {
  final hsl = HSLColor.fromColor(c);
  return hsl
      .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
      .toColor();
}

class _PumpPainter extends CustomPainter {
  _PumpPainter({
    required this.status,
    required this.time,
    required this.angle,
    required this.tap,
  });

  final String status;
  final double time;
  final double angle;
  final double tap; // 0..1 while jumping, 1 = idle

  static const double _w = 240;
  static const double _h = 220;
  static const Offset _c = Offset(120, 122);
  static const Color _ink = Color(0xFF1E293B);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _w, size.height / _h);

    final color = statusColor(status);
    final dark = _shade(color, -0.16);

    var dx = 0.0;
    var dy = 0.0;
    if (status == 'alarm') {
      dx = math.sin(time * 48) * 2.5;
    } else if (status == 'warning') {
      dx = math.sin(time * 22) * 1.0;
    } else {
      dy = math.sin(time * 2) * 2.0;
    }
    final lift = tap < 1 ? math.sin(math.pi * tap) : 0.0;
    dy -= lift * 18;

    // ground shadow (shrinks while jumping)
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(120, 208),
        width: 160 - lift * 40,
        height: 12,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.22),
    );

    canvas.translate(dx, dy);

    _drawGlow(canvas, color);
    _drawBase(canvas);
    _drawPipes(canvas);
    _drawMotor(canvas, dark);
    _drawCasing(canvas, color, dark);
    _drawFace(canvas);
    _drawTwinkles(canvas);
    _drawSteam(canvas);
    _drawSparks(canvas);
    _drawAlarmBadge(canvas);

    canvas.restore();
  }

  void _drawGlow(Canvas canvas, Color color) {
    if (status != 'alarm' && status != 'warning') return;
    final speed = status == 'alarm' ? 9.0 : 4.0;
    final pulse = 0.2 + 0.14 * math.sin(time * speed);
    canvas.drawCircle(
      _c,
      86,
      Paint()
        ..color = color.withValues(alpha: pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
  }

  void _drawBase(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(44, 186, 196, 202),
        const Radius.circular(8),
      ),
      Paint()..color = const Color(0xFF475569),
    );
  }

  void _drawPipes(Canvas canvas) {
    final pipe = Paint()..color = const Color(0xFFBFCADA);
    final flange = Paint()..color = const Color(0xFF8795AB);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(18, 108, 80, 134),
        const Radius.circular(6),
      ),
      pipe,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(12, 100, 26, 142),
        const Radius.circular(4),
      ),
      flange,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(108, 12, 132, 76),
        const Radius.circular(6),
      ),
      pipe,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(100, 6, 140, 20),
        const Radius.circular(4),
      ),
      flange,
    );

    final flow = status == 'alarm'
        ? 1.8
        : status == 'warning'
            ? 1.1
            : status == 'normal'
                ? 0.7
                : 0.2;
    final drop = Paint()..color = const Color(0xFF4FA8FF);
    for (var i = 0; i < 3; i++) {
      final p = (time * flow + i / 3) % 1.0;
      canvas.drawCircle(Offset(120, 72 - p * 56), 4, drop);
      canvas.drawCircle(Offset(26 + p * 52, 121), 4, drop);
    }
  }

  void _drawMotor(Canvas canvas, Color dark) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(176, 156, 214, 190),
        const Radius.circular(6),
      ),
      Paint()..color = dark,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(168, 92, 222, 160),
        const Radius.circular(16),
      ),
      Paint()..color = dark,
    );
    final fin = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      canvas.drawLine(
        Offset(184.0 + i * 12, 104),
        Offset(184.0 + i * 12, 148),
        fin,
      );
    }
  }

  void _drawCasing(Canvas canvas, Color color, Color dark) {
    canvas.drawCircle(_c, 66, Paint()..color = color);
    canvas.drawCircle(
      _c,
      66,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = dark,
    );

    final tooth = Paint()..color = Colors.white.withValues(alpha: 0.85);
    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.translate(_c.dx, _c.dy);
      canvas.rotate(angle + i * math.pi / 4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(57, 0), width: 12, height: 9),
          const Radius.circular(4),
        ),
        tooth,
      );
      canvas.restore();
    }

    canvas.drawCircle(
      _c,
      47,
      Paint()..color = Colors.white.withValues(alpha: 0.95),
    );
  }

  void _drawFace(Canvas canvas) {
    final stroke = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = _ink;
    const eyeY = 114.0;
    const lx = 104.0;
    const rx = 136.0;

    // eyes look around: slowly when calm, darting when worried
    final look = status == 'normal'
        ? math.sin(time * 0.8) * 2.5
        : (status == 'warning' ? math.sin(time * 4) * 1.5 : 0.0);

    // blink every ~3.6 s
    final b = time % 3.6;
    final double open = b > 3.45
        ? (1 - math.sin((b - 3.45) / 0.15 * math.pi)).clamp(0.1, 1.0).toDouble()
        : 1.0;

    if (status == 'alarm') {
      for (final x in [lx, rx]) {
        canvas.drawLine(Offset(x - 5, eyeY - 5), Offset(x + 5, eyeY + 5), stroke);
        canvas.drawLine(Offset(x - 5, eyeY + 5), Offset(x + 5, eyeY - 5), stroke);
      }
    } else if (status == 'normal' || status == 'warning') {
      for (final x in [lx, rx]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x + look, eyeY),
            width: 10,
            height: 13 * open,
          ),
          fill,
        );
        if (open > 0.6) {
          canvas.drawCircle(
            Offset(x + look + 2, eyeY - 3),
            2,
            Paint()..color = Colors.white,
          );
        }
      }
    } else {
      for (final x in [lx, rx]) {
        canvas.drawLine(Offset(x - 5, eyeY), Offset(x + 5, eyeY), stroke);
      }
    }

    if (status == 'warning') {
      canvas.drawLine(const Offset(96, 102), const Offset(108, 97), stroke);
      canvas.drawLine(const Offset(132, 97), const Offset(144, 102), stroke);
    } else if (status == 'alarm') {
      canvas.drawLine(const Offset(96, 97), const Offset(108, 103), stroke);
      canvas.drawLine(const Offset(132, 103), const Offset(144, 97), stroke);
    }

    if (status == 'normal') {
      final cheek = Paint()
        ..color = const Color(0xFFFF8FA3).withValues(alpha: 0.45);
      canvas.drawCircle(const Offset(92, 130), 6, cheek);
      canvas.drawCircle(const Offset(148, 130), 6, cheek);
    }

    if (status == 'normal') {
      canvas.drawArc(
        const Rect.fromLTWH(108, 122, 24, 16),
        0.15,
        math.pi - 0.3,
        false,
        stroke,
      );
    } else if (status == 'warning') {
      final path = Path()
        ..moveTo(108, 134)
        ..quadraticBezierTo(114, 128, 120, 134)
        ..quadraticBezierTo(126, 140, 132, 134);
      canvas.drawPath(path, stroke);
    } else if (status == 'alarm') {
      canvas.drawArc(
        const Rect.fromLTWH(108, 132, 24, 16),
        math.pi + 0.15,
        math.pi - 0.3,
        false,
        stroke,
      );
    } else {
      canvas.drawLine(const Offset(112, 134), const Offset(128, 134), stroke);
    }

    if (status == 'warning') {
      final phase = (time * 0.9) % 1.0;
      final y = 88 + phase * 26;
      final paint = Paint()
        ..color = const Color(0xFF7CC4FF).withValues(alpha: 1 - phase);
      final drop = Path()
        ..moveTo(152, y - 7)
        ..quadraticBezierTo(158, y + 2, 152, y + 6)
        ..quadraticBezierTo(146, y + 2, 152, y - 7);
      canvas.drawPath(drop, paint);
    }
  }

  // happy sparkles (normal)
  void _drawTwinkles(Canvas canvas) {
    if (status != 'normal') return;
    const spots = [Offset(46, 64), Offset(204, 72), Offset(36, 168)];
    for (var i = 0; i < spots.length; i++) {
      final a = (math.sin(time * 2.2 + i * 2.1) + 1) / 2;
      final r = 3 + 4 * a;
      final p = Paint()
        ..color = Colors.white.withValues(alpha: 0.25 + 0.6 * a)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(spots[i] - Offset(0, r), spots[i] + Offset(0, r), p);
      canvas.drawLine(spots[i] - Offset(r, 0), spots[i] + Offset(r, 0), p);
    }
  }

  // rising steam puffs (warning)
  void _drawSteam(Canvas canvas) {
    if (status != 'warning') return;
    for (var i = 0; i < 3; i++) {
      final t = (time * 0.55 + i / 3) % 1.0;
      final x = 160 + math.sin(t * 6 + i) * 6;
      final y = 74 - t * 48;
      canvas.drawCircle(
        Offset(x, y),
        3 + t * 7,
        Paint()..color = Colors.white.withValues(alpha: (1 - t) * 0.45),
      );
    }
  }

  // flying sparks (alarm)
  void _drawSparks(Canvas canvas) {
    if (status != 'alarm') return;
    final p = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 6; i++) {
      final t = (time * 2.5 + i / 6) % 1.0;
      final a = i * math.pi / 3 + 0.4;
      final r = 74 + t * 22;
      final dir = Offset(math.cos(a), math.sin(a));
      p.color = const Color(0xFFFFC53D).withValues(alpha: 1 - t);
      canvas.drawLine(_c + dir * r, _c + dir * (r + 7), p);
    }
  }

  void _drawAlarmBadge(Canvas canvas) {
    if (status != 'alarm') return;
    final pulse = 1 + 0.12 * math.sin(time * 10);
    canvas.save();
    canvas.translate(200, 44);
    canvas.scale(pulse);
    canvas.drawCircle(Offset.zero, 15, Paint()..color = const Color(0xFFEF4444));
    final white = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(0, -7), const Offset(0, 3), white);
    canvas.drawCircle(const Offset(0, 9), 2, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PumpPainter old) => true;
}