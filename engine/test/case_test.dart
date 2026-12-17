import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  final engine = ScamEngine();
  final day0 = DateTime.utc(2026, 12, 1);

  CaseMessage msg(String text, int dayOffset) =>
      CaseMessage(text: text, date: day0.add(Duration(days: dayOffset)));

  ScamStage stageOf(String text) => detectStage(text, engine.analyze(text));

  group('stage detection', () {
    test('new-number greeting is first contact', () {
      expect(
        stageOf('Hi Grandma, it is me. I lost my phone, this is my new '
            'number. How are you?'),
        ScamStage.firstContact,
      );
    });

    test('affection and trust talk is trust building', () {
      expect(
        stageOf('My dear friend, I love you and I have been praying for '
            'you. Trust me, God bless you.'),
        ScamStage.trustBuilding,
      );
    });

    test('accident and jail without a request is crisis', () {
      expect(
        stageOf('I was in a car accident and now I am in jail. '
            'I am so scared.'),
        ScamStage.crisisOrOpportunity,
      );
    });

    test('guaranteed returns is crisis or opportunity', () {
      expect(
        stageOf('Our trading app gives guaranteed returns. '
            'Members double your money every month, risk-free.'),
        ScamStage.crisisOrOpportunity,
      );
    });

    test('payment request beats secrecy and urgency in same message', () {
      expect(
        stageOf('Please send \$2,000 by wire transfer right now and '
            'do not tell anyone.'),
        ScamStage.paymentRequest,
      );
    });

    test('secrecy and urgency without payment is secrecy or urgency', () {
      expect(
        stageOf('Do not tell anyone about this. Keep it between us '
            'and act now.'),
        ScamStage.secrecyOrUrgency,
      );
    });

    test('recovery offer beats the fee request inside it', () {
      expect(
        stageOf('We can recover your lost funds from the scam. '
            'Pay a small fee first and we will get your money back.'),
        ScamStage.recoveryOffer,
      );
    });

    test('every stage has a plain-English label', () {
      for (final stage in ScamStage.values) {
        expect(stage.label, isNotEmpty);
        expect(stage.label, isNot(contains('_')));
      }
    });
  });

  group('analyzeCase', () {
    test('empty case scores zero with no red message', () {
      final analysis = analyzeCase([], now: day0);
      expect(analysis.caseScore, 0);
      expect(analysis.level, RiskLevel.low);
      expect(analysis.firstRedIndex, isNull);
      expect(analysis.stageSequence, isEmpty);
      expect(analysis.messages, isEmpty);
    });

    test('canonical sequence earns the ordered-stage bonus', () {
      final analysis = analyzeCase(
        [
          msg(
              'Hi Grandma, it is me. I lost my phone, this is my new '
              'number.',
              0),
          msg('My dear friend, I love you. Trust me, God bless you.', 2),
          msg('I was in a car accident and now I am in jail.', 3),
          msg(
              'Please send \$2,000 by wire transfer for bail right now '
              'and do not tell Mom.',
              4),
        ],
        now: day0.add(const Duration(days: 4)),
      );
      expect(analysis.stageSequence, [
        ScamStage.firstContact,
        ScamStage.trustBuilding,
        ScamStage.crisisOrOpportunity,
        ScamStage.paymentRequest,
      ]);
      expect(analysis.orderedStageCount, 4);
      expect(
        analysis.bonusApplied,
        closeTo(3 * caseStageBonusPerStep, 1e-9),
      );
      expect(
        analysis.caseScore,
        closeTo(
          (analysis.decayedMaxScore + analysis.bonusApplied).clamp(0.0, 0.99),
          1e-9,
        ),
      );
      expect(analysis.level, RiskLevel.danger);
      expect(analysis.firstRedIndex, 3);
    });

    test('messages are sorted by date before analysis', () {
      final analysis = analyzeCase(
        [
          msg('Please send \$2,000 by wire transfer right now.', 4),
          msg('Hi Grandma, it is me, this is my new number.', 0),
        ],
        now: day0.add(const Duration(days: 4)),
      );
      expect(analysis.messages.first.date, day0);
      expect(analysis.stageSequence.first, ScamStage.firstContact);
    });

    test('out-of-order stages earn no bonus', () {
      final analysis = analyzeCase(
        [
          msg('Please send \$2,000 by wire transfer right now.', 0),
          msg('Hi Grandma, it is me, this is my new number.', 1),
        ],
        now: day0.add(const Duration(days: 1)),
      );
      expect(analysis.orderedStageCount, 1);
      expect(analysis.bonusApplied, 0);
    });

    test('stages spread beyond 14 days earn no bonus', () {
      final analysis = analyzeCase(
        [
          msg('Hi Grandma, it is me, this is my new number.', 0),
          msg('Please send \$2,000 by wire transfer right now.', 20),
        ],
        now: day0.add(const Duration(days: 20)),
      );
      expect(analysis.orderedStageCount, 1);
      expect(analysis.bonusApplied, 0);
    });

    test('repeated same stage does not stack the bonus', () {
      final analysis = analyzeCase(
        [
          msg('Please send \$500 by wire transfer right now.', 0),
          msg('Please send \$700 by wire transfer right now.', 1),
          msg('Please send \$900 by wire transfer right now.', 2),
        ],
        now: day0.add(const Duration(days: 2)),
      );
      expect(analysis.orderedStageCount, 1);
      expect(analysis.bonusApplied, 0);
      expect(analysis.stageSequence, [ScamStage.paymentRequest]);
    });

    test('old messages decay toward half weight, never zero', () {
      expect(caseDecayFactor(day0, day0), 1);
      final twoWeeks = caseDecayFactor(
        day0,
        day0.add(const Duration(days: 14)),
      );
      expect(twoWeeks, inInclusiveRange(0.85, 0.95));
      final sixMonths = caseDecayFactor(
        day0,
        day0.add(const Duration(days: 180)),
      );
      expect(sixMonths, inInclusiveRange(0.5, 0.6));
      // Future-dated messages are not boosted.
      expect(caseDecayFactor(day0.add(const Duration(days: 5)), day0), 1);
    });

    test('an old danger message alone scores lower than a fresh one', () {
      const text = 'This is the IRS. Pay today with gift cards or a '
          'warrant will be issued for your arrest. Do not tell anyone.';
      final fresh = analyzeCase([msg(text, 0)], now: day0);
      final old = analyzeCase(
        [msg(text, 0)],
        now: day0.add(const Duration(days: 180)),
      );
      expect(old.caseScore, lessThan(fresh.caseScore));
      expect(old.caseScore, greaterThan(0));
      // The message itself still turned red when it arrived.
      expect(old.firstRedIndex, 0);
    });

    test('bonus is capped however large the per-step value', () {
      final analysis = analyzeCase(
        [
          msg('Hi Grandma, it is me, this is my new number.', 0),
          msg('Please send \$2,000 by wire transfer right now.', 1),
        ],
        now: day0.add(const Duration(days: 1)),
        bonusPerStep: 10,
      );
      expect(analysis.bonusApplied, caseStageBonusCap);
      expect(analysis.caseScore, lessThanOrEqualTo(0.99));
    });

    test('ordinary family chat stays low', () {
      final analysis = analyzeCase(
        [
          msg(
              'Hi Mom, dinner on Sunday still good? I will bring '
              'dessert.',
              0),
          msg('The kids loved the photos. See you at six.', 2),
        ],
        now: day0.add(const Duration(days: 2)),
      );
      expect(analysis.level, RiskLevel.low);
      expect(analysis.firstRedIndex, isNull);
    });
  });

  group('CaseMessage JSON', () {
    test('round-trips text, date, score, hits, typologies, stage', () {
      final original = CaseMessage.fromAnalysis(
        'Please send \$2,000 by wire transfer right now.',
        day0,
        engine.analyze('Please send \$2,000 by wire transfer right now.'),
      );
      final restored = CaseMessage.fromJson(original.toJson());
      expect(restored.text, original.text);
      expect(restored.date, original.date);
      expect(restored.score, original.score);
      expect(restored.hits, original.hits);
      expect(restored.typologyIds, original.typologyIds);
      expect(restored.stage, ScamStage.paymentRequest);
    });

    test('tolerates missing and unknown fields', () {
      final restored = CaseMessage.fromJson({
        'text': 'hello',
        'hits': ['notARealSignal'],
        'stage': 'notAStage',
      });
      expect(restored.text, 'hello');
      expect(restored.hits, isEmpty);
      expect(restored.stage, isNull);
    });
  });
}
