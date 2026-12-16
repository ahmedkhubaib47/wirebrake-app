# WireBrake data cards

No scraped private data, no employer data, and no real victim messages
are used anywhere in WireBrake. Raw downloads are gitignored
(`data/.gitignore`); only derived artifacts (weights, metrics, synthetic
hard negatives) are committed.

## 1. BankScamBench (synthetic benchmark)

- **What:** 480 synthetic conversations (336 scam / 144 control), three
  customer-POV turns each, across 8 scam typologies and 6 legitimate
  control types, with difficulty tiers and a held-out-template split
  (92 rows) that training never touches.
- **Provenance:** Ahmed Khubaib's own research benchmark, generated
  deterministically from authored templates (seed 20261215). See that
  repo's `data/DATA_CARD.md` for full composition and limitations.
- **License:** same repository family / author's own work; synthetic,
  contains no real personal data or institution names.
- **Use here:** training (`in_template`, 388 rows, text = joined turns)
  and evaluation (held-out templates; full set reported only with a
  training-contamination warning).
- **Limitations:** templated language is far more separable than real
  conversations; customer-POV descriptions differ from raw scammer
  messages; single-author labels; synthetic loss amounts.

## 2. UCI SMS Spam Collection (real SMS)

- **What:** 5,574 real SMS messages labeled spam (747) / ham (4,827),
  collected for mobile-spam research.
- **Provenance:** Almeida, Gómez Hidalgo & Yamakami; UCI Machine
  Learning Repository, dataset 228. Downloaded 2026-12-16 from
  `https://archive.ics.uci.edu/static/public/228/sms+spam+collection.zip`
  into gitignored `data/raw/` by `tools/train_model.py`.
- **License:** UCI ML Repository terms — free for research/educational
  use with citation of the creators and the repository. The raw corpus
  is **not redistributed** in this repo; only model weights derived
  from it are committed.
- **Use here:** stratified 80/20 split (seed 20261216): 4,459 train /
  1,115 test. Spam is treated as the positive class.
- **Limitations:** 2011-era, largely UK English; labels marketing spam,
  not elder-targeted fraud; short texts unlike multi-turn scam
  conversations.

## 3. WireBrake hard negatives (synthetic)

- **What:** 240 legitimate-but-urgent messages (real family emergencies
  with callback verification, genuine bank fraud alerts that ask for no
  code/link, deadlines, large verified payments, surprise-party secrecy)
  from 24 authored template families × 10 slot combinations.
- **Provenance:** generated deterministically by
  `tools/hard_negatives.py`; committed as `data/hard_negatives.jsonl`,
  every record labeled `synthetic: true`. 16 families (160 rows) train;
  8 eval-only families (80 rows) never train.
- **License:** author's own synthetic data, same terms as this repo.
- **Use here:** false-alarm control in training and evaluation.
- **Limitations:** written by the same author as the detection rules,
  so performance on them overstates performance on real family
  messages. They are a floor test, not evidence of field false-alarm
  rates.

## What is deliberately not used

- No real victim messages or call recordings.
- No scraped private data, no employer/partner data.
- No phishing-URL feeds in v1 training (link risk is rule-based).
