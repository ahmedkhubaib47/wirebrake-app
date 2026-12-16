# WireBrake Warning-Sign Taxonomy

WireBrake judges what a message or conversation is asking you to **believe** and **do** — never the voice, never the claimed identity. The taxonomy below is fixed in code. Text inside a checked message cannot add, remove, or soften a warning sign, and every warning must quote the exact words that triggered it.

## Warning signs (signals)

| Signal | What it means | Example evidence |
|---|---|---|
| Impersonation | Claims to be family, a bank, a company, or an official | "Grandma, it's me" |
| Sudden emergency | A crisis that supposedly cannot wait | "I'm at the police station" |
| Secrecy | Asked not to tell family or the bank | "Please don't tell Mom" |
| Urgency | Pressure to act right now | "in the next 30 minutes" |
| Isolation | Told to stay on the line / not hang up or check | "Don't hang up" |
| Authority pressure | Threats of arrest, account closure, legal action | "a warrant will be issued" |
| Money request | Asked to send or withdraw money | "I need $2,000 today" |
| Unusual payment | Gift cards, crypto, wire, cash courier, payment apps to strangers | "pay with gift cards" |
| Remote access | Asked to install AnyDesk/TeamViewer or share the screen | "install this app so I can fix it" |
| Credential request | Asked for codes, passwords, PINs, full card numbers | "read me the code we sent" |
| Link risk | Shortened, lookalike, or mismatched links and QR destinations | "bit.ly/…" claiming to be your bank |

## Scam typologies

Grandparent / family distress · bank impersonation · government impersonation (IRS, Social Security, Medicare) · tech support · toll / unpaid fee · package delivery · investment / crypto · romance · employment / task · recovery scam (fake help recovering lost money).

Typologies are grounded in published FBI IC3 and FTC scam patterns. See `docs/data-cards.md` for sources.

## Risk levels

- **Low** — no strong warning signs found. This does not prove a message is safe.
- **Suspicious** — warning signs found. Pause and verify through a number or person you already trust.
- **Danger** — strong scam pattern. Stop, do not send money or codes, verify identity with the family safe word and a callback, and alert a trusted contact.

Larger payment amounts raise the level of friction: the same warning signs matter more when more money is about to move.
