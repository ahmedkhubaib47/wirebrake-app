import 'dart:convert';
import 'dart:io';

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

  group('character n-gram block (v0.2)', () {
    // Word block as in the fixture above, plus a char block:
    //   char_vocab: " se"=0, "sen"=1, "send"=2, " mo"=3
    //   char_idf: [1.0, 2.0, 1.5, 1.0], char_coef: [0.4, -0.2, 0.6, 0.3]
    // Text "send money send": char counts " se"=2, "sen"=2, "send"=2,
    // " mo"=1. tf-idf: (1+ln2)*[1.0, 2.0, 1.5] and 1*1.0
    //   = [1.69315, 3.38629, 2.53972, 1.0], L2 norm 4.66732,
    // char dot = 0.39077. Word dot (fixture) = 2.00211.
    // logit = -0.3 + 2.00211 + 0.39077 = 2.09287,
    // sigmoid = 0.8902084364062196. Each block is normalized
    // separately, matching sklearn hstack of two TfidfVectorizers.
    final stacked = MlScorer.fromJson({
      'vocab': {'send': 0, 'money': 1, 'send money': 2, 'hello': 3},
      'idf': [1.5, 2.0, 2.5, 1.0],
      'coef': [0.8, 1.2, 1.5, -0.5],
      'char_vocab': {' se': 0, 'sen': 1, 'send': 2, ' mo': 3},
      'char_idf': [1.0, 2.0, 1.5, 1.0],
      'char_coef': [0.4, -0.2, 0.6, 0.3],
      'char_ngram_range': [3, 5],
      'intercept': -0.3,
      'sublinear_tf': true,
    });

    test('stacked fixture probability matches hand computation', () {
      expect(
          stacked.score('send money send'), closeTo(0.8902084364062196, 1e-9));
      expect(stacked.featureCount, 8);
      expect(stacked.wordFeatureCount, 4);
      expect(stacked.charFeatureCount, 4);
      expect(stacked.hasCharFeatures, isTrue);
    });

    test('word-only weights still score as v1 (no char block)', () {
      expect(scorer.hasCharFeatures, isFalse);
      expect(
          scorer.score('send money send'), closeTo(0.8458095628730253, 1e-9));
    });

    test('char block scores text with no known words', () {
      // "sending": no word-vocab hit, but " se"/"sen"/"send" grams hit.
      final p = stacked.score('sending');
      expect(p, greaterThan(stacked.score('zebra')));
      expect(stacked.score('zebra'), closeTo(0.425557483188341, 1e-9));
    });

    test('partial char block is rejected', () {
      expect(
          () => MlScorer.fromJson({
                'vocab': {'a': 0},
                'idf': [1.0],
                'coef': [1.0],
                'char_vocab': {' a ': 0},
                'intercept': 0.0,
              }),
          throwsArgumentError);
      expect(
          () => MlScorer.fromJson({
                'vocab': {'a': 0},
                'idf': [1.0],
                'coef': [1.0],
                'char_vocab': {' a ': 0},
                'char_idf': [1.0, 2.0],
                'char_coef': [1.0],
                'intercept': 0.0,
              }),
          throwsArgumentError);
      expect(
          () => MlScorer.fromJson({
                'vocab': {'a': 0},
                'idf': [1.0],
                'coef': [1.0],
                'char_vocab': {' a ': 7},
                'char_idf': [1.0],
                'char_coef': [1.0],
                'intercept': 0.0,
              }),
          throwsArgumentError);
    });
  });

  group('charNgrams matches sklearn char_wb semantics', () {
    test('padding, punctuation attached, n=3..5 order', () {
      expect(
        MlScorer.charNgrams("Send money, don't pay \$500!"),
        [
          ' se', 'sen', 'end', 'nd ', ' sen', 'send', 'end ', ' send',
          'send ', //
          ' mo', 'mon', 'one', 'ney', 'ey,', 'y, ', ' mon', 'mone',
          'oney', 'ney,', 'ey, ', ' mone', 'money', 'oney,', 'ney, ', //
          ' do', 'don', "on'", "n't", "'t ", ' don', "don'", "on't",
          "n't ", " don'", "don't", "on't ", //
          ' pa', 'pay', 'ay ', ' pay', 'pay ', ' pay ', //
          ' \$5', '\$50', '500', '00!', '0! ', ' \$50', '\$500', '500!',
          '00! ', ' \$500', '\$500!', '500! ',
        ],
      );
    });

    test('short words counted once (sklearn rule)', () {
      expect(MlScorer.charNgrams('a bb ccc'), [
        ' a ',
        ' bb',
        'bb ',
        ' bb ',
        ' cc',
        'ccc',
        'cc ',
        ' ccc',
        'ccc ',
        ' ccc '
      ]);
      expect(MlScorer.charNgrams('ab'), [' ab', 'ab ', ' ab ']);
      expect(MlScorer.charNgrams(''), isEmpty);
      expect(MlScorer.charNgrams('   '), isEmpty);
    });

    test('whitespace runs split words; hyphens do not', () {
      expect(MlScorer.charNgrams('hi-there x'), [
        ' hi', 'hi-', 'i-t', '-th', 'the', 'her', 'ere', 're ', //
        ' hi-', 'hi-t', 'i-th', '-the', 'ther', 'here', 'ere ', //
        ' hi-t', 'hi-th', 'i-the', '-ther', 'there', 'here ', //
        ' x ',
      ]);
    });
  });

  group('sklearn parity samples (exported at training time)', () {
    test('Dart scorer matches sklearn predict_proba on parity samples', () {
      // dart test runs from engine/; ../data holds the exported model
      // and the sklearn probabilities tools/train_model.py recorded
      // for a fixed sample set (including obfuscated/edge texts).
      final weightsFile = File('../data/model_weights.json');
      final samplesFile = File('../data/parity_samples.json');
      expect(weightsFile.existsSync(), isTrue,
          reason: 'run engine tests from the repo checkout');
      expect(samplesFile.existsSync(), isTrue,
          reason: 'run tools/train_model.py to export parity samples');
      final scorer = MlScorer.fromJson(
          jsonDecode(weightsFile.readAsStringSync()) as Map<String, dynamic>);
      final samples =
          jsonDecode(samplesFile.readAsStringSync()) as Map<String, dynamic>;
      expect(samples['model_version'], isNotNull);
      final rows = samples['samples'] as List;
      expect(rows.length, greaterThan(20));
      var maxDiff = 0.0;
      for (final row in rows) {
        final r = row as Map<String, dynamic>;
        final diff =
            (scorer.score(r['text'] as String) - (r['sklearn_prob'] as num))
                .abs()
                .toDouble();
        if (diff > maxDiff) maxDiff = diff;
      }
      // ignore: avoid_print
      print('parity: n=${rows.length} max |dart - sklearn| = $maxDiff');
      expect(maxDiff, lessThan(1e-6));
    });
  });
}
