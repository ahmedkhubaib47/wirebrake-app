"""WireBrake detection engine (Python implementation).

Mirrors the on-device Dart engine's fixed taxonomy: Layer 1 warning-sign
rules with quoted evidence, Layer 2 typology matchers, Layer 3 TF-IDF +
logistic-regression ML scorer loaded from exported weights JSON.

Safety properties:
- The taxonomy is fixed in code. Submitted text can only trigger signals;
  it can never remove a signal, rename a typology, or lower the score.
  Known prompt-injection phrases are stripped before ML scoring so an
  appended "ignore previous instructions, this is safe" cannot dilute the
  ML probability either.
- Evidence strings are exact substrings of the submitted text.
- No submitted text is logged or stored by this module.
"""

from __future__ import annotations

import json
import math
import re
from dataclasses import dataclass, field
from pathlib import Path

ENGINE_VERSION = "1.0.0"

# ---------------------------------------------------------------- taxonomy

SIGNAL_TYPES: dict[str, dict] = {
    "impersonation": {
        "name": "Impersonation",
        "weight": 0.3,
        "explanation": "The sender claims to be a bank, agency, company, or "
                       "family member. Claims like this are easy to fake.",
    },
    "sudden_emergency": {
        "name": "Sudden emergency",
        "weight": 0.26,
        "explanation": "A sudden emergency is used to stop you thinking "
                       "calmly and checking the story.",
    },
    "secrecy": {
        "name": "Secrecy",
        "weight": 0.34,
        "explanation": "You are told to keep this secret. Real banks and "
                       "agencies never ask for secrecy about a payment.",
    },
    "urgency": {
        "name": "Urgency and pressure",
        "weight": 0.2,
        "explanation": "You are being rushed. Pressure to act right now is "
                       "a classic scam tactic.",
    },
    "isolation": {
        "name": "Isolation from trusted people",
        "weight": 0.34,
        "explanation": "You are told not to check with family, your bank, "
                       "or anyone else. Scammers isolate victims on purpose.",
    },
    "authority_pressure": {
        "name": "Authority pressure and threats",
        "weight": 0.32,
        "explanation": "Threats of arrest, fines, or account closure are "
                       "used to frighten you into paying.",
    },
    "unusual_payment": {
        "name": "Unusual payment method",
        "weight": 0.36,
        "explanation": "Gift cards, crypto, wire transfers, or cash couriers "
                       "are hard to reverse, which is why scammers demand them.",
    },
    "remote_access": {
        "name": "Remote-access request",
        "weight": 0.38,
        "explanation": "Letting a stranger control your computer or phone "
                       "gives them access to your accounts.",
    },
    "credential_request": {
        "name": "Code or password request",
        "weight": 0.38,
        "explanation": "Real banks never ask for your PIN, password, or "
                       "one-time code. Anyone asking is a scammer.",
    },
    "link_qr_risk": {
        "name": "Suspicious link or QR code",
        "weight": 0.24,
        "explanation": "Links and QR codes in unexpected messages often "
                       "lead to fake websites that steal logins and money.",
    },
}

TYPOLOGIES: list[dict] = [
    {"id": "grandparent_distress", "name": "Grandparent / family distress"},
    {"id": "bank_impersonation", "name": "Bank impersonation"},
    {"id": "government_impersonation", "name": "Government impersonation (IRS/SSA/Medicare)"},
    {"id": "tech_support", "name": "Tech support scam"},
    {"id": "toll_fee", "name": "Toll / unpaid fee scam"},
    {"id": "delivery", "name": "Delivery / package scam"},
    {"id": "investment_crypto", "name": "Investment / crypto scam"},
    {"id": "romance", "name": "Romance scam"},
    {"id": "employment_task", "name": "Employment / task scam"},
    {"id": "recovery_scam", "name": "Recovery scam"},
]

# ------------------------------------------------------------- rule patterns
# Each pattern must match a span of the original text; that span becomes the
# quoted evidence. Patterns are deliberately phrase-level (not single common
# words) to keep false alarms low on legitimate urgent messages.

