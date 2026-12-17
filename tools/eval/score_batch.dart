/// Batch scorer for the v0.4 evaluation harness (tools/eval/run_all.py).
///
/// Reads a JSONL request file ({"id": ..., "text": ...} per line) and
/// writes a JSONL response file with, per request:
///   shipped      - ScamEngine with the full exported ML weights
///                  (score, level, hits with quoted evidence,
///                  typologies, extraction summary). No calibration
///                  map is loaded, so scores/levels here are the
///                  raw-score engine; the app additionally applies
///                  data/calibration.json (see results/v0.4_blend.md
///                  for calibrated before/after numbers).
///   rules_only   - ScamEngine with no ML scorer (score, level)
///   ml_full_norm - full word+char ML probability on normalized text
///                  (the input the shipped engine feeds the scorer)
///   ml_full_raw  - full ML probability on the raw text
///   ml_word_norm - word-block-only ML probability on normalized text
///                  (weights JSON with the char_* block removed; this is
///                  a slice of the v2 model, not a retrained v1 model)
///   ml_word_raw  - word-block-only ML probability on the raw text
///   evidence_ok  - every shipped hit passes isValidEvidence against
///                  the exact input text
///
/// Usage (from the repository root):
///   dart --packages=engine/.dart_tool/package_config.json \
///     tools/eval/score_batch.dart <requests.jsonl> <responses.jsonl> \
///     [weights.json]
///
/// No amount is passed to analyze(): evaluation measures the
/// message-only verdict. An amount mentioned in the text can still
/// escalate inside the engine when it names a hard-to-reverse rail or
/// a new payee, exactly as in the app.
import 'dart:convert';
import 'dart:io';

import 'package:wirebrake_engine/wirebrake_engine.dart';

Map<String, dynamic> _resultJson(AnalysisResult r, {bool full = false}) {
  final out = <String, dynamic>{'score': r.score, 'level': r.level.name};
  if (full) {
    out['hits'] = [
      for (final h in r.hits)
        {
          'type': h.type.name,
          'evidence': h.evidence,
          'start': h.start,
          'end': h.end,
          'weight': h.weight,
        },
    ];
    out['typologies'] = [
      for (final t in r.typologies) {'id': t.id, 'confidence': t.confidence},
    ];
    final ex = r.extraction;
    out['extraction'] = ex == null
        ? null
        : {
            'amount_usd': ex.amountUsd,
            'rail': ex.rail?.name,
            'payee_is_new': ex.payeeIsNew,
          };
  }
  return out;
}

void main(List<String> args) {
  if (args.length < 2) {
    stderr.writeln(
      'usage: score_batch.dart <requests.jsonl> <responses.jsonl> '
      '[weights.json]',
    );
    exitCode = 64;
    return;
  }
  final weightsPath = args.length > 2 ? args[2] : 'data/model_weights.json';
  final weights =
      jsonDecode(File(weightsPath).readAsStringSync()) as Map<String, dynamic>;

  final fullScorer = MlScorer.fromJson(weights);
  // Word-only slice: same intercept and word block, char block removed.
  // MlScorer treats the char block as all-or-none, so a weights map
  // without any char_* key is a valid word-only scorer.
  final wordWeights = Map<String, dynamic>.from(weights)
    ..remove('char_vocab')
    ..remove('char_idf')
    ..remove('char_coef')
    ..remove('char_ngram_range');
  final wordScorer = MlScorer.fromJson(wordWeights);

  final shipped = ScamEngine(mlScorer: fullScorer);
  final rulesOnly = ScamEngine();

  final sink = File(args[1]).openWrite();
  var n = 0;
  for (final line in File(args[0]).readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final req = jsonDecode(line) as Map<String, dynamic>;
    final text = req['text'] as String;
    final result = shipped.analyze(text);
    final normalized = normalizeText(text).text;
    sink.writeln(
      jsonEncode({
        'id': req['id'],
        'shipped': _resultJson(result, full: true),
        'rules_only': _resultJson(rulesOnly.analyze(text)),
        'ml_full_norm': fullScorer.score(normalized),
        'ml_full_raw': fullScorer.score(text),
        'ml_word_norm': wordScorer.score(normalized),
        'ml_word_raw': wordScorer.score(text),
        'evidence_ok': result.hits.every((h) => isValidEvidence(text, h)),
      }),
    );
    n++;
  }
  sink.close();
  stderr.writeln('score_batch: scored $n texts');
}
