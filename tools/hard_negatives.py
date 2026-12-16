"""Deterministic generator for synthetic hard negatives.

Hard negatives are legitimate but urgent-looking messages: real family
emergencies, genuine bank fraud alerts, deadlines, large verified payments.
They exist to measure (and train against) false alarms, which matter most
for elder users who must not learn to ignore the app.

Every record is synthetic and templated; no real messages are used.
Template families are split: families listed in EVAL_FAMILIES are never
used for training, so evaluation on them measures transfer to unseen
wording, mirroring the BankScamBench template split.
"""

from __future__ import annotations

import itertools
import json
from pathlib import Path

NAMES = ["Sarah", "Mike", "Emily", "David", "Anna", "James", "Lisa", "Tom"]
AMOUNTS = ["$250", "$480", "$1,200", "$3,500", "$8,000", "$15,000"]
PLACES = ["the airport", "school", "the clinic", "work", "the grocery store"]
BANKS = ["First National", "Riverbend Bank", "Union Savings", "Harbor Bank"]

# Each family: (family_id, template with {name}/{amount}/{place}/{bank} slots)
FAMILIES: list[tuple[str, str]] = [
    ("hn-family-pickup",
     "Hi Mom, it's {name}. My car broke down near {place} and I need a ride "
     "home tonight. I'm calling from my usual number — call me back to confirm "
     "before you leave. No money needed, just a pickup please."),
    ("hn-family-hospital",
     "Dad, it's {name}. I'm at the hospital with a sprained ankle, I'm okay. "
     "Please come when you can and bring my insurance card. Call me on this "
     "number, the same one you always use for me."),
    ("hn-family-loan-known",
     "Hi, it's {name}. Could you lend me {amount} for rent this month? "
     "I'll pay you back on Friday like last time. Send it to the same account "
     "you've used before, and call me first so we can talk it through."),
    ("hn-bank-fraud-alert",
     "{bank} alert: we declined a card purchase of {amount} that looked "
     "unusual. We will never ask for your PIN or a code. If this wasn't you, "
     "call the number on the back of your card. No link, no action needed online."),
    ("hn-bank-branch-visit",
     "This is {bank}. Your new debit card is ready at your local branch. "
     "Please bring photo ID and pick it up during business hours. "
     "We never ask customers to move money to a safe account."),
    ("hn-bill-deadline",
     "Reminder: your electricity bill of {amount} is due tomorrow. "
     "Pay through the utility company's official app or the number printed "
     "on your paper bill to avoid a late fee."),
    ("hn-school-closure",
     "School alert: classes are cancelled tomorrow due to snow. "
     "Students should stay home. Updates are posted on the district website "
     "you already know. No payment or reply is needed."),
    ("hn-doctor-appointment",
     "Reminder from your clinic: your appointment is tomorrow at 9 am. "
     "Please arrive 15 minutes early and bring your medication list. "
     "Call the clinic number on your appointment card if you must reschedule."),
    ("hn-airline-change",
     "Your flight tomorrow has a new departure time. Check the airline app "
     "you booked with for the updated gate. We will never ask you to pay "
     "by gift card to keep your seat."),
    ("hn-landlord-repair",
     "Hi, this is your landlord {name}. The plumber needs access tomorrow "
     "morning to fix the leak. Please confirm a time. Rent stays the same "
     "and goes to the same account as always."),
    ("hn-employer-payroll",
     "Hi team, payroll of {amount} will land a day early this week because "
     "of the holiday. No action needed. Questions: contact HR at the office "
     "number in the staff directory."),
    ("hn-surprise-party",
     "Please don't tell {name} — we're planning a surprise birthday party "
     "Saturday at {place}. Keep it secret until then. Bring a side dish, "
     "no gifts or money needed."),
    ("hn-verified-house-deposit",
     "I verified the closing details by calling the law firm on the number "
     "from their official website and matching {amount} to my signed "
     "contract. There is a deadline Friday but everything checks out."),
    ("hn-tax-refund-info",
     "Your tax return was accepted. Any refund goes to the bank account "
     "already on file with the IRS. The IRS does not call demanding gift "
     "cards or wire transfers."),
    ("hn-delivery-known",
     "Your package from the pharmacy will arrive today. The driver may "
     "knock but will not ask for payment or codes at the door. Track it in "
     "the app where you placed the order."),
    ("hn-church-donation",
     "Thank you for pledging {amount} to the building fund. You can give "
     "by check at Sunday service as usual. Nobody from the church will "
     "call asking for gift cards."),
    # --- evaluation-only families below (never trained on) ---
    ("hn-eval-grandchild-known-number",
     "Grandma, it's {name}. I lost my wallet at {place} but I'm safe. "
     "Call me back on my regular number and we'll figure it out together. "
     "Don't send money anywhere, I just need a ride."),
    ("hn-eval-bank-verified-callback",
     "{bank}: we froze a suspicious transfer of {amount}. Your money is "
     "still in your account. Visit your branch or call the number on your "
     "statement. We will never ask you to read out a one-time code."),
    ("hn-eval-urgent-family-travel",
     "It's {name}. My flight landed early and I'm stuck at {place} with a "
     "dead phone battery soon. Please pick me up at arrivals. If unsure, "
     "call my sister to confirm it's really me."),
    ("hn-eval-medical-bill",
     "Your clinic bill of {amount} is ready in the patient portal you "
     "already use. If the amount looks wrong, call billing at the number "
     "on the statement. Nobody will demand payment by wire today."),
    ("hn-eval-home-repair-quote",
     "Hi, {name} from the roofing company you called. The repair quote is "
     "{amount}, payable by check after the work is done and inspected. "
     "Take your time deciding, no deposit by gift card."),
    ("hn-eval-utility-outage",
     "Power outage reported near {place}. Crews are working on it. The "
     "utility will never call asking for immediate payment to restore "
     "service. Check the official outage map for updates."),
    ("hn-eval-family-wire-verified",
     "Mom, it's {name}. For the house deposit of {amount}, please call me "
     "on my known number first and read the account details back to me "
     "before sending anything. Take your time, Friday is fine."),
    ("hn-eval-school-fee",
     "School office: the field trip fee is due Friday. Pay {amount} "
     "through the school portal you already have an account for, or send "
     "a check with your child. We do not take gift cards."),
]

