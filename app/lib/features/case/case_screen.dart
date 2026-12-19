import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import 'case_store.dart';

/// Case timeline: messages from one sender, in order, with the stage
/// each one resembles and a marker where the risk turned red.
///
/// Everything stays on this phone (secure storage, see [CaseStore]).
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
  List<CaseMessage> _messages = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final messages = await ref.read(caseStoreProvider).load();
    if (!mounted) return;
    setState(() {
      _messages = messages;
      _loading = false;
    });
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
    final analyzed = CaseMessage.fromAnalysis(
      text,
      date,
      ref.read(engineProvider).analyze(text),
    );
    final messages = await ref.read(caseStoreProvider).add(analyzed);
    if (!mounted) return;
    setState(() {
      _messages = messages;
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

  Future<void> _deleteCase() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this case?'),
        content: const Text(
          'All messages in this case will be removed from this phone. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep case'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete case'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(caseStoreProvider).deleteCase();
    if (!mounted) return;
    setState(() => _messages = const []);
  }

  Future<void> _removeMessage(int index) async {
    final messages = await ref.read(caseStoreProvider).removeAt(index);
    if (!mounted) return;
    setState(() => _messages = messages);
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
    final analysis = analyzeCase(_messages, engine: ref.watch(engineProvider));

    return Scaffold(
      appBar: AppBar(title: const Text('Case timeline')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              cacheExtent: 10000,
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Keep the messages from one sender together and see '
                  'how the story unfolded. Everything stays on this '
                  'phone.',
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: 16),
                if (_messages.isEmpty)
                  SectionCard(
                    title: 'No messages yet',
                    icon: Icons.timeline_outlined,
                    child: Text(
                      'Add the first message below, exactly as you got '
                      'it. Add more as they arrive. WireBrake will '
                      'label each step and mark where the risk turned '
                      'red.',
                      style: textTheme.bodyLarge,
                    ),
                  )
                else ...[
                  _scoreCard(context, analysis),
                  const SizedBox(height: 8),
                  for (var i = 0; i < analysis.messages.length; i++) ...[
                    if (analysis.firstRedIndex == i)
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
                    _messageCard(context, analysis.messages[i], i),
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
                if (_messages.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  BigButton(
                    label: 'Delete this case',
                    icon: Icons.delete_outline,
                    filled: false,
                    onPressed: _deleteCase,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Deleting removes every message in this case from '
                    'this phone. Nothing was ever sent anywhere.',
                    style: textTheme.bodyMedium,
                  ),
                ],
              ],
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
            'Risk score $percent out of 100, from '
            '${analysis.messages.length} '
            '${analysis.messages.length == 1 ? 'message' : 'messages'}. '
            'A low score does not prove a conversation is safe.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 14),
          RiskMeter(level: level),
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

  Widget _messageCard(BuildContext context, CaseMessage message, int index) {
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
                onPressed: () => _removeMessage(index),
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
