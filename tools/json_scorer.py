"""Score exported WireBrake model weights JSON in pure Python.

This mirrors the on-device Dart scorer (engine/lib/src/ml_scorer.dart)
exactly: word unigram/bigram TF-IDF block stacked with a character
``char_wb`` (3, 5) TF-IDF block, each block sublinear-tf and
L2-normalized separately (sklearn hstack semantics), one logistic
regression over the concatenated features.

It exists so training/evaluation tools score the *exported artifact*
rather than the sklearn objects, and so parity against sklearn's
``predict_proba`` can be asserted at training time. Weights without a
``char_*`` block (model v1) score word features only.

Note: backend/app/engine.py has its own scorer that currently reads
only the word block; the backend must be updated to this format
before it serves the v2 weights (tracked outside tools/).
"""

from __future__ import annotations

import json
import math
import re
from pathlib import Path

_TOKEN_RE = re.compile(r"[a-z0-9]+(?:'[a-z]+)?")


def tokenize(text: str) -> list[str]:
    return _TOKEN_RE.findall(text.lower())


def char_ngrams(text: str, min_n: int = 3, max_n: int = 5) -> list[str]:
    """sklearn analyzer='char_wb' n-grams, reimplemented.

    Lowercase, split on whitespace (punctuation stays attached),
    pad each word with one space per side, emit length-n windows
    for n in [min_n, max_n]; a word whose padded length is <= n is
    emitted once and larger n are skipped for that word.
    """
    ngrams: list[str] = []
    for word in text.lower().split():
        padded = f" {word} "
        length = len(padded)
        for n in range(min_n, max_n + 1):
            offset = 0
            ngrams.append(padded[offset:offset + n])
            while offset + n < length:
                offset += 1
                ngrams.append(padded[offset:offset + n])
            if offset == 0:  # short word counted once (sklearn rule)
                break
    return ngrams


class JsonScorer:
    """Logistic scorer over exported weights (word + optional char)."""

    def __init__(self, weights: dict):
        self.vocab: dict[str, int] = weights["vocab"]
        self.idf: list[float] = weights["idf"]
        self.coef: list[float] = weights["coef"]
        self.char_vocab: dict[str, int] = weights.get("char_vocab", {})
        self.char_idf: list[float] = weights.get("char_idf", [])
        self.char_coef: list[float] = weights.get("char_coef", [])
        rng = weights.get("char_ngram_range", [3, 5])
        self.char_min_n, self.char_max_n = int(rng[0]), int(rng[1])
        self.intercept = float(weights["intercept"])
        self.sublinear_tf = bool(weights.get("sublinear_tf", True))
        self.version = str(weights.get("version", "unknown"))
        if len(self.idf) != len(self.coef):
            raise ValueError("idf/coef length mismatch")
        if len(self.char_idf) != len(self.char_coef):
            raise ValueError("char_idf/char_coef length mismatch")
        if bool(self.char_vocab) != bool(self.char_coef):
            raise ValueError("partial char block in weights")

    @classmethod
    def from_file(cls, path: str | Path) -> "JsonScorer | None":
        p = Path(path)
        if not p.is_file():
            return None
        return cls(json.loads(p.read_text(encoding="utf-8")))

    @property
    def has_char_features(self) -> bool:
        return bool(self.char_coef)

    def _block_logit(self, counts: dict[int, int],
                     idf: list[float], coef: list[float]) -> float:
        if not counts:
            return 0.0
        values = {}
        norm_sq = 0.0
        for idx, count in counts.items():
            tf = 1.0 + math.log(count) if self.sublinear_tf else float(count)
            value = tf * idf[idx]
            values[idx] = value
            norm_sq += value * value
        norm = math.sqrt(norm_sq)
        if norm == 0.0:
            return 0.0
        return sum(coef[idx] * (v / norm) for idx, v in values.items())

    def predict_proba(self, text: str) -> float:
        tokens = tokenize(text)
        word_counts: dict[int, int] = {}
        for i, tok in enumerate(tokens):
            idx = self.vocab.get(tok)
            if idx is not None:
                word_counts[idx] = word_counts.get(idx, 0) + 1
            if i + 1 < len(tokens):
                idx = self.vocab.get(f"{tok} {tokens[i + 1]}")
                if idx is not None:
                    word_counts[idx] = word_counts.get(idx, 0) + 1
        logit = self.intercept + self._block_logit(
            word_counts, self.idf, self.coef)
        if self.has_char_features:
            char_counts: dict[int, int] = {}
            for gram in char_ngrams(text, self.char_min_n, self.char_max_n):
                idx = self.char_vocab.get(gram)
                if idx is not None:
                    char_counts[idx] = char_counts.get(idx, 0) + 1
            logit += self._block_logit(
                char_counts, self.char_idf, self.char_coef)
        if logit >= 0:
            return 1.0 / (1.0 + math.exp(-logit))
        z = math.exp(logit)
        return z / (1.0 + z)
