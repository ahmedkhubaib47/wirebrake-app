/// One record for one situation (v5.0, reports added in v6.0).
///
/// Requests, payments, returns, and disputes are separate facts that the
/// user enters. Nothing here is guessed: an unknown amount stays unknown,
/// a request is never counted as paid, and money in dispute is not money
/// that came back. Amounts are whole minor units (cents) with a currency.
library;

import 'after_report.dart';
import 'recovery_routes.dart';

/// Why they say more money is needed.
enum DemandReason {
  withdraw('To get my money out'),
  protectAccount('To protect my account'),
  detailsChanged('The payment details changed'),
  somethingElse('Something else'),
  unsure('I’m not sure');

  const DemandReason(this.label);
  final String label;
}

/// Pressure the user reports. Any one of these matters more than a score.
enum Pressure {
  secrecy('They told me to keep it secret'),
  coached('They told me what to say to the bank'),
  onTheLine('They want me to stay on the phone'),
  safeAccount('They gave me a “safe” account to use'),
  screenControl('They can see or control my screen');

  const Pressure(this.label);
  final String label;
}

/// Something other than money that was given away.
enum SharedThing {
  code('A code sent to my phone'),
  password('A password'),
  screen('Control of my phone or computer'),
  cardNumber('A card or account number'),
  identity('My Social Security number');

  const SharedThing(this.label);
  final String label;
}

enum EntryKind { request, payment }

T? _byName<T extends Enum>(List<T> values, Object? name) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

Set<T> _names<T extends Enum>(List<T> values, Object? raw) => {
      if (raw is List)
        for (final name in raw)
          if (_byName(values, name) case final v?) v,
    };

DateTime? _date(Object? raw) => raw is String ? DateTime.tryParse(raw) : null;
String? _text(Object? raw) => raw is String ? raw : null;

// ------------------------------------------------------------------- money

const _symbols = {'USD': r'$', 'EUR': '€', 'GBP': '£'};
const _noCents = {'JPY', 'KRW', 'VND', 'CLP'};

int _unit(String currency) => _noCents.contains(currency) ? 1 : 100;

/// $1,150 or $1,150.50. Other currencies show their code: CAD 40.
String formatMoney(int minor, [String currency = 'USD']) {
  final unit = _unit(currency);
  final whole = (minor ~/ unit)
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
  final cents = minor % unit;
  final tail = cents == 0 ? '' : '.${'$cents'.padLeft(2, '0')}';
  final symbol = _symbols[currency];
  return symbol == null ? '$currency $whole$tail' : '$symbol$whole$tail';
}

/// Exact minor units, or null when [text] is not one clear amount. Never
/// rounds: "10.005" is refused.
int? parseMoney(String text, [String currency = 'USD']) {
  final clean = text.trim().replaceAll(RegExp(r'^[$€£]\s*'), '');
  final match = RegExp(r'^(\d{1,3}(?:,\d{3})+|\d{1,9})(?:\.(\d{1,2}))?$')
      .firstMatch(clean);
  if (match == null) return null;
  final whole = int.parse(match[1]!.replaceAll(',', ''));
  final cents = match[2];
  if (_noCents.contains(currency)) return cents == null ? whole : null;
  final minor =
      whole * 100 + (cents == null ? 0 : int.parse(cents.padRight(2, '0')));
  return minor > 0 && minor <= 100000000000 ? minor : null;
}

class MoneyReturn {
  const MoneyReturn({required this.id, required this.minor, required this.at});

  final String id;
  final int minor;
  final DateTime at;

  Map<String, Object?> toJson() =>
      {'id': id, 'minor': minor, 'at': at.toIso8601String()};

  static MoneyReturn? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], minor = json['minor'], at = _date(json['at']);
    return id is String && minor is int && minor > 0 && at != null
        ? MoneyReturn(id: id, minor: minor, at: at)
        : null;
  }
}

