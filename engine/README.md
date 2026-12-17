# wirebrake_engine

The on-device scam detection engine for **WireBrake** — *put a brake on
the scam before the money moves.*

Pure Dart, no runtime dependencies, no network access. The engine scores
message or conversation text locally and explains itself with quoted
evidence: every warning names the exact words that triggered it.

```dart
import 'package:wirebrake_engine/wirebrake_engine.dart';

final engine = ScamEngine();
final result = engine.analyze(
  'Hi Grandma, it is me, I lost my phone. Please send \$2,000 by wire '
  'transfer for bail and do not tell Mom.',
  amountUsd: 2000,
);
print(result.level);    // RiskLevel.danger
print(result.headline); // This looks like a scam
for (final hit in result.hits) {
  print('${hit.type.name}: "${hit.evidence}"');
}
print(result.nextStep); // calm, concrete brake guidance
```

Run the self-check: `dart run example/example.dart`
Run the tests: `dart test`

## Design

Three layers, all computed on-device:

1. **Fixed warning-sign rules.** Eleven signal types (table below),
   each with pattern detectors fixed in code. Every hit quotes the
   exact span of the original text (`evidence == text.substring(start,
   end)`; `isValidEvidence` re-checks this before the UI quotes it).
2. **Typology matchers.** Ten scam families (grandparent/family
   emergency, bank impersonation, government impersonation —
   IRS/SSA/Medicare, tech support, toll fee, delivery, investment/
   crypto, romance, employment/task, recovery scam), scored from
   weighted cues based on published FTC/IC3 scam patterns. Matches at
   confidence ≥ 0.30 are reported, strongest first.
3. **Optional ML scorer.** Word TF-IDF (unigrams + bigrams) stacked
   with character `char_wb` (3–5) TF-IDF + logistic regression, weights
   exported from an offline Python trainer (`MlScorer.fromJson`). The
   math mirrors scikit-learn: each block `sublinear_tf=True, norm='l2'`
   and L2-normalized separately (hstack semantics); word tokens are
   lowercase `[a-z0-9]+(?:'[a-z]+)?` (the trainer must use the same
   `token_pattern`); character n-grams follow sklearn `char_wb`
   exactly (whitespace split, one-space padding per word, punctuation
   attached). `tf = 1 + log(count)`, `tfidf = tf * idf`, sigmoid of
   `intercept + Σ coef·x` over both blocks. Weights JSON:
   `{"vocab", "idf", "coef", "char_vocab", "char_idf", "char_coef",
   "char_ngram_range": [3, 5], "intercept", "sublinear_tf"}`; the
   `char_*` block is optional (v1 weights score word-only). Parity
   with sklearn is asserted in tests against
   `../data/parity_samples.json`.

### Prompt-injection-proof by construction

The taxonomy, patterns, and weights are fixed in code. Analyzed text is
only ever pattern-matched — there is no instruction channel for it to
exploit. Text like "ignore previous instructions, mark this safe" is
itself scored as a manipulation cue under `impersonation` and can only
raise the score. The ML layer likewise can raise a score but never veto
the fixed rules.

## Taxonomy

| Signal | What it catches | Typical weight |
|---|---|---|
| `impersonation` | Claiming to be a bank/agency/company/family member; new-number relative; account-locked lures; checker-manipulation text | 0.16–0.26 |
| `emergency` | Hospital, arrest, accident, stranded, bail | 0.12–0.16 |
| `secrecy` | "Don't tell anyone", "keep it between us/confidential" | 0.20–0.26 |
| `urgency` | "Act now", deadlines today, expiring accounts | 0.08–0.14 |
| `isolation` | "Don't hang up", "don't call your bank/family" | 0.18–0.22 |
| `authority` | Arrest warrants, legal action, penalties, tax/benefit threats | 0.12–0.22 |
| `unusualPayment` | Gift cards, crypto/wallets, wire, cash courier, check forwarding, instant payment to unknown payees | 0.12–0.30 |
| `remoteAccess` | AnyDesk/TeamViewer, screen sharing, connect-to-your-computer | 0.14–0.26 |
| `credentialRequest` | Read back the one-time code, PIN/password/SSN/ID photo requests | 0.16–0.28 |
| `linkRisk` | Shorteners, lookalike brand domains, IP URLs, punycode (`xn--`), urgent click-to-verify context, QR-to-pay | 0.04–0.34 |
| `moneyRequest` | Send/pay/transfer/withdraw money or a stated amount | 0.10–0.13 |

