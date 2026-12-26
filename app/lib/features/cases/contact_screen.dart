import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/services/outside.dart';
import '../../core/services/phone_actions.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';
import 'case_book.dart';
import 'case_widgets.dart';

class ContactArgs {
  const ContactArgs({
    this.kind = ContactKind.bank,
    this.method,
    this.who = WhoPaid.me,
  });

  final ContactKind kind;

  /// The payment to ask about. Null when nothing has been sent.
  final RecoveryMethod? method;
  final WhoPaid who;
}

/// Opens the dialer and notes only that it opened.
Future<void> dialForCase(
  BuildContext context,
  WidgetRef ref,
  ContactKind kind,
  String phone,
) async {
  if (!await openDialer(context, ref, phone)) return;
  await ref
      .read(caseBookProvider.notifier)
      .change(
        (c) => c.putContact(
          ContactAttempt(
            id: newId(),
            kind: kind,
            at: DateTime.now(),
            outcome: ContactOutcome.opened,
          ),
        ),
      );
}

/// Reaching the bank, or someone the user already knew, through a contact
/// that did not come from the request.
class ContactScreen extends ConsumerWidget {
  const ContactScreen({super.key, this.args = const ContactArgs()});

  final ContactArgs args;

  bool get _bank => args.kind == ContactKind.bank;

  String _script(CaseFile c) {
    if (!_bank) {
      return 'I got a message with new payment details in your name. Did you '
          'send it?';
    }
    final method =
        args.method ??
        c.methods.where((m) => recoveryRoute(m).bank).firstOrNull ??
        c.payments
            .map((p) => p.method)
            .whereType<RecoveryMethod>()
            .where((m) => recoveryRoute(m).bank)
            .firstOrNull ??
        (c.paid ? RecoveryMethod.unsure : null);
    if (method != null) return recoveryScript(recoveryRoute(method), args.who);
    if (c.reason == DemandReason.withdraw) {
      return 'Someone wants me to pay before I can take my money out. Can I '
          'speak with your fraud team?';
    }
    return 'Someone claiming to be from your bank wants me to move money. '
        'Can I speak with your fraud team and check whether there is a real '
        'problem?';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final book = ref.watch(caseBookProvider);
    final c = book.current ?? ref.read(caseBookProvider.notifier).current;
    final last = c.contacts.where((a) => a.kind == args.kind).lastOrNull;
    final script = _script(c);
    return Scaffold(
      appBar: AppBar(
        title: Text(_bank ? 'Contact my bank' : 'Check another way'),
      ),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          const WhatHappenedCard(),
          if (last?.outcome == ContactOutcome.reached)
            _AfterReached(bank: _bank)
          else if (last?.outcome == ContactOutcome.noAnswer)
            _OtherWays(bank: _bank),
          Text(
            _bank
                ? 'Use a number you already have, not one from the request.'
                : 'Use a number you had before this request.',
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'The name or number on your screen can be faked.',
            style: textTheme.bodyLarge,
          ),
          if (_bank) const _BankNumbers() else const _KnownNumber(),
          SectionCard(
            title: 'What to say',
            icon: Icons.record_voice_over_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('“$script”', style: textTheme.titleMedium),
                TextButton.icon(
                  onPressed: () => ref.read(outsideProvider).copy(script),
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Copy these words'),
                ),
              ],
            ),
          ),
          SectionCard(
            title: 'If someone can see your screen',
            icon: Icons.visibility_outlined,
            child: Text(
              'Use a different phone, or go to a branch and speak in person.',
              style: textTheme.bodyLarge,
            ),
          ),
          if (last?.outcome != ContactOutcome.noAnswer) _OtherWays(bank: _bank),
          const KeepCaseCard(),
        ],
      ),
    );
  }
}

class _BankNumbers extends ConsumerWidget {
  const _BankNumbers();

