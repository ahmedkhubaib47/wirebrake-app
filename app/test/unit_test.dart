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

  group('brake cooling-off is amount-aware', () {
    test('under 1000 dollars waits 10 minutes', () {
      expect(coolingOffFor(50), const Duration(minutes: 10));
      expect(coolingOffFor(999), const Duration(minutes: 10));
      expect(coolingOffLabel(999), '10 minutes');
    });

    test('1000 to 10000 dollars waits 1 hour', () {
      expect(coolingOffFor(1000), const Duration(hours: 1));
      expect(coolingOffFor(9999), const Duration(hours: 1));
      expect(coolingOffLabel(5000), '1 hour');
    });

    test('10000 dollars and up waits overnight', () {
      expect(coolingOffFor(10000), const Duration(hours: 12));
      expect(coolingOffFor(250000), const Duration(hours: 12));
      expect(coolingOffLabel(10000), contains('overnight'));
    });

    test('every payment type has a plain-English warning', () {
      for (final type in PaymentType.values) {
        expect(paymentLabel(type), isNotEmpty);
        expect(paymentWarning(type).length, greaterThan(30));
      }
      expect(brakeChecklist.length, 4);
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
      expect(riskLabel(RiskLevel.low), contains('low risk'));
      expect(riskLabel(RiskLevel.suspicious), 'Suspicious');
      expect(riskLabel(RiskLevel.danger), contains('Danger'));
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
