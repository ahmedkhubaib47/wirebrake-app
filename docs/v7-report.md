# WireBrake 7.0 report

Everything here uses made-up details. The app tests and screen pictures were
made in a desktop browser, not on a phone.

## What is new

**Talk to WireBrake.** The user types a few words or taps a choice, and gets
one useful next step. It remembers what they said, prepares a call or a text,
and asks what happened afterwards. It has no AI model, server, or paid
service, and it works offline.

| Part | Where |
|---|---|
| Understanding a typed message | `engine/lib/src/guide/guide_language.dart` |
| Memory, order of urgency, next step, actions | `engine/lib/src/guide/guide.dart` |
| Every sentence it can say | `engine/lib/src/guide/guide_cards.dart`, listed in [guide content](guide-content.md) |
| The screen, and the only code that can open something | `app/lib/features/guide/guide_screen.dart` |
| Practice story "Talk it through" | `engine/lib/src/evaluation.dart` |

It opens from home (under Help me now), Before I pay, I already paid, a case,
and More.

![Talking through a Zelle payment](images/v7/1-talk.png)

![Previewing a call, a text, and 988](images/v7/2-call-text-crisis.png)

## How it behaves

- **Order.** Danger to a person (988 or 911) comes before anything about
  money. Then a watched screen, a new demand, the payment already sent, and
  anything that was shared.
- **Facts.** It keeps the same case record as the rest of the app. What was
  sent and what is being asked for stay apart. A correction replaces a fact;
  when it is unclear, the guide asks.
- **Calls and texts.** Every one is previewed with the name, a partly hidden
  number, and where the number came from. A preview works once, for five
  minutes, and only on the turn it was shown. Typing "yes" does not open it.
  The user presses call or send in the other app.
- **Other people's words.** "The message says call this number" is evidence.
  A number that was typed or pasted is never dialed.
- **Privacy.** The talk is in memory and ends when the screen closes. Codes,
  long numbers, and links are hidden on screen, though some can slip through.
  Facts are saved only when the user says so. What was typed is never saved.
- **Limits.** After two messages it can't work out, it says so and offers
  Help me now, the bank, a person, and the private card. Spanish gets a short
  honest answer in Spanish. It does not have a Spanish guide.

## How well it understands new wording

Two sets of 60 messages were written after the rules were frozen, and each was
scored once before anything was changed.

| | First set | Second set |
|---|---|---|
| Right answer and right facts | 35 of 60 | 40 of 60 |
| Said it didn't understand | 17 | 17 |
| Recorded a payment that wasn't made | 1 | 1 |
| Missed a payment that was made | 3 | 4 |
| Offered a call or text nobody asked for | 0 | 0 |

**Expect it to understand about two in three messages.** The rest mostly get
the choices to tap. One author wrote the rules and both sets, so real users may
do worse. The first misses included "I can't live like this anymore" and "he
threatened to come to my house". Those now work.

After fixes the sets score 59 and 53. Those are not accuracy figures, because
the rules were changed to fit them. The sets are in `engine/test/data`.

**To get a real figure:** ask people who have not seen the app to write what
they would type, keep it away from whoever edits the rules, and score it once.

## Checks run

| Check | Result |
|---|---|
| Engine tests | 564 passed, 45 of them for the guide |
| Generated conversations (story, payment, method, request) | 576 passed. A program combined 20 phrases, so this checks consistency, not understanding |
| App tests, in the browser setup | 278 of 279 passed. The one failure, "without a native side every phone check is unavailable", only happens in this setup and passed on GitHub for 5.0 |
| Backend tests | 92 passed |
| Safety list tests | 7 passed |
| Static analysis, engine and app | no issues |
| Android Kotlin | no Kotlin changed in 7.0 |
| APK | built by GitHub after a push, not here |

## What the framework asked for and 7.0 does not have

- **Reviewed content.** The target was 100 to 150 reviewed cards. There are
  112, and none has been approved by a person.
- **1,500 collected expressions.** There are 120 new wordings and the phrases
  in the tests. None came from real users.
- **A Spanish guide.** It needs a Spanish-speaking reviewer.
- **A phone check.** Nothing in 7.0 has run on a real phone: TalkBack, the
  dialer and texting app, two SIM cards, or a phone with no texting app.
- **The menu-or-guide study.** It needs an ethics review first.

## Other changes

With large text, home shows Talk to WireBrake after the urgent choices, so
"Before I pay" stays on the first page.
