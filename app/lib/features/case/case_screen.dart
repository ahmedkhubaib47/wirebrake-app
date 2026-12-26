import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import '../cases/case_book.dart';
import '../cases/case_widgets.dart';
import '../checker/unchecked_screen.dart';

/// Case timeline: messages from one sender, in order, with the stage
/// each one resembles and a marker where the risk turned red.
///
/// The messages belong to the open case (see CaseBook) and are stored only
/// when that case is saved.
/// Plain words, big tap targets, and risk always shown as word + icon +
/// color so elder mode and color-blind users lose nothing.
class CaseScreen extends ConsumerStatefulWidget {
  const CaseScreen({super.key});

  @override
  ConsumerState<CaseScreen> createState() => _CaseScreenState();
}

class _CaseScreenState extends ConsumerState<CaseScreen> {
  final TextEditingController _textController = TextEditingController();
  DateTime _date = DateTime.now();
  String? _error;

  CaseBook get _book => ref.read(caseBookProvider.notifier);

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _addMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Paste or type the message first.');
      return;
    }
    final now = DateTime.now();
    // Keep today's time-of-day for a message dated today; use midday
    // for a picked past date so ordering stays sensible.
    final date = _isSameDay(_date, now)
        ? now
        : DateTime(_date.year, _date.month, _date.day, 12);
    await _book.addMessage(ref.read(engineProvider), text, date);
    if (!mounted) return;
    setState(() {
      _error = null;
      _date = DateTime.now();
    });
    _textController.clear();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      helpText: 'When did this message arrive?',
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _remove(List<Map<String, Object?>> left, String said) async {
    await _book.change((c) => c.copyWith(messages: left));
    if (mounted) showUndo(context, ref, said);
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _dateLabel(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final today = DateTime.now();
    if (_isSameDay(date, today)) return 'Today';
    if (_isSameDay(date, today.subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  IconData _stageIcon(ScamStage stage) => switch (stage) {
    ScamStage.firstContact => Icons.waving_hand_outlined,
    ScamStage.trustBuilding => Icons.favorite_outline,
    ScamStage.crisisOrOpportunity => Icons.crisis_alert_outlined,
    ScamStage.paymentRequest => Icons.payments_outlined,
    ScamStage.secrecyOrUrgency => Icons.timer_outlined,
    ScamStage.recoveryOffer => Icons.replay_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stored =
        ref.watch(caseBookProvider).current?.messages ??
        const <Map<String, Object?>>[];
    final messages = [for (final m in stored) CaseMessage.fromJson(m)];
    CaseAnalysis? analysis;
    try {
      analysis = analyzeCase(messages, engine: ref.watch(engineProvider));
    } catch (_) {
      // The messages stay readable without the checker.
    }
    final shown = analysis?.messages ?? messages;

    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('Messages in my case')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Keep the messages from one sender together. Leave out '
              'codes and passwords.',
              style: textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            if (messages.isEmpty)
              SectionCard(
                title: 'No messages yet',
                icon: Icons.timeline_outlined,
                child: Text(
                  'Add the first message below, exactly as you got '
                  'it. Add more as they arrive.',
                  style: textTheme.bodyLarge,
                ),
              )
            else ...[
              if (analysis != null)
                _scoreCard(context, analysis)
              else
                const CheckAnotherWay(),
              const SizedBox(height: 8),
              for (var i = 0; i < shown.length; i++) ...[
                if (analysis?.firstRedIndex == i)
                  Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 4),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: WireBrakeColors.dangerLight,
                      borderRadius: BorderRadius.circular(WbRadius.md),
                      border: Border.all(
                        color: WireBrakeColors.danger,
                        width: 1.6,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.dangerous,
                          color: WireBrakeColors.danger,
                          size: 28,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'This is where it turned red. From here '
                            'on, do not pay, and check with family '
                            'or your bank on a number you trust.',
                            style: textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                _messageCard(
                  context,
                  shown[i],
                  checked: analysis != null,
                  onRemove: () => _remove([
                    for (final (n, m) in stored.indexed)
                      if (n != i) m,
                  ], 'Message removed.'),
                ),
              ],
            ],
            const SizedBox(height: 20),
            SectionCard(
              title: 'Add a message',
              icon: Icons.add_comment_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _textController,
                    minLines: 3,
                    maxLines: 8,
                    style: textTheme.bodyLarge,
                    decoration: const InputDecoration(
                      labelText: 'Paste the message here',
                      hintText: 'Exactly as you got it.',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text('Date it arrived: ${_dateLabel(_date)}'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: textTheme.bodyLarge?.copyWith(
                        color: WireBrakeColors.danger,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  BigButton(
                    label: 'Add to timeline',
                    icon: Icons.add,
                    onPressed: _addMessage,
                  ),
                ],
              ),
            ),
            const KeepCaseCard(),
            if (messages.isNotEmpty)
              TextButton.icon(
                onPressed: () => _remove(const [], 'Messages removed.'),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove all messages'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _scoreCard(BuildContext context, CaseAnalysis analysis) {
    final textTheme = Theme.of(context).textTheme;
    final level = analysis.level;
    final percent = (analysis.caseScore * 100).round();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: riskBackground(level),
        borderRadius: BorderRadius.circular(WbRadius.lg),
        border: Border.all(color: riskColor(level), width: 1.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(riskIcon(level), color: riskColor(level), size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Whole case: ${riskLabel(level)}',
                  style: textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            level == RiskLevel.low
                ? 'No known warning signs. That doesn’t make it safe.'
                : 'Risk score $percent out of 100, from '
                      '${analysis.messages.length} '
                      '${analysis.messages.length == 1 ? 'message' : 'messages'}.',
            style: textTheme.bodyLarge,
          ),
          if (level != RiskLevel.low) ...[
            const SizedBox(height: 14),
            RiskMeter(level: level),
          ],
          if (analysis.stageSequence.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('How it unfolded:', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final stage in analysis.stageSequence)
                  StatusPill(
                    label: stage.label,
                    icon: _stageIcon(stage),
                    color: WireBrakeColors.steel,
                    background: WireBrakeColors.surfaceHigh,
                  ),
              ],
            ),
            if (analysis.bonusApplied > 0) ...[
              const SizedBox(height: 10),
              Text(
                'The steps arrived in the order scams usually follow, '
                'which raises the score.',
                style: textTheme.bodyMedium,
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _messageCard(
    BuildContext context,
    CaseMessage message, {
    required bool checked,
    required VoidCallback onRemove,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final stage = message.stage ?? ScamStage.firstContact;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (checked) ...[
                  StatusPill(
                    label: stage.label,
                    icon: _stageIcon(stage),
                    color: WireBrakeColors.steel,
                    background: WireBrakeColors.surfaceHigh,
                  ),
                  StatusPill(
                    label: riskLabel(message.level),
                    icon: riskIcon(message.level),
                    color: riskColor(message.level),
                    background: riskBackground(message.level),
                  ),
                ],
                StatusPill(
                  label: _dateLabel(message.date),
                  icon: Icons.calendar_today_outlined,
                  color: WireBrakeColors.textSecondary,
                  background: WireBrakeColors.surfaceHigh,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(message.text, style: textTheme.bodyLarge),
            if (message.hits.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final type in message.hits.toSet())
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_outlined,
                        color: WireBrakeColors.amber,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          signalLabel(type),
                          style: textTheme.bodyLarge,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
