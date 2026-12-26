/// Talk to WireBrake: the conversation itself (v7).
///
/// [reduce] is a pure function: a state and an event go in, a new state
/// comes out. It never opens anything. When a call or text would help, it
/// proposes a [GuideAction], tied to that one turn. The app shows it, and
/// only a fresh tap can use it.
///
/// Facts are kept in a [CaseFile], the same record the rest of the app
/// uses, so totals, routes, and scripts cannot disagree. What the user typed
/// is never part of the state.
library;

import '../case_file.dart';
import '../guidance.dart' show moneyStatement;
import '../recovery_routes.dart';
import 'guide_cards.dart';
import 'guide_language.dart';

// ------------------------------------------------------------ the outside

/// A saved person. The number itself never enters the guide.
class GuidePerson {
  const GuidePerson({
    required this.ref,
    required this.name,
    required this.relationship,
    required this.mask,
  });

  final String ref;
  final String name;
  final String relationship;

  /// "(•••) •••-0101"
  final String mask;
}

class GuideBank {
  const GuideBank({
    required this.ref,
    required this.name,
    required this.mask,
    required this.from,
  });

  final String ref;
  final String name;
  final String mask;

  /// Where the number came from, for the preview.
  final String from;
}

class GuideWorld {
  const GuideWorld({
    required this.now,
    this.people = const [],
    this.banks = const [],
  });

  final DateTime now;
  final List<GuidePerson> people;
  final List<GuideBank> banks;
}

// ---------------------------------------------------------------- actions

enum GuideActionKind {
  callBank,
  callPerson,
  textPerson,
  keypad,
  line,
  remind,
  save
}

/// Something the user can choose to open. Good for one tap, on the turn it
/// was proposed.
class GuideAction {
  const GuideAction({
    required this.kind,
    required this.revision,
    required this.at,
    this.ref,
    this.name = '',
    this.mask = '',
    this.from = '',
    this.draft = '',
    this.number,
    this.when,
    this.provider = false,
  });

  final GuideActionKind kind;

  /// The turn this belongs to. Any later turn cancels it.
  final int revision;
  final DateTime at;

  /// Which saved person or bank. The app looks the number up itself.
  final String? ref;
  final String name;
  final String mask;
  final String from;
  final String draft;

  /// Only 911 and 988 are ever set here, never a number from a message.
  final String? number;
  final DateTime? when;

  /// The keypad is for the payment company, not the bank.
  final bool provider;

  static const life = Duration(minutes: 5);

  GuideAction _at(int revision, DateTime at) => GuideAction(
        kind: kind,
        revision: revision,
        at: at,
        ref: ref,
        name: name,
        mask: mask,
        from: from,
        draft: draft,
        number: number,
        when: when,
        provider: provider,
      );
}

enum GuideOutcome { opened, failed, cancelled, done, off }

// ----------------------------------------------------------------- choices

enum Tap {
  // facts
  pressured,
  paid,
  paidYes,
  paidNo,
  paidUnsure,
  method,
  changeMethod,
  shared,
  sharedMenu,
  notShared,
  second,
  correction,
  theyWant,
  nothingSent,
  itWasSent,
  pickPayment,
  helpWith,
  moreMoney,
  beforePay,
  // actions
  callBank,
  callPerson,
  textPerson,
  contactSomeone,
  keypad,
  whatToSay,
  remind,
  save,
  cancelReminder,
  // follow-up
  reached,
  noAnswer,
  notCalled,
  // flow
  next,
  safeDevice,
  menu,
  why,
  gotMessage,
  myWords,
  useCase,
  fresh,
  // opens a screen of the app; the app does this itself
  open,
}

class GuideChoice {
  const GuideChoice(this.label, this.tap, [this.value]);

  final String label;
  final Tap tap;

  /// A [RecoveryMethod], [SharedThing], saved ref, entry id, or route.
  final Object? value;
}

// ------------------------------------------------------------------- reply

class GuideReply {
  const GuideReply({
    required this.cards,
    required this.say,
    required this.choices,
    this.script,
    this.source,
    this.why,
    this.action,
  });

  /// Card ids, in the order said.
  final List<String> cards;
  final List<String> say;
  final List<GuideChoice> choices;

  /// Words for the user to say on a call.
  final String? script;
  final GuidanceSource? source;
  final String? why;
  final GuideAction? action;

  String get text => say.join(' ');
}

// ------------------------------------------------------------------- state

/// The question on screen. "Yes" only means something while one is open.
enum Asked {
  paidYet,
  method,
  outcome,
  bankOrPerson,
  fixOrSecond,
  wentOrWanted,
  whichPayment,
  reallyUnpaid,
  sharedSomething,
  pasted,
  useCase,
  crisisCompany,
}

enum Story { bank, gift, family, government, tech, romance, prize, job }

class GuideState {
  const GuideState({
    required this.facts,
    required this.reply,
    this.revision = 0,
    this.asked,
    this.paid,
    this.active,
    this.stories = const {},
    this.routine = false,
    this.screenSafe = false,
    this.screenTold = false,
    this.pressed = false,
    this.wire = false,
    this.card = false,
    this.cash = false,
    this.namedMethod,
    this.toldMethod,
    this.held,
    this.lastContact,
    this.lastContactId,
    this.misses = 0,
    this.previous,
    this.fromCase = false,
    this.reminder = false,
  });

  final CaseFile facts;
  final GuideReply reply;
  final int revision;
  final Asked? asked;

  /// Null means not known. Not the same as no.
  final bool? paid;

  /// The payment being talked about.
  final String? active;
  final Set<Story> stories;
  final bool routine;

  /// The user said nobody can see this screen now.
  final bool screenSafe;

  /// The warning about a watched screen was given. It comes first, once.
  final bool screenTold;

  /// The user spoke of a caller, a scam or being rushed.
  final bool pressed;
  final bool wire;
  final bool card;
  final bool cash;

  /// "Zelle" said before it was clear that anything was sent.
  final RecoveryMethod? namedMethod;

  /// How they want to be paid. Used only after "I did it" or a yes.
  final RecoveryMethod? toldMethod;

  /// A new payment or method waiting for "correction or second payment?".
  final HeardPayment? held;
  final ContactKind? lastContact;
  final String? lastContactId;
  final int misses;
  final GuideState? previous;

  /// Facts belong to a case the user opened, not to a fresh talk.
  final bool fromCase;

  /// A reminder is set on the phone.
  final bool reminder;

  GuideAction? get action => reply.action;

  Iterable<CaseEntry> get sent => facts.payments;
  CaseEntry? get activeEntry => active == null
      ? sent.lastOrNull
      : facts.entry(active!) ?? sent.lastOrNull;
  CaseEntry? get request => facts.openRequests.lastOrNull;

  GuideState _with({
    CaseFile? facts,
    GuideReply? reply,
    int? revision,
    Asked? asked,
    bool clearAsked = false,
    bool? paid,
    bool clearPaid = false,
    String? active,
    Set<Story>? stories,
    bool? routine,
    bool? screenSafe,
    bool? screenTold,
    bool? pressed,
    bool? wire,
    bool? card,
    bool? cash,
    RecoveryMethod? namedMethod,
    RecoveryMethod? toldMethod,
    bool clearNamed = false,
    HeardPayment? held,
    bool clearHeld = false,
    ContactKind? lastContact,
    String? lastContactId,
    int? misses,
    GuideState? previous,
    bool? fromCase,
    bool? reminder,
  }) =>
      GuideState(
        facts: facts ?? this.facts,
        reply: reply ?? this.reply,
        revision: revision ?? this.revision,
        asked: clearAsked ? null : asked ?? this.asked,
        paid: clearPaid ? null : paid ?? this.paid,
        active: active ?? this.active,
        stories: stories ?? this.stories,
        routine: routine ?? this.routine,
        screenSafe: screenSafe ?? this.screenSafe,
        screenTold: screenTold ?? this.screenTold,
        pressed: pressed ?? this.pressed,
        wire: wire ?? this.wire,
        card: card ?? this.card,
        cash: cash ?? this.cash,
        namedMethod: clearNamed ? null : namedMethod ?? this.namedMethod,
        toldMethod: toldMethod ?? this.toldMethod,
        held: clearHeld ? null : held ?? this.held,
        lastContact: lastContact ?? this.lastContact,
        lastContactId: lastContactId ?? this.lastContactId,
        misses: misses ?? this.misses,
        previous: previous ?? this.previous,
        fromCase: fromCase ?? this.fromCase,
        reminder: reminder ?? this.reminder,
      );
}

// ------------------------------------------------------------------ events

sealed class GuideEvent {
  const GuideEvent();
}

/// The user typed or pasted something.
class Typed extends GuideEvent {
  const Typed(this.text, {this.pasted = false});
  final String text;
  final bool pasted;
}

/// The user pressed a choice the guide offered.
class Tapped extends GuideEvent {
  const Tapped(this.tap, [this.value]);
  final Tap tap;
  final Object? value;
}

/// What the phone reported about an action.
class Did extends GuideEvent {
  const Did(this.outcome);
  final GuideOutcome outcome;
}

/// The user changed the same case on another screen.
class CaseChanged extends GuideEvent {
  const CaseChanged(this.facts);
  final CaseFile facts;
}

/// The result of one event, and what the user's own words look like with
/// numbers and codes hidden.
class GuideTurn {
  const GuideTurn(this.state, {this.shown});
  final GuideState state;
  final String? shown;
}

/// True when [action] may still be used: same turn, not old.
bool guideActionReady(GuideState s, GuideAction action, DateTime now) =>
    identical(s.action, action) &&
    action.revision == s.revision &&
    now.difference(action.at) <= GuideAction.life &&
    !now.isBefore(action.at);

