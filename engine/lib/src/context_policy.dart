/// Context policy (v0.6): minimum advisory friction from what the user
/// reports about the situation, independent of any text score. A low
/// text score can never override reported pressure. The result combines
/// with the amount/reversibility decision by taking the highest level.
/// Advisory only: nothing here blocks a payment.
library;

enum StoryKind {
  familyEmergency,
  bankOrPolice,
  government,
  investment,
  romanceOrFriend,
  jobOrBusiness,
  prizeOrRefund,
  techSupport,
  other,
  unsure,
}

enum PaymentStatus { notPaid, alreadyPaid, wantsMore, unsure }

class ContextAnswers {
  const ContextAnswers({
    this.story,
    this.status = PaymentStatus.notPaid,
    this.newRecipient,
    this.secrecy,
    this.stayOnCall,
    this.lieToBank,
    this.moveSavings,
    this.giftCardCodes,
    this.payToUnlock,
    this.amountKnown = true,
  });

  final StoryKind? story;
  final PaymentStatus status;
  final bool? newRecipient;
  final bool? secrecy;
  final bool? stayOnCall;
  final bool? lieToBank;
  final bool? moveSavings;
  final bool? giftCardCodes;
  final bool? payToUnlock;
  final bool amountKnown;
}

class ContextDecision {
  const ContextDecision({
    required this.minimumLevel,
    required this.reasonCodes,
    required this.recoveryFirst,
    required this.doNotSendMore,
  });

  /// 0 note, 1 checklist, 2 pause + callback, 3 stop + trusted/bank.
  final int minimumLevel;
  final List<String> reasonCodes;
  final bool recoveryFirst;
  final bool doNotSendMore;
}

ContextDecision evaluateContext(ContextAnswers a) {
  final reasons = <String>[];
  var level = 0;
  void raise(int l, String code) {
    if (l > level) level = l;
    reasons.add(code);
  }

  if (a.newRecipient == true) raise(1, 'new_recipient');
  if (!a.amountKnown) raise(1, 'amount_unknown');
  if (a.secrecy == true) raise(2, 'secrecy');
  if (a.stayOnCall == true) raise(2, 'stay_on_call');
  if (a.lieToBank == true) raise(3, 'lie_to_bank');
  if (a.moveSavings == true) raise(3, 'move_savings');
  if (a.giftCardCodes == true) raise(3, 'gift_card_codes');
  if (a.payToUnlock == true) raise(3, 'pay_to_unlock');

  final recoveryFirst = a.status == PaymentStatus.alreadyPaid ||
      a.status == PaymentStatus.wantsMore;
  if (recoveryFirst) raise(3, 'already_paid_second_demand');
  return ContextDecision(
    minimumLevel: level,
    reasonCodes: List.unmodifiable(reasons),
    recoveryFirst: recoveryFirst,
    doNotSendMore: a.status == PaymentStatus.wantsMore,
  );
}

/// Combine amount/reversibility level with context minimum: highest wins.
int combineLevels(int amountLevel, ContextDecision context) =>
    amountLevel > context.minimumLevel ? amountLevel : context.minimumLevel;
