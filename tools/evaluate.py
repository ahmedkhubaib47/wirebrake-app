"""Evaluate WireBrake detection: ML alone vs ML + keyword-signal rules.

The rule layer here is the Python implementation in backend/app/engine.py,
which mirrors the fixed taxonomy of the on-device Dart engine. It is an
approximation of the shipped engine: once the Dart engine and app are
integrated, this evaluation must be re-run against the Dart engine itself
before any number is quoted publicly.

Scoring follows the BankScamBench rubric: detection = suspicious or danger
(score >= 0.35); loss-weighted prevention credits danger = 1.0 and
suspicious (warn) = 0.5 of potential_loss_usd. Bootstrap 95% CIs resample
scenarios (2,000 resamples, fixed seed).

Honesty notes baked into the report:
- BankScamBench is synthetic and templated; near-ceiling scores describe
  separability of constructed text, not real-world detection.
- The full-benchmark number includes in-template rows the ML model trained
  on; the held-out-template split is the honest headline.
- Benchmark text is customer-POV description, not raw scammer messages;
  the UCI SMS test split and hard negatives probe other domains.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO / "backend"))
sys.path.insert(0, str(REPO / "tools"))

from app.engine import check_text  # noqa: E402
from json_scorer import JsonScorer  # noqa: E402
from train_model import load_bench, load_hard_negatives, load_uci  # noqa: E402

SEED = 20261216
N_BOOT = 2000
WARN, DANGER = 0.35, 0.65


def prevention_weight(score: float) -> float:
    if score >= DANGER:
        return 1.0
    if score >= WARN:
        return 0.5
    return 0.0


def summarize(rows: list[dict], scores: np.ndarray, rng: np.random.Generator) -> dict:
    y = np.array([r["label"] for r in rows])
    loss = np.array([r.get("potential_loss_usd", 0.0) for r in rows])
    detected = (scores >= WARN).astype(float)
    weights = np.array([prevention_weight(s) for s in scores])

    def stats(idx: np.ndarray) -> tuple[float, float, float]:
        yy, dd, ww, ll = y[idx], detected[idx], weights[idx], loss[idx]
        det = dd[yy == 1].mean() if (yy == 1).any() else float("nan")
        far = dd[yy == 0].mean() if (yy == 0).any() else float("nan")
        total_loss = ll[yy == 1].sum()
        lwp = float((ll[yy == 1] * ww[yy == 1]).sum() / total_loss) \
            if total_loss > 0 else float("nan")
        return float(det), float(far), lwp

    point = stats(np.arange(len(rows)))
    boots = np.array([stats(rng.integers(0, len(rows), len(rows)))
                      for _ in range(N_BOOT)])

    def ci(col: int) -> list[float] | None:
        vals = boots[:, col]
        vals = vals[~np.isnan(vals)]
        if len(vals) == 0 or np.isnan(point[col]):
            return None
        return [float(np.percentile(vals, 2.5)), float(np.percentile(vals, 97.5))]

    return {
        "n": len(rows), "n_scam": int(y.sum()), "n_legit": int((1 - y).sum()),
        "detection_rate": point[0], "detection_ci95": ci(0),
        "false_alarm_rate": point[1], "false_alarm_ci95": ci(1),
        "loss_weighted_prevention": None if np.isnan(point[2]) else point[2],
        "loss_weighted_prevention_ci95": ci(2),
    }


def fmt(value: float | None, ci: list[float] | None) -> str:
    if value is None or (isinstance(value, float) and np.isnan(value)):
        return "n/a"
    if ci:
        return f"{value:.3f} [{ci[0]:.3f}, {ci[1]:.3f}]"
    return f"{value:.3f}"


def main() -> int:
    scorer = JsonScorer.from_file(REPO / "data" / "model_weights.json")
    if scorer is None:
        print("model weights missing; run tools/train_model.py first")
        return 1
    bench = load_bench(REPO.parent / "bank-scam-bench" / "data"
                       / "full_scenarios.jsonl")
    uci, uci_status = load_uci(REPO / "data" / "raw", skip_download=False)
    hard = load_hard_negatives()

    sets: dict[str, list[dict]] = {
        "bankscambench_held_out_template":
            [r for r in bench if r["split"] == "held_out_template"],
        "bankscambench_full_includes_training_rows": bench,
        "hard_negatives_eval_families":
            [r for r in hard if r["split"] == "eval"],
        "hard_negatives_all": hard,
        "uci_sms_spam_test": [r for r in uci if r["split"] == "test"],
    }
    systems = ("ml_only", "ml_plus_rules", "rules_only")
    rng = np.random.default_rng(SEED)
    results: dict[str, dict] = {}
    for set_name, rows in sets.items():
        if not rows:
            continue
        ml = np.array([scorer.predict_proba(r["text"]) for r in rows])
        combined, rules = [], []
        for r in rows:
            res = check_text(r["text"], scorer=scorer)
            combined.append(res.score)
            rules.append(res.rule_score)
        score_map = {"ml_only": ml, "ml_plus_rules": np.array(combined),
                     "rules_only": np.array(rules)}
        results[set_name] = {sys_name: summarize(rows, score_map[sys_name], rng)
                             for sys_name in systems}

    # Per-typology / per-difficulty detection on held-out bench, combined.
    held = sets["bankscambench_held_out_template"]
    held_scores = np.array([check_text(r["text"], scorer=scorer).score
                            for r in held])
    breakdowns: dict[str, dict] = {}
    for key in ("typology", "difficulty"):
        groups: dict[str, dict] = {}
        for value in sorted({str(r.get(key)) for r in held}):
            idx = [i for i, r in enumerate(held) if str(r.get(key)) == value]
            sub = [held[i] for i in idx]
            groups[value] = summarize(sub, held_scores[idx], rng)
        breakdowns[key] = groups

    payload = {
        "model_version": scorer.version,
        "uci_status": uci_status,
        "thresholds": {"warn_suspicious": WARN, "danger": DANGER},
        "rubric": "detection = score>=0.35; loss-weighted prevention: "
                  "danger=1.0, suspicious/warn=0.5 (BankScamBench rubric)",
        "bootstrap_resamples": N_BOOT, "seed": SEED,
        "results": results, "held_out_breakdowns_ml_plus_rules": breakdowns,
    }
    (REPO / "results").mkdir(exist_ok=True)
    (REPO / "results" / "evaluation.json").write_text(
        json.dumps(payload, indent=2), encoding="utf-8")

    lines = [
        "# WireBrake evaluation",
        "",
        "Systems: **ML only** (TF-IDF + logistic regression, exported weights),",
        "**ML + rules** (ML combined max-plus-boost with the Python implementation of",
        "the fixed warning-sign taxonomy in `backend/app/engine.py`), and",
        "**rules only** for reference. The Python rule layer mirrors the",
        "on-device Dart engine's taxonomy and is an approximation: **the final",
        "evaluation must be re-run against the integrated Dart engine before",
        "any number here is quoted publicly.**",
        "",
        "Rubric (BankScamBench): detection = score >= 0.35 (suspicious or",
        "danger); loss-weighted prevention credits danger = 1.0 and",
        "suspicious/warn = 0.5 of synthetic `potential_loss_usd`.",
        "95% CIs are percentile bootstrap over scenarios "
        f"({N_BOOT:,} resamples, seed {SEED}).",
        "",
    ]
    titles = {
        "bankscambench_held_out_template":
            "BankScamBench held-out templates (honest headline; never trained on)",
        "bankscambench_full_includes_training_rows":
            "BankScamBench full set (includes ML training rows — inflated)",
        "hard_negatives_eval_families":
            "Hard negatives, eval-only families (legitimate urgent messages)",
        "hard_negatives_all": "Hard negatives, all families",
        "uci_sms_spam_test": "UCI SMS Spam test split (real SMS, spam vs ham)",
    }
    for set_name, per_system in results.items():
        lines += [f"## {titles.get(set_name, set_name)}", "",
                  "| System | n (scam/legit) | Detection [95% CI] | "
                  "False alarm [95% CI] | Loss-weighted prevention [95% CI] |",
                  "|---|---|---|---|---|"]
        for sys_name in systems:
            m = per_system[sys_name]
            lines.append(
                f"| {sys_name} | {m['n']} ({m['n_scam']}/{m['n_legit']}) | "
                f"{fmt(m['detection_rate'], m['detection_ci95'])} | "
                f"{fmt(m['false_alarm_rate'], m['false_alarm_ci95'])} | "
                f"{fmt(m['loss_weighted_prevention'], m['loss_weighted_prevention_ci95'])} |")
        lines.append("")
    for key, groups in breakdowns.items():
        lines += [f"## Held-out detection by {key} (ML + rules)", "",
                  "| Group | n (scam/legit) | Detection | False alarm |",
                  "|---|---|---|---|"]
        for value, m in groups.items():
            lines.append(
                f"| {value} | {m['n']} ({m['n_scam']}/{m['n_legit']}) | "
                f"{fmt(m['detection_rate'], m['detection_ci95'])} | "
                f"{fmt(m['false_alarm_rate'], m['false_alarm_ci95'])} |")
        lines.append("")
    lines += [
        "## Limitations — read before quoting any number",
        "",
        "- BankScamBench is synthetic and templated. Near-ceiling detection",
        "  there measures separability of constructed customer-POV text, not",
        "  real-world scam detection. Difficulty overlays and personas are",
        "  shared across the template split.",
        "- Benchmark text describes a situation from the customer's point of",
        "  view; the app checks raw messages. That domain shift means ML",
        "  scores on real scammer texts will be lower, and the rule layer",
        "  (quoted evidence) carries more of the load there.",
        "- Rule patterns, weights, and thresholds were developed against",
        "  this benchmark and the hard negatives, so rule-layer numbers are",
        "  development-set results, not untouched-test results. Only the ML",
        "  held-out-template split was never trained on, and even it shares",
        "  overlays/personas with training rows.",
        "- Hard negatives are synthetic templates written by the same author",
        "  as the rules, so a low false-alarm rate on them is necessary but",
        "  far from sufficient evidence about real family messages.",
        "- UCI SMS Spam is real but old (2011-era, largely UK) and labels",
        "  marketing spam, not elder-targeted fraud.",
        "- Loss amounts are synthetic template parameters; loss-weighted",
        "  prevention is a scoring device, not an estimate of money saved.",
        "- No human double-labeling, no real victim messages, and no",
        "  prospective field evaluation exist yet. A low score never proves",
        "  a message is safe.",
        "",
    ]
    (REPO / "results" / "evaluation.md").write_text(
        "\n".join(lines), encoding="utf-8")
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
