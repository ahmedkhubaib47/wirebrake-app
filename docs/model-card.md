# WireBrake ML model card

**Model:** TF-IDF (word 1–2 grams) + logistic regression, exported as
plain JSON weights (`data/model_weights.json`, copied to
`app/assets/model_weights.json`) and scored on-device in Dart with the
exact same math as scikit-learn. Version 1.0.0, trained 2026-12-16 by
Ahmed Khubaib. This is Layer 3 of the detection engine; the fixed
warning-sign rules and typology matchers (Layers 1–2) always run too,
and neither layer can talk the other down.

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
Vectorizer: `ngram_range=(1,2)`, `sublinear_tf=True`, `min_df=2`,
`max_features=20000`, lowercase, `token_pattern="[a-z0-9]+(?:'[a-z]+)?"`
(matching the Dart on-device tokenizer exactly) → 16,339 features. See
`docs/data-cards.md` for provenance and licenses, and
`tools/train_model.py` to reproduce.

## Metrics (ML model alone)

From `data/training_metrics.json`, reproduced by `tools/train_model.py`:

| Evaluation set | n | AUC | P/R/F1 @0.35 | P/R/F1 @0.50 | P/R/F1 @0.65 | False alarm @0.35 |
|---|---:|---:|---|---|---|---:|
| BankScamBench held-out templates | 92 | 1.000 | 0.949/1.000/0.974 | 1.000/1.000/1.000 | 1.000/1.000/1.000 | 0.083 |
| UCI SMS Spam test | 1,115 | 0.984 | 0.903/0.940/0.921 | 0.971/0.913/0.941 | 1.000/0.846/0.916 | 0.016 |
| Hard negatives, eval families | 80 | n/a (all legit) | — | — | — | 0.000 |

Combined-system evaluation (ML + rules, detection / false alarm /
loss-weighted prevention with bootstrap CIs) is in
`results/evaluation.md`.

**Parity:** the exported-JSON scorer (same math as the Dart on-device
scorer) was checked against scikit-learn `predict_proba` on 924 texts;
max absolute difference 4.4e-16.

## Limitations — stated plainly

- **Synthetic benchmark, ceiling scores.** BankScamBench text is
  templated; perfect held-out-template scores measure separability of
  constructed text, not real-world detection. Difficulty overlays and
  personas are shared across the template split, so even the held-out
  number is optimistic.
- **Domain shift.** Benchmark rows are customer-POV descriptions of a
  situation ("They asked me to…"), while the app checks raw messages
  from a sender. ML scores on real scammer texts will be lower; the
  rule layer with quoted evidence carries more weight there. UCI SMS
  (2011-era, largely UK marketing spam) only partly bridges this gap.
- **Hard negatives are self-authored templates.** A 3.8% false-alarm
  rate on them at the 0.35 threshold is necessary, not sufficient,
  evidence about real family messages.
- **English only, US typologies.** No claim for other languages or
  jurisdictions.
- **No field validation.** No real victim messages, no human
  double-labeling, no prospective evaluation. Do not quote these
  numbers as real-world accuracy.
- Logistic regression over word n-grams is easily evaded by paraphrase
  and novel typologies; it is one layer, not the product.
