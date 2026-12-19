import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  test('10 QR link neutralized, never opened', () {
    final p = previewQrContent('https://xn--bank-secure.example/pay');
    expect(p.kind, 'website link');
    expect(p.flags.join(' '), contains('will not open'));
  });
  test('10 QR payment instruction untrusted', () {
    final p = previewQrContent('bitcoin:bc1qexample');
    expect(p.kind, 'payment instruction');
  });
}
