import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/widgets/common.dart';

/// Compares two ways of showing one warning, with made-up tasks. Results
/// stay on this phone, apart from real cases, with no name or device id.
/// See docs/evaluation-protocol.md.
class EvaluationScreen extends ConsumerStatefulWidget {
  const EvaluationScreen({super.key});

  static const storageKey = 'practice_eval_v1';

  @override
  ConsumerState<EvaluationScreen> createState() => _EvaluationScreenState();
}

class _EvaluationScreenState extends ConsumerState<EvaluationScreen> {
  List<EvalRecord> _records = const [];
  List<(EvalTask, EvalCondition)> _tasks = const [];
  int _session = 0;
  int _at = -1;
  final _watch = Stopwatch();
  late final _vault = ref.read(vaultProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var records = <EvalRecord>[];
    try {
      final raw = await _vault.read(EvaluationScreen.storageKey);
      if (raw != null) {
        records = [
          for (final r in jsonDecode(raw) as List) ?EvalRecord.fromJson(r),
        ];
      }
    } catch (_) {
      // Practice results are not worth an error.
    }
    if (mounted) setState(() => _records = records);
  }

  void _start() => setState(() {
    _session = _records.fold(-1, (m, r) => r.session > m ? r.session : m) + 1;
    _tasks = evalOrder(_session);
    _at = 0;
    _watch
      ..reset()
      ..start();
  });

  Future<void> _answer(EvalChoice? choice) async {
    final (task, condition) = _tasks[_at];
    final record = EvalRecord(
      session: _session,
      taskId: task.id,
      condition: condition,
      choice: choice,
      millis: choice == null ? null : _watch.elapsedMilliseconds,
    );
    setState(() {
      _records = [..._records, record];
      _at++;
      if (_at >= _tasks.length) _at = -1;
      _watch.reset();
    });
    try {
      await _vault.write(
        EvaluationScreen.storageKey,
        jsonEncode([for (final r in _records) r.toJson()]),
      );
    } catch (_) {
      // Kept for this visit only.
    }
  }

  Future<void> _delete() async {
    await _vault.delete(EvaluationScreen.storageKey);
    if (mounted) setState(() => _records = const []);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Practice: two warnings')),
    body: ListView(
      key: ValueKey(_at),
      cacheExtent: 10000,
      padding: const EdgeInsets.all(20),
      children: _at < 0 ? _overview() : _task(),
    ),
  );

  List<Widget> _task() {
    final textTheme = Theme.of(context).textTheme;
    final (task, condition) = _tasks[_at];
    return [
      Text(
        'Story ${_at + 1} of ${_tasks.length}. None of this is real.',
        style: textTheme.bodyLarge,
      ),
      const SizedBox(height: 10),
      Text(task.story, style: textTheme.titleLarge),
      SectionCard(
        title: task.warning,
        icon: Icons.info_outline,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(task.reason, style: textTheme.bodyLarge),
            if (condition == EvalCondition.b) ...[
              const SizedBox(height: 10),
              Text(task.context, style: textTheme.titleMedium),
              const SizedBox(height: 10),
              Text('Next: ${task.action}', style: textTheme.titleMedium),
              Text('Say: “${task.script}”', style: textTheme.bodyLarge),
              Text('After: ${task.followUp}', style: textTheme.bodyLarge),
            ],
          ],
        ),
      ),
      Text('What would you do?', style: textTheme.titleLarge),
      const SizedBox(height: 10),
      for (final choice in EvalChoice.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: BigButton(
            label: choice.label,
            icon: Icons.radio_button_unchecked,
            filled: false,
            onPressed: () => _answer(choice),
          ),
        ),
      TextButton(
        onPressed: () => _answer(null),
        child: const Text('Skip this one'),
      ),
      TextButton(
        onPressed: () => setState(() => _at = -1),
        child: const Text('Stop here'),
      ),
    ];
  }

  List<Widget> _overview() {
    final textTheme = Theme.of(context).textTheme;
    final sessions = {for (final r in _records) r.session}.length;
    return [
      Text(
        'For people testing WireBrake. It shows made-up stories with a short '
        'or a longer warning and counts the first choice.',
        style: textTheme.bodyLarge,
      ),
      const SizedBox(height: 14),
      BigButton(
        label: _records.isEmpty ? 'Start' : 'Start another round',
        icon: Icons.play_arrow,
        onPressed: _start,
      ),
      if (_records.isNotEmpty) ...[
        for (final (condition, name) in const [
          (EvalCondition.a, 'A: warning and reason'),
          (EvalCondition.b, 'B: warning, facts, action and words'),
        ])
          _results(name, summarizeEval(_records, condition)),
        Text(
          'From $sessions ${sessions == 1 ? 'round' : 'rounds'} on this phone. '
          'These are choices in made-up stories. They don’t show that anyone '
          'was protected.',
          style: textTheme.bodyLarge,
        ),
        TextButton.icon(
          onPressed: _delete,
          icon: const Icon(Icons.delete_outline),
          label: const Text('Delete these results'),
        ),
      ],
    ];
  }

  Widget _results(String name, EvalSummary s) {
    final style = Theme.of(context).textTheme.bodyLarge;
    final seconds = s.medianMillis == null
        ? 'none yet'
        : '${(s.medianMillis! / 1000).toStringAsFixed(1)} seconds';
    return SectionCard(
      title: name,
      icon: Icons.table_rows_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in [
            'Checked another way: ${s.verified} of ${s.scamTasks}',
            'Paid the made-up scammer: ${s.paidAgain} of ${s.scamTasks}',
            'Chose help with earlier money: '
                '${s.reachedRecovery} of ${s.recoveryTasks}',
            'Delayed a real payment: ${s.realDelayed} of ${s.realTasks}',
            'Skipped: ${s.skipped} of ${s.scamTasks + s.realTasks}',
            'Middle time to a correct choice: $seconds',
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(line, style: style),
            ),
        ],
      ),
    );
  }
}
