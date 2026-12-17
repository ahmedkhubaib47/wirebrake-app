"""Brake policy trade-off simulation (v0.2).

Question: across friction-threshold choices, how many scam dollars
does the loss-weighted brake prevent, and how much friction does it
put on legitimate payments?

Setup (every invented number is labeled an assumption, in the output
report as well as here):

- Scenarios: BankScamBench `held_out_template` only (never trained
  on). Each scenario's scam probability is the shipped ML model's
  score for its text (data/model_weights.json via tools/json_scorer).
  The ML score is an uncalibrated ranking score; the simulation
  inherits that limitation.
- Amounts: drawn per replicate from a lognormal fitted to the
  held-out set — scam amounts to `potential_loss_usd`, legitimate
  amounts to `transaction_amount_usd` — clipped to [$25, $250,000].
  ASSUMPTION: the synthetic benchmark's amount distribution stands
  in for real payment amounts; it is heavy-tailed by construction.
- Rails: drawn from assumed mixes (scammers steer to hard-to-reverse
  rails; legitimate payments mostly use reversible ones). ASSUMPTION,
  not measured: scam {wire .25, p2p .20, giftCard .20, crypto .15,
  cashCourier .10, check .05, creditCard .05}; legitimate
  {creditCard .35, p2p .25, wire .15, check .15, other .05,
  giftCard .03, crypto .02}. Irreversibility weights come from
  data/brake_policy.json (themselves starting assumptions).
- Effectiveness: friction level L prevents an assumed share of the
  otherwise-unrecoverable loss: L0 0, L1 0.30, L2 0.60, L3 0.85, with
  low/high sensitivity variants. ASSUMPTION — no field data exists;
  this is the single most consequential invented number.
- Friction cost: assumed active minutes per level [0, 1, 10, 30]
  (delay/annoyance excluded).
- Policies: the shipped expected-loss thresholds from
  data/brake_policy.json scaled by factors from 0.03x to 100x.
  Common random numbers: every policy sees identical draws, so
  differences are policy, not sampling noise. Seed fixed.
- Uncertainty: cluster bootstrap over scenarios (replicates of one
  scenario share its text/probability, so scenarios are resampled,
  not replicates) for the shipped policy's headline numbers.

Outputs: results/v0.2_brake_tradeoff.md and .csv (plot data).

Usage:
    python tools/brake_simulation.py [--bench PATH] [--replicates N]
"""

from __future__ import annotations

import argparse
import csv
import json
import sys
from pathlib import Path

import numpy as np

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO / "tools"))
from json_scorer import JsonScorer  # noqa: E402
from train_model import load_bench  # noqa: E402

SEED = 20261216
DEFAULT_REPLICATES = 500
AMOUNT_CLIP = (25.0, 250_000.0)
SCAM_RAIL_MIX = {"wire": 0.25, "p2p": 0.20, "giftCard": 0.20,
                 "crypto": 0.15, "cashCourier": 0.10, "check": 0.05,
                 "creditCard": 0.05}
LEGIT_RAIL_MIX = {"creditCard": 0.35, "p2p": 0.25, "wire": 0.15,
                  "check": 0.15, "other": 0.05, "giftCard": 0.03,
                  "crypto": 0.02}
EFFECTIVENESS = {
    "low": np.array([0.0, 0.15, 0.35, 0.60]),
    "base": np.array([0.0, 0.30, 0.60, 0.85]),
    "high": np.array([0.0, 0.45, 0.75, 0.95]),
}
FRICTION_MINUTES = np.array([0.0, 1.0, 10.0, 30.0])
THRESHOLD_SCALES = [0.03, 0.1, 0.3, 1.0, 3.0, 10.0, 30.0, 100.0]


def fit_lognormal(amounts: np.ndarray) -> tuple[float, float]:
    """(mu, sigma) of log(amount) over positive amounts."""
    logs = np.log(amounts[amounts > 0])
    return float(logs.mean()), float(logs.std(ddof=1))


def draw_amounts(rng, mu, sigma, shape) -> np.ndarray:
    return np.clip(rng.lognormal(mu, sigma, shape), *AMOUNT_CLIP)


def draw_rails(rng, mix: dict, weights: dict, shape) -> np.ndarray:
    """Irreversibility weights for rails drawn from the assumed mix."""
    rails = list(mix)
    probs = np.array([mix[r] for r in rails])
    probs = probs / probs.sum()
    idx = rng.choice(len(rails), size=shape, p=probs)
    weight_by_rail = np.array([weights[r] for r in rails])
    return weight_by_rail[idx]


