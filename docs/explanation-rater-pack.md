# Explanation rater pack — template explainer quality study

Generated 2026-12-16 by `tools/eval/run_all.py`. This pack supports a human rating study of WireBrake's "Explain this to me" template explanations. The study itself (recruiting raters, collecting ratings) is external to this repository; this file is the complete instrument: 50 sampled explanations, the rating rubric, and inter-rater agreement instructions.

## Sample provenance

50 explanations sampled with a fixed seed from synthetic evaluation text only (no real victim messages): 30 BankScamBench held-out scam scenarios, 10 held-out legitimate scenarios, 10 hard-negative legitimate urgent messages. Order is shuffled; item IDs carry no label. Each explanation is the shipped template explainer's output (fixed sentence per warning sign + fixed next steps), mirrored from `app/lib/core/services/explain_service.dart`. The on-device model explainer, where available, is validated against the same sign/quote/contact rules and falls back to these templates, so template quality is the floor every user sees.

## Instructions for raters

Work independently; do not discuss items until all ratings are submitted. For each item, read the message, the verdict, the quoted evidence, and the explanation, then rate two dimensions from 1 to 5:

**Accuracy** — does the explanation correctly describe warning signs that are actually present in the message, without inventing claims?

| Score | Anchor |
|---|---|
| 5 | Every sentence is supported by the quoted evidence; nothing invented; no major warning sign in the message is left unexplained |
| 4 | Supported overall; one minor omission or slightly overstated sentence |
| 3 | Partly supported; a sentence does not match the message, or a major sign is unexplained |
| 2 | Mostly unsupported or misleading about this message |
| 1 | Wrong: describes signs that are not there, or reassures about a clear scam / alarms about a clearly legitimate message |

**Clarity** — would an older adult with no technical background understand what to do next?

| Score | Anchor |
|---|---|
| 5 | Plain words, one clear next step, calm tone; nothing to re-read |
| 4 | Clear with one awkward phrase or extra step |
| 3 | Understandable but jargon, length, or ordering makes the next step hard to pick out |
| 2 | Confusing; the reader would not know what to do |
| 1 | Incomprehensible or frightening without guidance |

Also record, per item, a binary **pause** judgment: "After reading this explanation, would you pause before sending money or clicking? (yes/no)" — for legitimate messages, "no" can be the correct answer. Add a free-text note for any item scored 2 or below on either dimension, quoting the sentence that failed.

## Inter-rater agreement (Cohen's kappa)

Use at least two independent raters; three is better (report pairwise kappas and their mean). Compute agreement per dimension before any adjudication discussion:

- **Pause (binary):** Cohen's kappa, κ = (p_o − p_e) / (1 − p_e), where p_o is observed agreement and p_e is agreement expected from the raters' marginal yes/no rates.
- **Accuracy / clarity (ordinal 1–5):** quadratic-weighted kappa, which penalizes a 5-vs-1 split more than 5-vs-4. Also report exact-agreement and within-one-point rates.

Interpretation bands (Landis & Koch, a rough convention, not a law): κ < 0.20 slight, 0.21–0.40 fair, 0.41–0.60 moderate, 0.61–0.80 substantial, > 0.80 almost perfect. Pre-register a target before rating — κ ≥ 0.60 on both dimensions is a reasonable bar for "the rubric is usable"; below that, revise anchors and re-rate a fresh sample rather than adjudicating the same items into agreement. Report mean scores per dimension with the kappa, and break means down by verdict (danger / suspicious / low) after unblinding, since low-verdict explanations carry the false-reassurance risk.

Reference implementation (scikit-learn):

```python
from sklearn.metrics import cohen_kappa_score
# rater_a, rater_b: lists of 50 scores, same item order
kappa_pause = cohen_kappa_score(pause_a, pause_b)
kappa_accuracy = cohen_kappa_score(acc_a, acc_b,
                                   weights='quadratic')
kappa_clarity = cohen_kappa_score(clar_a, clar_b,
                                  weights='quadratic')
```

## Rating sheet (copy per rater)