// ------------------------------------------------------------- the opening

const _start = [
  GuideChoice('Someone is pressuring me', Tap.pressured),
  GuideChoice('I already paid', Tap.paid),
  GuideChoice('Before I pay', Tap.beforePay),
  GuideChoice('I shared a code', Tap.shared, SharedThing.code),
  GuideChoice('Call or text someone', Tap.contactSomeone),
  GuideChoice('Show bank staff', Tap.open, '/teller'),
];

const _bank = GuideChoice('Call my bank', Tap.callBank);
const _person = GuideChoice('Ask someone I trust', Tap.contactSomeone);
const _tellerCard = GuideChoice('Show bank staff', Tap.open, '/teller');
const _next = GuideChoice('What should I do next?', Tap.next);
const _paidChoice = GuideChoice('I already paid', Tap.paid);

GuideState startGuide(CaseFile blank, {CaseFile? open}) {
  if (open != null && !open.isEmpty) {
    final summary = moneyStatement(open).firstOrNull ?? '';
    return GuideState(
      facts: open,
      asked: Asked.useCase,
      fromCase: true,
      paid: open.payments.isNotEmpty ? true : null,
      reply: _reply([
        'use_case'
      ], const [
        GuideChoice('Yes, continue', Tap.useCase),
        GuideChoice('No, start fresh', Tap.fresh),
      ], fill: {
        'who': summary,
      }),
    );
  }
  return GuideState(facts: blank, reply: _reply(['start'], _start));
}

GuideReply _reply(
  List<String> cards,
  List<GuideChoice> choices, {
  Map<String, String> fill = const {},
  String? lead,
  List<String> extra = const [],
  String? script,
  GuideAction? action,
  DateTime? now,
}) {
  final used = [for (final id in cards) guideCard(id)];
  String filled(String text) {
    var t = text;
    fill.forEach((k, v) => t = t.replaceAll('{$k}', v));
    return t.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }

  // Old general advice still holds, but it stops naming its source. The
  // specific steps for each payment are replaced in [_Talk._help].
  final sourced = used
      .where((c) => c.source != null && (now == null || c.fresh(now)))
      .firstOrNull;
  return GuideReply(
    cards: [for (final c in used) c.id],
    say: [
      if (lead != null) lead,
      for (final c in used) filled(c.say),
      ...extra,
    ],
    choices: choices,
    script: script,
    source: sourced?.source,
    why: used.where((c) => c.why != null).firstOrNull?.why,
    action: action,
  );
}

// ------------------------------------------------------------------ reduce

GuideTurn reduce(GuideState state, GuideEvent event, GuideWorld world) {
  final talk = _Talk(state, world);
  switch (event) {
    case Typed(:final text, :final pasted):
      final heard = hear(text, names: [for (final p in world.people) p.name]);
      talk.typed(heard, pasted: pasted);
      return GuideTurn(talk.finish(), shown: heard.shown);
    case Tapped(:final tap, :final value):
      talk.tapped(tap, value);
      return GuideTurn(talk.finish());
    case Did(:final outcome):
      talk.did(outcome);
      return GuideTurn(talk.finish());
    case CaseChanged(:final facts):
      talk.changed(facts);
      return GuideTurn(talk.finish());
  }
}

class _Talk {
  _Talk(this.before, this.world) : s = before;

  final GuideState before;
  final GuideWorld world;
  GuideState s;
  bool _restored = false;

  int get _turn => before.revision + 1;

  GuideState finish() {
    if (_restored) return s;
    var prev = before;
    // Keep a short way back, not the whole talk.
    var depth = 0;
    for (GuideState? p = before; p != null; p = p.previous) {
      if (++depth > 12) {
        prev = before._cut(12);
        break;
      }
    }
    return s._with(revision: _turn, previous: prev);
  }

  // ---- saying things

  void _say(
    List<String> cards,
    List<GuideChoice> choices, {
    Asked? ask,
    Map<String, String> fill = const {},
    String? lead,
    List<String> extra = const [],
    String? script,
    GuideAction? action,
    bool keepMisses = false,
  }) {
    s = s._with(
      reply: _reply(cards, choices,
          fill: {..._fill(), ...fill},
          lead: lead,
          extra: extra,
          script: script,
          action: action,
          now: world.now),
      asked: ask,
      clearAsked: ask == null,
      misses: keepMisses ? s.misses : 0,
    );
  }

  Map<String, String> _fill() {
    final request = s.request;
    final totals = s.facts.totals.where((t) => t.sent > 0);
    return {
      'amount': request?.minor == null
          ? 'more money'
          : 'the ${formatMoney(request!.minor!, request.currency)}',
      'total': totals.isEmpty
          ? 'money'
          : totals.map((t) => formatMoney(t.sent, t.currency)).join(' and '),
    };
  }

  CaseFile get facts => s.facts;
  set facts(CaseFile c) => s = s._with(facts: c);

  String _id(String kind) => 'guide-$kind-$_turn-${facts.entries.length}';

  // ---- typed words

  void typed(Heard h, {required bool pasted}) {
    if (h.has(GuideIntent.crisis)) return _crisis();
    if (pasted && !h.has(GuideIntent.emergency)) {
      return _say([
        'pasted'
      ], const [
        GuideChoice('A message I got', Tap.gotMessage),
        GuideChoice('My own words', Tap.myWords),
      ], ask: Asked.pasted);
    }
    _listen(h);
    if (h.hidSomething && !h.has(GuideIntent.typedNumber)) {
      s = s._with(
        reply: _addFirst(s.reply, guideCard('hidden').say),
      );
    }
  }

