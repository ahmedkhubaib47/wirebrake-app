/// Money-out tracker (v3.1): what has gone to one person or platform.
///
/// The biggest losses happen in many payments over months, so no single
/// payment looks alarming. This adds them up and looks at the pattern.
/// Everything comes from what the user typed in.
library;

import 'models.dart';

class MoneyPayment {
  const MoneyPayment({required this.at, required this.amount});

  final DateTime at;
  final double amount;

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(),
        'amount': amount,
      };

  static MoneyPayment? fromJson(Object? json) {
    if (json is! Map) return null;
    final at = DateTime.tryParse('${json['at']}');
    final amount = json['amount'];
    if (at == null || amount is! num || !amount.isFinite || amount <= 0) {
      return null;
    }
    return MoneyPayment(at: at, amount: amount.toDouble());
  }
}

class MoneyTrack {
  const MoneyTrack({
    required this.id,
    required this.name,
    this.isPlatform = true,
    this.payments = const [],
    this.metInPerson,
    this.gotMoneyBack,
    this.feeToWithdraw,
  });

  final String id;

  /// The person's or platform's name, as the user knows it.
  final String name;

  /// A trading, crypto, betting, or job site; otherwise a person.
  final bool isPlatform;
  final List<MoneyPayment> payments;

  /// Null means not answered.
  final bool? metInPerson;

  /// Money came back into the user's own bank account.
  final bool? gotMoneyBack;
  final bool? feeToWithdraw;

  double get total => payments.fold(0, (sum, p) => sum + p.amount);

  MoneyTrack copyWith({
    List<MoneyPayment>? payments,
    bool? metInPerson,
    bool? gotMoneyBack,
    bool? feeToWithdraw,
  }) =>
      MoneyTrack(
        id: id,
        name: name,
        isPlatform: isPlatform,
        payments: payments ?? this.payments,
        metInPerson: metInPerson ?? this.metInPerson,
        gotMoneyBack: gotMoneyBack ?? this.gotMoneyBack,
        feeToWithdraw: feeToWithdraw ?? this.feeToWithdraw,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isPlatform': isPlatform,
        'payments': [for (final p in payments) p.toJson()],
        'metInPerson': metInPerson,
        'gotMoneyBack': gotMoneyBack,
        'feeToWithdraw': feeToWithdraw,
      };

  static MoneyTrack? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String || json['name'] is! String) {
      return null;
    }
    bool? flag(String key) => json[key] is bool ? json[key] as bool : null;
    return MoneyTrack(
      id: json['id'] as String,
      name: json['name'] as String,
      isPlatform: flag('isPlatform') ?? true,
      payments: [
        if (json['payments'] is List)
          for (final p in json['payments'] as List)
            if (MoneyPayment.fromJson(p) case final payment?) payment,
      ],
      metInPerson: flag('metInPerson'),
      gotMoneyBack: flag('gotMoneyBack'),
      feeToWithdraw: flag('feeToWithdraw'),
    );
  }
}

class MoneyTrackAdvice {
  const MoneyTrackAdvice({
    required this.level,
    required this.headline,
    required this.reasons,
    required this.nextStep,
  });

  final RiskLevel level;
  final String headline;
  final List<String> reasons;
  final String nextStep;
}

/// Reads one track. Never says the money is safe.
MoneyTrackAdvice adviseOnMoney(MoneyTrack track) {
  final reasons = <String>[];
  var stop = false;
  var caution = false;
  final sorted = [...track.payments]..sort((a, b) => a.at.compareTo(b.at));
  final amounts = [for (final p in sorted) p.amount];

  if (track.feeToWithdraw == true) {
    stop = true;
    reasons.add('They want a payment before you can take money out. Real '
        'companies take fees from your balance.');
  }
  if (track.gotMoneyBack == false && track.total > 0) {
    if (track.isPlatform) {
      stop = stop || track.total >= 1000 || amounts.length >= 3;
      caution = true;
      reasons.add('You have put money in and none has come back to your '
          'bank. The balance on the screen is only a number.');
    } else if (track.total >= 200) {
      caution = true;
      reasons.add('You have sent money and none has come back.');
    }
  }
  if (track.metInPerson == false && track.total > 0) {
    caution = true;
    stop = stop || !track.isPlatform && track.total >= 1000;
    reasons.add(track.isPlatform
        ? 'You have not met the person who told you about it.'
        : 'You have not met this person face to face.');
  }
  if (amounts.length >= 3 && amounts.last >= amounts.first * 2) {
    caution = true;
    reasons.add('The payments are getting bigger. Scams often start small '
        'and grow.');
  }
  if (amounts.length >= 3 &&
      sorted.last.at.difference(sorted[sorted.length - 3].at).inDays <= 14) {
    caution = true;
    reasons.add('Three payments in two weeks is a fast pace.');
  }
  if (track.gotMoneyBack == true && track.isPlatform) {
    reasons.add('Getting a small amount back does not prove it is real. '
        'Fake sites allow that so you put in more.');
  }

  if (stop) {
    return MoneyTrackAdvice(
      level: RiskLevel.danger,
      headline: 'Stop sending money',
      reasons: reasons,
      nextStep: 'Do not send more, even to get the rest back. Save '
          'screenshots, call your bank, and open "I already paid".',
    );
  }
  if (caution) {
    return MoneyTrackAdvice(
      level: RiskLevel.suspicious,
      headline: 'Pause before the next payment',
      reasons: reasons,
      nextStep: track.isPlatform
          ? 'Before you add more, try to take out most of what is there. '
              'Wait until it is in your own bank account.'
          : 'Before you send more, talk it over with someone who does not '
              'know this person.',
    );
  }
  return MoneyTrackAdvice(
    level: RiskLevel.low,
    headline: track.payments.isEmpty
        ? 'Add what you have paid'
        : 'Keep adding each payment',
    reasons: [
      ...reasons,
      'Nothing you entered stands out yet. That does not prove it is real.',
    ],
    nextStep: 'Answer the questions, and add every payment, even small ones.',
  );
}