/// A request for money, or a payment that was made.
class CaseEntry {
  const CaseEntry({
    required this.id,
    required this.kind,
    this.minor,
    this.currency = 'USD',
    this.approximate = false,
    this.at,
    this.method,
    this.recipientId,
    this.reason,
    this.paidAs,
    this.fromRequest,
    this.disputed = false,
    this.previousTotal = false,
    this.inPreviousTotal = false,
    this.returns = const [],
    this.reference = '',
  });

  final String id;
  final EntryKind kind;

  /// Null means the amount is not known. It is not zero.
  final int? minor;
  final String currency;
  final bool approximate;
  final DateTime? at;
  final RecoveryMethod? method;
  final String? recipientId;
  final DemandReason? reason;

  /// On a request: the payment it became.
  final String? paidAs;

  /// On a payment: the request it answered.
  final String? fromRequest;

  /// The user asked the provider to look into it. Not the same as returned.
  final bool disputed;

  /// One number standing in for earlier payments not listed one by one.
  final bool previousTotal;

  /// Already part of the previous total, so not counted again.
  final bool inPreviousTotal;
  final List<MoneyReturn> returns;

  /// A receipt, transfer, or transaction number, as the user typed it.
  final String reference;

  int get returnedMinor => returns.fold(0, (sum, r) => sum + r.minor);

  CaseEntry copyWith({
    int? minor,
    bool forgetAmount = false,
    String? currency,
    bool? approximate,
    DateTime? at,
    RecoveryMethod? method,
    String? recipientId,
    bool unlink = false,
    DemandReason? reason,
    String? paidAs,
    bool reopen = false,
    bool? disputed,
    bool? inPreviousTotal,
    List<MoneyReturn>? returns,
    String? reference,
  }) =>
      CaseEntry(
        id: id,
        kind: kind,
        minor: forgetAmount ? null : minor ?? this.minor,
        currency: currency ?? this.currency,
        approximate: approximate ?? this.approximate,
        at: at ?? this.at,
        method: method ?? this.method,
        recipientId: unlink ? null : recipientId ?? this.recipientId,
        reason: reason ?? this.reason,
        paidAs: reopen ? null : paidAs ?? this.paidAs,
        fromRequest: fromRequest,
        disputed: disputed ?? this.disputed,
        previousTotal: previousTotal,
        inPreviousTotal: inPreviousTotal ?? this.inPreviousTotal,
        returns: returns ?? this.returns,
        reference: reference ?? this.reference,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind.name,
        'minor': minor,
        'currency': currency,
        'approximate': approximate,
        'at': at?.toIso8601String(),
        'method': method?.name,
        'recipientId': recipientId,
        'reason': reason?.name,
        'paidAs': paidAs,
        'fromRequest': fromRequest,
        'disputed': disputed,
        'previousTotal': previousTotal,
        'inPreviousTotal': inPreviousTotal,
        'returns': [for (final r in returns) r.toJson()],
        if (reference.isNotEmpty) 'reference': reference,
      };

  static CaseEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], kind = _byName(EntryKind.values, json['kind']);
    if (id is! String || kind == null) return null;
    final minor = json['minor'];
    return CaseEntry(
      id: id,
      kind: kind,
      minor: minor is int && minor > 0 ? minor : null,
      currency: _text(json['currency']) ?? 'USD',
      approximate: json['approximate'] == true,
      at: _date(json['at']),
      method: _byName(RecoveryMethod.values, json['method']),
      recipientId: _text(json['recipientId']),
      reason: _byName(DemandReason.values, json['reason']),
      paidAs: _text(json['paidAs']),
      fromRequest: _text(json['fromRequest']),
      disputed: json['disputed'] == true,
      previousTotal: json['previousTotal'] == true,
      inPreviousTotal: json['inPreviousTotal'] == true,
      returns: [
        if (json['returns'] is List)
          for (final r in json['returns'] as List)
            if (MoneyReturn.fromJson(r) case final MoneyReturn ok) ok,
      ],
      reference: _text(json['reference']) ?? '',
    );
  }
}

class CaseRecipient {
  const CaseRecipient({
    required this.id,
    required this.name,
    this.details = '',
  });

  final String id;
  final String name;

  /// The phone, email, website, or account they gave, as the user typed it.
  final String details;

