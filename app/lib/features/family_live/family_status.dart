import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/family_link.dart';
import '../../core/widgets/common.dart';
import 'family_store.dart';

/// Title and text for an alert or answer that just arrived.
(String, String) familyNewsWords(FamilyLink link, FamilyEvent event) {
  final name = link.name;
  return switch (event.kind) {
    FamilyKinds.help => (
      '$name needs your help now',
      'Someone may be pressuring them for money. Call them on the number '
          'you already have.',
    ),
    FamilyKinds.aboutToPay => (
      '$name may be about to pay a scammer',
      'WireBrake showed them its strongest warning.${_details(event)} '
          'Call them now.',
    ),
    FamilyKinds.paid => (
      '$name may have paid a scammer',
      'The first hours matter.${_details(event)} Call them and help them '
          'call their bank.',
    ),
    FamilyKinds.stop => (
      '$name says STOP',
      'Do not pay. Do not read out a code. Hang up first.',
    ),
    FamilyKinds.calling => (
      '$name is calling you',
      'Hang up any other call and answer.',
    ),
    _ => ('Test alert from $name', 'Family alerts work on this phone.'),
  };
}

String _details(FamilyEvent event) {
  final amount = switch (event.band) {
    'under_500' => r'under $500',
    '500_5000' => r'$500 to $5,000',
    '5000_50000' => r'$5,000 to $50,000',
    'over_50000' => r'over $50,000',
    _ => null,
  };
  final way = switch (event.rail) {
    'wire' => 'by wire',
    'gift_card' => 'with gift cards',
    'crypto' || 'crypto_atm' => 'in crypto',
    'cash_courier' || 'overnight_mail' => 'in cash',
    'credit_card' => 'with a card',
    'check' => 'by check',
    'p2p' => 'with a payment app',
    _ => null,
  };
  if (amount == null && way == null) return '';
  return ' It is ${[?amount, ?way].join(' ')}.';
}

/// What happened to the last alert this phone sent to [link].
String familyAnswer(FamilyLink link, FamilyEvent alert) {
  final answers = {
    for (final e in link.events)
      if (!link.mine(e) && e.re == alert.id) e.kind,
  };
  final name = link.name;
  if (answers.contains(FamilyKinds.stop)) {
    return '$name says STOP. Do not pay.';
  }
  if (answers.contains(FamilyKinds.calling)) {
    return '$name is calling you. Hang up any other call.';
  }
  if (answers.contains(FamilyKinds.got)) {
    return '$name\'s phone got your alert. Wait for an answer, or call.';
  }
  return 'Sent to $name. Their phone has not picked it up yet, so call too.';
}

/// Alerts linked family from any warning, then shows their answer. Takes
/// no space until a phone is linked.
class FamilyStatus extends ConsumerStatefulWidget {
  const FamilyStatus({super.key, required this.kind, this.amount, this.rail});

  final String kind;
  final double? amount;
  final String? rail;

  @override
  ConsumerState<FamilyStatus> createState() => _FamilyStatusState();
}

class _FamilyStatusState extends ConsumerState<FamilyStatus> {
  bool _busy = false;
  bool _failed = false;

  static const _recent = Duration(hours: 2);

  Future<void> _alert() async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    final sent = await ref
        .read(familyLiveProvider.notifier)
        .alert(widget.kind, amount: widget.amount, rail: widget.rail);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = sent.isEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    final links = [
      for (final l in ref.watch(familyLiveProvider).links)
        if (l.joined) l,
    ];
    if (links.isEmpty) return const SizedBox.shrink();
    final textTheme = Theme.of(context).textTheme;
    final since = DateTime.now().subtract(_recent);
    final sent = [
      for (final link in links)
        if (link.events
                .where(
                  (e) =>
                      link.mine(e) &&
                      FamilyKinds.alerts.contains(e.kind) &&
                      e.kind != FamilyKinds.test &&
                      e.time.isAfter(since),
                )
                .firstOrNull
            case final alert?)
          familyAnswer(link, alert),
    ];
    final names = links.map((l) => l.name).join(' and ');
    return SectionCard(
      title: 'Family alert',
      icon: Icons.notifications_active_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sent.isEmpty)
            Text(
              'Tell $names right now. They can answer STOP.',
              style: textTheme.bodyLarge,
            ),
          for (final line in sent)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(line, style: textTheme.titleMedium),
              ),
            ),
          if (_failed)
            Text(
              'The alert did not go through. Call $names instead.',
              style: textTheme.bodyLarge?.copyWith(
                color: WireBrakeColors.danger,
              ),
            ),
          const SizedBox(height: 12),
          BigButton(
            label: _busy
                ? 'Sending...'
                : sent.isEmpty
                ? 'Alert $names'
                : 'Alert $names again',
            icon: Icons.notifications_active_outlined,
            filled: sent.isEmpty,
            onPressed: _busy ? null : _alert,
          ),
        ],
      ),
    );
  }
}
