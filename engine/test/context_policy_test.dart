import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  test('06-A routine known recipient stays L0', () {
    final d = evaluateContext(const ContextAnswers(newRecipient: false));
    expect(d.minimumLevel, 0);
  });
  test('06-B new recipient or unknown amount at least L1', () {
    expect(evaluateContext(const ContextAnswers(newRecipient: true)).minimumLevel, greaterThanOrEqualTo(1));
    expect(evaluateContext(const ContextAnswers(amountKnown: false)).minimumLevel, greaterThanOrEqualTo(1));
  });
  test('06-C secrecy or stay-on-call at least L2', () {
    expect(evaluateContext(const ContextAnswers(secrecy: true)).minimumLevel, greaterThanOrEqualTo(2));
    expect(evaluateContext(const ContextAnswers(stayOnCall: true)).minimumLevel, greaterThanOrEqualTo(2));
  });
  test('06-D hard signals L3 even small or missing amount', () {
    for (final a in [
      const ContextAnswers(lieToBank: true, amountKnown: false),
      const ContextAnswers(moveSavings: true),
      const ContextAnswers(giftCardCodes: true),
      const ContextAnswers(payToUnlock: true),
    ]) {
      expect(evaluateContext(a).minimumLevel, 3);
    }
  });
  test('06-E already paid plus second fee: recovery first', () {
    final d = evaluateContext(const ContextAnswers(status: PaymentStatus.wantsMore));
    expect(d.recoveryFirst, isTrue);
    expect(d.doNotSendMore, isTrue);
    expect(d.minimumLevel, 3);
  });
  test('06-F higher intervention remains when combined', () {
    final d = evaluateContext(const ContextAnswers(secrecy: true));
    expect(combineLevels(0, d), 2);
    expect(combineLevels(3, d), 3);
  });
}
