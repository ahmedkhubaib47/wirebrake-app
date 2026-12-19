import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/services/engine_service.dart';
import 'package:wirebrake/core/widgets/common.dart';
import 'package:wirebrake/features/brake/brake_screen.dart';
import 'package:wirebrake/features/drills/drills_screen.dart';
import 'package:wirebrake/features/family/family_screen.dart';
import 'package:wirebrake/features/recovery/recovery_screen.dart';
import 'package:wirebrake/features/safeword/safeword_screen.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('engine loads ML weights asset (or falls back to rules)', () async {
    final engine = await loadEngine();
    final result = engine.analyze(
      'URGENT: your bank account is locked. Buy gift cards and send '
      'the codes now, do not tell anyone.',
      amountUsd: 2000,
    );
    expect(result.level, isNot(RiskLevel.low));
    expect(result.hits, isNotEmpty);
  });

  group('brake policy friction levels', () {
    test('loss-weighted levels from the engine policy', () {
      final policy = BrakePolicy.defaultPolicy;
      // Low expected loss: note only.
      expect(policy.evaluate(0.1, 50, BrakeRail.creditCard).frictionLevel, 0);
      // $500 wire at cautious-middle risk: level 1 checklist.
      expect(policy.evaluate(0.5, 500, BrakeRail.wire).frictionLevel, 1);
      // $5,000 wire: level 2 cooling-off.
      expect(policy.evaluate(0.5, 5000, BrakeRail.wire).frictionLevel, 2);
      // $20,000 cash courier at high risk: level 3 strong brake.
      expect(
        policy.evaluate(0.9, 20000, BrakeRail.cashCourier).frictionLevel,
        3,
      );
      // The brake never blocks.
      expect(
        policy.evaluate(1, 100000, BrakeRail.crypto).blocksPayment,
        isFalse,
      );
    });

    test('every payment type has a plain-English warning', () {
      for (final type in PaymentType.values) {
        expect(paymentLabel(type), isNotEmpty);
        expect(paymentWarning(type).length, greaterThan(30));
        // Every manual rail maps to a policy rail weight.
        expect(BrakeRail.fromName(type.name).name, type.name);
      }
      expect(brakeQuestions.length, 3);
    });
  });

  group('drills', () {
    test('at least 8 practice scenarios, all labeled PRACTICE', () {
      expect(drills.length, greaterThanOrEqualTo(8));
      for (final drill in drills) {
        expect(drill.message, contains('PRACTICE'));
        expect(drill.options.length, greaterThanOrEqualTo(3));
        expect(
          drill.correctIndex,
          inInclusiveRange(0, drill.options.length - 1),
        );
        expect(drill.warningSigns, isNotEmpty);
        expect(drill.explanation, isNotEmpty);
      }
    });
  });

  group('recovery playbooks', () {
    test('five playbooks with concrete steps', () {
      expect(playbooks.length, 5);
      for (final playbook in playbooks) {
        expect(playbook.steps.length, greaterThanOrEqualTo(3));
      }
    });
  });

  group('family alert text', () {
    test('carries level and time, never message content', () {
      final text = composeAlertText(
        level: 'danger',
        at: DateTime(2026, 12, 16, 14, 30),
      );
      expect(text, contains('DANGER'));
      expect(text, contains('Dec 16'));
      expect(text, contains('not sent any money'));
    });

    test('suspicious level is worded plainly', () {
      final text = composeAlertText(
        level: 'suspicious',
        at: DateTime(2026, 1, 2, 9, 5),
      );
      expect(text, contains('SUSPICIOUS'));
    });
  });

  group('safe word fridge card', () {
    test('states the rules without any safe word', () {
      final card = fridgeCardText();
      expect(card, contains('safe word'));
      expect(card, contains('Never text or email the safe word'));
      expect(card, contains('call them back'));
      expect(callbackLadderSteps.length, greaterThanOrEqualTo(5));
    });
  });

  group('plain-English labels', () {
    test('every signal type has a label', () {
      for (final type in SignalType.values) {
        expect(signalLabel(type), isNotEmpty);
      }
    });

    test('risk labels are calm and clear', () {
      expect(riskLabel(RiskLevel.low), 'No clear signs found');
      expect(riskLabel(RiskLevel.suspicious), 'Check before you act');
      expect(riskLabel(RiskLevel.danger), 'Stop and verify');
    });
  });

  group('backend second opinion degrades gracefully', () {
    test('empty URL returns null', () async {
      final verdict = await BackendClient().check(
        baseUrl: '',
        apiKey: '',
        text: 'hello',
      );
      expect(verdict, isNull);
    });

    test('invalid URL returns null instead of throwing', () async {
      final verdict = await BackendClient().check(
        baseUrl: 'not a url',
        apiKey: 'key',
        text: 'hello',
      );
      expect(verdict, isNull);
    });

    test('unreachable server returns null', () async {
      final verdict = await BackendClient().check(
        baseUrl: 'http://127.0.0.1:1',
        apiKey: '',
        text: 'hello',
      );
      expect(verdict, isNull);
    });
  });
}
