# 5.0 checklist

Use made-up details only. Do not place a call: check that the dialer shows
the number, then go back.

## The release test

Turn on airplane mode. In Practice, turn on "Turn off every checker". Then
do these four in the real app and in "The withdrawal fee":

- [ ] Interrupt a payment: Before I pay, I'll wait, Tomorrow at 10 AM.
- [ ] Check independently: Help me now, Contact my bank.
- [ ] Ask privately: Help me now, Show bank staff, Hide.
- [ ] Start recovery: I already paid or shared something, Gift cards.

## On a real phone

| Check | Status |
|---|---|
| Update over 4.0 keeps money lists, messages, and recovery place as cases | not tested |
| Dialer opens with the number and does not call; "What happened?" is on screen on return | not tested |
| Texting app opens with the short text; nothing is sent | not tested |
| A reminder 10 minutes ahead appears, says nothing private, and opens Saved cases | not tested |
| The reminder still appears after a restart, and not after Cancel or Delete | not tested |
| Notifications refused: the plan still shows, with the reason | automated, not on a phone |
| Recent apps and screenshots hide the case and the card | not tested |
| TalkBack reads each screen in order; chips say if they are selected | not tested |
| Largest text and display size: Help me now and Before I pay show first | automated at 2x, not on a phone |
| Dark theme | the app has one light theme; not a feature |
| Turning the phone keeps the case and what was typed | automated layout only |
| Force stop and reopen: a saved case is there, an unsaved one is gone | automated storage only |
| Practice never opens the dialer, texting, or a web page | automated |

## Known issues

- Hotline hours were last read on 2026-12-19. The page did not load for 5.0.
- The Spanish replies have not been reviewed by a fluent speaker.
- Currency fields offer seven currencies. Amounts are not converted.
- Typed amounts are what the user remembers. WireBrake cannot confirm them.
- Family alerts still need a server, and Firebase for instant delivery.
- Installed screen-control apps can be found only for a known list, and
  finding one does not show that it is in use.
- Android may show a reminder some minutes late.
- iPhone has no reminders or private-screen protection yet.
- No study with users has been done. There is no evidence yet that this
  version changes what people do.
