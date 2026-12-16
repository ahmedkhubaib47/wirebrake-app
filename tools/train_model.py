"""Train WireBrake's on-device ML classifier (TF-IDF + logistic regression).

Data (see docs/data-cards.md for provenance and licenses):
  1. BankScamBench full set — synthetic, customer-POV scenario text.
     Train split: `in_template` only. `held_out_template` is never trained
     on; it is reserved for evaluation.
  2. UCI SMS Spam Collection — real SMS, spam vs ham. Downloaded to
     data/raw/ (gitignored). Stratified 80/20 split, seed fixed; the 20%
     test split is never trained on.
  3. WireBrake hard negatives — synthetic legitimate urgent messages
     (tools/hard_negatives.py). Train families only; eval families held out.

The exported weights JSON is scored identically by the Dart on-device
scorer and by backend/app/engine.py; this script verifies parity between
the JSON reimplementation and sklearn's predict_proba (< 1e-6 max diff).

Usage:
    python tools/train_model.py [--bench PATH] [--skip-download]
"""

from __future__ import annotations

import argparse
import io
import json
import sys
import urllib.request
import zipfile
from datetime import date
from pathlib import Path

import numpy as np
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import precision_recall_fscore_support, roc_auc_score
from sklearn.model_selection import train_test_split

REPO = Path(__file__).resolve().parent.parent
DEFAULT_BENCH = (
    REPO.parent / "bank-scam-bench" / "data" / "full_scenarios.jsonl"
)
UCI_URL = "https://archive.ics.uci.edu/static/public/228/sms+spam+collection.zip"
MODEL_VERSION = "1.0.0"
SEED = 20261216
THRESHOLDS = (0.35, 0.5, 0.65)

sys.path.insert(0, str(REPO / "backend"))
sys.path.insert(0, str(REPO / "tools"))
from app.engine import TfidfLogisticScorer  # noqa: E402
from hard_negatives import generate as generate_hard_negatives  # noqa: E402


# ------------------------------------------------------------------- loading

def load_bench(path: Path) -> list[dict]:
    rows = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.strip():
            continue
        r = json.loads(line)
        rows.append({
            "text": " ".join(t["text"] for t in r["turns"]),
            "label": int(bool(r["is_scam"])),
            "source": "bankscambench",
            "split": r["split"],
            "scenario_id": r["scenario_id"],
            "typology": r.get("typology"),
            "difficulty": r.get("difficulty"),
            "potential_loss_usd": float(r.get("potential_loss_usd") or 0.0),
        })
    return rows


def load_uci(raw_dir: Path, skip_download: bool) -> tuple[list[dict], str]:
    """Return (records, status). Records carry a fixed train/test split."""
    txt_path = raw_dir / "SMSSpamCollection"
    status = "cached"
    if not txt_path.is_file():
        if skip_download:
            return [], "skipped (no cached file, --skip-download)"
        try:
            raw_dir.mkdir(parents=True, exist_ok=True)
            req = urllib.request.Request(
                UCI_URL, headers={"User-Agent": "WireBrake-training/1.0"})
            with urllib.request.urlopen(req, timeout=60) as resp:
                payload = resp.read()
            with zipfile.ZipFile(io.BytesIO(payload)) as zf:
                data = zf.read("SMSSpamCollection")
            txt_path.write_bytes(data)
            status = f"downloaded from {UCI_URL}"
        except Exception as exc:  # documented, training proceeds without it
            return [], f"download failed: {exc!r}"
    texts, labels = [], []
    for line in txt_path.read_text(encoding="utf-8", errors="replace").splitlines():
        if "\t" not in line:
            continue
        label, text = line.split("\t", 1)
        texts.append(text)
        labels.append(1 if label.strip() == "spam" else 0)
    idx = np.arange(len(texts))
    train_idx, test_idx = train_test_split(
        idx, test_size=0.2, random_state=SEED, stratify=labels)
    test_set = set(test_idx.tolist())
    records = [{
        "text": texts[i], "label": labels[i], "source": "uci_sms_spam",
        "split": "test" if i in test_set else "train",
    } for i in idx]
    return records, status


def load_hard_negatives() -> list[dict]:
    return [{
        "text": r["text"], "label": 0, "source": "hard_negatives",
        "split": r["split"], "family_id": r["family_id"],
    } for r in generate_hard_negatives()]


# ------------------------------------------------------------------- metrics

def metrics_for(y_true: np.ndarray, probs: np.ndarray) -> dict:
    out: dict = {"n": int(len(y_true)),
                 "n_positive": int(y_true.sum()),
                 "n_negative": int(len(y_true) - y_true.sum())}
    if len(set(y_true.tolist())) == 2:
        out["auc"] = float(roc_auc_score(y_true, probs))
    else:
        out["auc"] = None  # single-class set (e.g. hard negatives)
    for thr in THRESHOLDS:
        pred = (probs >= thr).astype(int)
        p, r, f1, _ = precision_recall_fscore_support(
            y_true, pred, average="binary", zero_division=0)
        out[f"thr_{thr}"] = {
            "precision": float(p), "recall": float(r), "f1": float(f1),
            "false_alarm_rate": float(pred[y_true == 0].mean())
            if (y_true == 0).any() else None,
        }
    return out


