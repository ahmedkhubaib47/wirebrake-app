import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wirebrake/core/services/brake_policy.dart';
import 'package:wirebrake/core/services/counters.dart';
import 'package:wirebrake/core/storage/storage.dart';
import 'package:wirebrake/features/recovery/incident_report.dart';
import 'package:wirebrake/features/recovery/recovery_steps.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('brake policy asset', () {
    test('asset parses with engine parser and matches defaults', () async {
      final policy = await loadBrakePolicy();
      expect(policy.policyVersion, '0.3.0');
      expect(
        policy.irreversibility[BrakeRail.cashCourier],
        BrakePolicy.defaultPolicy.irreversibility[BrakeRail.cashCourier],
      );
      expect(policy.irreversibility[BrakeRail.giftCard], 0.95);
      expect(policy.irreversibility[BrakeRail.wire], 0.9);
      expect(policy.irreversibility[BrakeRail.p2p], 0.85);
      expect(policy.irreversibility[BrakeRail.creditCard], 0.4);
      expect(policy.irreversibility[BrakeRail.crypto], 1.0);
    });

    test('amount bands are coarse', () {
      expect(amountBand(null), 'unknown');
      expect(amountBand(50), 'under_500');
      expect(amountBand(500), '500_5000');
      expect(amountBand(5000), '5000_50000');
      expect(amountBand(50000), 'over_50000');
    });
  });

  group('anonymous counters', () {
    test('off by default: nothing is sent', () async {
      var sent = 0;
      final service = CounterService(sender: (uri, body) async => sent++);
      await service.record(
        const AppSettings(countersBackendUrl: 'https://example.org'),
        const CounterEvent(eventType: CounterEvents.verdictShown),
      );
      expect(sent, 0);
      expect(const AppSettings().shareAnonymousCounts, isFalse);
    });

    test('opt-in sends only schema fields to /v1/counters', () async {
      Uri? seenUri;
      Map<String, dynamic>? seenBody;
      final service = CounterService(
        sender: (uri, body) async {
          seenUri = uri;
          seenBody = body;
        },
      );
      await service.record(
        const AppSettings(
          shareAnonymousCounts: true,
          countersBackendUrl: 'https://example.org/',
        ),
        CounterEvent(
          eventType: CounterEvents.brakeOutcome,
          frictionLevel: 2,
          scamType: 'government_impersonation',
          amountUsd: 5432,
          rail: 'wire',
          outcome: 'stopped',
          at: DateTime(2026, 12, 16, 23, 59),
        ),
      );
      expect(seenUri.toString(), 'https://example.org/v1/counters');
      expect(seenBody!.keys.toSet(), {
        'event_type',
        'friction_level',
        'scam_type',
        'amount_band',
        'rail',
        'outcome',
        'app_version',
        'policy_version',
        'date',
      });
      expect(seenBody!['amount_band'], '5000_50000');
      expect(seenBody!['date'], '2026-12-16');
      expect(jsonEncode(seenBody), isNot(contains('5432')));
    });

    test('backend failure is swallowed', () async {
      final service = CounterService(
        sender: (uri, body) async => throw Exception('down'),
      );
      await service.record(
        const AppSettings(
          shareAnonymousCounts: true,
          countersBackendUrl: 'https://example.org',
        ),
        const CounterEvent(eventType: CounterEvents.recoveryStarted),
      );
    });
  });

  group('brake outcome storage', () {
    test('outcome recorded locally with band, not exact amount', () async {
      SharedPreferences.setMockInitialValues({});
      final store = LocalStore(await SharedPreferences.getInstance());
      await store.recordBrakeOutcome(
        BrakeOutcomeRecord(
          at: DateTime(2026, 12, 16),
          outcome: 'stopped',
          frictionLevel: 3,
          rail: 'cashCourier',
          amountBand: amountBand(20000),
        ),
      );
      final outcomes = store.loadBrakeOutcomes();
      expect(outcomes.length, 1);
      expect(outcomes.single.outcome, 'stopped');
      expect(outcomes.single.amountBand, '5000_50000');
    });
  });

  group('recovery steps data', () {
    test('every rail has urgent-first steps plus everyone steps', () async {
      final data = await loadRecoverySteps();
      expect(data.lastChecked, '2026-12-25');
      for (final rail in [
        'wire',
        'p2p',
        'giftCard',
        'crypto',
        'cryptoAtm',
        'cashCourier',
        'creditCard',
      ]) {
        final steps = data.stepsForRail(rail);
        expect(steps.first.urgent, isTrue, reason: rail);
        expect(
          steps.map((s) => s.id),
          containsAll(['everyone_ftc', 'everyone_ic3']),
          reason: rail,
        );
        for (final step in steps) {
          expect(step.sourceUrl, startsWith('https://'), reason: step.id);
          expect(step.lastChecked, startsWith('2026-12-'), reason: step.id);
        }
      }
      final giftCard = data.stepsForRail('giftCard');
      expect(giftCard.first.id, 'giftcard_freeze');
      final everyone = data.byRail['everyone']!;
      expect(
        everyone.firstWhere((s) => s.id == 'everyone_elder_hotline').phone,
        '1-833-372-8311',
      );
      expect(
        everyone.firstWhere((s) => s.id == 'everyone_aarp').phone,
        '1-877-908-3360',
      );
    });

    test('asset JSON carries Give an Hour wording-pending note', () async {
      final raw = await rootBundle.loadString('assets/recovery_steps.json');
      expect(raw, contains('Give an Hour'));
      expect(raw, contains('wording approval pending'));
    });
  });

  group('incident report PDF', () {
    test('generates a real PDF on-device', () async {
      final bytes = await buildIncidentReportPdf(
        IncidentReportData(
          railLabel: 'Wire transfer',
          paidAt: DateTime(2026, 12, 16, 10, 30),
          amount: '\$5,000',
          payee: 'Unknown account',
          transactionIds: 'TXN-123',
          callReferenceNumbers: 'REF-456',
          timeline: 'Caller claimed to be the bank.',
        ),
      );
      expect(bytes.length, greaterThan(500));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });
}
