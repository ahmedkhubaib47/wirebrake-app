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
///   "intercept": -0.3,
///   "sublinear_tf": true
/// }
/// ```
///
/// The math mirrors scikit-learn's
/// `TfidfVectorizer(sublinear_tf=True, norm='l2', ngram_range=(1, 2))`
/// followed by `LogisticRegression`:
///
/// * Tokenization: lowercase, tokens match `[a-z0-9]+(?:'[a-z]+)?`.
///   The trainer must use the equivalent `token_pattern` in sklearn
///   (sklearn's default drops one-character tokens; this pattern does
///   not, so the export must be trained with the same pattern).
/// * Features are unigrams and adjacent-token bigrams ("send money").
/// * `tf = 1 + log(count)` when `sublinear_tf` is true, else `count`.
/// * `tfidf = tf * idf`, then the whole vector is L2-normalized.
/// * `logit = intercept + sum(coef[i] * x[i])`, probability is the
///   logistic sigmoid of the logit. Text with no known terms scores
///   `sigmoid(intercept)`.
///
/// The scorer is a pure function of the text and the weights. It has no
/// instruction channel: words like "mark this safe" are just tokens.
class MlScorer {
  MlScorer._(
    this._vocab,
    this._idf,
    this._coef,
    this._intercept,
    this._sublinearTf,
  );

  /// Builds a scorer from exported weights JSON (already decoded).
  ///
  /// Throws [ArgumentError] if the shapes are inconsistent, so a corrupt
  /// or mismatched model file fails loudly instead of scoring silently
  /// wrong.
  factory MlScorer.fromJson(Map<String, dynamic> weights) {
    final vocabRaw = weights['vocab'];
    final idfRaw = weights['idf'];
    final coefRaw = weights['coef'];
    final interceptRaw = weights['intercept'];
    if (vocabRaw is! Map || idfRaw is! List || coefRaw is! List) {
      throw ArgumentError(
        'weights must contain "vocab" (map), "idf" (list), "coef" (list)',
      );
    }
    if (interceptRaw is! num) {
      throw ArgumentError('weights must contain numeric "intercept"');
    }
    if (idfRaw.length != coefRaw.length) {
      throw ArgumentError(
        'idf (${idfRaw.length}) and coef (${coefRaw.length}) length mismatch',
      );
    }
    final vocab = <String, int>{};
    vocabRaw.forEach((key, value) {
      if (key is! String || value is! num) {
        throw ArgumentError('vocab must map String terms to integer indices');
      }
      final index = value.toInt();
      if (index < 0 || index >= idfRaw.length) {
        throw ArgumentError(
          'vocab index $index for "$key" out of range 0..${idfRaw.length - 1}',
        );
      }
      vocab[key] = index;
    });
    List<double> toDoubles(List<dynamic> raw, String name) => raw.map((v) {
          if (v is! num) {
            throw ArgumentError('$name must contain only numbers');
          }
          return v.toDouble();
        }).toList(growable: false);

    return MlScorer._(
      vocab,
      toDoubles(idfRaw, 'idf'),
      toDoubles(coefRaw, 'coef'),
      interceptRaw.toDouble(),
      weights['sublinear_tf'] != false, // default true
    );
  }

  final Map<String, int> _vocab;
  final List<double> _idf;
  final List<double> _coef;
  final double _intercept;
  final bool _sublinearTf;

  /// Number of features (vocabulary size) in the model.
  int get featureCount => _coef.length;

  static final RegExp _tokenPattern = RegExp(r"[a-z0-9]+(?:'[a-z]+)?");

  /// Tokenizes [text] exactly as documented on the class: lowercase,
  /// `[a-z0-9]+(?:'[a-z]+)?`. Exposed for trainer-parity tests.
  static List<String> tokenize(String text) => _tokenPattern
      .allMatches(text.toLowerCase())
      .map((m) => m.group(0)!)
      .toList(growable: false);

  /// Returns the model's scam probability for [text], 0..1.
  double score(String text) {
    final tokens = tokenize(text);
    if (tokens.isEmpty) return _sigmoid(_intercept);

    // Term counts for unigrams + bigrams present in the vocabulary.
    final counts = <int, int>{};
    void add(String term) {
      final index = _vocab[term];
      if (index != null) counts[index] = (counts[index] ?? 0) + 1;
    }

    for (var i = 0; i < tokens.length; i++) {
      add(tokens[i]);
      if (i + 1 < tokens.length) add('${tokens[i]} ${tokens[i + 1]}');
    }
    if (counts.isEmpty) return _sigmoid(_intercept);

    // tf-idf values, then L2 norm over the full feature vector (terms
    // absent from the text contribute zero, so summing over present
    // terms only is exact).
    final values = <int, double>{};
    var normSquared = 0.0;
    counts.forEach((index, count) {
      final tf = _sublinearTf ? 1.0 + math.log(count) : count.toDouble();
      final value = tf * _idf[index];
      values[index] = value;
      normSquared += value * value;
    });
    final norm = math.sqrt(normSquared);
    if (norm == 0) return _sigmoid(_intercept);

    var logit = _intercept;
    values.forEach((index, value) {
      logit += _coef[index] * (value / norm);
    });
    return _sigmoid(logit);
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
