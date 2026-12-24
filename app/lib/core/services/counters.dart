import 'dart:convert';
import 'dart:io';

import '../storage/storage.dart';
import 'brake_policy.dart';
import 'endpoint.dart';

/// Anonymous aggregate counters, opt-in and off by default.
///
/// Only these schema fields are ever sent: event type, friction level,
/// scam type, amount band (never the exact amount), rail, outcome, app
/// version, policy version, and date (day only). No message text, no
/// names, no phone numbers, no account identifiers. Sending is
/// fire-and-forget: every failure is swallowed and the app works fully
/// with the backend off or unreachable.
///
/// Every value sent is normalized to the shared schema in
/// data/counters_contract.json (see [CounterContract]); the backend
/// rejects anything else with 422, and a rejected fire-and-forget event
/// is lost silently, so the mapping is pinned by
/// test/counters_contract_test.dart.
///
/// Must equal the `version:` in pubspec.yaml (checked by
/// test/counters_contract_test.dart).
const wireBrakeAppVersion = '3.1.0';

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
      // Required by the backend schema: always sent, normalized.
      'scam_type': counterScamType(scamType),
      'amount_band': amountBand(amountUsd),
      'rail': counterRail(rail),
      if (outcome != null && CounterContract.outcomes.contains(outcome))
        'outcome': outcome,
      'app_version': wireBrakeAppVersion,
      'policy_version': policyVersion,
      'date': date,
    };
  }
}

/// Allowed values, mirroring data/counters_contract.json.
abstract final class CounterContract {
  static const scamTypes = {
    'grandparent_distress',
    'bank_impersonation',
    'government_impersonation',
    'tech_support',
    'toll_fee',
    'delivery',
    'investment_crypto',
    'romance',
    'employment_task',
    'recovery_scam',
    'other',
    'unknown',
    'none',
  };

  static const rails = {
    'wire',
    'ach',
    'bank_transfer',
    'instant_payment',
    'zelle',
    'venmo',
    'cash_app',
    'paypal',
    'gift_card',
    'crypto',
    'cash',
    'check',
    'card',
    'p2p',
    'crypto_atm',
    'cash_courier',
    'overnight_mail',
    'credit_card',
    'other',
    'unknown',
    'none',
  };

  static const amountBands = {
    'under_500',
    '500_5000',
    '5000_50000',
    'over_50000',
    'unknown',
  };

  static const outcomes = {'stopped', 'postponed', 'continued'};
}

/// A typology id as a counters `scam_type`: no match is `none`, an id
/// the schema does not know is `other`.
String counterScamType(String? typologyId) {
  if (typologyId == null || typologyId.isEmpty) return 'none';
  return CounterContract.scamTypes.contains(typologyId) ? typologyId : 'other';
}

/// An engine/app rail name (`giftCard`, `cashCourier`, ...) as a
/// counters `rail` (`gift_card`, `cash_courier`, ...). Unknown names
/// become `other`; a missing rail is `unknown`.
String counterRail(String? railName) {
  if (railName == null || railName.isEmpty) return 'unknown';
  final snake = railName.replaceAllMapped(
    RegExp(r'[A-Z]'),
    (m) => '_${m[0]!.toLowerCase()}',
  );
  return CounterContract.rails.contains(snake) ? snake : 'other';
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
    final configured = settings.countersBackendUrl.trim();
    final base = serverBaseUri(
      configured.isNotEmpty ? configured : defaultCountersUrl,
    );
    if (base == null) return; // none configured, or not https
    try {
      await _sender(endpointUri(base, '/v1/counters'), event.toJson());
    } catch (_) {
      // Fire-and-forget: counters must never affect the app.
    }
  }
}