  CaseRecipient withDetails(String value) =>
      CaseRecipient(id: id, name: name, details: value);

  Map<String, Object?> toJson() =>
      {'id': id, 'name': name, if (details.isNotEmpty) 'details': details};

  static CaseRecipient? fromJson(Object? json) =>
      json is Map && json['id'] is String && json['name'] is String
          ? CaseRecipient(
              id: json['id'] as String,
              name: json['name'] as String,
              details: _text(json['details']) ?? '',
            )
          : null;
}

// ---------------------------------------------------------------- contacts

enum ContactKind { bank, provider, trustedPerson, knownContact }

/// What is known about a call or message. Opening the dialer is not a call,
/// and a call is not an answer.
enum ContactOutcome {
  opened('You opened the dialer. WireBrake doesn’t know if you called.'),
  reached('You reached someone.'),
  noAnswer('You couldn’t get through.'),
  notCalled('You haven’t called yet.');

  const ContactOutcome(this.label);
  final String label;
}

class ContactAttempt {
  const ContactAttempt({
    required this.id,
    required this.kind,
    required this.at,
    required this.outcome,
  });

  final String id;
  final ContactKind kind;
  final DateTime at;
  final ContactOutcome outcome;

  ContactAttempt withOutcome(ContactOutcome value) =>
      ContactAttempt(id: id, kind: kind, at: at, outcome: value);

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind.name,
        'at': at.toIso8601String(),
        'outcome': outcome.name,
      };

  static ContactAttempt? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], at = _date(json['at']);
    final kind = _byName(ContactKind.values, json['kind']);
    final outcome = _byName(ContactOutcome.values, json['outcome']);
    return id is String && at != null && kind != null && outcome != null
        ? ContactAttempt(id: id, kind: kind, at: at, outcome: outcome)
        : null;
  }
}

/// What the user found out after waiting. None of these means "go ahead".
enum WaitLearned {
  notReal('I checked, and it was not real'),
  checkedIndependently('I checked with a contact I already had'),
  notChecked('I haven’t checked yet'),
  stillUnsure('I’m still not sure');

  const WaitLearned(this.label);
  final String label;
}

class WaitPlan {
  const WaitPlan({required this.until, this.learned});

  final DateTime until;
  final WaitLearned? learned;

  bool over(DateTime now) => !now.isBefore(until);

  Map<String, Object?> toJson() =>
      {'until': until.toIso8601String(), 'learned': learned?.name};

  static WaitPlan? fromJson(Object? json) {
    if (json is! Map) return null;
    final until = _date(json['until']);
    return until == null
        ? null
        : WaitPlan(
            until: until,
            learned: _byName(WaitLearned.values, json['learned']),
          );
  }
}

// ------------------------------------------------------------------ totals

/// Sums for one currency. Currencies are never added together.
class CaseTotals {
  const CaseTotals({
    required this.currency,
    required this.sent,
    required this.returned,
    required this.disputed,
    required this.requested,
    required this.unknownPayments,
    required this.unknownRequests,
    required this.approximate,
  });

  final String currency;
  final int sent;
  final int returned;

  /// Part of [sent] the user has disputed. Still outstanding.
  final int disputed;

  /// Asked for and not paid.
  final int requested;
  final int unknownPayments;
  final int unknownRequests;
  final bool approximate;

  int get outstanding => sent - returned;

  /// What the total sent would become. Null when that means nothing.
  int? get ifPaid => sent > 0 && requested > 0 ? sent + requested : null;
}

// -------------------------------------------------------------------- case

class CaseFile {
  const CaseFile({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.title = '',
    this.reason,
    this.pressures = const {},
    this.shared = const {},
    this.methods = const {},
    this.entries = const [],
    this.recipients = const [],
    this.contacts = const [],
    this.doneSteps = const {},
    this.paidAt,
    this.wait,
    this.followUp = '',
    this.followUpDone = false,
    this.notes = '',
    this.messages = const [],
    this.reports = const [],
    this.whoPaid,
  });

