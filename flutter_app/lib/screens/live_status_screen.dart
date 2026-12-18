import 'dart:async';

import 'package:flutter/material.dart';

import '../models/pump_status.dart';
import '../widgets/contrast.dart';
import '../widgets/demo_chip.dart';
import '../widgets/error_meter.dart';
import '../widgets/format.dart';
import '../widgets/page_header.dart';
import '../widgets/pump_mascot.dart';
import '../widgets/state_views.dart';
import '../widgets/status_indicator.dart';

const Color _alarmRed = Color(0xFFEF4444);
const Color _staleAmber = Color(0xFFF59E0B);

class LiveStatusScreen extends StatefulWidget {
  const LiveStatusScreen({
    super.key,
    required this.pump,
    required this.unacknowledged,
    required this.onOpenAlerts,
  });

  final AsyncSnapshot<PumpStatus?> pump;
  final int unacknowledged;
  final VoidCallback onOpenAlerts;

  @override
  State<LiveStatusScreen> createState() => _LiveStatusScreenState();
}

class _LiveStatusScreenState extends State<LiveStatusScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // tick every second so "Updated 5s ago" and the stale check stay alive
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snap = widget.pump;
    if (snap.hasError) return ErrorView(error: snap.error);
    if (snap.connectionState == ConnectionState.waiting) {
      return const LoadingView();
    }
    final p = snap.data;
    if (p == null) {
      return const MessageView(
        icon: Icons.inbox_outlined,
        title: 'No data yet',
        text: 'pumps/pump-1 was not found. Run bridge.py to start the replay.',
      );
    }

    final updated = p.updatedAt;
    final age = updated == null ? null : DateTime.now().difference(updated);
    final fresh = age != null && age <= staleAfter;
    final stale = !fresh;
    final ageText = age == null ? '-' : formatAge(age);

    // when the data is old we do not pretend the pump is live
    final shown = stale ? 'unknown' : p.status;
    final color = statusColor(shown);
    final lastColor = statusColor(p.status);

    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final sensors = p.topSensors.take(3).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      children: [
        const PageHeader(
          eyebrow: 'PUMP 1',
          title: 'Live status',
          badge: DemoChip(),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOut,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: color.withValues(alpha: 0.25)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: 0.22),
                color.withValues(alpha: 0.04),
              ],
            ),
          ),
          child: Column(
            children: [
              if (stale)
                _StaleBanner(
                  text: age == null
                      ? 'No update time received. Showing the last known values.'
                      : 'Last update ${formatAge(age)}. The bridge is not '
                          'running, so these values are old.',
                ),
              Semantics(
                label: stale
                    ? 'Pump character, asleep: no live data'
                    : 'Pump character, status ${p.status}',
                excludeSemantics: true,
                child: PumpMascot(status: shown, height: 128),
              ),
              const SizedBox(height: 2),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  stale ? 'No live data' : statusTitle(p.status),
                  key: ValueKey(shown),
                  style: text.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: readableOn(context, color),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              if (stale)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: lastColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Last known: ${p.status.toUpperCase()}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: readableOn(context, lastColor),
                    ),
                  ),
                )
              else
                Text(statusHint(p.status),
                    style: text.bodyMedium?.copyWith(color: muted)),
              const SizedBox(height: 12),
              Opacity(
                opacity: stale ? 0.55 : 1,
                child: ErrorMeter(
                  score: p.score,
                  threshold: p.threshold,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                stale
                    ? 'Last update ${formatDateTime(p.updatedAt)}'
                    : 'Updated $ageText · replay ${formatShortTime(p.dataTime)}',
                style: text.bodySmall?.copyWith(color: muted),
              ),
            ],
          ),
        ),
        if (widget.unacknowledged > 0) ...[
          const SizedBox(height: 10),
          _AlertsShortcut(
            count: widget.unacknowledged,
            onTap: widget.onOpenAlerts,
          ),
        ],
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Most unusual sensors', style: text.titleSmall),
                const SizedBox(height: 10),
                if (sensors.isEmpty)
                  const Text('No sensor information available.')
                else
                  Row(
                    children: [
                      for (var i = 0; i < sensors.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _SensorTile(
                            sensor: sensors[i].sensor,
                            value: sensors[i].value,
                            color: color,
                          ),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StaleBanner extends StatelessWidget {
  const _StaleBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _staleAmber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _staleAmber.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.cloud_off_outlined, color: _staleAmber, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _AlertsShortcut extends StatelessWidget {
  const _AlertsShortcut({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Material(
      color: _alarmRed.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.notifications_active_outlined, color: _alarmRed),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      count == 1
                          ? '1 alert needs attention'
                          : '$count alerts need attention',
                      style: text.titleSmall,
                    ),
                    Text(
                      'Tap to review and acknowledge',
                      style: text.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _SensorTile extends StatelessWidget {
  const _SensorTile({
    required this.sensor,
    required this.value,
    required this.color,
  });

  final String sensor;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            sensor,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            value.toStringAsFixed(3),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: readableOn(context, color),
            ),
          ),
        ],
      ),
    );
  }
}