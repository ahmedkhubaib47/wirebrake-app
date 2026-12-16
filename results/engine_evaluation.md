# WireBrake integrated engine evaluation (Dart, as shipped)

Engine: fixed warning-sign rules + typologies + on-device ML blend (`max(rules, 0.55·rules + 0.45·ml)`), thresholds suspicious ≥ 0.35, danger ≥ 0.65. Amount variants: the app only knows an amount when the user enters one; large legitimate payments are floored to suspicious as a brake check by design, which counts as a false alarm in this rubric. Detection = suspicious or danger; loss-weighted prevention credits danger = 1.0, suspicious = 0.5 of synthetic potential loss. 95% CIs: percentile bootstrap, 2,000 resamples, seed 20261216.

## BankScamBench held-out templates (never trained on)

| System | n (scam/legit) | Detection [95% CI] | False alarm [95% CI] | Loss-weighted prevention [95% CI] |
|---|---|---|---|---|
| rules + ML (shipped, with amount) | 92 (56/36) | 1.000 [1.000, 1.000] | 0.222 [0.094, 0.368] | 0.978 [0.940, 1.000] |
| rules + ML (no amount entered) | 92 (56/36) | 1.000 [1.000, 1.000] | 0.056 [0.000, 0.143] | 0.911 [0.792, 0.996] |
| rules only (with amount) | 92 (56/36) | 1.000 [1.000, 1.000] | 0.222 [0.094, 0.368] | 0.738 [0.640, 0.869] |

## BankScamBench full set (includes ML training rows — inflated)

| System | n (scam/legit) | Detection [95% CI] | False alarm [95% CI] | Loss-weighted prevention [95% CI] |
|---|---|---|---|---|
| rules + ML (shipped, with amount) | 480 (336/144) | 1.000 [1.000, 1.000] | 0.354 [0.276, 0.432] | 0.973 [0.960, 0.984] |
| rules + ML (no amount entered) | 480 (336/144) | 1.000 [1.000, 1.000] | 0.042 [0.013, 0.076] | 0.890 [0.846, 0.931] |
| rules only (with amount) | 480 (336/144) | 0.985 [0.971, 0.997] | 0.354 [0.276, 0.432] | 0.735 [0.694, 0.782] |

## Hard negatives, eval families (legitimate urgent messages)

| System | n (scam/legit) | Detection [95% CI] | False alarm [95% CI] | Loss-weighted prevention [95% CI] |
|---|---|---|---|---|
| rules + ML (shipped, with amount) | 80 (0/80) | n/a n/a | 0.125 [0.063, 0.200] | n/a n/a |
| rules + ML (no amount entered) | 80 (0/80) | n/a n/a | 0.125 [0.063, 0.200] | n/a n/a |
| rules only (with amount) | 80 (0/80) | n/a n/a | 0.125 [0.063, 0.200] | n/a n/a |

## Limitations

- BankScamBench is synthetic and templated; ceiling-level detection measures constructed-text separability, not real-world performance.
- Benchmark text is customer-POV situation description; the app checks raw messages. Domain shift is real; the rule layer carries more load on raw texts.
- Rule patterns/weights were developed with this benchmark visible, so rule-layer numbers are development-set results. Only the ML held-out-template split was never trained on.
- Hard negatives are synthetic and share an author with the rules.
- No field validation exists yet. A low score never proves a message is safe.
