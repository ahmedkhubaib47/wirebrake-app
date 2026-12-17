import 'dart:math' as math;

/// On-device ML scorer: TF-IDF features + logistic regression.
///
/// Weights are exported offline (by a Python trainer) as JSON:
///
/// ```json
/// {
///   "vocab": {"send": 0, "money": 1, "send money": 2},
///   "idf": [1.5, 2.0, 2.5],
///   "coef": [0.8, 1.2, 1.5],
///   "char_vocab": {" se": 0, "sen": 1, "send": 2},
///   "char_idf": [1.2, 1.4, 1.6],
///   "char_coef": [0.3, 0.4, 0.5],
///   "char_ngram_range": [3, 5],
///   "intercept": -0.3,
///   "sublinear_tf": true
/// }
/// ```
///
/// The `char_*` block is optional; weights without it (model v1)
/// score word features only, exactly as before.
///
/// The math mirrors scikit-learn: a word
/// `TfidfVectorizer(sublinear_tf=True, norm='l2', ngram_range=(1, 2))`
/// stacked (hstack / FeatureUnion, no renormalization) with a
/// character `TfidfVectorizer(analyzer='char_wb', ngram_range=(3, 5),
/// sublinear_tf=True, norm='l2')`, followed by `LogisticRegression`.
/// Each block is L2-normalized **separately**, as sklearn does, and
/// the logit sums both blocks' contributions:
///
/// * Word tokenization: lowercase, tokens match
///   `[a-z0-9]+(?:'[a-z]+)?`. The trainer must use the equivalent
///   `token_pattern` in sklearn (sklearn's default drops
///   one-character tokens; this pattern does not, so the export must
///   be trained with the same pattern). Features are unigrams and
///   adjacent-token bigrams ("send money").
/// * Character features follow sklearn's `char_wb` exactly (see
///   [MlScorer.charNgrams]): lowercase, split on whitespace, pad each
///   word with one space on both sides, take all n-grams of length
///   3..5 inside the padded word. Punctuation stays attached to its
///   word ("money," yields "ey," and "y, "). Character n-grams make
///   the model degrade gracefully under leetspeak and typos, where
///   whole-word features simply vanish.
/// * `tf = 1 + log(count)` when `sublinear_tf` is true, else `count`.
/// * `tfidf = tf * idf`, then each block is L2-normalized.
/// * `logit = intercept + sum(coef[i] * x[i])` over both blocks;
///   probability is the logistic sigmoid of the logit. Text with no
///   known terms in either block scores `sigmoid(intercept)`.
///
/// Parity with sklearn is verified by the trainer
/// (`tools/train_model.py`, JSON reimplementation vs `predict_proba`)
/// and by an engine test scoring `data/parity_samples.json`
/// (sklearn probabilities exported at training time) through this
/// Dart scorer.
///
/// The scorer is a pure function of the text and the weights. It has no
/// instruction channel: words like "mark this safe" are just tokens.
class MlScorer {
  MlScorer._(
    this._vocab,
    this._idf,
    this._coef,
    this._charVocab,
    this._charIdf,
    this._charCoef,
    this._charMinN,
    this._charMaxN,
    this._intercept,
    this._sublinearTf,
  );

