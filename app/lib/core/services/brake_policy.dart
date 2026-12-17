import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// App-side loading of the brake policy.
///
/// The policy itself lives in the engine package ([BrakePolicy],
/// [BrakeDecision], [BrakeRail]): friction level from expected loss =
/// risk score x amount x rail irreversibility, levels 0 note,
/// 1 three-question checklist, 2 ten-minute cooling-off + callback
/// script, 3 suggested 24-hour wait + trusted-contact check + bank
/// fraud line. The brake never blocks a payment at any level.
///
/// The app ships `assets/brake_policy.json`, an exact copy of
/// `data/brake_policy.json`, and parses it with the engine's strict
/// [BrakePolicy.fromJson]. If the asset is missing or invalid, the
/// engine's embedded [BrakePolicy.defaultPolicy] (same values) is used,
/// so the brake always works offline.
Future<BrakePolicy> loadBrakePolicy() async {
  try {
    final raw = await rootBundle.loadString('assets/brake_policy.json');
    return BrakePolicy.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {
    return BrakePolicy.defaultPolicy;
  }
}

/// Plain-English friction level label for the UI.
String brakeLevelLabel(int level) => switch (level) {
  0 => 'Level 0: a note',
  1 => 'Level 1: pause and check',
  2 => 'Level 2: cooling-off time',
  _ => 'Level 3: strong brake',
};

/// Coarse amount band for anonymous counters. Never the exact amount.
String amountBand(double? amountUsd) {
  if (amountUsd == null || amountUsd <= 0) return 'unknown';
  if (amountUsd < 100) return 'under_100';
  if (amountUsd < 1000) return '100_999';
  if (amountUsd < 10000) return '1000_9999';
  return '10000_plus';
}
