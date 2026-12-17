import 'dart:convert';

import 'package:flutter/services.dart';

/// One Golden Hour recovery step, from assets/recovery_steps.json
/// (mirrors data/recovery_steps.json in the repo).
class RecoveryStep {
  const RecoveryStep({
    required this.id,
    required this.title,
    required this.detail,
    required this.urgent,
    required this.sourceLabel,
    required this.sourceUrl,
    required this.lastChecked,
    this.phone,
  });

  factory RecoveryStep.fromJson(Map<String, dynamic> json) => RecoveryStep(
    id: json['id'] as String,
    title: json['title'] as String,
    detail: json['detail'] as String,
    urgent: json['urgent'] as bool? ?? false,
    sourceLabel: json['source_label'] as String? ?? '',
    sourceUrl: json['source_url'] as String? ?? '',
    lastChecked: json['last_checked'] as String? ?? '',
    phone: json['phone'] as String?,
  );

  final String id;
  final String title;
  final String detail;
  final bool urgent;
  final String sourceLabel;
  final String sourceUrl;
  final String lastChecked;
  final String? phone;
}

class RecoveryStepsData {
  const RecoveryStepsData({required this.byRail, required this.lastChecked});

  factory RecoveryStepsData.fromJson(Map<String, dynamic> json) {
    final rails = json['rails'] as Map<String, dynamic>? ?? {};
    return RecoveryStepsData(
      lastChecked: json['last_checked'] as String? ?? '',
      byRail: {
        for (final entry in rails.entries)
          entry.key: [
            for (final step in entry.value as List<dynamic>)
              RecoveryStep.fromJson(step as Map<String, dynamic>),
          ],
      },
    );
  }

  final Map<String, List<RecoveryStep>> byRail;
  final String lastChecked;

  /// Ordered steps for a rail: urgent rail-specific steps first, then
  /// the rest of the rail steps, then the steps for everyone.
  List<RecoveryStep> stepsForRail(String rail) {
    final railSteps = byRail[rail] ?? byRail['other'] ?? const [];
    final everyone = byRail['everyone'] ?? const [];
    return [
      ...railSteps.where((s) => s.urgent),
      ...railSteps.where((s) => !s.urgent),
      ...everyone,
    ];
  }
}

Future<RecoveryStepsData> loadRecoverySteps() async {
  final raw = await rootBundle.loadString('assets/recovery_steps.json');
  return RecoveryStepsData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