  void _listen(Heard h) {
    if (h.has(GuideIntent.emergency)) return _emergency();
    final asked = s.asked;

    // ---- controls
    if (h.has(GuideIntent.startOver)) return tapped(Tap.fresh, null);
    if (h.has(GuideIntent.stop)) {
      if (s.reminder && h.shown.toLowerCase().contains('remind')) {
        return tapped(Tap.cancelReminder, null);
      }
      return _say(['stopped'], const [_next, _person]);
    }
    if (h.has(GuideIntent.back))
      return s.previous == null ? _advance() : _back();
    if (h.spanish && h.payments.isEmpty) {
      return _say(['spanish'], _start);
    }

    // These two need the answer before anything is added.
    if ((asked == Asked.wentOrWanted || asked == Asked.fixOrSecond) &&
        h.payments.every((p) => p.minor == null) &&
        h.method == null &&
        _answered(h, asked)) {
      return;
    }

    final newFacts = _merge(h);
    if (newFacts == null) return; // A question was asked instead.

    if (h.has(GuideIntent.noContact) && h.wishes.isEmpty && !newFacts.money) {
      return _say(['cancelled'], const [_next, _tellerCard]);
    }
    if (h.has(GuideIntent.wrong) && !newFacts.any) return _wrong();
    if (h.has(GuideIntent.courier)) {
      return _say([
        'courier'
      ], [
        const GuideChoice('Call 911', Tap.keypad, '911'),
        s.sent.isEmpty ? _paidChoice : _next,
        _person,
      ]);
    }
    if (h.has(GuideIntent.evidence) &&
        h.wishes.isEmpty &&
        !newFacts.money &&
        !newFacts.shared &&
        _mild) {
      return _say(['evidence', if (s.paid == null) 'ask_paid'],
          s.paid == null ? _yesNo : const [_bank, _person, _tellerCard],
          ask: s.paid == null ? Asked.paidYet : null);
    }
    if (h.has(GuideIntent.typedNumber)) {
      return _say(['typed_number'], const [_bank, _person, _next]);
    }

    // ---- answers to the open question
    if (!newFacts.any && h.wishes.isEmpty && _answered(h, asked)) return;

    // A plain "yes" never opens anything. It shows the same button again.
    final open = before.action;
    if (open != null &&
        !newFacts.any &&
        h.wishes.isEmpty &&
        (h.has(GuideIntent.yes) || h.has(GuideIntent.whatNow)) &&
        s.asked == null) {
      final r = before.reply;
      s = s._with(
        reply: GuideReply(
          cards: const ['press_it'],
          say: [guideCard('press_it').say],
          choices: r.choices,
          script: r.script,
          action: open._at(_turn, world.now),
        ),
      );
      return;
    }

    // ---- asks for a call or text
    if (h.wishes.isNotEmpty) return _wish(h, newFacts);

    // ---- questions about what to say or do
    if (h.has(GuideIntent.whatToSay)) return _script();
    if (h.has(GuideIntent.saidNo)) {
      return _say([
        'said_no'
      ], const [
        GuideChoice('What to ask next', Tap.open, '/after-report'),
        _person,
        _next,
      ]);
    }
    if (asked == Asked.outcome || s.lastContact != null) {
      if (h.has(GuideIntent.noAnswer)) return _outcome(ContactOutcome.noAnswer);
      if (h.has(GuideIntent.didNotCall) && asked == Asked.outcome) {
        return _outcome(ContactOutcome.notCalled);
      }
      if (h.has(GuideIntent.reached) && !newFacts.any) {
        return _outcome(ContactOutcome.reached);
      }
    }
    if (h.has(GuideIntent.didNotCall) && !newFacts.any) {
      return _say(['not_called'], const [_bank, _person, _next]);
    }
    if (h.has(GuideIntent.noAnswer)) {
      return _say(['no_answer_bank'], const [_bank, _person, _tellerCard]);
    }
    if (h.has(GuideIntent.reached) && !newFacts.any && h.wishes.isEmpty) {
      return _outcome(ContactOutcome.reached);
    }
    if (h.has(GuideIntent.called) && !newFacts.any) {
      return _say([
        'outcome'
      ], const [
        GuideChoice('I reached someone', Tap.reached),
        GuideChoice('I couldn’t get through', Tap.noAnswer),
      ], ask: Asked.outcome);
    }
    if (h.has(GuideIntent.cantAfford) && s.sent.isEmpty) {
      return _say(['cant_afford'], _start);
    }
    if (h.has(GuideIntent.readNumbers) && !newFacts.any) {
      final m = s.activeEntry?.method ?? s.namedMethod ?? s.toldMethod;
      if (m == RecoveryMethod.giftCard) {
        s = s._with(namedMethod: m);
        return tapped(Tap.paid, null);
      }
      return _sharedMenu();
    }
    if (h.has(GuideIntent.calledBack) && !newFacts.any) {
      return _say(['called_back'], const [_bank, _person, _next]);
    }
    if (h.has(GuideIntent.whoToCall) && !newFacts.any) {
      return s.sent.isNotEmpty || s.facts.shared.isNotEmpty
          ? _advance()
          : _say([
              'who_to_call'
            ], const [
              GuideChoice('My bank', Tap.callBank),
              GuideChoice('Someone I trust', Tap.contactSomeone),
            ], ask: Asked.bankOrPerson);
    }
    if (h.has(GuideIntent.worried) && (h.helperPaid || !newFacts.any)) {
      return h.helperPaid
          ? _say([
              'worried_paid'
            ], const [
              GuideChoice('Choose how it went', Tap.changeMethod),
              GuideChoice('Words that help', Tap.open, '/worried'),
              _person,
            ])
          : _say([
              'worried'
            ], const [
              GuideChoice('Words that help', Tap.open, '/worried'),
              GuideChoice('They already paid', Tap.paid),
            ]);
    }
    if (h.has(GuideIntent.recoveryOffer)) {
      return _say(['recovery_offer'], const [_bank, _person, _next]);
    }
    if (h.has(GuideIntent.receivedMoney) && !newFacts.money) {
      return _say(['received'], const [_bank, _person, _next]);
    }

    if (h.has(GuideIntent.isItReal) &&
        !h.has(GuideIntent.checkMessage) &&
        !h.has(GuideIntent.shouldPay) &&
        !newFacts.money &&
        !newFacts.shared &&
        _mild) {
      return _say(['is_it_real', if (s.paid == null) 'ask_paid'],
          s.paid == null ? _yesNo : const [_bank, _person, _next],
          ask: s.paid == null ? Asked.paidYet : null);
    }

    if (h.has(GuideIntent.shouldShare) && !newFacts.shared && !newFacts.money) {
      final ask = s.paid == null;
      return _say(['dont_share', if (ask) 'ask_paid'],
          ask ? _yesNo : const [_bank, _person, _next],
          ask: ask ? Asked.paidYet : null);
    }

    // A bill paid the usual way, with nothing odd about it.
    if (h.usual &&
        s.routine &&
        !s.pressed &&
        s.sent.length <= 1 &&
        facts.shared.isEmpty &&
        const {null, 'routine'}.contains(_concern())) {
      return _say([
        'routine'
      ], const [
        GuideChoice('Something is wrong with it', Tap.next),
        GuideChoice('Something changed', Tap.open, '/compare'),
      ]);
    }

    // ---- facts lead, with the urgent step first
    if (newFacts.any) return _advance(ashamed: h.has(GuideIntent.ashamed));

    if (h.notShared.isNotEmpty && h.shared.isEmpty) {
      final ask = s.paid == null;
      return _say(['kept', if (ask) 'ask_paid'],
          ask ? _yesNo : const [_bank, _person, _next],
          ask: ask ? Asked.paidYet : null);
    }
    if (h.has(GuideIntent.sentOther)) {
      return _say([
        'sent_other'
      ], const [
        GuideChoice('Yes, it did', Tap.sharedMenu),
        GuideChoice('No', Tap.notShared),
      ], ask: Asked.sharedSomething);
    }
    if (h.has(GuideIntent.howMuch)) return _howMuch();
    if (h.has(GuideIntent.guarantee)) {
      return s.sent.isEmpty
          ? _say(['guarantee', 'ask_paid'], _yesNo, ask: Asked.paidYet)
          : _say([
              'guarantee'
            ], [
              s.activeEntry?.method == null
                  ? const GuideChoice('Choose how it went', Tap.changeMethod)
                  : const GuideChoice('Who to contact', Tap.next),
              const GuideChoice('What do I say?', Tap.whatToSay),
            ]);
    }
    if (h.has(GuideIntent.recover)) return _askPaidOrAdvance();
    if (h.has(GuideIntent.shouldPay)) return _shouldPay();
    if (h.has(GuideIntent.protectAccount)) return _sharedMenu();
    if (h.has(GuideIntent.isItReal) && !h.has(GuideIntent.checkMessage)) {
      return _say(['is_it_real'], const [_bank, _person, _next]);
    }
    if (h.has(GuideIntent.checkMessage)) {
      return _say([
        'check_message'
      ], const [
        GuideChoice('Check a message', Tap.open, '/checker'),
        _bank,
        _next,
      ]);
    }
    if (h.has(GuideIntent.invest)) {
      return _say([
        'invest'
      ], const [
        GuideChoice('Check an investment', Tap.open, '/platform'),
        _person,
      ]);
    }
    if (h.has(GuideIntent.compare)) {
      return _say([
        'compare'
      ], const [
        GuideChoice('Compare the details', Tap.open, '/compare'),
        _bank,
      ]);
    }
    if (h.has(GuideIntent.teller)) {
      return _say(['teller'], const [_tellerCard, _bank, _next]);
    }
    if (h.has(GuideIntent.remind)) return _remind();
    if (h.has(GuideIntent.savedCase)) {
      return _say([
        'saved_case'
      ], const [
        GuideChoice('Open saved cases', Tap.open, '/cases'),
        _next,
      ]);
    }
    if (h.has(GuideIntent.save)) return _save();
    if (h.has(GuideIntent.report) || h.has(GuideIntent.policeOrReport)) {
      return _say([
        'report'
      ], const [
        GuideChoice('Make the page', Tap.open, '/report-page'),
        GuideChoice('Who to report it to', Tap.open, '/after-report'),
      ]);
    }
    if (h.has(GuideIntent.source)) return _source();
    if (h.has(GuideIntent.why)) return _why();
    if (h.has(GuideIntent.again)) return _again();
    if (h.has(GuideIntent.readAloud)) {
      return _say(['read_aloud'], s.reply.choices, ask: s.asked);
    }
    if (h.has(GuideIntent.whatNow)) return _advance();
    if (h.has(GuideIntent.ashamed)) {
      return _advance(ashamed: true);
    }
    if (h.has(GuideIntent.ability)) return _say(['ability'], _start);
    if (h.has(GuideIntent.whoAreYou)) return _say(['who'], const [_next]);
    if (h.has(GuideIntent.thanks)) {
      return _say([
        'thanks'
      ], const [
        _next,
        GuideChoice('Save this as a case', Tap.save),
      ]);
    }
    if (h.has(GuideIntent.hello)) return _say(['hello'], _start);
    if (h.has(GuideIntent.yes) ||
        h.has(GuideIntent.no) ||
        h.has(GuideIntent.unsure)) {
      // No question was open, so a bare "yes" starts nothing.
      if (h.has(GuideIntent.unsure) && _concern() == null && s.sent.isEmpty) {
        return _say(['not_sure'], _start);
      }
      return _advance();
    }
    _unclear();
  }

  void _unclear() {
    final misses = s.misses + 1;
    s = s._with(misses: misses);
    if (misses >= 2) {
      return _say(
        ['unclear_again'],
        const [
          GuideChoice('Help me now', Tap.open, '/help'),
          _bank,
          _person,
          _tellerCard,
        ],
        keepMisses: true,
      );
    }
    _say(['unclear'], _start, keepMisses: true);
  }

  // ---- facts

