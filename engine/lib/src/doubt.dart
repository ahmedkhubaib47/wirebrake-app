/// What to do when a message shows no known warning signs (v6).
///
/// A quiet result used to read "Low". It could reassure someone about to
/// pay a scammer whose wording was new. Now the app says it can't tell and
/// asks four plain questions. No model or score is used here, and no answer
/// ever leads to "this is safe".
library;

import 'guidance.dart';

enum DoubtSign {
  money('They want money, gift cards or crypto'),
  code('They want a code, password or ID number'),
  newContact('It came from a new number, email or account'),
  pressure('They say to hurry, or keep it quiet');

  const DoubtSign(this.label);
  final String label;
}

class DoubtAdvice {
  const DoubtAdvice(this.headline, this.why, this.actions);

  final String headline;
  final String why;

  /// Most useful first.
  final List<NextAction> actions;
}

DoubtAdvice adviseOnDoubt(Set<DoubtSign> signs) {
  final money = signs.contains(DoubtSign.money);
  final fresh = signs.contains(DoubtSign.newContact);
  final pressure = signs.contains(DoubtSign.pressure);
  if (signs.contains(DoubtSign.code)) {
    return const DoubtAdvice(
      'Don’t share it.',
      'A code, password or ID number can open your accounts. Ask the company '
          'or person through a number you already had.',
      [
        NextAction.contactKnown,
        NextAction.contactBank,
        NextAction.askSomeone,
      ],
    );
  }
  if (money) {
    return DoubtAdvice(
      fresh || pressure ? 'Don’t send money yet.' : 'Check before you pay.',
      fresh
          ? 'Someone new is asking for money. Call the person or company on '
              'the number you had before this message.'
          : pressure
              ? 'Rushing you, or asking for quiet, keeps you from checking. A '
                  'real request can wait for a call.'
              : 'Call the person or company on a number you already had. Ask '
                  'if this request is theirs.',
      const [
        NextAction.contactKnown,
        NextAction.askSomeone,
        NextAction.contactBank,
      ],
    );
  }
  if (fresh) {
    return const DoubtAdvice(
      'Call the number you already had.',
      'Anyone can say they have a new number. If the old one still works, ask '
          'them about it.',
      [NextAction.contactKnown, NextAction.askSomeone],
    );
  }
  if (pressure) {
    return const DoubtAdvice(
      'Take your time.',
      'You’re allowed to stop and talk to someone first.',
      [NextAction.askSomeone, NextAction.contactKnown],
    );
  }
  return const DoubtAdvice(
    'I still can’t confirm who sent it.',
    'You don’t have to decide anything now. If they ask for money or a code '
        'later, check another way first.',
    [NextAction.contactKnown],
  );
}
