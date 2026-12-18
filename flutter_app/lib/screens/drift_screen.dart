import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/pump_status.dart';
import '../widgets/contrast.dart';
import '../widgets/pump_mascot.dart';
import '../widgets/state_views.dart';

const Color _green = Color(0xFF22B573);
const Color _amber = Color(0xFFF59E0B);
const Color _red = Color(0xFFEF4444);

/// red from 3 std, amber from 2 std, otherwise [fallback]
Color _stdColor(double v, Color fallback) =>
    v >= 3 ? _red : (v >= 2 ? _amber : fallback);

void _showDriftInfo(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (c) => const Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What is drift?',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          SizedBox(height: 10),
          Text(
            "Drift means the pump's normal behaviour is moving away from the "
            'data the model was trained on. The value shows how many standard '
            'deviations a sensor has moved from its training average '
            '(a full ring or bar = 3 std). Large drift can make the model less '
            'reliable, so it may need retraining or recalibration.',
          ),
        ],
      ),
    ),
  );
}

/// Drift view (shown inside the Insights tab).
class DriftView extends StatelessWidget {
  const DriftView({super.key, required this.pump});

  final AsyncSnapshot<PumpStatus?> pump;

  @override
  Widget build(BuildContext context) {
    if (pump.hasError) return ErrorView(error: pump.error);
    if (pump.connectionState == ConnectionState.waiting) {
      return const LoadingView();
    }
    final drift = pump.data?.drift;
    if (drift == null) return const _DriftEmpty();

    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final top = drift.topSensors;
    final over = drift.sensorsOver3Std;
    final maxStd = top.isEmpty ? 0.0 : top.map((s) => s.value).reduce(math.max);
    final closest =
        top.isEmpty ? null : top.reduce((a, b) => a.value >= b.value ? a : b);

    // 0 = stable, 1 = watch, 2 = drifting
    final level = (over > 0 || maxStd >= 3) ? 2 : (maxStd >= 2 ? 1 : 0);
    final color = const [_green, _amber, _red][level];
    final label = const ['Stable', 'Watch', 'Drifting'][level];
    final hint = const [
      'Sensors are close to the training data',
      'Some sensors are moving away from training',
      'Sensors have drifted far from training',
    ][level];

    final spokenRing = top.isEmpty
        ? '$over sensors over 3 standard deviations. $label.'
        : 'Maximum drift ${maxStd.toStringAsFixed(2)} standard deviations. $label.';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: [
        Card(
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  children: [
                    Semantics(
                      label: spokenRing,
                      excludeSemantics: true,
                      child: _DriftRing(
                        maxStd: maxStd,
                        hasStd: top.isNotEmpty,
                        count: over,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: text.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: readableOn(context, color),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      textAlign: TextAlign.center,
                      style: text.bodyMedium
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        _InfoChip(
                          icon: over > 0
                              ? Icons.warning_amber_rounded
                              : Icons.check_circle_outline,
                          text: '$over over 3 std',
                          color: over > 0 ? _red : _green,
                        ),
                        if (closest != null)
                          _InfoChip(
                            icon: Icons.sensors,
                            text: 'Closest: ${closest.sensor}',
                            color: color,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  tooltip: 'What is drift?',
                  icon: const Icon(Icons.info_outline),
                  onPressed: () => _showDriftInfo(context),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Top drifting sensors', style: text.titleSmall),
                    const Spacer(),
                    Text('bar full = 3 std',
                        style: text.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
                const SizedBox(height: 8),
                if (top.isEmpty)
                  const Text('No sensor information available.')
                else
                  for (final s in top)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(s.sensor,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                              ),
                              Text('${s.value.toStringAsFixed(2)} std'),
                            ],
                          ),
                          const SizedBox(height: 5),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              begin: 0,
                              end: (s.value / 3).clamp(0.0, 1.0),
                            ),
                            duration: const Duration(milliseconds: 700),
                            curve: Curves.easeOutCubic,
                            builder: (context, v, _) => ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: v,
                                minHeight: 7,
                                color: _stdColor(s.value, scheme.primary),
                                backgroundColor:
                                    scheme.primary.withValues(alpha: 0.10),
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
  }
}

class _DriftEmpty extends StatelessWidget {
  const _DriftEmpty();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: 'Pump character, asleep: no drift data yet',
              excludeSemantics: true,
              child: const PumpMascot(status: 'unknown', height: 150),
            ),
            const SizedBox(height: 16),
            Text('No drift data yet',
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text(
              'Drift appears after enough normal readings have been '
              'collected. Keep bridge.py running and check again soon.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: readableOn(context, color)),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Ring shows the most-drifted sensor (value / 3 std). Centre shows that value.
class _DriftRing extends StatelessWidget {
  const _DriftRing({
    required this.maxStd,
    required this.hasStd,
    required this.count,
    required this.color,
  });

  final double maxStd;
  final bool hasStd;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final fill = (maxStd / 3).clamp(0.0, 1.0);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: fill),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: 150,
        height: 150,
        child: CustomPaint(
          painter: _RingPainter(value: v, color: color),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  hasStd ? maxStd.toStringAsFixed(2) : '$count',
                  style: text.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: readableOn(context, color),
                  ),
                ),
                Text(
                  hasStd ? 'std (max)' : 'over 3 std',
                  style: text.bodySmall?.copyWith(color: muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.color});

  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 10;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..color = color.withValues(alpha: 0.12);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawCircle(center, radius, track);
    if (value > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * value,
        false,
        arc,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.value != value || old.color != color;
}