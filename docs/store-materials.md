# Store and release materials (draft, not submitted)

Status: private testing only. Nothing published; no store account
used. Signing credentials are not in this repository; release
builds need the owner's keystore supplied through CI secrets.

## Short description
Put a brake on the scam before the money moves. Check messages,
pause before paying, show a private Teller Card, and follow
recovery steps — on your phone, no account.

## Full description (truthful claims only)
WireBrake helps you slow down at the moment a scam asks for money.
Check a message for warning signs with quoted evidence. Use the
Payment Brake before sending money. Show the Teller Card to ask
bank or store staff for a private conversation. If you already
paid, follow first-action recovery steps. Practice with labeled
scenarios. Works offline; no account, no ads. WireBrake advises
only: it cannot block payments, verify recipients, or guarantee
detection or refunds, and is not affiliated with any bank or
government agency.

## Data safety worksheet (draft)
- Data collected: none by default. Optional anonymous counters are
  off by default and contain no message content, names, numbers,
  amounts, or case details.
- Data shared: none by WireBrake. Declare what Google's ML Kit collects
  (diagnostics), using Google's own data disclosure page.
- Call screening role: optional, never blocks. Play may ask for a
  declaration and a demo video.
- Encryption in transit: counters/second-opinion only over HTTPS
  when the user enables them.
- Deletion: Delete All in Settings erases local data.

## Source-release checklist (before any public release)
- [ ] Ownership and third-party licenses reviewed (fonts OFL in repo)
- [ ] Model/dataset rights reviewed; limitations documented
- [ ] Secrets scan clean; signing material absent
- [ ] Clean build from fresh clone; tests green
- [ ] Security reporting contact decided
- [ ] License chosen by owner (none asserted yet)
- [ ] Evaluation limitations stated; no synthetic accuracy headline
