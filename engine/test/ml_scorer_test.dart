import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// Hand-computed fixture.
///
/// vocab: send=0, money=1, "send money"=2, hello=3
/// idf:   [1.5, 2.0, 2.5, 1.0]
/// coef:  [0.8, 1.2, 1.5, -0.5], intercept -0.3, sublinear_tf true.
///
/// Text "send money send": counts send=2, money=1, "send money"=1
/// ("money send" is not in the vocabulary).
///   tf-idf: send (1+ln2)*1.5 = 2.53972, money 1*2.0 = 2.0,
///           "send money" 1*2.5 = 2.5
///   L2 norm = sqrt(2.53972^2 + 2.0^2 + 2.5^2) = 4.08665
///   x = [0.621477, 0.489406, 0.611758]
///   logit = -0.3 + 0.8*0.621477 + 1.2*0.489406 + 1.5*0.611758
///         = 1.702106
///   sigmoid(1.702106) = 0.845810
void main() {
  final scorer = MlScorer.fromJson({
    'vocab': {'send': 0, 'money': 1, 'send money': 2, 'hello': 3},
    'idf': [1.5, 2.0, 2.5, 1.0],
    'coef': [0.8, 1.2, 1.5, -0.5],
    'intercept': -0.3,
    'sublinear_tf': true,
  });

  test('fixture probability matches hand computation', () {
    expect(scorer.score('send money send'), closeTo(0.8458095628730253, 1e-9));
  });

  test('case and punctuation do not change the score', () {
    expect(scorer.score('Send, MONEY! send.'),
        closeTo(scorer.score('send money send'), 1e-12));
  });

  test('single known term: hello -> sigmoid(-0.3 + -0.5)', () {
    // x_hello = 1 after L2 normalization, logit = -0.8.
    expect(scorer.score('hello'), closeTo(0.31002551887238755, 1e-9));
  });

  test('empty and unknown text score sigmoid(intercept)', () {
    expect(scorer.score(''), closeTo(0.425557483188341, 1e-9));
    expect(scorer.score('zebra xylophone quantum'),
        closeTo(0.425557483188341, 1e-9));
  });

  test('bigram direction matters', () {
    // "money send": no known bigram; x = [1.5, 2.0]/2.5 = [0.6, 0.8],
    // logit = -0.3 + 0.48 + 0.96 = 1.14, sigmoid = 0.757680...
    expect(scorer.score('money send'), closeTo(0.7577, 1e-3));
    expect(
        scorer.score('money send'), lessThan(scorer.score('send money send')));
  });

  test('sublinear_tf false uses raw counts', () {
    final linear = MlScorer.fromJson({
      'vocab': {'send': 0, 'money': 1, 'send money': 2, 'hello': 3},
      'idf': [1.5, 2.0, 2.5, 1.0],
      'coef': [0.8, 1.2, 1.5, -0.5],
      'intercept': -0.3,
      'sublinear_tf': false,
    });
    // tf-idf: send 2*1.5=3.0, money 2.0, bigram 2.5; norm 4.38748;
    // logit = -0.3 + 0.8*0.68376 + 1.2*0.45584 + 1.5*0.56980 = 1.6487
    expect(linear.score('send money send'), closeTo(0.8387, 1e-3));
  });

  test('tokenizer keeps apostrophes and numbers', () {
    expect(MlScorer.tokenize("Don't send \$500, please!"),
        ["don't", 'send', '500', 'please']);
  });

  test('featureCount reports vocabulary size', () {
    expect(scorer.featureCount, 4);
  });

  group('invalid weights are rejected', () {
    test('idf/coef length mismatch', () {
      expect(
          () => MlScorer.fromJson({
                'vocab': {'a': 0},
                'idf': [1.0, 2.0],
                'coef': [1.0],
                'intercept': 0.0,
              }),
          throwsArgumentError);
    });

    test('vocab index out of range', () {
      expect(
          () => MlScorer.fromJson({
                'vocab': {'a': 5},
                'idf': [1.0],
                'coef': [1.0],
                'intercept': 0.0,
              }),
          throwsArgumentError);
    });

    test('missing intercept', () {
      expect(
          () => MlScorer.fromJson({
                'vocab': {'a': 0},
                'idf': [1.0],
                'coef': [1.0],
              }),
          throwsArgumentError);
    });

    test('missing vocab', () {
      expect(
          () => MlScorer.fromJson({
                'idf': [1.0],
                'coef': [1.0],
                'intercept': 0.0,
              }),
          throwsArgumentError);
    });
  });
}