  /// Puts what was heard into the case. Returns null when it had to ask
  /// something first.
  _New? _merge(Heard h) {
    var c = facts;
    final n = _New();

    final pressures = {...c.pressures, ...h.pressures};
    if (pressures.length != c.pressures.length) n.concern = true;
    final shared = {...c.shared, ...h.shared}.difference(h.notShared);
    if (!shared.every(c.shared.contains)) n.shared = true;
    if (h.reason != null && h.reason != c.reason) n.concern = true;
    c = c.copyWith(pressures: pressures, shared: shared, reason: h.reason);

    final stories = {
      ...s.stories,
      if (h.has(GuideIntent.bankCalled)) Story.bank,
      if (h.toldMethod == RecoveryMethod.giftCard) Story.gift,
      if (h.has(GuideIntent.familyTrouble)) Story.family,
      if (h.has(GuideIntent.government)) Story.government,
      if (h.has(GuideIntent.techSupport)) Story.tech,
      if (h.has(GuideIntent.romance)) Story.romance,
      if (h.has(GuideIntent.prize)) Story.prize,
      if (h.has(GuideIntent.job)) Story.job,
    };
    if (stories.length != s.stories.length) n.concern = true;
    if (h.has(GuideIntent.pressure) || h.has(GuideIntent.bankCalled)) {
      n.concern = true;
    }
    if (h.has(GuideIntent.routine)) n.concern = true;
    s = s._with(
      facts: c,
      stories: stories,
      toldMethod: h.toldMethod,
      routine: s.routine || h.has(GuideIntent.routine),
      wire: s.wire || h.wire,
      card: s.card || h.card,
      cash: s.cash || h.cash,
      pressed: s.pressed || h.has(GuideIntent.pressure),
      screenSafe: h.pressures.contains(Pressure.screenControl) ||
              h.shared.contains(SharedThing.screen)
          ? false
          : null,
    );

    // ---- "I haven't paid"
    if (h.has(GuideIntent.notPaid) &&
        !h.payments.any((p) => p.stage == HeardStage.sent)) {
      final aboutFee = h.payments.any((p) => p.stage == HeardStage.notSent) ||
          h.minor != null;
      if (s.sent.isEmpty) {
        s = s._with(paid: false);
        n.money = true;
      } else if (!aboutFee) {
        _say([
          'really_unpaid'
        ], const [
          GuideChoice('Yes, nothing went out', Tap.nothingSent),
          GuideChoice('No, it did go out', Tap.itWasSent),
        ], ask: Asked.reallyUnpaid);
        return null;
      } else {
        n.money = true;
      }
    }

    // ---- answers without a verb: "$800", "Zelle", "yes, $2,000 yesterday"
    var heard = h.payments.toList();
    final answersPaid = s.asked == Asked.paidYet &&
        (h.has(GuideIntent.yes) || h.minor != null || h.method != null) &&
        !h.has(GuideIntent.notPaid) &&
        !h.has(GuideIntent.no);
    if (heard.isEmpty &&
        answersPaid &&
        h.minor != null &&
        !h.has(GuideIntent.yes) &&
        h.daysAgo == null &&
        h.method == null) {
      s = s._with(held: HeardPayment(HeardStage.sent, minor: h.minor));
      _say(
          ['amount_which'],
          const [
            GuideChoice('It went out', Tap.second),
            GuideChoice('They want it', Tap.theyWant),
          ],
          ask: Asked.wentOrWanted,
          fill: {
            'who': formatMoney(h.minor!, 'USD'),
          });
      return null;
    }
    if (heard.isEmpty && answersPaid) {
      heard = [
        HeardPayment(HeardStage.sent,
            minor: h.minor, method: h.method, daysAgo: h.daysAgo),
      ];
    }

    for (final p in heard) {
      switch (p.stage) {
        case HeardStage.asked || HeardStage.notSent:
          if (p.minor == null &&
              (p.stage == HeardStage.asked ||
                  s.sent.isEmpty &&
                      !heard.any((q) => q.stage == HeardStage.sent))) {
            continue;
          }
          _ask(p);
          n.money = true;
        case HeardStage.sent:
          if (!_sentOne(p, h)) return null;
          n.money = true;
      }
    }
    if (heard.any((p) => p.stage == HeardStage.sent)) return n;

    // ---- a method or amount on its own
    final active = s.activeEntry;
    if (h.method != null && s.sent.isNotEmpty) {
      if (s.asked == Asked.whichPayment || s.sent.length > 1 && h.correction) {
        s = s._with(held: HeardPayment(HeardStage.sent, method: h.method));
        _whichPayment();
        return null;
      }
      if (active!.method == null ||
          active.method == h.method ||
          h.correction ||
          s.asked == Asked.method) {
        _setMethod(active, h.method!);
        n.money = true;
      } else if (active.method != h.method &&
          !n.concern &&
          !h.has(GuideIntent.shouldPay)) {
        s = s._with(held: HeardPayment(HeardStage.sent, method: h.method));
        _fixOrSecond(active);
        return null;
      }
    } else if (h.method != null) {
      s = s._with(namedMethod: h.method);
      if (s.paid == null) n.namedMethod = true;
    }
    if ((h.wire || h.card || h.cash) &&
        s.sent.isNotEmpty &&
        active?.method == null) {
      n.money = true;
    }
    if (h.minor != null && heard.isEmpty && s.sent.isNotEmpty) {
      if (h.correction || active!.minor == null) {
        facts = facts.put(active!.copyWith(minor: h.minor));
        n.money = true;
      }
    }
    if (h.daysAgo != null &&
        heard.isEmpty &&
        active != null &&
        h.wishes.isEmpty &&
        !h.has(GuideIntent.remind)) {
      facts = facts.put(active.copyWith(
        at: DateTime(
            world.now.year, world.now.month, world.now.day - h.daysAgo!),
      ));
      n.money = true;
    }
    if (active != null &&
        (s.cash || active.method == RecoveryMethod.mailedCash) &&
        RegExp(r'\b(?:fedex|ups|dhl)\b').hasMatch(h.shown.toLowerCase())) {
      _setMethod(active, RecoveryMethod.shippedCash);
      n.money = true;
    }
    // "It was my bank" after "How did you send it?"
    if (s.asked == Asked.method &&
        h.method == null &&
        active != null &&
        active.method == null &&
        RegExp(r'\bbank\b').hasMatch(h.shown.toLowerCase()) &&
        h.wishes.isEmpty) {
      _setMethod(active, RecoveryMethod.bankTransfer);
      n.money = true;
    }
    return n;
  }

  void _setMethod(CaseEntry e, RecoveryMethod m) {
    facts = facts
        .put(e.copyWith(method: m))
        .copyWith(methods: {...facts.methods}..remove(e.method));
    s = s._with(active: e.id, wire: false, card: false, cash: false);
  }

  void _ask(HeardPayment p) {
    final same =
        facts.openRequests.where((e) => p.minor == null || e.minor == p.minor);
    if (same.isNotEmpty) return;
    // "They asked for $500 and I paid $500" is one amount, already paid.
    if (p.stage == HeardStage.asked &&
        !p.another &&
        facts.payments.any((e) => e.minor == p.minor)) {
      return;
    }
    facts = facts.put(CaseEntry(
      id: _id('ask'),
      kind: EntryKind.request,
      minor: p.minor,
      approximate: p.about,
      method: p.method,
      reason: facts.reason,
    ));
  }

  /// False when it had to ask whether this is a correction.
  bool _sentOne(HeardPayment p, Heard h) {
    final at = p.daysAgo == null
        ? null
        : DateTime(world.now.year, world.now.month, world.now.day - p.daysAgo!);
    if (p.notMe) facts = facts.copyWith(whoPaid: WhoPaid.notMe);
    s = s._with(paid: true);
    final active = s.activeEntry;
    final method = p.method ??
        (active != null
            ? null
            : s.namedMethod ?? (p.same ? s.toldMethod : null));

    CaseEntry fill(CaseEntry e) => e.copyWith(
          minor: p.minor,
          method: method,
          at: at,
          approximate: p.minor == null ? null : p.about,
        );
    bool fits(CaseEntry e) =>
        method == null || e.method == null || e.method == method;

    if (h.correction && active != null && !p.another) {
      if (s.sent.length > 1) {
        s = s._with(held: p);
        _whichPayment();
        return false;
      }
      facts = facts.put(fill(active));
      s = s._with(active: active.id, clearNamed: true);
      return true;
    }
    if (!p.another) {
      final same =
          s.sent.where((e) => p.minor != null && e.minor == p.minor && fits(e));
      if (same.isNotEmpty) {
        facts = facts.put(fill(same.last));
        s = s._with(active: same.last.id);
        return true;
      }
      if (active != null &&
          fits(active) &&
          (p.minor == null || active.minor == null)) {
        facts = facts.put(fill(active));
        s = s._with(active: active.id);
        return true;
      }
      if (active != null && p.minor == null) {
        // A different way of paying, and no word on which payment.
        s = s._with(held: p);
        _fixOrSecond(active);
        return false;
      }
    }
    final request = facts.openRequests
        .where((e) => p.minor != null && e.minor == p.minor)
        .firstOrNull;
    if (request != null) {
      facts = facts.payRequest(request.id, at: at, method: method);
      s = s._with(active: 'paid-${request.id}', clearNamed: true);
      return true;
    }
    final id = _id('paid');
    facts = facts.put(CaseEntry(
      id: id,
      kind: EntryKind.payment,
      minor: p.minor,
      approximate: p.about,
      at: at,
      method: method,
    ));
    s = s._with(active: id, clearNamed: true);
    return true;
  }

  String _describe(CaseEntry e) => [
        if (e.minor != null) formatMoney(e.minor!, e.currency) else 'a payment',
        if (e.method != null) 'by ${_by(e.method!)}',
      ].join(' ');

  void _fixOrSecond(CaseEntry active) => _say(
      ['fix_or_second'],
      const [
        GuideChoice('A correction', Tap.correction),
        GuideChoice('A second payment', Tap.second),
      ],
      ask: Asked.fixOrSecond,
      fill: {
        'who': _describe(active),
      });

  void _whichPayment() => _say([
        'which_payment'
      ], [
        for (final e in s.sent)
          GuideChoice(_describe(e), Tap.pickPayment, e.id),
      ], ask: Asked.whichPayment);

  // ---- the next useful step

  static const _yesNo = [
    GuideChoice('Yes', Tap.paidYes),
    GuideChoice('No', Tap.paidNo),
    GuideChoice('I’m not sure', Tap.paidUnsure),
  ];

  void _askPaidOrAdvance() => s.sent.isEmpty
      ? _say(['ask_paid'], _yesNo, ask: Asked.paidYet)
      : _advance();

