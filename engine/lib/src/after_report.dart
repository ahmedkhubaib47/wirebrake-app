/// The weeks after the first report (v6).
///
/// Who was told, what they answered, what to ask next, and when. The app
/// never says money will come back and never states a legal deadline: it
/// gives the question to ask and lets the user write down the answer.
library;

import 'recovery_routes.dart';

enum ReportTo {
  bank('My bank or credit union'),
  card('The card company'),
  provider('The payment app or money transfer company'),
  police('Local police'),
  ftc('The FTC', 'https://reportfraud.ftc.gov'),
  fbi('The FBI', 'https://www.ic3.gov'),
  cfpb('The CFPB', 'https://www.consumerfinance.gov/complaint/'),
  other('Someone else');

  const ReportTo(this.label, [this.site]);
  final String label;

  /// The agency's own page. Only for agencies.
  final String? site;

  /// They can look at the payment itself.
  bool get canReturnMoney => this == bank || this == card || this == provider;
}

enum ReportAnswer {
  waiting('No answer yet'),
  needsMore('They want more from me'),
  saidNo('They said no'),
  partly('Some money came back'),
  allBack('All of it came back'),
  noted('They only took the report');

  const ReportAnswer(this.label);
  final String label;
}

DateTime? _date(Object? raw) => raw is String ? DateTime.tryParse(raw) : null;
String _text(Object? raw) => raw is String ? raw : '';
T? _byName<T extends Enum>(List<T> values, Object? name) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

/// One answer, or one call, on a day.
class ReportUpdate {
  const ReportUpdate({
    required this.id,
    required this.at,
    required this.answer,
    this.note = '',
  });

  final String id;
  final DateTime at;
  final ReportAnswer answer;
  final String note;

  Map<String, Object?> toJson() => {
        'id': id,
        'at': at.toIso8601String(),
        'answer': answer.name,
        'note': note,
      };

  static ReportUpdate? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], at = _date(json['at']);
    final answer = _byName(ReportAnswer.values, json['answer']);
    return id is String && at != null && answer != null
        ? ReportUpdate(
            id: id, at: at, answer: answer, note: _text(json['note']))
        : null;
  }
}

class CaseReport {
  const CaseReport({
    required this.id,
    required this.to,
    required this.at,
    this.name = '',
    this.reference = '',
    this.updates = const [],
    this.followUpOn,
  });

  final String id;
  final ReportTo to;

  /// The day they were told.
  final DateTime at;

  /// The bank's name, or who the user spoke with.
  final String name;
  final String reference;

  /// Oldest first.
  final List<ReportUpdate> updates;
  final DateTime? followUpOn;

  ReportAnswer get answer =>
      updates.isEmpty ? ReportAnswer.waiting : updates.last.answer;

  bool get finished =>
      answer == ReportAnswer.allBack || answer == ReportAnswer.noted;

  String get whoText => name.isEmpty ? to.label : name;

  CaseReport copyWith({
    DateTime? at,
    String? name,
    String? reference,
    List<ReportUpdate>? updates,
    DateTime? followUpOn,
    bool noFollowUp = false,
  }) =>
      CaseReport(
        id: id,
        to: to,
        at: at ?? this.at,
        name: name ?? this.name,
        reference: reference ?? this.reference,
        updates: updates ?? this.updates,
        followUpOn: noFollowUp ? null : followUpOn ?? this.followUpOn,
      );

  /// Adds an answer. A finished report has nothing left to chase.
  CaseReport heard(ReportUpdate u) {
    if (updates.any((old) => old.id == u.id)) return this;
    final next = copyWith(
      updates: [...updates, u]..sort((a, b) => a.at.compareTo(b.at)),
    );
    return next.finished ? next.copyWith(noFollowUp: true) : next;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'to': to.name,
        'at': at.toIso8601String(),
        'name': name,
        'reference': reference,
        'updates': [for (final u in updates) u.toJson()],
        'followUpOn': followUpOn?.toIso8601String(),
      };

  static CaseReport? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], at = _date(json['at']);
    final to = _byName(ReportTo.values, json['to']);
    if (id is! String || at == null || to == null) return null;
    return CaseReport(
      id: id,
      to: to,
      at: at,
      name: _text(json['name']),
      reference: _text(json['reference']),
      updates: [
        if (json['updates'] is List)
          for (final u in json['updates'] as List)
            if (ReportUpdate.fromJson(u) case final ReportUpdate ok) ok,
      ],
      followUpOn: _date(json['followUpOn']),
    );
  }
}

/// The report whose follow-up day has come, the longest overdue first.
CaseReport? dueReport(List<CaseReport> reports, DateTime now) {
  CaseReport? due;
  for (final r in reports) {
    final day = r.followUpOn;
    if (day == null || r.finished || day.isAfter(now)) continue;
    if (due == null || day.isBefore(due.followUpOn!)) due = r;
  }
  return due;
}

