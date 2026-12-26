import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  testWidgets('07 second look + rules reachable, no auto-send', (t) async {
    await pumpApp(t);
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await scrollTo(t, find.text('Ask for a second look'));
    await t.tap(find.text('Ask for a second look'));
    await t.pumpAndSettle();
    expect(find.textContaining('Nothing is sent'), findsOneWidget);
    expect(
      find.textContaining('safe word is only an extra check'),
      findsOneWidget,
    );
  });
  testWidgets('07 call aftercare manual route', (t) async {
    await pumpApp(t);
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await scrollTo(t, find.text('Someone just called me'));
    await t.tap(find.text('Someone just called me'));
    await t.pumpAndSettle();
    expect(find.textContaining('ask you to move money'), findsWidgets);
  });
}
