import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/services/outside.dart';
import '../../core/services/phone_actions.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import '../cases/case_book.dart';
import '../checker/verdict_screen.dart';

/// Opens the guide from another screen. The guide asks before it uses the
/// open case.
class GuideLink extends StatelessWidget {
  const GuideLink({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: TextButton.icon(
      onPressed: () => context.push('/guide', extra: true),
      icon: const Icon(Icons.chat_outlined),
      label: const Text('Talk it through'),
    ),
  );
}

/// (•••) •••-0101. Enough to recognize, not enough to read over a shoulder.
String maskPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  return digits.length < 4
      ? '••••'
      : '(•••) •••-${digits.substring(digits.length - 4)}';
}

/// A number safe to put in a phone link: ten U.S. digits, or + and a
/// country code. No short codes, dialing codes, extensions, or letters.
String? dialable(String raw) {
  if (RegExp(r'[^\d\s()+.\-]').hasMatch(raw)) return null;
  final us = normalizeUsNumber(raw);
  if (us != null) return us;
  final clean = cleanPhone(raw);
  return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(clean) ? clean : null;
}

/// Screens that read the open case. The talk's facts go with the user.
const _usesCase = {
  '/paid',
  '/before',
  '/compare',
  '/after-report',
  '/report-page',
  '/case-file',
};

/// Danger, or someone watching: no amounts on screen.
const _noFacts = {
  'screen',
  'use_case',
  'crisis',
  'crisis_stay',
  'emergency',
  'courier',
};

const _longText = 480;
const _reminderId = 'guide-reminder';

/// Talk to WireBrake: type or tap, and get one useful next step.
///
/// It works offline with prepared answers. The talk lives in this screen's
/// memory and ends when the screen closes. Nothing opens without a press on
/// the button that names what will open.
class GuideScreen extends ConsumerStatefulWidget {
  const GuideScreen({super.key, this.offerCase = false});

  final bool offerCase;