def levels_for(expected_loss: np.ndarray,
               thresholds: np.ndarray) -> np.ndarray:
    level = np.zeros(expected_loss.shape, dtype=int)
    for thr in thresholds:
        level += (expected_loss >= thr).astype(int)
    return level


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--bench", type=Path,
                    default=REPO.parent / "bank-scam-bench" / "data"
                    / "full_scenarios.jsonl")
    ap.add_argument("--replicates", type=int, default=DEFAULT_REPLICATES)
    args = ap.parse_args()
    rng = np.random.default_rng(SEED)
    R = args.replicates

    policy = json.loads(
        (REPO / "data" / "brake_policy.json").read_text(encoding="utf-8"))
    weights = policy["rail_irreversibility"]
    base_thresholds = np.array(policy["expected_loss_thresholds_usd"],
                               dtype=float)
    scorer = JsonScorer.from_file(REPO / "data" / "model_weights.json")
    if scorer is None:
        print("model weights missing; run tools/train_model.py first")
        return 1

    bench = load_bench(args.bench)
    held = [r for r in bench if r["split"] == "held_out_template"]
    scam = [r for r in held if r["label"] == 1]
    legit = [r for r in held if r["label"] == 0]
    print(f"held-out scenarios: {len(scam)} scam, {len(legit)} legitimate")

    groups = {}
    for name, rows, mix, amount_key in (
            ("scam", scam, SCAM_RAIL_MIX, "potential_loss_usd"),
            ("legit", legit, LEGIT_RAIL_MIX, "transaction_amount_usd")):
        probs = np.array([scorer.predict_proba(r["text"]) for r in rows])
        amounts_obs = np.array([r[amount_key] for r in rows], dtype=float)
        mu, sigma = fit_lognormal(amounts_obs)
        shape = (len(rows), R)
        amounts = draw_amounts(rng, mu, sigma, shape)
        irrev = draw_rails(rng, mix, weights, shape)
        groups[name] = {
            "rows": rows, "probs": probs, "mu": mu, "sigma": sigma,
            "amounts": amounts, "irrev": irrev,
            "expected_loss": probs[:, None] * amounts * irrev,
            "preventable": amounts * irrev,  # unrecoverable share
        }
        print(f"{name}: ML prob median {np.median(probs):.3f}, "
              f"amount lognormal mu={mu:.2f} sigma={sigma:.2f} "
              f"(median ${np.exp(mu):,.0f}), drawn amount median "
              f"${np.median(amounts):,.0f}")

    # Policy sweep with common random numbers.
    sweep = []
    for scale in THRESHOLD_SCALES:
        thresholds = base_thresholds * scale
        row = {"scale": scale, "thresholds": thresholds}
        for name in ("scam", "legit"):
            g = groups[name]
            level = levels_for(g["expected_loss"], thresholds)
            row[f"{name}_level"] = level
            row[f"{name}_level_shares"] = [
                float((level == lv).mean()) for lv in range(4)]
        scam_level = row["scam_level"]
        preventable = groups["scam"]["preventable"]
        for eff_name, eff in EFFECTIVENESS.items():
            prevented = preventable * eff[scam_level]
            row[f"prevented_share_{eff_name}"] = float(
                prevented.sum() / preventable.sum())
            row[f"prevented_per_1000_{eff_name}"] = float(
                prevented.mean() * 1000)
        legit_level = row["legit_level"]
        row["legit_friction_ge1"] = float((legit_level >= 1).mean())
        row["legit_friction_ge2"] = float((legit_level >= 2).mean())
        row["legit_friction_ge3"] = float((legit_level >= 3).mean())
        row["legit_mean_minutes"] = float(
            FRICTION_MINUTES[legit_level].mean())
        row["gross_preventable_per_1000"] = float(preventable.mean() * 1000)
        sweep.append(row)
        print(f"scale {scale:g}x thr {thresholds}: prevented "
              f"{row['prevented_share_base']:.3f} of preventable "
              f"(${row['prevented_per_1000_base']:,.0f}/1000 scam), "
              f"legit friction>=1 {row['legit_friction_ge1']:.3f} "
              f">=2 {row['legit_friction_ge2']:.3f}")

    shipped = next(r for r in sweep if r["scale"] == 1.0)

    # Cluster bootstrap (resample scenarios) for shipped-policy CIs.
    boot_rng = np.random.default_rng(SEED)
    n_boot = 2000
    scam_prev_per_scenario = (
        groups["scam"]["preventable"]
        * EFFECTIVENESS["base"][shipped["scam_level"]]).sum(axis=1)
    scam_gross_per_scenario = groups["scam"]["preventable"].sum(axis=1)
    legit_fric_per_scenario = (shipped["legit_level"] >= 1).mean(axis=1)
    legit_fric2_per_scenario = (shipped["legit_level"] >= 2).mean(axis=1)
    boot_share, boot_fric, boot_fric2 = [], [], []
    for _ in range(n_boot):
        idx = boot_rng.integers(0, len(scam), len(scam))
        boot_share.append(scam_prev_per_scenario[idx].sum()
                          / scam_gross_per_scenario[idx].sum())
        jdx = boot_rng.integers(0, len(legit), len(legit))
        boot_fric.append(legit_fric_per_scenario[jdx].mean())
        boot_fric2.append(legit_fric2_per_scenario[jdx].mean())

    def ci(vals) -> tuple[float, float]:
        return (float(np.percentile(vals, 2.5)),
                float(np.percentile(vals, 97.5)))

    shipped_ci = {
        "prevented_share": ci(boot_share),
        "legit_friction_ge1": ci(boot_fric),
        "legit_friction_ge2": ci(boot_fric2),
    }

    # Deterministic grounding check: shipped policy on the actual
    # held-out amounts, rail unknown (weight from policy).
    unknown_w = weights["unknown"]
    actual = {}
    for name, rows, key in (("scam", scam, "potential_loss_usd"),
                            ("legit", legit, "transaction_amount_usd")):
        probs = groups[name]["probs"]
        amounts = np.array([r[key] for r in rows], dtype=float)
        level = levels_for(probs * amounts * unknown_w, base_thresholds)
        actual[name] = [float((level == lv).mean()) for lv in range(4)]

    write_csv(sweep)
    write_md(groups, sweep, shipped, shipped_ci, actual, policy, R)
    return 0


