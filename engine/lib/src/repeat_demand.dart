/// Scam Memory repeat-demand comparison (v0.8): local, exact-facts
/// comparison of a new demand against facts the user saved. Never
/// counts displayed winnings as money paid; never links cases
/// automatically by sender or number.
library;

class SavedFacts {
  const SavedFacts({
    this.amountsPaidMinor = const [],
    this.recipients = const [],
    this.feeCount = 0,
    this.secrecyAsked = false,
  });
  final List<int> amountsPaidMinor;
  final List<String> recipients;
  final int feeCount;
  final bool secrecyAsked;
}

class NewDemand {
  const NewDemand({
    this.amountMinor,
    this.recipient,
    this.isFeeToUnlock = false,
    this.secrecyAsked = false,
  });
  final int? amountMinor;
  final String? recipient;
  final bool isFeeToUnlock;
  final bool secrecyAsked;
}

/// Returns plain-language exact facts, correctable by the user.
List<String> compareRepeatDemand(SavedFacts saved, NewDemand demand) {
  final facts = <String>[];
  if (saved.feeCount > 0 && demand.isFeeToUnlock) {
    facts.add(
      'You already paid ${saved.feeCount} fee(s) to unlock money, '
      'and they are asking for another.',
    );
  }
  if (demand.amountMinor != null && saved.amountsPaidMinor.isNotEmpty) {
    final last = saved.amountsPaidMinor.last;
    if (demand.amountMinor! > last) {
      facts.add('This request is larger than the last amount you paid.');
    }
  }
  if (demand.recipient != null &&
      saved.recipients.isNotEmpty &&
      !saved.recipients.contains(demand.recipient)) {
    facts.add('The recipient name is different from before.');
  }
  if (demand.secrecyAsked && saved.secrecyAsked) {
    facts.add('They asked for secrecy again.');
  }
  return facts;
}
