/// For someone worried about a person they love (v6).
///
/// Words to try, by kind of scam, for when the other person does not
/// believe it is one. The aim is one small check they agree to, not winning
/// the argument. Nothing here watches the other person, tricks them, or
/// takes over their money or phone.
library;

import 'recovery_routes.dart';

enum Worry {
  investment('An investment or trading app'),
  romance('Someone they met online'),
  official('A call from a bank, the police or an agency'),
  family('A relative in trouble'),
  tech('Computer help or a refund'),
  prize('A prize, a job or a grant'),
  unsure('I’m not sure');

  const Worry(this.label);
  final String label;
}

enum WorryTime {
  talking('They’re in contact with them'),
  paying('They’re about to pay now'),
  paid('They’ve already paid');

  const WorryTime(this.label);
  final String label;
}

class HelperGuide {
  const HelperGuide({
    required this.open,
    required this.ask,
    required this.step,
  });

  /// First words. They show interest and never say "scam".
  final List<String> open;

  /// Questions that let the person notice something themselves.
  final List<String> ask;

  /// One small check to suggest doing together.
  final List<String> step;
}

const _guides = <Worry, HelperGuide>{
  Worry.investment: HelperGuide(
    open: [
      'You know I’m curious about this. Can you show me how it works?',
      'How did you first hear about it?',
    ],
    ask: [
      'Have you taken a large amount out yet, and did it reach your bank?',
      'Did they ask for a fee or tax before you could take money out?',
      'Have you ever met anyone from the company?',
      'Who says they’re allowed to take investments, apart from them?',
    ],
    step: [
      'Let’s ask for all of it back first. If it’s real, it can go back in.',
      'Let’s look the company up with the regulator together.',
    ],
  ),
  Worry.romance: HelperGuide(
    open: [
      'You seem happy. Tell me about them.',
      'How did you two start talking?',
    ],
    ask: [
      'Have you met, or had a long video call?',
      'What happens when you say you can’t send money?',
      'Do they mind that you’re telling me about them?',
    ],
    step: [
      'Let’s all have a video call this week.',
      'Would you wait to send anything until you’ve met in person?',
    ],
  ),
  Worry.official: HelperGuide(
    open: [
      'That sounds frightening. What did they say would happen?',
      'I’d be worried too. Let’s work out what’s real.',
    ],
    ask: [
      'Did they call you, or did you call them?',
      'Did they tell you not to speak to anyone?',
      'Did they ask you to move money to keep it safe?',
    ],
    step: [
      'Let’s hang up and call the number on your bank card.',
      'Let’s call the agency on its own number. If it’s real, they’ll know.',
    ],
  ),
  Worry.family: HelperGuide(
    open: [
      'I want to help them as well. What did they tell you?',
      'Let’s find out where they are right now.',
    ],
    ask: [
      'Which number did they call from?',
      'Did they ask you not to tell the family?',
      'Who did they want the money sent to?',
    ],
    step: [
      'Let’s call their usual number, and someone who lives with them.',
      'Let’s ask them something only they would know.',
    ],
  ),
  Worry.tech: HelperGuide(
    open: [
      'Those messages scare everyone. What did the screen say?',
      'Can I sit with you while we sort it out?',
    ],
    ask: [
      'Did they ask to see or control your computer?',
      'Did they ask you to send some of a refund back?',
      'Where did you find their number?',
    ],
    step: [
      'Let’s turn the computer off and call the company on its own number.',
      'Let’s look at your bank account from my phone, with you signing in.',
    ],
  ),
  Worry.prize: HelperGuide(
    open: [
      'That could be great news. What do you need to do next?',
      'Can I read the message with you?',
    ],
    ask: [
      'Do you remember entering, or applying?',
      'Do you have to pay anything first?',
      'Did they send a check and ask for part of it back?',
    ],
    step: [
      'Let’s find the company’s number ourselves and ask them.',
      'Let’s wait until the bank says the check is final.',
    ],
  ),
  Worry.unsure: HelperGuide(
    open: [
      'You’ve had a lot on your mind. Is everything all right?',
      'Something happened to a friend of mine. Can I ask what you think?',
    ],
    ask: [
      'Is anyone asking you to pay for something new?',
      'Is anyone asking you to keep something quiet?',
      'Would you like a second pair of eyes on it?',
    ],
    step: [
      'Before anything over an amount you choose, let’s call each other.',
      'Let’s check it with your bank together.',
    ],
  ),
};

HelperGuide helperGuide(Worry worry) => _guides[worry]!;

/// Common replies, and something to try. Never an argument.
const helperReplies = <(String, String)>[
  (
    '“You don’t trust me.”',
    '“I trust you. I don’t know them yet, that’s all.”',
  ),
  (
    '“You think I’m stupid.”',
    '“No. These people do this all day, and they fool doctors and lawyers. '
        'I’d want you to check for me.”',
  ),
  (
    '“It’s none of your business.”',
    '“You’re right, it’s your decision. I’m asking because I love you.”',
  ),
  (
    '“But it’s real. I’ve seen the money.”',
    '“Then checking can’t hurt it. Can we try taking it out first?”',
  ),
  (
    '“They said you’d say that.”',
    '“Why do you think they told you that?”',
  ),
];

const helperAvoid = [
  '“It’s obviously a scam.”',
  '“How could you fall for that?”',
  '“Just block them.”',
  'Arguing until someone wins. It often ends the talk, not the payments.',
];

/// When they say no today.
const helperIfNo = [
  'Leave the door open: “You can call me any time, and I won’t say I told '
      'you so.”',
  'Try again in a few days, and before any large payment.',
  'Ask someone they listen to: a friend, a doctor, a faith leader or their '
      'bank.',
];

/// Limits the guide keeps to, shown to the helper.
const helperRules = [
  'Ask before you look at their phone, messages or accounts.',
  'Don’t trick them or move their money yourself.',
  'WireBrake doesn’t watch them, and nothing about them is saved.',
];

/// When a talk is not enough.
const helperMore =
    'If they can’t make safe decisions, or someone close is taking their '
    'money, contact Adult Protective Services where they live. If anyone is '
    'in danger, call 911.';

const helperSources = [scamwatchTalk, aarpDenial];

/// A short text to send first, if talking is hard.
String helperText(Worry worry) => switch (worry) {
      Worry.official ||
      Worry.family ||
      Worry.tech =>
        'Are you okay? Please call me before you do anything else. I’m not '
            'upset, I just want to help.',
      _ => 'Thinking of you. Do you have time for a call today? I’d like to '
          'hear how things are going.',
    };
