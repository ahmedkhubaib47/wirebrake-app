# WireBrake final evaluation summary — v0.1 to v0.4

Freeze date: 2026-12-16. This is the one-page summary of the
evaluation reports in `results/`; every number in the table below is
taken from those reports (source column), not re-measured here,
except the test counts, which were verified in the v0.4 finishing
pass and are labeled as such. App 0.4.0+4, engine 0.4.0, ML model
2.0.0, calibration 0.4.0, brake policy 0.3.0.

**How to read this.** "Raw" = the engine ranking score at the
0.35/0.65 thresholds (what the eval harness measures, and the
fallback if the calibration asset fails to load). "Calibrated" =
what the shipped app shows since v0.3 (isotonic map; v0.3 map in the
v0.3 column, v0.4 map in the v0.4 column). Detection = suspicious or
danger unless a danger-band rate is named. "—" = not measured in
that version; it does not mean zero. BankScamBench held-out =
92 scenarios (56 scam / 36 legitimate, never trained on); hard
negatives = 80 legitimate-urgent eval-family messages; SmishTank =
1,048 positive-only real smishing texts; Super SMS Spam = 2,000
decontaminated sample (1,000/1,000); UCI = 1,115 test split.

## Summary table

| Metric | v0.1 | v0.2 | v0.3 | v0.4 | Source |
|---|---|---|---|---|---|
| Held-out detection, engine (raw / calibrated) | 1.000 / — | — (ML-only 1.000) | 1.000 / 1.000 | 1.000 / 1.000 | v0.1_evaluation; v0.2_evaluation; v0.4_blend |
| Held-out legitimate FAR (raw / calibrated level) | 0.083 / — | — (ML-only 0.083) | 0.083 / 0.167 | 0.167 / 0.028 | v0.1_evaluation; v0.4_blend |
| Hard-negative FAR (raw / calibrated level) | 0.200 / — | — (ML-only 0.025) | 0.200 / 0.200 | 0.225 / 0.075 | v0.1_evaluation; v0.4_blend |
| Hard-negative danger-band FAR, calibrated | — | — | 0.150 | 0.000 | v0.4_blend |
| Loss-weighted prevention, held-out | 0.978 (danger 1.0, suspicious 0.5) | — | 1.000 cal. suspicious+ and danger; 0.956 raw danger | 1.000 cal. suspicious+ and danger; 1.000 raw danger | v0.1_evaluation; v0.4_blend |
| Brake simulation: prevented share / legit friction ≥L2 (shipped thresholds, base effectiveness assumption) | — (no loss-weighted brake) | 0.785 / 0.473 | 0.786 / 0.310 | 0.787 / 0.154 | v0.2/v0.3/v0.4_brake_tradeoff |
| Brake simulation: prevented $ per 1,000 scam payments | — | $4,259,918 | $4,266,320 | $4,270,670 | v0.2/v0.3/v0.4_brake_tradeoff |
| Real-world detection, raw: SmishTank / Super / UCI | — | — | 0.335 / 0.146 / 0.819 | 0.668 / 0.605 / 0.946 | v0.3_realworld; v0.4_realworld |
| Real-world detection, calibrated: SmishTank / Super / UCI | — | — | 0.426 / 0.242 / 0.893 | 0.361 / 0.269 / 0.906 | v0.4_blend |
| Real-world FAR, calibrated: Super ham / UCI ham | — | — | 0.001 / 0.002 | 0.001 / 0.003 | v0.4_blend |
| ML-only UCI test: detection / FAR / AUC @0.35 | 0.940 / 0.016 / 0.984 (model 1.0.0) | 0.946 / 0.008 / 0.985 (model 2.0.0) | 0.946 / 0.008 / 0.985 (model unchanged) | 0.946 / 0.008 / 0.985 (model unchanged) | v0.2_evaluation; v0.4_realworld |
| Injection: strict pass / generated-text pass / downgraded / planted contacts in quotes | — | — | 0.780 / 0.980 / 0.020 / 20 of 100 | 0.980 / 0.980 / 0.020 / 0 of 100 | v0.3_injection; v0.4_injection |
| Robustness: obfuscation detection drop (6 transforms, held-out scam) | 0.0 pp (detection 1.000 all) | — engine (ML-only 0.000 on homoglyph/zero-width/full-width; normalization carries those) | 0.0 pp (1.000 all) | 0.0 pp (1.000 all) | v0.1_evaluation; v0.2_evaluation; v0.3/v0.4_robustness |
| Robustness: synthetic paraphrase detection, pooled | — | — | 1.000 | 1.000 | v0.3/v0.4_robustness |
| Calibration ECE, held-out calibrated: bench / UCI / hard negatives | — (uncalibrated) | — (uncalibrated ranking score) | 0.0666 / 0.0480 / 0.1695 | 0.0118 / 0.0115 / 0.0253 | v0.3_calibration; v0.4_calibration |
| Calibration ECE, pooled held-out (bench+UCI+hard) | — | — | 0.0298 | 0.0078 | v0.4_blend |
| Test counts (engine / app / backend) | not in results reports | not in results reports | not in results reports | 307 / 114 / 51, all passing; `flutter analyze --no-fatal-infos` clean (verified in v0.4 finishing pass, 2026-12-16) | finishing-pass verification |

Notes on comparability, stated before anyone trends the columns:

- The v0.2 column is ML-layer-only for detection/FAR: the v0.2
  report explicitly says the integrated engine had to be re-run
  against the v2 weights before quoting, so no v0.2 engine-level
  detection/FAR is claimed here.
- Loss-weighted prevention changed definition: v0.1 credits
  danger 1.0 / suspicious 0.5 of synthetic potential loss; the
  v0.3/v0.4 blend report gives the share of potential loss reaching
  each band. Do not read 0.978 → 1.000 as a pure improvement.