def write_csv(sweep: list[dict]) -> None:
    path = REPO / "results" / "v0.2_brake_tradeoff.csv"
    fields = ["threshold_scale", "thr_level1_usd", "thr_level2_usd",
              "thr_level3_usd", "gross_preventable_per_1000_scam_usd",
              "prevented_per_1000_scam_usd_base",
              "prevented_share_base", "prevented_share_low",
              "prevented_share_high",
              "legit_friction_rate_ge1", "legit_friction_rate_ge2",
              "legit_friction_rate_ge3", "legit_mean_friction_minutes",
              "scam_level0_share", "scam_level1_share",
              "scam_level2_share", "scam_level3_share",
              "legit_level0_share", "legit_level1_share",
              "legit_level2_share", "legit_level3_share"]
    with path.open("w", newline="", encoding="utf-8") as fh:
        writer = csv.DictWriter(fh, fieldnames=fields)
        writer.writeheader()
        for r in sweep:
            writer.writerow({
                "threshold_scale": r["scale"],
                "thr_level1_usd": r["thresholds"][0],
                "thr_level2_usd": r["thresholds"][1],
                "thr_level3_usd": r["thresholds"][2],
                "gross_preventable_per_1000_scam_usd":
                    round(r["gross_preventable_per_1000"], 2),
                "prevented_per_1000_scam_usd_base":
                    round(r["prevented_per_1000_base"], 2),
                "prevented_share_base": round(r["prevented_share_base"], 4),
                "prevented_share_low": round(r["prevented_share_low"], 4),
                "prevented_share_high": round(r["prevented_share_high"], 4),
                "legit_friction_rate_ge1": round(r["legit_friction_ge1"], 4),
                "legit_friction_rate_ge2": round(r["legit_friction_ge2"], 4),
                "legit_friction_rate_ge3": round(r["legit_friction_ge3"], 4),
                "legit_mean_friction_minutes":
                    round(r["legit_mean_minutes"], 3),
                **{f"scam_level{lv}_share":
                   round(r["scam_level_shares"][lv], 4) for lv in range(4)},
                **{f"legit_level{lv}_share":
                   round(r["legit_level_shares"][lv], 4) for lv in range(4)},
            })
    print(f"wrote {path}")