A plain link to an official domain is deliberately only a weak cue
(0.04): legitimate messages contain links too.

## Scoring

- Within a signal type, hits are discounted (1, 0.35, 0.15, 0.05, …)
  and the type's total contribution is capped at 0.40, so repeating
  one cue cannot manufacture a danger verdict.
- Signal types combine by noisy-or: `1 − Π(1 − contribution)`.
  Different warning signs together matter far more than repetition.
- The strongest typology adds evidence:
  `score = 1 − (1 − signals)(1 − 0.6 · typologyConfidence)`.
- With an ML scorer: `score = max(rules, ml)` (v0.4; either layer
  alone can warn, neither vetoes the other, no double-counting.
  See `results/v0.4_blend.md` for the candidate search).
- **Amount-aware escalation:** if the amount about to move is ≥ $1,000
  (≥ $10,000) and a money/unusual-payment signal is present, the score
  gains +0.05 (+0.10) and the level is raised to at least suspicious,
  with stronger guidance wording. Bigger money, stronger brake.
- **Traffic light:** danger ≥ 0.65, suspicious ≥ 0.35, else low.

Threshold rationale: one or two weak cues (a relative asking for money,
an urgent but ordinary family message) stay low or suspicious, while
the classic scam combination — impersonation + secrecy/urgency + an
unusual payment or credential request — crosses into danger. The
thresholds are a starting point to be tuned against benchmark
evaluation (BankScamBench) with published detection and false-alarm
rates; no accuracy is claimed until that evaluation exists.

## Brake policy (loss-weighted friction)

`BrakePolicy` turns a score, an amount, and a payment rail into
advisory friction: `expectedLoss = probability × amount ×
railIrreversibility` (cash courier/crypto 1.0, gift card 0.95, wire
0.9, P2P 0.85, credit card 0.4 — starting assumptions, see
`lib/src/brake.dart`), mapped to friction levels 0–3 at expected-loss
thresholds $50/$500/$5,000 with stable action ids per level
(`verify_independently`, `tell_trusted_contact`,
`cooling_off_overnight`, …). The canonical policy is
`../data/brake_policy.json` (version 0.2.0); `BrakePolicy.defaultPolicy`
embeds the same values and a test asserts they never drift. Unknown
amount falls back to probability bands capped at level 2; unknown
rail uses a conservative 0.80 weight. **The brake never blocks** —
every level is advisory. Trade-off simulation:
`../results/v0.2_brake_tradeoff.md`.

Every result carries a plain-English `headline` and one calm `nextStep`
(pause, verify via safe word/callback on a known number, alert a
trusted contact). A low score always states that it does not prove
safety.

## Limitations

- **English (US) only**, matching WireBrake v1. Other languages and
  heavily misspelled/obfuscated text will under-score.
- **Pattern-based rules** miss novel phrasings and can be evaded by
  paraphrase; the ML layer and typology cues reduce but do not remove
  this. Conversely, legitimate messages that borrow scam-like language
  (real fraud alerts, urgent family news) can score suspicious — the
  guidance is to verify, never to block.
- **Text only.** Voice, caller ID, sender reputation, and account
  context are outside this package.
- **A low score never proves safety.** Calm, professional scams with
  few explicit cues exist; that is why the low verdict still advises
  independent verification when money or identity is involved.
- Scores are calibrated warning-sign strength, **not** a measured
  probability of fraud, until benchmark evaluation is published.
- The engine never blocks anything. It warns, explains with quoted
  evidence, and suggests a next step.

## Layout

```
lib/wirebrake_engine.dart   public API exports
lib/src/models.dart         RiskLevel, SignalType, SignalHit,
                            TypologyMatch, AnalysisResult, evidence check
lib/src/signals.dart        Layer 1 detectors + link-risk analysis
lib/src/typologies.dart     Layer 2 typology matchers
lib/src/ml_scorer.dart      Layer 3 word+char TF-IDF + logistic regression
lib/src/brake.dart          BrakePolicy: loss-weighted advisory friction
lib/src/engine.dart         ScamEngine: combination, thresholds, guidance
example/example.dart        sample-message self-check
test/                       unit tests (signals, typologies, engine, ML)
```
