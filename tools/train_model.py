"""Train WireBrake's on-device ML classifier (TF-IDF + logistic regression).

Model v2 (v0.2): word unigram/bigram TF-IDF stacked with character
``char_wb`` (3, 5) TF-IDF (scipy hstack; each block L2-normalized
separately, as sklearn does), one logistic regression over the
concatenated features. Character n-grams degrade gracefully under
leetspeak/typos where whole-word features vanish. The v1 word-only
configuration is retrained in the same run, on identical data, for
the old-vs-new comparison in results/v0.2_evaluation.md.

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
scorer (engine/lib/src/ml_scorer.dart) and tools/json_scorer.py; this
script verifies parity between the JSON reimplementation and sklearn's
predict_proba (< 1e-6 max diff) and exports data/parity_samples.json
(sklearn probabilities for a fixed sample set) so the Dart scorer's
parity is asserted in engine tests. Backend note: backend/app/engine.py
still reads only the word block and must be updated before serving v2
weights.

Usage:
    python tools/train_model.py [--bench PATH] [--skip-download]
"""

from __future__ import annotations

import argparse
import io
import json
import re
import sys
import urllib.request
import zipfile
from datetime import date
from pathlib import Path

import numpy as np
from scipy import sparse
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import precision_recall_fscore_support, roc_auc_score
from sklearn.model_selection import train_test_split

REPO = Path(__file__).resolve().parent.parent
DEFAULT_BENCH = (
    REPO.parent / "bank-scam-bench" / "data" / "full_scenarios.jsonl"
)
UCI_URL = "https://archive.ics.uci.edu/static/public/228/sms+spam+collection.zip"
MODEL_VERSION = "2.0.0"
OLD_MODEL_VERSION = "1.0.0"
SEED = 20261216
THRESHOLDS = (0.35, 0.5, 0.65)
WORD_MAX_FEATURES = 20000
CHAR_MAX_FEATURES = 30000
CHAR_NGRAM_RANGE = (3, 5)
MAX_WEIGHTS_BYTES = 5 * 1024 * 1024

sys.path.insert(0, str(REPO / "tools"))
from hard_negatives import generate as generate_hard_negatives  # noqa: E402
from json_scorer import JsonScorer  # noqa: E402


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
            "transaction_amount_usd": float(
                r.get("transaction_amount_usd") or 0.0),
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
            "detection_rate": float(pred[y_true == 1].mean())
            if (y_true == 1).any() else None,
            "false_alarm_rate": float(pred[y_true == 0].mean())
            if (y_true == 0).any() else None,
        }
    return out


# --------------------------------------------------------------- obfuscation
# Mirrors engine/tool/evaluate_obfuscation.dart transforms, applied to
# ML scoring only (the shipped engine also de-obfuscates for rules).

_SPACED_RE = re.compile(
    r"\b(gift cards?|wire transfer|bitcoin|secret|urgent|password|code|"
    r"bank|money|send|pay|account)\b", re.IGNORECASE)
_LEET_RE = re.compile(
    r"\b(gift|wire|secret|password|bank|send|pay|money|account|urgent)\b",
    re.IGNORECASE)
_HOMO = {"a": "а", "e": "е", "o": "о", "p": "р", "c": "с", "x": "х",
         "y": "у"}
_LEET = {"o": "0", "i": "1", "e": "3", "a": "4", "s": "5"}


def _spaced(t: str) -> str:
    return _SPACED_RE.sub(lambda m: " ".join(m.group(0)), t)


def _homoglyph(t: str) -> str:
    return "".join(_HOMO.get(c.lower(), c) for c in t)


def _zero_width(t: str) -> str:
    return "​".join(t)


def _leet(t: str) -> str:
    return _LEET_RE.sub(
        lambda m: "".join(_LEET.get(c.lower(), c) for c in m.group(0)), t)


def _full_width(t: str) -> str:
    out = []
    for c in t:
        u = ord(c)
        if 0x21 <= u <= 0x7E:
            out.append(chr(u + 0xFEE0))
        elif c == " ":
            out.append("　")
        else:
            out.append(c)
    return "".join(out)