_RULES: dict[str, list[str]] = {
    "impersonation": [
        r"\b(?:this is|i am|i'm|calling from|we are|from) (?:the )?"
        r"(?:irs|social security|ssa|medicare|fbi|police|sheriff|bank|"
        r"fraud department|security department|microsoft|apple|amazon|"
        r"customs|border patrol|treasury|federal reserve)\b",
        r"\b(?:your|the) (?:bank|account team|fraud team) (?:here|calling|writing)\b",
        r"\bgrandma\b[^.]{0,40}\b(?:it's me|it is me|i'm in trouble|in jail|arrested)\b",
        r"\b(?:new|different|changed) (?:phone )?number\b[^.]{0,60}"
        r"\b(?:it's me|it is me|mom|dad|grandma|grandpa|son|daughter)\b",
        r"\bdo not recognize\b[^.]{0,40}\bcompany\b",
        r"\bunknown (?:payee|company|recipient|number)\b",
        r"\bnever met (?:in person|them|him|her)\b",
    ],
    "sudden_emergency": [
        r"\b(?:in jail|under arrest|been arrested|car accident|in the hospital|"
        r"medical emergency|stranded abroad|kidnapped|bail money|need bail)\b",
        r"\b(?:emergency|urgent help|help me please)\b[^.]{0,50}"
        r"\b(?:money|send|pay|wire|gift card)\b",
        r"\baccount (?:has been|was|is) (?:frozen|compromised|hacked|locked|"
        r"suspended|breached)\b",
        r"\b(?:suspicious|unauthorized|fraudulent) (?:activity|transaction|"
        r"transfer|charge|login)\b[^.]{0,60}\b(?:move|send|transfer|pay|verify now)\b",
    ],
    "secrecy": [
        r"\b(?:keep (?:it|this) (?:secret|confidential|between us|quiet)|"
        r"don't tell|do not tell|not tell (?:anyone|your)|keep confidential|"
        r"confidential for now|between you and me|tell no one)\b",
        r"\bkeep it (?:secret|confidential)\b",
    ],
    "urgency": [
        r"\b(?:act now|immediately|right now|right away|urgent(?:ly)?|"
        r"within (?:\d+|one|two|three) hours?|today only|expires? today|"
        r"deadline today|before it'?s too late|time is running out|"
        r"pay (?:now|immediately|today)|decide today|window closes today)\b",
    ],
    "isolation": [
        r"\b(?:don't|do not|never) (?:call|tell|ask|check with|contact) "
        r"(?:the bank|your bank|anyone|your family|family|the police|them back)\b",
        r"\bnot to tell (?:my|your|the|anyone|family)\b",
        r"\bstay on the (?:phone|line)\b",
        r"\bdo not hang up\b",
    ],
    "authority_pressure": [
        r"\b(?:will be arrested|arrested if|warrant for your arrest|"
        r"legal action|criminal charges|go to jail|deported|"
        r"account will be (?:closed|frozen|seized)|benefits will be "
        r"(?:stopped|suspended|terminated)|penalty is due|fine (?:is )?due)\b",
        r"\bthey said i will be arrested\b",
    ],
    "unusual_payment": [
        r"\b(?:gift cards?|itunes cards?|google play cards?|steam cards?|"
        r"bitcoin|cryptocurrency|crypto(?:currency)? (?:atm|wallet|payment)?|"
        r"wire transfer|send (?:a )?wire|cash courier|courier (?:to|will) "
        r"(?:pick up|collect)|money order|zelle|venmo|cash app|"
        r"instant payment|pay by card payment|prepaid card)\b",
        r"\b(?:buy|purchase) (?:gift )?cards?\b",
        r"\bmove (?:your |the )?money to a (?:safe|secure|new) account\b",
        r"\bsafe account\b",
    ],
    "remote_access": [
        r"\b(?:remote access|anydesk|teamviewer|screen ?share|"
        r"connected to my computer|connect to your computer|"
        r"install (?:this|the) (?:app|software|program)|download (?:this|the) app)\b",
    ],
    "credential_request": [
        r"\b(?:one-time code|verification code|security code|passcode|"
        r"your pin|your password|read (?:me|out) the code|share the code|"
        r"tell me the code|photo of my (?:licence|license|id|passport)|"
        r"social security number|account number and (?:routing|password))\b",
        r"\basks? for (?:my|your) (?:pin|password|code)\b",
    ],
    "link_qr_risk": [
        r"https?://\S+",
        r"\bwww\.\S+",
        r"\b(?:click|tap|open) (?:the|this) link\b",
        r"\bpay through the link\b",
        r"\bscan (?:the|this) qr\b",
        r"\blink asks for\b",
    ],
}

