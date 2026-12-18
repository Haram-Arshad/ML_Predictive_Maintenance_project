import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/pump_status.dart';
import 'format.dart';

/// Vibrates once when a fresh reading turns the pump status to "alarm".
class AlarmHaptics extends StatefulWidget {
  const AlarmHaptics({super.key, required this.pump, required this.child});

  final AsyncSnapshot<PumpStatus?> pump;
  final Widget child;

  @override
  State<AlarmHaptics> createState() => _AlarmHapticsState();
}

class _AlarmHapticsState extends State<AlarmHaptics> {
  /// The status, only if the data is fresh (not stale); otherwise null.
  String? _live(AsyncSnapshot<PumpStatus?> s) {
    final p = s.data;
    final u = p?.updatedAt;
    if (p == null || u == null) return null;
    return DateTime.now().difference(u) <= staleAfter ? p.status : null;
  }

  @override
  void didUpdateWidget(covariant AlarmHaptics oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_live(widget.pump) == 'alarm' && _live(oldWidget.pump) != 'alarm') {
      HapticFeedback.heavyImpact();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}