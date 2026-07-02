import 'package:flutter/material.dart';
import '../data/alert_model.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  AlertNotificationArgs
//
//  Plain data class that bridges an [AlertModel] to the primitives accepted by
//  [InAppNotificationService.show()].
//
//  Design rules:
//   • [fromAlert] is PURE FORWARDING — no switch/if on [AlertType] here.
//   • All [AlertType]→appearance mappings live on [AlertModel] getters
//     (typeArabic, typeColor, typeIcon, notificationGradientStart, …).
//   • This class may be imported by any file in safety_alerts/ that calls
//     InAppNotificationService, so it lives in the cubit/ layer.
// ─────────────────────────────────────────────────────────────────────────────

class AlertNotificationArgs {
  const AlertNotificationArgs({
    required this.title,
    required this.body,
    this.workerName,
    required this.formattedTime,
    required this.accentColor,
    required this.icon,
    required this.gradientStart,
    required this.gradientEnd,
  });

  final String title;
  final String body;

  /// Null when the alert has no associated worker name.
  final String? workerName;

  final String formattedTime;
  final Color accentColor;
  final IconData icon;
  final Color gradientStart;
  final Color gradientEnd;

  /// Converts an [AlertModel] to display primitives.
  ///
  /// Pure forwarding — every field is read from an [AlertModel] getter.
  /// No [AlertType] switch is present in this factory.
  factory AlertNotificationArgs.fromAlert(AlertModel alert) =>
      AlertNotificationArgs(
        // 'تنبيه ' prefix + typeArabic getter (switch lives on AlertModel)
        title: 'تنبيه ${alert.typeArabic}',
        body: alert.message,
        workerName: alert.name.isEmpty ? null : alert.name,
        formattedTime: alert.formattedTime,
        accentColor: alert.typeColor,
        icon: alert.typeIcon,
        gradientStart: alert.notificationGradientStart,
        gradientEnd: alert.notificationGradientEnd,
      );
}
