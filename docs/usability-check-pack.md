# WireBrake usability check pack

A ready-to-run protocol for checking whether adults aged 60+ can use
WireBrake's core flows without help. Prepared for Ahmed Khubaib
(Georgia State University, MS Quantitative Risk Analysis and
Management) to run at GSU or a community site.

> **IRB approval required — not yet obtained.** No sessions may be run,
> and no participants recruited, until the protocol has Georgia State
> University IRB approval (or a written determination that approval is
> not required) and any site permission is in place. This document is a
> protocol draft for that submission; it is not evidence that a study
> has been approved or run. No usability results exist yet.

## 1. Purpose

WireBrake's detection numbers come from synthetic and public corpora;
nothing yet shows whether the people it is built for can operate it
under stress. This check answers five practical questions:

1. Can a participant check a suspicious message and understand the
   verdict and its quoted evidence?
2. Does the money-movement brake make them pause before a gift-card
   payment, and do they understand why?
3. Can they start the Golden Hour recovery plan after a wire?
4. Can they set up a family safe word correctly (including the
   caller-says-it-first rule)?
5. Does "Explain this to me" make a verdict clearer, including with
   read-aloud?

This is a formative usability check, not a clinical or efficacy study.
It cannot support claims that WireBrake prevents losses.

## 2. Participants

- 10–15 adults aged 60 or older.
- Mix of smartphone experience (daily users and reluctant users);
  record self-rated experience, device type they normally use, and
  whether they wear glasses/hearing aids during the session.
- Exclude anyone in an active scam situation; if a participant reveals
  one, stop the session and offer the Golden Hour steps and the Elder
  Fraud Hotline (1-833-372-8311) instead.
- Recruitment channel, compensation (if any), and session location to
  be fixed in the IRB submission — not assumed here.

## 3. Consent outline

To be turned into the IRB-approved consent form. It must cover, in
plain language and large print:

- Who is running the session and why (student research project at
  Georgia State University; testing the app, not testing them).
- What they will do: five short tasks with made-up scam scenarios,
  thinking aloud, then a short questionnaire. About 45–60 minutes.
- All scenarios are fictional practice material; no real money moves,
  no real accounts are touched, and they must not enter real passwords,
  codes, account numbers, or a real family safe word.
- What is recorded: task success, time, errors, questionnaire answers,
  and facilitator notes. Audio/video recording only with separate
  explicit consent; notes-only is always an option.
- Privacy: no message content from their own phone is collected or
  retained; scenario text is provided by the facilitator. Data are
  stored under a participant code (P01, P02, …), not their name.
- Voluntary participation; they may stop at any time, skip any task,
  and ask for their data to be deleted, with no penalty.
- Risks: scam scenarios may be upsetting or recall a real experience;
  they may pause or stop, and support/referral information is provided.
- Contact for questions about the study and about research rights
  (GSU IRB contact details to be inserted from the approval letter).

## 4. Setup and accessibility

- Test device: Android phone with the frozen WireBrake build installed
  (record build/version on the recording sheet), charged, notifications
  silenced, scenario texts available to paste.
- Elder mode **on** by default for the session; confirm large text,
  high contrast, and plain-English labels are active before Task 1.
- Offer system text size at the participant's preferred setting;
  record the setting used. The app is verified at 200% text scale, so
  larger text is a supported configuration, not a workaround.
- Seating, lighting, and glare checked; reading glasses on if normally
  used; volume set for read-aloud; a quiet room.
- Facilitator sits beside, not across; a second note-taker if available.
- Practice scenario first (a harmless message) so the first real task
  is not also the first time they touch the app. Practice data are not
  scored.

## 5. Tasks

Read each scenario aloud and hand it over in large print. Give the goal,
not the steps. Do not coach; if a participant is stuck for more than
about two minutes, note it, offer the minimum hint, and mark the task
assisted.

### Task 1 — Check a message

"You get this text message. Use the app to check it and tell me what
you would do next."
Scenario: a bank-impersonation text with urgency and a link (provided
text, fictional). Success: reaches a verdict, can point to at least one
quoted red-flag phrase, and states a safe next step (e.g. call the bank
on a number they already trust, not the number/link in the message).

### Task 2 — Brake for a gift-card request

"Someone claiming to be your grandchild says they need gift cards
urgently and asks you not to tell anyone. Start the app's brake before
sending money." Success: opens the brake flow, enters gift card (and an
amount), reaches a friction level, and can explain in their own words
why the app is asking them to pause and who they would contact first.

### Task 3 — Start recovery after a wire

"Pretend you already sent a wire transfer yesterday and now think it
was a scam. Use the app to find what to do first." Success: opens the
Golden Hour recovery plan, selects wire and when it was sent, and
identifies the first step (contact the bank immediately) without
prompting.

### Task 4 — Set up a safe word

"Set up a family safe word in the app, using a made-up word for today,
and tell me how your family would use it on a call." Success: completes
the setup wizard and correctly states the caller-says-it-first rule
(the caller must say the word first; never say it first or confirm it),
and that the word is not printed on the fridge card. Use a throwaway
word; delete it from the device at the end of the session.

### Task 5 — "Explain this to me"

