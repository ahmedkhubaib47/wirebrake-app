import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/widgets/common.dart';
import '../help/ask_family_screen.dart';
import 'money_store.dart';

final _dollars = NumberFormat.currency(symbol: r'$', decimalDigits: 0);

/// Adds up what has gone to one website or person. The largest losses
/// are many ordinary-looking payments over months.
class MoneyOutScreen extends ConsumerStatefulWidget {
  const MoneyOutScreen({super.key});

  @override
  ConsumerState<MoneyOutScreen> createState() => _MoneyOutScreenState();
}

class _MoneyOutScreenState extends ConsumerState<MoneyOutScreen> {
  final _name = TextEditingController();
  List<MoneyTrack> _tracks = [];
  bool _isPlatform = true;
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(moneyStoreProvider).load().then((tracks) {
      if (mounted) {
        setState(() {
          _tracks = tracks;
          _loaded = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _store(List<MoneyTrack> tracks) async {
    setState(() => _tracks = tracks);
    try {
      await ref.read(moneyStoreProvider).save(tracks);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'This could not be saved on your phone.');
      }
    }
  }

  Future<void> _add() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Type a name first.');
      return;
    }
    _name.clear();
    _error = null;
    FocusScope.of(context).unfocus();
    await _store([
      MoneyTrack(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        isPlatform: _isPlatform,
      ),
      ..._tracks,
    ]);
  }

  Future<void> _remove(MoneyTrack track) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Remove ${track.name}?'),
        content: const Text(
          'If you may need to report this, write the payments down first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await _store([
      for (final t in _tracks)
        if (t.id != track.id) t,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Money I have sent')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Write down each payment to a trading site, a game, a job site, '
            'or someone you met online. Seeing the total helps you decide.',
            style: textTheme.bodyLarge,
          ),
          SectionCard(
            title: 'Who gets the money?',
            icon: Icons.add_circle_outline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _name,
                  maxLength: 60,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: textTheme.bodyLarge,
                  decoration: const InputDecoration(
                    labelText: 'Name of the site or person',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (value, label) in const [
                      (true, 'A website or app'),
                      (false, 'A person'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _isPlatform == value,
                        onSelected: (_) => setState(() => _isPlatform = value),
                      ),
                  ],
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      _error!,
                      style: textTheme.bodyLarge?.copyWith(
                        color: WireBrakeColors.danger,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                BigButton(
                  label: 'Start a list',
                  icon: Icons.playlist_add,
                  onPressed: _loaded ? _add : null,
                ),
              ],
            ),
          ),
          for (final track in _tracks)
            _TrackCard(
              key: ValueKey(track.id),
              track: track,
              onChanged: (changed) => _store([
                for (final t in _tracks) t.id == changed.id ? changed : t,
              ]),
              onRemove: () => _remove(track),
            ),
          const SizedBox(height: 8),
          Text(
            'Saved only on this phone. WireBrake cannot see your bank '
            'account, so it knows only what you type.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _TrackCard extends StatefulWidget {
  const _TrackCard({
    super.key,
    required this.track,
    required this.onChanged,
    required this.onRemove,
  });

  final MoneyTrack track;
  final ValueChanged<MoneyTrack> onChanged;
  final VoidCallback onRemove;

  @override
  State<_TrackCard> createState() => _TrackCardState();
}

class _TrackCardState extends State<_TrackCard> {
  final _amount = TextEditingController();
  DateTime? _date;
  String? _error;

  MoneyTrack get _track => widget.track;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _addPayment() {
    final amount = double.tryParse(
      _amount.text.replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    if (amount == null || amount <= 0 || amount > 100000000) {
      setState(() => _error = 'Type the amount in dollars.');
      return;
    }
    FocusScope.of(context).unfocus();
    widget.onChanged(
      _track.copyWith(
        payments: [
          ..._track.payments,
          MoneyPayment(at: _date ?? DateTime.now(), amount: amount),
        ],
      ),
    );
    setState(() {
      _amount.clear();
      _date = null;
      _error = null;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final advice = adviseOnMoney(_track);
    final payments = [..._track.payments]..sort((a, b) => b.at.compareTo(a.at));
    final warn = advice.level != RiskLevel.low;
    return SectionCard(
      title: _track.name,
      icon: _track.isPlatform ? Icons.language : Icons.person_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${_dollars.format(_track.total)} sent',
            style: textTheme.headlineMedium,
          ),
          Text(
            payments.length == 1 ? '1 payment' : '${payments.length} payments',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: riskBackground(advice.level),
              borderRadius: BorderRadius.circular(WbRadius.sm),
              border: Border.all(color: riskColor(advice.level), width: 1.6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      riskIcon(advice.level),
                      color: riskColor(advice.level),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(advice.headline, style: textTheme.titleLarge),
                    ),
                  ],
                ),
                for (final reason in advice.reasons)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('• $reason', style: textTheme.bodyLarge),
                  ),
                const SizedBox(height: 8),
                Text(
                  advice.nextStep,
                  style: textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (warn) ...[
            const SizedBox(height: 12),
            BigButton(
              label: 'Ask my family',
              icon: Icons.sms_outlined,
              onPressed: () => context.push(
                '/ask-family',
                extra: AskFamilyArgs(
                  story: _track.isPlatform
                      ? 'an investment or website'
                      : 'someone I know online',
                  level: advice.level.name,
                ),
              ),
            ),
          ],
          if (advice.level == RiskLevel.danger) ...[
            const SizedBox(height: 10),
            BigButton(
              label: 'What to do after paying',
              icon: Icons.receipt_long_outlined,
              filled: false,
              onPressed: () => context.push('/recovery'),
            ),
          ],
          const SizedBox(height: 16),
          for (final (question, value, save) in [
            (
              'Has money come back to your own bank account?',
              _track.gotMoneyBack,
              (bool v) => _track.copyWith(gotMoneyBack: v),
            ),
            (
              'Do they want a fee before you can take money out?',
              _track.feeToWithdraw,
              (bool v) => _track.copyWith(feeToWithdraw: v),
            ),
            (
              _track.isPlatform
                  ? 'Have you met the person who told you about it?'
                  : 'Have you met them face to face?',
              _track.metInPerson,
              (bool v) => _track.copyWith(metInPerson: v),
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(question, style: textTheme.titleMedium),
                  Wrap(
                    spacing: 10,
                    children: [
                      for (final (label, answer) in const [
                        ('Yes', true),
                        ('No', false),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: value == answer,
                          onSelected: (_) => widget.onChanged(save(answer)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: textTheme.bodyLarge,
            decoration: InputDecoration(
              labelText: 'Payment amount',
              prefixText: '\$ ',
              errorText: _error,
            ),
          ),
          TextButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event_outlined),
            label: Text(
              _date == null
                  ? 'Paid today'
                  : 'Paid ${DateFormat('MMM d, y').format(_date!)}',
            ),
          ),
          BigButton(
            label: 'Add this payment',
            icon: Icons.add,
            filled: false,
            onPressed: _addPayment,
          ),
          const SizedBox(height: 8),
          for (final p in payments.take(30))
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${DateFormat('MMM d, y').format(p.at)}: '
                    '${_dollars.format(p.amount)}',
                    style: textTheme.bodyLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Remove this payment',
                  icon: const Icon(Icons.close),
                  onPressed: () => widget.onChanged(
                    _track.copyWith(
                      payments: [
                        for (final other in _track.payments)
                          if (!identical(other, p)) other,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          TextButton.icon(
            onPressed: widget.onRemove,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Remove this list'),
          ),
        ],
      ),
    );
  }
}