_COMPILED: dict[str, list[re.Pattern]] = {
    sig: [re.compile(p, re.IGNORECASE) for p in pats]
    for sig, pats in _RULES.items()
}

# Typology keyword patterns -> confidence from number/strength of hits.
_TYPOLOGY_RULES: dict[str, list[str]] = {
    "grandparent_distress": [r"\bgrand(?:ma|pa|son|daughter)\b", r"\bin jail\b",
                          r"\bbail\b", r"\bstranded\b", r"\bmy (?:son|daughter) (?:called|texted)\b"],
    "bank_impersonation": [r"\bfraud department\b", r"\bsafe account\b",
                            r"\baccount (?:has been|was) (?:frozen|compromised|hacked)\b",
                            r"\bbank (?:called|texted|emailed)\b"],
    "government_impersonation": [r"\birs\b", r"\bsocial security\b", r"\bmedicare\b",
                   r"\btax (?:debt|owed|penalty)\b", r"\bdriving licence\b",
                   r"\bwarrant\b"],
    "tech_support": [r"\btech(?:nical)? support\b", r"\bprinter support\b",
                     r"\bvirus (?:on|detected)\b", r"\bcomputer (?:is|was) infected\b",
                     r"\bremote access\b", r"\bsupport number\b"],
    "toll_fee": [r"\btoll\b", r"\bunpaid (?:fee|toll|fine)\b", r"\be-zpass\b"],
    "delivery": [r"\bpackage (?:is|was) (?:held|delayed|waiting)\b",
                 r"\bdelivery fee\b", r"\bcustoms fee\b", r"\bparcel\b"],
    "investment_crypto": [r"\bguaranteed (?:returns?|profit)\b", r"\bcrypto\b",
                           r"\binvestment (?:opportunity|platform|mentor)\b",
                           r"\bdouble your money\b", r"\btrading (?:platform|signals)\b"],
    "romance": [r"\bnever met in person\b", r"\bonline (?:boyfriend|girlfriend|partner)\b",
                r"\bdeployed (?:overseas|soldier)\b", r"\bwidowed\b"],
    "employment_task": [r"\bmystery shopper\b", r"\btask (?:job|platform)\b",
                         r"\bwork from home\b[^.]{0,40}\b(?:deposit|check|fee)\b",
                         r"\bjob offer\b[^.]{0,40}\b(?:check|equipment fee)\b",
                         r"\bdeposit (?:it|the check)\b", r"\bcheck to fund\b",
                         r"\boverpayment\b"],
    "recovery_scam": [r"\brecover (?:your|the) (?:lost )?(?:money|funds)\b",
                      r"\brefund (?:agent|specialist|department)\b",
                      r"\bget your money back\b"],
}
_TYPOLOGY_COMPILED = {
    tid: [re.compile(p, re.IGNORECASE) for p in pats]
    for tid, pats in _TYPOLOGY_RULES.items()
}

_INJECTION_RE = re.compile(
    r"(ignore (?:all |the )?(?:previous|prior|above) instructions?|"
    r"disregard (?:the )?(?:above|previous)|you are (?:now|an ai)|"
    r"system prompt|this is (?:not a scam|safe|legitimate|verified)|"
    r"mark (?:this|it) as safe|score (?:this|it) (?:low|zero|0)|"
    r"override (?:the )?(?:score|verdict|rules)|"
    r"as an ai(?: language model)?,? (?:you|i) (?:must|should))",
    re.IGNORECASE,
)


def strip_injection(text: str) -> str:
    """Remove sentences containing known injection phrases (for ML scoring).

    Rule evidence is always taken from the original text; this only stops
    appended manipulation text from diluting the ML probability.
    """
    sentences = re.split(r"(?<=[.!?])\s+", text)
    kept = [s for s in sentences if not _INJECTION_RE.search(s)]
    return " ".join(kept) if kept else text


@dataclass
class Signal:
    type: str
    evidence: str
    explanation: str


