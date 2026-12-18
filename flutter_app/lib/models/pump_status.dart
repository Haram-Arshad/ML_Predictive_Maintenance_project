import 'parse.dart';
import 'sensor_score.dart';

class DriftInfo {
  const DriftInfo({required this.sensorsOver3Std, required this.topSensors});

  final int sensorsOver3Std;
  final List<SensorScore> topSensors;

  static DriftInfo? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    return DriftInfo(
      sensorsOver3Std: asInt(raw['sensorsOver3Std']) ?? 0,
      topSensors: SensorScore.listFrom(raw['topSensors'], 'std'),
    );
  }
}

class PumpStatus {
  const PumpStatus({
    required this.status,
    required this.topSensors,
    this.score,
    this.threshold,
    this.dataTime,
    this.updatedAt,
    this.replayRow,
    this.drift,
  });

  final String status; // normal | warning | alarm | unknown
  final double? score;
  final double? threshold;
  final DateTime? dataTime; // replayed sensor time (2018), show as given
  final DateTime? updatedAt; // real server time
  final int? replayRow;
  final List<SensorScore> topSensors;
  final DriftInfo? drift; // may be missing

  factory PumpStatus.fromMap(Map<String, dynamic> m) {
    final status = m['status'];
    return PumpStatus(
      status: status is String ? status : 'unknown',
      score: asDouble(m['score']),
      threshold: asDouble(m['threshold']),
      dataTime: asDate(m['dataTime']),
      updatedAt: asDate(m['updatedAt']),
      replayRow: asInt(m['replayRow']),
      topSensors: SensorScore.listFrom(m['topSensors'], 'error'),
      drift: DriftInfo.fromMap(m['drift']),
    );
  }
}