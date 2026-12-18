import 'dart:async';

import 'package:flutter/material.dart';

import '../models/pump_status.dart';
import '../widgets/contrast.dart';
import '../widgets/format.dart';
import '../widgets/page_header.dart';
import '../widgets/status_indicator.dart';

const Color _ok = Color(0xFF22B573);
const Color _warn = Color(0xFFF59E0B);
const Color _bad = Color(0xFFEF4444);

class SystemScreen extends StatefulWidget {
  const SystemScreen({super.key, required this.pump});

  final AsyncSnapshot<PumpStatus?> pump;

  @override
  State<SystemScreen> createState() => _SystemScreenState();
}

class _SystemScreenState extends State<SystemScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // refresh once per second so "updated Xs ago" stays alive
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
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final pump = snap.data;

    final updated = pump?.updatedAt;
    final age = updated == null ? null : DateTime.now().difference(updated);
    final bridgeLive = age != null && age <= staleAfter;

    late final String bridgeText;
    late final Color bridgeColor;
    if (age == null) {
      bridgeText = 'No data';
      bridgeColor = _warn;
    } else if (bridgeLive) {
      bridgeText = 'Streaming · ${formatAge(age)}';
      bridgeColor = _ok;
    } else {
      bridgeText = 'Idle · ${formatAge(age)}';
      bridgeColor = _warn;
    }

    late final String fsText;
    late final Color fsColor;
    if (snap.hasError) {
      fsText = 'Error';
      fsColor = _bad;
    } else if (snap.hasData) {
      fsText = 'Connected';
      fsColor = _ok;
    } else if (snap.connectionState == ConnectionState.waiting) {
      fsText = 'Connecting';
      fsColor = _warn;
    } else {
      fsText = 'No data';
      fsColor = _warn;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const PageHeader(
          eyebrow: 'BEHIND THE SCENES',
          title: 'How it works',
          subtitle: 'The data pipeline of this system',
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: scheme.primary.withValues(alpha: 0.30)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.science_outlined, color: scheme.primary),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Demo mode: this app replays historical pump data from 2018 '
                  'as if it were live. No physical pump is connected.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pipeline', style: text.titleMedium),
                const SizedBox(height: 16),
                const _Node(
                  icon: Icons.dataset_outlined,
                  title: 'Sensor data',
                  body: 'Historical readings of 51 sensors (2018), stored in sensor.csv.',
                  chip: 'Replay',
                  chipColor: _warn,
                ),
                _Node(
                  icon: Icons.memory,
                  title: 'Bridge (bridge.py)',
                  body: 'Replays the data row by row. An LSTM autoencoder scores '
                      'each window of readings (reconstruction error) and '
                      'compares it with a threshold.',
                  chip: bridgeText,
                  chipColor: bridgeColor,
                ),
                _Node(
                  icon: Icons.cloud_outlined,
                  title: 'Cloud Firestore',
                  body: 'Stores the live pump state, the score history and the alerts.',
                  chip: fsText,
                  chipColor: fsColor,
                ),
                _Node(
                  icon: Icons.phone_android,
                  title: 'This app',
                  body: 'Listens to Firestore in real time. It only reads, '
                      'except when you acknowledge an alert.',
                  chip: snap.hasData ? 'Listening' : 'Waiting',
                  chipColor: snap.hasData ? _ok : _warn,
                  last: true,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _MoreCard(pump: pump),
      ],
    );
  }
}

/// Collapsible card: "Right now" numbers and "What each screen reads".
/// Tap the header to open it. The chevron turns, the card grows smoothly
/// and the content fades in while it slides up a little.
class _MoreCard extends StatefulWidget {
  const _MoreCard({required this.pump});

  final PumpStatus? pump;

  @override
  State<_MoreCard> createState() => _MoreCardState();
}

class _MoreCardState extends State<_MoreCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.info_outline,
                        size: 20, color: scheme.primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('More details', style: text.titleMedium),
                        const SizedBox(height: 2),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Text(
                            _open
                                ? 'Tap to hide'
                                : 'Live numbers and what each screen reads',
                            key: ValueKey<bool>(_open),
                            style: text.bodySmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    child: Icon(Icons.keyboard_arrow_down,
                        color: scheme.primary),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? _MoreBody(pump: widget.pump)
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _MoreBody extends StatelessWidget {
  const _MoreBody({required this.pump});

  final PumpStatus? pump;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = pump;

    // fade in and slide up a little each time the card is opened
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 12),
          child: child,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(height: 1),
            const SizedBox(height: 18),
            Text('Right now', style: text.titleMedium),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _Stat(
                    label: 'Replay row',
                    value: p?.replayRow?.toString() ?? '-',
                  ),
                ),
                Expanded(
                  child: _Stat(
                    label: 'Status',
                    value: p?.status.toUpperCase() ?? '-',
                    color: p == null ? null : statusColor(p.status),
                  ),
                ),
                Expanded(
                  child: _Stat(
                    label: 'Limit',
                    value: formatNumber(p?.threshold, digits: 5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text('What each screen reads', style: text.titleMedium),
            const SizedBox(height: 12),
            const _Source(
              icon: Icons.monitor_heart_outlined,
              screen: 'Live',
              path: 'pumps/pump-1 (status, score, top sensors)',
            ),
            const _Source(
              icon: Icons.query_stats_outlined,
              screen: 'Insights · Score',
              path: 'pumps/pump-1/readings (last 100, current run only)',
            ),
            const _Source(
              icon: Icons.insights_outlined,
              screen: 'Insights · Drift',
              path: 'pumps/pump-1, field "drift"',
            ),
            const _Source(
              icon: Icons.notifications_outlined,
              screen: 'Alerts',
              path: 'alerts, newest first. Acknowledge writes acknowledged = true',
            ),
          ],
        ),
      ),
    );
  }
}

class _Node extends StatelessWidget {
  const _Node({
    required this.icon,
    required this.title,
    required this.body,
    required this.chip,
    required this.chipColor,
    this.last = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final String chip;
  final Color chipColor;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 20, color: scheme.primary),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: scheme.primary.withValues(alpha: 0.25),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(title, style: text.titleSmall)),
                      _Pill(text: chip, color: chipColor),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(body,
                      style: text.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: readableOn(context, color),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = color;
    return Column(
      children: [
        Text(
          value,
          style: text.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: c == null ? null : readableOn(context, c),
          ),
        ),
        const SizedBox(height: 2),
        Text(label,
            style: text.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }
}

class _Source extends StatelessWidget {
  const _Source({required this.icon, required this.screen, required this.path});

  final IconData icon;
  final String screen;
  final String path;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(screen,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(path,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}