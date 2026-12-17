/// Score dump for offline calibration/evaluation (v0.3).
///
/// Reads JSONL on stdin, one `{"id": ..., "text": "...",
/// "amount_usd": 123}` per line (`amount_usd` optional), and writes
/// JSONL on stdout with the shipped engine's verdict per line:
/// `{"id": ..., "score": ..., "raw_score": ..., "level": "...",
/// "hits": n, "cant_tell": bool}`.
///
/// This exists so Python tooling (tools/calibrate.py,
/// tools/brake_simulation.py) calibrates and simulates against the
/// **actual Dart engine** — rules, typologies, ML blend, extraction
/// escalation — instead of a Python mirror that can drift.
///
/// Usage (from engine/):
///   dart run tool/score_dump.dart --weights ../data/model_weights.json \
///       [--calibration ../data/calibration.json] < in.jsonl > out.jsonl
///
/// `--weights` may be omitted for rules-only scoring. Without
/// `--calibration`, `score` is the raw score and `raw_score` equals it.
import 'dart:convert';
import 'dart:io';

import 'package:wirebrake_engine/wirebrake_engine.dart';

Future<void> main(List<String> args) async {
  String? weightsPath;
  String? calibrationPath;
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--weights':
        weightsPath = args[++i];
      case '--calibration':
        calibrationPath = args[++i];
      default:
        stderr.writeln('unknown argument: ${args[i]}');
        exitCode = 2;
        return;
    }
  }

  MlScorer? mlScorer;
  if (weightsPath != null) {
    final weights = jsonDecode(File(weightsPath).readAsStringSync())
        as Map<String, dynamic>;
    mlScorer = MlScorer.fromJson(weights);
  }
  CalibrationMap? calibration;
  if (calibrationPath != null) {
    final json = jsonDecode(File(calibrationPath).readAsStringSync())
        as Map<String, dynamic>;
    calibration = CalibrationMap.fromJson(json);
  }
  final engine = ScamEngine(mlScorer: mlScorer, calibration: calibration);

  await for (final line
      in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.trim().isEmpty) continue;
    final row = jsonDecode(line) as Map<String, dynamic>;
    final result = engine.analyze(
      row['text'] as String,
      amountUsd: (row['amount_usd'] as num?)?.toDouble(),
    );
    stdout.writeln(jsonEncode({
      'id': row['id'],
      'score': result.score,
      'raw_score': result.rawScore,
      'level': result.level.name,
      'hits': result.hits.length,
      'cant_tell': result.cantTell,
    }));
  }
}