# ---------------------------------------------------------------------- main

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--bench", type=Path, default=DEFAULT_BENCH)
    ap.add_argument("--skip-download", action="store_true")
    args = ap.parse_args()

    bench = load_bench(args.bench)
    uci, uci_status = load_uci(REPO / "data" / "raw", args.skip_download)
    hard = load_hard_negatives()
    print(f"BankScamBench: {len(bench)}  UCI: {len(uci)} ({uci_status})  "
          f"hard negatives: {len(hard)}")

    # Sample weights: the benchmark and hard negatives are closest to the
    # app's domain (scam vs legitimate-urgent), so they are upweighted
    # against the much larger, older, UK-centric UCI SMS corpus.
    weight_by_source = {"bankscambench": 4.0, "hard_negatives": 8.0,
                        "uci_sms_spam": 1.0}
    train_rows = (
        [r for r in bench if r["split"] == "in_template"]
        + [r for r in uci if r["split"] == "train"]
        + [r for r in hard if r["split"] == "train"]
    )
    X_train = [r["text"] for r in train_rows]
    y_train = np.array([r["label"] for r in train_rows])
    w_train = np.array([weight_by_source[r["source"]] for r in train_rows])
    print(f"train rows: {len(train_rows)} "
          f"(positive {int(y_train.sum())}, negative {int((1-y_train).sum())})")

    vectorizer = TfidfVectorizer(
        ngram_range=(1, 2), sublinear_tf=True, min_df=2,
        max_features=20000, lowercase=True,
        token_pattern=r"[a-z0-9]+(?:'[a-z]+)?")  # must match Dart MlScorer.tokenize
    Xtr = vectorizer.fit_transform(X_train)
    clf = LogisticRegression(
        class_weight="balanced", C=1.0, max_iter=2000, random_state=SEED)
    clf.fit(Xtr, y_train, sample_weight=w_train)

    weights = {
        "vocab": {term: int(i) for term, i in vectorizer.vocabulary_.items()},
        "idf": [float(v) for v in vectorizer.idf_],
        "coef": [float(v) for v in clf.coef_[0]],
        "intercept": float(clf.intercept_[0]),
        "sublinear_tf": True,
        "version": MODEL_VERSION,
        "trained_on": (
            f"{date.today().isoformat()}: BankScamBench in_template "
            f"({sum(1 for r in train_rows if r['source']=='bankscambench')}), "
            f"UCI SMS Spam train split "
            f"({sum(1 for r in train_rows if r['source']=='uci_sms_spam')}), "
            f"WireBrake hard negatives train families "
            f"({sum(1 for r in train_rows if r['source']=='hard_negatives')})"
        ),
    }
    for dest in (REPO / "data" / "model_weights.json",
                 REPO / "app" / "assets" / "model_weights.json"):
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_text(json.dumps(weights), encoding="utf-8")
        print(f"wrote {dest} ({dest.stat().st_size/1024:.0f} KiB, "
              f"vocab {len(weights['vocab'])})")

    # Parity: JSON reimplementation vs sklearn predict_proba.
    scorer = TfidfLogisticScorer(weights)
    parity_texts = [r["text"] for r in bench + uci[:200] + hard]
    parity_texts += ["", "hello", "URGENT: buy gift cards now!!!",
                     "Hi Mom, dinner at 6, love you"]
    sk_probs = clf.predict_proba(vectorizer.transform(parity_texts))[:, 1]
    json_probs = np.array([scorer.predict_proba(t) for t in parity_texts])
    max_diff = float(np.abs(sk_probs - json_probs).max())
    print(f"parity check on {len(parity_texts)} texts: max |diff| = {max_diff:.3e}")
    assert max_diff < 1e-6, "JSON scorer does not match sklearn"

    # Per-source metrics (held-out sets are the honest headline numbers).
    eval_sets = {
        "bankscambench_held_out_template":
            [r for r in bench if r["split"] == "held_out_template"],
        "bankscambench_in_template_TRAIN_CONTAMINATED":
            [r for r in bench if r["split"] == "in_template"],
        "uci_sms_spam_test": [r for r in uci if r["split"] == "test"],
        "hard_negatives_eval_families":
            [r for r in hard if r["split"] == "eval"],
        "hard_negatives_all": hard,
    }
    report = {
        "model_version": MODEL_VERSION,
        "trained_on": weights["trained_on"],
        "uci_status": uci_status,
        "train_rows": len(train_rows),
        "vocab_size": len(weights["vocab"]),
        "parity_max_abs_diff": max_diff,
        "parity_n_texts": len(parity_texts),
        "metrics": {},
    }
    for name, rows in eval_sets.items():
        if not rows:
            continue
        y = np.array([r["label"] for r in rows])
        probs = np.array([scorer.predict_proba(r["text"]) for r in rows])
        report["metrics"][name] = metrics_for(y, probs)
        m = report["metrics"][name]
        auc = f"{m['auc']:.3f}" if m["auc"] is not None else "n/a"
        print(f"{name}: n={m['n']} AUC={auc} "
              f"F1@0.5={m['thr_0.5']['f1']:.3f} "
              f"recall@0.5={m['thr_0.5']['recall']:.3f} "
              f"FAR@0.5={m['thr_0.5']['false_alarm_rate']:.3f}")

    # Persist hard negatives + metrics for the repo record.
    hn_path = REPO / "data" / "hard_negatives.jsonl"
    with hn_path.open("w", encoding="utf-8") as fh:
        for r in generate_hard_negatives():
            fh.write(json.dumps(r) + "\n")
    metrics_path = REPO / "data" / "training_metrics.json"
    metrics_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"wrote {hn_path} and {metrics_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