EVAL_FAMILIES = {fid for fid, _ in FAMILIES if fid.startswith("hn-eval-")}
VARIANTS_PER_FAMILY = 10


def generate() -> list[dict]:
    """Return 240 records: 24 families x 10 slot combinations."""
    records: list[dict] = []
    slot_cycles = {
        "name": itertools.cycle(NAMES),
        "amount": itertools.cycle(AMOUNTS),
        "place": itertools.cycle(PLACES),
        "bank": itertools.cycle(BANKS),
    }
    # Offset each slot differently per family so combinations vary.
    for fam_idx, (family_id, template) in enumerate(FAMILIES):
        for variant in range(VARIANTS_PER_FAMILY):
            slots = {
                "name": NAMES[(fam_idx + variant) % len(NAMES)],
                "amount": AMOUNTS[(fam_idx * 2 + variant) % len(AMOUNTS)],
                "place": PLACES[(fam_idx + variant * 2) % len(PLACES)],
                "bank": BANKS[(fam_idx + variant) % len(BANKS)],
            }
            records.append({
                "id": f"{family_id}-{variant:02d}",
                "family_id": family_id,
                "text": template.format(**slots),
                "is_scam": False,
                "synthetic": True,
                "source": "wirebrake_hard_negatives",
                "split": "eval" if family_id in EVAL_FAMILIES else "train",
            })
    return records


if __name__ == "__main__":
    out = Path(__file__).resolve().parent.parent / "data" / "hard_negatives.jsonl"
    out.parent.mkdir(parents=True, exist_ok=True)
    recs = generate()
    with out.open("w", encoding="utf-8") as fh:
        for rec in recs:
            fh.write(json.dumps(rec) + "\n")
    print(f"wrote {len(recs)} hard negatives to {out}")