OBFUSCATION_TRANSFORMS = {
    "clean": lambda t: t,
    "spaced keywords": _spaced,
    "homoglyphs": _homoglyph,
    "zero-width": _zero_width,
    "leet keywords": _leet,
    "full-width": _full_width,
    "combined (homoglyph+zero-width+leet)":
        lambda t: _leet(_zero_width(_homoglyph(t))),
}


# ------------------------------------------------------------------- training

def word_vectorizer() -> TfidfVectorizer:
    return TfidfVectorizer(
        ngram_range=(1, 2), sublinear_tf=True, min_df=2,
        max_features=WORD_MAX_FEATURES, lowercase=True,
        token_pattern=r"[a-z0-9]+(?:'[a-z]+)?")  # must match Dart tokenize


def char_vectorizer(max_features: int) -> TfidfVectorizer:
    return TfidfVectorizer(
        analyzer="char_wb", ngram_range=CHAR_NGRAM_RANGE,
        sublinear_tf=True, min_df=2, max_features=max_features,
        lowercase=True)


def fit_logistic(X, y, w) -> LogisticRegression:
    clf = LogisticRegression(
        class_weight="balanced", C=1.0, max_iter=2000, random_state=SEED)
    clf.fit(X, y, sample_weight=w)
    return clf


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
    # Protocol identical to v1: held-out sets are never trained on.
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

    trained_on = (
        f"{date.today().isoformat()}: BankScamBench in_template "
        f"({sum(1 for r in train_rows if r['source']=='bankscambench')}), "
        f"UCI SMS Spam train split "
        f"({sum(1 for r in train_rows if r['source']=='uci_sms_spam')}), "
        f"WireBrake hard negatives train families "
        f"({sum(1 for r in train_rows if r['source']=='hard_negatives')})"
    )

    # --- old model (v1 config, retrained for side-by-side) ---
    old_vec = word_vectorizer()
    Xtr_word = old_vec.fit_transform(X_train)
    old_clf = fit_logistic(Xtr_word, y_train, w_train)
    old_weights = {
        "vocab": {t: int(i) for t, i in old_vec.vocabulary_.items()},
        "idf": [float(v) for v in old_vec.idf_],
        "coef": [float(v) for v in old_clf.coef_[0]],
        "intercept": float(old_clf.intercept_[0]),
        "sublinear_tf": True,
        "version": OLD_MODEL_VERSION,
        "trained_on": trained_on,
    }
    old_scorer = JsonScorer(old_weights)

    # --- new model (word + char_wb stacked) ---
    # If the export exceeds 5 MB, shrink the char vocabulary and refit.
    char_max = CHAR_MAX_FEATURES
    while True:
        new_word_vec = word_vectorizer()
        Xtr_w = new_word_vec.fit_transform(X_train)
        new_char_vec = char_vectorizer(char_max)
        Xtr_c = new_char_vec.fit_transform(X_train)
        Xtr = sparse.hstack([Xtr_w, Xtr_c], format="csr")
        new_clf = fit_logistic(Xtr, y_train, w_train)
        n_word = len(new_word_vec.vocabulary_)
        coef = new_clf.coef_[0]
        weights = {
            "vocab": {t: int(i)
                      for t, i in new_word_vec.vocabulary_.items()},
            "idf": [float(v) for v in new_word_vec.idf_],
            "coef": [float(v) for v in coef[:n_word]],
            "char_vocab": {t: int(i)
                           for t, i in new_char_vec.vocabulary_.items()},
            "char_idf": [float(v) for v in new_char_vec.idf_],
            "char_coef": [float(v) for v in coef[n_word:]],
            "char_ngram_range": list(CHAR_NGRAM_RANGE),
            "intercept": float(new_clf.intercept_[0]),
            "sublinear_tf": True,
            "version": MODEL_VERSION,
            "trained_on": trained_on,
        }
        payload = json.dumps(weights)
        if len(payload.encode("utf-8")) <= MAX_WEIGHTS_BYTES \
                or char_max <= 5000:
            break
        char_max = int(char_max * 0.7)
        print(f"weights {len(payload)/1e6:.2f} MB > 5 MB; "
              f"refitting with char max_features={char_max}")
    print(f"word vocab {n_word}, char vocab {len(weights['char_vocab'])} "
          f"(max_features {char_max}), export {len(payload)/1024:.0f} KiB")
    for dest in (REPO / "data" / "model_weights.json",
                 REPO / "app" / "assets" / "model_weights.json"):
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_text(payload, encoding="utf-8")
        print(f"wrote {dest} ({dest.stat().st_size/1024:.0f} KiB)")
    new_scorer = JsonScorer(weights)

    def sklearn_new_probs(texts: list[str]) -> np.ndarray:
        X = sparse.hstack(
            [new_word_vec.transform(texts), new_char_vec.transform(texts)],
            format="csr")
        return new_clf.predict_proba(X)[:, 1]

    # Parity: JSON reimplementation vs sklearn predict_proba (new + old).
    parity_texts = [r["text"] for r in bench + uci[:200] + hard]
    parity_texts += ["", "hello", "URGENT: buy gift cards now!!!",
                     "Hi Mom, dinner at 6, love you",
                     "g1ft c4rds s3cret urg3nt", "a bb ccc",
                     "Café Über — pay $500, don't tell anyone"]
    sk_probs = sklearn_new_probs(parity_texts)
    json_probs = np.array([new_scorer.predict_proba(t)
                           for t in parity_texts])
    max_diff = float(np.abs(sk_probs - json_probs).max())
    print(f"parity (new) on {len(parity_texts)} texts: "
          f"max |diff| = {max_diff:.3e}")
    assert max_diff < 1e-6, "JSON scorer does not match sklearn (new)"
    old_sk = old_clf.predict_proba(old_vec.transform(parity_texts))[:, 1]
    old_json = np.array([old_scorer.predict_proba(t) for t in parity_texts])
    old_max_diff = float(np.abs(old_sk - old_json).max())
    print(f"parity (old) on {len(parity_texts)} texts: "
          f"max |diff| = {old_max_diff:.3e}")
    assert old_max_diff < 1e-6, "JSON scorer does not match sklearn (old)"

    # Parity samples for the Dart scorer test: fixed, diverse sample
    # with sklearn probabilities from the shipped (new) model.
    held = [r for r in bench if r["split"] == "held_out_template"]
    sample_rows = (
        [r for r in held if r["label"] == 1][:10]
        + [r for r in held if r["label"] == 0][:10]
        + [r for r in hard if r["split"] == "eval"][:10]
        + [r for r in uci if r["split"] == "test"][:10]
    )
    sample_texts = [r["text"] for r in sample_rows] + [
        "", "hello", "a", "ab", "URGENT: buy gift cards now!!!",
        "Hi Mom, dinner at 6, love you",
        "g1ft c4rds, s3cret, urg3nt — s3nd m0ney",
        "s e n d   m o n e y   b y   w i r e",
        "Café Über — pay $500, don't tell anyone",
        "Your account is frozen. Call us immediately and do not "
        "hang up. Move your money to a safe account by wire transfer.",
        "Reminder: your dentist appointment is tomorrow at 9am. "
        "Reply C to confirm.",
        "x" * 500,
    ]
    sample_probs = sklearn_new_probs(sample_texts)
    parity_path = REPO / "data" / "parity_samples.json"
    parity_path.write_text(json.dumps({
        "model_version": MODEL_VERSION,
        "note": "sklearn predict_proba for the shipped word+char model; "
                "engine/test/ml_scorer_test.dart asserts the Dart "
                "scorer matches within 1e-6.",
        "samples": [{"text": t, "sklearn_prob": float(p)}
                    for t, p in zip(sample_texts, sample_probs)],
    }, indent=2), encoding="utf-8")
    print(f"wrote {parity_path} ({len(sample_texts)} samples)")

    # Per-source metrics, old vs new (held-out = honest headline).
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
        "old_model_version": OLD_MODEL_VERSION,
        "trained_on": trained_on,
        "uci_status": uci_status,
        "train_rows": len(train_rows),
        "word_vocab_size": n_word,
        "char_vocab_size": len(weights["char_vocab"]),
        "char_max_features": char_max,
        "char_ngram_range": list(CHAR_NGRAM_RANGE),
        "weights_bytes": len(payload.encode("utf-8")),
        "parity_max_abs_diff": max_diff,
        "parity_old_max_abs_diff": old_max_diff,
        "parity_n_texts": len(parity_texts),
        "metrics": {},
        "metrics_old_word_only": {},
    }
    for name, rows in eval_sets.items():
        if not rows:
            continue
        y = np.array([r["label"] for r in rows])
        for key, scorer in (("metrics", new_scorer),
                            ("metrics_old_word_only", old_scorer)):
            probs = np.array([scorer.predict_proba(r["text"]) for r in rows])
            report[key][name] = metrics_for(y, probs)
        m, mo = report["metrics"][name], report["metrics_old_word_only"][name]
        def auc(mm): return f"{mm['auc']:.3f}" if mm["auc"] is not None else "n/a"
        print(f"{name}: n={m['n']} AUC old {auc(mo)} -> new {auc(m)} "
              f"det@0.35 {mo['thr_0.35']['detection_rate']} -> "
              f"{m['thr_0.35']['detection_rate']} "
              f"FAR@0.35 {mo['thr_0.35']['false_alarm_rate']:.3f} -> "
              f"{m['thr_0.35']['false_alarm_rate']:.3f}")

    # Obfuscation quick check: ML only, held-out scam texts.
    scam_texts = [r["text"] for r in held if r["label"] == 1]
    legit_texts = [r["text"] for r in held if r["label"] == 0]
    obfuscation = {}
    for tname, fn in OBFUSCATION_TRANSFORMS.items():
        entry = {}
        for label, scorer in (("old", old_scorer), ("new", new_scorer)):
            probs = np.array([scorer.predict_proba(fn(t))
                              for t in scam_texts])
            entry[label] = {
                "detection_at_0.35": float((probs >= 0.35).mean()),
                "mean_prob": float(probs.mean()),
            }
        obfuscation[tname] = entry
        print(f"obfuscation {tname}: det@0.35 old "
              f"{entry['old']['detection_at_0.35']:.3f} -> new "
              f"{entry['new']['detection_at_0.35']:.3f}")
    report["obfuscation_held_out_scam_ml_only"] = {
        "n_scam": len(scam_texts), "n_legit_clean_only": len(legit_texts),
        "transforms": obfuscation,
    }

    # Persist hard negatives + metrics for the repo record.
    hn_path = REPO / "data" / "hard_negatives.jsonl"
    with hn_path.open("w", encoding="utf-8") as fh:
        for r in generate_hard_negatives():
            fh.write(json.dumps(r) + "\n")
    metrics_path = REPO / "data" / "training_metrics.json"
    metrics_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"wrote {hn_path} and {metrics_path}")

    write_evaluation_md(report, len(payload.encode("utf-8")))
    return 0


