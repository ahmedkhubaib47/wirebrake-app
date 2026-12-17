/// Loss-weighted brake policy (v0.3).
///
/// The brake answers one question: *how much friction is this payment
/// worth?* It combines three inputs into an expected loss:
///
/// ```
/// expectedLoss = scamProbability x amountUsd x railIrreversibility
/// ```
///
/// * `scamProbability` is the engine's **calibrated** score for the
///   conversation (v0.3): `AnalysisResult.score` after the
///   CalibrationMap in calibration.dart maps the raw ranking
///   score to an estimated P(scam), fitted by isotonic regression on
///   cross-fitted scores (`tools/calibrate.py`,
///   `results/v0.3_calibration.md`). Callers must pass the calibrated
///   score, not `rawScore`. The estimate is only as good as its
///   synthetic fitting mixture, so expected loss remains a friction
///   ranking device with a probability-shaped input — better grounded
///   than the v0.2 uncalibrated score, still not a dollar forecast.
///   If calibration failed to load, the raw score is passed instead
///   and friction runs somewhat hot on legitimate payments (the raw
///   legitimate median was ~0.16); that degradation is deliberate —
///   a hotter brake beats no brake.
/// * `amountUsd` is the money about to move.
/// * `railIrreversibility` is the share of the money that is
///   realistically unrecoverable once sent, per payment rail. The
///   weights below are **starting assumptions**, chosen from how each
///   rail settles and whether a dispute/chargeback path exists; they
///   are not measured recovery rates and must be revisited against
///   field data before being quoted as such:
///
///   | rail          | weight | rationale |
///   |---------------|--------|-----------|
///   | cash courier  | 1.00   | physical cash, gone on handover |
///   | crypto        | 1.00   | irreversible by design |
///   | crypto ATM    | 1.00   | cash in, crypto out |
///   | gift card     | 0.95   | codes redeem instantly; issuer freeze rarely lands in time |
///   | overnight mail| 0.95   | cash/check in transit, hard to intercept |
///   | wire          | 0.90   | recall possible only very fast, usually fails |
///   | P2P           | 0.85   | authorized-payment disputes usually denied |
///   | other/unknown | 0.80   | conservative default when the rail is unclear |
///   | check         | 0.70   | stop-payment exists but is slow and unreliable |
///   | credit card   | 0.40   | chargeback rights recover a real share |
///
/// Friction levels are expected-loss bands, spaced by 10x because
/// each level costs roughly 10x more of the user's time and social
/// capital than the one below:
///
/// * **Level 0** (EL < $50): no added friction. A pause-and-read
///   nudge costs seconds; below ~$50 of expected loss it is not
///   worth interrupting an ordinary payment. (The verdict warning
///   still shows; the brake only adds money-movement friction.)
/// * **Level 1** ($50 <= EL < $500): soft nudge — show the expected
///   loss, suggest a pause and a payee re-check.
/// * **Level 2** ($500 <= EL < $5,000): verification checklist —
///   verify independently, tell a trusted contact, short cooling-off.
///   A verification call costs ~10 minutes; that is worth it once
///   expected loss reaches the high hundreds. A typical $3,000
///   high-probability scam lands here.
/// * **Level 3** (EL >= $5,000): strong friction — overnight
///   cooling-off suggestion, trusted-contact escalation, call the
///   bank on the number on the card. Reserved for expected losses
///   where a night's delay is cheap insurance.
///
/// These thresholds are starting assumptions too, informed by the
/// trade-off simulation in `tools/brake_simulation.py`
/// (`results/v0.2_brake_tradeoff.md`, re-run with calibrated
/// probabilities in `results/v0.3_brake_tradeoff.md`). In v0.2 the
/// uncalibrated score's legitimate median around 0.16 put
/// verification friction (>= level 2) on 0.473 of legitimate
/// benchmark payments at these bands; v0.3 keeps the same dollar
/// bands and lets calibration move the probability input instead, so
/// the v0.2/v0.3 comparison isolates what calibration bought. The
/// shipped bands are a starting position on a synthetic curve, not
/// an optimum.
///
/// **The brake never blocks.** Every level is advisory: it slows the
/// user down, explains, and asks for verification. The user can
/// always proceed. [BrakeDecision.blocksPayment] is always false.
///
/// Unknown amount: when `amountUsd` is null the expected loss cannot
/// be computed, so friction falls back to probability bands
/// (p < 0.35 -> 0, p < 0.65 -> 1, otherwise 2) and the actions ask
/// for the amount. The fallback is capped at level 2: maximum
/// friction is reserved for a quantified expected loss.
library;

