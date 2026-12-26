import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/services/brake_policy.dart';
import '../../core/services/counters.dart';
import '../../core/services/family_link.dart';
import '../../core/services/phone_actions.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';
import '../cases/case_book.dart';
import '../family_live/family_status.dart';
import '../family_live/family_store.dart';
import '../help/ask_family_screen.dart';
import '../help/my_bank_screen.dart';
import '../recovery/first_call.dart';

/// How the money would move. Names mirror the engine's PaymentRail plus
/// creditCard (manual entry only), and match brake_policy.json weights.
enum PaymentType {
  wire,
  p2p,
  giftCard,
  crypto,
  cryptoAtm,
  cashCourier,
  overnightMail,
  creditCard,
  check,
  other,
}

String paymentLabel(PaymentType type) => switch (type) {
  PaymentType.wire => 'Wire transfer',
  PaymentType.p2p => 'Zelle, Venmo, Cash App',
  PaymentType.giftCard => 'Gift cards',
  PaymentType.crypto => 'Crypto',
  PaymentType.cryptoAtm => 'Crypto ATM',
  PaymentType.cashCourier => 'Cash picked up by a courier',
  PaymentType.overnightMail => 'Cash by overnight mail',
  PaymentType.creditCard => 'Debit or credit card',
  PaymentType.check => 'Check',
  PaymentType.other => 'Something else',
};

String paymentWarning(PaymentType type) => switch (type) {
  PaymentType.wire =>
    'Wires are very hard to reverse. Banks and government agencies '
        'never ask you to wire money to fix a problem.',
  PaymentType.p2p =>
    'Payment-app transfers are usually instant and hard to undo, '
        'especially to someone new.',
  PaymentType.giftCard =>
    'No real company or agency takes gift cards as payment. If '
        'someone asks for gift card numbers, it is a scam.',
  PaymentType.crypto => 'Crypto payments usually can’t be reversed.',
  PaymentType.cryptoAtm =>
    'No real agency or company asks you to feed cash into a crypto '
        'ATM. That is a known scam pattern.',
  PaymentType.cashCourier =>
    'No bank or agency sends a courier to collect cash. This is a '
        'known scam pattern.',
  PaymentType.overnightMail =>
    'No real agency asks you to mail cash overnight. Once it is gone, '
        'it is gone.',
  PaymentType.creditCard =>
    'Card payments can sometimes be disputed, but only if you act '
        'fast. Check who is really charging you.',
  PaymentType.check =>
    'Checks can bounce days later. Never send money back from a check '
        'someone sent you.',
  PaymentType.other =>
    'If the way to pay feels unusual, that feeling is worth trusting. '
        'Slow down and check first.',
};

PaymentType? paymentTypeForRail(PaymentRail? rail) {
  if (rail == null) return null;
  return PaymentType.values.where((t) => t.name == rail.name).firstOrNull;
}

/// Asked before anything else on this screen.
const brakeContextQuestions = <(String, String)>[
  ('newRecipient', 'Is this going to someone new?'),
  ('secrecy', 'Did they tell you to keep it secret?'),
  ('stayOnCall', 'Did they tell you to stay on the phone?'),
  ('lieToBank', 'Did they tell you what to say to the bank?'),
  ('suppliedContact', 'Did you check using a link or number they gave you?'),
  ('moveSavings', 'Did they ask you to move savings?'),
  ('giftCardCodes', 'Did they ask for gift card codes?'),
  ('payToUnlock', 'Must you pay to unlock money?'),
];

/// The three questions at friction level 1 and above.
const brakeQuestions = <String>[
  'Did they contact you first, out of the blue?',
  'Did they ask you to keep this secret?',
  'Is the way to pay unusual for you?',
];

const callbackScript =
    '"I am going to hang up and call you back on the number I already '
    'have. If this is real, that will be fine." Then hang up, wait a '
    'few minutes, and call the bank or family member on a number you '
    'already trust — never a number from the message or caller.';