  void _advance({bool ashamed = false, String? lead}) {
    final comfort = ashamed ? guideCard('comfort').say : lead;

    // Someone may be watching. Say that before anything about money.
    final watched = facts.pressures.contains(Pressure.screenControl) ||
        facts.shared.contains(SharedThing.screen);
    if (watched && !s.screenSafe && !s.screenTold) {
      s = s._with(screenTold: true);
      return _say([
        'screen',
        if (s.sent.isNotEmpty) 'screen_paid'
      ], [
        const GuideChoice('Nobody can see this now', Tap.safeDevice),
        _tellerCard,
        const GuideChoice('Hide this screen', Tap.open, '/quiet'),
      ], lead: comfort);
    }

    final active = s.activeEntry;
    if (s.sent.isNotEmpty) return _help(active!, comfort);

    if (facts.shared.isNotEmpty) {
      final card = _sharedCard();
      final ask = s.paid == null;
      return _say([card, if (ask) 'ask_paid'], ask ? _yesNo : _afterShared,
          ask: ask ? Asked.paidYet : null, lead: comfort);
    }

    final card = _concern();
    if (card == null) {
      if (s.paid == false) {
        return _say(['not_paid'], const [_bank, _person, _tellerCard],
            lead: comfort);
      }
      if (s.namedMethod != null) {
        return _say(['ask_paid'], _yesNo, ask: Asked.paidYet, lead: comfort);
      }
      return _say(['start'], _start, lead: comfort);
    }
    if (card == 'routine') {
      return _say([
        card
      ], const [
        GuideChoice('Something changed', Tap.open, '/compare'),
        _bank,
      ], lead: comfort);
    }
    if (s.paid == null) {
      return _say([card, 'ask_paid'], _yesNo,
          ask: Asked.paidYet, lead: comfort);
    }
    _say([
      card,
      if (s.paid == false) 'not_paid'
    ], [
      if (facts.pressures.contains(Pressure.coached)) _tellerCard,
      if (facts.reason == DemandReason.detailsChanged)
        const GuideChoice('Compare the details', Tap.open, '/compare'),
      _bank,
      _person,
      if (!facts.pressures.contains(Pressure.coached)) _tellerCard,
    ], lead: comfort);
  }

  static const _afterShared = [
    _bank,
    GuideChoice('More steps', Tap.open, '/paid'),
    _person,
  ];

  String _sharedCard() => switch (facts.shared) {
        final t when t.contains(SharedThing.screen) => 'shared_screen',
        final t when t.contains(SharedThing.code) => 'shared_code',
        final t when t.contains(SharedThing.password) => 'shared_password',
        final t when t.contains(SharedThing.cardNumber) => 'shared_card',
        _ => 'shared_identity',
      };

  /// Nothing more serious than a caller or a message was described.
  bool get _mild =>
      s.sent.isEmpty &&
      facts.shared.isEmpty &&
      const {null, 'pressure', 'bank_called'}.contains(_concern());

  /// The most serious thing the user described, or null.
  String? _concern() {
    if (facts.reason == DemandReason.withdraw) return 'fee_unpaid';
    if (facts.pressures.contains(Pressure.safeAccount) ||
        facts.reason == DemandReason.protectAccount) {
      return 'safe_account';
    }
    if (facts.pressures.contains(Pressure.coached)) return 'coached';
    if (s.stories.contains(Story.family)) return 'family';
    if (s.stories.contains(Story.government)) return 'government';
    if (s.stories.contains(Story.tech)) return 'tech';
    if (s.stories.contains(Story.romance)) return 'romance';
    if (s.stories.contains(Story.prize)) return 'prize';
    if (s.stories.contains(Story.job)) return 'job';
    if (facts.reason == DemandReason.detailsChanged) return 'details_changed';
    if (s.stories.contains(Story.gift)) return 'gift_asked';
    if (s.stories.contains(Story.bank)) return 'bank_called';
    if (facts.pressures.isNotEmpty) return 'pressure';
    if (s.routine && facts.openRequests.isEmpty) return 'routine';
    if (facts.openRequests.isNotEmpty || s.pressed) return 'pressure';
    return null;
  }

  void _help(CaseEntry e, String? lead) {
    final method = e.method;
    // The new demand comes first, then the money that can still be chased.
    final stop = facts.openRequests.isEmpty
        ? facts.reason == DemandReason.withdraw
            ? 'fee_paid'
            : null
        : facts.reason == DemandReason.withdraw
            ? 'fee_paid'
            : 'more_paid';
    if (method == null) {
      if (facts.whoPaid == WhoPaid.notMe) {
        return _say([
          if (stop != null) stop,
          'taken'
        ], const [
          GuideChoice(
              'My bank account', Tap.method, RecoveryMethod.bankTransfer),
          GuideChoice('Zelle', Tap.method, RecoveryMethod.zelle),
          GuideChoice('Debit card', Tap.method, RecoveryMethod.debitCard),
          GuideChoice('Credit card', Tap.method, RecoveryMethod.creditCard),
          GuideChoice('A payment app', Tap.method, RecoveryMethod.paymentApp),
          _bank,
        ], ask: Asked.method, lead: lead);
      }
      if (s.wire) {
        return _say([
          if (stop != null) stop,
          'ask_wire'
        ], const [
          GuideChoice('My bank', Tap.method, RecoveryMethod.bankTransfer),
          GuideChoice(
              'A transfer company', Tap.method, RecoveryMethod.moneyTransfer),
          GuideChoice('I’m not sure', Tap.method, RecoveryMethod.unsure),
        ], ask: Asked.method, lead: lead);
      }
      if (s.card) {
        return _say([
          if (stop != null) stop,
          'ask_card'
        ], const [
          GuideChoice('Credit card', Tap.method, RecoveryMethod.creditCard),
          GuideChoice('Debit card', Tap.method, RecoveryMethod.debitCard),
          GuideChoice('Gift card', Tap.method, RecoveryMethod.giftCard),
        ], ask: Asked.method, lead: lead);
      }
      if (s.cash) {
        return _say([
          if (stop != null) stop,
          'ask_cash'
        ], const [
          GuideChoice(
              'I handed it over', Tap.method, RecoveryMethod.handedCash),
          GuideChoice('U.S. mail', Tap.method, RecoveryMethod.mailedCash),
          GuideChoice('FedEx or UPS', Tap.method, RecoveryMethod.shippedCash),
          GuideChoice('A crypto machine', Tap.method, RecoveryMethod.cryptoAtm),
        ], ask: Asked.method, lead: lead);
      }
      return _say([if (stop != null) stop, 'ask_method'], _methods,
          ask: Asked.method, lead: lead);
    }
    final route = recoveryRoute(method);
    final fresh = _fresh(route);
    // Every payment with its own route stays in reach.
    final others = [
      for (final o in s.sent)
        if (o.id != e.id && o.method != method) o,
    ];
    s = s._with(
      reply: GuideReply(
        cards: [
          if (stop != null) stop,
          'route_${method.name}',
          if (facts.shared.isNotEmpty) 'also_account',
        ],
        say: [
          if (lead != null) lead,
          if (stop != null) _filled(stop),
          if (others.isNotEmpty) 'This is for ${_describe(e)}.',
          if (fresh) ...['${route.who} now.', route.find] else
            _filled('general_direct'),
          if (route.keep != null && fresh) route.keep!,
          if (facts.shared.isNotEmpty) guideCard('also_account').say,
        ],
        script: guideScript(facts, e),
        source: fresh && route.checked
            ? route.source
            : stop == null
                ? null
                : guideCard(stop).source,
        why: stop == null
            ? 'The company that moved the money is the one that can try to '
                'stop it.'
            : guideCard(stop).why,
        choices: [
          if (route.bank)
            _bank
          else
            const GuideChoice('Open my phone', Tap.keypad),
          if (route.bank)
            _person
          else
            const GuideChoice('Call my bank too', Tap.callBank),
          for (final o in others.take(2))
            GuideChoice('Help with ${_describe(o)}', Tap.helpWith, o.id),
          const GuideChoice('I paid another way', Tap.changeMethod),
          const GuideChoice('More steps', Tap.open, '/paid'),
        ],
      ),
      clearAsked: true,
      misses: 0,
    );
  }

  bool _fresh(RecoveryRoute r) {
    final read = DateTime.tryParse(r.source.read);
    return read != null && world.now.difference(read).inDays <= guideReviewDays;
  }

  String _filled(String id) {
    var t = guideCard(id).say;
    _fill().forEach((k, v) => t = t.replaceAll('{$k}', v));
    return t;
  }

  static final _methods = [
    for (final m in RecoveryMethod.values) GuideChoice(m.label, Tap.method, m),
  ];

  // ---- answers

  /// True when the message answered the question that was open.
  bool _answered(Heard h, Asked? asked) {
    final yes = h.has(GuideIntent.yes);
    final no = h.has(GuideIntent.no);
    final unsure = h.has(GuideIntent.unsure);
    switch (asked) {
      case Asked.paidYet:
        if (yes) return _done(() => tapped(Tap.paidYes, null));
        if (no) return _done(() => tapped(Tap.paidNo, null));
        if (unsure) return _done(() => tapped(Tap.paidUnsure, null));
      case Asked.method:
        if (unsure) {
          return _done(() => tapped(Tap.method, RecoveryMethod.unsure));
        }
      case Asked.outcome:
        if (yes) return _done(() => _outcome(ContactOutcome.reached));
        if (no) return _done(() => _outcome(ContactOutcome.noAnswer));
      case Asked.fixOrSecond:
        if (RegExp(r'\b(?:second|another|both|two)\b')
            .hasMatch(h.shown.toLowerCase())) {
          return _done(() => tapped(Tap.second, null));
        }
        if (yes || h.correction || h.shown.toLowerCase().contains('correct')) {
          return _done(() => tapped(Tap.correction, null));
        }
      case Asked.wentOrWanted:
        final t = h.shown.toLowerCase();
        if (yes || RegExp(r'\b(?:went|sent|paid|out|already)\b').hasMatch(t)) {
          return _done(() => tapped(Tap.second, null));
        }
        if (no || RegExp(r'\b(?:want|asking|they)').hasMatch(t)) {
          return _done(() => tapped(Tap.theyWant, null));
        }
      case Asked.reallyUnpaid:
        if (yes) return _done(() => tapped(Tap.nothingSent, null));
        if (no) return _done(() => tapped(Tap.itWasSent, null));
      case Asked.sharedSomething:
        if (yes) return _done(_sharedMenu);
        if (no) return _done(() => tapped(Tap.notShared, null));
      case Asked.pasted:
        if (yes) return _done(() => tapped(Tap.gotMessage, null));
      case Asked.useCase:
        if (yes) return _done(() => tapped(Tap.useCase, null));
        if (no) return _done(() => tapped(Tap.fresh, null));
      case Asked.bankOrPerson:
        final t = h.shown.toLowerCase();
        if (t.contains('bank')) return _done(_callBank);
        if (RegExp(r'\b(?:some|trust|family|friend|person)').hasMatch(t)) {
          return _done(() => tapped(Tap.contactSomeone, null));
        }
      case Asked.whichPayment || Asked.crisisCompany || null:
        return false;
    }
    return false;
  }

