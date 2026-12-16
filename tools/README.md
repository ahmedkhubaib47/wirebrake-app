# WireBrake tools

| Script | Purpose |
|---|---|
| `train_model.py` | Train TF-IDF + logistic regression on BankScamBench `in_template` + UCI SMS Spam train split + hard-negative train families; export weights JSON to `data/` and `app/assets/`; verify JSON-scorer parity vs scikit-learn; write `data/training_metrics.json`. |
| `hard_negatives.py` | Deterministic generator for 240 synthetic legitimate-urgent messages (24 template families; 8 eval-only). |
| `evaluate.py` | Evaluate ML only vs ML + rules vs rules only on held-out templates, full benchmark, hard negatives, and UCI test split; write `results/evaluation.md` + `.json` with bootstrap 95% CIs. |

Requires Python 3.12 with scikit-learn, NumPy, pandas. The BankScamBench
path defaults to the sibling `bank-scam-bench` repo
(`--bench PATH` to override). UCI data downloads to gitignored
`data/raw/` on first run.

The rule layer evaluated here is the Python implementation in
`backend/app/engine.py`, mirroring the on-device Dart engine's fixed
taxonomy. Re-run evaluation against the integrated Dart engine before
quoting numbers publicly.