  static const schema = 6;

  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Chosen by the user. Never filled in from a message.
  final String title;
  final DemandReason? reason;
  final Set<Pressure> pressures;
  final Set<SharedThing> shared;

  /// How money went, including "more than one way".
  final Set<RecoveryMethod> methods;
  final List<CaseEntry> entries;
  final List<CaseRecipient> recipients;
  final List<ContactAttempt> contacts;
  final Set<String> doneSteps;

  /// When the latest payment was made, if the user said.
  final DateTime? paidAt;
  final WaitPlan? wait;
  final String followUp;
  final bool followUpDone;
  final String notes;

  /// Saved messages, as [CaseMessage] JSON (see case.dart).
  final List<Map<String, Object?>> messages;

  /// Who was told, and what they answered (v6).
  final List<CaseReport> reports;

  /// Whether the user made the payment. Null when not asked yet.
  final WhoPaid? whoPaid;

  Iterable<CaseEntry> get payments =>
      entries.where((e) => e.kind == EntryKind.payment);

  /// Asked for and not paid, newest last.
  Iterable<CaseEntry> get openRequests =>
      entries.where((e) => e.kind == EntryKind.request && e.paidAs == null);

  bool get paid => payments.isNotEmpty || methods.isNotEmpty;
  bool get isEmpty =>
      reason == null &&
      pressures.isEmpty &&
      shared.isEmpty &&
      methods.isEmpty &&
      entries.isEmpty &&
      contacts.isEmpty &&
      wait == null &&
      followUp.isEmpty &&
      notes.isEmpty &&
      messages.isEmpty &&
      reports.isEmpty;

  CaseEntry? entry(String id) => _find(entries, (e) => e.id == id);

  CaseFile copyWith({
    DateTime? updatedAt,
    String? title,
    DemandReason? reason,
    Set<Pressure>? pressures,
    Set<SharedThing>? shared,
    Set<RecoveryMethod>? methods,
    List<CaseEntry>? entries,
    List<CaseRecipient>? recipients,
    List<ContactAttempt>? contacts,
    Set<String>? doneSteps,
    DateTime? paidAt,
    WaitPlan? wait,
    bool endWait = false,
    String? followUp,
    bool? followUpDone,
    String? notes,
    List<Map<String, Object?>>? messages,
    List<CaseReport>? reports,
    WhoPaid? whoPaid,
  }) =>
      CaseFile(
        id: id,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        title: title ?? this.title,
        reason: reason ?? this.reason,
        pressures: pressures ?? this.pressures,
        shared: shared ?? this.shared,
        methods: methods ?? this.methods,
        entries: entries ?? this.entries,
        recipients: recipients ?? this.recipients,
        contacts: contacts ?? this.contacts,
        doneSteps: doneSteps ?? this.doneSteps,
        paidAt: paidAt ?? this.paidAt,
        wait: endWait ? null : wait ?? this.wait,
        followUp: followUp ?? this.followUp,
        followUpDone: followUpDone ?? this.followUpDone,
        notes: notes ?? this.notes,
        messages: messages ?? this.messages,
        reports: reports ?? this.reports,
        whoPaid: whoPaid ?? this.whoPaid,
      );

  // ---- entries. Every change is by id, so doing it twice changes nothing.

  /// Adds [e], or replaces the entry with the same id.
  CaseFile put(CaseEntry e) {
    final known = entries.any((old) => old.id == e.id);
    return copyWith(entries: [
      for (final old in entries) old.id == e.id ? e : old,
      if (!known) e,
    ]);
  }

  /// The user says a request was paid. A request becomes one payment, once.
  CaseFile payRequest(String requestId,
      {DateTime? at, RecoveryMethod? method}) {
    final request = entry(requestId);
    if (request == null ||
        request.kind != EntryKind.request ||
        request.paidAs != null) {
      return this;
    }
    final paymentId = 'paid-$requestId';
    return put(request.copyWith(paidAs: paymentId)).put(CaseEntry(
      id: paymentId,
      kind: EntryKind.payment,
      minor: request.minor,
      currency: request.currency,
      approximate: request.approximate,
      at: at,
      method: method ?? request.method,
      recipientId: request.recipientId,
      reason: request.reason,
      fromRequest: requestId,
    ));
  }