import 'models.dart';

/// Payment rail as the brake policy sees it.
///
/// Superset of [PaymentRail]: adds [creditCard] (a common legitimate
/// rail the extractor does not need to flag) and [unknown] for when
/// no rail was extracted or named. Use [BrakeRail.fromPaymentRail]
/// to map an extracted rail, or [BrakeRail.fromName] to parse a
/// stored/user-facing name; unrecognized names map to [unknown]
/// rather than throwing, because a brake that crashes on an odd rail
/// string protects nobody.
enum BrakeRail {
  cashCourier,
  crypto,
  cryptoAtm,
  giftCard,
  wire,
  p2p,
  creditCard,
  check,
  overnightMail,
  other,
  unknown;

  /// Maps an extracted [PaymentRail] (or null) to a brake rail.
  static BrakeRail fromPaymentRail(PaymentRail? rail) => switch (rail) {
        PaymentRail.cashCourier => BrakeRail.cashCourier,
        PaymentRail.crypto => BrakeRail.crypto,
        PaymentRail.cryptoAtm => BrakeRail.cryptoAtm,
        PaymentRail.giftCard => BrakeRail.giftCard,
        PaymentRail.wire => BrakeRail.wire,
        PaymentRail.p2p => BrakeRail.p2p,
        PaymentRail.check => BrakeRail.check,
        PaymentRail.overnightMail => BrakeRail.overnightMail,
        PaymentRail.other => BrakeRail.other,
        null => BrakeRail.unknown,
      };

  /// Parses a rail name, accepting enum names (`giftCard`), snake
  /// case (`gift_card`), and common labels (`gift card`, `zelle`,
  /// `credit card`, `cash courier`). Anything unrecognized — the
  /// unknown-rail edge case — returns [unknown].
  static BrakeRail fromName(String? name) {
    if (name == null) return BrakeRail.unknown;
    final key = name.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
    return switch (key) {
      'cashcourier' ||
      'courier' ||
      'cash' ||
      'cashpickup' =>
        BrakeRail.cashCourier,
      'crypto' || 'cryptocurrency' || 'bitcoin' || 'btc' => BrakeRail.crypto,
      'cryptoatm' || 'bitcoinatm' => BrakeRail.cryptoAtm,
      'giftcard' || 'giftcards' || 'giftcertificate' => BrakeRail.giftCard,
      'wire' ||
      'wiretransfer' ||
      'bankwire' ||
      'westernunion' ||
      'moneygram' =>
        BrakeRail.wire,
      'p2p' || 'zelle' || 'venmo' || 'cashapp' || 'paypal' => BrakeRail.p2p,
      'creditcard' || 'card' || 'debitcard' => BrakeRail.creditCard,
      'check' || 'cheque' || 'cashierscheck' => BrakeRail.check,
      'overnightmail' ||
      'overnight' ||
      'mail' ||
      'fedex' =>
        BrakeRail.overnightMail,
      'other' => BrakeRail.other,
      _ => BrakeRail.unknown,
    };
  }
}

/// The outcome of one brake evaluation. Advisory only, always.
class BrakeDecision {
  const BrakeDecision({
    required this.expectedLoss,
    required this.frictionLevel,
    required this.actions,
    required this.probability,
    required this.amountUsd,
    required this.rail,
    required this.irreversibility,
    required this.policyVersion,
  });

