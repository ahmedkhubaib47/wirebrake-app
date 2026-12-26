/// Every sentence the guide can say, kept apart from the code that picks it
/// (v7). Change wording here and run the tests.
///
/// [GuideCard.source] is a page that was read on the date it carries.
/// Without a source the card is WireBrake's own wording. No card has been
/// approved by a lawyer, a bank or a fraud specialist yet, and
/// [GuideCard.approvedBy] says so. See docs/v7-report.md.
library;

import '../recovery_routes.dart';

const guideContentVersion = '2026-12-26';

/// A route for a payment older than this gives way to general advice.
const guideReviewDays = 365;

const crisisLine = GuidanceSource(
  '988 Suicide & Crisis Lifeline',
  'https://988lifeline.org',
  '2026-12-26',
);

class GuideCard {
  const GuideCard(
    this.id,
    this.say, {
    this.why,
    this.source,
    this.approvedBy,
  });

  final String id;

  /// Short sentences. {amount}, {total}, {name} and {who} are filled in from
  /// what the user said.
  final String say;
  final String? why;
  final GuidanceSource? source;

  /// Nobody has signed off on any card yet.
  final String? approvedBy;

  /// Whether the source was read recently enough to rely on.
  bool fresh(DateTime now) {
    final read = DateTime.tryParse(source?.read ?? '');
    return source == null ||
        read != null && now.difference(read).inDays <= guideReviewDays;
  }
}

