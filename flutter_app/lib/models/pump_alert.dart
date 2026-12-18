import 'parse.dart';
import 'sensor_score.dart';

class PumpAlert {
  const PumpAlert({
    required this.id,
    required this.topSensors,
    required this.acknowledged,
    this.pumpId,
    this.startedAt,
    this.endedAt,
    this.peakScore,
    this.interrupted = false,
  });

  final String id;
  final String? pumpId;
  final DateTime? startedAt; // replayed sensor time (2018)
  final DateTime? endedAt; // null while open
  final double? peakScore;
  final List<SensorScore> topSensors;
  final bool acknowledged;

  /// Set by bridge.py when the replay stopped while this alert was still open.
  final bool interrupted;

  bool get isOpen => endedAt == null;

  Duration? get duration {
    final s = startedAt;
    final e = endedAt;
    if (s == null || e == null) return null;
    return e.difference(s);
  }

  /// Identical alerts (same pump, start and peak) share one key = one event.
  String get groupKey =>
      '$pumpId|${startedAt?.millisecondsSinceEpoch}|${peakScore?.toStringAsFixed(4)}';

  factory PumpAlert.fromMap(String id, Map<String, dynamic> m) {
    return PumpAlert(
      id: id,
      pumpId: m['pumpId'] is String ? m['pumpId'] as String : null,
      startedAt: asDate(m['startedAt']),
      endedAt: asDate(m['endedAt']),
      peakScore: asDouble(m['peakScore']),
      topSensors: SensorScore.listFrom(m['topSensors'], 'error'),
      acknowledged: m['acknowledged'] == true,
      interrupted: m['interrupted'] == true,
    );
  }
}

/// Number of distinct alert events that still need acknowledging.
/// Identical alerts count once, so the badge matches the Alerts screen.
int countUnacknowledgedEvents(List<PumpAlert> alerts) {
  final pending = <String>{};
  for (final a in alerts) {
    if (!a.acknowledged) pending.add(a.groupKey);
  }
  return pending.length;
}