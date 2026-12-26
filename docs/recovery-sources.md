# Recovery guidance sources

Every external fact shown in recovery/exposure flows, with primary
source and verification date. Content version: 2026-12-25.1, with the 6.0 additions at the end.
Review status: the pages below marked 2026-12-25 were read again for 5.0.
Re-verify before each public release. If a fact cannot be verified
from a primary source, it is omitted, not guessed.

| Fact shown | Primary source | Verified |
|---|---|---|
| AARP Fraud Watch Network Helpline 877-908-3360, Mon–Fri 8 a.m.–8 p.m. ET | aarp.org helpline page; help.aarp.org | 2026-12-19 |
| National Elder Fraud Hotline 1-833-372-8311, Mon–Fri 10 a.m.–6 p.m. ET | justice.gov Elder Justice Initiative | 2026-12-19 |
| Wire/Zelle/bank transfer: report to bank/credit union immediately, ask to reverse | FTC consumer.ftc.gov "What To Do if You Were Scammed" | 2026-12-19 |
| Payment apps: report in app immediately, ask to reverse | FTC consumer.ftc.gov | 2026-12-19 |
| Gift card: call issuer immediately, number on back of card | FTC consumer.ftc.gov | 2026-12-19 |
| Crypto: contact exchange/ATM operator immediately, report at ReportFraud.ftc.gov | FTC consumer.ftc.gov | 2026-12-19 |
| Cash by mail: U.S. Postal Inspection Service 1-877-876-2455 | FTC consumer.ftc.gov | 2026-12-19 |
| Personal information/SSN shared: IdentityTheft.gov | FTC consumer.ftc.gov | 2026-12-19 |
| Report fraud: ReportFraud.ftc.gov or 877-382-4357 | FTC consumer.ftc.gov | 2026-12-19 |

Note: some older DOJ pages list different Elder Fraud Hotline hours
(seven days, 6 a.m.–11 p.m. ET). The app uses the Elder Justice
Initiative hours above; the conflict is recorded here rather than
shipping unverified hours.

## Read again for 5.0 (2026-12-25)

The routes, scripts, and sources live in
`engine/lib/src/recovery_routes.dart`. Change them there, with the new
date, and run the engine tests.

| Used for | Page |
|---|---|
| Who to contact for each way of paying; protecting accounts | FTC, consumer.ftc.gov/articles/what-do-if-you-were-scammed |
| Money transfer companies are separate from bank wires | FTC, consumer.ftc.gov/articles/what-know-you-wire-money |
| Reporting inside a payment app | FTC, consumer.ftc.gov/articles/mobile-payment-apps-how-avoid-scam-when-you-use-one |
| Hang up and call a number you know | FTC consumer alert, January 2026, how-handle-unexpected-calls-claim-your-money-risk |
| Being told to move money to protect it; being told to lie to the bank | FTC consumer alert, January 2024, did-someone-tell-you-move-or-transfer-your-money-it-could-be-scam |
| Fees before a withdrawal; do not pay to recover money | FBI IC3, ic3.gov/PSA/2023/PSA230314 |
| Investment fraud | FBI IC3, ic3.gov/CrimeInfo/Investment |

Open points:

- The Justice Department hotline page did not load on 2026-12-25. The
  number and hours above are still from 2026-12-19.
- The FTC page has no separate step for a paper check, cash handed to a
  person, or "I'm not sure". The app says so on those cards.
- "The first hour", "every minute counts", and claims about freezes were
  removed from the app because no source supported them.

## Added for 6.0 (2026-12-26)

Each page was read through a tool that gives a summary, so check the wording
on the page itself before release.

| Shown in the app | Page |
|---|---|
| A payment someone else makes, using information the person was tricked into sharing, counts as unauthorized | CFPB, Electronic Fund Transfers FAQs, last updated January 15, 2025 |
| The CFPB sends a complaint to the company and asks it to respond; usually one complaint per problem | consumerfinance.gov/complaint |
| The FBI (IC3) form is for a computer; payments and contact details matter most, a long story does not | U.S. Department of Justice, National Elder Fraud Hotline guide, March 2026 |
| How to open the conversation, what to avoid, replies | Scamwatch (Australia), How to talk to a loved one; AARP, When a loved one refuses to see it. The app's words are its own |
| Enhanced protection in Google Messages; Scam Detection in Phone by Google | support.google.com/messages/answer/9327903; support.google.com/phoneapp/answer/15654065 |

**Needs a lawyer before release:** the CFPB lines, and the questions for a
bank that said no. The FAQ does not directly cover a payment the person was
talked into making themselves, so the app does not say it does. The app gives
no legal deadline on purpose.

## Added for 7.0 (2026-12-26)

| Shown in the app | Page |
|---|---|
| 988 is free, open day and night, by call or text, in the United States | 988lifeline.org, checked through web search on 2026-12-26 |

All other guide answers reuse the pages above. The full list, with a source
or "own wording" for each, is in [guide content](guide-content.md).