const guideCards = <GuideCard>[
  // ---- opening
  GuideCard(
    'start',
    'Tell me what happened in a few words. You can also choose below.',
  ),
  GuideCard(
    'use_case',
    'You have a case open. {who} Do you want to '
        'continue with it? What you add here goes into that case.',
  ),
  GuideCard(
    'hello',
    'Hello. What’s happening?',
  ),
  GuideCard(
    'ability',
    'I can help you decide what to do about a payment or a call, find who to '
        'contact, and prepare a call or a text. You always press call or send '
        'yourself.',
  ),
  GuideCard(
    'who',
    'I’m a guide built into WireBrake. I’m not a person, a bank or an AI. My '
        'answers were written ahead of time, and I work without the internet.',
  ),
  GuideCard(
    'thanks',
    'You’re welcome. I’m here if anything changes.',
  ),

  // ---- safety before money
  GuideCard(
    'crisis',
    'I’m really glad you told me. Please call or text 988 now.',
    source: crisisLine,
  ),
  GuideCard(
    'crisis_more',
    'Someone will listen, day or night, and it’s free. If you’re in danger '
        'right now, call 911. You matter more than any amount of money.',
    source: crisisLine,
  ),
  GuideCard(
    'crisis_stay',
    'Is there someone who could be with you right now? You don’t have to '
        'sort out the money today.',
  ),
  GuideCard(
    'emergency',
    'Your safety comes first. If you’re in danger, call 911 now. The money '
        'can wait.',
  ),
  GuideCard(
    'courier',
    'Don’t open the door, and don’t hand anything over. If someone is coming '
        'to you now, call 911.',
    why: 'A bank or government office doesn’t send someone to collect cash, '
        'gold or cards.',
  ),
  GuideCard(
    'screen',
    'Someone may be able to see this screen. Use a different phone or '
        'computer if you can, or speak to someone in person.',
    why: 'If they can control the device, they may see what you type and who '
        'you call.',
    source: ftcScammed,
  ),

  GuideCard(
    'screen_paid',
    'From a phone they can’t see, contact the company you used to pay now.',
    source: ftcScammed,
  ),

  // ---- under pressure, nothing sent yet as far as we know
  GuideCard(
    'pressure',
    'Pause. End the call if you can. Don’t send money or share a code.',
    why: 'Rushing you keeps you from checking. A real company can wait while '
        'you call it yourself.',
    source: ftcUnexpectedCalls,
  ),
  GuideCard(
    'bank_called',
    'Hang up, and call your bank yourself. Use the number on your card.',
    why: 'A caller can make your bank’s name show on the screen.',
    source: ftcUnexpectedCalls,
  ),
  GuideCard(
    'safe_account',
    'Keep your money where it is. End the call if you can.',
    why: 'The FTC says being told to move money to protect it is a scam.',
    source: ftcMoveMoney,
  ),
  GuideCard(
    'coached',
    'Ask the bank for a private word before you do anything.',
    why: 'The FTC calls being told to lie about a transfer a clear sign of a '
        'scam.',
    source: ftcMoveMoney,
  ),
  GuideCard(
    'fee_unpaid',
    'Don’t pay a fee to take your own money out.',
    why: 'Being asked to pay before you can withdraw is a warning sign of a '
        'fake investment.',
    source: ic3WithdrawalFees,
  ),
  GuideCard(
    'fee_paid',
    'Don’t send {amount} to get your money out. You can get help now with '
        'what you already sent.',
    why: 'Being asked to pay before you can withdraw is a warning sign of a '
        'fake investment.',
    source: ic3WithdrawalFees,
  ),
  GuideCard(
    'more_paid',
    'Don’t send {amount} while you check. You can get help now with what you '
        'already sent.',
    why: 'You don’t have to decide about the new request first.',
    source: ftcScammed,
  ),
  GuideCard(
    'gift_asked',
    'Don’t buy gift cards for this, and don’t read out any numbers. If it’s '
        'someone you know, call them on the number you already had.',
    why: 'Once someone has the numbers, they have the money.',
  ),
  GuideCard(
    'details_changed',
    'Check the new details before you pay. Call them on a number you had '
        'before this message.',
    why: 'Details do change, and people also fake a change. A message can’t '
        'show which one it is.',
  ),
  GuideCard(
    'not_paid',
    'Nothing has gone out, so you have time to check. Use a number you '
        'already had, not one from the request.',
    why: 'A name or number on your screen can be faked.',
    source: ftcUnexpectedCalls,
  ),
  GuideCard(
    'ask_paid',
    'Has any money already gone out?',
  ),

  // ---- the story they tell
  GuideCard(
    'family',
    'Call your relative on the number you already had. If there’s no answer, '
        'call someone who would know where they are.',
    why: 'People copy voices, names and photos. A call to the usual number '
        'settles it.',
  ),
  GuideCard(
    'government',
    'Hang up. You can call the office yourself on its own number.',
    why: 'Threats of arrest and demands to pay by phone are how people '
        'pretend to be the government.',
    source: ftcUnexpectedCalls,
  ),
  GuideCard(
    'tech',
    'Don’t call the number on the screen. Close it, or turn the computer off.',
    why: 'Real warnings don’t give you a number to call.',
  ),
  GuideCard(
    'romance',
    'Don’t send money to someone you haven’t met in person. Talk to someone '
        'you trust about it first.',
    why: 'A person who cares about you can wait while you check.',
  ),
  GuideCard(
    'prize',
    'Don’t pay to get a prize, a grant or an inheritance.',
    why: 'A fee before the money arrives is a warning sign.',
  ),
  GuideCard(
    'job',
    'Don’t pay to get work, and don’t send part of a check to anyone.',
    why: 'A check can bounce days later, and the money you sent is yours.',
  ),
  GuideCard(
    'received',
    'Don’t send any of it back yet. Call your bank and ask whether the money '
        'is final.',
    why: 'Money can show in your account and still be taken back later.',
  ),
  GuideCard(
    'recovery_offer',
    'Don’t pay anyone who offers to get your money back.',
    why: 'The FBI says not to pay for that. It’s often a second scam.',
    source: ic3Investment,
  ),
  GuideCard(
    'called_back',
    'You don’t have to answer. Let it ring, or block the number.',
    why: 'You can contact the real company yourself, when you choose.',
    source: ftcUnexpectedCalls,
  ),
  GuideCard(
    'comfort',
    'This happens to careful people. It isn’t your fault, and asking for help '
        'is the right thing to do.',
  ),

  // ---- money has gone out
  GuideCard(
    'ask_method',
    'Contact the company you used to pay right away. How did you send it?',
    why: 'Who can help depends on how the money went.',
    source: ftcScammed,
  ),
  GuideCard(
    'ask_wire',
    'Contact them right away. Did the wire go through your bank, or a company '
        'like Western Union?',
    why: 'A bank wire and a money transfer company are stopped in different '
        'places.',
    source: ftcWire,
  ),
  GuideCard(
    'ask_card',
    'Contact them right away. Which kind of card was it?',
    source: ftcScammed,
  ),
  GuideCard(
    'ask_cash',
    'How did the cash go out?',
    source: ftcScammed,
  ),
  GuideCard(
    'taken',
    'Call your bank now, and say you didn’t make this payment. Where was the '
        'money taken from?',
    why: 'A payment you didn’t make has different rules from one you sent.',
    source: ftcScammed,
  ),
  GuideCard(
    'amount_which',
    'Did {who} already go out, or is that what they want?',
  ),
  GuideCard(
    'general_direct',
    'Contact the company you used to pay. Use a number you already had, or '
        'its own app.',
  ),
  GuideCard(
    'also_account',
    'Also ask them to secure your account, because you shared something.',
    source: ftcMoveMoney,
  ),
  GuideCard(
    'fix_or_second',
    'You told me about {who} before. Is this a correction, or a second '
        'payment?',
  ),
  GuideCard(
    'which_payment',
    'You told me about more than one payment. Which one should I change?',
  ),
  GuideCard(
    'really_unpaid',
    'Earlier you told me {total} went out. Is that wrong?',
  ),
  GuideCard('changed', 'Okay, I changed that.'),
  GuideCard('removed', 'Okay. I took that payment out.'),

  // ---- something else was shared
  GuideCard(
    'shared_code',
    'Contact the bank or company the code came from now, and ask them to '
        'secure your account. Don’t send the code to me.',
    why: 'A code can let someone into your account.',
    source: ftcScammed,
  ),
  GuideCard(
    'shared_password',
    'Change that password now, on a device you trust. Then tell your bank or '
        'the company.',
    why: 'Change it anywhere else you used the same one.',
    source: ftcScammed,
  ),
  GuideCard(
    'shared_card',
    'Call the bank or card company now. Ask them to check your account and '
        'whether you need a new number.',
    source: ftcScammed,
  ),
  GuideCard(
    'shared_identity',
    'Go to IdentityTheft.gov and type the address yourself. It gives you a '
        'plan. Tell your bank too.',
    source: ftcScammed,
  ),
  GuideCard(
    'shared_screen',
    'Turn off that device’s internet. Use a different phone to call your '
        'bank.',
    why: 'Someone may still be able to see or use it.',
    source: ftcScammed,
  ),
  GuideCard(
    'dont_share',
    'Don’t give it to them. Call the company yourself, on a number you '
        'already had.',
    source: ftcUnexpectedCalls,
  ),
  GuideCard(
    'kept',
    'Good. Keep it to yourself, even if they call again.',
  ),
  GuideCard(
    'sent_other',
    'A photo or a message isn’t a payment. Did it show a code, a password or '
        'an account number?',
  ),

  // ---- questions
  GuideCard(
    'is_it_real',
    'I can’t confirm who is contacting you. A name or number on the screen '
        'can be faked. End it, and call a number you already had.',
    source: ftcUnexpectedCalls,
  ),
  GuideCard(
    'should_pay',
    'Check it first. Call the person or company on a number you already had.',
    why: 'A real request can wait for a phone call.',
    source: ftcUnexpectedCalls,
  ),
  GuideCard(
    'guarantee',
    'I can’t promise that. Some payments can be stopped or reversed, and some '
        'can’t. Asking now is worth it.',
    source: ftcScammed,
  ),
  GuideCard(
    'invest',
    'I can’t say what to invest in. I can help you check who is asking for '
        'your money.',
  ),
  GuideCard(
    'routine',
    'Repeat payments alone aren’t a warning sign. Check that the amount and '
        'the account are the ones you expect. If anything changed, call them '
        'on a number you had before.',
  ),
  GuideCard(
    'how_much_none',
    'You haven’t told me about any payments yet.',
  ),
  GuideCard(
    'no_source',
    'I don’t have an outside source for that. It’s WireBrake’s own advice.',
  ),

  // ---- calls and texts
  GuideCard(
    'preview_call',
    'I can open your phone with this number. You press call.',
  ),
  GuideCard(
    'preview_text',
    'Here’s a text you can change. You press send.',
  ),
  GuideCard(
    'which_bank',
    'Which bank do you want to call?',
  ),
  GuideCard(
    'which_person',
    'Who do you want to contact?',
  ),
  GuideCard(
    'who_to_call',
    'Your bank, or someone you trust?',
  ),
  GuideCard(
    'no_people',
    'You haven’t saved anyone in WireBrake. You can call or text them from '
        'your own contacts, or add someone here.',
  ),
  GuideCard(
    'no_person',
    'I don’t have {name} saved. Choose someone below, or use your own '
        'contacts.',
  ),
  GuideCard(
    'find_bank_number',
    'Turn over your bank card. The number is on the back. You can also find '
        'it on a paper statement, or in your bank’s own app.',
    source: ftcUnexpectedCalls,
  ),
  GuideCard(
    'typed_number',
    'I can’t use a number typed here, because I can’t check whose it is. Use '
        'one from your bank card, a bill, or your own contacts.',
  ),
  GuideCard('outcome', 'Did you reach anyone?'),
  GuideCard(
    'reached_bank',
    'Write down who you spoke with, the reference number, and when they’ll '
        'reply.',
  ),
  GuideCard(
    'reached_person',
    'I’m glad you talked. That still doesn’t show the request is real, so '
        'check with the company as well.',
  ),
  GuideCard(
    'no_answer_bank',
    'Lines can be busy, so try again. You can also use your bank’s own app, '
        'or go to a branch.',
  ),
  GuideCard(
    'no_answer_person',
    'No answer isn’t a yes. Try someone else, or contact your bank now.',
  ),
  GuideCard('not_called', 'That’s okay. The number is here when you’re ready.'),
  GuideCard(
    'text_opened',
    'Your texting app opened. I can’t see whether you sent it.',
  ),
  GuideCard(
    'dont_wait',
    'Don’t wait for a reply before you contact the company that moved the '
        'money.',
  ),
  GuideCard(
    'open_failed',
    'That didn’t open on this phone. The words and the number are still here '
        'to use yourself.',
  ),
  GuideCard(
    'cancelled',
    'Okay. I won’t open anything.',
  ),
  GuideCard(
    'stopped',
    'Stopped. Nothing is waiting to open. I can’t take back anything you did '
        'in another app.',
  ),

  // ---- tools
  GuideCard(
    'remind',
    'I can remind you tomorrow at 10 AM. The notice only says you set a '
        'reminder in WireBrake.',
  ),
  GuideCard(
    'remind_paid',
    'Don’t wait to ask for help with money you already sent.',
  ),
  GuideCard('remind_on', 'Your phone will remind you tomorrow at 10 AM.'),
  GuideCard(
    'remind_off',
    'Notifications are off, so your phone can’t remind you. The plan is in '
        'your case if you save it.',
  ),
  GuideCard('remind_cancelled', 'I cancelled the reminder.'),
  GuideCard(
    'save',
    'This conversation isn’t kept. I can save the facts as a case on this '
        'phone. What you typed is not saved.',
  ),
  GuideCard('saved', 'Saved on this phone. Find it under Saved cases.'),
  GuideCard('save_failed', 'This could not be saved on your phone.'),
  GuideCard(
    'nothing_to_save',
    'There’s nothing to save yet.',
  ),
  GuideCard(
    'report',
    'I can put what you told me on one page. You choose what goes in it and '
        'where it goes.',
  ),
  GuideCard(
    'said_no',
    'You can ask them to look again. I can show you what to ask, and who else '
        'to tell.',
    source: cfpbComplaint,
  ),
  GuideCard(
    'compare',
    'I can put the old and new details side by side.',
  ),
  GuideCard(
    'teller',
    'I can show a card that asks for a private word. Hand over the phone '
        'without reading it aloud.',
  ),
  GuideCard(
    'check_message',
    'I can check a message for known warning signs. Finding none doesn’t make '
        'it safe.',
  ),
  GuideCard(
    'worried',
    'It’s hard when someone you love doesn’t see it. I can show you words '
        'that help.',
    source: scamwatchTalk,
  ),
  GuideCard(
    'worried_paid',
    'Help them contact the company they used to pay right away. Some payments '
        'can still be stopped.',
    source: ftcScammed,
  ),
  GuideCard(
    'saved_case',
    'I can open your saved cases. Choose one to continue.',
  ),
  GuideCard(
    'read_aloud',
    'Tap the speaker next to a message and I’ll read it. I won’t read a '
        'draft or the private card aloud.',
  ),

  GuideCard(
    'not_sure',
    'That’s okay. Pick whichever is closest, or call someone you trust.',
  ),

  GuideCard(
    'cant_afford',
    'I can’t help with bills, and I’m sorry it’s hard. I can help if someone '
        'is asking you for money.',
  ),
  GuideCard(
    'press_it',
    'Press the button below when you’re ready. I can’t press it for you.',
  ),

  // ---- not understood
  GuideCard(
    'pasted',
    'Is that a message you got, or your own words?',
  ),
  GuideCard(
    'evidence',
    'Don’t call, text or tap anything they gave you. Use a number you '
        'already had.',
    why: 'A number in a message leads back to whoever sent it.',
    source: ftcUnexpectedCalls,
  ),
  GuideCard(
    'unclear',
    'I’m not sure I understood. Which of these is closest?',
  ),
  GuideCard(
    'unclear_again',
    'I can’t work that one out, and that’s my limit, not yours. These always '
        'work.',
  ),
  GuideCard(
    'spanish',
    'Todavía no entiendo bien el español. No mande dinero ni comparta '
        'códigos. Toque un botón, o llame a su banco al número de su tarjeta. '
        '(I only understand English for now.)',
  ),
  GuideCard(
    'hidden',
    'I hid a number, code or link you typed. Please leave those out.',
  ),
];

final _byId = {for (final c in guideCards) c.id: c};

GuideCard guideCard(String id) => _byId[id]!;

/// Words for a text. None says why, how much, or who is involved.
const guideDrafts = <String, String>{
  'second_opinion':
      'Please call me on my usual number. I’d like a second opinion before I '
          'do anything else.',
  'need_help':
      'Please call me on my usual number as soon as you can. I need your help '
          'with something.',
  'discreet':
      'Could you call me when you have a moment? I’d like to speak privately.',
};
