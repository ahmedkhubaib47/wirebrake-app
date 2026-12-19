import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/services/brake_policy.dart';
import 'package:wirebrake/core/services/counters.dart';
import 'package:wirebrake/core/services/endpoint.dart';
import 'package:wirebrake/features/brake/brake_screen.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// Mirrors backend/tests/test_counters_contract.py: every value the app
/// can put in a counter event must be accepted by the backend schema in
/// data/counters_contract.json. Before this test existed, the app sent
/// amount bands and rail names the backend rejected with 422, and the
/// fire-and-forget client dropped those events without a trace.
void main() {
  final contract =
      jsonDecode(File('../data/counters_contract.json').readAsStringSync())
          as Map<String, dynamic>;
  Set<String> values(String key) =>
      (contract[key] as List).cast<String>().toSet();

  test('app contract sets equal the shared contract file', () {
    expect(CounterContract.scamTypes, values('scam_type'));
    expect(CounterContract.rails, values('rail'));
    expect(CounterContract.amountBands, values('amount_band'));
    expect(CounterContract.outcomes, values('outcome'));
  });

  test('every amount band the app produces is in the contract', () {
    for (final amount in [
      null,
      -1.0,
      0.0,
      1.0,
      499.99,
      500.0,
      4999.0,
      5000.0,
      49999.0,
      50000.0,
      1e9,
    ]) {
      expect(values('amount_band'), contains(amountBand(amount)));
    }
  });

  test('every payment and brake rail maps to a specific contract rail', () {
    for (final type in PaymentType.values) {
      final rail = counterRail(type.name);
      expect(values('rail'), contains(rail));
      if (type != PaymentType.other) expect(rail, isNot('other'));
    }
    for (final rail in BrakeRail.values) {
      expect(values('rail'), contains(counterRail(rail.name)));
    }
    for (final rail in PaymentRail.values) {
      expect(values('rail'), contains(counterRail(rail.name)));
    }
    expect(counterRail(null), 'unknown');
    expect(counterRail('somethingNew'), 'other');
  });

  test('typology ids map to contract scam types', () {
    final engine = ScamEngine();
    const samples = [
      'Grandma it is me, I was arrested and need bail money, '
          'please do not tell mom',
      'This is your bank fraud department, your account is locked, '
          'read me the code we sent',
      'IRS notice: you owe back taxes and will be arrested today '
          'unless you pay with gift cards',
    ];
    for (final text in samples) {
      for (final match in engine.analyze(text).typologies) {
        expect(counterScamType(match.id), match.id);
      }
    }
    expect(counterScamType(null), 'none');
    expect(counterScamType('brand_new_typology'), 'other');
  });

  test('every event serializes with all required fields', () {
    final body = const CounterEvent(
      eventType: CounterEvents.verdictShown,
    ).toJson();
    expect(values('event_type'), contains(body['event_type']));
    expect(body['scam_type'], 'none');
    expect(body['rail'], 'unknown');
    expect(body['amount_band'], 'unknown');
  });

  test('app version constant matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(
      r'^version:\s*([0-9.]+)',
      multiLine: true,
    ).firstMatch(pubspec)!.group(1);
    expect(wireBrakeAppVersion, version);
  });

  group('server addresses', () {
    test('https is accepted', () {
      expect(
        serverBaseUri('https://api.example.org/')?.toString(),
        'https://api.example.org',
      );
    });

    test('plain http is refused outside local development', () {
      expect(serverBaseUri('http://api.example.org'), isNull);
      expect(
        serverBaseUri('http://10.0.2.2:8000', allowLocalHttp: false),
        isNull,
      );
      expect(
        serverBaseUri('http://10.0.2.2:8000', allowLocalHttp: true),
        isNotNull,
      );
    });

    test('credentials in the URL and junk are refused', () {
      expect(serverBaseUri('https://user:pw@api.example.org'), isNull);
      expect(serverBaseUri('not a url'), isNull);
      expect(serverBaseUri(''), isNull);
    });

    test('endpoint paths join cleanly', () {
      final base = serverBaseUri('https://api.example.org/wb')!;
      expect(
        endpointUri(base, '/v1/counters').toString(),
        'https://api.example.org/wb/v1/counters',
      );
    });
  });
}
