# WireBrake Privacy Policy

**Draft for WireBrake 7.0.0.** Takes effect when 7.0.0 is released.

WireBrake is a scam-prevention app. It is built so that checking a
message does not require giving up your privacy: there is no account,
checking happens on your device, and nothing is collected by default.

## The short version

- No account, no sign-up.
- Messages you check are analyzed **on your device** and are **not
  stored or transmitted** by default.
- No advertising, no third-party trackers, no analytics, no sale of
  data.
- WireBrake never reads or uploads your contacts, text messages, or
  call log. You choose what to check, by pasting it or sharing it to
  the app.
- Links, phone numbers, and emails quoted as evidence are shown
  defanged (for example `hxxps://… . …` with spaced digits) and are
  never tappable, so a warning cannot hand you a usable scammer
  contact.

## What stays on your device

WireBrake stores the following **only on your phone**, so the app can
work for you:

- **Settings** — for example, elder mode and the options below.
- **Family safe word** — stored only in the device's secure storage
  (Android Keystore / iOS Keychain). It is never synced, never
  uploaded, and never printed on the printable fridge card.
- **Trusted contacts you add** — the name, phone number, and
  relationship you type in, so you can alert them with one tap. These
  are never uploaded, and WireBrake does not read your address book.
- **Your bank's phone number (only if you save one)** — the bank's name
  and phone number. Never a card or account number.
- **Cases (only if you save one).** A case can hold the amounts, dates,
  names, ways of paying, contacts you tried, notes, and messages you
  typed or added, and which steps you finished. Until you save it, it is
  only in memory and is lost when the app closes. Saved cases are kept in
  secure storage. WireBrake cannot see your bank account. Deleting a case
  also deletes its messages and its reminders. From 6.0 a case can also
  hold who you told, their reference numbers and answers, transaction
  numbers, and the contact details the other side gave you.
- **Talk to WireBrake** — what you type is read on the phone by fixed rules.
  It is not sent anywhere, logged, or saved, and it is gone when you close
  the screen. If you choose to save, only the facts are kept as a case:
  amounts, dates, ways of paying, what was shared (never the code or password
  itself), what the other side asked for, and calls you opened. WireBrake
  hides codes and long numbers on screen but can miss some, so please leave
  them out. A call or text you open is then in your phone's own apps, which
  WireBrake cannot delete.
- **I'm worried about someone** — nothing you choose there is stored or
  sent.
- **Reminders** — the time and a random case number. The notice says only
  "You set a reminder in WireBrake".
- **Practice** — made-up stories run apart from your data and are not
  saved. If you use the warning comparison for testers, its choices and
  times are kept on the phone with no name, and you can delete them.
- **Practice quiz scores** — stored only on your device.
- **Alert history** — a local record that an alert was composed: the
  time, the risk level, and the contact's name. No message content.
- **Brake outcomes** — if you record what you did at the brake
  (continued, stopped, or postponed), WireBrake keeps the time,
  friction level, payment rail, and a coarse amount band (never the
  exact amount) on your device only.
- **Incident report (only if you create one)** — the Golden Hour
  report PDF is generated on your device from what you entered. It
  leaves the phone only if you choose to share or save it somewhere,
  through your own apps.

**No cloud backup.** WireBrake opts out of Android backup and
device-to-device transfer, so none of the data above is copied to
Google Drive or to a new phone. Setting up a new phone means setting
up WireBrake again, including the safe word.

**Private screens.** Screens that show a case, the private card, and
summaries are kept out of screenshots and the recent-apps picture on
Android. This cannot stop someone looking at the phone, taking a photo,
or every kind of screen sharing. A summary you share, copy, or print is
outside WireBrake, which cannot delete it.

## Optional features you control (all off by default)

- **Verdict history (off by default).** If you turn it on, WireBrake
  keeps a list of past verdicts on your device: risk level, score,
  and date only. The checked message itself is never stored.
- **Online second opinion (off by default).** If you enable it and
  configure a server, the text you choose to check is sent to that
  server over HTTPS for analysis. The reference server does not log
  or store message content. If you point the app at a server run by
  someone else, that operator's practices apply to what you send
  them. Any API key you enter for the server is kept in the device's
  secure storage.
- **Anonymous counts (off by default).** If you turn
  on "Share anonymous counts" in Settings, the app sends counts over
  HTTPS to the WireBrake counts server built into the app (or to a
  server you type in Settings instead). It sends only: event type (for example, brake shown), friction
  level, scam type, amount band (never the exact amount), payment
  rail, outcome, app and policy versions, and the date. It never
  sends message text, names, phone numbers, exact amounts, device
  identifiers, or your location. The reference server rejects any
  field beyond this list, stores no IP addresses, deletes raw count
  rows after 7 days (keeping daily totals), and publishes only
  aggregate groups of 10 or more events. Turning the toggle off
  stops all count sending; the app works fully without it.
