import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  testWidgets('06 teller card exact text, close returns', (t) async {
    await pumpApp(t);
    await t.tap(find.text("I'm about to pay"));
    await t.pumpAndSettle();
    expect(find.text('What did they ask you to do?'), findsOneWidget);
    await scrollTo(t, find.text('Show the Teller Card'));
    await t.tap(find.text('Show the Teller Card'));
    await t.pumpAndSettle();
    expect(
      find.textContaining('I may be under pressure to send money'),
      findsOneWidget,
    );
    await t.tap(find.text('Close'));
    await t.pumpAndSettle();
    expect(find.text('What did they ask you to do?'), findsOneWidget);
  });
}
