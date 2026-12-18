import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/pump_alert.dart';
import '../models/reading.dart';
import '../services/firestore_service.dart';
import '../theme/palette.dart';
import '../widgets/contrast.dart';
import '../widgets/format.dart';
import '../widgets/score_chart.dart';
import '../widgets/skeleton.dart';

const Color _red = Color(0xFFEF4444);
const Color _green = Color(0xFF22B573);
const Color _amber = Color(0xFFF59E0B);

/// One alert in detail: summary, score chart around the alert, top sensors.
class AlertDetailScreen extends StatefulWidget {
  const AlertDetailScreen({
    super.key,
    required this.alert,
    required this.count,
    required this.service,
    required this.threshold,
  });

  final PumpAlert alert;
  final int count; // identical alerts grouped into this one
  final FirestoreService service;
  final double? threshold;

  @override
  State<AlertDetailScreen> createState() => _AlertDetailScreenState();
}

class _AlertDetailScreenState extends State<AlertDetailScreen> {
  late final Future<List<Reading>> _readings = _load();

  Future<List<Reading>> _load() async {
    final start = widget.alert.startedAt;
    if (start == null) return <Reading>[];
    return widget.service
        .readingsAround(start: start, end: widget.alert.endedAt);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.alert;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final muted = scheme.onSurfaceVariant;
    final dark = theme.brightness == Brightness.dark;

    final interrupted = a.isOpen && a.interrupted;
    final open = a.isOpen && !a.interrupted;
    final accent = interrupted ? _amber : (open ? _red : _green);
    final label = interrupted ? 'INTERRUPTED' : (open ? 'OPEN' : 'CLOSED');
    final ended = interrupted
        ? 'not recorded'
        : (a.isOpen ? 'still open' : formatDateTime(a.endedAt, utc: true));
    final duration = a.isOpen ? '-' : formatDuration(a.duration);
    final maxErr = a.topSensors.isEmpty
        ? 0.0
        : a.topSensors.map((s) => s.value).reduce(math.max);

    return Scaffold(
      body: DecoratedBox(
        // routes sit above the app backdrop, so this page paints its own
        decoration: BoxDecoration(gradient: Palette.pageGradient(dark)),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PUMP 1',
                        style: text.labelMedium?.copyWith(
                          letterSpacing: 2,
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text('Alert details', style: text.headlineSmall),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _StateChip(label: label, color: accent),
                          if (widget.count > 1) ...[
                            const SizedBox(width: 8),
                            Text('×${widget.count}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                          ],
                          const Spacer(),
                          if (a.acknowledged)
                            const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle,
                                    color: _green, size: 18),
                                SizedBox(width: 6),
                                Text('Acknowledged',
                                    style: TextStyle(fontSize: 12)),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _Stat(
                                label: 'Peak score',
                                value: formatNumber(a.peakScore)),
                          ),
                          Expanded(
                            child: _Stat(label: 'Duration', value: duration),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(
                          height: 1,
                          color: scheme.outline.withValues(alpha: 0.5)),
                      const SizedBox(height: 12),
                      _Line(
                        icon: Icons.play_arrow_rounded,
                        label: 'Started',
                        value: formatDateTime(a.startedAt, utc: true),
                      ),
                      _Line(
                        icon: Icons.stop_rounded,
                        label: 'Ended',
                        value: ended,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Score around the alert',
                          style: text.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        'From 2 hours before to 2 hours after (replay time).',
                        style: text.bodySmall?.copyWith(color: muted),
                      ),
                      const SizedBox(height: 12),
                      FutureBuilder<List<Reading>>(
                        future: _readings,
                        builder: (context, snap) {
                          if (snap.connectionState != ConnectionState.done) {
                            return const SkeletonBox(height: 240, radius: 16);
                          }
                          final readings = snap.data ?? const <Reading>[];
                          if (snap.hasError || readings.length < 2) {
                            return SizedBox(
                              height: 120,
                              child: Center(
                                child: Text(
                                  snap.hasError
                                      ? 'Could not load readings.'
                                      : 'No readings stored around this alert.',
                                  style: TextStyle(color: muted),
                                ),
                              ),
                            );
                          }
                          final n = readings.length;
                          final peak = readings
                              .map((r) => r.score)
                              .reduce(math.max);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: 240,
                                child: Semantics(
                                  label: 'Line chart of $n readings around '
                                      'the alert. Peak ${formatNumber(peak)}, '
                                      'limit ${formatNumber(widget.threshold, digits: 5)}.',
                                  excludeSemantics: true,
                                  child: ScoreChart(
                                    readings: readings,
                                    threshold: widget.threshold,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(
                                    left: 44, right: 8, top: 6),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                        formatShortTime(
                                            readings.first.dataTime),
                                        style: text.bodySmall
                                            ?.copyWith(color: muted)),
                                    Text(
                                        formatShortTime(
                                            readings[n ~/ 2].dataTime),
                                        style: text.bodySmall
                                            ?.copyWith(color: muted)),
                                    Text(
                                        formatShortTime(
                                            readings.last.dataTime),
                                        style: text.bodySmall
                                            ?.copyWith(color: muted)),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Center(
                                child: Text(
                                  '$n readings · month-day hour:minute',
                                  style:
                                      text.bodySmall?.copyWith(color: muted),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              if (a.topSensors.isNotEmpty) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Most unusual sensors',
                            style: text.titleMedium),
                        const SizedBox(height: 12),
                        for (final s in a.topSensors)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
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
                                    Text(s.value.toStringAsFixed(3)),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: LinearProgressIndicator(
                                    value: maxErr > 0 ? s.value / maxErr : 0,
                                    minHeight: 8,
                                    color: scheme.primary,
                                    backgroundColor: scheme.primary
                                        .withValues(alpha: 0.10),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Text('Bars are relative to the largest error.',
                            style: text.bodySmall?.copyWith(color: muted)),
                      ],
                    ),
                  ),
                ),
              ],
              if (interrupted) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'The bridge was stopped while this alert was open, so it '
                    'never received an end time.',
                    style: text.bodySmall,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StateChip extends StatelessWidget {
  const _StateChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: readableOn(context, color),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(value,
            style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label,
            style: text.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, size: 16, color: muted),
          const SizedBox(width: 8),
          Text('$label  ', style: TextStyle(color: muted)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}