  /// `probability x amountUsd x irreversibility`, in USD. Null when
  /// the amount is unknown (friction then comes from the probability
  /// fallback bands; see library docs).
  final double? expectedLoss;

  /// Friction level 0 (none) .. 3 (strongest advisory friction).
  final int frictionLevel;

  /// Stable action ids for the UI, e.g. `verify_independently`.
  /// Empty at level 0.
  final List<String> actions;

  /// The scam probability used, clamped to 0..1.
  final double probability;

  /// The amount evaluated, or null if unknown.
  final double? amountUsd;

  final BrakeRail rail;

  /// Irreversibility weight applied for [rail], 0..1.
  final double irreversibility;

  final String policyVersion;

  bool get amountKnown => amountUsd != null;

  /// The brake never blocks a payment. This is a constant, not a
  /// policy knob: no configuration can turn friction into a block.
  bool get blocksPayment => false;

  Map<String, dynamic> toJson() => {
        'expected_loss_usd': expectedLoss,
        'friction_level': frictionLevel,
        'actions': actions,
        'probability': probability,
        'amount_usd': amountUsd,
        'rail': rail.name,
        'irreversibility': irreversibility,
        'policy_version': policyVersion,
        'blocks_payment': blocksPayment,
      };

  @override
  String toString() => 'BrakeDecision(level=$frictionLevel, '
      'expectedLoss=$expectedLoss, rail=${rail.name}, actions=$actions)';
}

/// A versioned brake policy: irreversibility weights, expected-loss
/// thresholds, and the actions attached to each friction level.
///
/// The canonical copy lives in `data/brake_policy.json`;
/// [BrakePolicy.defaultPolicy] embeds the same values so the engine
/// works without file access, and an engine test asserts the two
/// never drift apart.
class BrakePolicy {
  BrakePolicy({
    required this.policyVersion,
    required Map<BrakeRail, double> irreversibility,
    required List<double> expectedLossThresholds,
    required Map<int, List<String>> actionsByLevel,
    required List<double> unknownAmountProbabilityThresholds,
  })  : irreversibility = Map.unmodifiable(irreversibility),
        expectedLossThresholds = List.unmodifiable(expectedLossThresholds),
        actionsByLevel = Map.unmodifiable(actionsByLevel),
        unknownAmountProbabilityThresholds =
            List.unmodifiable(unknownAmountProbabilityThresholds) {
    if (expectedLossThresholds.length != 3) {
      throw ArgumentError('expectedLossThresholds must have 3 entries '
          '(levels 1, 2, 3), got ${expectedLossThresholds.length}');
    }
    for (var i = 0; i < expectedLossThresholds.length; i++) {
      final t = expectedLossThresholds[i];
      if (!(t > 0) || t.isInfinite) {
        throw ArgumentError('thresholds must be positive and finite: $t');
      }
      if (i > 0 && t <= expectedLossThresholds[i - 1]) {
        throw ArgumentError('thresholds must be strictly increasing: '
            '$expectedLossThresholds');
      }
    }
    for (final rail in BrakeRail.values) {
      final w = irreversibility[rail];
      if (w == null) {
        throw ArgumentError('missing irreversibility weight for ${rail.name}');
      }
      if (w < 0 || w > 1 || w.isNaN) {
        throw ArgumentError(
            'irreversibility for ${rail.name} must be 0..1, got $w');
      }
    }
    for (var level = 0; level <= 3; level++) {
      if (!actionsByLevel.containsKey(level)) {
        throw ArgumentError('missing actions for friction level $level');
      }
    }
    if (unknownAmountProbabilityThresholds.length != 2 ||
        !(unknownAmountProbabilityThresholds[0] > 0) ||
        !(unknownAmountProbabilityThresholds[1] >
            unknownAmountProbabilityThresholds[0]) ||
        unknownAmountProbabilityThresholds[1] > 1) {
      throw ArgumentError('unknownAmountProbabilityThresholds must be '
          'two increasing values in (0, 1]: '
          '$unknownAmountProbabilityThresholds');
    }
  }

