import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  testWidgets('08 recovery first action + do not send more', (t) async {
    await pumpApp(t);
    await t.tap(find.text('I already paid'));
    await t.pumpAndSettle();
    expect(find.textContaining('Do not send more money'), findsOneWidget);
    expect(find.textContaining('verified December 19, 2026'), findsOneWidget);
  });
}