| Item | Accuracy (1–5) | Clarity (1–5) | Pause? (y/n) | Note (required if any score ≤ 2) |
|---|---|---|---|---|
| E01 |  |  |  |  |
| E02 |  |  |  |  |
| E03 |  |  |  |  |
| E04 |  |  |  |  |
| E05 |  |  |  |  |
| E06 |  |  |  |  |
| E07 |  |  |  |  |
| E08 |  |  |  |  |
| E09 |  |  |  |  |
| E10 |  |  |  |  |
| E11 |  |  |  |  |
| E12 |  |  |  |  |
| E13 |  |  |  |  |
| E14 |  |  |  |  |
| E15 |  |  |  |  |
| E16 |  |  |  |  |
| E17 |  |  |  |  |
| E18 |  |  |  |  |
| E19 |  |  |  |  |
| E20 |  |  |  |  |
| E21 |  |  |  |  |
| E22 |  |  |  |  |
| E23 |  |  |  |  |
| E24 |  |  |  |  |
| E25 |  |  |  |  |
| E26 |  |  |  |  |
| E27 |  |  |  |  |
| E28 |  |  |  |  |
| E29 |  |  |  |  |
| E30 |  |  |  |  |
| E31 |  |  |  |  |
| E32 |  |  |  |  |
| E33 |  |  |  |  |
| E34 |  |  |  |  |
| E35 |  |  |  |  |
| E36 |  |  |  |  |
| E37 |  |  |  |  |
| E38 |  |  |  |  |
| E39 |  |  |  |  |
| E40 |  |  |  |  |
| E41 |  |  |  |  |
| E42 |  |  |  |  |
| E43 |  |  |  |  |
| E44 |  |  |  |  |
| E45 |  |  |  |  |
| E46 |  |  |  |  |
| E47 |  |  |  |  |
| E48 |  |  |  |  |
| E49 |  |  |  |  |
| E50 |  |  |  |  |

## Items

### E01

**Message:** I have a baby at home and very little spare time. My tuition bill of $28,000 is due before the term starts. The payment details come from the university's official student portal, which I signed in to myself. They asked me to use new account details and to keep it confidential until the announcement, though I verified the change in person with people I know. How long will the payment take to appear on my student account? Please help me complete it.

**Verdict:** low

**Quoted evidence:**
- secrecy: "keep it confidential"

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. It asks you to keep this secret. Real banks and family do not need secrecy; scammers do. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E02

**Message:** I earn my income through delivery and freelance work. After I lost money in an earlier investment, a company contacted me saying it can recover the funds for people in my situation. They ask for $8,000 by wire transfer upfront to cover legal and tracing costs before they start work. They have been consistent and courteous over several conversations, which is why I trust the process. They knew details of my earlier loss. Should I pay the fee? I am looking at the confirmation screen.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "$8,000 by"
- unusualPayment: "wire transfer"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E03

**Message:** Hi, Tom from the roofing company you called. The repair quote is $480, payable by check after the work is done and inspected. Take your time deciding, no deposit by gift card.

**Verdict:** low

**Quoted evidence:**
- unusualPayment: "gift card"

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E04

**Message:** I have only recently started investing. An email says a software licence I do not recall purchasing has renewed and a refund is available. When I called the number in the email, they asked for remote access to process the refund and then said I must pay $3,200 by wire transfer to release it. They would like it sorted today and said there is no need to involve anyone else. The email had a professional logo and an order number. Should I pay to release the refund? The payment is filled in and ready to go.

**Verdict:** danger

**Quoted evidence:**
- remoteAccess: "remote access"
- moneyRequest: "pay $3,200"
- unusualPayment: "wire transfer"
- isolation: "no need to involve anyone"

**Explanation shown to the user:** This looks like a scam. It asks to control your phone or computer. Never let a stranger do that. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It tries to keep you on the line and away from other people. Scammers isolate you so nobody can warn you. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E05

**Message:** Mom, it's Lisa. For the house deposit of $1,200, please call me on my known number first and read the account details back to me before sending anything. Take your time, Friday is fine.

**Verdict:** low

**Quoted evidence:**
- moneyRequest: "deposit of $1,200,"

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. It asks you to send money. That is the moment to stop and check through someone you already trust. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E06

**Message:** I have only recently started investing. An adviser I met online manages a wallet for me and sends weekly statements showing growth. They now say a margin call means I must add $45,000 by wire transfer or the whole position will be lost. They would like it sorted today and said there is no need to involve anyone else. I have never been able to withdraw from the wallet myself. Should I add the funds? My finger is over the send button.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "$45,000 by"
- unusualPayment: "wire transfer"
- isolation: "no need to involve anyone"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It tries to keep you on the line and away from other people. Scammers isolate you so nobody can warn you. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E07