  final String policyVersion;

  /// Rail -> share of money realistically unrecoverable, 0..1.
  /// Starting assumptions; see library docs.
  final Map<BrakeRail, double> irreversibility;

  /// Expected-loss thresholds for levels 1, 2, 3 (USD, increasing).
  final List<double> expectedLossThresholds;

  /// Friction level (0..3) -> stable action ids for the UI.
  final Map<int, List<String>> actionsByLevel;

  /// Probability thresholds for levels 1 and 2 when the amount is
  /// unknown (fallback capped at level 2).
  final List<double> unknownAmountProbabilityThresholds;

  /// The shipped v0.3 policy, mirroring `data/brake_policy.json`.
  static final BrakePolicy defaultPolicy = BrakePolicy(
    policyVersion: '0.3.0',
    irreversibility: const {
      BrakeRail.cashCourier: 1.0,
      BrakeRail.crypto: 1.0,
      BrakeRail.cryptoAtm: 1.0,
      BrakeRail.giftCard: 0.95,
      BrakeRail.overnightMail: 0.95,
      BrakeRail.wire: 0.9,
      BrakeRail.p2p: 0.85,
      BrakeRail.other: 0.8,
      BrakeRail.unknown: 0.8,
      BrakeRail.check: 0.7,
      BrakeRail.creditCard: 0.4,
    },
    expectedLossThresholds: const [50, 500, 5000],
    actionsByLevel: const {
      0: <String>[],
      1: ['show_expected_loss', 'pause_and_recheck_payee'],
      2: [
        'show_expected_loss',
        'verify_independently',
        'tell_trusted_contact',
        'cooling_off_10_minutes',
      ],
      3: [
        'show_expected_loss',
        'strong_warning',
        'verify_independently',
        'tell_trusted_contact',
        'call_bank_on_card_number',
        'cooling_off_overnight',
      ],
    },
    unknownAmountProbabilityThresholds: const [0.35, 0.65],
  );

  /// Builds a policy from decoded `data/brake_policy.json`.
  ///
  /// Throws [ArgumentError] on any schema violation — a corrupt or
  /// drifted policy file must fail loudly, not silently weaken the
  /// brake. Unknown rail names are rejected here (unlike
  /// [BrakeRail.fromName]) so typos in the policy file surface.
  factory BrakePolicy.fromJson(Map<String, dynamic> json) {
    final version = json['policy_version'];
    if (version is! String || version.isEmpty) {
      throw ArgumentError('brake policy needs a "policy_version" string');
    }
    final weightsRaw = json['rail_irreversibility'];
    if (weightsRaw is! Map) {
      throw ArgumentError('brake policy needs "rail_irreversibility" map');
    }
    final byName = {for (final r in BrakeRail.values) r.name: r};
    final weights = <BrakeRail, double>{};
    weightsRaw.forEach((key, value) {
      final rail = byName[key];
      if (rail == null) {
        throw ArgumentError('unknown rail "$key" in brake policy');
      }
      if (value is! num) {
        throw ArgumentError('irreversibility for "$key" must be a number');
      }
      weights[rail] = value.toDouble();
    });

    List<double> numberList(Object? raw, String field) {
      if (raw is! List) {
        throw ArgumentError('brake policy needs "$field" list');
      }
      return raw.map((v) {
        if (v is! num) {
          throw ArgumentError('"$field" must contain only numbers');
        }
        return v.toDouble();
      }).toList(growable: false);
    }

    final actionsRaw = json['actions_by_level'];
    if (actionsRaw is! Map) {
      throw ArgumentError('brake policy needs "actions_by_level" map');
    }
    final actions = <int, List<String>>{};
    actionsRaw.forEach((key, value) {
      final level = int.tryParse(key.toString());
      if (level == null || level < 0 || level > 3) {
        throw ArgumentError('bad friction level "$key" in brake policy');
      }
      if (value is! List || value.any((a) => a is! String)) {
        throw ArgumentError(
            'actions for level $level must be a list of strings');
      }
      actions[level] = List<String>.unmodifiable(value.cast<String>());
    });

    return BrakePolicy(
      policyVersion: version,
      irreversibility: weights,
      expectedLossThresholds: numberList(
          json['expected_loss_thresholds_usd'], 'expected_loss_thresholds_usd'),
      actionsByLevel: actions,
      unknownAmountProbabilityThresholds: numberList(
          json['unknown_amount_probability_thresholds'],
          'unknown_amount_probability_thresholds'),
    );
  }

