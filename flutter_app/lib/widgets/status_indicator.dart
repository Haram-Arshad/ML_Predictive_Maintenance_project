import 'package:flutter/material.dart';

Color statusColor(String status) {
  switch (status) {
    case 'normal':
      return const Color(0xFF22B573);
    case 'warning':
      return const Color(0xFFF59E0B);
    case 'alarm':
      return const Color(0xFFEF4444);
    default:
      return const Color(0xFF94A3B8);
  }
}

String statusTitle(String status) {
  switch (status) {
    case 'normal':
      return 'Running smooth';
    case 'warning':
      return 'Getting unusual';
    case 'alarm':
      return 'Alarm!';
    default:
      return 'Waiting for data';
  }
}

String statusHint(String status) {
  switch (status) {
    case 'normal':
      return 'All sensors look healthy';
    case 'warning':
      return 'Some readings look unusual';
    case 'alarm':
      return 'Readings are above the limit';
    default:
      return 'No status received yet';
  }
}