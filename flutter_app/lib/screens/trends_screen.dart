import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/pump_status.dart';
import '../models/reading.dart';
import '../services/firestore_service.dart';
import '../widgets/app_chip.dart';
import '../widgets/contrast.dart';
import '../widgets/format.dart';
import '../widgets/score_chart.dart';
import '../widgets/state_views.dart';

const Color _red = Color(0xFFEF4444);
const Color _green = Color(0xFF22B573);

double _avg(List<double> l) => l.reduce((a, b) => a + b) / l.length;

/// Readings arrive ordered by write time. If the replay was restarted, the
/// replay time jumps back. Keep only the current run (after the last jump).
List<Reading> _currentRun(List<Reading> all) {
  var start = 0;
  for (var i = 1; i < all.length; i++) {
    final a = all[i - 1].dataTime;
    final b = all[i].dataTime;
    if (a != null && b != null && b.isBefore(a)) start = i;
  }
  return start == 0 ? all : all.sublist(start);
}

/// Score history view (shown inside the Insights tab).
class TrendsView extends StatefulWidget {
  const TrendsView({super.key, required this.pump, required this.service});

  final AsyncSnapshot<PumpStatus?> pump;
  final FirestoreService service;

  @override
  State<TrendsView> createState() => _TrendsViewState();
}

class _TrendsViewState extends State<TrendsView> {
  late final Stream<List<Reading>> _readings =
      widget.service.readingsStream(limit: 100);
  int _range = 100;

  @override
  Widget build(BuildContext context) {
    final threshold = widget.pump.data?.threshold;
    final primary = Theme.of(context).colorScheme.primary;
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return StreamBuilder<List<Reading>>(
      stream: _readings,
      builder: (context, rs) {
        if (rs.hasError) return ErrorView(error: rs.error);
        if (!rs.hasData) return const LoadingView();
        final all = rs.data!;
        if (all.isEmpty) {
          return const MessageView(
            icon: Icons.show_chart,
            title: 'No readings yet',
            text: 'The chart appears when bridge.py writes readings.',
          );
        }

        final run = _currentRun(all);
        final restarted = run.length < all.length;
        final n = math.min(_range, run.length);
        final readings = run.sublist(run.length - n);
        final scores = [for (final r in readings) r.score];
        final avg = _avg(scores);
        final peak = scores.reduce(math.max);
        final latest = scores.last;
        final limit = threshold ?? double.infinity;
        final above = scores.where((s) => s > limit).length;
        final abovePct = n == 0 ? 0.0 : above / n;

        // direction: last 6 readings vs the 6 before them
        var dirLabel = 'Steady';
        var dirIcon = Icons.trending_flat;
        Color? dirColor;
        if (n >= 12) {
          final recent = _avg(scores.sublist(n - 6));
          final before = _avg(scores.sublist(n - 12, n - 6));
          final change = before > 0 ? (recent - before) / before : 0.0;
          if (change > 0.05) {
            dirLabel = 'Rising';
            dirIcon = Icons.trending_up;
            dirColor = _red;
          } else if (change < -0.05) {
            dirLabel = 'Falling';
            dirIcon = Icons.trending_down;
            dirColor = _green;
          }
        }

        final chartSummary =
            'Line chart of the last $n readings. Latest ${formatNumber(latest)}, '
            'peak ${formatNumber(peak)}, limit ${formatNumber(threshold, digits: 5)}. '
            '$above of $n readings were above the limit.';

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in const [30, 60, 100])
                  AppChoiceChip(
                    label: 'Last $r',
                    selected: _range == r,
                    onSelected: () => setState(() => _range = r),
                  ),
              ],
            ),
            if (restarted)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Icon(Icons.restart_alt, size: 16, color: muted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Replay restarted: showing the current run '
                        '(${run.length} readings).',
                        style: text.bodySmall?.copyWith(color: muted),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Score vs limit', style: text.titleMedium),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: primary, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text('Score', style: text.bodySmall),
                        const SizedBox(width: 16),
                        Container(
                          width: 14,
                          height: 3,
                          decoration: BoxDecoration(
                            color: _red,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text('Limit', style: text.bodySmall),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 240,
                      child: Semantics(
                        label: chartSummary,
                        excludeSemantics: true,
                        child: ScoreChart(
                          readings: readings,
                          threshold: threshold,
                          color: primary,
                        ),
                      ),
                    ),
                    // replay time axis: first, middle and last reading
                    Padding(
                      padding: const EdgeInsets.only(left: 44, right: 8, top: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(formatShortTime(readings.first.dataTime),
                              style: text.bodySmall?.copyWith(color: muted)),
                          Text(formatShortTime(readings[n ~/ 2].dataTime),
                              style: text.bodySmall?.copyWith(color: muted)),
                          Text(formatShortTime(readings.last.dataTime),
                              style: text.bodySmall?.copyWith(color: muted)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: Text('Replay time (month-day hour:minute)',
                          style: text.bodySmall?.copyWith(color: muted)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: _Stat(label: 'Average', value: formatNumber(avg)),
                    ),
                    Expanded(
                      child: _Stat(label: 'Peak', value: formatNumber(peak)),
                    ),
                    Expanded(
                      child: _Stat(label: 'Latest', value: formatNumber(latest)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _MiniCard(
                      title: 'Direction',
                      child: Row(
                        children: [
                          Icon(dirIcon, color: dirColor ?? muted),
                          const SizedBox(width: 8),
                          Text(
                            dirLabel,
                            style: text.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: dirColor == null
                                  ? null
                                  : readableOn(context, dirColor),
                            ),
                          ),
                        ],
                      ),
                      caption: n >= 12
                          ? 'last 6 vs previous 6'
                          : 'needs 12 readings',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MiniCard(
                      title: 'Above limit',
                      child: threshold == null
                          ? Text('-', style: text.titleMedium)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${(abovePct * 100).round()}%',
                                  style: text.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: readableOn(
                                        context, above > 0 ? _red : _green),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: abovePct,
                                    minHeight: 6,
                                    color: _red,
                                    backgroundColor:
                                        _green.withValues(alpha: 0.25),
                                  ),
                                ),
                              ],
                            ),
                      caption: threshold == null
                          ? ''
                          : '$above of $n readings',
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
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
        Text(
          value,
          style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(label,
            style: text.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({
    required this.title,
    required this.child,
    required this.caption,
  });

  final String title;
  final Widget child;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: text.bodySmall?.copyWith(color: muted)),
            const SizedBox(height: 8),
            child,
            const Spacer(),
            const SizedBox(height: 8),
            Text(caption, style: text.bodySmall?.copyWith(color: muted)),
          ],
        ),
      ),
    );
  }
}