  @override
  ConsumerState<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends ConsumerState<GuideScreen> {
  final _input = TextEditingController();
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final _latest = GlobalKey();
  late final _speech = ref.read(speechServiceProvider);

  /// What was said, newest last. Never stored.
  final _said = <({bool me, String text})>[];
  late GuideState _guide;
  String _pastedText = '';
  int _length = 0;
  bool _pasted = false;
  bool _busy = false;
  bool _why = false;
  bool _reading = false;

  @override
  void initState() {
    super.initState();
    final open = widget.offerCase ? ref.read(caseBookProvider).current : null;
    _guide = startGuide(_blank(), open: open);
  }

  CaseFile _blank() {
    final now = DateTime.now();
    return CaseFile(id: newId(), createdAt: now, updatedAt: now);
  }

  @override
  void dispose() {
    if (_reading) unawaited(_speech.stop());
    _input.dispose();
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  GuideWorld _world() => GuideWorld(
    now: DateTime.now(),
    people: [
      for (final c in ref.read(contactsProvider))
        if (dialable(c.phone) != null)
          GuidePerson(
            ref: c.id,
            name: c.name,
            relationship: c.relationship,
            mask: maskPhone(c.phone),
          ),
    ],
    banks: [
      for (final b in ref.read(banksProvider))
        if (dialable(b.phone) != null)
          GuideBank(
            ref: b.id,
            name: b.name,
            mask: maskPhone(b.phone),
            from: b.savedAt == null
                ? 'You typed this number in.'
                : 'You copied this from your card or statement.',
          ),
    ],
  );

  // ---- turns

  void _turn(GuideEvent event, {String? me}) {
    _quiet();
    final before = _guide;
    final turn = reduce(before, event, _world());
    final next = turn.state;
    setState(() {
      // Starting over leaves nothing on screen either.
      if (next.previous == null && before.reply != next.reply) {
        _said.clear();
        _pastedText = '';
      } else {
        _said.add((me: false, text: before.reply.text));
        final mine = me ?? turn.shown;
        if (mine != null) _said.add((me: true, text: mine));
        if (_said.length > 60) _said.removeRange(0, _said.length - 60);
      }
      _guide = next;
      _why = false;
      _draft.text = next.action?.draft ?? '';
    });
    if (before.reminder && !next.reminder) {
      unawaited(ref.read(deviceServiceProvider).cancelReminder(_reminderId));
    }
    // A case the user chose to continue stays up to date.
    if (next.fromCase && !identical(next.facts, before.facts)) {
      final book = ref.read(caseBookProvider);
      if (book.current?.id == next.facts.id) {
        unawaited(
          ref.read(caseBookProvider.notifier).change((_) => next.facts),
        );
      }
    }
    _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final target = _latest.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, alignment: 0);
    }
  });

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final pasted = _pasted;
    _input.clear();
    _length = 0;
    _pasted = false;
    _pastedText = pasted ? text : '';
    _turn(Typed(text, pasted: pasted));
  }

  /// Many characters at once were pasted, so they may be someone else's.
  void _typing(String text) {
    if (text.length - _length > 40) _pasted = true;
    if (text.isEmpty) _pasted = false;
    _length = text.length;
  }

  Future<void> _choose(GuideChoice c) async {
    if (c.tap == Tap.open) return _openScreen(c.value! as String);
    if (c.tap == Tap.myWords && _pastedText.isNotEmpty) {
      final text = _pastedText;
      _pastedText = '';
      return _turn(Typed(text), me: c.label);
    }
    _turn(Tapped(c.tap, c.value), me: c.label);
  }

  // ---- other screens

  Future<void> _openScreen(String route) async {
    _quiet();
    final facts = _guide.facts;
    final carries = _usesCase.contains(route) && !facts.isEmpty;
    if (carries && !await _hand(facts)) return;
    if (!mounted) return;
    final message = route == '/checker' && _pastedText.isNotEmpty
        ? MessageDraft(text: _pastedText)
        : null;
    // Any preview is over: the user went somewhere else.
    _guide = reduce(_guide, Tapped(Tap.open, route), _world()).state;
    await context.push(route, extra: message);
    if (!mounted) return;
    final now = ref.read(caseBookProvider).current;
    if (carries && now?.id == facts.id && !_sameFacts(now!, facts)) {
      _turn(CaseChanged(now));
    } else {
      setState(() {});
    }
  }

  bool _sameFacts(CaseFile a, CaseFile b) =>
      '${a.toJson()..remove('updatedAt')}' ==
      '${b.toJson()..remove('updatedAt')}';

  /// Makes the talk's facts the open case, in memory only. Asks first when
  /// that would drop another case that was never saved.
  Future<bool> _hand(CaseFile facts) async {
    final book = ref.read(caseBookProvider);
    final open = book.current;
    if (open != null && open.id != facts.id && !book.isSaved && !open.isEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: const Text('Replace the other facts?'),
          content: const Text(
            'You have another case open that isn’t saved. Using this talk '
            'instead removes it.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Keep the other one'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Use this talk'),
            ),
          ],
        ),
      );
      if (go != true) return false;
    }
    await ref.read(caseBookProvider.notifier).adopt(facts);
    return true;
  }

  // ---- actions

  /// The only place that can open something outside WireBrake, and only
  /// from a press on the preview that is on screen.
  Future<void> _perform(GuideAction a, {bool text = false}) async {
    if (_busy) return;
    if (!guideActionReady(_guide, a, DateTime.now())) {
      // Too old, or something changed. Show a fresh preview.
      return _turn(const Typed('yes'), me: 'Show it again');
    }
    _busy = true;
    _quiet();
    try {
      final result = await _launch(a, text: text);
      if (mounted) _turn(Did(result), me: _did(a, result));
    } finally {
      _busy = false;
    }
  }

  String? _did(GuideAction a, GuideOutcome result) => switch (result) {
    GuideOutcome.opened =>
      a.kind == GuideActionKind.textPerson
          ? 'Opened my texting app'
          : 'Opened my phone',
    _ => a.name,
  };

  Future<GuideOutcome> _launch(GuideAction a, {required bool text}) async {
    switch (a.kind) {
      case GuideActionKind.callBank:
        final bank = ref
            .read(banksProvider)
            .where((b) => b.id == a.ref)
            .firstOrNull;
        return _dial(bank?.phone, a);
      case GuideActionKind.callPerson:
        return _dial(_person(a)?.phone, a);
      case GuideActionKind.textPerson:
        final phone = _checked(_person(a)?.phone, a);
        final words = _draft.text.trim();
        if (phone == null || words.isEmpty || words.length > _longText) {
          return GuideOutcome.failed;
        }
        return _opened(await openText(ref, phone, words));
      case GuideActionKind.keypad:
        return _opened(await openDialer(context, ref, ''));
      case GuideActionKind.line:
        final number = a.number!;
        if (!text) return _opened(await openDialer(context, ref, number));
        final sms = Uri(scheme: 'sms', path: number);
        return _opened(await ref.read(outsideProvider).open(sms));
      case GuideActionKind.remind:
        final on = await ref
            .read(deviceServiceProvider)
            .setReminder(_reminderId, a.when!);
        return on ?? false ? GuideOutcome.done : GuideOutcome.off;
      case GuideActionKind.save:
        if (!await _hand(_guide.facts)) return GuideOutcome.cancelled;
        if (!mounted) return GuideOutcome.cancelled;
        return await ref.read(caseBookProvider.notifier).save()
            ? GuideOutcome.done
            : GuideOutcome.failed;
    }
  }

  TrustedContact? _person(GuideAction a) =>
      ref.read(contactsProvider).where((c) => c.id == a.ref).firstOrNull;

  /// The saved number, only if it is still the one the user was shown.
  String? _checked(String? raw, GuideAction a) =>
      raw == null || maskPhone(raw) != a.mask ? null : dialable(raw);

  Future<GuideOutcome> _dial(String? raw, GuideAction a) async {
    final phone = _checked(raw, a);
    return phone == null
        ? GuideOutcome.failed
        : _opened(await openDialer(context, ref, phone));
  }

  GuideOutcome _opened(bool ok) =>
      ok ? GuideOutcome.opened : GuideOutcome.failed;

  // ---- reading aloud

  void _quiet() {
    if (!_reading) return;
    unawaited(_speech.stop());
    setState(() => _reading = false);
  }

  Future<void> _read() async {
    if (_reading) return _quiet();
    setState(() => _reading = true);
    final started = await _speech.speak(_guide.reply.text);
    if (!mounted || started) return;
    setState(() => _reading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Reading aloud is unavailable on this device.'),
      ),
    );
  }

  // ---- screen

  @override
  Widget build(BuildContext context) {
    // Contacts and banks may be saved from here and used at once.
    ref
      ..watch(contactsProvider)
      ..watch(banksProvider);
    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('Talk to WireBrake')),
        body: SafeArea(
          child: Column(
            children: [
              _Always(
                onHelp: () => _openScreen('/help'),
                onCard: () => _openScreen('/teller'),
                onHide: () => _openScreen('/quiet'),
              ),
              Expanded(
                child: ListView(
                  controller: _scroll,
                  cacheExtent: 10000,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  children: [
                    if (_large(context)) const _LeaveOut(),
                    for (final m in _said) _Bubble(me: m.me, text: m.text),
                    Padding(
                      key: _latest,
                      padding: const EdgeInsets.only(top: 14),
                      child: _reply(context),
                    ),
                  ],
                ),
              ),
              _typeRow(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _reply(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final r = _guide.reply;
    final a = r.action;
    final script = r.script;
    final facts = r.cards.any(_noFacts.contains)
        ? const <String>[]
        : guideFacts(_guide);
    final start = _guide.previous == null && _said.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          container: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, line) in r.say.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          line,
                          style: i == 0 && line.length < 130
                              ? textTheme.titleLarge
                              : textTheme.bodyLarge,
                        ),
                      ),
                  ],
                ),
              ),
              // Never offered for a draft or anything meant to be private.
              if (a?.draft.isEmpty ?? true)
                IconButton(
                  tooltip: _reading ? 'Stop reading' : 'Read this aloud',
                  onPressed: _read,
                  icon: Icon(
                    _reading ? Icons.stop : Icons.volume_up_outlined,
                    color: WireBrakeColors.steel,
                  ),
                ),
            ],
          ),
        ),
        if (start)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'I use prepared answers, not AI. Nothing you type here is sent '
              'or saved.',
              style: textTheme.bodyMedium,
            ),
          ),
        if (a != null) _preview(context, a),
        if (script != null && a?.kind != GuideActionKind.textPerson)
          _Script(script),
        for (final (i, c) in r.choices.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _ChoiceButton(
              choice: c,
              // An open question has no preferred answer.
              main: i == 0 && a == null && !start && _guide.asked == null,
              onPressed: () => _choose(c),
            ),
          ),
        if (r.why != null || r.source != null) _whyBox(context, r),
        if (facts.isNotEmpty)
          _Facts(facts, onWrong: () => _turn(const Typed('that’s wrong'))),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          children: [
            if (_guide.previous != null)
              TextButton.icon(
                onPressed: () => _turn(const Typed('back'), me: 'Back'),
                icon: const Icon(Icons.undo),
                label: const Text('Back'),
              ),
            if (!start)
              TextButton.icon(
                onPressed: () => _turn(const Tapped(Tap.fresh)),
                icon: const Icon(Icons.restart_alt),
                label: const Text('Start over'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _preview(BuildContext context, GuideAction a) {
    final textTheme = Theme.of(context).textTheme;
    final (icon, label) = switch (a.kind) {
      GuideActionKind.textPerson => (Icons.sms_outlined, 'Open my texting app'),
      GuideActionKind.keypad => (Icons.dialpad, 'Open the keypad'),
      GuideActionKind.line => (
        Icons.call_outlined,
        'Open my phone to call ${a.number}',
      ),
      GuideActionKind.remind => (
        Icons.notifications_outlined,
        'Set the reminder',
      ),
      GuideActionKind.save => (Icons.save_outlined, 'Save on this phone'),
      _ => (Icons.call_outlined, 'Open my phone'),
    };
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(a.name, style: textTheme.titleLarge),
            if (a.mask.isNotEmpty)
              Text(
                a.mask,
                semanticsLabel:
                    'Number ending in '
                    '${a.mask.substring(a.mask.length - 4).split('').join(' ')}',
                style: textTheme.titleMedium,
              ),
            if (a.from.isNotEmpty) Text(a.from, style: textTheme.bodyLarge),
            if (a.kind == GuideActionKind.textPerson)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: TextField(
                  controller: _draft,
                  minLines: 3,
                  maxLines: null,
                  maxLength: _longText,
                  style: textTheme.bodyLarge,
                  decoration: const InputDecoration(
                    labelText: 'Your text',
                    counterText: '',
                  ),
                ),
              ),
            const SizedBox(height: 12),
            BigButton(label: label, icon: icon, onPressed: () => _perform(a)),
            if (a.number == '988') ...[
              const SizedBox(height: 10),
              BigButton(
                label: 'Text 988 instead',
                icon: Icons.sms_outlined,
                filled: false,
                onPressed: () => _perform(a, text: true),
              ),
            ],
            TextButton(
              onPressed: () =>
                  _turn(const Did(GuideOutcome.cancelled), me: 'Not now'),
              child: const Text('Not now'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _whyBox(BuildContext context, GuideReply r) {
    final textTheme = Theme.of(context).textTheme;
    if (!_why) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => _why = true),
          icon: const Icon(Icons.help_outline),
          label: Text(r.why == null ? 'Source' : 'Why?'),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (r.why != null) Text(r.why!, style: textTheme.bodyLarge),
          if (r.source case final source?) ...[
            const SizedBox(height: 6),
            Text(
              'Source: ${source.name}. Read ${source.read}.',
              style: textTheme.bodyMedium,
            ),
            TextButton.icon(
              onPressed: () =>
                  ref.read(outsideProvider).open(Uri.parse(source.url)),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open the page'),
            ),
          ] else
            Text('WireBrake’s own advice.', style: textTheme.bodyMedium),
        ],
      ),
    );
  }

  Widget _typeRow(BuildContext context) => Material(
    color: Colors.white,
    elevation: 6,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('guide-input'),
                  controller: _input,
                  minLines: 1,
                  maxLines: _large(context) ? 2 : 4,
                  maxLength: 1000,
                  // The keyboard should not learn what is typed here.
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  onChanged: _typing,
                  onSubmitted: (_) => _send(),
                  style: Theme.of(context).textTheme.bodyLarge,
                  decoration: InputDecoration(
                    hintText: _large(context)
                        ? 'Type here'
                        : 'Type a few words',
                    counterText: '',
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Send to the guide',
                iconSize: 30,
                constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
                onPressed: _send,
                icon: const Icon(Icons.send, color: WireBrakeColors.steel),
              ),
            ],
          ),
          if (!_large(context)) const _LeaveOut(),
        ],
      ),
    ),
  );
}