/// Arguments when the brake is opened from a verdict, so extraction
/// (amount and rail) and the risk score carry over.
class BrakeArgs {
  const BrakeArgs({this.result, this.earlierConcern = false});
  final bool earlierConcern;

  final AnalysisResult? result;
}

/// The brake: loss-weighted friction before money moves, from
/// brake_policy.json (see BrakePolicy). It never blocks a payment; it
/// slows things down, asks questions, and records the user's decision
/// locally.
class BrakeScreen extends ConsumerStatefulWidget {
  const BrakeScreen({super.key, this.args = const BrakeArgs()});

  final BrakeArgs args;

  @override
  ConsumerState<BrakeScreen> createState() => _BrakeScreenState();
}

class _BrakeScreenState extends ConsumerState<BrakeScreen> {
  /// Until the user chooses, the brake assumes a wire: the cautious guess.
  /// Nothing is shown as selected, so nobody reads it as their answer.
  PaymentType _type = PaymentType.wire;
  bool _typeChosen = false;
  String get _railName => (_typeChosen ? _type : PaymentType.other).name;
  final TextEditingController _amountController = TextEditingController();
  final List<bool?> _answers = List.filled(brakeQuestions.length, null);
  BrakePolicy _policy = BrakePolicy.defaultPolicy;
  final String _requestId = 'ask-${newId()}';
  Timer? _timer;
  Timer? _autoTimer;
  Duration? _remaining;
  bool _timerDone = false;
  String? _outcomeRecorded;
  bool _brakeShownCounted = false;
  bool _onCall = false;
  StoryKind? _story;
  final Map<String, bool?> _context = {};
  ContextDecision get _contextDecision => evaluateContext(
    ContextAnswers(
      story: _story,
      newRecipient: _context['newRecipient'],
      secrecy: _context['secrecy'],
      stayOnCall: _context['stayOnCall'],
      lieToBank: _context['lieToBank'],
      moveSavings: _context['moveSavings'],
      giftCardCodes: _context['giftCardCodes'],
      payToUnlock: _context['payToUnlock'],
      amountKnown: _amount > 0,
    ),
  );

  AnalysisResult? get _result => widget.args.result;

  /// Every question answered "No". An expected bill should not get the
  /// strongest warning only because it is large.
  bool get _calm =>
      !widget.args.earlierConcern &&
      brakeContextQuestions.every(
        (q) => _context.containsKey(q.$1) && _context[q.$1] == false,
      );

  /// Without a checked message, use a cautious middle score and say so.
  double get _riskScore => _result?.score ?? (_calm ? 0.05 : 0.5);

  double get _amount =>
      double.tryParse(
        _amountController.text.replaceAll(RegExp(r'[^0-9.]'), ''),
      ) ??
      0;

  BrakeDecision get _decision => _policy.evaluate(
    _riskScore,
    _amount > 0 ? _amount : null,
    BrakeRail.fromName(_type.name),
  );

  bool get _anyYes => _answers.any((a) => a == true);

  /// A "yes" to any of the three questions raises friction one level.
  int get _effectiveLevel => combineLevels(
    math.max(
      widget.args.earlierConcern || _context['suppliedContact'] == true ? 2 : 0,
      math.min(3, _decision.frictionLevel + (_anyYes ? 1 : 0)),
    ),
    _contextDecision,
  );

