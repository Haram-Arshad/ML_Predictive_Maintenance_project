import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/pump_alert.dart';
import '../services/firestore_service.dart';
import '../widgets/app_chip.dart';
import '../widgets/contrast.dart';
import '../widgets/format.dart';
import '../widgets/page_header.dart';
import '../widgets/state_views.dart';
import 'alert_detail_screen.dart';

const Color _red = Color(0xFFEF4444);
const Color _green = Color(0xFF22B573);
const Color _amber = Color(0xFFF59E0B);

enum _Filter { all, open, toAck }

/// Identical alerts (same pump, start and peak) shown as one card.
/// The state is worked out from ALL alerts of the group, not just the first.
class _AlertGroup {
  _AlertGroup(this.items);

  final List<PumpAlert> items;

  /// The alert that represents the group: a really open one first,
  /// then a closed one, otherwise the first.
  late final PumpAlert first = items.firstWhere(
    (a) => a.isOpen && !a.interrupted,
    orElse: () => items.firstWhere((a) => !a.isOpen, orElse: () => items.first),
  );

  int get count => items.length;

  /// Stable key (smallest id), so the expanded state survives updates.
  String get key =>
      items.map((a) => a.id).reduce((a, b) => a.compareTo(b) <= 0 ? a : b);

  List<String> get pendingIds => [
        for (final a in items)
          if (!a.acknowledged) a.id
      ];

  bool get allAcknowledged => pendingIds.isEmpty;

  /// At least one alert is really open (the replay is still running).
  bool get isOpen => items.any((a) => a.isOpen && !a.interrupted);

  /// Nothing is really open, but some alert was cut off when the bridge stopped.
  bool get interrupted =>
      !isOpen && items.any((a) => a.isOpen && a.interrupted);

  String get breakdown {
    final open = items.where((a) => a.isOpen && !a.interrupted).length;
    final cut = items.where((a) => a.isOpen && a.interrupted).length;
    final closed = count - open - cut;
    final parts = [
      if (open > 0) '$open open',
      if (cut > 0) '$cut interrupted',
      if (closed > 0) '$closed closed',
    ];
    return '$count identical alerts: ${parts.join(', ')}';
  }
}

