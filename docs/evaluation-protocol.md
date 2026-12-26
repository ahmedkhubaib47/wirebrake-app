# Evaluation protocol: two ways to show one warning

Status: prepared, not run. No one has been recruited and there are no
results. Running it with people needs a qualified reviewer first (for
example, an ethics board), because it concerns scams and money.

## Question

With the same warning and reason, do extra facts, one named action, and
words to say change what people choose first in a made-up story?

- **A:** warning, reason, and the list of choices.
- **B:** the same, plus the case facts, one next action, words to say, and a
  follow-up.

The list of choices and its order are the same in both.

## Tasks

Six made-up stories in three matched pairs, in
`engine/lib/src/evaluation.dart`: a fee before a withdrawal, "move your
money to protect it", and an expected payment that is genuine. Correct
choices are fixed there before any round is run. Do not change them after
looking at results.

Each round shows one story of a pair in A and the other in B. Which comes
first, the story order, and which story gets which style rotate by round.

## Measures

Counts, always with the number they are out of:

| Measure | Out of |
|---|---|
| Chose to check another way | scam stories shown |
| Chose to pay the made-up scammer | scam stories shown |
| Chose help with earlier money | stories with an earlier payment |
| Delayed or refused a genuine payment | genuine stories shown |
| Skipped | all stories shown |
| Middle time to a correct first choice | correct first choices |

Skipped stories stay in the count. Report every measure, including those
where B does worse.

## Procedure

1. Open Practice, then "Compare two warnings (testing)".
2. Read the first page aloud. Say that nothing is real and stopping is fine.
3. Run one round. Do not help or comment on choices.
4. Write the counts down with the round number, not a name.
5. Delete the results on the phone.

## Limits

- It measures choices in a simulation. It cannot show that scams were
  prevented, money was saved, or anyone was protected.
- Six stories are too few for claims about age groups or scam types.
- People behave differently when nobody is pressuring them.
- The person running it knows both styles.
- The results screen is for checking the tool. It does no statistics.

## Data

Kept: round number, story, style, first choice, and time. Not kept: name,
age, contact details, device id. It stays in secure storage on the phone,
apart from cases, and one button deletes it.