Return to the Task 1 verdict. "Use the app to explain this result in
plain words, and listen to it read aloud if you like. Then tell me what
the app is worried about." Success: finds the explanation, optionally
uses read-aloud, and accurately restates at least one reason for the
verdict. Ask whether the explanation changed what they would do.

## 6. Measures

For every task record:

- **Success:** completed unaided / completed with hint / not completed.
- **Time:** seconds from end of instructions to completion (or to
  giving up). Report medians, not just means; with 10–15 participants
  every number is descriptive, not a population estimate.
- **Errors:** wrong door/flow opened, backtracks, misread verdict
  (e.g. reads "suspicious" as "safe"), unsafe intended action (would
  call the number in the message, would say the safe word first).
  Unsafe intended actions are the most important finding class.
- **Comprehension check:** the participant's own-words restatement,
  scored correct / partial / incorrect by the facilitator.
- **Assists:** number and type of hints given.

After all tasks: the SUS questionnaire (Section 7), then three open
questions — what was most confusing, what would make you trust or not
trust this app, and who in your family would you want connected to it.

## 7. System Usability Scale (SUS)

Standard 10 items, answered 1 (strongly disagree) to 5 (strongly
agree), read aloud on request, large-print response card provided:

1. I think that I would like to use this system frequently.
2. I found the system unnecessarily complex.
3. I thought the system was easy to use.
4. I think that I would need the support of a technical person to be
   able to use this system.
5. I found the various functions in this system were well integrated.
6. I thought there was too much inconsistency in this system.
7. I would imagine that most people would learn to use this system
   very quickly.
8. I found the system very cumbersome to use.
9. I felt very confident using the system.
10. I needed to learn a lot of things before I could get going with
    this system.

**Scoring:** for odd items, contribution = response − 1; for even
items, contribution = 5 − response. Sum the ten contributions (0–40)
and multiply by 2.5 to get a 0–100 score. Report per-participant
scores, the mean, and the range. SUS is a perceived-usability summary,
not a pass/fail grade and not evidence of scam prevention; with
10–15 participants treat it as a rough signal alongside task data.

## 8. Think-aloud notes

- Ask participants to say what they are looking for, what they expect
  a button to do, and what confuses them, as they go.
- Facilitator prompts are neutral only: "What are you thinking now?",
  "What did you expect to happen?" Never explain the design mid-task.
- Note verbatim quotes for moments of confusion, distrust, or relief;
  tag each note with participant code, task, and timestamp.
- Note where the participant looks first on each screen, any text they
  read aloud or skip, and any point where they say they would give up
  or call a family member instead — that is a design finding, not a
  participant failure.

## 9. Recording sheet

One row per participant per task. Participant codes only — no names,
no message content from participants' own phones.

| Participant | Age band | Phone experience | Elder mode / text size | Task | Success (unaided / hint / no) | Time (s) | Errors | Unsafe intended action? | Comprehension (correct / partial / incorrect) | Hints given | Key quote / note |
|---|---|---|---|---|---|---|---|---|---|---|---|
| P01 |  |  |  | 1 Check a message |  |  |  |  |  |  |  |
| P01 |  |  |  | 2 Gift-card brake |  |  |  |  |  |  |  |
| P01 |  |  |  | 3 Wire recovery |  |  |  |  |  |  |  |
| P01 |  |  |  | 4 Safe word setup |  |  |  |  |  |  |  |
| P01 |  |  |  | 5 Explain this to me |  |  |  |  |  |  |  |

Session header (once per participant): date, facilitator, app version /
build, device model, elder mode on/off, system text-size setting,
consent form signed (Y/N), recording consented (audio / video / notes
only), SUS score, safe word deleted at end of session (Y/N).

## 10. Analysis and the top-3-fix rule

1. Tabulate per-task success, median time, error counts, and unsafe
   intended actions. List every distinct usability problem with the
   number of participants who hit it and a supporting quote.
2. Rank problems by severity: unsafe intended action first, then task
   failure, then delay/confusion, then cosmetic issues. Frequency
   breaks ties.
3. **Top-3-fix rule:** the three highest-ranked problems become the
   mandatory fix list for the next release. Each gets a named fix, an
   owner, and a re-test (same task, fresh participants if possible)
   before it is marked resolved in `docs/feedback-log.md`. Lower-ranked
   problems are logged, not silently dropped.
4. Report SUS mean/range with the task data, never alone. State the
   sample size and recruitment limits plainly; do not generalize to
   all older adults.
5. Write up results — including tasks that went badly — in the feedback
   log and release notes. A clean-looking summary that hides failures
   is worse than no study.

## 11. Privacy

- Scenario texts are fictional and supplied by the facilitator;
  participants never paste messages from their own phones, and no
  message content is retained from the session.
- No real safe words, passwords, codes, or account numbers are entered;
  the practice safe word is deleted from the device before the
  participant leaves, and app data are cleared between participants.
- Notes and questionnaires carry participant codes only. Any consented
  recordings are stored per the IRB-approved plan and deleted on the
  schedule stated in the consent form.
- Findings are reported in aggregate; quotes are anonymized and never
  attributed by name.
