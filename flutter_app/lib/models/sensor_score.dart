import 'parse.dart';

/// One sensor with a number (reconstruction error or drift in std).
class SensorScore {
  const SensorScore(this.sensor, this.value);

  final String sensor;
  final double value;

  static List<SensorScore> listFrom(dynamic raw, String valueKey) {
    if (raw is! List) return const [];
    final out = <SensorScore>[];
    for (final item in raw) {
      if (item is Map) {
        final name = item['sensor'];
        final value = asDouble(item[valueKey]);
        if (name is String && value != null) {
          out.add(SensorScore(name, value));
        }
      }
    }
    return out;
  }
}