  bool _done(void Function() act) {
    act();
    return true;
  }

  // ---- taps

  void tapped(Tap tap, Object? value) {
    switch (tap) {
      case Tap.pressured:
        s = s._with(pressed: true);
        if (_concern() == 'pressure' && facts.pressures.isEmpty) {
          return _say(['pressure', 'ask_paid'], _yesNo, ask: Asked.paidYet);
        }
        _advance();
      case Tap.paid || Tap.paidYes:
        s = s._with(paid: true);
        if (s.sent.isEmpty) {
          final id = _id('paid');
          facts = facts.put(CaseEntry(
            id: id,
            kind: EntryKind.payment,
            method: s.namedMethod,
          ));
          s = s._with(active: id, clearNamed: true);
        }
        _advance();
      case Tap.paidNo:
        s = s._with(paid: false);
        _advance();
      case Tap.paidUnsure:
        _say([
          'general_direct'
        ], const [
          _bank,
          GuideChoice('It did go out', Tap.paid),
          GuideChoice('Nothing went out', Tap.paidNo),
          _person,
        ],
            lead: 'Look in the account or app you would have used. If you see '
                'a payment, act on it now.');
      case Tap.method:
        final m = value as RecoveryMethod;
        final e = s.activeEntry;
        if (e == null) {
          s = s._with(namedMethod: m);
          return tapped(Tap.paid, null);
        }
        _setMethod(e, m);
        _advance();
      case Tap.changeMethod:
        _say(['ask_method'], _methods, ask: Asked.method);
      case Tap.shared:
        facts = facts.copyWith(
          shared: {...facts.shared, value as SharedThing},
        );
        if (value == SharedThing.screen) s = s._with(screenSafe: false);
        _advance();
      case Tap.sharedMenu:
        _sharedMenu();
      case Tap.notShared:
        if (s.sent.isEmpty && s.paid == null) s = s._with(paid: false);
        _advance();
      case Tap.second:
        final p = s.held;
        s = s._with(clearHeld: true, paid: true);
        if (p == null) return _advance();
        final id = _id('paid');
        facts = facts.put(CaseEntry(
          id: id,
          kind: EntryKind.payment,
          minor: p.minor,
          approximate: p.about,
          method: p.method,
        ));
        s = s._with(active: id);
        _advance();
      case Tap.theyWant:
        final p = s.held;
        s = s._with(clearHeld: true);
        if (p != null) _ask(HeardPayment(HeardStage.asked, minor: p.minor));
        _advance();
      case Tap.correction:
        _fix(s.activeEntry);
      case Tap.pickPayment:
        _fix(facts.entry(value as String));
      case Tap.helpWith:
        s = s._with(active: value as String);
        _advance();
      case Tap.nothingSent:
        for (final e in s.sent.toList()) {
          facts = facts.remove(e.id);
        }
        s = s._with(paid: false);
        _advance(lead: guideCard('removed').say);
      case Tap.itWasSent:
        _advance();
      case Tap.moreMoney:
        facts = facts.copyWith(reason: DemandReason.withdraw);
        _advance();
      case Tap.beforePay:
        if (_concern() != null) return _advance();
        _shouldPay();
      case Tap.callBank:
        _callBank(value as String?);
      case Tap.callPerson:
        _contact(GuideActionKind.callPerson, ref: value as String?);
      case Tap.textPerson:
        _contact(GuideActionKind.textPerson, ref: value as String?);
      case Tap.contactSomeone:
        _choosePerson();
      case Tap.keypad:
        _keypad(value as String?);
      case Tap.whatToSay:
        _script();
      case Tap.remind:
        _remind();
      case Tap.save:
        _save();
      case Tap.cancelReminder:
        s = s._with(reminder: false);
        _say(['remind_cancelled'], const [_next]);
      case Tap.reached:
        _outcome(ContactOutcome.reached);
      case Tap.noAnswer:
        _outcome(ContactOutcome.noAnswer);
      case Tap.notCalled:
        _outcome(ContactOutcome.notCalled);
      case Tap.next || Tap.useCase:
        _advance();
      case Tap.safeDevice:
        s = s._with(screenSafe: true);
        _advance();
      case Tap.menu:
        _say(['start'], _start);
      case Tap.why:
        _why();
      case Tap.gotMessage:
        _say([
          'evidence',
          'is_it_real'
        ], const [
          GuideChoice('Check the message', Tap.open, '/checker'),
          _bank,
          _paidChoice,
        ]);
      case Tap.myWords:
        // The app sends the words again as typed, so nothing is lost.
        _advance();
      case Tap.fresh:
        s = GuideState(
          facts: CaseFile(
            id: 'guide-${world.now.microsecondsSinceEpoch}',
            createdAt: world.now,
            updatedAt: world.now,
          ),
          reply: _reply(['start'], _start),
          revision: _turn,
          reminder: s.reminder,
        );
        _restored = true;
      case Tap.open:
        // The app opens the screen. The talk stays where it was.
        s = s._with(
          reply: GuideReply(
            cards: before.reply.cards,
            say: before.reply.say,
            choices: before.reply.choices,
            script: before.reply.script,
            source: before.reply.source,
            why: before.reply.why,
          ),
        );
    }
  }

  void _fix(CaseEntry? e) {
    final p = s.held;
    s = s._with(clearHeld: true);
    if (e == null || p == null) return _wrong();
    facts = facts.put(e.copyWith(
      minor: p.minor,
      method: p.method,
      approximate: p.minor == null ? null : p.about,
    ));
    s = s._with(active: e.id);
    _advance(lead: guideCard('changed').say);
  }

  void _wrong() {
    if (s.sent.length > 1) return _whichPayment();
    if (s.sent.isEmpty) return _say(['unclear'], _start);
    _say([
      'changed'
    ], const [
      GuideChoice('Nothing went out', Tap.nothingSent),
      GuideChoice('I paid another way', Tap.changeMethod),
      GuideChoice('It’s right after all', Tap.next),
      GuideChoice('Start over', Tap.fresh),
    ], lead: 'What should I change? You can also type the right amount.');
    s = s._with(
      reply: GuideReply(
        cards: const ['changed'],
        say: const ['What should I change? You can also type it.'],
        choices: s.reply.choices,
      ),
    );
  }

  void _back() {
    final p = s.previous!;
    s = GuideState(
      facts: p.facts,
      reply: GuideReply(
        cards: p.reply.cards,
        say: p.reply.say,
        choices: p.reply.choices,
        script: p.reply.script,
        source: p.reply.source,
        why: p.reply.why,
        // An old preview never comes back to life.
      ),
      revision: _turn,
      asked: p.asked,
      paid: p.paid,
      active: p.active,
      stories: p.stories,
      routine: p.routine,
      screenSafe: p.screenSafe,
      screenTold: p.screenTold,
      pressed: p.pressed,
      wire: p.wire,
      card: p.card,
      cash: p.cash,
      namedMethod: p.namedMethod,
      toldMethod: p.toldMethod,
      held: p.held,
      lastContact: p.lastContact,
      lastContactId: p.lastContactId,
      previous: p.previous,
      // What was saved or set on the phone stays so.
      fromCase: s.fromCase,
      reminder: s.reminder,
    );
    _restored = true;
  }

  void _sharedMenu() => _say([
        'shared_code'
      ], [
        for (final t in SharedThing.values) GuideChoice(t.label, Tap.shared, t),
      ], lead: 'What did you share?');

  // ---- questions

  void _howMuch() {
    final said = moneyStatement(facts);
    if (said.isEmpty) {
      return _say([
        'how_much_none'
      ], const [
        GuideChoice('Add up payments', Tap.open, '/case-file'),
        _next,
      ]);
    }
    s = s._with(
      reply: GuideReply(
        cards: const ['how_much'],
        say: ['These are the amounts you told me.', ...said],
        choices: const [
          _next,
          GuideChoice('Save this as a case', Tap.save),
        ],
      ),
      clearAsked: true,
      misses: 0,
    );
  }

  void _shouldPay() {
    if (s.sent.isNotEmpty && facts.openRequests.isNotEmpty) {
      return _advance(lead: moneyStatement(facts).join(' '));
    }
    if (_concern() case final card? when card != 'routine') {
      return _advance();
    }
    if (s.routine) return _advance();
    _say([
      'should_pay'
    ], const [
      _bank,
      GuideChoice('Review the payment', Tap.open, '/before'),
      _person,
    ]);
  }

  void _why() {
    final why = s.reply.why;
    final source = s.reply.source;
    if (s.reply.cards.contains('start')) return _say(['ability'], _start);
    if (why == null && source == null) {
      return _say(['no_source'], s.reply.choices, ask: s.asked);
    }
    _keep([
      if (why != null) why,
      if (source != null) 'Source: ${source.name}, read ${source.read}.',
    ]);
  }