/// Places worth telling that are not in [reports] yet. Order matters: the
/// ones that can act on the payment come first.
List<ReportTo> stillToTell(
  List<CaseReport> reports,
  Set<RecoveryMethod> methods,
) {
  final told = {for (final r in reports) r.to};
  final routes = methods.map(recoveryRoute);
  return [
    if (methods.isEmpty || routes.any((r) => r.bank)) ReportTo.bank,
    if (methods.any((m) => const {
          RecoveryMethod.paymentApp,
          RecoveryMethod.moneyTransfer,
          RecoveryMethod.giftCard,
          RecoveryMethod.crypto,
          RecoveryMethod.cryptoAtm,
          RecoveryMethod.shippedCash,
        }.contains(m)))
      ReportTo.provider,
    ReportTo.ftc,
    ReportTo.fbi,
    if (methods.contains(RecoveryMethod.handedCash)) ReportTo.police,
  ].where((t) => !told.contains(t)).toList();
}

class ReportAdvice {
  const ReportAdvice({
    required this.headline,
    required this.ask,
    this.note,
    this.source,
    this.thenTell,
  });

  final String headline;

  /// Words to say or write.
  final List<String> ask;
  final String? note;
  final GuidanceSource? source;

  /// Another place that can help, when this one said no.
  final ReportTo? thenTell;
}

/// What to do with the latest answer. [shared] is true when a code,
/// password, or screen was given away.
ReportAdvice adviseOnReport(
  CaseReport report, {
  WhoPaid? who,
  bool shared = false,
  bool toldCfpb = false,
}) {
  final money = report.to.canReturnMoney;
  switch (report.answer) {
    case ReportAnswer.waiting:
      return ReportAdvice(
        headline: 'Ask when you’ll hear back.',
        ask: [
          if (report.reference.isEmpty) 'What is my reference number?',
          'When will I hear from you, and how?',
          'Do you need anything else from me?',
        ],
        note: 'Write the day down here, so you know when to call again.',
      );
    case ReportAnswer.needsMore:
      return const ReportAdvice(
        headline: 'Send it, and keep a copy.',
        ask: [
          'Exactly what do you need, and where do I send it?',
          'Will this change when I get an answer?',
        ],
        note: 'Use contact details you already had. A message asking for '
            '“documents” can also be fake.',
      );
    case ReportAnswer.saidNo:
      if (!money) {
        return const ReportAdvice(
          headline: 'Ask what else you can do.',
          ask: [
            'What was the reason?',
            'Can I have the report number in writing?',
            'Who else should I tell?',
          ],
        );
      }
      final notMe = who == WhoPaid.notMe;
      return ReportAdvice(
        headline: 'You can ask them to look again.',
        ask: [
          'What was the reason? Please send it to me in writing.',
          'What did you look at to decide?',
          'How do I ask for another review, and is there a last day to ask?',
          if (notMe && shared)
            'I was tricked into sharing my information, and someone else '
                'made the payment. Did you treat it as unauthorized?'
          else if (notMe)
            'I didn’t make this payment. Did you treat it as unauthorized?'
          else
            'I made the payment because someone lied to me. Do you have a '
                'separate process for scams?',
        ],
        note: notMe && shared
            ? 'The CFPB says a payment someone else makes, using information '
                'you were tricked into sharing, counts as unauthorized.'
            : 'Say plainly who made the payment. The rules can be different, '
                'and a story that changes can hurt your case.',
        source: notMe && shared ? cfpbUnauthorized : null,
        thenTell: toldCfpb ? null : ReportTo.cfpb,
      );
    case ReportAnswer.partly:
      return const ReportAdvice(
        headline: 'Ask about the rest.',
        ask: [
          'Is this final, or could it be taken back?',
          'What happens with the rest?',
        ],
        note: 'Some banks return money while they are still checking.',
      );
    case ReportAnswer.allBack:
      return const ReportAdvice(
        headline: 'Check that it’s final.',
        ask: ['Is this final, or could it be taken back?'],
        note: 'Look at your own account to see that the money is there.',
      );
    case ReportAnswer.noted:
      return const ReportAdvice(
        headline: 'Keep the report number.',
        ask: [],
        note: 'They may not contact you again. Anyone who calls about your '
            'report and asks for a fee is trying a second scam.',
      );
  }
}

/// What to know before sending a complaint to the CFPB.
const cfpbNote =
    'The CFPB sends your complaint to the company and asks it to respond. You '
    'usually can’t send a second one about the same problem, so gather your '
    'dates, amounts and letters first.';
