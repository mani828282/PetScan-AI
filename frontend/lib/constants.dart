import 'package:flutter/material.dart';

const String kBaseUrl = 'http://localhost:8000';

Color painScoreColor(int score) {
  if (score <= 3) return const Color(0xFF4CAF50);
  if (score <= 6) return const Color(0xFFFF9800);
  return const Color(0xFFF44336);
}

String painScoreLabel(int score) {
  if (score <= 3) return 'Normal';
  if (score <= 6) return 'Monitor';
  return 'Urgent';
}