  @override
  void initState() {
    super.initState();
    final extraction = _result?.extraction;
    final extractedType = paymentTypeForRail(extraction?.rail);
    if (extractedType != null) {
      _type = extractedType;
      _typeChosen = true;
    }
    // Something already typed in the open case is not asked for again.
    final open = ref.read(caseBookProvider.notifier).current.openRequests;
    if (extraction?.amountUsd != null) {
      _amountController.text = extraction!.amountUsd!.toStringAsFixed(0);
    } else if (open.lastOrNull case CaseEntry(:final minor?, currency: 'USD')) {
      _amountController.text = formatMoney(minor).replaceAll(r'$', '');
    }
    loadBrakePolicy().then((policy) {
      if (mounted) setState(() => _policy = policy);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _countBrakeShown());
    ref.read(deviceServiceProvider).onCall().then((onCall) {
      if (mounted && onCall) setState(() => _onCall = true);
    });
  }

  void _countBrakeShown() {
    if (_brakeShownCounted || !mounted) return;
    _brakeShownCounted = true;
    unawaited(
      ref
          .read(counterServiceProvider)
          .record(
            ref.read(settingsProvider),
            CounterEvent(
              eventType: CounterEvents.brakeShown,
              frictionLevel: _effectiveLevel,
              scamType: _result?.typologies.firstOrNull?.id,
              amountUsd: _amount > 0 ? _amount : null,
              rail: _railName,
              policyVersion: _policy.policyVersion,
            ),
          ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _autoTimer?.cancel();
    _amountController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() {
      _remaining = const Duration(minutes: 10);
      _timerDone = false;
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

  Future<void> _recordOutcome(String outcome) async {
    await ref
        .read(localStoreProvider)
        .recordBrakeOutcome(
          BrakeOutcomeRecord(
            at: DateTime.now(),
            outcome: outcome,
            frictionLevel: _effectiveLevel,
            rail: _railName,
            amountBand: amountBand(_amount > 0 ? _amount : null),
          ),
        );
    unawaited(
      ref
          .read(counterServiceProvider)
          .record(
            ref.read(settingsProvider),
            CounterEvent(
              eventType: CounterEvents.brakeOutcome,
              frictionLevel: _effectiveLevel,
              scamType: _result?.typologies.firstOrNull?.id,
              amountUsd: _amount > 0 ? _amount : null,
              rail: _railName,
              outcome: outcome,
              policyVersion: _policy.policyVersion,
            ),
          ),
    );
    if (!mounted) return;
    if (outcome == 'postponed') {
      // The wait belongs to a request, so the case remembers which one.
      final minor = parseMoney(_amountController.text);
      await ref
          .read(caseBookProvider.notifier)
          .change(
            (c) => c.openRequests.isNotEmpty
                ? c
                : c.put(
                    CaseEntry(
                      id: _requestId,
                      kind: EntryKind.request,
                      minor: minor,
                      at: DateTime.now(),
                      method: _typeChosen ? methodForRail(_type.name) : null,
                    ),
                  ),
          );
      if (!mounted) return;
      unawaited(context.push('/wait'));
    }
    setState(() => _outcomeRecorded = outcome);
  }

  Future<void> _callBankFraudLine() async {
    // There is no single bank fraud number; the safe number is on the
    // back of the user's card. Open the dialer so they can type it,
    // and keep the instruction on screen.
    var launched = false;
    try {
      launched = await ref.read(uriOpenerProvider)(Uri(scheme: 'tel'));
    } catch (_) {
      launched = false;
    }
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Call the fraud number on the back of your bank card.'),
        ),
      );
    }
  }

  /// At the strongest brake, tells linked family without a tap if the
  /// user turned that on. Waits a moment so a half-typed amount does not
  /// set it off.
  void _watchForAutoAlert(int level) {
    final family = ref.watch(familyLiveProvider);
    if (!family.auto || !family.ready || level < 3) {
      _autoTimer?.cancel();
      _autoTimer = null;
      return;
    }
    _autoTimer ??= Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      unawaited(
        ref
            .read(familyLiveProvider.notifier)
            .autoAlert(
              FamilyKinds.aboutToPay,
              amount: _amount > 0 ? _amount : null,
              rail: _typeChosen ? _type.name : null,
            ),
      );
    });
  }

  void _askFamily() {
    context.push(
      '/ask-family',
      extra: AskFamilyArgs(
        story: switch (_story) {
          StoryKind.familyEmergency => 'a family emergency',
          StoryKind.bankOrPolice => 'protecting my bank account',
          StoryKind.government => 'a government bill or fine',
          StoryKind.investment => 'an investment',
          StoryKind.romanceOrFriend => 'someone I met online',
          StoryKind.jobOrBusiness => 'a job or business',
          StoryKind.prizeOrRefund => 'a prize or refund',
          StoryKind.techSupport => 'fixing my computer or phone',
          _ => null,
        },
        amount: _amount > 0 ? _amount : null,
        way: _typeChosen ? paymentWords(_type) : null,
        level: _result?.level.name,
      ),
    );
  }