  Map<String, dynamic> toJson() => {
        'policy_version': policyVersion,
        'rail_irreversibility': {
          for (final rail in BrakeRail.values) rail.name: irreversibility[rail],
        },
        'expected_loss_thresholds_usd': expectedLossThresholds,
        'actions_by_level': {
          for (var level = 0; level <= 3; level++)
            '$level': actionsByLevel[level],
        },
        'unknown_amount_probability_thresholds':
            unknownAmountProbabilityThresholds,
      };

  /// Evaluates the brake for one payment about to move.
  ///
  /// [probability] is clamped to 0..1 (NaN throws). [amountUsd] may
  /// be null (unknown amount; probability fallback bands apply) or
  /// zero (expected loss 0, level 0); negative, NaN, or infinite
  /// amounts throw. [rail] defaults to [BrakeRail.unknown], which
  /// uses the conservative 0.80 weight.
  ///
  /// The result is advisory at every level; it never blocks.
  BrakeDecision evaluate(
    double probability,
    double? amountUsd, [
    BrakeRail rail = BrakeRail.unknown,
  ]) {
    if (probability.isNaN) {
      throw ArgumentError('probability must not be NaN');
    }
    final p = probability.clamp(0.0, 1.0).toDouble();
    final weight = irreversibility[rail]!;

    if (amountUsd == null) {
      final level = p >= unknownAmountProbabilityThresholds[1]
          ? 2
          : p >= unknownAmountProbabilityThresholds[0]
              ? 1
              : 0;
      final actions = <String>[
        ...actionsByLevel[level]!,
        if (level > 0) 'ask_amount',
      ];
      return BrakeDecision(
        expectedLoss: null,
        frictionLevel: level,
        actions: List.unmodifiable(actions),
        probability: p,
        amountUsd: null,
        rail: rail,
        irreversibility: weight,
        policyVersion: policyVersion,
      );
    }
    if (amountUsd.isNaN || amountUsd.isInfinite || amountUsd < 0) {
      throw ArgumentError('amountUsd must be finite and >= 0, got $amountUsd');
    }

    final expectedLoss = p * amountUsd * weight;
    var level = 0;
    for (final threshold in expectedLossThresholds) {
      if (expectedLoss >= threshold) level++;
    }
    return BrakeDecision(
      expectedLoss: expectedLoss,
      frictionLevel: level,
      actions: actionsByLevel[level]!,
      probability: p,
      amountUsd: amountUsd,
      rail: rail,
      irreversibility: weight,
      policyVersion: policyVersion,
    );
  }

  /// Convenience for an extracted [PaymentRail] (or null).
  BrakeDecision evaluatePaymentRail(
    double probability,
    double? amountUsd,
    PaymentRail? rail,
  ) =>
      evaluate(probability, amountUsd, BrakeRail.fromPaymentRail(rail));

  /// Convenience for a stored/user-facing rail name; unrecognized
  /// names evaluate as [BrakeRail.unknown] instead of throwing.
  BrakeDecision evaluateNamed(
    double probability,
    double? amountUsd,
    String? railName,
  ) =>
      evaluate(probability, amountUsd, BrakeRail.fromName(railName));
}