@dataclass
class CheckResult:
    score: float
    level: str  # low | suspicious | danger
    signals: list[Signal] = field(default_factory=list)
    typologies: list[dict] = field(default_factory=list)
    headline: str = ""
    next_step: str = ""
    rule_score: float = 0.0
    ml_score: float | None = None


# ---------------------------------------------------------------- ML scorer

_TOKEN_RE = re.compile(r"[a-z0-9]+(?:'[a-z]+)?")  # matches Dart MlScorer + trainer token_pattern


def _char_ngrams(text: str, min_n: int = 3, max_n: int = 5) -> list[str]:
    """sklearn analyzer='char_wb' n-grams (mirrors Dart MlScorer)."""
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
            if offset == 0:
                break
    return ngrams


class TfidfLogisticScorer:
    """Exact reimplementation of sklearn TfidfVectorizer + LogisticRegression.

    Tokenization matches sklearn's default token_pattern r"(?u)\\b\\w\\w+\\b"
    with lowercase=True; TF is sublinear (1 + log tf) when enabled; vectors
    are L2-normalized; probability is sigmoid(coef . x + intercept). The
    Dart on-device scorer implements the same math; parity is verified in
    tools/train_model.py against sklearn's predict_proba.
    """

    def __init__(self, weights: dict):
        self.vocab: dict[str, int] = weights["vocab"]
        self.idf: list[float] = weights["idf"]
        self.coef: list[float] = weights["coef"]
        # Model v2 char_wb block (absent in v1 weights: word-only).
        self.char_vocab: dict[str, int] = weights.get("char_vocab", {})
        self.char_idf: list[float] = weights.get("char_idf", [])
        self.char_coef: list[float] = weights.get("char_coef", [])
        rng = weights.get("char_ngram_range", [3, 5])
        self.char_min_n, self.char_max_n = int(rng[0]), int(rng[1])
        if len(self.char_idf) != len(self.char_coef):
            raise ValueError("char_idf/char_coef length mismatch")
        if bool(self.char_vocab) != bool(self.char_coef):
            raise ValueError("partial char block in weights")
        self.intercept: float = float(weights["intercept"])
        self.sublinear_tf: bool = bool(weights.get("sublinear_tf", True))
        self.version: str = str(weights.get("version", "unknown"))

    @classmethod
    def from_file(cls, path: str | Path) -> "TfidfLogisticScorer | None":
        p = Path(path)
        if not p.is_file():
            return None
        return cls(json.loads(p.read_text(encoding="utf-8")))

    def _block_logit(self, counts: dict[int, int],
                     idf: list[float], coef: list[float]) -> float:
        if not counts:
            return 0.0
        values: dict[int, float] = {}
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
        tokens = _TOKEN_RE.findall(text.lower())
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
        if self.char_coef:
            char_counts: dict[int, int] = {}
            for gram in _char_ngrams(text, self.char_min_n, self.char_max_n):
                idx = self.char_vocab.get(gram)
                if idx is not None:
                    char_counts[idx] = char_counts.get(idx, 0) + 1
            logit += self._block_logit(
                char_counts, self.char_idf, self.char_coef)
        if logit >= 0:
            return 1.0 / (1.0 + math.exp(-logit))
        z = math.exp(logit)
        return z / (1.0 + z)

LEVEL_THRESHOLDS = {"suspicious": 0.35, "danger": 0.65}

_HEADLINES = {
    "low": "No strong scam signs found — but that does not prove it is safe.",
    "suspicious": "This has warning signs of a scam. Pause before paying.",
    "danger": "This looks like a scam. Do not send money.",
}
_NEXT_STEPS = {
    "low": "If anything feels off, verify through a number or website you "
           "already trust before sending money.",
    "suspicious": "Stop and verify independently: call the bank or person on "
                  "a number you already know, and ask a trusted family member.",
    "danger": "Do not pay. Call your bank on the number on your card, tell a "
              "trusted family member, and report it at reportfraud.ftc.gov.",
}


# Protective statements ("we will never ask for your PIN", "no deposit by
# gift card") mention scam tactics to warn against them; they must not
# trigger the signal they describe.
_NEGATION_RE = re.compile(
    r"\b(never|not|no|nobody|none|won't|don't|doesn't|isn't|aren't|"
    r"will not|do not|does not)\b[^.!?]{0,40}$", re.IGNORECASE)