  /// Removes an entry. Removing a payment reopens the request it answered.
  CaseFile remove(String entryId) {
    final gone = entry(entryId);
    if (gone == null) return this;
    return copyWith(entries: [
      for (final e in entries)
        if (e.id != entryId && e.id != gone.paidAs)
          if (e.id == gone.fromRequest) e.copyWith(reopen: true) else e,
    ]);
  }

  /// Records money that came back on [paymentId]. Refused (unchanged) when
  /// it would be more than was sent, or the amount sent is not known.
  CaseFile addReturn(String paymentId, MoneyReturn back) {
    final payment = entry(paymentId);
    if (payment == null ||
        payment.kind != EntryKind.payment ||
        back.minor <= 0 ||
        payment.returns.any((r) => r.id == back.id) ||
        payment.minor == null ||
        payment.returnedMinor + back.minor > payment.minor!) {
      return this;
    }
    return put(payment.copyWith(returns: [...payment.returns, back]));
  }

  /// Uses the list instead of the previous total, so nothing counts twice.
  CaseFile itemizePreviousTotal(String currency) => copyWith(entries: [
        for (final e in entries)
          if (!(e.previousTotal && e.currency == currency))
            e.inPreviousTotal && e.currency == currency
                ? e.copyWith(inPreviousTotal: false)
                : e,
      ]);

  // ---- recipients

  CaseFile addRecipient(CaseRecipient r) =>
      recipients.any((old) => old.id == r.id)
          ? this
          : copyWith(recipients: [...recipients, r]);

  /// Two recipients with the same name stay two recipients.
  CaseFile unlinkRecipient(String recipientId) => copyWith(
        recipients: [
          for (final r in recipients)
            if (r.id != recipientId) r,
        ],
        entries: [
          for (final e in entries)
            e.recipientId == recipientId ? e.copyWith(unlink: true) : e,
        ],
      );

  /// Adds [r], or replaces the recipient with the same id.
  CaseFile putRecipient(CaseRecipient r) => copyWith(recipients: [
        for (final old in recipients) old.id == r.id ? r : old,
        if (!recipients.any((old) => old.id == r.id)) r,
      ]);

  // ---- reports

  CaseReport? report(String id) => _find(reports, (r) => r.id == id);

  /// Adds [r], or replaces the report with the same id.
  CaseFile putReport(CaseReport r) => copyWith(reports: [
        for (final old in reports) old.id == r.id ? r : old,
        if (!reports.any((old) => old.id == r.id)) r,
      ]);

  CaseFile removeReport(String id) => copyWith(reports: [
        for (final r in reports)
          if (r.id != id) r,
      ]);

  // ---- contacts

  CaseFile putContact(ContactAttempt c) {
    final known = contacts.any((old) => old.id == c.id);
    return copyWith(contacts: [
      for (final old in contacts) old.id == c.id ? c : old,
      if (!known) c,
    ]);
  }

  /// The latest attempt whose result the user has not told us.
  ContactAttempt? get awaitingAnswer {
    final last = contacts.isEmpty ? null : contacts.last;
    return last?.outcome == ContactOutcome.opened ? last : null;
  }

  // ---- totals

  /// One result per currency used, in the order first used.
  List<CaseTotals> get totals {
    final currencies = <String>{for (final e in entries) e.currency};
    return [
      for (final currency in currencies) _total(currency),
    ];
  }

  CaseTotals _total(String currency) {
    final here = entries.where((e) => e.currency == currency);
    final hasTotal = here.any((e) => e.previousTotal);
    final counted = payments.where(
        (e) => e.currency == currency && !(hasTotal && e.inPreviousTotal));
    final open = openRequests.where((e) => e.currency == currency);
    var sent = 0, returned = 0, disputed = 0, requested = 0;
    for (final e in counted) {
      sent += e.minor ?? 0;
      returned += e.returnedMinor;
      if (e.disputed) disputed += (e.minor ?? 0) - e.returnedMinor;
    }
    for (final e in open) {
      requested += e.minor ?? 0;
    }
    return CaseTotals(
      currency: currency,
      sent: sent,
      returned: returned,
      disputed: disputed,
      requested: requested,
      unknownPayments: counted.where((e) => e.minor == null).length,
      unknownRequests: open.where((e) => e.minor == null).length,
      approximate: counted.any((e) => e.approximate),
    );
  }