  void _source() {
    final source = s.reply.source;
    if (source == null) {
      return _say(['no_source'], s.reply.choices, ask: s.asked);
    }
    _keep(['Source: ${source.name}, read ${source.read}.']);
  }

  void _again() {
    // The first sentence is always the thing to do.
    _keep([
      'One step at a time.',
      s.reply.say.first,
      if (s.reply.say.length > 1 && s.asked != null) s.reply.say.last,
    ]);
  }

  /// Answers beside the current step, without losing it.
  void _keep(List<String> say) {
    final r = s.reply;
    s = s._with(
      reply: GuideReply(
        cards: r.cards,
        say: say,
        choices: r.choices,
        source: r.source,
        why: r.why,
      ),
    );
  }

  void _script() {
    final e = s.activeEntry;
    final script = e == null ? guideScript(facts, null) : guideScript(facts, e);
    s = s._with(
      reply: GuideReply(
        cards: const ['script'],
        say: const ['You can read this out. Say only what’s true for you.'],
        script: script,
        source: s.reply.source,
        why: s.reply.why,
        choices: [
          e != null && e.method != null && !recoveryRoute(e.method!).bank
              ? const GuideChoice('Open my phone', Tap.keypad)
              : _bank,
          _next,
          _person,
        ],
      ),
      clearAsked: true,
      misses: 0,
    );
  }

  // ---- calls and texts

  void _wish(Heard h, _New n) {
    _firstWish(h);
    // "Call my bank, then text Ana": the second stays one tap away.
    final later = h.wishes.skip(1).where((w) => w != h.wishes.first);
    if (later.isEmpty) return;
    final choice = switch (later.first) {
      GuideIntent.callBank => _bank,
      GuideIntent.callPerson ||
      GuideIntent.textPerson =>
        const GuideChoice('Then contact someone', Tap.contactSomeone),
      _ => null,
    };
    if (choice == null || s.reply.choices.any((c) => c.tap == choice.tap)) {
      return;
    }
    final r = s.reply;
    s = s._with(
      reply: GuideReply(
        cards: r.cards,
        say: r.say,
        choices: [choice, ...r.choices],
        script: r.script,
        source: r.source,
        why: r.why,
        action: r.action,
      ),
    );
  }

  void _firstWish(Heard h) {
    final first = h.wishes.first;
    switch (first) {
      case GuideIntent.callBank:
        return _callBank();
      case GuideIntent.callPerson:
        return _contact(GuideActionKind.callPerson, who: h.person);
      case GuideIntent.textPerson:
        return _contact(GuideActionKind.textPerson, who: h.person);
      case GuideIntent.callThem:
        final e = s.activeEntry;
        final bank = e?.method != null && recoveryRoute(e!.method!).bank ||
            facts.shared.isNotEmpty;
        if (bank) return _callBank();
        if (e?.method != null) return _keypad(null);
        return _say([
          'who_to_call'
        ], const [
          GuideChoice('My bank', Tap.callBank),
          GuideChoice('Someone I trust', Tap.contactSomeone),
        ], ask: Asked.bankOrPerson);
      default:
        return _advance();
    }
  }

  void _callBank([String? ref]) {
    final banks = world.banks;
    if (banks.isEmpty) {
      return _say([
        'find_bank_number'
      ], const [
        GuideChoice('I have it. Open my phone', Tap.keypad),
        GuideChoice('Save my bank’s number', Tap.open, '/my-bank'),
        _tellerCard,
      ], script: guideScript(facts, s.activeEntry));
    }
    final bank = ref == null
        ? (banks.length == 1 ? banks.single : null)
        : banks.where((b) => b.ref == ref).firstOrNull;
    if (bank == null) {
      return _say([
        'which_bank'
      ], [
        for (final b in banks) GuideChoice(b.name, Tap.callBank, b.ref),
      ]);
    }
    _say(['preview_call'], const [_next, _person],
        script: guideScript(facts, s.activeEntry),
        action: GuideAction(
          kind: GuideActionKind.callBank,
          revision: _turn,
          at: world.now,
          ref: bank.ref,
          name: bank.name,
          mask: bank.mask,
          from: bank.from,
        ));
  }

  void _keypad(String? number) {
    if (number == '911' || number == '988') {
      return _say(number == '988' ? ['crisis', 'crisis_more'] : ['emergency'],
          const [_person, _next],
          action: GuideAction(
            kind: GuideActionKind.line,
            revision: _turn,
            at: world.now,
            name: number == '988' ? '988 Lifeline' : '911',
            number: number,
          ));
    }
    final e = s.activeEntry;
    final provider = e?.method != null && !recoveryRoute(e!.method!).bank;
    _say(['preview_call'], const [_next, _person],
        lead: provider
            ? recoveryRoute(e.method!).find
            : 'Type the number from your card or statement.',
        script: guideScript(facts, e),
        action: GuideAction(
          kind: GuideActionKind.keypad,
          revision: _turn,
          at: world.now,
          name: 'Your phone’s keypad',
          from: 'You type the number yourself.',
          provider: provider,
        ));
    s = s._with(
      reply: GuideReply(
        cards: s.reply.cards,
        say: [
          s.reply.say.first,
          'I can open your phone’s keypad. You type the number and press call.',
        ],
        choices: s.reply.choices,
        script: s.reply.script,
        action: s.reply.action,
      ),
    );
  }

  void _choosePerson({String? card, String name = ''}) {
    if (world.people.isEmpty) {
      return _say([
        'no_people'
      ], const [
        GuideChoice('Add someone', Tap.open, '/family'),
        _bank,
        _next,
      ]);
    }
    _say([
      card ?? 'which_person'
    ], [
      for (final p in world.people.take(4)) ...[
        GuideChoice('Call ${_label(p)}', Tap.callPerson, p.ref),
        GuideChoice('Text ${_label(p)}', Tap.textPerson, p.ref),
      ],
    ], fill: {
      'name': name,
    });
  }

  /// Two people can share a name or a relationship, so both are shown.
  String _label(GuidePerson p) =>
      p.relationship.isEmpty ? p.name : '${p.name} (${p.relationship})';

  void _contact(GuideActionKind kind, {String? who, String? ref}) {
    GuidePerson? person;
    if (ref != null) {
      person = world.people.where((p) => p.ref == ref).firstOrNull;
    } else if (who != null && who.isNotEmpty) {
      final w = who.toLowerCase();
      final found = world.people
          .where((p) =>
              p.name.toLowerCase() == w ||
              _same(p.relationship.toLowerCase(), w))
          .toList();
      if (found.length == 1) {
        person = found.single;
      } else if (found.length > 1) {
        return _say([
          'which_person'
        ], [
          for (final p in found)
            GuideChoice(
                _label(p),
                kind == GuideActionKind.callPerson
                    ? Tap.callPerson
                    : Tap.textPerson,
                p.ref),
        ]);
      } else if (world.people.isNotEmpty) {
        return _choosePerson(card: 'no_person', name: 'your $w');
      }
    }
    if (person == null) return _choosePerson();
    final text = kind == GuideActionKind.textPerson;
    _say([
      text ? 'preview_text' : 'preview_call',
      if (text && s.sent.isNotEmpty) 'dont_wait',
    ], [
      if (s.sent.isNotEmpty) _bank,
      _next,
    ],
        script: text ? null : guideDrafts['second_opinion'],
        action: GuideAction(
          kind: kind,
          revision: _turn,
          at: world.now,
          ref: person.ref,
          name: _label(person),
          mask: person.mask,
          from: 'Someone you saved in WireBrake.',
          draft: text
              ? guideDrafts[s.sent.isNotEmpty ? 'need_help' : 'second_opinion']!
              : '',
        ));
    if (!text) {
      s = s._with(
        reply: GuideReply(
          cards: s.reply.cards,
          say: s.reply.say,
          choices: s.reply.choices,
          script: 'I’d like a second opinion before I do anything else. Do you '
              'have a few minutes?',
          action: s.reply.action,
        ),
      );
    }
  }

  static const _alike = [
    {'mom', 'mother', 'mum'},
    {'dad', 'father'},
    {'wife', 'husband', 'spouse', 'partner'},
    {'neighbor', 'neighbour'},
    {'kid', 'kids', 'child', 'children', 'daughter', 'son'},
  ];

  bool _same(String saved, String said) =>
      saved == said ||
      saved.split(RegExp(r'\W+')).contains(said) ||
      _alike.any((set) =>
          set.contains(saved) &&
          set.contains(said) &&
          // "My son" never means the daughter.
          !(const {'son', 'daughter'}.contains(said)) &&
          !(const {'wife', 'husband'}.contains(said) &&
              const {'wife', 'husband'}.contains(saved)));

  void changed(CaseFile c) {
    s = s._with(
      facts: c,
      paid: c.payments.isEmpty ? null : true,
      clearHeld: true,
      active: c.payments.lastOrNull?.id,
    );
    _advance();
  }

  // ---- what the phone reported

