import 'package:wirebrake_engine/wirebrake_engine.dart';

enum PaymentDetail {
  amount('Dollar amount'),
  account('Account ending'),
  method('Payment method'),
  phone('US phone number'),
  domain('Website or email domain');

  const PaymentDetail(this.label);
  final String label;
}

enum Difference { changed, added, missing }

/// The details found in each message, for showing side by side. Phone
/// numbers are cut to their last four digits. Nothing here is a link or a
/// button, so a number from a message can't be tapped by mistake.
Map<PaymentDetail, (String, String)> maskedDetails(
  String earlier,
  String latest,
) {
  final before = _details(earlier);
  final after = _details(latest);
  String show(PaymentDetail field, Set<String> values) => [
    for (final v in values.take(4))
      switch (field) {
        PaymentDetail.amount =>
          '\$${v.endsWith('.00') ? v.substring(0, v.length - 3) : v}',
        PaymentDetail.account => 'ending in $v',
        PaymentDetail.phone => 'number ending in ${v.substring(6)}',
        _ => v,
      },
  ].join(', ');
  return {
    for (final f in PaymentDetail.values)
      f: (show(f, before[f]!), show(f, after[f]!)),
  };
}

/// Returns field names only. No raw values are stored or rendered as actions.
/// A field in just one message may simply have been omitted in the other.
Map<PaymentDetail, Difference> compareRequests(String earlier, String latest) {
  if (earlier.length > ScamEngine.maxInputChars ||
      latest.length > ScamEngine.maxInputChars ||
      earlier.trim().isEmpty ||
      latest.trim().isEmpty) {
    throw const FormatException('Enter two messages within the size limit.');
  }
  final before = _details(earlier);
  final after = _details(latest);
  final differences = <PaymentDetail, Difference>{};
  for (final field in PaymentDetail.values) {
    final old = before[field]!;
    final current = after[field]!;
    if (old.length == current.length && old.containsAll(current)) continue;
    differences[field] = old.isEmpty
        ? Difference.added
        : current.isEmpty
        ? Difference.missing
        : Difference.changed;
  }
  return differences;
}

// Compare all supported mentions, so repeating the original amount before
// asking for more money cannot hide the second amount. US formats only.
final _amount = RegExp(
  r'(?:\$|\busd\b)\s*(\d{1,3}(?:,\d{3}){1,3}|\d{1,12})(?:\.(\d{1,2}))?(?!\d|[.,]\d|[a-z])',
);
final _ending = RegExp(
  r'(?:\bending(?: in)?|\blast (?:four|4)(?: digits)?|[*•]{2,6}|\bx{2,6})'
  r'\s*[:#-]?\s*(\d{4})\b',
);
final _method = RegExp(
  r'\b(?:bank wire|wire(?: transfer)?|gift cards?|cash app|cash|venmo|zelle|'
  r'paypal|apple pay|google pay|ach|moneygram|western union|'
  r'(?:(?:by|paper|personal|cashier.s|mail a|send a) check)|'
  r'crypto(?:currency)?|bitcoin(?: atm)?|btc|debit card|credit card)\b',
);
final _phone = RegExp(
  r'(?:^|[^\d])(?:\+?1[. -]?)?\(?([2-9]\d{2})\)?[. -]?(\d{3})[. -]?(\d{4})(?!\d)',
);
// Keep separate subdomains. No URL or address is followed, copied or scored.
final _domain = RegExp(
  r'(?:https?://|www\.|@)(?:[^\s/?#@]{1,128}@)?'
  r'((?:[a-z0-9-]{1,63}\.){1,20}[a-z]{2,63})(?![a-z0-9-]|\.[a-z0-9-])',
);

Map<PaymentDetail, Set<String>> _details(String input) {
  final text = input
      .toLowerCase()
      .replaceAll(
        RegExp(r'[\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]'),
        '',
      )
      .replaceAll(RegExp(r'\s+'), ' ');
  return {
    PaymentDetail.amount: {
      for (final match in _amount.allMatches(text))
        '${int.parse(match[1]!.replaceAll(',', ''))}.${(match[2] ?? '').padRight(2, '0')}',
    },
    PaymentDetail.account: {
      for (final match in _ending.allMatches(text)) match[1]!,
    },
    PaymentDetail.method: {
      for (final match in _method.allMatches(text))
        switch (match[0]) {
          'bank wire' || 'wire transfer' => 'wire',
          'gift cards' => 'gift card',
          final String s when s.endsWith(' check') => 'check',
          'cryptocurrency' => 'crypto',
          'btc' => 'bitcoin',
          _ => match[0]!,
        },
    },
    PaymentDetail.phone: {
      for (final match in _phone.allMatches(text))
        '${match[1]}${match[2]}${match[3]}',
    },
    PaymentDetail.domain: {
      for (final match in _domain.allMatches(text))
        match[1]!.replaceFirst(RegExp(r'^www\.'), ''),
    },
  };
}
