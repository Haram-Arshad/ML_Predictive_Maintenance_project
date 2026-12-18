import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/pump_alert.dart';
import '../models/pump_status.dart';
import '../models/reading.dart';

class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const String pumpId = 'pump-1';

  /// Live status of the pump (null if the document does not exist).
  Stream<PumpStatus?> pumpStream() {
    return _db.collection('pumps').doc(pumpId).snapshots().map((snap) {
      final data = snap.data();
      return data == null ? null : PumpStatus.fromMap(data);
    });
  }

  /// Last [limit] readings, oldest first (ready for the chart).
  Stream<List<Reading>> readingsStream({int limit = 100}) {
    return _db
        .collection('pumps')
        .doc(pumpId)
        .collection('readings')
        .orderBy('writtenAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) {
      final list = <Reading>[];
      for (final doc in snap.docs) {
        final r = Reading.fromMap(doc.data());
        if (r != null) list.add(r);
      }
      return list.reversed.toList();
    });
  }

  /// Readings around an alert (one-time read, not a live listener).
  /// Several replays can store the same replay time, so duplicates are removed.
  Future<List<Reading>> readingsAround({
    required DateTime start,
    DateTime? end,
    Duration before = const Duration(hours: 2),
    Duration after = const Duration(hours: 2),
  }) async {
    final from = start.subtract(before);
    final to = (end ?? start).add(after);
    final snap = await _db
        .collection('pumps')
        .doc(pumpId)
        .collection('readings')
        .where('dataTime', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
        .where('dataTime', isLessThanOrEqualTo: Timestamp.fromDate(to))
        .orderBy('dataTime')
        .limit(200)
        .get();

    final byTime = <int, Reading>{};
    for (final doc in snap.docs) {
      final r = Reading.fromMap(doc.data());
      final t = r?.dataTime;
      if (r != null && t != null) byTime[t.millisecondsSinceEpoch] = r;
    }
    final list = byTime.values.toList()
      ..sort((a, b) => a.dataTime!.compareTo(b.dataTime!));
    return list;
  }

  /// Alerts, newest first (by startedAt).
  Stream<List<PumpAlert>> alertsStream({int limit = 50}) {
    return _db
        .collection('alerts')
        .orderBy('startedAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => PumpAlert.fromMap(doc.id, doc.data()))
            .toList());
  }

  Future<void> acknowledgeAlert(String alertId) {
    return _db.collection('alerts').doc(alertId).update({'acknowledged': true});
  }

  /// Acknowledge several alerts in one atomic batch.
  Future<void> acknowledgeAlerts(List<String> alertIds) {
    final batch = _db.batch();
    for (final id in alertIds) {
      batch.update(_db.collection('alerts').doc(id), {'acknowledged': true});
    }
    return batch.commit();
  }
}