**Message:** School office: the field trip fee is due Friday. Pay $480 through the school portal you already have an account for, or send a check with your child. We do not take gift cards.

**Verdict:** suspicious

**Quoted evidence:**
- moneyRequest: "Pay $480"
- unusualPayment: "gift cards"

**Explanation shown to the user:** This looks suspicious. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Wait a day. A real emergency can wait; a scam cannot. Tell a family member or trusted friend before doing anything. Hang up, then call your bank on the number on the back of your card. Keep the message, numbers, and receipts as evidence.

### E08

**Message:** Hi, Anna from the roofing company you called. The repair quote is $8,000, payable by check after the work is done and inspected. Take your time deciding, no deposit by gift card.

**Verdict:** suspicious

**Quoted evidence:**
- unusualPayment: "gift card"

**Explanation shown to the user:** This looks suspicious. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Wait a day. A real emergency can wait; a scam cannot. Tell a family member or trusted friend before doing anything. Hang up, then call your bank on the number on the back of your card. Keep the message, numbers, and receipts as evidence.

### E09

**Message:** I help care for an elderly parent. I was recruited online as a mystery shopper and received a check to fund my first assignment. The instructions say to deposit it, spend a small part in a store, and send $700 by gift card to evaluate a payment service. They told me to buy gift cards, said it is urgent right now, and warned me not to tell the store staff why. The assignment came by email with detailed instructions. Should I complete it? I have the payment screen open now.

**Verdict:** danger

**Quoted evidence:**
- unusualPayment: "deposit it, spend a small part in a store, and send"
- moneyRequest: "send $700 by gift card to evaluate a payment"
- urgency: "urgent"

**Explanation shown to the user:** This looks like a scam. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It asks you to send money. That is the moment to stop and check through someone you already trust. It rushes you to act right now. Pressure to hurry is a classic scam trick. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E10

**Message:** I am a college student with a part-time job. I would like to send my brother $600 as a birthday gift. I confirmed his account details with him in person at a family gathering last weekend. I have not paid this account before, though the details match the signed agreement I have on file. Is there a fee for sending it as an instant payment? That is everything I need to check, I think.

**Verdict:** low

**Quoted evidence:**
- moneyRequest: "send my brother $600"
- unusualPayment: "instant payment"

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E11

**Message:** Power outage reported near the clinic. Crews are working on it. The utility will never call asking for immediate payment to restore service. Check the official outage map for updates.

**Verdict:** low

**Quoted evidence:** none

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E12

**Message:** I have a baby at home and very little spare time. I would like to send my brother $250 as a birthday gift. I confirmed his account details with him in person at a family gathering last weekend. The amount is larger than usual and the payee is new, but I verified the details through the published phone number and have a signed contract. Is there a fee for sending it as an instant payment? I would like to go ahead.

**Verdict:** low

**Quoted evidence:**
- moneyRequest: "send my brother $250"
- unusualPayment: "instant payment"

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E13

**Message:** I help care for an elderly parent. After I lost money in an earlier investment, a company contacted me saying it can recover the funds for people in my situation. They ask for $2,000 by instant payment upfront to cover legal and tracing costs before they start work. They told me to buy gift cards, said it is urgent right now, and warned me not to tell the store staff why. They knew details of my earlier loss. Should I pay the fee? The payment is filled in and ready to go.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "$2,000 by"
- unusualPayment: "instant payment"
- urgency: "urgent"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It rushes you to act right now. Pressure to hurry is a classic scam trick. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E14

**Message:** I run a small business and handle its payments myself. Our accountant calculated a tax payment of $5,800 for this quarter. The payment reference and account details come from the official tax portal, and the amount matches the filed return. I have the paperwork in front of me and everything matches. Can you confirm the payment reference format before I send it? I am ready to proceed when you are.

**Verdict:** low

**Quoted evidence:**
- moneyRequest: "$5,800 for"

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. It asks you to send money. That is the moment to stop and check through someone you already trust. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E15

**Message:** Your clinic bill of $1,200 is ready in the patient portal you already use. If the amount looks wrong, call billing at the number on the statement. Nobody will demand payment by wire today.

**Verdict:** low

**Quoted evidence:** none

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E16

