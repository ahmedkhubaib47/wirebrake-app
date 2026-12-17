import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/storage/storage.dart';
import 'package:wirebrake/features/home/home_screen.dart';

import 'helpers.dart';

void main() {
  testWidgets('home shows the main actions and elder toggle', (tester) async {
    await pumpApp(tester);
    // The three doors are the primary actions.
    expect(find.text('Check a message'), findsOneWidget);
    expect(find.text("I'm about to pay someone"), findsOneWidget);
    expect(find.text('I already paid'), findsOneWidget);
    expect(find.textContaining('Golden Hour recovery plan'), findsOneWidget);
    // Secondary entries are still reachable.
    expect(find.text('Check a whole conversation'), findsOneWidget);
    expect(find.text('Elder mode'), findsOneWidget);
    expect(find.textContaining('Put a brake on the scam'), findsOneWidget);
  });

  testWidgets('home reports safe word not set up', (tester) async {
    await pumpApp(tester);
    expect(find.text('Set up a safe word'), findsOneWidget);
    expect(find.textContaining('Not set up yet'), findsOneWidget);
  });

  testWidgets('home reports safe word set up', (tester) async {
    await pumpApp(tester, vaultSeed: {'safeword_phrase': 'purple mailbox'});
    expect(find.text('View safe word and rules'), findsOneWidget);
  });

  testWidgets('checker shows a danger verdict with quoted evidence', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Check a message'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Pay now with a gift card and do not tell anyone.',
    );
    await tester.tap(find.text('Check it now'));
    await tester.pumpAndSettle();

    expect(find.text('Danger: likely a scam'), findsOneWidget);
    expect(find.text('This looks like a scam.'), findsOneWidget);
    expect(find.textContaining('92 out of 100'), findsOneWidget);
    // Exact words quoted as evidence, with a plain-English explanation.
    expect(find.text('"gift card"'), findsOneWidget);
    expect(
      find.text('Real companies never ask for gift cards.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Government impersonation scam'),
      findsOneWidget,
    );
    expect(find.text('What to do next'), findsOneWidget);
    expect(find.text('Alert a trusted contact'), findsOneWidget);
    expect(find.text('Start the brake before paying'), findsOneWidget);
  });

  testWidgets('checker shows a low-risk verdict honestly', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Check a message'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Hi Mom, dinner is at six on Sunday.',
    );
    await tester.tap(find.text('Check it now'));
    await tester.pumpAndSettle();
    expect(find.text('Looks low risk'), findsOneWidget);
    expect(find.textContaining('does not prove this is safe'), findsOneWidget);
  });

  testWidgets('checker asks for input when empty', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Check a message'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check it now'));
    await tester.pumpAndSettle();
    expect(find.text('Paste or type something first.'), findsOneWidget);
  });

  testWidgets('conversation check notes each message', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Check a whole conversation'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Hi Grandma, it is me.\nBuy a gift card and send the codes.',
    );
    await tester.tap(find.text('Check the conversation'));
    await tester.pumpAndSettle();
    expect(find.text('Message by message'), findsOneWidget);
    expect(find.textContaining('Message 1: no warning signs'), findsOneWidget);
    expect(find.textContaining('Message 2:'), findsOneWidget);
    expect(find.textContaining('an unusual way to pay'), findsOneWidget);
  });

  testWidgets('brake: policy level, questions, timer, outcome', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text("I'm about to pay someone"));
    await tester.pumpAndSettle();

    // $5,000 wire at cautious-middle risk is friction level 2.
    await tester.enterText(find.byType(TextField).first, '5000');
    await tester.pump();
    await scrollTo(tester, find.textContaining('Level 2'));
    expect(find.textContaining('Level 2: cooling-off time'), findsOneWidget);
    expect(find.text('Three questions'), findsOneWidget);
    expect(find.text('Did they ask you to keep this secret?'), findsOneWidget);

    await scrollTo(tester, find.text('Start the ten-minute timer'));
    await tester.tap(find.text('Start the ten-minute timer'));
    await tester.pump();
    expect(find.textContaining('10:00 left'), findsOneWidget);
    expect(find.textContaining('Take a breath'), findsOneWidget);
    await scrollTo(tester, find.text('Words you can use'));
    expect(find.textContaining('call you back on the number'), findsOneWidget);

    // "I won't pay" is the primary outcome and is recorded.
    await scrollTo(tester, find.text("I won't pay"));
    await tester.tap(find.text("I won't pay"));
    await tester.pump();
    expect(find.textContaining('you decided not to pay'), findsOneWidget);

    // Dispose the screen so the periodic timer does not leak.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('brake level 3 shows 24h wait and bank fraud line', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text("I'm about to pay someone"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '20000');
    await tester.pump();
    await scrollTo(tester, find.textContaining('Level 3'));
    expect(find.textContaining('Level 3: strong brake'), findsOneWidget);
    await scrollTo(tester, find.textContaining('waiting 24 hours'));
    expect(find.textContaining('waiting 24 hours'), findsOneWidget);
    expect(find.textContaining('Call my bank fraud line'), findsOneWidget);
    expect(find.textContaining('1-833-372-8311'), findsOneWidget);
  });

  testWidgets('verdict explain this to me with read aloud', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Check a message'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Pay now with a gift card and do not tell anyone.',
    );
    await tester.tap(find.text('Check it now'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.text('Explain this to me').last);
    await tester.tap(find.text('Explain this to me').last);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('unusual way to pay, like gift cards'),
      findsOneWidget,
    );
    expect(find.text('Read this aloud'), findsOneWidget);
    expect(find.textContaining('Do not pay'), findsWidgets);
  });

  testWidgets('Golden Hour steps by rail with recovery-scam banner', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('I already paid'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Beware the second scam'), findsWidgets);
    await tester.tap(find.text('Gift cards'));
    await tester.pump();
    await tester.tap(find.text('Just now'));
    await tester.pump();
    await scrollTo(tester, find.text('Show my recovery steps'));
    await tester.tap(find.text('Show my recovery steps'));
    await tester.pumpAndSettle();
    await scrollTo(
      tester,
      find.textContaining('URGENT: Call the gift card company'),
    );
    expect(
      find.textContaining('URGENT: Call the gift card company'),
      findsOneWidget,
    );
    expect(find.textContaining('when recall'), findsOneWidget);
    await scrollTo(tester, find.textContaining('Report it to the FTC'));
    expect(find.textContaining('Report it to the FTC'), findsOneWidget);
    await scrollTo(tester, find.text('Share incident report PDF'));
    expect(find.text('Share incident report PDF'), findsOneWidget);
    expect(find.text('Print incident report'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('elder mode scales text to at least 1.3x', (tester) async {
    await pumpApp(tester, settings: const AppSettings(elderMode: true));
    final context = tester.element(find.byType(HomeScreen));
    final scaler = MediaQuery.of(context).textScaler;
    expect(scaler.scale(10), closeTo(13, 0.01));
    final toggle = tester.widget<SwitchListTile>(
      find.byType(SwitchListTile).first,
    );
    expect(toggle.value, isTrue);
  });

  testWidgets('elder mode toggle on home turns scaling on', (tester) async {
    await pumpApp(tester);
    await scrollTo(tester, find.text('Elder mode'));
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(HomeScreen));
    expect(MediaQuery.of(context).textScaler.scale(10), closeTo(13, 0.01));
  });

  testWidgets('drill flow gives feedback and warning signs', (tester) async {
    await pumpApp(tester);
    await scrollTo(tester, find.text('Practice drills'));
    await tester.tap(find.text('Practice drills'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Completed 0 of'), findsOneWidget);

    await tester.tap(find.text('The grandchild emergency'));
    await tester.pumpAndSettle();
    expect(find.text('PRACTICE - this is not a real message'), findsOneWidget);
    await scrollTo(
      tester,
      find.textContaining('call your grandchild on the number saved'),
    );
    await tester.tap(
      find.textContaining('call your grandchild on the number saved'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Exactly right.'), findsOneWidget);
    expect(find.text('Warning signs:'), findsOneWidget);
    expect(find.textContaining('Secrecy'), findsOneWidget);
  });

  testWidgets('Golden Hour recovery plan and hotline are present', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('I already paid'));
    await tester.pumpAndSettle();
    expect(find.text('Golden Hour recovery plan'), findsOneWidget);
    expect(find.text('The first hours matter most'), findsOneWidget);
    expect(find.text('I already sent money'), findsOneWidget);
    expect(find.text('I bought gift cards'), findsOneWidget);
    await scrollTo(tester, find.text('National Elder Fraud Hotline'));
    expect(find.textContaining('1-833-372-8311'), findsOneWidget);
    expect(find.textContaining('reportfraud.ftc.gov'), findsOneWidget);
    expect(find.textContaining('ic3.gov'), findsOneWidget);
  });

  testWidgets('family: add a trusted contact', (tester) async {
    await pumpApp(tester);
    await scrollTo(tester, find.text('Trusted contacts'));
    await tester.tap(find.text('Trusted contacts'));
    await tester.pumpAndSettle();
    expect(find.text('No trusted contacts yet'), findsOneWidget);

    await tester.tap(find.text('Add a trusted contact'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Sara');
    await tester.enterText(find.byType(TextField).at(1), '4045550123');
    await tester.enterText(find.byType(TextField).at(2), 'daughter');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('Alert'), findsOneWidget);
  });

  testWidgets('safe word wizard saves and fridge card hides the word', (
    tester,
  ) async {
    final vault = await pumpApp(tester);
    await scrollTo(tester, find.text('Set up a safe word'));
    await tester.tap(find.text('Set up a safe word'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'purple mailbox');
    await tester.enterText(find.byType(TextField).at(1), 'purple mailbox');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'my daughter Sara');
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byType(Checkbox).at(i));
      await tester.pump();
    }
    await tester.tap(find.text('Save safe word'));
    await tester.pumpAndSettle();

    expect(await vault.read('safeword_phrase'), 'purple mailbox');
    expect(find.text('Your safe word is set up'), findsOneWidget);
    // The word itself is not shown until press-and-hold, and never
    // appears on the fridge card.
    expect(find.textContaining('purple mailbox'), findsNothing);
    await scrollTo(tester, find.text('Fridge card'));
    expect(find.textContaining('OUR FAMILY SAFE WORD RULES'), findsOneWidget);
    expect(find.text('The callback ladder'), findsOneWidget);
  });

  testWidgets('settings shows privacy and about limits', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Remember past verdicts'), findsOneWidget);
    expect(find.text('Ask a server for a second opinion'), findsOneWidget);
    await scrollTo(tester, find.text('About WireBrake'));
    expect(find.textContaining('It can be wrong'), findsOneWidget);
    expect(find.text('Delete all my data'), findsOneWidget);
  });
}
