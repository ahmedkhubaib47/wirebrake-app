import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  testWidgets('10 QR preview never opens', (t) async {
    await pumpApp(t);
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await scrollTo(t, find.text('Check a QR code'));
    await t.tap(find.text('Check a QR code'));
    await t.pumpAndSettle();
    expect(find.textContaining('not proof it is genuine'), findsOneWidget);
  });
}
