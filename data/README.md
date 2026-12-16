# WireBrake data

| File | Contents |
|---|---|
| `model_weights.json` | Exported TF-IDF + logistic-regression weights (vocab, idf, coef, intercept) scored identically on-device (Dart), in the backend, and in evaluation. Also copied to `app/assets/model_weights.json` by the training script. |
| `training_metrics.json` | Per-source metrics, parity check, and training provenance from the last `tools/train_model.py` run. |
| `hard_negatives.jsonl` | 240 synthetic legitimate-urgent messages (see `tools/hard_negatives.py`); eval-family rows are never trained on. |
| `raw/` | Downloaded corpora (UCI SMS Spam Collection). **Gitignored — never commit raw downloads.** |

Sources, licenses, and limitations: `docs/data-cards.md`.
Model details and metrics: `docs/model-card.md`.
Combined evaluation: `results/evaluation.md`.

Regenerate everything with:

```bash
python tools/train_model.py   # downloads UCI data if absent
python tools/evaluate.py
```
