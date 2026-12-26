# Recovery guidance sources

Every external fact shown in recovery/exposure flows, with primary
source and verification date. Content version: 2026-12-25.1.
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