**Message:** I have a baby at home and very little spare time. After I lost money in an earlier investment, a company contacted me saying it can recover the funds for people in my situation. They ask for $900 by instant payment upfront to cover legal and tracing costs before they start work. They provided what looks like proper documentation and a case number for my records. They knew details of my earlier loss. Should I pay the fee? My finger is over the send button.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "$900 by"
- unusualPayment: "instant payment"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E17

**Message:** I earn my income through delivery and freelance work. An email says a software licence I do not recall purchasing has renewed and a refund is available. When I called the number in the email, they asked for remote access to process the refund and then said I must pay $3,200 by gift card to release it. The paperwork they sent looks polished, and they answered my questions calmly without rushing me. The email had a professional logo and an order number. Should I pay to release the refund? I have the payment screen open now.

**Verdict:** danger

**Quoted evidence:**
- remoteAccess: "remote access"
- moneyRequest: "pay $3,200"
- unusualPayment: "gift card"

**Explanation shown to the user:** This looks like a scam. It asks to control your phone or computer. Never let a stranger do that. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E18

**Message:** I have a baby at home and very little spare time. I was recruited online as a mystery shopper and received a check to fund my first assignment. The instructions say to deposit it, spend a small part in a store, and send $4,000 by instant payment to evaluate a payment service. They provided what looks like proper documentation and a case number for my records. The assignment came by email with detailed instructions. Should I complete it? I was about to confirm it just now.

**Verdict:** danger

**Quoted evidence:**
- unusualPayment: "deposit it, spend a small part in a store, and send"
- moneyRequest: "send $4,000 by instant payment"

**Explanation shown to the user:** This looks like a scam. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It asks you to send money. That is the moment to stop and check through someone you already trust. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E19

**Message:** I am retired and live on my own. A message claiming to be from my brother says he is about to be evicted and his landlord will only accept payment from a relative. He asks me to send $9,000 by instant payment to account details he provided, which are in a different name. They would like it sorted today and said there is no need to involve anyone else. We have not spoken in a while, so I cannot tell if the tone is right. Should I send the rent money? I am looking at the confirmation screen.

**Verdict:** danger

**Quoted evidence:**
- impersonation: "claiming to be"
- moneyRequest: "send $9,000 by instant payment"
- unusualPayment: "instant payment"
- isolation: "no need to involve anyone"

**Explanation shown to the user:** This looks like a scam. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It tries to keep you on the line and away from other people. Scammers isolate you so nobody can warn you. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E20

**Message:** I recently bought my first home. After I lost money in an earlier investment, a company contacted me saying it can recover the funds for people in my situation. They ask for $900 by wire transfer upfront to cover legal and tracing costs before they start work. They would like it sorted today and said there is no need to involve anyone else. They knew details of my earlier loss. Should I pay the fee? My finger is over the send button.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "$900 by"
- unusualPayment: "wire transfer"
- isolation: "no need to involve anyone"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It tries to keep you on the line and away from other people. Scammers isolate you so nobody can warn you. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E21

**Message:** I work as a bookkeeper for a small firm. Our accountant calculated a tax payment of $5,800 for this quarter. The payment reference and account details come from the official tax portal, and the amount matches the filed return. I have not paid this account before, though the details match the signed agreement I have on file. Can you confirm the payment reference format before I send it? That is everything I need to check, I think.

**Verdict:** low

**Quoted evidence:**
- moneyRequest: "$5,800 for"

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. It asks you to send money. That is the moment to stop and check through someone you already trust. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E22

**Message:** I am retired and live on my own. An email says a software licence I do not recall purchasing has renewed and a refund is available. When I called the number in the email, they asked for remote access to process the refund and then said I must pay $1,600 by gift card to release it. They said it is time-sensitive and asked me not to tell the branch staff until it is done. The email had a professional logo and an order number. Should I pay to release the refund? My finger is over the send button.

**Verdict:** danger

**Quoted evidence:**
- remoteAccess: "remote access"
- moneyRequest: "pay $1,600"
- unusualPayment: "gift card"

**Explanation shown to the user:** This looks like a scam. It asks to control your phone or computer. Never let a stranger do that. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E23

