import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  final policy = BrakePolicy.defaultPolicy;

  group('expected loss arithmetic', () {
    test('EL = probability x amount x irreversibility', () {
      final d = policy.evaluate(0.5, 1000, BrakeRail.wire);
      expect(d.expectedLoss, closeTo(0.5 * 1000 * 0.9, 1e-9));
      expect(d.irreversibility, 0.9);
      expect(d.policyVersion, '0.3.0');
    });

    test('task-specified rail weights', () {
      expect(policy.irreversibility[BrakeRail.cashCourier], 1.0);
      expect(policy.irreversibility[BrakeRail.crypto], 1.0);
      expect(policy.irreversibility[BrakeRail.giftCard], 0.95);
      expect(policy.irreversibility[BrakeRail.wire], 0.9);
      expect(policy.irreversibility[BrakeRail.p2p], 0.85);
      expect(policy.irreversibility[BrakeRail.creditCard], 0.4);
    });

    test('same payment, safer rail, lower expected loss', () {
      final gift = policy.evaluate(0.9, 1000, BrakeRail.giftCard);
      final card = policy.evaluate(0.9, 1000, BrakeRail.creditCard);
      expect(gift.expectedLoss, greaterThan(card.expectedLoss!));
      expect(gift.frictionLevel, greaterThan(card.frictionLevel));
    });
  });

  group('friction levels across amounts, rails, probabilities', () {
    // Thresholds: L1 >= $50, L2 >= $500, L3 >= $5,000 expected loss.
    final cases = <(double, double, BrakeRail, int)>[
      (0.05, 100, BrakeRail.creditCard, 0), // EL 2
      (0.2, 100, BrakeRail.wire, 0), // EL 18
      (0.5, 200, BrakeRail.wire, 1), // EL 90
      (0.9, 500, BrakeRail.giftCard, 1), // EL 427.5
      (0.95, 3000, BrakeRail.wire, 2), // EL 2565: typical scam
      (0.95, 3000, BrakeRail.creditCard, 2), // EL 1140
      (0.95, 10000, BrakeRail.wire, 3), // EL 8550
      (0.1, 50000, BrakeRail.wire, 2), // EL 4500: huge amount, low p
      (1.0, 10, BrakeRail.cashCourier, 0), // EL 10: certain scam, tiny
      (0.65, 1000, BrakeRail.p2p, 2), // EL 552.5
      (0.35, 200, BrakeRail.crypto, 1), // EL 70
    ];
    for (final (p, amount, rail, level) in cases) {
      test('p=$p amount=$amount rail=${rail.name} -> level $level', () {
        expect(policy.evaluate(p, amount, rail).frictionLevel, level);
      });
    }

    test('threshold boundaries are inclusive upward', () {
      // crypto weight 1.0 and p=1 make EL == amount.
      expect(policy.evaluate(1, 49.99, BrakeRail.crypto).frictionLevel, 0);
      expect(policy.evaluate(1, 50, BrakeRail.crypto).frictionLevel, 1);
      expect(policy.evaluate(1, 500, BrakeRail.crypto).frictionLevel, 2);
      expect(policy.evaluate(1, 5000, BrakeRail.crypto).frictionLevel, 3);
    });

    test('actions grow with level; level 0 has none', () {
      expect(policy.evaluate(0.01, 10, BrakeRail.wire).actions, isEmpty);
      final l1 = policy.evaluate(0.5, 200, BrakeRail.wire);
      final l3 = policy.evaluate(0.95, 10000, BrakeRail.wire);
      expect(l1.actions, contains('pause_and_recheck_payee'));
      expect(l3.actions, contains('cooling_off_overnight'));
      expect(l3.actions, contains('tell_trusted_contact'));
      expect(l3.actions.length, greaterThan(l1.actions.length));
    });

    test('never blocks, at any level', () {
      for (final amount in [0.0, 100.0, 100000.0]) {
        expect(policy.evaluate(1, amount, BrakeRail.crypto).blocksPayment,
            isFalse);
      }
      expect(policy.evaluate(1, null, BrakeRail.crypto).blocksPayment, isFalse);
    });
  });

  group('monotonicity', () {
    test('level and EL non-decreasing in probability', () {
      var prevLevel = -1;
      var prevEl = -1.0;
      for (var i = 0; i <= 100; i++) {
        final d = policy.evaluate(i / 100, 2000, BrakeRail.wire);
        expect(d.frictionLevel, greaterThanOrEqualTo(prevLevel));
        expect(d.expectedLoss, greaterThanOrEqualTo(prevEl));
        prevLevel = d.frictionLevel;
        prevEl = d.expectedLoss!;
      }
    });

    test('level and EL non-decreasing in amount', () {
      var prevLevel = -1;
      var prevEl = -1.0;
      for (final amount in [
        0.0,
        1.0,
        10.0,
        50.0,
        100.0,
        500.0,
        1000.0,
        5000.0,
        50000.0,
        1000000.0
      ]) {
        final d = policy.evaluate(0.6, amount, BrakeRail.giftCard);
        expect(d.frictionLevel, greaterThanOrEqualTo(prevLevel));
        expect(d.expectedLoss, greaterThanOrEqualTo(prevEl));
        prevLevel = d.frictionLevel;
        prevEl = d.expectedLoss!;
      }
    });

    test('level non-decreasing in rail irreversibility', () {
      final byWeight = BrakeRail.values.toList()
        ..sort((a, b) =>
            policy.irreversibility[a]!.compareTo(policy.irreversibility[b]!));
      var prevLevel = -1;
      for (final rail in byWeight) {
        final d = policy.evaluate(0.8, 400, rail);
        expect(d.frictionLevel, greaterThanOrEqualTo(prevLevel),
            reason: rail.name);
        prevLevel = d.frictionLevel;
      }
    });
  });

  group('edge cases', () {
    test('zero amount: EL 0, level 0, even at p=1', () {
      final d = policy.evaluate(1, 0, BrakeRail.cashCourier);
      expect(d.expectedLoss, 0);
      expect(d.frictionLevel, 0);
      expect(d.actions, isEmpty);
    });

    test('zero probability: EL 0, level 0, even for huge amounts', () {
      final d = policy.evaluate(0, 1000000, BrakeRail.wire);
      expect(d.expectedLoss, 0);
      expect(d.frictionLevel, 0);
    });

    test('unknown rail uses conservative 0.80 weight', () {
      final d = policy.evaluate(0.5, 1000);
      expect(d.rail, BrakeRail.unknown);
      expect(d.irreversibility, 0.8);
      expect(d.expectedLoss, closeTo(400, 1e-9));
    });

    test('unrecognized rail name evaluates as unknown, never throws', () {
      final d = policy.evaluateNamed(0.5, 1000, 'carrier pigeon');
      expect(d.rail, BrakeRail.unknown);
      expect(policy.evaluateNamed(0.5, 1000, null).rail, BrakeRail.unknown);
      expect(policy.evaluateNamed(0.5, 1000, 'gift card').rail,
          BrakeRail.giftCard);
      expect(policy.evaluateNamed(0.5, 1000, 'Zelle').rail, BrakeRail.p2p);
      expect(policy.evaluateNamed(0.5, 1000, 'credit_card').rail,
          BrakeRail.creditCard);
    });

    test('extracted PaymentRail maps across, null -> unknown', () {
      expect(policy.evaluatePaymentRail(0.5, 100, PaymentRail.giftCard).rail,
          BrakeRail.giftCard);
      expect(
          policy.evaluatePaymentRail(0.5, 100, null).rail, BrakeRail.unknown);
    });

    test('unknown amount: probability fallback, capped at level 2', () {
      expect(policy.evaluate(0.1, null, BrakeRail.wire).frictionLevel, 0);
      expect(policy.evaluate(0.5, null, BrakeRail.wire).frictionLevel, 1);
      final d = policy.evaluate(0.99, null, BrakeRail.wire);
      expect(d.frictionLevel, 2);
      expect(d.expectedLoss, isNull);
      expect(d.amountKnown, isFalse);
      expect(d.actions, contains('ask_amount'));
    });

    test('probability is clamped to 0..1', () {
      expect(policy.evaluate(1.7, 100, BrakeRail.crypto).probability, 1);
      expect(policy.evaluate(-0.2, 100, BrakeRail.crypto).probability, 0);
      expect(policy.evaluate(1.7, 100, BrakeRail.crypto).expectedLoss, 100);
    });

    test('invalid inputs throw', () {
      expect(() => policy.evaluate(double.nan, 100), throwsArgumentError);
      expect(() => policy.evaluate(0.5, -1), throwsArgumentError);
      expect(() => policy.evaluate(0.5, double.nan), throwsArgumentError);
      expect(() => policy.evaluate(0.5, double.infinity), throwsArgumentError);
    });
  });

  group('policy JSON', () {
    test('data/brake_policy.json matches the embedded default policy', () {
      // dart test runs from engine/, so ../data is the repo data dir.
      final file = File('../data/brake_policy.json');
      expect(file.existsSync(), isTrue,
          reason: 'run engine tests from the repo checkout');
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      expect(json['policy_version'], '0.3.0');
      expect(json['blocks_payment'], isFalse);
      expect(json['assumptions'], contains('STARTING ASSUMPTIONS'));

      final fromFile = BrakePolicy.fromJson(json);
      expect(fromFile.policyVersion, policy.policyVersion);
      expect(fromFile.expectedLossThresholds, policy.expectedLossThresholds);
      expect(fromFile.unknownAmountProbabilityThresholds,
          policy.unknownAmountProbabilityThresholds);
      for (final rail in BrakeRail.values) {
        expect(fromFile.irreversibility[rail], policy.irreversibility[rail],
            reason: rail.name);
      }
      for (var level = 0; level <= 3; level++) {
        expect(fromFile.actionsByLevel[level], policy.actionsByLevel[level],
            reason: 'level $level');
      }
      // And the two policies decide identically on a grid.
      for (final p in [0.0, 0.2, 0.5, 0.9, 1.0]) {
        for (final amount in <double?>[null, 0, 100, 3000]) {
          for (final rail in BrakeRail.values) {
            expect(fromFile.evaluate(p, amount, rail).frictionLevel,
                policy.evaluate(p, amount, rail).frictionLevel);
          }
        }
      }
    });

    test('toJson round-trips through fromJson', () {
      final roundTripped = BrakePolicy.fromJson(policy.toJson());
      expect(roundTripped.toJson(), policy.toJson());
    });

    test('corrupt policy JSON is rejected', () {
      final good = policy.toJson();

      final badRail = jsonDecode(jsonEncode(good)) as Map<String, dynamic>;
      (badRail['rail_irreversibility'] as Map)['telepathy'] = 0.5;
      expect(() => BrakePolicy.fromJson(badRail), throwsArgumentError);

      final missingRail = jsonDecode(jsonEncode(good)) as Map<String, dynamic>;
      (missingRail['rail_irreversibility'] as Map).remove('wire');
      expect(() => BrakePolicy.fromJson(missingRail), throwsArgumentError);

      final badThresholds =
          jsonDecode(jsonEncode(good)) as Map<String, dynamic>;
      badThresholds['expected_loss_thresholds_usd'] = [250, 25, 2500];
      expect(() => BrakePolicy.fromJson(badThresholds), throwsArgumentError);

      final badWeight = jsonDecode(jsonEncode(good)) as Map<String, dynamic>;
      (badWeight['rail_irreversibility'] as Map)['wire'] = 1.5;
      expect(() => BrakePolicy.fromJson(badWeight), throwsArgumentError);

      expect(() => BrakePolicy.fromJson({}), throwsArgumentError);
    });
  });
}
