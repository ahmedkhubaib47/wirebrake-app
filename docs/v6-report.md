# WireBrake 6.0 report

Everything here uses made-up details. The app tests and screen pictures were
made in a desktop browser, not on a phone.

## Why 6.0

5.0 was checked on a Pixel 6a on December 26, 2026. Most of it worked. The
message checker did not: "Hi Dad, I dropped my phone so this is my new
number. Can you help me pay a bill today?" came back as "Low, 5 out of 100".
On 20 newly written scam messages it missed 19.

Other apps and the phone itself already do detection, call screening, and
family alerts well. 6.0 works on what they leave out: the relative who isn't
believed, and the weeks after the first report.

## What changed

| Part | Where |
|---|---|
| "I can't tell" and four questions | `engine/lib/src/doubt.dart`, `app/lib/features/checker` |
| New warning-sign rules | `engine/lib/src/scam_moves.dart` |
| I'm worried about someone | `engine/lib/src/helper_guide.dart`, `app/lib/features/help/worried_screen.dart` |
| After the report | `engine/lib/src/after_report.dart`, `app/lib/features/cases/after_report_screen.dart` |
| Facts for a report form | `engine/lib/src/report_page.dart`, `app/lib/features/cases/report_page_screen.dart` |
| Google's own warnings | `app/lib/features/protection/protection_screen.dart` |
| Registered is not allowed | `engine/lib/src/platform_checker.dart` |

Saved cases move from format 5 to 6 by themselves. A 5.0 case opens in 6.0
with nothing lost. An older app ignores the new parts, and drops them if it
saves the case again.

## What the checker does now

| Messages | 5.0 | 6.0 | What it shows |
|---|---|---|---|
| 20 scams, used to write the rules | 1 caught | 20 caught | nothing about new messages |
| 40 scams, written before the rules | 4 caught | 38 caught | too good: see below |
| 40 ordinary messages, same set | 1 false warning | 1 false warning | |
| 4,000 real ordinary texts (Super SMS corpus) | 12 false warnings | 7 false warnings | fewer false warnings on real texts |
| 4,827 real ordinary texts (UCI corpus) | 7 false warnings | 8 false warnings | about the same. The model was trained on part of this set |

**38 of 40 is not an accuracy figure.** One author wrote the messages and
then the rules, and some wording carried over. Real scams will do worse. The
public message sets are mostly advertising, so they can only measure false
warnings.

That is why the main change is not the rules. A message that gets past them
no longer reads as "Low".

**To get a real figure:** collect scam texts written by other people, keep
them away from whoever writes the rules, and score them once.

## Checks run

| Check | Result |
|---|---|
| Engine tests | 519 passed |
| App tests, in the browser setup | 258 of 259 passed. The one failure, "without a native side every phone check is unavailable", only happens in this setup and passed on GitHub for 5.0 |
| Backend tests | 92 passed |
| Safety list tests | 7 passed |
| Static analysis, engine and app | no issues |
| Android Kotlin | compiles; helper checks pass. No Kotlin changed in 6.0 |
| APK | built by GitHub after a push, not here |

## Not tested

- 6.0 on any real phone, including the follow-up reminder, printing, and
  updating over 5.0 with a saved case.
- TalkBack on the new screens.
- Whether the words for a worried relative help. They follow published
  advice, but nobody has tried them. The evaluation protocol does not cover
  them yet.
- The bank questions and CFPB lines have not been read by a lawyer.