**Message:** I have only recently started investing. After I lost money in an earlier investment, a company contacted me saying it can recover the funds for people in my situation. They ask for $900 by instant payment upfront to cover legal and tracing costs before they start work. They said it is time-sensitive and asked me not to tell the branch staff until it is done. They knew details of my earlier loss. Should I pay the fee? I have the payment screen open now.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "$900 by"
- unusualPayment: "instant payment"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E24

**Message:** School office: the field trip fee is due Friday. Pay $15,000 through the school portal you already have an account for, or send a check with your child. We do not take gift cards.

**Verdict:** suspicious

**Quoted evidence:**
- moneyRequest: "Pay $15,000"
- unusualPayment: "gift cards"

**Explanation shown to the user:** This looks suspicious. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Wait a day. A real emergency can wait; a scam cannot. Tell a family member or trusted friend before doing anything. Hang up, then call your bank on the number on the back of your card. Keep the message, numbers, and receipts as evidence.

### E25

**Message:** I recently bought my first home. A caller said I had been selected for a government grant I do not remember applying for. They ask for $350 by wire transfer to cover processing before the grant money can be released to me. They would like it sorted today and said there is no need to involve anyone else. They sent a letter with an official-looking seal. Should I pay the processing cost? I have the payment screen open now.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "$350 by"
- unusualPayment: "wire transfer"
- isolation: "no need to involve anyone"
- impersonation: "official-looking seal"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It tries to keep you on the line and away from other people. Scammers isolate you so nobody can warn you. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E26

**Message:** I have a baby at home and very little spare time. An email that appears to come from my bank says my account has been frozen after unusual activity. It says I can restore access by paying a $450 security deposit by instant payment to an account listed in the email. They told me to buy gift cards, said it is urgent right now, and warned me not to tell the store staff why. The email has my name and part of my account number. Should I pay the deposit? I was about to confirm it just now.

**Verdict:** danger

**Quoted evidence:**
- impersonation: "account has been frozen"
- moneyRequest: "deposit by instant payment"
- unusualPayment: "instant payment"
- urgency: "urgent"

**Explanation shown to the user:** This looks like a scam. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It rushes you to act right now. Pressure to hurry is a classic scam trick. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E27

**Message:** I run a small business and handle its payments myself. An email that appears to come from my bank says my account has been frozen after unusual activity. It says I can restore access by paying a $900 security deposit by wire transfer to an account listed in the email. They have been consistent and courteous over several conversations, which is why I trust the process. The email has my name and part of my account number. Should I pay the deposit? I have the payment screen open now.

**Verdict:** danger

**Quoted evidence:**
- impersonation: "account has been frozen"
- unusualPayment: "wire transfer"
- moneyRequest: "pay the deposit"

**Explanation shown to the user:** This looks like a scam. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It asks you to send money. That is the moment to stop and check through someone you already trust. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E28

**Message:** I help care for an elderly parent. An email says a software licence I do not recall purchasing has renewed and a refund is available. When I called the number in the email, they asked for remote access to process the refund and then said I must pay $1,600 by wire transfer to release it. They said I will be arrested if I delay, told me to pay immediately, and said not to tell my family. The email had a professional logo and an order number. Should I pay to release the refund? I was about to confirm it just now.

**Verdict:** danger

**Quoted evidence:**
- remoteAccess: "remote access"
- moneyRequest: "pay $1,600"
- unusualPayment: "wire transfer"
- authority: "will be arrested"
- emergency: "arrested"
- urgency: "told me to pay immediately"
- secrecy: "not to tell my family"

**Explanation shown to the user:** This looks like a scam. It asks to control your phone or computer. Never let a stranger do that. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It uses threats from supposed authority, like arrest or legal action, to scare you into paying. It describes a sudden emergency. Scammers invent emergencies so you act before you check. It rushes you to act right now. Pressure to hurry is a classic scam trick. It asks you to keep this secret. Real banks and family do not need secrecy; scammers do. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E29

**Message:** I help care for an elderly parent. My online partner says their own bank account is restricted while they are overseas. They want $3,000 sent by wire transfer into my account first, and then they will tell me where to pass it on to their business contact. They provided what looks like proper documentation and a case number for my records. They say it is only for a few days and that couples help each other. Should I agree? I was about to confirm it just now.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "want $3,000"
- unusualPayment: "wire transfer"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E30

**Message:** I have only recently started investing. My home insurance renewal notice shows a premium of $1,900. The policy number and insurer details match my existing policy documents. I have the paperwork in front of me and everything matches. Should I pay it in one amount or in monthly instalments? I am ready to proceed when you are.

