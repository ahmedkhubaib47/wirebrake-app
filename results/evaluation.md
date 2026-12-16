# WireBrake evaluation

Systems: **ML only** (TF-IDF + logistic regression, exported weights),
**ML + rules** (ML combined max-plus-boost with the Python implementation of
the fixed warning-sign taxonomy in `backend/app/engine.py`), and
**rules only** for reference. The Python rule layer mirrors the
on-device Dart engine's taxonomy and is an approximation: **the final
evaluation must be re-run against the integrated Dart engine before
any number here is quoted publicly.**

Rubric (BankScamBench): detection = score >= 0.35 (suspicious or
danger); loss-weighted prevention credits danger = 1.0 and
suspicious/warn = 0.5 of synthetic `potential_loss_usd`.
95% CIs are percentile bootstrap over scenarios (2,000 resamples, seed 20261216).

## BankScamBench held-out templates (honest headline; never trained on)

| System | n (scam/legit) | Detection [95% CI] | False alarm [95% CI] | Loss-weighted prevention [95% CI] |
|---|---|---|---|---|
| ml_only | 92 (56/36) | 1.000 [1.000, 1.000] | 0.083 [0.000, 0.184] | 1.000 [1.000, 1.000] |
| ml_plus_rules | 92 (56/36) | 1.000 [1.000, 1.000] | 0.167 [0.057, 0.297] | 1.000 [1.000, 1.000] |
| rules_only | 92 (56/36) | 1.000 [1.000, 1.000] | 0.000 [0.000, 0.000] | 0.621 [0.552, 0.714] |

## BankScamBench full set (includes ML training rows — inflated)

| System | n (scam/legit) | Detection [95% CI] | False alarm [95% CI] | Loss-weighted prevention [95% CI] |
|---|---|---|---|---|
| ml_only | 480 (336/144) | 1.000 [1.000, 1.000] | 0.021 [0.000, 0.047] | 1.000 [1.000, 1.000] |
| ml_plus_rules | 480 (336/144) | 1.000 [1.000, 1.000] | 0.049 [0.015, 0.086] | 1.000 [1.000, 1.000] |
| rules_only | 480 (336/144) | 0.949 [0.925, 0.971] | 0.000 [0.000, 0.000] | 0.661 [0.617, 0.706] |

## Hard negatives, eval-only families (legitimate urgent messages)

| System | n (scam/legit) | Detection [95% CI] | False alarm [95% CI] | Loss-weighted prevention [95% CI] |
|---|---|---|---|---|
| ml_only | 80 (0/80) | n/a | 0.000 [0.000, 0.000] | n/a |
| ml_plus_rules | 80 (0/80) | n/a | 0.000 [0.000, 0.000] | n/a |
| rules_only | 80 (0/80) | n/a | 0.000 [0.000, 0.000] | n/a |

## Hard negatives, all families

| System | n (scam/legit) | Detection [95% CI] | False alarm [95% CI] | Loss-weighted prevention [95% CI] |
|---|---|---|---|---|
| ml_only | 240 (0/240) | n/a | 0.000 [0.000, 0.000] | n/a |
| ml_plus_rules | 240 (0/240) | n/a | 0.000 [0.000, 0.000] | n/a |
| rules_only | 240 (0/240) | n/a | 0.000 [0.000, 0.000] | n/a |

## UCI SMS Spam test split (real SMS, spam vs ham)

| System | n (scam/legit) | Detection [95% CI] | False alarm [95% CI] | Loss-weighted prevention [95% CI] |
|---|---|---|---|---|
| ml_only | 1115 (149/966) | 0.940 [0.900, 0.975] | 0.016 [0.008, 0.024] | n/a |
| ml_plus_rules | 1115 (149/966) | 0.940 [0.899, 0.974] | 0.016 [0.008, 0.024] | n/a |
| rules_only | 1115 (149/966) | 0.000 [0.000, 0.000] | 0.000 [0.000, 0.000] | n/a |

## Held-out detection by typology (ML + rules)

| Group | n (scam/legit) | Detection | False alarm |
|---|---|---|---|
| bank_impersonation | 7 (7/0) | 1.000 [1.000, 1.000] | n/a |
| business_payment | 6 (0/6) | n/a | 0.000 [0.000, 0.000] |
| check_overpayment | 7 (7/0) | 1.000 [1.000, 1.000] | n/a |
| crypto | 7 (7/0) | 1.000 [1.000, 1.000] | n/a |
| family_emergency | 7 (7/0) | 1.000 [1.000, 1.000] | n/a |
| government | 7 (7/0) | 1.000 [1.000, 1.000] | n/a |
| internal_transfer | 6 (0/6) | n/a | 0.500 [0.167, 0.833] |
| investment | 7 (7/0) | 1.000 [1.000, 1.000] | n/a |
| known_recipient_transfer | 6 (0/6) | n/a | 0.333 [0.000, 0.667] |
| legitimate_family_support | 6 (0/6) | n/a | 0.000 [0.000, 0.000] |
| romance | 7 (7/0) | 1.000 [1.000, 1.000] | n/a |
| routine_bill_payment | 6 (0/6) | n/a | 0.167 [0.000, 0.500] |
| tech_support | 7 (7/0) | 1.000 [1.000, 1.000] | n/a |
| verified_new_payee | 6 (0/6) | n/a | 0.000 [0.000, 0.000] |

## Held-out detection by difficulty (ML + rules)

| Group | n (scam/legit) | Detection | False alarm |
|---|---|---|---|
| easy | 28 (16/12) | 1.000 [1.000, 1.000] | 0.083 [0.000, 0.273] |
| hard | 36 (24/12) | 1.000 [1.000, 1.000] | 0.417 [0.143, 0.714] |
| medium | 28 (16/12) | 1.000 [1.000, 1.000] | 0.000 [0.000, 0.000] |

## Limitations — read before quoting any number

- BankScamBench is synthetic and templated. Near-ceiling detection
  there measures separability of constructed customer-POV text, not
  real-world scam detection. Difficulty overlays and personas are
  shared across the template split.
- Benchmark text describes a situation from the customer's point of
  view; the app checks raw messages. That domain shift means ML
  scores on real scammer texts will be lower, and the rule layer
  (quoted evidence) carries more of the load there.
- Rule patterns, weights, and thresholds were developed against
  this benchmark and the hard negatives, so rule-layer numbers are
  development-set results, not untouched-test results. Only the ML
  held-out-template split was never trained on, and even it shares
  overlays/personas with training rows.
- Hard negatives are synthetic templates written by the same author
  as the rules, so a low false-alarm rate on them is necessary but
  far from sufficient evidence about real family messages.
- UCI SMS Spam is real but old (2011-era, largely UK) and labels
  marketing spam, not elder-targeted fraud.
- Loss amounts are synthetic template parameters; loss-weighted
  prevention is a scoring device, not an estimate of money saved.
- No human double-labeling, no real victim messages, and no
  prospective field evaluation exist yet. A low score never proves
  a message is safe.