  static String _source(SavedBank bank) => bank.savedAt == null
      ? 'You typed this number in.'
      : 'You copied this from your card or statement on '
            '${DateFormat('MMM d, y').format(bank.savedAt!)}.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final banks = ref.watch(banksProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final bank in banks)
          SectionCard(
            title: bank.name,
            icon: Icons.account_balance_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(showPhone(bank.phone), style: textTheme.titleLarge),
                Text(
                  '${_source(bank)} WireBrake hasn’t checked it.',
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                BigButton(
                  label: 'Open the dialer',
                  icon: Icons.call_outlined,
                  onPressed: () =>
                      dialForCase(context, ref, ContactKind.bank, bank.phone),
                ),
              ],
            ),
          ),
        SectionCard(
          title: banks.isEmpty ? 'Find the number' : 'Another card or bank',
          icon: Icons.credit_card_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const StepList(
                'Turn over your bank card. The number is on the back. '
                'Without a card, look at the top of a paper statement. Or '
                'open the bank app you normally use and look for Help.',
              ),
              const SizedBox(height: 12),
              const _TypedNumber(kind: ContactKind.bank),
              TextButton.icon(
                onPressed: () => context.push('/my-bank'),
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save it for next time'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _KnownNumber extends ConsumerWidget {
  const _KnownNumber();

  @override
  Widget build(BuildContext context, WidgetRef ref) => const SectionCard(
    title: 'Find a number you already had',
    icon: Icons.contact_phone_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StepList(
          'Look in your own contacts. Or find an old bill, contract or '
          'receipt from before this request. Don’t use the new message.',
        ),
        SizedBox(height: 12),
        _TypedNumber(kind: ContactKind.knownContact),
      ],
    ),
  );
}

/// Dial a number the user reads from a card or paper, without saving it.
class _TypedNumber extends ConsumerStatefulWidget {
  const _TypedNumber({required this.kind});

  final ContactKind kind;

  @override
  ConsumerState<_TypedNumber> createState() => _TypedNumberState();
}

class _TypedNumberState extends ConsumerState<_TypedNumber> {
  final _phone = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _dial() async {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    final check = NumberChecker(
      pack: ref.read(safetyPackProvider),
    ).check(_phone.text);
    final String? error;
    if (digits.length < 7) {
      error = 'Type the whole number.';
    } else if (check.needsPause) {
      error = 'Check this number again. ${check.reasons.first.text}';
    } else {
      error = null;
    }
    setState(() => _error = error);
    if (error != null) return;
    await dialForCase(context, ref, widget.kind, _phone.text);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        maxLength: 20,
        style: Theme.of(context).textTheme.bodyLarge,
        decoration: InputDecoration(
          labelText: 'Type the number you found',
          counterText: '',
          errorText: _error,
          errorMaxLines: 6,
        ),
      ),
      const SizedBox(height: 10),
      BigButton(
        label: 'Open the dialer with this',
        icon: Icons.dialpad,
        filled: false,
        onPressed: _dial,
      ),
    ],
  );
}

class _OtherWays extends StatelessWidget {
  const _OtherWays({required this.bank});

  final bool bank;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SectionCard(
      title: 'Another way',
      icon: Icons.alt_route,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            bank
                ? 'Try the bank app you normally use, or go to a branch. Lines '
                      'can be busy. It is fine to try again.'
                : 'Visit in person, or write to an address you used before.',
            style: textTheme.bodyLarge,
          ),
          if (bank)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: BigButton(
                label: 'Official numbers',
                icon: Icons.phone_forwarded_outlined,
                filled: false,
                onPressed: () => context.push('/official'),
              ),
            ),
          const ActionButton(NextAction.askSomeone, filled: false),
          const ActionButton(NextAction.privateCard, filled: false),
        ],
      ),
    );
  }
}

class _AfterReached extends StatelessWidget {
  const _AfterReached({required this.bank});

  final bool bank;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'You reached someone',
    icon: Icons.check,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          bank
              ? 'Write down who you spoke with, the reference number, and '
                    'when they will reply.'
              : 'If they didn’t send the request, don’t pay it.',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        if (bank) ...[
          BigButton(
            label: 'Write down what they said',
            icon: Icons.fact_check_outlined,
            onPressed: () => context.push('/after-report'),
          ),
          const SizedBox(height: 10),
        ],
        BigButton(
          label: 'Add a note or next step',
          icon: Icons.edit_note,
          filled: false,
          onPressed: () => context.push('/case-file'),
        ),
      ],
    ),
  );
}