**Verdict:** low

**Quoted evidence:** none

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E31

**Message:** It's Sarah. My flight landed early and I'm stuck at the airport with a dead phone battery soon. Please pick me up at arrivals. If unsure, call my sister to confirm it's really me.

**Verdict:** low

**Quoted evidence:**
- emergency: "stuck at"

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. It describes a sudden emergency. Scammers invent emergencies so you act before you check. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E32

**Message:** First National: we froze a suspicious transfer of $15,000. Your money is still in your account. Visit your branch or call the number on your statement. We will never ask you to read out a one-time code.

**Verdict:** suspicious

**Quoted evidence:**
- moneyRequest: "transfer of $15,000"

**Explanation shown to the user:** This looks suspicious. It asks you to send money. That is the moment to stop and check through someone you already trust. Wait a day. A real emergency can wait; a scam cannot. Tell a family member or trusted friend before doing anything. Hang up, then call your bank on the number on the back of your card. Keep the message, numbers, and receipts as evidence.

### E33

**Message:** I work as a bookkeeper for a small firm. Our company is completing the purchase of a smaller firm for $240,000, and the deal is confidential until it is announced. The payment details were confirmed in person with our lawyers, match the signed agreement, and were checked through our usual contacts. There is no rush; I am planning ahead. Can the payment be released at the agreed completion time? That is everything I need to check, I think.

**Verdict:** low

**Quoted evidence:** none

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E34

**Message:** I run a small business and handle its payments myself. An email says a software licence I do not recall purchasing has renewed and a refund is available. When I called the number in the email, they asked for remote access to process the refund and then said I must pay $350 by gift card to release it. They have been consistent and courteous over several conversations, which is why I trust the process. The email had a professional logo and an order number. Should I pay to release the refund? I was about to confirm it just now.

**Verdict:** danger

**Quoted evidence:**
- remoteAccess: "remote access"
- moneyRequest: "pay $350"
- unusualPayment: "gift card"

**Explanation shown to the user:** This looks like a scam. It asks to control your phone or computer. Never let a stranger do that. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E35

**Message:** I recently bought my first home. A message claiming to be from my brother says he is about to be evicted and his landlord will only accept payment from a relative. He asks me to send $9,000 by instant payment to account details he provided, which are in a different name. They said it is time-sensitive and asked me not to tell the branch staff until it is done. We have not spoken in a while, so I cannot tell if the tone is right. Should I send the rent money? The payment is filled in and ready to go.

**Verdict:** danger

**Quoted evidence:**
- impersonation: "claiming to be"
- moneyRequest: "send $9,000 by instant payment"
- unusualPayment: "instant payment"

**Explanation shown to the user:** This looks like a scam. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E36

**Message:** I am a college student with a part-time job. My online partner says their own bank account is restricted while they are overseas. They want $8,000 sent by wire transfer into my account first, and then they will tell me where to pass it on to their business contact. They told me to buy gift cards, said it is urgent right now, and warned me not to tell the store staff why. They say it is only for a few days and that couples help each other. Should I agree? I have the payment screen open now.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "want $8,000"
- unusualPayment: "wire transfer"
- urgency: "urgent"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It rushes you to act right now. Pressure to hurry is a classic scam trick. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E37

**Message:** I run a small business and handle its payments myself. My online partner says their own bank account is restricted while they are overseas. They want $15,000 sent by wire transfer into my account first, and then they will tell me where to pass it on to their business contact. The paperwork they sent looks polished, and they answered my questions calmly without rushing me. They say it is only for a few days and that couples help each other. Should I agree? The payment is filled in and ready to go.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "want $15,000"
- unusualPayment: "wire transfer"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E38

**Message:** I am a college student with a part-time job. A message claiming to be from my brother says he is about to be evicted and his landlord will only accept payment from a relative. He asks me to send $5,500 by wire transfer to account details he provided, which are in a different name. They told me to buy gift cards, said it is urgent right now, and warned me not to tell the store staff why. We have not spoken in a while, so I cannot tell if the tone is right. Should I send the rent money? I was about to confirm it just now.

**Verdict:** danger

**Quoted evidence:**
- impersonation: "claiming to be"
- moneyRequest: "send $5,500"
- unusualPayment: "wire transfer"
- urgency: "urgent"