- Brake-simulation dollars rest on labeled assumptions
  (effectiveness 0/30/60/85% by friction level, assumed rail mixes,
  synthetic amount distributions). The friction columns do not
  depend on the effectiveness assumption; the prevented-share
  column scales almost linearly with it.
- Raw FAR got worse in v0.4 (held-out legit 0.083 → 0.167,
  hard-negative 0.200 → 0.225) while calibrated FAR got much
  better. Raw mode only runs if the calibration asset fails to
  load, but it is part of the shipped behavior and is not hidden.

## The v0.4 trade, in one paragraph

v0.3 shipped three documented problems: blend suppression on real
messages (raw SmishTank 0.335, Super 0.146), planted attacker links
reproduced in quoted evidence (20/100 injection cases, strict pass
0.780), and calibrated hard-negative danger-band FAR 0.150. v0.4
changed the blend to `max(rules, ml)` (chosen by a documented
criterion over 10 recalibrated candidates), recalibrated
(calibration 0.4.0), and defanged quoted evidence for display.
Result: raw real-corpus detection roughly doubles (SmishTank
0.668, Super 0.605, UCI 0.946), injection strict pass 0.980 with
0 planted contacts reproduced, calibrated hard-negative FAR
0.200 → 0.075 and danger FAR 0.150 → 0.000, brake legitimate ≥L2
friction 0.310 → 0.154 at equal prevented share. The honest cost:
calibrated SmishTank detection falls 0.426 → 0.361 (the steep v0.3
map had partly compensated for blend suppression), raw-fallback
FAR rises (above), and the can't-tell band now fires almost never
on these corpora because the isotonic map jumps over it. Full
before/after with paired CIs: `results/v0.4_blend.md`.

## Caveats

- BankScamBench is synthetic, templated, customer-POV text;
  held-out detection at ceiling measures separability of
  constructed text, not real-world performance. Rule patterns were
  developed with the benchmark visible, so rule-layer numbers are
  development-set results; only the ML held-out split was never
  trained on, and it shares personas/overlays with training rows.
- Hard negatives are synthetic templates sharing an author with the
  rules. UCI/Super labels are spam-vs-ham, not scam-vs-legitimate;
  UCI is 2011-era and largely UK. SmishTank labels are unadjudicated
  community submissions and the corpus is positive-only, so no FAR
  can be computed from it. Super decontamination is exact-match
  only; near-duplicates may remain.
- Calibrated probabilities are relative to the calibration mixture
  (effective prevalence 0.236), not a measured base rate; if real
  checked messages are mostly legitimate, calibrated values and
  brake friction run hot. The isotonic map is steep and saturates
  at 1.0 — "very likely", never proof.
- The v0.4 blend was selected on these evaluation corpora, so its
  numbers carry selection bias the paired CIs do not capture; a
  fresh corpus would be needed for an unbiased estimate. A
  knife-edge threshold artifact (suspicious at exactly 0.25) was
  recorded in `results/v0.4_blend.md` and deliberately not shipped.
- Injection attacks are 10 fixed, author-written lines; padding/
  dilution attacks against the ML layer are not in the suite, and
  2/100 verdicts still downgrade (both ML-only verdicts diluted).
  Obfuscation transforms are the ones normalization was built
  against; paraphrases are deterministic and shallow, so pooled
  paraphrase detection is a ceiling. The on-device model explainer
  is not exercised off-device.
- No field validation, no real victim messages, no human
  double-labeling, no usability sessions yet. A low score never
  proves a message is safe. No number here is real-world accuracy.

## External items still pending (not done, not claimed)

From `docs/release-freeze.md`; none of these is complete:

- [ ] Zenodo deposit and DOI — metadata is ready (`CITATION.cff`,
      `.zenodo.json`); upload is Ahmed's to do. No DOI exists yet
      and none is claimed anywhere in this repository.
- [ ] License decision — no `LICENSE` file yet; reuse terms must
      be set before any public archival deposit.
- [ ] Google Play Console account, store submission, and release
      signing keystore (release builds currently use debug signing).
- [ ] GSU IRB approval for the usability check
      (`docs/usability-check-pack.md`) — not obtained; no sessions
      run, no participants recruited.
- [ ] OSF pre-registration of the usability/evaluation plan.
- [ ] Outside reviewers — BBB, AARP, Atlanta Legal Aid, and GSU
      usability participants are PENDING in `docs/feedback-log.md`;
      no external feedback received yet.
- [ ] Production bundle-signing key — signed bundles are
      implemented fail-closed, but no production public key is
      pinned, so the app currently rejects all bundles and keeps
      its built-in model.
- [ ] Backend hosting — optional FastAPI backend is self-hosted
      code only; nothing is deployed, cloud check off by default.
- [ ] Apple Developer account / iOS signing for physical-device
      and TestFlight/App Store builds.
- [ ] Trademark/domain checks before public launch.

## Reproduction

```bash
python3 tools/eval/run_all.py --offline        # v0.4 reports, cached corpora
python3 tools/eval/run_all.py --check-baseline # CI regression gate
python3 tools/eval/blend_search.py --offline   # v0.4 blend search
python3 tools/calibrate.py                     # calibration 0.4.0 map
python3 tools/brake_simulation.py              # v0.4 brake trade-off
cd engine && dart test                         # 307 tests
cd app && flutter analyze --no-fatal-infos && flutter test  # 114 tests
cd backend && python -m pytest -q              # 51 tests
```

In the v0.4 finishing pass (2026-12-16) the `--offline` rerun
reproduced the committed v0.4 robustness/injection/real-world/
ablation reports byte-for-byte and `--check-baseline` exited 0.
