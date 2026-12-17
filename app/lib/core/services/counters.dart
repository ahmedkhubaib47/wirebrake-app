import 'dart:convert';
import 'dart:io';

import '../storage/storage.dart';
import 'brake_policy.dart';

/// Anonymous aggregate counters, opt-in and off by default.
///
/// Only these schema fields are ever sent: event type, friction level,
/// scam type, amount band (never the exact amount), rail, outcome, app
/// version, policy version, and date (day only). No message text, no
/// names, no phone numbers, no account identifiers. Sending is
/// fire-and-forget: every failure is swallowed and the app works fully
/// with the backend off or unreachable.
const wireBrakeAppVersion = '0.4.0';

/// Event types the app can count.
abstract final class CounterEvents {
  static const verdictShown = 'verdict_shown';
  static const brakeShown = 'brake_shown';
  static const brakeOutcome = 'brake_outcome';
  static const recoveryStarted = 'recovery_started';
  static const recoveryStepDone = 'recovery_step_done';
}

class CounterEvent {
  const CounterEvent({
    required this.eventType,
    this.frictionLevel,
    this.scamType,
    this.amountUsd,
    this.rail,
    this.outcome,
    this.policyVersion = '0.3.0',
    this.at,
  });

  final String eventType;
  final int? frictionLevel;
  final String? scamType;

  /// Converted to a coarse band before sending; never sent exactly.
  final double? amountUsd;
  final String? rail;

  /// 'continued', 'stopped', or 'postponed' for brake outcomes.
  final String? outcome;
  final String policyVersion;
  final DateTime? at;

  Map<String, dynamic> toJson() {
    final when = at ?? DateTime.now();
    final date =
        '${when.year.toString().padLeft(4, '0')}-'
        '${when.month.toString().padLeft(2, '0')}-'
        '${when.day.toString().padLeft(2, '0')}';
    return {
      'event_type': eventType,
      if (frictionLevel != null) 'friction_level': frictionLevel,
      if (scamType != null) 'scam_type': scamType,
      'amount_band': amountBand(amountUsd),
      if (rail != null) 'rail': rail,
      if (outcome != null) 'outcome': outcome,
      'app_version': wireBrakeAppVersion,
      'policy_version': policyVersion,
      'date': date,
    };
  }
}

typedef CounterSender =
    Future<void> Function(Uri uri, Map<String, dynamic> body);

Future<void> _httpSender(Uri uri, Map<String, dynamic> body) async {
  final client = HttpClient();
  try {
    client.connectionTimeout = const Duration(seconds: 5);
    final request = await client.postUrl(uri);
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(body));
    final response = await request.close().timeout(const Duration(seconds: 5));
    await response.drain<void>();
  } finally {
    client.close(force: true);
  }
}

class CounterService {
  CounterService({CounterSender? sender}) : _sender = sender ?? _httpSender;

  final CounterSender _sender;

  /// Sends one counter if (and only if) the user opted in and a server
  /// address is configured. Never throws.
  Future<void> record(AppSettings settings, CounterEvent event) async {
    if (!settings.shareAnonymousCounts) return;
    final base = settings.countersBackendUrl.trim().replaceAll(
      RegExp(r'/+$'),
      '',
    );
    if (base.isEmpty) return;
    final uri = Uri.tryParse('$base/v1/counters');
    if (uri == null || !uri.hasScheme) return;
    try {
      await _sender(uri, event.toJson());
    } catch (_) {
      // Fire-and-forget: counters must never affect the app.
    }
  }
}
