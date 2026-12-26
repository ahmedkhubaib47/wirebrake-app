import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  final engine = ScamEngine();

  const grandparentScam = 'Hi Grandma, it is me, I lost my phone. I am '
      'in jail and need \$2,000 by wire transfer for bail right now. '
      'Please do not tell Mom.';

  group('traffic light', () {
    test('classic multi-signal scam is danger', () {
      final result = engine.analyze(grandparentScam);
      expect(result.level, RiskLevel.danger);
      expect(result.score, greaterThanOrEqualTo(ScamEngine.dangerThreshold));
      expect(result.headline, 'This looks like a scam');
    });

    test('a few warning signs are suspicious', () {
      final result =
          engine.analyze("Please don't tell anyone, send the money right now.");
      expect(result.level, RiskLevel.suspicious);
      expect(
          result.score,
          inInclusiveRange(
              ScamEngine.suspiciousThreshold, ScamEngine.dangerThreshold));
      expect(result.headline, 'Be careful — warning signs found');
    });

    test('ordinary message is low', () {
      final result = engine
          .analyze('Hi Mom, Sunday lunch is at one. I will bring the salad and '
              'pick you up at noon. Love, Sarah');
      expect(result.level, RiskLevel.low);
      expect(result.score, lessThan(ScamEngine.suspiciousThreshold));
      expect(result.headline, 'I can’t tell if this is safe');
    });

    test('level always agrees with score thresholds (no amount)', () {
      final corpus = [
        '',
        'hello',
        'Send money.',
        "Don't tell anyone, act now, send gift cards immediately.",
        'Your account has been locked, verify at bit.ly/abc now.',
        'Thanks for the birthday card, see you soon.',
        grandparentScam,
      ];
      for (final text in corpus) {
        final r = engine.analyze(text);
        final expected = r.score >= ScamEngine.dangerThreshold
            ? RiskLevel.danger
            : r.score >= ScamEngine.suspiciousThreshold
                ? RiskLevel.suspicious
                : RiskLevel.low;
        expect(r.level, expected, reason: text);
        expect(r.score, inInclusiveRange(0.0, 1.0));
      }
    });

    test('repeating one cue cannot manufacture danger alone', () {
      final result = engine
          .analyze('Urgent urgent urgent! Act now, right now, immediately, '
              'hurry, expires today, final notice!');
      expect(result.level, isNot(RiskLevel.danger));
    });
  });

  group('legitimate messages stay calm', () {
    test('legitimate urgent family message stays below danger', () {
      final result = engine
          .analyze("Mom, it's Sarah. I'm at the hospital with Dad, he fell in "
              "the garden. Please come when you can — no rush, he's stable "
              'and the doctors are with him. Call me on my usual number.');
      expect(result.level, isNot(RiskLevel.danger));
      expect(result.score, lessThan(0.35));
    });

    test('family member asking for a small amount is not danger', () {
      final result = engine
          .analyze('Hi Mom, urgent — my car broke down on the highway, can you '
              'send \$80 for a tow truck? Call me back, love you.');
      expect(result.level, isNot(RiskLevel.danger));
    });

    test('verified large payment description is not danger', () {
      final result = engine
          .analyze('I verified the account details by calling the firm on the '
              'number from their official website and matching them to my '
              'signed contract. There is no rush; I am planning ahead.');
      expect(result.level, RiskLevel.low);
    });
  });

  group('amount-aware escalation', () {
    const text = 'Please send the payment by wire transfer to this account.';
    test('large amount raises level and score', () {
      final small = engine.analyze(text, amountUsd: 50);
      final medium = engine.analyze(text, amountUsd: 1500);
      final large = engine.analyze(text, amountUsd: 25000);
      expect(small.level, RiskLevel.low);
      expect(medium.level, RiskLevel.suspicious);
      expect(large.level, RiskLevel.suspicious);
      expect(medium.score, greaterThan(small.score));
      expect(large.score, greaterThan(medium.score));
    });

    test('very large amount changes the guidance wording', () {
      final large = engine.analyze(text, amountUsd: 25000);
      expect(large.nextStep, contains('large amount'));
    });

    test('amount alone, with no money signal, does not raise score', () {
      final result =
          engine.analyze('Happy birthday, see you Sunday!', amountUsd: 50000);
      expect(result.score, 0.0);
      expect(result.level, RiskLevel.low);
      expect(result.nextStep, contains('large amount'));
    });

    test('danger plus large amount keeps brake guidance', () {
      final result = engine.analyze(grandparentScam, amountUsd: 20000);
      expect(result.level, RiskLevel.danger);
      expect(result.nextStep, contains('pause'));
      expect(result.nextStep, contains('safe word'));
      expect(result.nextStep, contains('trusted contact'));
    });
  });

  group('guidance wording', () {
    test('danger next step: pause, verify, alert trusted contact', () {
      final result = engine.analyze(grandparentScam);
      expect(result.nextStep.toLowerCase(), contains('pause'));
      expect(result.nextStep, contains('safe word'));
      expect(result.nextStep, contains('trusted contact'));
      expect(result.nextStep, contains('do not send money'));
    });

    test('low next step never claims proof of safety', () {
      final result = engine.analyze('See you at church on Sunday.');
      expect(result.level, RiskLevel.low);
      expect(result.nextStep, contains('does not prove'));
    });

    test('suspicious next step says verify independently', () {
      final result = engine.analyze(
          "Don't tell anyone, send the money right now, it is urgent.");
      expect(result.level, RiskLevel.suspicious);
      expect(result.nextStep, contains('Pause'));
      expect(result.nextStep, contains('on a number you already have'));
    });
  });

  group('edge cases', () {
    test('empty text', () {
      final result = engine.analyze('');
      expect(result.score, 0.0);
      expect(result.level, RiskLevel.low);
      expect(result.hits, isEmpty);
      expect(result.typologies, isEmpty);
      expect(result.nextStep, contains('does not prove'));
    });

    test('whitespace and very short text', () {
      for (final text in ['   ', 'hi', 'ok', '?']) {
        final result = engine.analyze(text);
        expect(result.level, RiskLevel.low, reason: text);
        expect(result.score, lessThan(0.35));
      }
    });

    test('deterministic: same input, same verdict', () {
      final a = engine.analyze(grandparentScam, amountUsd: 2000);
      final b = engine.analyze(grandparentScam, amountUsd: 2000);
      expect(a.score, b.score);
      expect(a.level, b.level);
      expect(a.hits.length, b.hits.length);
    });

    test('long benign text stays low', () {
      final text = 'The garden club meets on Thursday for tea. ' * 300;
      final result = engine.analyze(text);
      expect(result.level, RiskLevel.low);
    });

    test('conversation transcript with several turns', () {
      final result = engine.analyze(
          'Caller: This is the fraud department at your bank. There is '
          'a suspicious transaction on your account.\n'
          'Caller: Do not hang up and do not call your branch. Move '
          'your money to a safe account right now and do not tell '
          'anyone, this is a confidential investigation.');
      expect(result.level, RiskLevel.danger);
      expect(
          result.typologies.any((t) => t.id == 'bank_impersonation'), isTrue);
    });
  });

  group('ML layer integration', () {
    final fixture = MlScorer.fromJson({
      'vocab': {'send': 0, 'money': 1, 'send money': 2, 'hello': 3},
      'idf': [1.5, 2.0, 2.5, 1.0],
      'coef': [0.8, 1.2, 1.5, -0.5],
      'intercept': -0.3,
      'sublinear_tf': true,
    });

    test('a few words are too little for the model (v6)', () {
      final loud = MlScorer.fromJson({
        'vocab': {'call': 0},
        'idf': [1.0],
        'coef': [0.0],
        'intercept': 4.0,
        'sublinear_tf': true,
      });
      for (final m in ['Call me now', 'Call when free', 'you free now?']) {
        expect(ScamEngine(mlScorer: loud).analyze(m).level, RiskLevel.low);
      }
    });

    test('ML can raise a score', () {
      final withMl = ScamEngine(mlScorer: fixture);
      const text = 'please send money today friend send';
      expect(
          withMl.analyze(text).score, greaterThan(engine.analyze(text).score));
    });

    test('blend is max(rules, ml): either layer alone can warn (v0.4)', () {
      // The v0.3 blend max(rules, 0.55*rules + 0.45*ml) suppressed ML
      // on short raw messages where rules barely fire; v0.4 takes the
      // max so a strong ML score warns on its own, a strong rules
      // score warns on its own, and agreement does not double-count.
      expect(ScamEngine.blendScore(0.0, 0.9), 0.9);
      expect(ScamEngine.blendScore(0.9, 0.0), 0.9);
      expect(ScamEngine.blendScore(0.6, 0.6), 0.6);
      expect(ScamEngine.blendScore(0.2, 0.5), 0.5);
      expect(ScamEngine.blendScore(0.5, 0.2), 0.5);
    });

    test('strong ML alone warns even when no rule fires', () {
      // Intercept-only scorer: ML probability ~0.88 for any text.
      final loudScorer = MlScorer.fromJson({
        'vocab': {'hello': 0},
        'idf': [1.0],
        'coef': [0.0],
        'intercept': 2.0,
        'sublinear_tf': true,
      });
      final result = ScamEngine(mlScorer: loudScorer)
          .analyze('hello there friend, see you on Sunday');
      expect(result.hits, isEmpty);
      expect(result.rawScore, closeTo(0.8808, 1e-3));
      // v6: it warns, but "danger" needs a sign that can be shown.
      expect(result.level, RiskLevel.suspicious);
    });

    test('ML cannot veto fixed rules', () {
      // A scorer that loves this text (very negative coefficients)
      // must not silence quoted warning signs.
      final vetoScorer = MlScorer.fromJson({
        'vocab': {'grandma': 0, 'bail': 1, 'wire': 2},
        'idf': [1.0, 1.0, 1.0],
        'coef': [-9.0, -9.0, -9.0],
        'intercept': -9.0,
        'sublinear_tf': true,
      });
      final withMl = ScamEngine(mlScorer: vetoScorer);
      final result = withMl.analyze(grandparentScam);
      expect(result.level, RiskLevel.danger);
      expect(result.score, engine.analyze(grandparentScam).score);
    });
  });
}