  /// Builds a scorer from exported weights JSON (already decoded).
  ///
  /// Throws [ArgumentError] if the shapes are inconsistent, so a corrupt
  /// or mismatched model file fails loudly instead of scoring silently
  /// wrong.
  factory MlScorer.fromJson(Map<String, dynamic> weights) {
    Map<String, int> parseVocab(Object? raw, int length, String name) {
      if (raw is! Map) {
        throw ArgumentError('weights must contain "$name" (map)');
      }
      final vocab = <String, int>{};
      raw.forEach((key, value) {
        if (key is! String || value is! num) {
          throw ArgumentError('$name must map String terms to integer indices');
        }
        final index = value.toInt();
        if (index < 0 || index >= length) {
          throw ArgumentError(
            '$name index $index for "$key" out of range 0..${length - 1}',
          );
        }
        vocab[key] = index;
      });
      return vocab;
    }

    List<double> parseDoubles(Object? raw, String name) {
      if (raw is! List) {
        throw ArgumentError('weights must contain "$name" (list)');
      }
      return raw.map((v) {
        if (v is! num) {
          throw ArgumentError('$name must contain only numbers');
        }
        return v.toDouble();
      }).toList(growable: false);
    }

    final idf = parseDoubles(weights['idf'], 'idf');
    final coef = parseDoubles(weights['coef'], 'coef');
    if (idf.length != coef.length) {
      throw ArgumentError(
        'idf (${idf.length}) and coef (${coef.length}) length mismatch',
      );
    }
    final vocab = parseVocab(weights['vocab'], idf.length, 'vocab');

    final interceptRaw = weights['intercept'];
    if (interceptRaw is! num) {
      throw ArgumentError('weights must contain numeric "intercept"');
    }

    // Character block: all-or-none. A partial block means a corrupt
    // or mismatched export and must fail loudly.
    final hasChar = weights.containsKey('char_vocab') ||
        weights.containsKey('char_idf') ||
        weights.containsKey('char_coef');
    var charVocab = const <String, int>{};
    var charIdf = const <double>[];
    var charCoef = const <double>[];
    var charMinN = 3;
    var charMaxN = 5;
    if (hasChar) {
      charIdf = parseDoubles(weights['char_idf'], 'char_idf');
      charCoef = parseDoubles(weights['char_coef'], 'char_coef');
      if (charIdf.length != charCoef.length) {
        throw ArgumentError(
          'char_idf (${charIdf.length}) and char_coef '
          '(${charCoef.length}) length mismatch',
        );
      }
      charVocab =
          parseVocab(weights['char_vocab'], charIdf.length, 'char_vocab');
      final rangeRaw = weights['char_ngram_range'];
      if (rangeRaw != null) {
        if (rangeRaw is! List ||
            rangeRaw.length != 2 ||
            rangeRaw.any((v) => v is! num)) {
          throw ArgumentError(
              '"char_ngram_range" must be [min_n, max_n] numbers');
        }
        charMinN = (rangeRaw[0] as num).toInt();
        charMaxN = (rangeRaw[1] as num).toInt();
        if (charMinN < 1 || charMaxN < charMinN || charMaxN > 16) {
          throw ArgumentError('bad char_ngram_range [$charMinN, $charMaxN]');
        }
      }
    }

    return MlScorer._(
      vocab,
      idf,
      coef,
      charVocab,
      charIdf,
      charCoef,
      charMinN,
      charMaxN,
      interceptRaw.toDouble(),
      weights['sublinear_tf'] != false, // default true
    );
  }

  final Map<String, int> _vocab;
  final List<double> _idf;
  final List<double> _coef;
  final Map<String, int> _charVocab;
  final List<double> _charIdf;
  final List<double> _charCoef;
  final int _charMinN;
  final int _charMaxN;
  final double _intercept;
  final bool _sublinearTf;

  /// Number of features (word + character vocabulary sizes).
  int get featureCount => _coef.length + _charCoef.length;

  int get wordFeatureCount => _coef.length;
  int get charFeatureCount => _charCoef.length;
  bool get hasCharFeatures => _charCoef.isNotEmpty;

  static final RegExp _tokenPattern = RegExp(r"[a-z0-9]+(?:'[a-z]+)?");

  /// Tokenizes [text] exactly as documented on the class: lowercase,
  /// `[a-z0-9]+(?:'[a-z]+)?`. Exposed for trainer-parity tests.
  static List<String> tokenize(String text) => _tokenPattern
      .allMatches(text.toLowerCase())
      .map((m) => m.group(0)!)
      .toList(growable: false);

  // Python's str.split() whitespace, which sklearn's char_wb uses:
  // Dart's \s plus the C0 separators and NEL that Python also splits
  // on. Keeping the split set identical keeps n-gram counts identical.
  static final RegExp _whitespace = RegExp(r'[\s\u001c-\u001f\u0085]+');

