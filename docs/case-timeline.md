# Case timeline

A single message can look harmless. The pattern across messages from the
same sender — first contact, trust building, a crisis or a too-good
opportunity, a payment request, secrecy and urgency, and sometimes a
"recovery" offer after money is lost — is itself a warning sign. The case
timeline (`engine/lib/src/case.dart`, app feature `features/case/`) lets a
person keep the messages from one sender in one place, on the device only,
and see where the story turned.

## Stages

Each message is labeled with the stage it most resembles. Later, more
dangerous stages win ties (a message that builds trust *and* asks for
payment is a payment request); recovery offers are checked first because
they often also mention payment but mean something different.

| Stage | Plain words in the app | Main cues |
|---|---|---|
| `firstContact` | First contact | Impersonation hit, greeting / "new number" cues, or no stronger cue |
| `trustBuilding` | Building trust | Romance typology, affection / "trust me" / small-test / profit-screenshot cues |
| `crisisOrOpportunity` | Crisis or big opportunity | Emergency or authority hit, investment/employment typology, guaranteed-returns / prize / job cues |
| `paymentRequest` | Asking for payment | Money, unusual-payment, credential, or remote-access hit; risky link with an amount |
| `secrecyOrUrgency` | Secrecy or rushing you | Secrecy, urgency, or isolation hit |
| `recoveryOffer` | Offer to recover lost money | Recovery typology, "recover your money / lost funds" cues |

Stage detection reads the engine's hits and typologies plus fixed text
cues matched on both the original and the normalized text, so simple
obfuscation does not hide a stage. The taxonomy is fixed in code; message
text cannot add or rename a stage.

## Case score

```
caseScore   = clamp(decayedMax + bonus, 0, 0.99)
decayedMax  = max over messages of score * decayFactor(date, now)
decayFactor = 0.5 + 0.5 * exp(-ageDays / 60)     (1.0 today, ~0.90 at
              two weeks, ~0.68 at two months, ~0.53 at six months)
bonus       = min(0.25, 0.03 * (orderedStageCount - 1))
```

`orderedStageCount` is the longest run of *distinct* stages appearing in
canonical order (the table order above) inside a single 14-day window.
Out-of-order stages, repeated stages, and stages spread over months earn
nothing: an ordinary long conversation touches several of these themes
without being a scam unfolding. Old messages fade toward half weight but
never to zero — an old scam message is still evidence, just weaker
evidence about *now*.

The analysis also reports `firstRedIndex` (the first message that scored
danger, ≥ 0.65, on its own — "where it turned red") and the stage
sequence with consecutive repeats collapsed. Levels use the engine's
usual thresholds: danger ≥ 0.65, suspicious ≥ 0.35.

## Tuning the bonus

`engine/tool/tune_case.dart` evaluates a bonus grid on BankScamBench
(`../bank-scam-bench/data/full_scenarios.jsonl`, the path
`tools/train_model.py` uses). Each scenario's 3 turns become one case,
dated one day apart and scored as of the last turn, so decay is ~1 and
the 14-day window is satisfied by construction. The engine is rules-only
(no ML scorer), so the bonus is tuned against the fixed warning-sign
layer alone. Headline numbers use the `held_out_template` split (92
cases: 56 scam, 36 control) — the split the ML layer never trained on.

Held-out results (detection / false alarm at the danger and suspicious
thresholds):

| Bonus/step | AUC | Detection @0.65 | False alarm @0.65 | Detection @0.35 | False alarm @0.35 |
|---|---|---|---|---|---|
| 0.00 | 0.988 | 0.304 | 0.000 | 0.839 | 0.000 |
| 0.01 | 0.988 | 0.304 | 0.000 | 0.839 | 0.000 |
| 0.02 | 0.988 | 0.304 | 0.000 | 0.893 | 0.000 |
| **0.03** | **0.988** | **0.321** | **0.000** | **0.893** | **0.000** |
| 0.04 | 0.982 | 0.357 | 0.000 | 0.893 | 0.000 |
| 0.05 | 0.982 | 0.357 | 0.000 | 0.911 | 0.000 |
| 0.06 | 0.979 | 0.357 | 0.000 | 0.911 | 0.000 |
| 0.08 | 0.973 | 0.411 | 0.000 | 0.911 | 0.000 |
| 0.10 | 0.970 | 0.411 | 0.000 | 0.911 | 0.167 |
| 0.15 | 0.967 | 0.571 | 0.000 | 0.946 | 0.333 |
| 0.20 | 0.955 | 0.643 | 0.000 | 0.946 | 0.333 |

The curve: AUC is flat at 0.988 from 0.00 to 0.03, then declines
monotonically as the bonus starts lifting control cases too (mean bonus
at 0.03 is 0.026 for scam cases vs 0.013 for controls; ordered runs of
2+ stages occur in 49/56 scam vs 16/36 control held-out cases).
**Chosen: 0.03 per step** — the largest bonus in the flat-AUC region,
where detection at both thresholds improves over no bonus (+1.7 points
at danger, +5.4 points at suspicious) with zero added false alarms.
Larger bonuses buy more danger-threshold detection but at a real AUC
cost, and from 0.10 they push controls over the suspicious line. The
in-template split (388 cases) shows the same shape: AUC flat at 0.987
through 0.20, false alarms at 0.35 appearing from 0.10.

## Limits of this evidence

- Bench turns are customer-POV narration ("The person who answered
  connected to my computer and now wants $1,500…"), not the scammer's
  actual messages. Stage labels describe narrated events.
- Bench cases have no real dates; the one-day spacing and 14-day window
  are assumed, not observed. Decay and window behavior are untested by
  this tuning.
- With 3 turns, no bench case produces an ordered run longer than 2, so
  the tuning only directly supports the first bonus step. Longer real
  sequences extrapolate linearly (a full 6-stage run adds 0.15), with
  the 0.25 cap as a guard. Treat the per-step value as a starting
  assumption to revisit with real multi-message data.
- A case score is still just a warning-sign summary. A low case score
  does not prove a conversation is safe.

## Privacy

Case messages are stored only on the device, in secure storage as JSON
(`features/case/case_store.dart`), never uploaded, and the whole case
can be deleted with one tap (with confirmation). This is the one place
the app keeps message text at the user's explicit request, because a
timeline without the messages is not useful; the checker and
conversation screens still store nothing.
