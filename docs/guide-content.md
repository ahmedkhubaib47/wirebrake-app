# What the guide can say (7.0)

112 prepared answers and texts: 35 name a page that was read, 77 are
WireBrake's own wording. **Nobody has approved any of them yet.** Reading a
page is not the same as a review by a lawyer, a bank, or a fraud specialist.

The answer for each way of paying comes from the same list as the rest of the
app: see [recovery sources](recovery-sources.md). A payment answer whose page
was read more than 365 days ago gives way to "Contact the company you used to
pay". Other cards keep their words and stop naming the page.

Change the words in `engine/lib/src/guide/guide_cards.dart`.

| Card | Words | Source, read on | Approved by |
|---|---|---|---|
| `start` | Tell me what happened in a few words. You can also choose below. | WireBrake’s own wording | nobody yet |
| `use_case` | You have a case open. {who} Do you want to continue with it? What you add here goes into that case. | WireBrake’s own wording | nobody yet |
| `hello` | Hello. What’s happening? | WireBrake’s own wording | nobody yet |
| `ability` | I can help you decide what to do about a payment or a call, find who to contact, and prepare a call or a text. You always press call or send yourself. | WireBrake’s own wording | nobody yet |
| `who` | I’m a guide built into WireBrake. I’m not a person, a bank or an AI. My answers were written ahead of time, and I work without the internet. | WireBrake’s own wording | nobody yet |
| `thanks` | You’re welcome. I’m here if anything changes. | WireBrake’s own wording | nobody yet |
| `crisis` | I’m really glad you told me. Please call or text 988 now. | [988 Suicide & Crisis Lifeline](https://988lifeline.org), 2026-12-26 | nobody yet |
| `crisis_more` | Someone will listen, day or night, and it’s free. If you’re in danger right now, call 911. You matter more than any amount of money. | [988 Suicide & Crisis Lifeline](https://988lifeline.org), 2026-12-26 | nobody yet |
| `crisis_stay` | Is there someone who could be with you right now? You don’t have to sort out the money today. | WireBrake’s own wording | nobody yet |
| `emergency` | Your safety comes first. If you’re in danger, call 911 now. The money can wait. | WireBrake’s own wording | nobody yet |
| `courier` | Don’t open the door, and don’t hand anything over. If someone is coming to you now, call 911. | WireBrake’s own wording | nobody yet |
| `screen` | Someone may be able to see this screen. Use a different phone or computer if you can, or speak to someone in person. | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `screen_paid` | From a phone they can’t see, contact the company you used to pay now. | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `pressure` | Pause. End the call if you can. Don’t send money or share a code. | [FTC, How to handle unexpected calls](https://consumer.ftc.gov/consumer-alerts/2026/01/how-handle-unexpected-calls-claim-your-money-risk), 2026-12-25 | nobody yet |
| `bank_called` | Hang up, and call your bank yourself. Use the number on your card. | [FTC, How to handle unexpected calls](https://consumer.ftc.gov/consumer-alerts/2026/01/how-handle-unexpected-calls-claim-your-money-risk), 2026-12-25 | nobody yet |
| `safe_account` | Keep your money where it is. End the call if you can. | [FTC, Did someone tell you to move your money?](https://www.consumer.ftc.gov/consumer-alerts/2024/01/did-someone-tell-you-move-or-transfer-your-money-it-could-be-scam), 2026-12-25 | nobody yet |
| `coached` | Ask the bank for a private word before you do anything. | [FTC, Did someone tell you to move your money?](https://www.consumer.ftc.gov/consumer-alerts/2024/01/did-someone-tell-you-move-or-transfer-your-money-it-could-be-scam), 2026-12-25 | nobody yet |
| `fee_unpaid` | Don’t pay a fee to take your own money out. | [FBI warning about fake investment sites](https://www.ic3.gov/PSA/2023/PSA230314), 2026-12-25 | nobody yet |
| `fee_paid` | Don’t send {amount} to get your money out. You can get help now with what you already sent. | [FBI warning about fake investment sites](https://www.ic3.gov/PSA/2023/PSA230314), 2026-12-25 | nobody yet |
| `more_paid` | Don’t send {amount} while you check. You can get help now with what you already sent. | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `gift_asked` | Don’t buy gift cards for this, and don’t read out any numbers. If it’s someone you know, call them on the number you already had. | WireBrake’s own wording | nobody yet |
| `details_changed` | Check the new details before you pay. Call them on a number you had before this message. | WireBrake’s own wording | nobody yet |
| `not_paid` | Nothing has gone out, so you have time to check. Use a number you already had, not one from the request. | [FTC, How to handle unexpected calls](https://consumer.ftc.gov/consumer-alerts/2026/01/how-handle-unexpected-calls-claim-your-money-risk), 2026-12-25 | nobody yet |
| `ask_paid` | Has any money already gone out? | WireBrake’s own wording | nobody yet |
| `family` | Call your relative on the number you already had. If there’s no answer, call someone who would know where they are. | WireBrake’s own wording | nobody yet |
| `government` | Hang up. You can call the office yourself on its own number. | [FTC, How to handle unexpected calls](https://consumer.ftc.gov/consumer-alerts/2026/01/how-handle-unexpected-calls-claim-your-money-risk), 2026-12-25 | nobody yet |
| `tech` | Don’t call the number on the screen. Close it, or turn the computer off. | WireBrake’s own wording | nobody yet |
| `romance` | Don’t send money to someone you haven’t met in person. Talk to someone you trust about it first. | WireBrake’s own wording | nobody yet |
| `prize` | Don’t pay to get a prize, a grant or an inheritance. | WireBrake’s own wording | nobody yet |
| `job` | Don’t pay to get work, and don’t send part of a check to anyone. | WireBrake’s own wording | nobody yet |
| `received` | Don’t send any of it back yet. Call your bank and ask whether the money is final. | WireBrake’s own wording | nobody yet |
| `recovery_offer` | Don’t pay anyone who offers to get your money back. | [FBI, Investment fraud](https://www.ic3.gov/CrimeInfo/Investment), 2026-12-25 | nobody yet |
| `called_back` | You don’t have to answer. Let it ring, or block the number. | [FTC, How to handle unexpected calls](https://consumer.ftc.gov/consumer-alerts/2026/01/how-handle-unexpected-calls-claim-your-money-risk), 2026-12-25 | nobody yet |
| `comfort` | This happens to careful people. It isn’t your fault, and asking for help is the right thing to do. | WireBrake’s own wording | nobody yet |
| `ask_method` | Contact the company you used to pay right away. How did you send it? | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `ask_wire` | Contact them right away. Did the wire go through your bank, or a company like Western Union? | [FTC, What To Know Before You Wire Money](https://consumer.ftc.gov/articles/what-know-you-wire-money), 2026-12-25 | nobody yet |
| `ask_card` | Contact them right away. Which kind of card was it? | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `ask_cash` | How did the cash go out? | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `taken` | Call your bank now, and say you didn’t make this payment. Where was the money taken from? | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `amount_which` | Did {who} already go out, or is that what they want? | WireBrake’s own wording | nobody yet |
| `general_direct` | Contact the company you used to pay. Use a number you already had, or its own app. | WireBrake’s own wording | nobody yet |
| `also_account` | Also ask them to secure your account, because you shared something. | [FTC, Did someone tell you to move your money?](https://www.consumer.ftc.gov/consumer-alerts/2024/01/did-someone-tell-you-move-or-transfer-your-money-it-could-be-scam), 2026-12-25 | nobody yet |
| `fix_or_second` | You told me about {who} before. Is this a correction, or a second payment? | WireBrake’s own wording | nobody yet |
| `which_payment` | You told me about more than one payment. Which one should I change? | WireBrake’s own wording | nobody yet |
| `really_unpaid` | Earlier you told me {total} went out. Is that wrong? | WireBrake’s own wording | nobody yet |
| `changed` | Okay, I changed that. | WireBrake’s own wording | nobody yet |
| `removed` | Okay. I took that payment out. | WireBrake’s own wording | nobody yet |
| `shared_code` | Contact the bank or company the code came from now, and ask them to secure your account. Don’t send the code to me. | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `shared_password` | Change that password now, on a device you trust. Then tell your bank or the company. | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `shared_card` | Call the bank or card company now. Ask them to check your account and whether you need a new number. | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `shared_identity` | Go to IdentityTheft.gov and type the address yourself. It gives you a plan. Tell your bank too. | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `shared_screen` | Turn off that device’s internet. Use a different phone to call your bank. | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `dont_share` | Don’t give it to them. Call the company yourself, on a number you already had. | [FTC, How to handle unexpected calls](https://consumer.ftc.gov/consumer-alerts/2026/01/how-handle-unexpected-calls-claim-your-money-risk), 2026-12-25 | nobody yet |
| `kept` | Good. Keep it to yourself, even if they call again. | WireBrake’s own wording | nobody yet |
| `sent_other` | A photo or a message isn’t a payment. Did it show a code, a password or an account number? | WireBrake’s own wording | nobody yet |
| `is_it_real` | I can’t confirm who is contacting you. A name or number on the screen can be faked. End it, and call a number you already had. | [FTC, How to handle unexpected calls](https://consumer.ftc.gov/consumer-alerts/2026/01/how-handle-unexpected-calls-claim-your-money-risk), 2026-12-25 | nobody yet |
| `should_pay` | Check it first. Call the person or company on a number you already had. | [FTC, How to handle unexpected calls](https://consumer.ftc.gov/consumer-alerts/2026/01/how-handle-unexpected-calls-claim-your-money-risk), 2026-12-25 | nobody yet |
| `guarantee` | I can’t promise that. Some payments can be stopped or reversed, and some can’t. Asking now is worth it. | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `invest` | I can’t say what to invest in. I can help you check who is asking for your money. | WireBrake’s own wording | nobody yet |
| `routine` | Repeat payments alone aren’t a warning sign. Check that the amount and the account are the ones you expect. If anything changed, call them on a number you had before. | WireBrake’s own wording | nobody yet |
| `how_much_none` | You haven’t told me about any payments yet. | WireBrake’s own wording | nobody yet |
| `no_source` | I don’t have an outside source for that. It’s WireBrake’s own advice. | WireBrake’s own wording | nobody yet |
| `preview_call` | I can open your phone with this number. You press call. | WireBrake’s own wording | nobody yet |
| `preview_text` | Here’s a text you can change. You press send. | WireBrake’s own wording | nobody yet |
| `which_bank` | Which bank do you want to call? | WireBrake’s own wording | nobody yet |
| `which_person` | Who do you want to contact? | WireBrake’s own wording | nobody yet |
| `who_to_call` | Your bank, or someone you trust? | WireBrake’s own wording | nobody yet |
| `no_people` | You haven’t saved anyone in WireBrake. You can call or text them from your own contacts, or add someone here. | WireBrake’s own wording | nobody yet |
| `no_person` | I don’t have {name} saved. Choose someone below, or use your own contacts. | WireBrake’s own wording | nobody yet |
| `find_bank_number` | Turn over your bank card. The number is on the back. You can also find it on a paper statement, or in your bank’s own app. | [FTC, How to handle unexpected calls](https://consumer.ftc.gov/consumer-alerts/2026/01/how-handle-unexpected-calls-claim-your-money-risk), 2026-12-25 | nobody yet |
| `typed_number` | I can’t use a number typed here, because I can’t check whose it is. Use one from your bank card, a bill, or your own contacts. | WireBrake’s own wording | nobody yet |
| `outcome` | Did you reach anyone? | WireBrake’s own wording | nobody yet |
| `reached_bank` | Write down who you spoke with, the reference number, and when they’ll reply. | WireBrake’s own wording | nobody yet |
| `reached_person` | I’m glad you talked. That still doesn’t show the request is real, so check with the company as well. | WireBrake’s own wording | nobody yet |
| `no_answer_bank` | Lines can be busy, so try again. You can also use your bank’s own app, or go to a branch. | WireBrake’s own wording | nobody yet |
| `no_answer_person` | No answer isn’t a yes. Try someone else, or contact your bank now. | WireBrake’s own wording | nobody yet |
| `not_called` | That’s okay. The number is here when you’re ready. | WireBrake’s own wording | nobody yet |
| `text_opened` | Your texting app opened. I can’t see whether you sent it. | WireBrake’s own wording | nobody yet |
| `dont_wait` | Don’t wait for a reply before you contact the company that moved the money. | WireBrake’s own wording | nobody yet |
| `open_failed` | That didn’t open on this phone. The words and the number are still here to use yourself. | WireBrake’s own wording | nobody yet |
| `cancelled` | Okay. I won’t open anything. | WireBrake’s own wording | nobody yet |
| `stopped` | Stopped. Nothing is waiting to open. I can’t take back anything you did in another app. | WireBrake’s own wording | nobody yet |
| `remind` | I can remind you tomorrow at 10 AM. The notice only says you set a reminder in WireBrake. | WireBrake’s own wording | nobody yet |
| `remind_paid` | Don’t wait to ask for help with money you already sent. | WireBrake’s own wording | nobody yet |
| `remind_on` | Your phone will remind you tomorrow at 10 AM. | WireBrake’s own wording | nobody yet |
| `remind_off` | Notifications are off, so your phone can’t remind you. The plan is in your case if you save it. | WireBrake’s own wording | nobody yet |
| `remind_cancelled` | I cancelled the reminder. | WireBrake’s own wording | nobody yet |
| `save` | This conversation isn’t kept. I can save the facts as a case on this phone. What you typed is not saved. | WireBrake’s own wording | nobody yet |
| `saved` | Saved on this phone. Find it under Saved cases. | WireBrake’s own wording | nobody yet |
| `save_failed` | This could not be saved on your phone. | WireBrake’s own wording | nobody yet |
| `nothing_to_save` | There’s nothing to save yet. | WireBrake’s own wording | nobody yet |
| `report` | I can put what you told me on one page. You choose what goes in it and where it goes. | WireBrake’s own wording | nobody yet |
| `said_no` | You can ask them to look again. I can show you what to ask, and who else to tell. | [CFPB, Submit a complaint](https://www.consumerfinance.gov/complaint/), 2026-12-26 | nobody yet |
| `compare` | I can put the old and new details side by side. | WireBrake’s own wording | nobody yet |
| `teller` | I can show a card that asks for a private word. Hand over the phone without reading it aloud. | WireBrake’s own wording | nobody yet |
| `check_message` | I can check a message for known warning signs. Finding none doesn’t make it safe. | WireBrake’s own wording | nobody yet |
| `worried` | It’s hard when someone you love doesn’t see it. I can show you words that help. | [Scamwatch (Australia), How to talk to a loved one](https://www.scamwatch.gov.au/node/1461), 2026-12-26 | nobody yet |
| `worried_paid` | Help them contact the company they used to pay right away. Some payments can still be stopped. | [FTC, What To Do if You Were Scammed](https://consumer.ftc.gov/articles/what-do-if-you-were-scammed), 2026-12-25 | nobody yet |
| `saved_case` | I can open your saved cases. Choose one to continue. | WireBrake’s own wording | nobody yet |
| `read_aloud` | Tap the speaker next to a message and I’ll read it. I won’t read a draft or the private card aloud. | WireBrake’s own wording | nobody yet |
| `not_sure` | That’s okay. Pick whichever is closest, or call someone you trust. | WireBrake’s own wording | nobody yet |
| `cant_afford` | I can’t help with bills, and I’m sorry it’s hard. I can help if someone is asking you for money. | WireBrake’s own wording | nobody yet |
| `press_it` | Press the button below when you’re ready. I can’t press it for you. | WireBrake’s own wording | nobody yet |
| `pasted` | Is that a message you got, or your own words? | WireBrake’s own wording | nobody yet |
| `evidence` | Don’t call, text or tap anything they gave you. Use a number you already had. | [FTC, How to handle unexpected calls](https://consumer.ftc.gov/consumer-alerts/2026/01/how-handle-unexpected-calls-claim-your-money-risk), 2026-12-25 | nobody yet |
| `unclear` | I’m not sure I understood. Which of these is closest? | WireBrake’s own wording | nobody yet |
| `unclear_again` | I can’t work that one out, and that’s my limit, not yours. These always work. | WireBrake’s own wording | nobody yet |
| `spanish` | Todavía no entiendo bien el español. No mande dinero ni comparta códigos. Toque un botón, o llame a su banco al número de su tarjeta. (I only understand English for now.) | WireBrake’s own wording | nobody yet |
| `hidden` | I hid a number, code or link you typed. Please leave those out. | WireBrake’s own wording | nobody yet |
| text `second_opinion` | Please call me on my usual number. I’d like a second opinion before I do anything else. | WireBrake’s own wording | nobody yet |
| text `need_help` | Please call me on my usual number as soon as you can. I need your help with something. | WireBrake’s own wording | nobody yet |
| text `discreet` | Could you call me when you have a moment? I’d like to speak privately. | WireBrake’s own wording | nobody yet |
