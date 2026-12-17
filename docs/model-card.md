# WireBrake ML model card

**Model:** TF-IDF (word 1–2 grams, 16,339 features, stacked with
character `char_wb` 3–5 grams, 30,000 features; each block
sublinear-tf and L2-normalized separately) + logistic regression,
exported as plain JSON weights (`data/model_weights.json`, copied to
`app/assets/model_weights.json`) and scored on-device in Dart with the
exact same math as scikit-learn. **Model version 2.0.0** (shipped
since v0.2; unchanged in v0.4). The artifact's `trained_on` string
reads "2026-12-17: BankScamBench in_template (388), UCI SMS Spam
train split (4459), WireBrake hard negatives train families (160)" —
a date one day after the v0.4 freeze date, as written in the file;
flagged here and in `docs/release-freeze.md` rather than silently
corrected. This is Layer 3 of the detection engine; the fixed
warning-sign rules and typology matchers (Layers 1–2) always run too.
Since v0.4 the layers blend as `max(rules, ml)`, so either layer
alone can warn and neither can veto the other
(`results/v0.4_blend.md`).

**Calibration:** the raw blended score is mapped to an estimated
P(scam) by an isotonic calibration map, **calibration version
0.4.0** (`data/calibration.json`, copied to `app/assets/`, 28
isotonic points, middle band [0.35, 0.65)), cross-fitted over the
training pool only; held-out sets were never fit on. Traffic-light
thresholds (0.35/0.65) and the brake's expected loss consume the
calibrated probability; the raw score is kept alongside it. Held-out
ECE after calibration: BankScamBench 0.0118, UCI SMS test 0.0115,
hard-negative eval families 0.0253; pooled held-out ECE 0.0078
(`results/v0.4_calibration.md`, `results/v0.4_blend.md`). The
calibrated probability is relative to the calibration mixture
(effective prevalence 0.236 from training-emphasis weights), not a
measured base rate for real checked messages.

## Intended use

A supporting signal for warning a user — especially an older adult —
that a message or payment situation looks like a scam, before money
moves. It is not a safety guarantee: a low score never proves a message
is safe, and the app says so. Not for blocking payments, not for
labeling people, not for any decision about a third party.

## Training data (5,007 rows)

| Source | Rows | What it is |
|---|---:|---|
| BankScamBench `in_template` split | 388 (280 scam / 108 control) | Synthetic, templated, customer-POV scenario descriptions. Held-out-template rows (92) were **never trained on**. |
| UCI SMS Spam Collection, train split | 4,459 (598 spam / 3,861 ham) | Real SMS messages, stratified 80/20 split (seed 20261216); the 1,115-row test split was never trained on. |
| WireBrake hard negatives, train families | 160 | Synthetic legitimate urgent family/bank messages. 8 of 24 template families (80 rows) held out for evaluation only. |

Sample weights: BankScamBench ×4, hard negatives ×8, UCI ×1 (the first
two are closest to the app's domain). `class_weight="balanced"`, C=1.0.
Word vectorizer: `ngram_range=(1,2)`, `sublinear_tf=True`, `min_df=2`,
`max_features=20000`, lowercase, `token_pattern="[a-z0-9]+(?:'[a-z]+)?"`
(matching the Dart on-device tokenizer exactly) → 16,339 features.
Character vectorizer: `char_wb` (3, 5), `max_features=30000` →
30,000 features. See `docs/data-cards.md` for provenance and licenses,
and `tools/train_model.py` to reproduce.

## Metrics (ML model alone, model 2.0.0)

From `data/training_metrics.json` / `results/v0.2_evaluation.md`
(the model has not changed since; the v0.4 change was the blend and
recalibration, not the weights):

| Evaluation set | n | AUC | Detection @0.35 | False alarm @0.35 | F1 @0.50 |
|---|---:|---:|---:|---:|---:|
| BankScamBench held-out templates | 92 | 1.000 | 1.000 | 0.083 | 1.000 |
| UCI SMS Spam test | 1,115 | 0.985 | 0.946 | 0.008 | 0.941 |
| Hard negatives, eval families | 80 | n/a (all legit) | — | 0.025 | — |

Combined-system evaluation (ML + rules + calibration, raw and
calibrated, with bootstrap CIs) is in `results/v0.4_blend.md`,
`results/v0.4_realworld.md`, and summarized across versions in
`results/FINAL_evaluation.md`. Headline real-corpus detection for
the shipped v0.4 engine: raw SmishTank 0.668, Super SMS Spam 0.605,
UCI 0.946; calibrated 0.361 / 0.269 / 0.906 — the calibrated
SmishTank drop versus v0.3 (0.426) is the documented cost side of
the blend trade whose benefit side is hard-negative danger-band
false alarms 0.150 → 0.000.

**Parity:** the exported-JSON scorer (same math as the Dart on-device
scorer) was checked against scikit-learn `predict_proba` on 927 texts;
max absolute difference 1.05e-15.

## Limitations — stated plainly

- **Synthetic benchmark, ceiling scores.** BankScamBench text is
  templated; perfect held-out-template scores measure separability of
  constructed text, not real-world detection. Difficulty overlays and
  personas are shared across the template split, so even the held-out
  number is optimistic.
- **Domain shift.** Benchmark rows are customer-POV descriptions of a
  situation ("They asked me to…"), while the app checks raw messages
  from a sender. Real-corpus detection (above) is far below benchmark
  detection, especially after calibration on SmishTank. UCI SMS
  (2011-era, largely UK marketing spam) only partly bridges this gap.
- **Hard negatives are self-authored templates.** ML-only false-alarm
  rate 0.025 on eval families at 0.35, and calibrated engine
  level-based FAR 0.075 (danger-band 0.000), are necessary, not
  sufficient, evidence about real family messages. The raw-score
  fallback (if the calibration asset fails to load) is more
  trigger-happy: raw hard-negative FAR 0.225.
- **Calibration is mixture-relative and steep.** Isotonic regression
  on well-separated synthetic/old corpora saturates at 1.0 and leaves
  the can't-tell middle band nearly empty on these corpora; treat
  calibrated 1.0 as "very likely", never as proof. A smoother
  calibration method is a recorded future question, not shipped.
- **Blend selection bias.** The `max(rules, ml)` blend was chosen by
  a documented criterion over 10 recalibrated candidates evaluated
  on these same corpora, so its numbers here are selection-biased to
  a degree the paired CIs do not capture.
- **English only, US typologies.** No claim for other languages or
  jurisdictions.
- **No field validation.** No real victim messages, no human
  double-labeling, no prospective evaluation. Do not quote these
  numbers as real-world accuracy.
- Logistic regression over word/character n-grams is easily evaded by
  paraphrase and novel typologies (a verdict resting on ML alone can
  be diluted by benign padding; the rules score remains the floor);
  it is one layer, not the product.
