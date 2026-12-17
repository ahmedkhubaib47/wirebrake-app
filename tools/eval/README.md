# Evaluation harness (v0.3)

Single entry point: `run_all.py`. It scores every suite through the
shipped Dart engine (`score_batch.dart` batch-scores unique texts
with the full engine, rules-only engine, and ML variants in one
pass) and writes dated reports to `results/v0.3_*.md` plus the
explanation rater pack to `docs/explanation-rater-pack.md`.

```bash
python3 tools/eval/run_all.py                 # full run + reports
python3 tools/eval/run_all.py --offline       # cached corpora only
python3 tools/eval/run_all.py --skip-realworld
python3 tools/eval/run_all.py --check-baseline  # CI gate, see below
python3 tools/eval/run_all.py --write-baseline  # refresh baseline.json
python3 tools/eval/run_all.py --print-paraphrase-sample
```

Requirements: Python 3 with NumPy (scikit-learn for the exact UCI
train/test split replication), Dart (found via `--dart`, `$DART`,
the Flutter SDK path, or PATH), the sibling `bank-scam-bench`
checkout (or `--bench PATH`), and `data/model_weights.json`.

Suites: obfuscation robustness and deterministic synthetic
paraphrase on held-out templates; prompt injection (100 scam
messages + attack lines); real-world corpora (SmishTank Dataset I
and Super SMS Spam, downloaded from their public release URLs with
attempts logged, Super decontaminated against training corpora;
UCI test split and hard negatives); and a rules/classifier/
normalization/char-n-gram ablation ladder. All rates carry
2,000-resample percentile bootstrap 95% CIs.

Downloaded corpora are cached in `.cache/` (gitignored) and never
committed. A failed download is reported as unavailable in
`results/v0.3_realworld.md`, never replaced with fabricated rows.

`baseline.json` pins headline numbers; `--check-baseline` exits
nonzero if held-out detection drops or a false-alarm rate rises by
more than 2 percentage points. `docs/ci-eval.yml` wires this into
GitHub Actions on merge to main.