  Future<void> _callElderFraudHotline() async {
    try {
      await ref.read(uriOpenerProvider)(Uri.parse('tel:1-833-372-8311'));
    } catch (_) {
      // Number stays visible on the button.
    }
  }

  String _formatRemaining(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds.remainder(60);
    return '$minutes:${seconds.toString().padLeft(2, '0')} left';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final level = _effectiveLevel;
    _watchForAutoAlert(level);
    final extraction = _result?.extraction;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final contacts = ref.watch(contactsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Review a payment')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          if (_onCall)
            SectionCard(
              title: 'You are on a call right now',
              icon: Icons.phone_disabled_outlined,
              child: Text(
                'If the person on the phone is telling you to pay, hang up '
                'first. A real bank or agency will not mind. Then call back '
                'on a number you already had.',
                style: textTheme.bodyLarge,
              ),
            ),
          Text(
            'About to send money? Slow down here first. WireBrake will '
            'never block your money. It just makes sure the decision is '
            'really yours.',
            style: textTheme.bodyLarge,
          ),
          if (extraction != null && !extraction.isEmpty)
            SectionCard(
              title: 'From the message you checked',
              icon: Icons.search_outlined,
              child: Text(
                [
                  if (extraction.amountUsd != null)
                    'Amount mentioned: '
                        '\$${extraction.amountUsd!.toStringAsFixed(0)}',
                  if (extraction.rail != null)
                    'Way to pay mentioned: '
                        '${paymentLabel(paymentTypeForRail(extraction.rail) ?? PaymentType.other)}'
                        '${extraction.railDetail != null ? ' (${extraction.railDetail})' : ''}',
                  if (extraction.payeeIsNew) 'The payee or account looks new.',
                  if (extraction.deadlineWords.isNotEmpty)
                    'Deadline pressure: '
                        '${extraction.deadlineWords.join(', ')}.',
                ].join('\n'),
                style: textTheme.bodyLarge,
              ),
            ),
          SectionCard(
            title: 'What did they ask you to do?',
            icon: Icons.record_voice_over_outlined,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (kind, label) in [
                  (StoryKind.familyEmergency, 'Help family in trouble'),
                  (StoryKind.bankOrPolice, 'Protect my bank account'),
                  (StoryKind.government, 'Pay a government bill or fine'),
                  (StoryKind.investment, 'Invest or unlock profits'),
                  (StoryKind.romanceOrFriend, 'Help someone I met online'),
                  (StoryKind.jobOrBusiness, 'A job or business payment'),
                  (StoryKind.prizeOrRefund, 'Claim a prize or refund'),
                  (StoryKind.techSupport, 'Fix my computer or phone'),
                  (StoryKind.unsure, 'I am not sure'),
                ])
                  PickChip(
                    label: Text(label),
                    selected: _story == kind,
                    onSelected: (_) => setState(() => _story = kind),
                  ),
              ],
            ),
          ),
          SectionCard(
            title: 'A few quick questions',
            icon: Icons.help_outline,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (key, q) in brakeContextQuestions) ...[
                  Text(q, style: textTheme.bodyLarge),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (v, label) in [
                        (true, 'Yes'),
                        (false, 'No'),
                        (null, 'Unsure'),
                      ])
                        PickChip(
                          label: Text(label),
                          selected:
                              _context.containsKey(key) && _context[key] == v,
                          onSelected: (_) => setState(() => _context[key] = v),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                if (_context['suppliedContact'] == true ||
                    widget.args.earlierConcern)
                  const Text(
                    'Pause. A number or link from the request could lead back to the same person. Call a number you already had before this request.',
                  ),
                const Text(
                  'Your answers can make the brake stronger. A low '
                  'message score never cancels reported pressure.',
                ),
                const SizedBox(height: 12),
                BigButton(
                  label: 'None of these is happening',
                  icon: Icons.check,
                  filled: false,
                  onPressed: () => setState(() {
                    for (final (key, _) in brakeContextQuestions) {
                      _context[key] = false;
                    }
                  }),
                ),
              ],
            ),
          ),
          BigButton(
            label: 'Show the Teller Card',
            icon: Icons.badge_outlined,
            onPressed: () => context.push('/teller'),
          ),
          const SizedBox(height: 12),
          const Text(
            'At a bank or store? Show the card and ask to speak '
            'privately. Callback script: "I\'m going to hang up and '
            'call back using a number I already know."',
          ),
          const SizedBox(height: 16),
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
                      PickChip(
                        label: Text(paymentLabel(type)),
                        selected: _typeChosen && _type == type,
                        onSelected: (_) => setState(() {
                          _type = type;
                          _typeChosen = true;
                        }),
                      ),
                  ],
                ),
                if (_typeChosen) ...[
                  const SizedBox(height: 12),
                  Text(paymentWarning(_type), style: textTheme.bodyLarge),
                ],
              ],
            ),
          ),
          SectionCard(
            title: 'How much?',
            icon: Icons.attach_money,
            child: TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: textTheme.bodyLarge,
              decoration: const InputDecoration(
                labelText: 'Amount in dollars',
                prefixText: '\$ ',
                helperText: 'Bigger amounts get a stronger brake.',
                helperMaxLines: 3,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SectionCard(
            title: brakeLevelLabel(level),
            icon: Icons.pan_tool_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(switch (level) {
                  0 when _calm =>
                    'You can finish your review. If anything feels off, check '
                        'another way first.',
                  0 =>
                    'A note: this payment looks lower-risk, but a '
                        'low score never proves safety. If anything '
                        'feels off, trust that feeling.',
                  1 =>
                    'Pause and answer three questions below before '
                        'any money moves.',
                  2 =>
                    'Pause the payment and check independently. If someone is in immediate danger, contact emergency services now.',
                  _ =>
                    'This is the strongest brake: a large amount, '
                        'a hard-to-undo way to pay, or strong warning '
                        'signs. Waiting a day is the safest move.',
                }, style: textTheme.bodyLarge),
                const SizedBox(height: 8),
                Text(
                  _result == null && _calm
                      ? 'You reported no pressure. WireBrake still can’t '
                            'confirm who is asking.'
                      : _result == null
                      ? 'No message was checked, so WireBrake uses a '
                            'cautious middle risk.'
                      : 'Based on the checked message, the amount, '
                            'and how hard this payment is to undo.',
                  style: textTheme.bodyMedium,
                ),
                if (_anyYes) ...[
                  const SizedBox(height: 8),
                  Text(
                    'You answered yes to a warning question, so the '
                    'brake got one level stronger.',
                    style: textTheme.bodyLarge,
                  ),
                ],
              ],
            ),
          ),
          if (level >= 1)
            SectionCard(
              title: 'Three questions',
              icon: Icons.help_outline,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < brakeQuestions.length; i++) ...[
                    Text(brakeQuestions[i], style: textTheme.bodyLarge),
                    const SizedBox(height: 6),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('Yes')),
                        ButtonSegment(value: false, label: Text('No')),
                      ],
                      selected: _answers[i] == null ? {} : {_answers[i]!},
                      emptySelectionAllowed: true,
                      onSelectionChanged: (selection) =>
                          setState(() => _answers[i] = selection.firstOrNull),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Text(
                    'A yes to any of these is a warning sign on its own.',
                    style: textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          if (level >= 2)
            SectionCard(
              title: 'Ten-minute cooling-off',
              icon: Icons.timer_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Put the phone down for ten minutes. Use the time to '
                    'check with someone who isn’t part of this.',
                    style: textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 12),
                  if (_remaining != null && !_timerDone) ...[
                    Semantics(
                      liveRegion: true,
                      label:
                          'Cooling-off time remaining: '
                          '${_formatRemaining(_remaining!)}',
                      child: Text(
                        _formatRemaining(_remaining!),
                        style: textTheme.headlineMedium,
                      ),
                    ),
                    if (!reduceMotion) ...[
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: 1 - _remaining!.inSeconds / 600,
                        minHeight: 10,
                      ),
                    ],
                    const SizedBox(height: 12),
                  ],
                  if (_timerDone)
                    Text(
                      'Ten minutes have passed. That doesn’t show the '
                      'request is real. Did you check it another way?',
                      style: textTheme.bodyLarge,
                    ),
                  const SizedBox(height: 8),
                  BigButton(
                    label: _remaining == null
                        ? 'Start the ten-minute timer'
                        : 'Restart the ten-minute timer',
                    icon: Icons.play_arrow,
                    filled: false,
                    onPressed: _startTimer,
                  ),
                ],
              ),
            ),
          if (level >= 2)
            FamilyStatus(
              kind: FamilyKinds.aboutToPay,
              amount: _amount > 0 ? _amount : null,
              rail: _typeChosen ? _type.name : null,
            ),
          if (level >= 2)
            SectionCard(
              title: 'Words you can use',
              icon: Icons.record_voice_over_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(callbackScript, style: textTheme.bodyLarge),
                  const SizedBox(height: 12),
                  BigButton(
                    label: 'Ask my family before I pay',
                    icon: Icons.sms_outlined,
                    onPressed: _askFamily,
                  ),
                ],
              ),
            ),
          if (level >= 3)
            SectionCard(
              title: 'Wait a day, and check with a person',
              icon: Icons.schedule_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'WireBrake suggests waiting 24 hours before this '
                    'payment. Sleep on it, and talk to someone you '
                    'trust first.',
                    style: textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 12),
                  BigButton(
                    label: contacts.isEmpty
                        ? 'Set up a trusted contact'
                        : 'Check with ${contacts.first.name}',
                    icon: Icons.people_outline,
                    onPressed: contacts.isEmpty
                        ? () => context.push('/family')
                        : _askFamily,
                  ),
                  const SizedBox(height: 12),
                  if (ref.watch(banksProvider).isEmpty) ...[
                    BigButton(
                      label: 'Call my bank fraud line (number on my card)',
                      icon: Icons.call_outlined,
                      filled: false,
                      onPressed: _callBankFraudLine,
                    ),
                    const SizedBox(height: 12),
                  ],
                  const CallMyBank(),
                  const SizedBox(height: 12),
                  BigButton(
                    label: 'National Elder Fraud Hotline 1-833-372-8311',
                    icon: Icons.support_agent_outlined,
                    filled: false,
                    onPressed: _callElderFraudHotline,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text('Your decision', style: textTheme.titleLarge),
          const SizedBox(height: 8),
          if (_outcomeRecorded != null) ...[
            Text(switch (_outcomeRecorded) {
              'stopped' =>
                'You decided not to pay. If you sent money earlier, you '
                    'can ask for help with it.',
              'postponed' => 'You will decide later.',
              _ =>
                'You chose to continue. You can still check with a number '
                    'you already had.',
            }, style: textTheme.bodyLarge),
            const SizedBox(height: 12),
          ],
          BigButton(
            label: "I won't pay",
            icon: Icons.pan_tool_outlined,
            // With nothing reported, no answer is pushed over the others.
            filled: level > 0,
            onPressed: () => _recordOutcome('stopped'),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: "I'll wait and decide later",
            icon: Icons.schedule_outlined,
            filled: false,
            onPressed: () => _recordOutcome('postponed'),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'I still want to pay',
            icon: Icons.arrow_forward,
            filled: false,
            onPressed: () => _recordOutcome('continued'),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'I already sent money',
            icon: Icons.receipt_long_outlined,
            filled: false,
            onPressed: () => context.push('/paid'),
          ),
          const SizedBox(height: 12),
          Text(
            'WireBrake never blocks your money. If someone is '
            'pressuring you to skip these steps, that pressure is '
            'itself the biggest warning sign.',
            style: textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}
