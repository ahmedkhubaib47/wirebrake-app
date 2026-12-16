import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/common.dart';

enum PaymentType { wire, giftCard, crypto, cashCourier, card }

String paymentLabel(PaymentType type) => switch (type) {
  PaymentType.wire => 'Wire transfer',
  PaymentType.giftCard => 'Gift cards',
  PaymentType.crypto => 'Crypto',
  PaymentType.cashCourier => 'Cash picked up by a courier',
  PaymentType.card => 'Debit or credit card',
};

String paymentWarning(PaymentType type) => switch (type) {
  PaymentType.wire =>
    'Wires are very hard to reverse. Banks and government agencies '
        'never ask you to wire money to fix a problem.',
  PaymentType.giftCard =>
    'No real company or agency takes gift cards as payment. If '
        'someone asks for gift card numbers, it is a scam.',
  PaymentType.crypto =>
    'Crypto payments cannot be undone and cannot be traced back '
        'easily. Scammers love crypto for that reason.',
  PaymentType.cashCourier =>
    'No bank or agency sends a courier to collect cash. This is a '
        'known scam pattern.',
  PaymentType.card =>
    'Card payments can sometimes be disputed, but only if you act '
        'fast. Check who is really charging you.',
};

/// Cooling-off time grows with the amount. Bigger loss, stronger brake.
Duration coolingOffFor(double amountUsd) {
  if (amountUsd < 1000) return const Duration(minutes: 10);
  if (amountUsd < 10000) return const Duration(hours: 1);
  return const Duration(hours: 12);
}

String coolingOffLabel(double amountUsd) {
  if (amountUsd < 1000) return '10 minutes';
  if (amountUsd < 10000) return '1 hour';
  return 'overnight (about 12 hours)';
}

const brakeChecklist = <String>[
  'I verified who this really is (family safe word, or I called the bank on the number on my card).',
  'I called back on a number I already had saved, not a number from the message or caller.',
  'I told a family member or trusted friend about this payment.',
  'I checked with my bank or card company and told them what is happening.',
];

/// The brake: friction before money moves. It never blocks a payment;
/// it slows things down, explains, and asks for verification.
class BrakeScreen extends StatefulWidget {
  const BrakeScreen({super.key});

  @override
  State<BrakeScreen> createState() => _BrakeScreenState();
}

class _BrakeScreenState extends State<BrakeScreen> {
  PaymentType _type = PaymentType.wire;
  final TextEditingController _amountController = TextEditingController();
  final List<bool> _checked = List.filled(brakeChecklist.length, false);
  Timer? _timer;
  Duration? _remaining;
  bool _timerDone = false;
  bool _overridden = false;

  double get _amount =>
      double.tryParse(
        _amountController.text.replaceAll(RegExp(r'[^0-9.]'), ''),
      ) ??
      0;

  bool get _checklistComplete => _checked.every((c) => c);

  @override
  void dispose() {
    _timer?.cancel();
    _amountController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() {
      _remaining = coolingOffFor(_amount);
      _timerDone = false;
      _overridden = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        final next = (_remaining ?? Duration.zero) - const Duration(seconds: 1);
        if (next <= Duration.zero) {
          _remaining = Duration.zero;
          _timerDone = true;
          timer.cancel();
        } else {
          _remaining = next;
        }
      });
    });
  }

  Future<void> _override() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Skip the waiting time?'),
        content: const Text(
          'Waiting is the strongest protection there is. Scammers need '
          'you to act before you think or talk to anyone. If this is a '
          'real emergency, it can almost always wait. Are you sure you '
          'want to skip the rest of the cooling-off time?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep waiting'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: WireBrakeColors.brakeDeep,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, skip the wait'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      _timer?.cancel();
      setState(() {
        _overridden = true;
        _timerDone = true;
        _remaining = Duration.zero;
      });
    }
  }

  String _formatRemaining(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);
    if (hours > 0) return '$hours h $minutes min left';
    if (minutes > 0) return '$minutes min $seconds s left';
    return '$seconds s left';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final amount = _amount;
    return Scaffold(
      appBar: AppBar(title: const Text('Start the brake')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'About to send money? Slow down here first. WireBrake will '
            'never block your money. It just makes sure the decision is '
            'really yours.',
            style: textTheme.bodyLarge,
          ),
          SectionCard(
            title: 'How are you being asked to pay?',
            icon: Icons.payments_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final type in PaymentType.values)
                      ChoiceChip(
                        label: Text(paymentLabel(type)),
                        selected: _type == type,
                        onSelected: (_) => setState(() => _type = type),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(paymentWarning(_type), style: textTheme.bodyLarge),
              ],
            ),
          ),
          SectionCard(
            title: 'How much?',
            icon: Icons.attach_money,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: textTheme.bodyLarge,
                  decoration: const InputDecoration(
                    labelText: 'Amount in dollars',
                    prefixText: '\$ ',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                Text(
                  amount <= 0
                      ? 'Enter the amount to see the suggested waiting '
                            'time.'
                      : 'Suggested cooling-off time for this amount: '
                            '${coolingOffLabel(amount)}.',
                  style: textTheme.bodyLarge,
                ),
              ],
            ),
          ),
          SectionCard(
            title: 'Before any money moves',
            icon: Icons.checklist_outlined,
            child: Column(
              children: [
                for (var i = 0; i < brakeChecklist.length; i++)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _checked[i],
                    onChanged: (value) =>
                        setState(() => _checked[i] = value ?? false),
                    title: Text(brakeChecklist[i]),
                  ),
              ],
            ),
          ),
          SectionCard(
            title: 'Cooling-off timer',
            icon: Icons.timer_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_remaining == null)
                  Text(
                    'Start the timer and use the time to verify. A real '
                    'emergency can wait; a scam cannot.',
                    style: textTheme.bodyLarge,
                  )
                else if (!_timerDone)
                  Text(
                    _formatRemaining(_remaining!),
                    style: textTheme.headlineMedium,
                  )
                else
                  Text(
                    _overridden
                        ? 'You chose to skip the wait. Please still '
                              'finish the checklist above and talk to '
                              'family before paying.'
                        : 'Cooling-off time is over. If you verified '
                              'everything above, the decision is yours.',
                    style: textTheme.bodyLarge,
                  ),
                const SizedBox(height: 12),
                if (_remaining == null || _timerDone)
                  BigButton(
                    label: _timerDone
                        ? 'Restart the cooling-off timer'
                        : 'Start cooling-off timer',
                    icon: Icons.play_arrow,
                    onPressed: amount > 0 ? _startTimer : null,
                  )
                else
                  BigButton(
                    label: 'Skip the wait (not recommended)',
                    icon: Icons.fast_forward,
                    filled: false,
                    onPressed: _checklistComplete ? _override : null,
                  ),
                if (_remaining != null && !_timerDone && !_checklistComplete)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'The skip button unlocks only after every checklist '
                      'item above is done.',
                      style: textTheme.bodyMedium,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          BigButton(
            label: 'Alert a trusted contact instead',
            icon: Icons.people_outline,
            filled: false,
            onPressed: () => context.push('/family?level=suspicious'),
          ),
          const SizedBox(height: 12),
          Text(
            'If someone is pressuring you to skip these steps, that '
            'pressure is itself the biggest warning sign.',
            style: textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}
