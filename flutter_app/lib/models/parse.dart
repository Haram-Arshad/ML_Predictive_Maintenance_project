import 'package:cloud_firestore/cloud_firestore.dart';

double? asDouble(dynamic v) => v is num ? v.toDouble() : null;

int? asInt(dynamic v) => v is num ? v.toInt() : null;

DateTime? asDate(dynamic v) {
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  return null;
}