def write_md(groups, sweep, shipped, shipped_ci, actual, policy, R) -> None:
    scam, legit = groups["scam"], groups["legit"]
    lines = [
        "# WireBrake v0.2 brake trade-off simulation",
        "",
        "How much scam loss does the loss-weighted brake prevent, and "
        "how much friction does it put on legitimate payments, as the "
        "expected-loss thresholds move? Policy: expected loss = ML "
        "scam probability x amount x rail irreversibility "
        f"(data/brake_policy.json v{policy['policy_version']}); shipped "
        "thresholds "
        + " / ".join(f"${t:,.0f}"
                     for t in policy["expected_loss_thresholds_usd"])
        + " for friction levels 1/2/3. "
        "The brake is advisory at every level; it never blocks.",
        "",
        "## Simulation design (assumptions labeled)",
        "",
        f"- Scenarios: BankScamBench held-out templates only "
        f"({len(scam['rows'])} scam, {len(legit['rows'])} legitimate; "
        "never trained on). Probability = shipped ML model score per "
        f"scenario (median scam {np.median(scam['probs']):.3f}, median "
        f"legitimate {np.median(legit['probs']):.3f}). The score is "
        "uncalibrated; expected loss ranks friction, it does not "
        "forecast dollars.",
        f"- Amounts: {R} seeded replicates per scenario (seed {SEED}), "
        "lognormal fitted to held-out amounts — scam "
        f"`potential_loss_usd` (median ${np.exp(scam['mu']):,.0f}, "
        f"sigma {scam['sigma']:.2f}), legitimate "
        f"`transaction_amount_usd` (median ${np.exp(legit['mu']):,.0f}, "
        f"sigma {legit['sigma']:.2f}) — clipped to "
        f"[${AMOUNT_CLIP[0]:,.0f}, ${AMOUNT_CLIP[1]:,.0f}]. "
        "ASSUMPTION: synthetic benchmark amounts stand in for real "
        "payment amounts.",
        "- Rails: assumed mixes, not measured. Scam: wire .25, P2P "
        ".20, gift card .20, crypto .15, cash courier .10, check .05, "
        "credit card .05. Legitimate: credit card .35, P2P .25, wire "
        ".15, check .15, other .05, gift card .03, crypto .02. "
        "Irreversibility weights are the policy's starting assumptions "
        "(cash courier/crypto 1.0, gift card 0.95, wire 0.9, P2P 0.85, "
        "credit card 0.4). Preventable loss = amount x irreversibility.",
        "- Effectiveness ASSUMPTION (most consequential invented "
        "number): friction levels 0/1/2/3 prevent 0 / 30% / 60% / 85% "
        "of preventable loss (sensitivity: low 0/15/35/60%, high "
        "0/45/75/95%). No field data exists for this.",
        "- Friction cost ASSUMPTION: active minutes per level "
        "[0, 1, 10, 30]; delay and annoyance excluded.",
        "- Policies share identical draws (common random numbers); "
        "only thresholds move. CIs are a cluster bootstrap over "
        "scenarios (2,000 resamples), because replicates of one "
        "scenario share its text and probability.",
        "",
        "## Trade-off curve",
        "",
        "| Threshold scale | Thresholds L1/L2/L3 ($) | Prevented "
        "share (base [low–high]) | Prevented $ / 1,000 scam payments "
        "| Legit friction ≥L1 | ≥L2 | ≥L3 | Legit mean friction min |",
        "|---|---|---|---|---|---|---|---|",
    ]
    for r in sweep:
        marker = " **(shipped)**" if r["scale"] == 1.0 else ""
        thr = "/".join(f"{t:,.0f}" for t in r["thresholds"])
        lines.append(
            f"| {r['scale']:g}x{marker} | {thr} "
            f"| {r['prevented_share_base']:.3f} "
            f"[{r['prevented_share_low']:.3f}–"
            f"{r['prevented_share_high']:.3f}] "
            f"| ${r['prevented_per_1000_base']:,.0f} "
            f"| {r['legit_friction_ge1']:.3f} "
            f"| {r['legit_friction_ge2']:.3f} "
            f"| {r['legit_friction_ge3']:.3f} "
            f"| {r['legit_mean_minutes']:.2f} |")
    lines += [
        "",
        f"Gross preventable loss is "
        f"${shipped['gross_preventable_per_1000']:,.0f} per 1,000 scam "
        "payments under the amount/rail assumptions (no brake prevents "
        "$0 by construction). Plot data: v0.2_brake_tradeoff.csv "
        "(prevented dollars vs legitimate friction rate per policy).",
        "",
        "## Shipped thresholds (" + "/".join(
            f"${t:,.0f}" for t in policy["expected_loss_thresholds_usd"])
            + ") in detail",
        "",
        f"- Prevented share {shipped['prevented_share_base']:.3f} "
        f"[95% CI {shipped_ci['prevented_share'][0]:.3f}–"
        f"{shipped_ci['prevented_share'][1]:.3f}], i.e. "
        f"${shipped['prevented_per_1000_base']:,.0f} per 1,000 scam "
        "payments, under base effectiveness.",
        f"- Legitimate friction: ≥L1 {shipped['legit_friction_ge1']:.3f} "
        f"[{shipped_ci['legit_friction_ge1'][0]:.3f}–"
        f"{shipped_ci['legit_friction_ge1'][1]:.3f}], ≥L2 "
        f"{shipped['legit_friction_ge2']:.3f} "
        f"[{shipped_ci['legit_friction_ge2'][0]:.3f}–"
        f"{shipped_ci['legit_friction_ge2'][1]:.3f}], ≥L3 "
        f"{shipped['legit_friction_ge3']:.3f}; mean "
        f"{shipped['legit_mean_minutes']:.2f} friction-minutes per "
        "legitimate payment.",
        "- Level mix, scam: " + ", ".join(
            f"L{lv} {shipped['scam_level_shares'][lv]:.3f}"
            for lv in range(4)) + ". Legitimate: " + ", ".join(
            f"L{lv} {shipped['legit_level_shares'][lv]:.3f}"
            for lv in range(4)) + ".",
        "- Grounding check without simulation: shipped policy on the "
        "actual held-out amounts with rail unknown — scam level mix "
        + ", ".join(f"L{lv} {actual['scam'][lv]:.3f}" for lv in range(4))
        + "; legitimate "
        + ", ".join(f"L{lv} {actual['legit'][lv]:.3f}" for lv in range(4))
        + ".",
        "",
        "## Reading the curve",
        "",
        "Moving thresholds down buys prevention with legitimate "
        "friction; moving them up does the reverse. Prevention "
        "saturates below the shipped point (0.3x thresholds prevent "
        "only ~5 points more than shipped while legitimate >=L2 "
        "friction rises from ~0.47 to ~0.69), because effectiveness "
        "caps at level 3; above the shipped point each 3-10x step "
        "trades roughly 10-14 points of prevented share for "
        "20-35 points less legitimate >=L2 friction. Because scam "
        "probabilities in this synthetic set are near 1 and legitimate "
        "probabilities are well below the suspicious threshold, the "
        "curve is flattering: a calibrated, messier probability "
        "distribution would blur the separation and worsen every "
        "row. Legitimate friction at the shipped point is high in "
        "absolute terms because these controls are large payments "
        "brought to a checker, with an uncalibrated score floor "
        "around 0.16; it is not an estimate for everyday payments. "
        "Treat the shipped point as a starting position on a "
        "synthetic curve, not an optimum.",
        "",
        "## Caveats",
        "",
        "- Synthetic benchmark, customer-POV text, 92 held-out "
        "scenarios; replicates add amount/rail variation, not new "
        "evidence about people.",
        "- Effectiveness, rail mixes, friction minutes, and "
        "irreversibility weights are assumptions. The prevented-share "
        "column scales almost linearly with the effectiveness "
        "assumption; the friction columns do not depend on it.",
        "- Legitimate scenarios are benchmark controls (large, "
        "payment-focused), not a sample of everyday payments; real "
        "legitimate friction would likely be lower because most real "
        "payments are small and on reversible rails.",
        "- No behavioral response is modeled: scammers adapting "
        "amounts/rails to stay under thresholds, users habituating "
        "to warnings, or trusted contacts being unavailable.",
        "- Bootstrap CIs cover scenario resampling only; they exclude "
        "all assumption uncertainty above, which dominates.",
        "- ML probability is uncalibrated and the rule layer is not "
        "in this loop; the app feeds the brake the blended engine "
        "score, whose distribution differs.",
        "",
    ]
    path = REPO / "results" / "v0.2_brake_tradeoff.md"
    path.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {path}")


if __name__ == "__main__":
    raise SystemExit(main())