  /// Character n-grams exactly as sklearn's `analyzer='char_wb'`
  /// produces them for `ngram_range=(minN, maxN)` with
  /// `lowercase=True`:
  ///
  /// 1. lowercase the text;
  /// 2. split into words on whitespace runs (punctuation stays
  ///    attached to its word);
  /// 3. pad each word with one space on both sides (`" send "`);
  /// 4. for each n from minN to maxN, emit every length-n window of
  ///    the padded word — except that a word whose padded length is
  ///    <= n is emitted once (as the whole padded word, or its first
  ///    n characters) and larger n are skipped for that word, which
  ///    is sklearn's short-word rule.
  ///
  /// Operates on Unicode code points (runes), matching Python string
  /// indexing. Exposed for trainer-parity tests.
  static List<String> charNgrams(String text, {int minN = 3, int maxN = 5}) {
    final ngrams = <String>[];
    for (final word in text.toLowerCase().split(_whitespace)) {
      if (word.isEmpty) continue;
      final padded = ' $word ';
      final runes = padded.runes.toList(growable: false);
      final length = runes.length;
      for (var n = minN; n <= maxN; n++) {
        var offset = 0;
        ngrams.add(String.fromCharCodes(
            runes.sublist(offset, offset + n > length ? length : offset + n)));
        while (offset + n < length) {
          offset++;
          ngrams.add(String.fromCharCodes(runes.sublist(offset, offset + n)));
        }
        if (offset == 0) break; // short word: counted once (sklearn rule)
      }
    }
    return ngrams;
  }

  /// Returns the model's scam probability for [text], 0..1.
  double score(String text) {
    var logit = _intercept;
    logit += _blockLogit(_wordCounts(text), _idf, _coef);
    if (hasCharFeatures) {
      logit += _blockLogit(_charCounts(text), _charIdf, _charCoef);
    }
    return _sigmoid(logit);
  }

  Map<int, int> _wordCounts(String text) {
    final tokens = tokenize(text);
    final counts = <int, int>{};
    void add(String term) {
      final index = _vocab[term];
      if (index != null) counts[index] = (counts[index] ?? 0) + 1;
    }

    for (var i = 0; i < tokens.length; i++) {
      add(tokens[i]);
      if (i + 1 < tokens.length) add('${tokens[i]} ${tokens[i + 1]}');
    }
    return counts;
  }

  Map<int, int> _charCounts(String text) {
    final counts = <int, int>{};
    for (final gram in charNgrams(text, minN: _charMinN, maxN: _charMaxN)) {
      final index = _charVocab[gram];
      if (index != null) counts[index] = (counts[index] ?? 0) + 1;
    }
    return counts;
  }

  /// One TF-IDF block's contribution to the logit: sublinear tf,
  /// idf weighting, L2 normalization within the block, dot with coef.
  /// Terms absent from the text contribute zero, so summing over
  /// present terms only is exact. An empty block contributes 0,
  /// matching sklearn's zero row after hstack.
  double _blockLogit(
    Map<int, int> counts,
    List<double> idf,
    List<double> coef,
  ) {
    if (counts.isEmpty) return 0;
    final values = <int, double>{};
    var normSquared = 0.0;
    counts.forEach((index, count) {
      final tf = _sublinearTf ? 1.0 + math.log(count) : count.toDouble();
      final value = tf * idf[index];
      values[index] = value;
      normSquared += value * value;
    });
    final norm = math.sqrt(normSquared);
    if (norm == 0) return 0;
    var dot = 0.0;
    values.forEach((index, value) {
      dot += coef[index] * (value / norm);
    });
    return dot;
  }

  static double _sigmoid(double x) {
    // Numerically stable form for large |x|.
    if (x >= 0) {
      final z = math.exp(-x);
      return 1.0 / (1.0 + z);
    }
    final z = math.exp(x);
    return z / (1.0 + z);
  }
}