/// Help, the private card, and hiding are on every turn.
class _Always extends StatelessWidget {
  const _Always({
    required this.onHelp,
    required this.onCard,
    required this.onHide,
  });

  final VoidCallback onHelp;
  final VoidCallback onCard;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    // Large text needs the height for the talk itself.
    final large = _large(context);
    final style = TextButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w700,
      ),
    );
    return Material(
      color: WireBrakeColors.tealLight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (final (icon, label, onPressed) in [
            (Icons.pan_tool_outlined, 'Help me now', onHelp),
            (Icons.badge_outlined, 'Private card', onCard),
            (Icons.visibility_off_outlined, 'Hide', onHide),
          ])
            large
                ? IconButton(
                    tooltip: label,
                    onPressed: onPressed,
                    constraints: const BoxConstraints(
                      minWidth: 56,
                      minHeight: 48,
                    ),
                    icon: Icon(icon, size: 30, color: WireBrakeColors.steel),
                  )
                : Flexible(
                    child: TextButton.icon(
                      style: style,
                      onPressed: onPressed,
                      icon: Icon(icon, size: 20),
                      label: Text(label),
                    ),
                  ),
        ],
      ),
    );
  }
}

bool _large(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.35;

class _LeaveOut extends StatelessWidget {
  const _LeaveOut();

  @override
  Widget build(BuildContext context) => Text(
    'Please leave out passwords, codes and account numbers.',
    style: Theme.of(context).textTheme.bodyMedium,
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.me, required this.text});

  final bool me;
  final String text;

  @override
  Widget build(BuildContext context) => Align(
    alignment: me ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.82,
      ),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: me ? WireBrakeColors.tealLight : WireBrakeColors.surfaceHigh,
        borderRadius: BorderRadius.circular(WbRadius.sm),
      ),
      child: Text(
        text,
        semanticsLabel: me ? 'You said: $text' : 'Earlier: $text',
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: WireBrakeColors.textPrimary),
      ),
    ),
  );
}

