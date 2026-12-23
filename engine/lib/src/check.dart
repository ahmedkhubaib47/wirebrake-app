/// Shared result type for the link, number, and platform checkers (v3).
///
/// There is deliberately no "safe" status. A checker can say that
/// something was reported, that it looks wrong, that it matches an
/// official listing, or that it does not know.
library;

enum CheckStatus {
  /// On a published list of complaints or warnings.
  reported,

  /// Not on a list, but built like something scammers use.
  suspicious,

  /// Nothing found either way. Never presented as safe.
  unknown,

  /// Matches an official listing. Still not proof of who is contacting
  /// the user: caller ID and link text can be faked.
  official,
}

class CheckReason {
  const CheckReason(this.id, this.text);

  /// Stable id for tests and logs, e.g. `lookalike`.
  final String id;

  /// One plain-English sentence for the screen.
  final String text;

  @override
  String toString() => id;
}

class CheckResult {
  const CheckResult({
    required this.status,
    required this.subject,
    required this.headline,
    required this.reasons,
    required this.nextStep,
    this.organization,
  });

  final CheckStatus status;

  /// What was checked, normalized: a host, a phone number, or a name.
  final String subject;
  final String headline;
  final List<CheckReason> reasons;
  final String nextStep;

  /// The official organization matched or imitated, when known.
  final String? organization;

  bool get needsPause =>
      status == CheckStatus.reported || status == CheckStatus.suspicious;

  bool has(String reasonId) => reasons.any((r) => r.id == reasonId);

  @override
  String toString() => 'CheckResult(${status.name}, $subject, $reasons)';
}
