import 'parse.dart';

class Reading {
  const Reading({required this.score, required this.status, this.dataTime});

  final double score;
  final String status;
  final DateTime? dataTime;

  static Reading? fromMap(Map<String, dynamic> m) {
    final score = asDouble(m['score']);
    if (score == null) return null;
    final status = m['status'];
    return Reading(
      score: score,
      status: status is String ? status : 'unknown',
      dataTime: asDate(m['dataTime']),
    );
  }
}