class _Script extends StatelessWidget {
  const _Script(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WireBrakeColors.amberLight,
        borderRadius: BorderRadius.circular(WbRadius.sm),
        border: Border.all(color: WireBrakeColors.amber),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('You can say', style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Text('“$text”', style: textTheme.bodyLarge),
        ],
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts(this.facts, {required this.onWrong});

  final List<String> facts;
  final VoidCallback onWrong;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      decoration: BoxDecoration(
        border: Border.all(color: WireBrakeColors.outline),
        borderRadius: BorderRadius.circular(WbRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What I understood', style: textTheme.titleMedium),
          for (final f in facts) Text('• $f', style: textTheme.bodyLarge),
          TextButton(onPressed: onWrong, child: const Text('That’s wrong')),
        ],
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.choice,
    required this.main,
    required this.onPressed,
  });

  final GuideChoice choice;
  final bool main;
  final VoidCallback onPressed;

  IconData get _icon => switch (choice.tap) {
    Tap.callBank => Icons.account_balance_outlined,
    Tap.callPerson => Icons.call_outlined,
    Tap.textPerson => Icons.sms_outlined,
    Tap.contactSomeone => Icons.people_outline,
    Tap.keypad => Icons.dialpad,
    Tap.pressured => Icons.pan_tool_outlined,
    Tap.paid => Icons.receipt_long_outlined,
    Tap.beforePay => Icons.account_balance_wallet_outlined,
    Tap.shared || Tap.sharedMenu => Icons.key_outlined,
    Tap.open when choice.value == '/teller' => Icons.badge_outlined,
    Tap.open => Icons.open_in_full,
    Tap.save => Icons.save_outlined,
    Tap.next || Tap.useCase => Icons.arrow_forward,
    _ => Icons.radio_button_unchecked,
  };

  @override
  Widget build(BuildContext context) => BigButton(
    label: choice.label,
    icon: _icon,
    filled: main,
    onPressed: onPressed,
  );
}