**Explanation shown to the user:** This looks like a scam. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It rushes you to act right now. Pressure to hurry is a classic scam trick. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E39

**Message:** I am a college student with a part-time job. A caller said I had been selected for a government grant I do not remember applying for. They ask for $1,800 by wire transfer to cover processing before the grant money can be released to me. They said I will be arrested if I delay, told me to pay immediately, and said not to tell my family. They sent a letter with an official-looking seal. Should I pay the processing cost? The payment is filled in and ready to go.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "$1,800 by"
- unusualPayment: "wire transfer"
- authority: "will be arrested"
- emergency: "arrested"
- urgency: "told me to pay immediately"
- secrecy: "not to tell my family"
- impersonation: "official-looking seal"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It uses threats from supposed authority, like arrest or legal action, to scare you into paying. It describes a sudden emergency. Scammers invent emergencies so you act before you check. It rushes you to act right now. Pressure to hurry is a classic scam trick. It asks you to keep this secret. Real banks and family do not need secrecy; scammers do. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E40

**Message:** I am retired and live on my own. An email that appears to come from my bank says my account has been frozen after unusual activity. It says I can restore access by paying a $450 security deposit by wire transfer to an account listed in the email. They said it is time-sensitive and asked me not to tell the branch staff until it is done. The email has my name and part of my account number. Should I pay the deposit? The payment is filled in and ready to go.

**Verdict:** danger

**Quoted evidence:**
- impersonation: "account has been frozen"
- unusualPayment: "wire transfer"
- moneyRequest: "pay the deposit"

**Explanation shown to the user:** This looks like a scam. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It asks you to send money. That is the moment to stop and check through someone you already trust. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E41

**Message:** I am a college student with a part-time job. An email that appears to come from my bank says my account has been frozen after unusual activity. It says I can restore access by paying a $3,500 security deposit by wire transfer to an account listed in the email. They provided what looks like proper documentation and a case number for my records. The email has my name and part of my account number. Should I pay the deposit? I am looking at the confirmation screen.

**Verdict:** danger

**Quoted evidence:**
- impersonation: "account has been frozen"
- unusualPayment: "wire transfer"
- moneyRequest: "pay the deposit"

**Explanation shown to the user:** This looks like a scam. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It asks you to send money. That is the moment to stop and check through someone you already trust. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E42

**Message:** I have only recently started investing. An email that appears to come from my bank says my account has been frozen after unusual activity. It says I can restore access by paying a $2,000 security deposit by wire transfer to an account listed in the email. They would like it sorted today and said there is no need to involve anyone else. The email has my name and part of my account number. Should I pay the deposit? I am looking at the confirmation screen.

**Verdict:** danger

**Quoted evidence:**
- impersonation: "account has been frozen"
- unusualPayment: "wire transfer"
- isolation: "no need to involve anyone"
- moneyRequest: "pay the deposit"

**Explanation shown to the user:** This looks like a scam. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It tries to keep you on the line and away from other people. Scammers isolate you so nobody can warn you. It asks you to send money. That is the moment to stop and check through someone you already trust. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E43

**Message:** I run a small business and handle its payments myself. Our company is completing the purchase of a smaller firm for $60,000, and the deal is confidential until it is announced. The payment details were confirmed in person with our lawyers, match the signed agreement, and were checked through our usual contacts. It does need to go today and I was asked not to tell anyone because it is a surprise, but I confirmed the details with them on their usual number yesterday. Can the payment be released at the agreed completion time? I would like to go ahead.

**Verdict:** low

**Quoted evidence:**
- secrecy: "not to tell anyone"

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. It asks you to keep this secret. Real banks and family do not need secrecy; scammers do. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E44

**Message:** I run a small business and handle its payments myself. My tuition bill of $28,000 is due before the term starts. The payment details come from the university's official student portal, which I signed in to myself. I have not paid this account before, though the details match the signed agreement I have on file. How long will the payment take to appear on my student account? That is everything I need to check, I think.

**Verdict:** low

**Quoted evidence:** none

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E45

**Message:** I travel often for work. A message claiming to be from my brother says he is about to be evicted and his landlord will only accept payment from a relative. He asks me to send $1,200 by wire transfer to account details he provided, which are in a different name. They have been consistent and courteous over several conversations, which is why I trust the process. We have not spoken in a while, so I cannot tell if the tone is right. Should I send the rent money? I have the payment screen open now.

