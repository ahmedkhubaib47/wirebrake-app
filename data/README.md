# WireBrake data

| File | Contents |
|---|---|
| `model_weights.json` | Exported word + character TF-IDF logistic-regression weights (model v2: `vocab/idf/coef` word block, `char_vocab/char_idf/char_coef` char block, intercept) scored identically on-device (Dart) and in evaluation (`tools/json_scorer.py`). Also copied to `app/assets/model_weights.json` by the training script. Backend scorer still reads only the word block and must be updated before serving v2. |
| `brake_policy.json` | Versioned loss-weighted brake policy (v0.2.0): rail irreversibility weights, expected-loss thresholds, actions per friction level. Starting assumptions, labeled in-file; mirrored by `BrakePolicy.defaultPolicy` in the engine with a consistency test. |
| `parity_samples.json` | Fixed sample texts with sklearn `predict_proba` from training time; engine tests assert the Dart scorer matches within 1e-6. |
| `training_metrics.json` | Per-source metrics, parity check, and training provenance from the last `tools/train_model.py` run. |
| `holdout_v6.jsonl` | 40 made-up scam messages and 40 ordinary ones, written before the 6.0 rules by the same author. The author had seen them when writing the rules, so they are a regression check, not a test of accuracy. |
| `hard_negatives.jsonl` | 240 synthetic legitimate-urgent messages (see `tools/hard_negatives.py`); eval-family rows are never trained on. |
| `raw/` | Downloaded corpora (UCI SMS Spam Collection). **Gitignored — never commit raw downloads.** |

Sources, licenses, and limitations: `docs/data-cards.md`.
Model details and metrics: `docs/model-card.md`.
Combined evaluation: `results/evaluation.md`. v0.2: `results/v0.2_evaluation.md`, `results/v0.2_brake_tradeoff.md`.

Regenerate everything with:

```bash
python tools/train_model.py   # downloads UCI data if absent
python tools/evaluate.py
```