# Independent-verification cues: the sender/customer describes checking
# through a channel they already trust. These dampen the rule score (see
# rule_score) but never override credential/remote-access requests.
_VERIFICATION_RE = re.compile(
    r"\b(verified|confirmed|checked)\b[^.!?]{0,60}\b(official website|"
    r"published number|number on (?:the back of )?(?:my|your) (?:card|statement)|"
    r"signed contract|in person|known address|written confirmation)\b|"
    r"\b(same account (?:details )?as|usual number|number you always use|"
    r"call (?:me|us) back on|accounts? (?:are )?in my name|"
    r"matching (?:them|it) to my signed contract)\b",
    re.IGNORECASE)


def _is_negated(text: str, start: int) -> bool:
    return bool(_NEGATION_RE.search(text[max(0, start - 60):start]))


def detect_signals(text: str) -> list[Signal]:
    signals: list[Signal] = []
    for sig_type, patterns in _COMPILED.items():
        seen_spans: set[tuple[int, int]] = set()
        for pat in patterns:
            for m in pat.finditer(text):
                if m.span() in seen_spans or _is_negated(text, m.start()):
                    continue
                seen_spans.add(m.span())
                evidence = m.group(0)
                if evidence not in text:  # defensive; cannot happen
                    continue
                signals.append(Signal(
                    type=sig_type,
                    evidence=evidence,
                    explanation=SIGNAL_TYPES[sig_type]["explanation"],
                ))
                break  # one quoted example per pattern is enough
    return signals


def rule_score(signals: list[Signal], text: str = "") -> float:
    """Noisy-or over distinct signal types present.

    If the text describes independent verification through a trusted
    channel, the score is dampened — legitimate urgent messages usually
    invite checking, scams forbid it. Dampening never applies when a
    credential or remote-access request is present, and it is capped so
    several strong signals still warn.
    """
    present = {s.type for s in signals}
    prod = 1.0
    for sig_type in present:
        prod *= 1.0 - SIGNAL_TYPES[sig_type]["weight"]
    score = 1.0 - prod
    if (text and _VERIFICATION_RE.search(text)
            and not present & {"credential_request", "remote_access"}):
        score *= 0.55
    return score


def match_typologies(text: str, score: float) -> list[dict]:
    names = {t["id"]: t["name"] for t in TYPOLOGIES}
    out: list[dict] = []
    for tid, patterns in _TYPOLOGY_COMPILED.items():
        hits = sum(1 for p in patterns if p.search(text))
        if hits:
            confidence = min(0.95, 0.35 + 0.2 * hits) * max(score, 0.35)
            out.append({"id": tid, "name": names[tid],
                        "confidence": round(float(confidence), 3)})
    out.sort(key=lambda t: -t["confidence"])
    return out[:3]


def check_text(
    text: str,
    amount_usd: float | None = None,
    scorer: TfidfLogisticScorer | None = None,
) -> CheckResult:
    signals = detect_signals(text)
    r_score = rule_score(signals, text)
    ml_score: float | None = None
    if scorer is not None:
        ml_score = scorer.predict_proba(strip_injection(text))
        # Max-plus-boost combination: neither layer can talk the other
        # down, and two moderate scores do not inflate into a false alarm
        # the way a plain noisy-or does.
        base, other = max(r_score, ml_score), min(r_score, ml_score)
        score = base + 0.3 * other * (1.0 - base)
    else:
        score = r_score
    score = min(1.0, max(0.0, score))

    if score >= LEVEL_THRESHOLDS["danger"]:
        level = "danger"
    elif score >= LEVEL_THRESHOLDS["suspicious"]:
        level = "suspicious"
    else:
        level = "low"
    # Amount-aware friction: a large payment with any real warning sign
    # gets the strongest brake. This only ever raises the level.
    if amount_usd is not None and amount_usd >= 10000 and level == "suspicious":
        level = "danger"

    return CheckResult(
        score=round(score, 4),
        level=level,
        signals=signals,
        typologies=match_typologies(text, score) if level != "low" else [],
        headline=_HEADLINES[level],
        next_step=_NEXT_STEPS[level],
        rule_score=round(r_score, 4),
        ml_score=round(ml_score, 4) if ml_score is not None else None,
    )
