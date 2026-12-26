import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  testWidgets('06 teller card exact text, hide returns to the review', (
    t,
  ) async {
    await pumpApp(t);
    await openBrake(t);
    expect(find.text('What did they ask you to do?'), findsOneWidget);
    await scrollTo(t, find.text('Show the Teller Card'));
    await t.tap(find.text('Show the Teller Card'));
    await t.pumpAndSettle();
    expect(
      find.text('Could I speak with you privately before I make this payment?'),
      findsOneWidget,
    );
    await tapLabel(t, 'Hide');
    await tapLabel(t, 'Go back');
    expect(find.text('What did they ask you to do?'), findsOneWidget);
  });
}