- **Family alerts and "Ask my family".** An alert carries a risk level
  and a timestamp. "Ask someone I trust" writes a short text that asks for
  a call. Only if you turn on "Add details" does it include the kind of
  story, the amount, and the way to pay. You can change it, and it never
  includes the message you checked. Alerts
  composed through SMS or the share sheet are sent by your own
  messaging apps and carrier, under their terms.
- **Live family alerts (off until you link a phone).** An alert goes
  through the server named in the link code. The server receives two
  random phone ids, a word from a fixed list (such as "help" or "stop"),
  a rough amount range, the way of paying, and the time. It never
  receives names, phone numbers, or messages, and deletes alerts after 7
  days and unused links after 180. The name and number you type for the
  other person stay on your phone. If instant alerts are set up, the
  server also keeps an address from Google Firebase that can wake this
  app; Google then processes that address and technical details of your
  device. Alerts are sent only when you tap, unless you turn on "Tell them
  automatically". Removing a link deletes its alerts and phone ids from the
  server and keeps only a scrambled marker, for up to 180 days, so the
  other phone learns that the link ended.
- **"Explain this to me" and read-aloud.** Explanations are produced
  on your device (fixed plain-words templates, and on supported
  devices an on-device model whose output is validated before it is
  shown; it can never change the verdict or supply phone numbers or
  links). The checked text is not sent anywhere for an explanation.
  Read-aloud uses your phone's built-in text-to-speech.
- **Online link check.** When the online second opinion is on, a link
  you check is also sent to that server, without anything after `?` or
  `#`. If the server's owner set up Google Web Risk, the server passes
  the link to Google.
- **Safety lists (off by default).** You can download public complaint
  lists by hand or once a day. The request goes to GitHub, which sees
  your internet address as any website does. Nothing about you or what
  you check is included.
- **Call warnings (Android, off by default).** If you make WireBrake
  your caller ID app, Android gives it the number of incoming calls from
  people not in your contacts. The number is compared with the lists on
  your phone and then forgotten. It is not stored or sent, and no call is
  blocked or listened to.
- **Phone check.** When you open Phone protection, WireBrake looks for a
  short, fixed list of screen-control apps and for apps with
  accessibility access. The result is shown and not stored.
- **Screenshots and QR codes.** Pictures you choose are read on your
  phone by Google Play services (ML Kit). The picture and its text are
  not sent to WireBrake or Google. Google states that ML Kit may send it
  technical data, such as device details and performance measurements.

## What WireBrake never does

- No advertising and no ad identifiers.
- No third-party trackers or analytics SDKs. The only usage counting
  is the opt-in anonymous counts above, off by default.
- No sale or sharing of personal data.
- No reading of your texts, call log, contacts, or location. Photos
  only when you pick or share one.
- No microphone or accessibility access.

## Permissions

- **Internet** — used only for the optional features above. With them
  off (the default), everything else works offline.
- **Notifications** — asked only when you turn on call warnings or link a
  family phone.
- **Network state and start after restart** — used only by family alerts,
  to check when online and after the phone restarts.

WireBrake does not request SMS, call-log, contacts, camera, microphone,
or location permissions.

## Deleting your data

**Settings → Delete all my data** removes everything WireBrake has
stored on the device, and asks the family alert server to delete your
links: settings, the safe word, trusted contacts,
your saved bank numbers, money lists, recovery progress,
alert history, brake outcomes, practice quiz scores, any case
timeline messages, downloaded safety lists, and any saved verdicts. Uninstalling the app also
removes its on-device data. There is no WireBrake account and no
other server-side copy of your data to delete; if you used the optional
online second opinion with a server run by someone else, contact
that operator about anything you sent them.

## Children's privacy

WireBrake is made for adults, including older adults. It is not
directed at children under 13, and it does not knowingly collect
personal information from children. Since WireBrake collects nothing
by default, there is nothing to delete; a parent or guardian with
questions can contact us as below.

## Changes to this policy

If this policy changes, the updated version will be published in
this repository with a new effective date, and material changes will
be noted in the app's changelog. Continued use of WireBrake after a
change takes effect means you accept the updated policy.

## Contact

Questions about this policy: open an issue in the public WireBrake
repository at
[github.com/ahmedkhubaib47/wirebrake/issues](https://github.com/ahmedkhubaib47/wirebrake/issues).
Please do not post personal information or the contents of a scam
message you received in a public issue.