  // ---- storage

  Map<String, Object?> toJson() => {
        'schema': schema,
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'title': title,
        'reason': reason?.name,
        'pressures': [for (final p in pressures) p.name],
        'shared': [for (final s in shared) s.name],
        'methods': [for (final m in methods) m.name],
        'entries': [for (final e in entries) e.toJson()],
        'recipients': [for (final r in recipients) r.toJson()],
        'contacts': [for (final c in contacts) c.toJson()],
        'doneSteps': doneSteps.toList(),
        'paidAt': paidAt?.toIso8601String(),
        'wait': wait?.toJson(),
        'followUp': followUp,
        'followUpDone': followUpDone,
        'notes': notes,
        'messages': messages,
        'reports': [for (final r in reports) r.toJson()],
        'whoPaid': whoPaid?.name,
      };

  static CaseFile? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final created = _date(json['createdAt']);
    if (created == null) return null;
    List<T> list<T extends Object>(String key, T? Function(Object?) read) => [
          if (json[key] is List)
            for (final item in json[key] as List)
              if (read(item) case final T ok) ok,
        ];
    return CaseFile(
      id: json['id'] as String,
      createdAt: created,
      updatedAt: _date(json['updatedAt']) ?? created,
      title: _text(json['title']) ?? '',
      reason: _byName(DemandReason.values, json['reason']),
      pressures: _names(Pressure.values, json['pressures']),
      shared: _names(SharedThing.values, json['shared']),
      methods: _names(RecoveryMethod.values, json['methods']),
      entries: list('entries', CaseEntry.fromJson),
      recipients: list('recipients', CaseRecipient.fromJson),
      contacts: list('contacts', ContactAttempt.fromJson),
      doneSteps: {...list('doneSteps', _text)},
      paidAt: _date(json['paidAt']),
      wait: WaitPlan.fromJson(json['wait']),
      followUp: _text(json['followUp']) ?? '',
      followUpDone: json['followUpDone'] == true,
      notes: _text(json['notes']) ?? '',
      messages: list(
          'messages', (m) => m is Map ? Map<String, Object?>.from(m) : null),
      reports: list('reports', CaseReport.fromJson),
      whoPaid: _byName(WhoPaid.values, json['whoPaid']),
    );
  }

  /// Reads a "Money I have sent" list from WireBrake 3.1 and 4.0.
  static CaseFile? fromMoneyTrack(Object? json, DateTime now) {
    if (json is! Map || json['id'] is! String || json['name'] is! String) {
      return null;
    }
    final id = json['id'] as String;
    final payments = <CaseEntry>[];
    if (json['payments'] is List) {
      for (final (i, p) in (json['payments'] as List).indexed) {
        if (p is! Map) continue;
        final amount = p['amount'];
        if (amount is! num || !amount.isFinite || amount <= 0) continue;
        payments.add(CaseEntry(
          id: '$id-$i',
          kind: EntryKind.payment,
          minor: (amount * 100).round(),
          at: _date(p['at']),
          recipientId: '$id-to',
        ));
      }
    }
    return CaseFile(
      id: 'money-$id',
      createdAt: payments.isEmpty ? now : payments.first.at ?? now,
      updatedAt: now,
      title: json['name'] as String,
      reason: json['feeToWithdraw'] == true ? DemandReason.withdraw : null,
      entries: payments,
      recipients: [
        CaseRecipient(id: '$id-to', name: json['name'] as String),
      ],
    );
  }
}

T? _find<T>(Iterable<T> items, bool Function(T) test) {
  for (final item in items) {
    if (test(item)) return item;
  }
  return null;
}
