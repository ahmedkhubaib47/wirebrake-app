/// Integrated evaluation of the shipped Dart engine (rules + ML blend,
/// exactly as the app runs it) on BankScamBench + hard negatives.
///
/// Run from engine/:  dart run tool/evaluate_benchmark.dart
/// Writes ../results/engine_evaluation.md and .json.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:wirebrake_engine/wirebrake_engine.dart';

class Row {
  Row(this.isScam, this.text, this.amount, this.loss, this.split);
  final bool isScam;
  final String text;
  final double? amount;
  final double loss;
  final String split;
}

({double det, double far, double lwp}) metrics(List<(Row, AnalysisResult)> scored) {
  final scams = scored.where((s) => s.$1.isScam).toList();
  final legit = scored.where((s) => !s.$1.isScam).toList();
  final det = scams.isEmpty
      ? double.nan
      : scams.where((s) => s.$2.level != RiskLevel.low).length / scams.length;
  final far = legit.isEmpty
      ? double.nan
      : legit.where((s) => s.$2.level != RiskLevel.low).length / legit.length;
  var totalLoss = 0.0, prevented = 0.0;
  for (final (row, res) in scams) {
    totalLoss += row.loss;
    prevented += row.loss *
        (res.level == RiskLevel.danger
            ? 1.0
            : res.level == RiskLevel.suspicious
                ? 0.5
                : 0.0);
  }
  return (det: det, far: far, lwp: totalLoss == 0 ? double.nan : prevented / totalLoss);
}

String ci(List<(Row, AnalysisResult)> scored, double Function(({double det, double far, double lwp})) pick) {
  final rng = Random(20261216);
  final vals = <double>[];
  for (var b = 0; b < 2000; b++) {
    final sample = [for (var i = 0; i < scored.length; i++) scored[rng.nextInt(scored.length)]];
    final v = pick(metrics(sample));
    if (!v.isNaN) vals.add(v);
  }
  vals.sort();
  if (vals.isEmpty) return 'n/a';
  final lo = vals[(0.025 * vals.length).floor()];
  final hi = vals[min(vals.length - 1, (0.975 * vals.length).floor())];
  return '[${lo.toStringAsFixed(3)}, ${hi.toStringAsFixed(3)}]';
}

void main() {
  final benchPath =
      '../../bank-scam-bench/data/full_scenarios.jsonl';
  final rows = <Row>[];
  for (final line in File(benchPath).readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final j = jsonDecode(line) as Map<String, dynamic>;
    final text = (j['turns'] as List).map((t) => (t as Map)['text']).join('\n');
    rows.add(Row(j['is_scam'] as bool, text,
        (j['transaction_amount_usd'] as num?)?.toDouble(),
        (j['potential_loss_usd'] as num?)?.toDouble() ?? 0,
        j['split'] as String));
  }
  final hardRows = <Row>[];
  for (final line in File('../data/hard_negatives.jsonl').readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final j = jsonDecode(line) as Map<String, dynamic>;
    if (j['split'] == 'eval' || j['held_out'] == true || j['family_split'] == 'eval') {
      hardRows.add(Row(false, j['text'] as String, null, 0, 'eval'));
    }
  }
  final weights = jsonDecode(File('../data/model_weights.json').readAsStringSync())
      as Map<String, dynamic>;
  final engine = ScamEngine(mlScorer: MlScorer.fromJson(weights));
  final rulesOnly = ScamEngine();

  List<(Row, AnalysisResult)> score(List<Row> rs, ScamEngine e,
          {bool withAmount = true}) =>
      [for (final r in rs) (r, e.analyze(r.text, amountUsd: withAmount ? r.amount : null))];

  final sets = <String, List<Row>>{
    'BankScamBench held-out templates (never trained on)':
        rows.where((r) => r.split != 'in_template').toList(),
    'BankScamBench full set (includes ML training rows — inflated)': rows,
    'Hard negatives, eval families (legitimate urgent messages)': hardRows,
  };

  final buf = StringBuffer()
    ..writeln('# WireBrake integrated engine evaluation (Dart, as shipped)')
    ..writeln()
    ..writeln('Engine: fixed warning-sign rules + typologies + on-device ML blend '
        '(`max(rules, 0.55·rules + 0.45·ml)`), thresholds suspicious ≥ 0.35, '
        'danger ≥ 0.65. Amount variants: the app only knows an amount when the user '
        'enters one; large legitimate payments are floored to suspicious as a brake '
        'check by design, which counts as a false alarm in this rubric. '
        'Detection = suspicious or danger; loss-weighted prevention credits '
        'danger = 1.0, suspicious = 0.5 of synthetic potential loss. '
        '95% CIs: percentile bootstrap, 2,000 resamples, seed 20261216.')
    ..writeln();
  final jsonOut = <String, dynamic>{};

  for (final entry in sets.entries) {
    buf
      ..writeln('## ${entry.key}')
      ..writeln()
      ..writeln('| System | n (scam/legit) | Detection [95% CI] | False alarm [95% CI] | Loss-weighted prevention [95% CI] |')
      ..writeln('|---|---|---|---|---|');
    for (final (name, eng, withAmt) in [
      ('rules + ML (shipped, with amount)', engine, true),
      ('rules + ML (no amount entered)', engine, false),
      ('rules only (with amount)', rulesOnly, true),
    ]) {
      final scored = score(entry.value, eng, withAmount: withAmt);
      final m = metrics(scored);
      String fmt(double v) => v.isNaN ? 'n/a' : v.toStringAsFixed(3);
      String cell(double v, double Function(({double det, double far, double lwp})) pick) =>
          v.isNaN ? 'n/a' : '${fmt(v)} ${ci(scored, pick)}';
      final nScam = entry.value.where((r) => r.isScam).length;
      buf.writeln('| $name | ${entry.value.length} ($nScam/${entry.value.length - nScam}) '
          '| ${cell(m.det, (x) => x.det)} '
          '| ${cell(m.far, (x) => x.far)} '
          '| ${cell(m.lwp, (x) => x.lwp)} |');
      jsonOut['${entry.key} :: $name'] = {
        'n': entry.value.length, 'detection': m.det.isNaN ? null : m.det,
        'false_alarm': m.far.isNaN ? null : m.far,
        'loss_weighted_prevention': m.lwp.isNaN ? null : m.lwp,
      };
    }
    buf.writeln();
  }
  buf
    ..writeln('## Limitations')
    ..writeln()
    ..writeln('- BankScamBench is synthetic and templated; ceiling-level detection '
        'measures constructed-text separability, not real-world performance.')
    ..writeln('- Benchmark text is customer-POV situation description; the app checks '
        'raw messages. Domain shift is real; the rule layer carries more load on raw texts.')
    ..writeln('- Rule patterns/weights were developed with this benchmark visible, so '
        'rule-layer numbers are development-set results. Only the ML held-out-template '
        'split was never trained on.')
    ..writeln('- Hard negatives are synthetic and share an author with the rules.')
    ..writeln('- No field validation exists yet. A low score never proves a message is safe.');
  File('../results/engine_evaluation.md').writeAsStringSync(buf.toString());
  File('../results/engine_evaluation.json')
      .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(jsonOut));
  stdout.writeln(buf.toString());
}