  void did(GuideOutcome outcome) {
    final a = before.action;
    if (a == null) return;
    // Whatever happened, this action is used up.
    switch (outcome) {
      case GuideOutcome.cancelled:
        return _say(['cancelled'], const [_next, _person, _tellerCard]);
      case GuideOutcome.failed:
        return a.kind == GuideActionKind.save
            ? _say(['save_failed'], const [_next])
            : _say(['open_failed'], const [_next, _person, _tellerCard],
                script:
                    before.reply.script ?? (a.draft.isEmpty ? null : a.draft));
      case GuideOutcome.off:
        return _say([
          'remind_off'
        ], const [
          GuideChoice('Save this as a case', Tap.save),
          _next,
        ]);
      case GuideOutcome.done:
        if (a.kind == GuideActionKind.save) {
          s = s._with(fromCase: true);
          return _say(['saved'], const [_next]);
        }
        s = s._with(reminder: true);
        return _say([
          'remind_on'
        ], [
          if (!s.fromCase && !facts.isEmpty)
            const GuideChoice('Save this as a case', Tap.save),
          const GuideChoice('Cancel the reminder', Tap.cancelReminder),
          _next,
        ]);
      case GuideOutcome.opened:
        break;
    }
    if (a.kind == GuideActionKind.line) {
      return _say([
        'crisis_stay'
      ], const [
        _person,
        _next,
      ]);
    }
    final kind = switch (a.kind) {
      GuideActionKind.callPerson ||
      GuideActionKind.textPerson =>
        ContactKind.trustedPerson,
      GuideActionKind.keypad when a.provider => ContactKind.provider,
      _ => ContactKind.bank,
    };
    final id = _id('contact');
    // Opened is all that is known. Not called, not sent.
    if (a.kind != GuideActionKind.textPerson) {
      facts = facts.putContact(ContactAttempt(
        id: id,
        kind: kind,
        at: world.now,
        outcome: ContactOutcome.opened,
      ));
    }
    s = s._with(lastContact: kind, lastContactId: id);
    if (a.kind == GuideActionKind.textPerson) {
      return _say([
        'text_opened',
        if (s.sent.isNotEmpty) 'dont_wait'
      ], [
        if (s.sent.isNotEmpty) _bank,
        const GuideChoice('They answered', Tap.reached),
        const GuideChoice('No answer yet', Tap.noAnswer),
        _next,
      ]);
    }
    _say([
      'outcome'
    ], const [
      GuideChoice('I reached someone', Tap.reached),
      GuideChoice('I couldn’t get through', Tap.noAnswer),
      GuideChoice('I didn’t call', Tap.notCalled),
    ], ask: Asked.outcome, script: before.reply.script);
  }

  void _outcome(ContactOutcome outcome) {
    final kind = s.lastContact ?? ContactKind.bank;
    final id = s.lastContactId;
    if (id != null) {
      final old = facts.contacts.where((c) => c.id == id).firstOrNull;
      facts = facts.putContact(
        (old ??
                ContactAttempt(
                    id: id, kind: kind, at: world.now, outcome: outcome))
            .withOutcome(outcome),
      );
    }
    final bank = kind != ContactKind.trustedPerson;
    switch (outcome) {
      case ContactOutcome.reached:
        return bank
            ? _say([
                'reached_bank'
              ], const [
                GuideChoice('Write it down', Tap.open, '/after-report'),
                _person,
                _next,
              ])
            : _say([
                'reached_person'
              ], [
                if (s.sent.isNotEmpty) _bank,
                _next,
              ]);
      case ContactOutcome.noAnswer:
        return bank
            ? _say(['no_answer_bank'], const [_person, _tellerCard, _bank])
            : _say(['no_answer_person'], const [_bank, _person, _tellerCard]);
      default:
        return _say(['not_called'], const [_bank, _person, _next]);
    }
  }

  // ---- tools

  void _remind() {
    final at = DateTime(world.now.year, world.now.month, world.now.day + 1, 10);
    _say([
      if (s.sent.isNotEmpty) 'remind_paid',
      'remind'
    ], [
      if (s.sent.isNotEmpty) _bank,
      _next,
    ],
        action: GuideAction(
          kind: GuideActionKind.remind,
          revision: _turn,
          at: world.now,
          name: 'Reminder tomorrow at 10 AM',
          when: at,
        ));
  }

  void _save() {
    if (facts.isEmpty) return _say(['nothing_to_save'], const [_next]);
    if (s.fromCase) return _say(['saved'], const [_next]);
    _say(['save'], const [_next],
        extra: moneyStatement(facts),
        action: GuideAction(
          kind: GuideActionKind.save,
          revision: _turn,
          at: world.now,
          name: 'Save as a case',
        ));
  }

  // ---- danger

  void _crisis() => _say([
        'crisis',
        'crisis_more'
      ], const [
        _person,
      ],
          action: GuideAction(
            kind: GuideActionKind.line,
            revision: _turn,
            at: world.now,
            name: '988 Lifeline',
            number: '988',
          ));

  void _emergency() => _say([
        'emergency'
      ], const [
        _person,
        _next,
      ],
          action: GuideAction(
            kind: GuideActionKind.line,
            revision: _turn,
            at: world.now,
            name: '911',
            number: '911',
          ));
}

/// What was new in the last message.
class _New {
  bool money = false;
  bool shared = false;
  bool concern = false;
  bool namedMethod = false;
  bool get any => money || shared || concern || namedMethod;
}

extension on GuideState {
  GuideState _cut(int depth) => GuideState(
        facts: facts,
        reply: reply,
        revision: revision,
        asked: asked,
        paid: paid,
        active: active,
        stories: stories,
        routine: routine,
        screenSafe: screenSafe,
        screenTold: screenTold,
        pressed: pressed,
        wire: wire,
        card: card,
        cash: cash,
        namedMethod: namedMethod,
        toldMethod: toldMethod,
        held: held,
        lastContact: lastContact,
        lastContactId: lastContactId,
        misses: misses,
        previous: depth <= 1 ? null : previous?._cut(depth - 1),
        fromCase: fromCase,
        reminder: reminder,
      );
}

GuideReply _addFirst(GuideReply r, String line) => GuideReply(
      cards: r.cards,
      say: [line, ...r.say],
      choices: r.choices,
      script: r.script,
      source: r.source,
      why: r.why,
      action: r.action,
    );

String _by(RecoveryMethod m) => switch (m) {
      RecoveryMethod.bankTransfer => 'bank transfer',
      RecoveryMethod.zelle => 'Zelle',
      RecoveryMethod.paymentApp => 'payment app',
      RecoveryMethod.moneyTransfer => 'money transfer',
      RecoveryMethod.creditCard => 'credit card',
      RecoveryMethod.debitCard => 'debit card',
      RecoveryMethod.giftCard => 'gift card',
      RecoveryMethod.crypto => 'crypto',
      RecoveryMethod.cryptoAtm => 'crypto machine',
      RecoveryMethod.mailedCash => 'cash in the mail',
      RecoveryMethod.shippedCash => 'cash by FedEx or UPS',
      RecoveryMethod.handedCash => 'cash',
      RecoveryMethod.check => 'check',
      RecoveryMethod.unsure => 'a way you’re not sure of',
    };

/// Words to say on a call, from the facts the user gave and nothing else.
/// Someone who made the payment is never told to say they didn't.
String guideScript(CaseFile c, CaseEntry? e) {
  final troubled = c.reason != null ||
      c.pressures.isNotEmpty ||
      c.shared.isNotEmpty ||
      c.openRequests.isNotEmpty;
  final secure = c.shared.isEmpty
      ? ''
      : ' I also shared ${_sharedWords(c.shared)}. Can you secure my account?';
  if (e == null) {
    if (c.shared.isNotEmpty) {
      return 'I shared ${_sharedWords(c.shared)} with someone I don’t trust. '
          'Can you secure my account and check it for changes?';
    }
    if (c.reason == DemandReason.withdraw) {
      return 'Someone wants me to pay before I can take my money out. Can I '
          'check this with your fraud team?';
    }
    return 'Someone asked me to move money. Can I check this with your fraud '
        'team before I do anything?';
  }
  final route = recoveryRoute(e.method ?? RecoveryMethod.unsure);
  final amount = e.minor == null
      ? ''
      : ' It was ${e.approximate ? 'about ' : ''}'
          '${formatMoney(e.minor!, e.currency)}'
          '${e.at == null ? '' : ', on ${_monthDay(e.at!)}'}.';
  final when =
      e.minor == null && e.at != null ? ' It was on ${_monthDay(e.at!)}.' : '';
  if (c.whoPaid == WhoPaid.notMe) {
    return 'There is a payment I didn’t make.$amount$when Can you check it, '
        'and tell me how to report it?$secure';
  }
  return 'I sent ${route.sent}'
      '${troubled ? ' because someone misled me' : ', and I’m worried about it'}'
      '.$amount$when ${route.ask}$secure What should I do next?';
}

String _sharedWords(Set<SharedThing> shared) {
  final words = [
    for (final t in shared)
      switch (t) {
        SharedThing.code => 'a code',
        SharedThing.password => 'a password',
        SharedThing.screen => 'control of my device',
        SharedThing.cardNumber => 'a card or account number',
        SharedThing.identity => 'my Social Security or ID number',
      },
  ];
  return words.length == 1
      ? words.single
      : '${words.take(words.length - 1).join(', ')} and ${words.last}';
}

const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];

String _monthDay(DateTime at) => '${_months[at.month - 1]} ${at.day}';

/// What the guide has understood, for the user to check.
List<String> guideFacts(GuideState s) => [
      ...moneyStatement(s.facts),
      for (final e in s.sent)
        if (e.method != null)
          '${e.minor == null ? 'A payment' : formatMoney(e.minor!, e.currency)} '
              'went by ${_by(e.method!)}${e.at == null ? '' : ' on ${_monthDay(e.at!)}'}.'
        else if (e.minor == null)
          'A payment went out.',
      if (s.facts.whoPaid == WhoPaid.notMe) 'You didn’t make the payment.',
      if (s.paid == false) 'No money has gone out.',
      if (s.facts.shared.isNotEmpty)
        'You shared ${_sharedWords(s.facts.shared)}.',
    ];
