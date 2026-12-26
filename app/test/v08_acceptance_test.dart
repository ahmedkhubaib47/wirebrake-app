import 'package:flutter_test/flutter_test.dart';
import 'helpers.dart';

void main() {
  testWidgets('08 recovery first action + do not send more', (t) async {
    await pumpApp(t);
    await openRecovery(t);
    expect(find.textContaining('Do not send more money'), findsOneWidget);
    expect(find.textContaining('read December 25, 2026'), findsOneWidget);
  });
}
