import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/features/compare/payment_comparison.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  test(
    'identifies changed payment, number and domain without returning values',
    () {
      final report = compareRequests(
        r'Wire $1,500 to the account ending in 0123. Call (212) 555-0161. '
            'Email pay@example.org.',
        'Pay USD 1800 by Zelle to ****8123. Call 212-555-0131. '
            'Email pay@elsewhere.example.',
      );
      expect(report, {
        for (final field in PaymentDetail.values) field: Difference.changed,
      });
      expect(report.toString(), isNot(contains('8123')));
      expect(report.toString(), isNot(contains('elsewhere')));
    },
  );

  test('common US formatting, casing and repeated amounts are equivalent', () {
    expect(
      compareRequests(
        r'Wire $1,200.00 to ****0123. Visit https://www.EXAMPLE.org/'
            ' or call +1 (202) 555-0143.',
        r'Send USD 1200.0 ($1200) by bank wire to account ending in 0123. '
            'Call 2025550143. Visit www.example.org.',
      ),
      isEmpty,
    );
  });

  test('new, missing and different fields have distinct labels', () {
    expect(
      compareRequests(
        r'Wire $250 to the account ending 2198.',
        r'Wire $250 and $50. Visit https://example.com.',
      ),
      {
        PaymentDetail.amount: Difference.changed,
        PaymentDetail.account: Difference.missing,
        PaymentDetail.domain: Difference.added,
      },
    );
  });

  test('a URL with user info does not hide the destination', () {
    expect(
      compareRequests(
        'https://example.com',
        'https://example.com@other.example/pay',
      ),
      {PaymentDetail.domain: Difference.changed},
    );
  });

  test('ordinary text and invisible spacing in a dollar amount', () {
    expect(compareRequests('Good morning', 'Hello'), isEmpty);
    expect(compareRequests('Please check with the bank', 'Hello'), isEmpty);
    expect(compareRequests(r'Pay $23', 'Pay \$2\u200b4'), {
      PaymentDetail.amount: Difference.changed,
    });
  });

  test('rejects blank or oversized inputs rather than silently clipping', () {
    expect(() => compareRequests('  ', 'text'), throwsFormatException);
    expect(
      () => compareRequests('text', 'x' * (ScamEngine.maxInputChars + 1)),
      throwsFormatException,
    );
    expect(
      () => compareRequests('text', r'$' + '1,000' * 3500),
      returnsNormally,
    );
  });

  test('reversing messages reverses only one-sided differences', () {
    final random = Random(125);
    const snippets = [
      'Zelle',
      'wire',
      'example',
      'hello',
      r'$1,300',
      '****1000',
      'https://example.org',
      'Venmo',
      '****1234',
      '202-555-0143',
      'USD 1450.00',
      'https://example.net',
      '\u202E',
      '\u200b',
    ];
    String request() => List.generate(
      8,
      (_) => snippets[random.nextInt(snippets.length)],
    ).join(' ');
    for (var i = 0; i < 32; i++) {
      final a = request();
      final b = request();
      final forward = compareRequests(a, b);
      expect(compareRequests(a, a), isEmpty);
      expect(compareRequests(b, a), {
        for (final field in forward.entries)
          field.key: switch (field.value) {
            Difference.added => Difference.missing,
            Difference.missing => Difference.added,
            Difference.changed => Difference.changed,
          },
      });
    }
  });
}
