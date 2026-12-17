"""Fit WireBrake score calibration (v0.4, recalibrated for the max(rules, ml) blend; see results/v0.4_blend.md) and evaluate it honestly.

What is calibrated: the **shipped Dart engine's raw score** (rules +
typologies + ML blend, exactly as the app computes it, no caller
amount). Scores are obtained from `engine/tool/score_dump.dart`, not
from a Python mirror, so the map fits the artifact that ships.

Split design (the leakage question):

- The shipped ML model was trained on BankScamBench `in_template`,
  the UCI SMS train split, and hard-negative train families. Fitting
  calibration on those rows with the shipped model would calibrate
  against in-sample ML scores — overconfident and unrepresentative.
- Fitting calibration on the held-out sets (BankScamBench
  `held_out_template`, UCI test, hard-negative eval families) would
  leak the evaluation into the artifact and destroy the only honest
  evaluation sets available.
- So: **cross-fitting over the ML training pool**. The pool is split
  into 5 folds with `StratifiedGroupKFold`, grouped by BankScamBench
  `template_id` and hard-negative `family_id` (UCI rows are their own
  groups; the split is stratified by label). For each fold, an ML
  model with the identical v2 configuration (word + char TF-IDF,
  logistic regression, same source sample weights) is retrained on
  the other four folds, exported to a temp weights file, and the
  Dart engine scores the held fold with it. Every calibration row is
  therefore scored by an ML model that never trained on its template
  or family. Isotonic regression (sklearn, out-of-bounds clip) maps
  those out-of-fold raw scores to labels.
- Isotonic sample weights match ML training emphasis
  (BankScamBench 4, hard negatives 8, UCI 1), so the calibrated
  probability is relative to that weighted mixture (effective
  prevalence ~0.24). That mixture is an assumption about what users
  bring to the checker, not a measured base rate; see the report.
- Residual contamination, stated plainly: the fixed rule layer was
  developed with BankScamBench and the hard negatives visible, so
  rule evidence on those sources is development-set evidence and
  cross-fitting the ML layer does not undo that. UCI text was not
  used to develop rules. The held-out sets remain untouched by both
  ML training and calibration fitting, which is what makes the
  before/after ECE comparison in the report meaningful.

Outputs:
- `data/calibration.json` + identical `app/assets/calibration.json`:
  {version, method, split, points: [[raw, calibrated], ...],
  middle_band: [0.35, 0.65]}. Points are the isotonic thresholds;
  the Dart `CalibrationMap` interpolates linearly between them and
  clamps at the ends, and this script evaluates that shipped
  interpolation (not the sklearn step function).
- `results/v0.4_calibration.md`: ECE + reliability before/after on
  the held-out sets, detection/FAR movement, can't-tell rates,
  split/leakage documentation, limitations.

Usage:
    python tools/calibrate.py [--bench PATH] [--dart PATH] [--folds N]
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from scipy import sparse
from sklearn.isotonic import IsotonicRegression
from sklearn.model_selection import StratifiedGroupKFold

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO / "tools"))
from train_model import (  # noqa: E402
    CHAR_MAX_FEATURES,
    char_vectorizer,
    fit_logistic,
    load_bench,
    load_hard_negatives,
    load_uci,
    word_vectorizer,
)

SEED = 20261216
CALIBRATION_VERSION = "0.4.0"
METHOD = "isotonic_cross_fitted"
MIDDLE_BAND = (0.35, 0.65)
# Same source emphasis as ML training (tools/train_model.py).
SOURCE_WEIGHTS = {"bankscambench": 4.0, "hard_negatives": 8.0,
                  "uci_sms_spam": 1.0}
SPLIT_DESCRIPTION = (
    "5-fold cross-fitting over the ML training pool only "
    "(BankScamBench in_template grouped by template_id, UCI SMS train "
    "split, hard-negative train families grouped by family_id; "
    "StratifiedGroupKFold, seed 20261216). Each fold scored by the "
    "Dart engine with an ML model retrained on the other folds. "
    "Held-out sets (BankScamBench held_out_template, UCI test, "
    "hard-negative eval families) were used for evaluation only, "
    "never for fitting. Isotonic sample weights match ML training "
    "emphasis (bench 4, hard negatives 8, UCI 1)."
)


# ------------------------------------------------------------------ scoring

def dart_scores(rows: list[dict], dart: str,
                weights_path: Path | None,
                calibration_path: Path | None = None,
                ) -> tuple[np.ndarray, np.ndarray]:
    """(raw_score, hits) per row from the shipped Dart engine."""
    inp = "\n".join(json.dumps({"id": i, "text": r["text"]})
                    for i, r in enumerate(rows))
    cmd = [dart, "run", "tool/score_dump.dart"]
    if weights_path is not None:
        cmd += ["--weights", str(weights_path)]
    if calibration_path is not None:
        cmd += ["--calibration", str(calibration_path)]
    out = subprocess.run(cmd, input=inp, capture_output=True, text=True,
                         cwd=REPO / "engine", check=True)
    res = sorted((json.loads(line) for line in out.stdout.splitlines()
                  if line.strip()), key=lambda d: d["id"])
    assert len(res) == len(rows), "score_dump row count mismatch"
    return (np.array([d["raw_score"] for d in res]),
            np.array([d["hits"] for d in res]))


def export_fold_weights(train_rows: list[dict], path: Path) -> None:
    """Retrain the v2 ML configuration on fold-train rows; export JSON
    in the shipped weights format (see tools/train_model.py)."""
    texts = [r["text"] for r in train_rows]
    y = np.array([r["label"] for r in train_rows])
    w = np.array([SOURCE_WEIGHTS[r["source"]] for r in train_rows])
    word_vec = word_vectorizer()
    x_word = word_vec.fit_transform(texts)
    char_vec = char_vectorizer(CHAR_MAX_FEATURES)
    x_char = char_vec.fit_transform(texts)
    clf = fit_logistic(sparse.hstack([x_word, x_char], format="csr"), y, w)
    n_word = len(word_vec.vocabulary_)
    coef = clf.coef_[0]
    weights = {
        "vocab": {t: int(i) for t, i in word_vec.vocabulary_.items()},
        "idf": [float(v) for v in word_vec.idf_],
        "coef": [float(v) for v in coef[:n_word]],
        "char_vocab": {t: int(i) for t, i in char_vec.vocabulary_.items()},
        "char_idf": [float(v) for v in char_vec.idf_],
        "char_coef": [float(v) for v in coef[n_word:]],
        "char_ngram_range": [3, 5],
        "intercept": float(clf.intercept_[0]),
        "sublinear_tf": True,
        "version": "fold-crossfit",
    }
    path.write_text(json.dumps(weights), encoding="utf-8")


# ------------------------------------------------------------------ metrics

def ece(y: np.ndarray, p: np.ndarray, bins: int = 10) -> float:
    """Expected calibration error, equal-width bins over [0, 1]."""
    edges = np.linspace(0.0, 1.0, bins + 1)
    total = 0.0
    for i in range(bins):
        if i < bins - 1:
            mask = (p >= edges[i]) & (p < edges[i + 1])
        else:
            mask = (p >= edges[i]) & (p <= edges[i + 1])
        if mask.any():
            total += mask.mean() * abs(y[mask].mean() - p[mask].mean())
    return float(total)


def reliability_rows(y: np.ndarray, p: np.ndarray,
                     bins: int = 10) -> list[tuple[str, int, float, float]]:
    edges = np.linspace(0.0, 1.0, bins + 1)
    rows = []
    for i in range(bins):
        if i < bins - 1:
            mask = (p >= edges[i]) & (p < edges[i + 1])
        else:
            mask = (p >= edges[i]) & (p <= edges[i + 1])
        n = int(mask.sum())
        rows.append((f"[{edges[i]:.1f}, {edges[i + 1]:.1f}"
                     f"{')' if i < bins - 1 else ']'}",
                     n,
                     float(p[mask].mean()) if n else float("nan"),
                     float(y[mask].mean()) if n else float("nan")))
    return rows


def apply_points(points: list[list[float]], raw: np.ndarray) -> np.ndarray:
    """The shipped Dart interpolation: linear between points, clamped."""
    xs = np.array([pt[0] for pt in points])
    ys = np.array([pt[1] for pt in points])
    return np.interp(raw, xs, ys)


def level_rates(y: np.ndarray, p: np.ndarray) -> dict:
    out = {}
    for name, thr in (("suspicious+", 0.35), ("danger", 0.65)):
        out[f"det_{name}"] = (float((p[y == 1] >= thr).mean())
                              if (y == 1).any() else None)
        out[f"far_{name}"] = float((p[y == 0] >= thr).mean())
    return out


# ---------------------------------------------------------------------- main

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--bench", type=Path,
                    default=REPO.parent / "bank-scam-bench" / "data"
                    / "full_scenarios.jsonl")
    ap.add_argument("--dart", default=shutil.which("dart")
                    or str(Path.home() / "workspace" / "tools" / "flutter"
                           / "bin" / "dart"))
    ap.add_argument("--folds", type=int, default=5)
    args = ap.parse_args()

    bench = load_bench(args.bench)
    template_by_id = {}
    for line in args.bench.read_text(encoding="utf-8").splitlines():
        if line.strip():
            r = json.loads(line)
            template_by_id[r["scenario_id"]] = r["template_id"]
    for r in bench:
        r["group"] = "bench:" + template_by_id[r["scenario_id"]]
    uci, uci_status = load_uci(REPO / "data" / "raw", skip_download=True)
    if not uci:
        print("UCI data missing (data/raw/SMSSpamCollection); cannot "
              "calibrate on the documented pool")
        return 1
    for i, r in enumerate(uci):
        r["group"] = f"uci:{i}"
    hard = load_hard_negatives()
    for r in hard:
        r["group"] = "hard:" + r["family_id"]

    pool = ([r for r in bench if r["split"] == "in_template"]
            + [r for r in uci if r["split"] == "train"]
            + [r for r in hard if r["split"] == "train"])
    held_sets = {
        "BankScamBench held-out templates":
            [r for r in bench if r["split"] == "held_out_template"],
        "UCI SMS Spam test": [r for r in uci if r["split"] == "test"],
        "Hard negatives, eval families":
            [r for r in hard if r["split"] == "eval"],
    }
    y_pool = np.array([r["label"] for r in pool])
    groups = np.array([r["group"] for r in pool])
    print(f"calibration pool: {len(pool)} rows, {int(y_pool.sum())} "
          f"positive (prevalence {y_pool.mean():.3f}); UCI {uci_status}")

    # Cross-fitting: out-of-fold raw engine scores.
    oof = np.full(len(pool), np.nan)
    oof_hits = np.zeros(len(pool), dtype=int)
    splitter = StratifiedGroupKFold(n_splits=args.folds, shuffle=True,
                                    random_state=SEED)
    with tempfile.TemporaryDirectory() as td:
        for k, (train_idx, test_idx) in enumerate(
                splitter.split(pool, y_pool, groups)):
            # Group integrity: no template/family on both sides.
            assert not (set(groups[train_idx]) & set(groups[test_idx])), \
                f"fold {k}: group leakage"
            weights_path = Path(td) / f"fold{k}_weights.json"
            export_fold_weights([pool[i] for i in train_idx], weights_path)
            scores, hits = dart_scores([pool[i] for i in test_idx],
                                       args.dart, weights_path)
            oof[test_idx] = scores
            oof_hits[test_idx] = hits
            print(f"fold {k}: test n={len(test_idx)} "
                  f"pos={int(y_pool[test_idx].sum())}")
    assert not np.isnan(oof).any()

    sample_weight = np.array([SOURCE_WEIGHTS[r["source"]] for r in pool])
    iso = IsotonicRegression(out_of_bounds="clip")
    iso.fit(oof, y_pool, sample_weight=sample_weight)
    points = [[float(x), float(y)] for x, y in
              zip(iso.X_thresholds_, iso.y_thresholds_)]
    # Schema self-check (mirrors engine CalibrationMap validation).
    assert len(points) >= 2
    assert all(points[i][0] < points[i + 1][0]
               for i in range(len(points) - 1)), "raw not increasing"
    assert all(points[i][1] <= points[i + 1][1]
               for i in range(len(points) - 1)), "not monotone"
    assert all(0.0 <= v <= 1.0 for pt in points for v in pt)

    artifact = {
        "version": CALIBRATION_VERSION,
        "method": METHOD,
        "split": SPLIT_DESCRIPTION,
        "points": points,
        "middle_band": [MIDDLE_BAND[0], MIDDLE_BAND[1]],
    }
    payload = json.dumps(artifact, indent=2) + "\n"
    for dest in (REPO / "data" / "calibration.json",
                 REPO / "app" / "assets" / "calibration.json"):
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_text(payload, encoding="utf-8")
        print(f"wrote {dest} ({len(points)} points)")

    # Held-out evaluation with the shipped interpolation.
    shipped_weights = REPO / "data" / "model_weights.json"
    results = {}
    pooled_y, pooled_raw, pooled_cal = [], [], []
    for name, rows in held_sets.items():
        raw, hits = dart_scores(rows, args.dart, shipped_weights)
        y = np.array([r["label"] for r in rows])
        cal = apply_points(points, raw)
        cant_tell = ((cal >= MIDDLE_BAND[0]) & (cal < MIDDLE_BAND[1])
                     & (hits == 0))
        results[name] = {
            "n": len(rows), "n_pos": int(y.sum()),
            "prevalence": float(y.mean()),
            "ece_raw": ece(y, raw), "ece_cal": ece(y, cal),
            "mean_raw": float(raw.mean()), "mean_cal": float(cal.mean()),
            "raw_levels": level_rates(y, raw),
            "cal_levels": level_rates(y, cal),
            "cant_tell_n": int(cant_tell.sum()),
            "middle_band_n": int(((cal >= MIDDLE_BAND[0])
                                  & (cal < MIDDLE_BAND[1])).sum()),
        }
        pooled_y.append(y)
        pooled_raw.append(raw)
        pooled_cal.append(cal)
        r = results[name]
        print(f"{name}: ECE {r['ece_raw']:.4f} -> {r['ece_cal']:.4f}; "
              f"cantTell {r['cant_tell_n']}/{r['n']}")

    oof_cal = apply_points(points, oof)
    oof_cant_tell = ((oof_cal >= MIDDLE_BAND[0])
                     & (oof_cal < MIDDLE_BAND[1]) & (oof_hits == 0))
    write_report(artifact, pool, y_pool, oof, oof_cal, oof_cant_tell,
                 results, np.concatenate(pooled_y),
                 np.concatenate(pooled_raw), np.concatenate(pooled_cal))
    return 0


def fmt(v: float | None) -> str:
    return "n/a" if v is None else f"{v:.3f}"


def write_report(artifact, pool, y_pool, oof, oof_cal, oof_cant_tell,
                 results, pooled_y, pooled_raw, pooled_cal) -> None:
    by_source = {}
    for r in pool:
        by_source.setdefault(r["source"], [0, 0])
        by_source[r["source"]][0] += 1
        by_source[r["source"]][1] += r["label"]
    eff_prev = float(np.average(
        y_pool,
        weights=[SOURCE_WEIGHTS[r["source"]] for r in pool]))
    map_examples = {x: float(apply_points(artifact["points"],
                                          np.array([x]))[0])
                    for x in (0.0, 0.1, 0.16, 0.2, 0.3, 0.35, 0.5,
                              0.65, 0.8, 0.99)}
    lines = [
        "# WireBrake v0.4 calibration — isotonic map + can't-tell band",
        "",
        "The raw engine score ranks; it is not a probability (held-out "
        "legitimate median raw score ~0.16, UCI spam median raw ~0.42 — "
        "the same raw value means different things in different "
        "domains). v0.4 ships a monotone calibration map "
        "(`data/calibration.json`, copied to `app/assets/`) so "
        "`AnalysisResult.score` is an estimated P(scam), the "
        "traffic-light thresholds apply to that estimate, and the "
        "brake's expected loss consumes a probability. The raw score "
        "is kept in `AnalysisResult.rawScore`.",
        "",
        "## How it was fit (split and leakage analysis)",
        "",
        f"- Artifact: version {artifact['version']}, method "
        f"`{artifact['method']}`, {len(artifact['points'])} isotonic "
        "points, middle band [0.35, 0.65). The Dart `CalibrationMap` "
        "interpolates linearly between points and clamps at the ends; "
        "all numbers below evaluate that shipped interpolation.",
        "- Calibration pool = the ML training pool only: "
        + ", ".join(f"{src} {n} rows ({pos} positive)"
                    for src, (n, pos) in sorted(by_source.items()))
        + f"; total {len(pool)} rows, prevalence "
        f"{y_pool.mean():.3f} unweighted, {eff_prev:.3f} under the "
        "isotonic sample weights.",
        "- Cross-fitting, not in-sample fitting: 5 folds "
        "(`StratifiedGroupKFold`, seed 20261216), grouped by "
        "BankScamBench `template_id` and hard-negative `family_id`. "
        "Each fold was scored by the actual Dart engine "
        "(`engine/tool/score_dump.dart`) running an ML model "
        "retrained on the other four folds with the identical v2 "
        "configuration. No calibration row was scored by an ML model "
        "that trained on its template or family, and group integrity "
        "is asserted in `tools/calibrate.py`.",
        "- Held-out sets were never fit on: BankScamBench "
        "`held_out_template`, UCI test split, and hard-negative eval "
        "families are evaluation-only below. Fitting on them would "
        "have leaked the evaluation into the artifact; fitting on "
        "the training pool with the shipped model would have "
        "calibrated against in-sample ML scores. Cross-fitting is "
        "the honest middle path.",
        "- Isotonic sample weights match ML training emphasis "
        "(BankScamBench 4, hard negatives 8, UCI 1). The calibrated "
        "probability is therefore relative to that weighted mixture "
        f"(effective prevalence {eff_prev:.3f}) — an assumption about "
        "what users bring to the checker, not a measured base rate. "
        "A different checked-message prevalence would shift every "
        "calibrated value.",
        "- Residual contamination: the fixed rule layer was developed "
        "with BankScamBench and the hard negatives visible, so rule "
        "evidence on those sources is development-set evidence; "
        "cross-fitting the ML layer does not undo that. UCI text was "
        "not used to develop rules. Scores here use no caller amount "
        "(extraction-based escalation still applies, as in the app "
        "conversation check).",
        "- Map shape (raw -> calibrated): "
        + ", ".join(f"{x:.2f}->{y:.3f}" for x, y in map_examples.items())
        + ". The map is steep in the middle because the raw score "
        "separates these synthetic/old corpora well; steepness is "
        "also why danger-band false alarms move (below).",
        f"- On the calibration pool itself (out-of-fold scores, but "
        f"the isotonic fit saw these labels, so optimistic): ECE "
        f"{ece(y_pool, oof):.4f} raw -> {ece(y_pool, oof_cal):.4f} "
        f"calibrated; can't-tell would fire on "
        f"{int(oof_cant_tell.sum())}/{len(pool)} "
        f"({oof_cant_tell.mean():.3f}).",
        "",
        "## Held-out results (never fit on)",
        "",
        "| Set | n (pos) | Prevalence | ECE raw -> calibrated | "
        "Mean score raw -> calibrated | Detection@0.35 raw -> cal | "
        "FAR@0.35 raw -> cal | Detection@0.65 raw -> cal | "
        "FAR@0.65 raw -> cal | Can't-tell |",
        "|---|---|---|---|---|---|---|---|---|---|",
    ]
    for name, r in results.items():
        lines.append(
            f"| {name} | {r['n']} ({r['n_pos']}) "
            f"| {r['prevalence']:.3f} "
            f"| {r['ece_raw']:.4f} -> {r['ece_cal']:.4f} "
            f"| {r['mean_raw']:.3f} -> {r['mean_cal']:.3f} "
            f"| {fmt(r['raw_levels']['det_suspicious+'])} -> "
            f"{fmt(r['cal_levels']['det_suspicious+'])} "
            f"| {fmt(r['raw_levels']['far_suspicious+'])} -> "
            f"{fmt(r['cal_levels']['far_suspicious+'])} "
            f"| {fmt(r['raw_levels']['det_danger'])} -> "
            f"{fmt(r['cal_levels']['det_danger'])} "
            f"| {fmt(r['raw_levels']['far_danger'])} -> "
            f"{fmt(r['cal_levels']['far_danger'])} "
            f"| {r['cant_tell_n']}/{r['n']} |")
    lines += [
        "",
        "ECE is 10 equal-width bins. Detection/FAR in this table "
        "are score-threshold rates; the app's level additionally "
        "raises amount-boosted checks to at least suspicious, so "
        "level-based calibrated FAR is 0.028 on held-out "
        "legitimate and 0.075 on hard negatives (all amount-boost "
        "raises; see results/v0.4_blend.md). In v0.3 calibration "
        "moved hard-negative danger-band FAR from 0.000 to 0.150; "
        "the v0.4 max(rules, ml) blend plus this recalibration "
        "brings danger FAR back to 0.000 on the eval families and "
        "level-based suspicious-or-danger FAR from 0.200 to "
        "0.075. The full blend/threshold search is in "
        "results/v0.4_blend.md.",
        "",
        "## Reliability, pooled held-out sets "
        f"(n={len(pooled_y)}, prevalence {pooled_y.mean():.3f})",
        "",
        "Pooled across three sets with very different prevalences, so "
        "read it as a shape check, not a population estimate. "
        "Per-set ECE above is the headline.",
        "",
        "| Bin | n raw | Mean raw | Observed freq | n calibrated | "
        "Mean calibrated | Observed freq |",
        "|---|---|---|---|---|---|---|",
    ]
    raw_rows = reliability_rows(pooled_y, pooled_raw)
    cal_rows = reliability_rows(pooled_y, pooled_cal)
    for (label, n_r, mean_r, obs_r), (_, n_c, mean_c, obs_c) in zip(
            raw_rows, cal_rows):
        lines.append(
            f"| {label} | {n_r} | {fmt(mean_r) if n_r else '—'} "
            f"| {fmt(obs_r) if n_r else '—'} | {n_c} "
            f"| {fmt(mean_c) if n_c else '—'} "
            f"| {fmt(obs_c) if n_c else '—'} |")
    lines += [
        "",
        "## Can't-tell",
        "",
        "Middle-band calibrated score ([0.35, 0.65)) with no quoted "
        "rule evidence -> `cantTell`, level stays suspicious, "
        "headline \"We can't tell\", next step routes to checking "
        "through a number the user already trusts; the app shows a "
        "distinct help-icon/grey state and the brake stays available. "
        "On the held-out sets it fires rarely (table above): the "
        "middle band is narrow in raw-score space and benchmark/"
        "hard-negative texts in it usually carry rule hits. That is "
        "a property of these corpora — genuinely ambiguous real "
        "messages are exactly the data that does not exist yet — not "
        "evidence the state is unnecessary. When it does fire, the "
        "alternative was implying a verdict the evidence does not "
        "support.",
        "",
        "## Limitations",
        "",
        "- Synthetic benchmark + synthetic hard negatives + 2011-era "
        "UK SMS spam. Calibrated probabilities describe that mixture, "
        "not real messages to older adults; no field data exists.",
        "- Prevalence assumption: effective "
        f"{eff_prev:.3f} from training-emphasis weights. If real "
        "checked messages are mostly legitimate, calibrated values "
        "run hot and brake friction with them.",
        "- Rule-layer development contamination (above) means "
        "BankScamBench/hard-negative calibration quality is "
        "optimistic relative to unseen scam wording.",
        "- Isotonic regression on well-separated synthetic data is "
        "steep and saturates at 1.0; a raw score above ~0.65 maps to "
        "near-certainty the data cannot really support. Treat "
        "calibrated 1.0 as \"very likely\", never as proof.",
        "- Amount-aware escalation adds to the raw score before "
        "calibration; the map was fit without caller amounts, so "
        "large-amount checks read slightly hotter than the fitted "
        "probability. Monotone, deliberate, and bounded (+0.10 raw).",
        "- Recalibration is required whenever the ML model, rules, "
        "or score blend changes; the artifact version must move with "
        "them.",
        "",
    ]
    path = REPO / "results" / "v0.4_calibration.md"
    path.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {path}")


if __name__ == "__main__":
    raise SystemExit(main())