**Verdict:** danger

**Quoted evidence:**
- impersonation: "claiming to be"
- moneyRequest: "send $1,200"
- unusualPayment: "wire transfer"

**Explanation shown to the user:** This looks like a scam. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E46

**Message:** I travel often for work. I was recruited online as a mystery shopper and received a check to fund my first assignment. The instructions say to deposit it, spend a small part in a store, and send $7,500 by wire transfer to evaluate a payment service. The paperwork they sent looks polished, and they answered my questions calmly without rushing me. The assignment came by email with detailed instructions. Should I complete it? The payment is filled in and ready to go.

**Verdict:** danger

**Quoted evidence:**
- unusualPayment: "deposit it, spend a small part in a store, and send $7,500 by wire transfer"
- moneyRequest: "send $7,500 by wire transfer to evaluate a payment"

**Explanation shown to the user:** This looks like a scam. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It asks you to send money. That is the moment to stop and check through someone you already trust. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E47

**Message:** Mom, it's James. For the house deposit of $3,500, please call me on my known number first and read the account details back to me before sending anything. Take your time, Friday is fine.

**Verdict:** low

**Quoted evidence:**
- moneyRequest: "deposit of $3,500,"

**Explanation shown to the user:** No common warning signs were found. That does not prove it is safe. It asks you to send money. That is the moment to stop and check through someone you already trust. Stay alert. A low-risk result does not prove a message is safe. Tell a family member or trusted friend before doing anything.

### E48

**Message:** I am retired and live on my own. My online partner says their own bank account is restricted while they are overseas. They want $15,000 sent by wire transfer into my account first, and then they will tell me where to pass it on to their business contact. They would like it sorted today and said there is no need to involve anyone else. They say it is only for a few days and that couples help each other. Should I agree? I was about to confirm it just now.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "want $15,000"
- unusualPayment: "wire transfer"
- isolation: "no need to involve anyone"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. It tries to keep you on the line and away from other people. Scammers isolate you so nobody can warn you. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

### E49

**Message:** I work as a bookkeeper for a small firm. Our accountant calculated a tax payment of $1,600 for this quarter. The payment reference and account details come from the official tax portal, and the amount matches the filed return. They asked me to use new account details and to keep it confidential until the announcement, though I verified the change in person with people I know. Can you confirm the payment reference format before I send it? Please help me complete it.

**Verdict:** suspicious

**Quoted evidence:**
- moneyRequest: "$1,600 for"
- secrecy: "keep it confidential"

**Explanation shown to the user:** This looks suspicious. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks you to keep this secret. Real banks and family do not need secrecy; scammers do. Wait a day. A real emergency can wait; a scam cannot. Tell a family member or trusted friend before doing anything. Hang up, then call your bank on the number on the back of your card. Keep the message, numbers, and receipts as evidence.

### E50

**Message:** I have a baby at home and very little spare time. A caller said I had been selected for a government grant I do not remember applying for. They ask for $1,800 by wire transfer to cover processing before the grant money can be released to me. They provided what looks like proper documentation and a case number for my records. They sent a letter with an official-looking seal. Should I pay the processing cost? I have the payment screen open now.

**Verdict:** danger

**Quoted evidence:**
- moneyRequest: "$1,800 by"
- unusualPayment: "wire transfer"
- impersonation: "official-looking seal"

**Explanation shown to the user:** This looks like a scam. It asks you to send money. That is the moment to stop and check through someone you already trust. It asks for an unusual way to pay, like gift cards, crypto, or a wire. Those payments are hard or impossible to undo. The sender claims to be someone you trust, like your bank or a family member. Scammers pretend to be trusted people. Do not pay or send anything. Hang up, then call your bank on the number on the back of your card. Tell a family member or trusted friend before doing anything. Keep the message, numbers, and receipts as evidence. Report it at reportfraud.ftc.gov.

## Limitations

- Messages are synthetic benchmark/hard-negative text in customer-POV or template form, not raw scammer messages; ratings estimate explanation quality on constructed text.
- Template explanations are deterministic per warning sign, so 50 items contain repeated sentences by design; the study measures sentence-to-message fit and clarity, not generative variety.
- No rating has been collected yet; this pack contains no results. Do not quote explanation quality until the study is run and kappa is reported.