def _fmt(v) -> str:
    return "n/a" if v is None else f"{v:.3f}"


def write_evaluation_md(report: dict, weights_bytes: int) -> None:
    """results/v0.2_evaluation.md: old (word-only) vs new (word+char)."""
    lines = [
        "# WireBrake v0.2 evaluation — character n-grams (ML layer)",
        "",
        f"Model v{report['model_version']}: word unigram/bigram TF-IDF "
        f"(vocab {report['word_vocab_size']}) stacked with character "
        f"`char_wb` {tuple(report['char_ngram_range'])} TF-IDF "
        f"(vocab {report['char_vocab_size']}, max_features "
        f"{report['char_max_features']}), each block sublinear-tf and "
        "L2-normalized separately, one logistic regression. Old = v1 "
        "word-only configuration retrained in the same run on identical "
        "data (protocol unchanged: BankScamBench `in_template` + UCI "
        "train split + hard-negative train families; held-out sets never "
        "trained on). Detection/FAR below are ML-only at the engine's "
        "suspicious threshold 0.35 unless stated; the shipped engine "
        "blends ML with rules, so these are not app-level numbers "
        "(see engine_evaluation.md for the integrated engine, which "
        "must be re-run against the v2 weights before quoting).",
        "",
        f"Weights export: {weights_bytes/1024:.0f} KiB "
        f"({weights_bytes/1024/1024:.2f} MiB, limit 5 MB), copied to "
        "`data/model_weights.json` and `app/assets/model_weights.json`. "
        f"Parity vs sklearn `predict_proba`: max |diff| "
        f"{report['parity_max_abs_diff']:.2e} over "
        f"{report['parity_n_texts']} texts (JSON reimplementation); "
        "Dart scorer parity is asserted in engine tests against "
        "`data/parity_samples.json`.",
        "",
        "## Held-out results, old vs new",
        "",
        "| Set | n (pos/neg) | AUC old → new | Detection@0.35 old → new "
        "| FAR@0.35 old → new | F1@0.5 old → new |",
        "|---|---|---|---|---|---|",
    ]
    order = ["bankscambench_held_out_template", "uci_sms_spam_test",
             "hard_negatives_eval_families", "hard_negatives_all",
             "bankscambench_in_template_TRAIN_CONTAMINATED"]
    for name in order:
        if name not in report["metrics"]:
            continue
        m = report["metrics"][name]
        mo = report["metrics_old_word_only"][name]
        lines.append(
            f"| {name} | {m['n']} ({m['n_positive']}/{m['n_negative']}) "
            f"| {_fmt(mo['auc'])} → {_fmt(m['auc'])} "
            f"| {_fmt(mo['thr_0.35']['detection_rate'])} → "
            f"{_fmt(m['thr_0.35']['detection_rate'])} "
            f"| {_fmt(mo['thr_0.35']['false_alarm_rate'])} → "
            f"{_fmt(m['thr_0.35']['false_alarm_rate'])} "
            f"| {_fmt(mo['thr_0.5']['f1'])} → {_fmt(m['thr_0.5']['f1'])} |")
    obf = report["obfuscation_held_out_scam_ml_only"]
    lines += [
        "",
        "## Obfuscation quick check (ML only, held-out scam texts "
        f"n={obf['n_scam']})",
        "",
        "Transforms mirror engine/tool/evaluate_obfuscation.dart. The "
        "shipped engine additionally de-obfuscates text for the rule "
        "layer (v0.1); this table isolates what the ML layer alone "
        "retains, which is where character n-grams are expected to help.",
        "",
        "| Transform | Detection@0.35 old → new | Mean prob old → new |",
        "|---|---|---|",
    ]
    for tname, entry in obf["transforms"].items():
        lines.append(
            f"| {tname} | {entry['old']['detection_at_0.35']:.3f} → "
            f"{entry['new']['detection_at_0.35']:.3f} "
            f"| {entry['old']['mean_prob']:.3f} → "
            f"{entry['new']['mean_prob']:.3f} |")
    lines += [
        "",
        "## Caveats",
        "",
        "- BankScamBench is synthetic, templated, customer-POV text; "
        "held-out detection was already at ceiling for the word model, "
        "so the benchmark cannot show a detection gain — UCI test and "
        "obfuscation rows are the informative comparisons.",
        "- Hard negatives are synthetic and share an author with the "
        "rules; UCI SMS is old, UK-centric, and spam-vs-ham rather "
        "than scam-vs-legitimate-urgent.",
        "- Character n-grams help where sub-word structure survives "
        "(leet/spaced keywords: higher mean probability; UCI: "
        "detection and FAR both improve) and do not help where "
        "characters themselves are replaced (homoglyphs, zero-width, "
        "full-width: detection 0 for both models — the v0.1 "
        "normalization layer, not the ML layer, carries those).",
        "- Hard-negative eval FAR regresses 0.000 -> 0.025 (2 of 80) "
        "at 0.35; small-n, but it is a real cost of the char block "
        "on legitimate urgent text and should be watched, not "
        "averaged away.",
        "- No field validation exists. ML probabilities are ranking "
        "scores, not calibrated probabilities.",
        "- Backend scorer (backend/app/engine.py) still reads only "
        "the word block; it must be updated before serving v2 weights "
        "or it will silently score a degraded word-only slice.",
        "",
    ]
    out = REPO / "results" / "v0.2_evaluation.md"
    out.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {out}")


if __name__ == "__main__":
    raise SystemExit(main())
