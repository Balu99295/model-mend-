import 'package:flutter/material.dart';

import '../models/health_models.dart';

Color severityColor(Severity s) {
  switch (s) {
    case Severity.healthy:
      return const Color(0xFF2E7D32);
    case Severity.warning:
      return const Color(0xFFF9A825);
    case Severity.degraded:
      return const Color(0xFFEF6C00);
    case Severity.critical:
      return const Color(0xFFC62828);
  }
}

IconData severityIcon(Severity s) {
  switch (s) {
    case Severity.healthy:
      return Icons.check_circle;
    case Severity.warning:
      return Icons.warning_amber_rounded;
    case Severity.degraded:
      return Icons.error_outline;
    case Severity.critical:
      return Icons.dangerous;
  }
}