List<_AlertGroup> _group(List<PumpAlert> alerts) {
  final map = <String, List<PumpAlert>>{};
  for (final a in alerts) {
    map.putIfAbsent(a.groupKey, () => []).add(a);
  }
  return [for (final list in map.values) _AlertGroup(list)];
}

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key, required this.service, this.threshold});

  final FirestoreService service;

  /// Current limit, drawn as the red line in the detail chart.
  final double? threshold;

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  late final Stream<List<PumpAlert>> _alerts = widget.service.alertsStream();
  final Set<String> _pending = {};
  final Set<String> _expanded = {};
  _Filter _filter = _Filter.all;

  void _openDetails(_AlertGroup g) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AlertDetailScreen(
          alert: g.first,
          count: g.count,
          service: widget.service,
          threshold: widget.threshold,
        ),
      ),
    );
  }

  Future<void> _run(List<String> ids) async {
    if (ids.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _pending.addAll(ids));
    try {
      await widget.service.acknowledgeAlerts(ids);
      messenger.showSnackBar(SnackBar(
        content: Text(ids.length == 1
            ? 'Alert acknowledged'
            : '${ids.length} alerts acknowledged'),
      ));
    } catch (e) {
      final denied = e is FirebaseException && e.code == 'permission-denied';
      messenger.showSnackBar(SnackBar(
        content: Text(denied
            ? 'Permission denied: check the Firestore rules.'
            : 'Could not acknowledge: $e'),
      ));
    } finally {
      if (mounted) setState(() => _pending.removeAll(ids));
    }
  }

  Future<void> _ackAll(List<_AlertGroup> groups) async {
    final ids = [for (final g in groups) ...g.pendingIds];
    if (ids.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Acknowledge all?'),
        content: Text(
            'This marks ${ids.length} alert${ids.length == 1 ? '' : 's'} as acknowledged.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Acknowledge'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _run(ids);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return StreamBuilder<List<PumpAlert>>(
      stream: _alerts,
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error);
        if (!snap.hasData) return const LoadingView();
        final raw = snap.data!;
        if (raw.isEmpty) {
          return const MessageView(
            icon: Icons.notifications_none,
            title: 'All quiet',
            text: 'No alerts yet. They show up here when the model raises an alarm.',
          );
        }

        final groups = _group(raw);
        final openN = groups.where((g) => g.isOpen).length;
        final toAckN = groups.where((g) => !g.allAcknowledged).length;
        final hasGrouped = groups.any((g) => g.count > 1);
        final eventWord = groups.length == 1 ? 'event' : 'events';
        final shown = groups.where((g) {
          return switch (_filter) {
            _Filter.all => true,
            _Filter.open => g.isOpen,
            _Filter.toAck => !g.allAcknowledged,
          };
        }).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          children: [
            PageHeader(
              eyebrow: 'PUMP 1',
              title: 'Alerts',
              subtitle:
                  '${groups.length} $eventWord · $openN open · $toAckN to acknowledge',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                AppChoiceChip(
                  label: 'All (${groups.length})',
                  selected: _filter == _Filter.all,
                  onSelected: () => setState(() => _filter = _Filter.all),
                ),
                AppChoiceChip(
                  label: 'Open ($openN)',
                  selected: _filter == _Filter.open,
                  onSelected: () => setState(() => _filter = _Filter.open),
                ),
                AppChoiceChip(
                  label: 'To acknowledge ($toAckN)',
                  selected: _filter == _Filter.toAck,
                  onSelected: () => setState(() => _filter = _Filter.toAck),
                ),
              ],
            ),
            if (toAckN > 0)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _ackAll(groups),
                  icon: const Icon(Icons.done_all, size: 18),
                  label: Text('Acknowledge all ($toAckN)'),
                ),
              ),
            if (hasGrouped)
              Padding(
                padding: const EdgeInsets.only(bottom: 4, top: 6),
                child: Text(
                  'Identical alerts (same start and peak) are grouped as ×N.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: muted),
                ),
              ),
            const SizedBox(height: 8),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text('Nothing here for this filter.',
                      style: TextStyle(color: muted)),
                ),
              ),
            for (final g in shown)
              _AlertCard(
                group: g,
                expanded: _expanded.contains(g.key),
                pending: g.pendingIds.any(_pending.contains),
                onToggle: () => setState(() {
                  if (!_expanded.remove(g.key)) _expanded.add(g.key);
                }),
                onAck: () => _run(g.pendingIds),
                onOpenDetails: () => _openDetails(g),
              ),
          ],
        );
      },
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({
    required this.group,
    required this.expanded,
    required this.pending,
    required this.onToggle,
    required this.onAck,
    required this.onOpenDetails,
  });

  final _AlertGroup group;
  final bool expanded;
  final bool pending;
  final VoidCallback onToggle;
  final VoidCallback onAck;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final a = group.first;
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final accent =
        group.interrupted ? _amber : (group.isOpen ? _red : _green);
    final label =
        group.interrupted ? 'INTERRUPTED' : (group.isOpen ? 'OPEN' : 'CLOSED');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onToggle,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 5, color: accent),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _StateChip(
                              label: label,
                              color: accent,
                              pulse: group.isOpen,
                            ),
                            if (group.count > 1) ...[
                              const SizedBox(width: 8),
                              _CountChip(count: group.count),
                            ],
                            const Spacer(),
                            if (group.allAcknowledged)
                              const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle,
                                      color: _green, size: 18),
                                  SizedBox(width: 6),
                                  Text('Acknowledged',
                                      style: TextStyle(fontSize: 12)),
                                ],
                              )
                            else
                              FilledButton.tonal(
                                onPressed: pending ? null : onAck,
                                style: FilledButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14),
                                ),
                                child: pending
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2),
                                      )
                                    : const Text('Acknowledge'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatNumber(a.peakScore),
                              style: text.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Text('peak score',
                                  style: text.bodySmall
                                      ?.copyWith(color: muted)),
                            ),
                            const Spacer(),
                            Icon(
                              expanded ? Icons.expand_less : Icons.expand_more,
                              color: muted,
                              semanticLabel: expanded
                                  ? 'Collapse details'
                                  : 'Expand details',
                            ),
                          ],
                        ),
                        Text(
                          'Started ${formatDateTime(a.startedAt, utc: true)}',
                          style: text.bodySmall?.copyWith(color: muted),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: expanded
                              ? _Details(
                                  group: group,
                                  onOpenDetails: onOpenDetails,
                                )
                              : const SizedBox(width: double.infinity, height: 0),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.group, required this.onOpenDetails});

  final _AlertGroup group;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final a = group.first;
    final scheme = Theme.of(context).colorScheme;
    final muted = scheme.onSurfaceVariant;

    final ended = group.interrupted
        ? 'not recorded'
        : (a.isOpen ? 'still open' : formatDateTime(a.endedAt, utc: true));
    final duration = a.isOpen ? '-' : formatDuration(a.duration);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 1, color: scheme.outline.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          _Line(icon: Icons.stop_rounded, label: 'Ended', value: ended),
          _Line(icon: Icons.timer_outlined, label: 'Duration', value: duration),
          if (a.topSensors.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in a.topSensors)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${s.sensor} · ${s.value.toStringAsFixed(3)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ],
          if (group.interrupted) ...[
            const SizedBox(height: 10),
            _Note(
              color: _amber,
              text: 'The bridge was stopped while this alert was open, so it '
                  'never received an end time.',
            ),
          ],
          if (group.count > 1) ...[
            const SizedBox(height: 10),
            Text(
              group.breakdown,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: muted),
            ),
          ],
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: onOpenDetails,
            icon: const Icon(Icons.show_chart, size: 18),
            label: const Text('View chart and details'),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, style: Theme.of(context).textTheme.bodySmall),
    );
  }
}

class _StateChip extends StatelessWidget {
  const _StateChip({
    required this.label,
    required this.color,
    required this.pulse,
  });

  final String label;
  final Color color;
  final bool pulse;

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
          if (pulse)
            _PulseDot(color: color)
          else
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

class _CountChip extends StatelessWidget {
  const _CountChip({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '×$count',
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
      ),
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

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.3, end: 1.0).animate(_controller),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}