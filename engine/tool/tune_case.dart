/// Tunes the case-timeline ordered-stage bonus
/// (`caseStageBonusPerStep` in lib/src/case.dart).
///
/// Run from engine/:  dart run tool/tune_case.dart [path-to-bench.jsonl]
///
/// Data: BankScamBench `full_scenarios.jsonl` (default path matches
/// tools/train_model.py). Each scenario has 3 turns, so each scenario
/// becomes one case: turn texts as messages, dated one day apart,
/// scored as of the last turn (decay therefore ~1). Only the
/// `held_out_template` split is used for the headline numbers — it is
/// the split the ML layer never trained on; `in_template` is printed
/// for reference. The engine here is rules-only (no ML scorer), so the
/// bonus is tuned against the fixed warning-sign layer alone.
///
/// Honest limits: bench turns are customer-POV narration ("The person
/// who answered connected to my computer and now wants $1,500..."),
/// not the scammer's actual messages, and they carry no real dates.
/// Stage labels therefore describe narrated events, and the 14-day
/// window is assumed, not observed. This tunes the bonus size; it does
/// not validate stage detection on real conversations.
///
/// Selection rule, fixed before looking at results: highest AUC on the
/// held-out split; ties (within 0.002) break toward lower false-alarm
/// rate at the danger threshold, then toward the smaller bonus.
import 'dart:convert';
import 'dart:io';

import 'package:wirebrake_engine/src/case.dart';
import 'package:wirebrake_engine/src/engine.dart';

class _Case {
  _Case(this.isScam, this.split, this.messages, this.now);
  final bool isScam;
  final String split;
  final List<CaseMessage> messages;
  final DateTime now;
}

double _auc(List<(bool, double)> scored) {
  final positives = [
    for (final s in scored)
      if (s.$1) s.$2
  ];
  final negatives = [
    for (final s in scored)
      if (!s.$1) s.$2
  ];
  if (positives.isEmpty || negatives.isEmpty) return double.nan;
  var wins = 0.0;
  for (final p in positives) {
    for (final n in negatives) {
      wins += p > n ? 1 : (p == n ? 0.5 : 0);
    }
  }
  return wins / (positives.length * negatives.length);
}

void main(List<String> args) {
  final path = args.isNotEmpty
      ? args.first
      : '../../bank-scam-bench/data/full_scenarios.jsonl';
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('Benchmark not found at $path');
    exit(2);
  }

  final base = DateTime.utc(2026, 12, 1);
  final cases = <_Case>[];
  for (final line in file.readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final row = jsonDecode(line) as Map<String, dynamic>;
    final turns = (row['turns'] as List<dynamic>? ?? const [])
        .map((t) => (t as Map<String, dynamic>)['text'] as String? ?? '')
        .where((t) => t.isNotEmpty)
        .toList();
    if (turns.isEmpty) continue;
    cases.add(
      _Case(
        row['is_scam'] as bool? ?? false,
        row['split'] as String? ?? '',
        [
          for (var i = 0; i < turns.length; i++)
            CaseMessage(text: turns[i], date: base.add(Duration(days: i))),
        ],
        base.add(Duration(days: turns.length - 1)),
      ),
    );
  }

  final engine = ScamEngine();
  const grid = [
    0.0,
    0.01,
    0.02,
    0.03,
    0.04,
    0.05,
    0.06,
    0.08,
    0.10,
    0.15,
    0.20
  ];

  for (final split in ['held_out_template', 'in_template']) {
    final subset = cases.where((c) => c.split == split).toList();
    final scams = subset.where((c) => c.isScam).length;
    stdout.writeln(
      '\n## $split (${subset.length} cases: $scams scam, '
      '${subset.length - scams} control)\n',
    );
    stdout.writeln(
      '| Bonus/step | AUC | Detection @0.65 | False alarm @0.65 | '
      'Detection @0.35 | False alarm @0.35 | Mean bonus (scam) | '
      'Mean bonus (control) |',
    );
    stdout.writeln('|---|---|---|---|---|---|---|---|');
    for (final bonus in grid) {
      final scored = <(bool, double)>[];
      var bonusScam = 0.0, bonusControl = 0.0;
      for (final c in subset) {
        final analysis = analyzeCase(
          c.messages,
          engine: engine,
          now: c.now,
          bonusPerStep: bonus,
        );
        scored.add((c.isScam, analysis.caseScore));
        if (c.isScam) {
          bonusScam += analysis.bonusApplied;
        } else {
          bonusControl += analysis.bonusApplied;
        }
      }
      double rate(bool scam, double threshold) {
        final rows = scored.where((s) => s.$1 == scam).toList();
        return rows.where((s) => s.$2 >= threshold).length / rows.length;
      }

      String f(double v) => v.toStringAsFixed(3);
      stdout.writeln(
        '| ${bonus.toStringAsFixed(2)} | ${f(_auc(scored))} | '
        '${f(rate(true, 0.65))} | ${f(rate(false, 0.65))} | '
        '${f(rate(true, 0.35))} | ${f(rate(false, 0.35))} | '
        '${f(bonusScam / scams)} | '
        '${f(bonusControl / (subset.length - scams))} |',
      );
    }
  }

  // Stage-sequence sanity: how often does each split produce an ordered
  // run of 2+ / 3+ stages?
  stdout.writeln('\nOrdered-stage runs (bonus-independent):');
  for (final split in ['held_out_template', 'in_template']) {
    for (final scam in [true, false]) {
      final subset =
          cases.where((c) => c.split == split && c.isScam == scam).toList();
      final runs = [
        for (final c in subset)
          analyzeCase(c.messages, engine: engine, now: c.now).orderedStageCount,
      ];
      final twoPlus = runs.where((r) => r >= 2).length;
      final threePlus = runs.where((r) => r >= 3).length;
      stdout.writeln(
        '- $split ${scam ? 'scam' : 'control'}: n=${subset.length}, '
        'run>=2: $twoPlus, run>=3: $threePlus',
      );
    }
  }
}
