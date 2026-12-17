import 'models.dart';
import 'normalize.dart';

/// Structured payment extraction: amount, rail, new-payee and deadline
/// facts pulled out of a message.
///
/// Extraction runs on the normalized and leet copies of the text (see
/// normalize.dart), so obfuscated rails (`g1ft cards`, `w i r e
/// transfer`, a Cyrillic letter in `bitcоin`) are still caught, while
/// every quoted evidence span is mapped back to the original text.
///
/// Design choices, deliberately simple and predictable:
///
/// * **Rail**: the first rail mentioned in the text wins. Overlapping
///   mentions at the same spot prefer the more specific rail, so
///   `bitcoin atm` is [PaymentRail.cryptoAtm], not [PaymentRail.crypto].
/// * **Amount**: several forms are recognized (`$5,000`, `5000 dollars`,
///   `$5k`, `five thousand dollars`, `two hundred fifty`). When several
///   amounts appear, the one closest to payment language ("send",
///   "pay", a rail mention) wins over, say, an account balance quoted
///   earlier in the message. A bare `5k` only counts with money context
///   nearby, so `5k run` is not money. Bare number words need a scale
///   word (`hundred`/`thousand`/`million`), a `dollars` suffix, or
///   money context, so `three days` and `one hundred people` are not
///   amounts.
/// * **Deadlines** are reported as plain phrases (`today`,
///   `within 2 hours`) in the order found, de-duplicated.
///
/// Extraction is descriptive, not a verdict: "see you today, I paid by
/// Venmo" extracts a rail and a deadline from an ordinary message. The
/// engine's risk scoring decides what the facts mean together.
PaymentExtraction extractPayment(String text) {
  final normalized = normalizeText(text);
  final rail = _extractRail(normalized);
  final amount = _extractAmount(normalized, railSpan: rail?.span);
  final payee = _extractPayee(normalized);
  final deadlines = _extractDeadlines(normalized);

  String? evidence(({int start, int end})? span) =>
      span == null ? null : text.substring(span.start, span.end);

  return PaymentExtraction(
    amountUsd: amount?.value,
    rail: rail?.rail,
    railDetail: rail?.detail,
    payeeIsNew: payee != null,
    deadlineWords: deadlines,
    amountEvidence: evidence(amount?.span),
    amountStart: amount?.span.start,
    amountEnd: amount?.span.end,
    railEvidence: evidence(rail?.span),
    railStart: rail?.span.start,
    railEnd: rail?.span.end,
    payeeEvidence: evidence(payee),
    payeeStart: payee?.start,
    payeeEnd: payee?.end,
  );
}

/// The two matchable copies of the text, each with its span mapper back
/// to original offsets.
List<({String copy, ({int start, int end}) Function(int, int) mapSpan})>
    _copies(NormalizedText normalized) => [
          (copy: normalized.text, mapSpan: normalized.mapSpan),
          (copy: normalized.leetText, mapSpan: normalized.mapLeetSpan),
        ];

// ---------------------------------------------------------------------------
// Rail
// ---------------------------------------------------------------------------

class _RailPattern {
  _RailPattern(this.rail, String source) : regex = RegExp(source);

  final PaymentRail rail;

  /// Patterns run on normalized (lowercase) text. Capture group 1, when
  /// present, is the brand/app token reported as the rail detail.
  final RegExp regex;
}

_RailPattern _r(PaymentRail rail, String source) => _RailPattern(rail, source);

final List<_RailPattern> _railPatterns = [
  // Crypto ATM before plain crypto: same start, more specific rail.
  _r(PaymentRail.cryptoAtm, r'\b(bitcoin|btc|crypto(?:currency)?)\s+atm\b'),
  _r(
    PaymentRail.cryptoAtm,
    r'\batm\b[^.!?\n]{0,30}\b(bitcoin|btc|crypto(?:currency)?)\b',
  ),
  // Gift cards: branded, store cards that are inherently gift cards,
  // then the generic phrase. "Visa card" alone is not enough (it is
  // usually a credit card); "Visa gift card" is.
  _r(
    PaymentRail.giftCard,
    r"\b(apple|steam|google play|target|walmart|amazon|visa|mastercard|"
    r"american express|amex|best buy|ebay|sephora|nike|home depot|"
    r"lowe'?s|xbox|playstation|nintendo|razer gold|vanilla)\s+gift\s+cards?\b",
  ),
  _r(
    PaymentRail.giftCard,
    r'\b(steam|google play|xbox|playstation|nintendo|razer gold)\s+cards?\b',
  ),
  _r(PaymentRail.giftCard, r'\bgift\s+(?:cards?|certificates?)\b'),
  _r(
    PaymentRail.p2p,
    r'\b(zelle|venmo|cash app|paypal|apple pay|google pay)\b',
  ),
  _r(PaymentRail.wire, r'\b(western union|moneygram)\b'),
  _r(PaymentRail.wire, r'\bwire\s+transfer\b'),
  _r(PaymentRail.wire, r'\bbank\s+wire\b'),
  _r(PaymentRail.wire, r'\bswift\s+transfer\b'),
  _r(PaymentRail.wire, r'\bsend\s+(?:a\s+)?wire\b'),
  _r(PaymentRail.wire, r'\b(?:by|via|through)\s+wire\b'),
  _r(PaymentRail.wire, r'\bwire\b(?=\s+(?:me|us|the money|money|\$|\d))'),
  _r(
    PaymentRail.wire,
    r'\bwire\b(?=\s+(?:a|one|two|three|four|five|six|seven|eight|nine|'
    r'ten|eleven|twelve|twenty|thirty|forty|fifty|sixty|seventy|eighty|'
    r'ninety|hundred|thousand|million)\b)',
  ),
  _r(PaymentRail.cashCourier, r'\bcash\s+courier\b'),
  _r(
    PaymentRail.cashCourier,
    r'\bcourier\b[^.!?\n]{0,40}\b(?:cash|money|envelope|pick\s?up)\b',
  ),
  _r(
    PaymentRail.cashCourier,
    r'\bhand\s+(?:the\s+)?(?:cash|money|envelope)\s+to\b',
  ),
  _r(
    PaymentRail.cashCourier,
    r'\bgive\s+(?:the\s+)?cash\s+to\s+(?:a|the|our)\b',
  ),
  _r(PaymentRail.cashCourier, r'\bcash\s+pick\s?up\b'),
  _r(PaymentRail.cashCourier, r'\bpick\s+up\s+(?:the\s+)?cash\b'),
  _r(PaymentRail.cashCourier, r'\benvelope\s+of\s+cash\b'),
  _r(
    PaymentRail.cashCourier,
    r'\bleave\s+(?:the\s+)?(?:cash|money|envelope)\s+(?:at|by|outside|on)\b',
  ),
  _r(
    PaymentRail.cashCourier,
    r'\bwithdraw\s+(?:the\s+)?cash\b[^.!?\n]{0,60}\b(?:courier|hand|envelope)\b',
  ),
  // Overnight mail needs the overnight/envelope-of-cash element; a plain
  // "FedEx package" mention is a delivery, not a payment rail.
  _r(
    PaymentRail.overnightMail,
    r'\b(fedex|ups|dhl|usps)\b[^.!?\n]{0,40}\bovernight\b',
  ),
  _r(
    PaymentRail.overnightMail,
    r'\bovernight\b[^.!?\n]{0,40}\b(fedex|ups|dhl|usps)\b',
  ),
  _r(
    PaymentRail.overnightMail,
    r'\b(?:cash|money)\b[^.!?\n]{0,40}\b(fedex|ups|dhl)\s+envelope\b',
  ),
  _r(
    PaymentRail.overnightMail,
    r'\b(fedex|ups|dhl)\s+envelope\b[^.!?\n]{0,40}\b(?:cash|money)\b',
  ),
  _r(
    PaymentRail.overnightMail,
    r'\bovernight\s+(?:envelope|package|mail|delivery)\b',
  ),
  _r(
    PaymentRail.overnightMail,
    r'\bmail\s+(?:it|the cash|the money|cash|money)\s+overnight\b',
  ),
  _r(
    PaymentRail.overnightMail,
    r'\bsend\s+(?:it|cash|money|the cash|the money)\b[^.!?\n]{0,30}\bovernight\b',
  ),
  // Check needs a payment verb or a bank-check phrase; "check the mail"
  // and "check your balance" are not rails.
  _r(PaymentRail.check, r"\b(cashier'?s check|certified check)\b"),
  _r(PaymentRail.check, r'\bdeposit\s+(?:the|this|that|a)\s+check\b'),
  _r(PaymentRail.check, r'\bcash\s+(?:the|this|that|a)\s+check\b'),
  _r(
    PaymentRail.check,
    r'\bcheck\s+(?:to|for)\s+(?:fund|buy|cover|equipment)\b',
  ),
  _r(PaymentRail.check, r'\bpayroll\s+check\b'),
  _r(PaymentRail.check, r'\b(?:send|mail|write|issue)\s+(?:a|the)\s+check\b'),
  _r(PaymentRail.check, r'\bcheck\s+for\b(?=\s*\$)'),
  _r(
    PaymentRail.crypto,
    r'\b(bitcoin|btc|ethereum|eth|usdt|tether|cryptocurrency|crypto)\b',
  ),
  _r(PaymentRail.crypto, r'\bwallet\s+address\b'),
  _r(
    PaymentRail.other,
    r'\b(money order|prepaid debit card|prepaid card|gold bars?|'
    r'bank transfer|ach transfer|ach payment)\b',
  ),
];

/// Canonical display names for brand/app tokens captured by rail
/// patterns (keys are the lowercase normalized token).
const _detailNames = <String, String>{
  'zelle': 'Zelle',
  'venmo': 'Venmo',
  'cash app': 'Cash App',
  'paypal': 'PayPal',
  'apple pay': 'Apple Pay',
  'google pay': 'Google Pay',
  'western union': 'Western Union',
  'moneygram': 'MoneyGram',
  'apple': 'Apple',
  'steam': 'Steam',
  'google play': 'Google Play',
  'target': 'Target',
  'walmart': 'Walmart',
  'amazon': 'Amazon',
  'visa': 'Visa',
  'mastercard': 'Mastercard',
  'american express': 'American Express',
  'amex': 'American Express',
  'best buy': 'Best Buy',
  'ebay': 'eBay',
  'sephora': 'Sephora',
  'nike': 'Nike',
  'home depot': 'Home Depot',
  "lowe's": "Lowe's",
  'xbox': 'Xbox',
  'playstation': 'PlayStation',
  'nintendo': 'Nintendo',
  'razer gold': 'Razer Gold',
  'vanilla': 'Vanilla',
  'bitcoin': 'Bitcoin',
  'btc': 'Bitcoin',
  'ethereum': 'Ethereum',
  'eth': 'Ethereum',
  'usdt': 'USDT',
  'tether': 'Tether',
  'crypto': 'Crypto',
  'cryptocurrency': 'Crypto',
  'fedex': 'FedEx',
  'ups': 'UPS',
  'dhl': 'DHL',
  'usps': 'USPS',
  "cashier's check": "Cashier's check",
  'certified check': 'Certified check',
  'money order': 'Money order',
  'prepaid debit card': 'Prepaid debit card',
  'prepaid card': 'Prepaid card',
  'gold bar': 'Gold',
  'gold bars': 'Gold',
  'bank transfer': 'Bank transfer',
  'ach transfer': 'ACH',
  'ach payment': 'ACH',
};

/// Tie-breaker when two rails start at the same offset: the more
/// specific / harder-to-reverse rail describes the payment better.
int _railSpecificity(PaymentRail rail) => switch (rail) {
      PaymentRail.cryptoAtm => 5,
      PaymentRail.giftCard => 4,
      PaymentRail.cashCourier => 4,
      PaymentRail.overnightMail => 4,
      PaymentRail.crypto => 3,
      PaymentRail.wire => 3,
      PaymentRail.p2p => 3,
      PaymentRail.check => 2,
      PaymentRail.other => 1,
    };

({PaymentRail rail, String? detail, ({int start, int end}) span})? _extractRail(
  NormalizedText normalized,
) {
  final candidates =
      <({PaymentRail rail, String? detail, ({int start, int end}) span})>[];
  for (final (:copy, :mapSpan) in _copies(normalized)) {
    for (final pattern in _railPatterns) {
      for (final match in pattern.regex.allMatches(copy)) {
        final token = match.groupCount >= 1 ? match.group(1) : null;
        candidates.add((
          rail: pattern.rail,
          detail: token == null ? null : _detailNames[token],
          span: mapSpan(match.start, match.end),
        ));
      }
    }
  }
  if (candidates.isEmpty) return null;
  candidates.sort((a, b) {
    final byStart = a.span.start.compareTo(b.span.start);
    if (byStart != 0) return byStart;
    final bySpecificity = _railSpecificity(
      b.rail,
    ).compareTo(_railSpecificity(a.rail));
    if (bySpecificity != 0) return bySpecificity;
    // Same spot, same rail: the longer mention usually carries the
    // brand ("Apple gift card" over "gift card").
    return (b.span.end - b.span.start).compareTo(a.span.end - a.span.start);
  });
  final first = candidates.first;
  if (first.detail != null) return first;
  // A generic mention that starts earlier ("send it UPS overnight")
  // should not hide the branded mention inside it ("UPS overnight").
  for (final candidate in candidates) {
    if (candidate.rail == first.rail &&
        candidate.detail != null &&
        candidate.span.start < first.span.end &&
        first.span.start < candidate.span.end) {
      return candidate;
    }
  }
  return first;
}

// ---------------------------------------------------------------------------
// Amount
// ---------------------------------------------------------------------------

class _AmountCandidate {
  _AmountCandidate({
    required this.value,
    required this.span,
    required this.score,
  });

  final double value;

  /// Span in the original text.
  final ({int start, int end}) span;

  /// Selection score: explicit money markers and proximity to payment
  /// language. Higher wins; ties go to the earliest mention.
  double score;
}

final RegExp _moneyContext = RegExp(
  r'\b(send|pay|paid|transfer|wire|withdraw|deposit|buy|money|cash|fee|'
  r'bail|owe|owed|borrow|lend|refund|payment|gift cards?|bitcoin|crypto|'
  r'zelle|venmo|cash app|dollars?|grand)\b|\$',
);

/// Words that, right after a number, mean it is counting something other
/// than money.
const _nonMoneyNouns = {
  'people',
  'person',
  'years',
  'year',
  'miles',
  'kilometers',
  'days',
  'day',
  'hours',
  'hour',
  'minutes',
  'minute',
  'seconds',
  'times',
  'items',
  'followers',
  'students',
  'residents',
  'votes',
  'words',
  'pages',
  'feet',
  'acres',
  'homes',
  'jobs',
  'cases',
  'percent',
  'points',
  'calories',
  'steps',
};

String? _followingWord(String copy, int end) {
  final match = RegExp(r'^\s*([a-z]+|%)').firstMatch(copy.substring(end));
  return match?.group(1);
}

bool _hasMoneyContext(String copy, int start, int end, {int radius = 48}) {
  final before = copy.substring(start - radius < 0 ? 0 : start - radius, start);
  final after = copy.substring(
    end,
    end + radius > copy.length ? copy.length : end + radius,
  );
  return _moneyContext.hasMatch(before) || _moneyContext.hasMatch(after);
}

const _num = r'(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d{1,2})?';

double _parseNum(String s) => double.parse(s.replaceAll(',', ''));

double _scaleOf(String? scale) => switch (scale) {
      'k' || 'thousand' || 'grand' => 1000.0,
      'm' || 'million' => 1000000.0,
      _ => 1.0,
    };

_AmountCandidate? _extractAmount(
  NormalizedText normalized, {
  ({int start, int end})? railSpan,
}) {
  final candidates = <_AmountCandidate>[];
  for (final (:copy, :mapSpan) in _copies(normalized)) {
    void add(double value, int start, int end, {bool explicit = false}) {
      if (value < 0) return;
      var score = explicit ? 2.0 : 0.0;
      if (_hasMoneyContext(copy, start, end)) score += 3;
      // A quoted balance is context, not the amount being moved. Only
      // penalize when "balance" immediately precedes this amount
      // ("balance is $50,000"), not a later amount in the next sentence.
      final before = copy.substring(start - 32 < 0 ? 0 : start - 32, start);
      final balanceAt = before.lastIndexOf('balance');
      if (balanceAt >= 0 &&
          before.length - (balanceAt + 'balance'.length) <= 16 &&
          !before.substring(balanceAt).contains('.')) {
        score -= 3;
      }
      candidates.add(
        _AmountCandidate(value: value, span: mapSpan(start, end), score: score),
      );
    }

    // $5,000 / $5k / $5.5k / $2 million
    for (final m in RegExp(
      r'\$\s*(' + _num + r')(?:\s*(k|thousand|million|grand|m)\b)?',
    ).allMatches(copy)) {
      add(
        _parseNum(m.group(1)!) * _scaleOf(m.group(2)),
        m.start,
        m.end,
        explicit: true,
      );
    }
    // USD 5000 / usd 5k
    for (final m in RegExp(
      r'\busd\s*(' + _num + r')(?:\s*(k|thousand|million|m)\b)?',
    ).allMatches(copy)) {
      add(
        _parseNum(m.group(1)!) * _scaleOf(m.group(2)),
        m.start,
        m.end,
        explicit: true,
      );
    }
    // 5000 dollars / 5 thousand dollars / 5k dollars / 5000 usd
    for (final m in RegExp(
      r'\b(' +
          _num +
          r')(?:\s*(k|thousand|million|m)\b)?\s*(?:dollars?|usd|bucks)\b',
    ).allMatches(copy)) {
      add(
        _parseNum(m.group(1)!) * _scaleOf(m.group(2)),
        m.start,
        m.end,
        explicit: true,
      );
    }
    // 5 grand
    for (final m in RegExp(r'\b(' + _num + r')\s+grand\b').allMatches(copy)) {
      add(_parseNum(m.group(1)!) * 1000, m.start, m.end, explicit: true);
    }
    // Bare 5k: money only with payment context nearby, and never for a
    // race ("5k run" stays a run even next to the word "charity").
    for (final m in RegExp(r'\b(\d+(?:\.\d+)?)k\b').allMatches(copy)) {
      final following = _followingWord(copy, m.end);
      if (const {
        'run',
        'race',
        'walk',
        'marathon',
        'ride',
      }.contains(following)) {
        continue;
      }
      if (!_hasMoneyContext(copy, m.start, m.end)) continue;
      add(double.parse(m.group(1)!) * 1000, m.start, m.end);
    }
    // Number words: five thousand dollars, two hundred fifty, ...
    for (final candidate in _wordAmountCandidates(copy)) {
      add(
        candidate.value,
        candidate.start,
        candidate.end,
        explicit: candidate.explicit,
      );
    }
  }

  if (candidates.isEmpty) return null;

  // Amounts near the rail mention are the amount being moved by it.
  if (railSpan != null) {
    for (final candidate in candidates) {
      final gap = candidate.span.end <= railSpan.start
          ? railSpan.start - candidate.span.end
          : candidate.span.start >= railSpan.end
              ? candidate.span.start - railSpan.end
              : 0;
      if (gap <= 60) candidate.score += 2;
    }
  }

  // Drop overlapping duplicates (the same amount found in both copies,
  // or by two patterns), keeping the stronger / longer mention.
  candidates.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    final byLength = (b.span.end - b.span.start).compareTo(
      a.span.end - a.span.start,
    );
    if (byLength != 0) return byLength;
    return a.span.start.compareTo(b.span.start);
  });
  final kept = <_AmountCandidate>[];
  for (final candidate in candidates) {
    final overlaps = kept.any(
      (k) =>
          candidate.span.start < k.span.end &&
          k.span.start < candidate.span.end,
    );
    if (!overlaps) kept.add(candidate);
  }
  kept.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return a.span.start.compareTo(b.span.start);
  });
  return kept.first;
}

// --- Number words -----------------------------------------------------------

const _ones = {
  'zero': 0,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
};
const _teens = {
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'thirteen': 13,
  'fourteen': 14,
  'fifteen': 15,
  'sixteen': 16,
  'seventeen': 17,
  'eighteen': 18,
  'nineteen': 19,
};
const _tens = {
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fifty': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
};
const _scales = {'thousand': 1000, 'million': 1000000, 'billion': 1000000000};

class _Token {
  const _Token(this.word, this.start, this.end);
  final String word;
  final int start;
  final int end;
}

List<_Token> _tokens(String copy) {
  final tokens = <_Token>[];
  for (final match in RegExp(r'[a-z]+(?:-[a-z]+)*').allMatches(copy)) {
    var offset = match.start;
    for (final part in match.group(0)!.split('-')) {
      tokens.add(_Token(part, offset, offset + part.length));
      offset += part.length + 1; // the hyphen
    }
  }
  return tokens;
}

/// Parses number-word phrases ("two hundred fifty thousand") starting at
/// each token. A small recursive-descent grammar:
///
///   amount := group (scale group?)*     (scales strictly descending)
///   group  := under100 [hundred [[and] under100]] | hundred ...
///   under100 := tens [one] | teen | one | a/an (before a scale word)
class _WordAmountParser {
  _WordAmountParser(this.tokens);

  final List<_Token> tokens;
  int pos = 0;

  String? get _peek => pos < tokens.length ? tokens[pos].word : null;

  int? _under100() {
    final word = _peek;
    if (word == null) return null;
    if (_tens.containsKey(word)) {
      var value = _tens[word]!;
      pos++;
      final one = _peek == null ? null : _ones[_peek];
      if (one != null && one > 0) {
        value += one;
        pos++;
      }
      return value;
    }
    if (_teens.containsKey(word)) {
      pos++;
      return _teens[word];
    }
    if (_ones.containsKey(word)) {
      pos++;
      return _ones[word];
    }
    // "a thousand", "a hundred dollars": a/an counts as one only when a
    // scale (or dollars/grand) follows, never on its own.
    if ((word == 'a' || word == 'an') &&
        pos + 1 < tokens.length &&
        const {
          'hundred',
          'thousand',
          'million',
          'billion',
          'grand',
        }.contains(tokens[pos + 1].word)) {
      pos++;
      return 1;
    }
    return null;
  }

  /// Parses a 0..999-ish group. Returns the value and whether a
  /// `hundred` was part of it.
  ({int value, bool hundred})? _group() {
    if (_peek == 'hundred') {
      pos++;
      var value = 100;
      final rest = _optionalAndUnder100();
      if (rest != null) value += rest;
      return (value: value, hundred: true);
    }
    final under = _under100();
    if (under == null) return null;
    if (_peek == 'hundred' && under > 0) {
      pos++;
      var value = under * 100;
      final rest = _optionalAndUnder100();
      if (rest != null) value += rest;
      return (value: value, hundred: true);
    }
    return (value: under, hundred: false);
  }

  /// `[and] under100` after a hundred/scale, backtracking over a lone
  /// `and` that turns out not to introduce a number ("five hundred and
  /// counting" keeps the phrase at "five hundred").
  int? _optionalAndUnder100() {
    final saved = pos;
    if (_peek == 'and') pos++;
    final value = _under100();
    if (value == null) {
      pos = saved;
      return null;
    }
    return value;
  }

  /// Parses a full phrase at [pos]. On success [pos] is just past the
  /// phrase; on failure it is unchanged.
  ({double value, bool hundred, bool scale, int endToken})? phrase() {
    final saved = pos;
    final first = _group();
    if (first == null) {
      pos = saved;
      return null;
    }
    var hundred = first.hundred;
    var scale = false;
    var total = 0;
    var group = first.value;
    var lastScale = 1 << 62;
    while (_peek != null && _scales.containsKey(_peek)) {
      final scaleValue = _scales[_peek]!;
      if (scaleValue >= lastScale) break; // "five thousand thousand"
      lastScale = scaleValue;
      scale = true;
      pos++;
      total += group * scaleValue;
      // Optional remainder group: "five thousand [and] fifty".
      final beforeRemainder = pos;
      if (_peek == 'and') pos++;
      final remainder = _group();
      if (remainder == null) {
        pos = beforeRemainder;
        group = 0;
        break;
      }
      hundred = hundred || remainder.hundred;
      group = remainder.value;
      if (_peek == null || !_scales.containsKey(_peek)) {
        total += group;
        group = 0;
        break;
      }
    }
    if (!scale) total = group;
    return (
      value: total.toDouble(),
      hundred: hundred,
      scale: scale,
      endToken: pos,
    );
  }
}

List<({double value, int start, int end, bool explicit})> _wordAmountCandidates(
  String copy,
) {
  final tokens = _tokens(copy);
  final results = <({double value, int start, int end, bool explicit})>[];
  for (var i = 0; i < tokens.length; i++) {
    final parser = _WordAmountParser(tokens)..pos = i;
    final phrase = parser.phrase();
    if (phrase == null || phrase.endToken <= i) continue;

    var value = phrase.value;
    var endToken = phrase.endToken;
    var explicit = false;

    final suffix = endToken < tokens.length ? tokens[endToken].word : null;
    if (suffix == 'dollars' ||
        suffix == 'dollar' ||
        suffix == 'usd' ||
        suffix == 'bucks') {
      explicit = true;
      endToken++;
      // "fifty dollars and twenty cents"
      if (endToken + 2 < tokens.length &&
          tokens[endToken].word == 'and' &&
          tokens[endToken + 2].word == 'cents') {
        final centsParser = _WordAmountParser(tokens)..pos = endToken + 1;
        final cents = centsParser._under100();
        if (cents != null && cents < 100) {
          value += cents / 100;
          endToken += 3;
        }
      }
    } else if (suffix == 'grand' && !phrase.scale) {
      explicit = true;
      value *= 1000;
      endToken++;
    } else if (suffix == 'cents') {
      explicit = true;
      value /= 100;
      endToken++;
    }

    final start = tokens[i].start;
    final end = tokens[endToken - 1].end;
    final following = endToken < tokens.length ? tokens[endToken].word : null;

    if (!explicit) {
      // Bare number words are money only with a scale/hundred element
      // or payment language nearby, and not when counting other things
      // ("one hundred people", "three days").
      if (following != null && _nonMoneyNouns.contains(following)) continue;
      if (following == '%') continue;
      final moneyContext = _hasMoneyContext(copy, start, end, radius: 40);
      if (!phrase.scale && !phrase.hundred && !moneyContext) continue;
      // "two thousand twenty six" with no payment language is a year,
      // not an amount. ("two thousand" alone stays an amount.)
      if (phrase.scale && value > 2000 && value < 2100 && !moneyContext) {
        continue;
      }
    }
    if (value <= 0 && !explicit) continue;
    results.add((value: value, start: start, end: end, explicit: explicit));
    // Skip past this phrase so its tail ("hundred fifty" inside "two
    // hundred fifty") is not re-reported as a second amount.
    i = endToken - 1;
  }
  return results;
}

// ---------------------------------------------------------------------------
// New payee
// ---------------------------------------------------------------------------

final List<RegExp> _payeePatterns = [
  RegExp(
    r'\bnew\s+(?:account|payee|recipient|beneficiary|bank details|'
    r'account details|payment details)\b',
  ),
  RegExp(
    r'\b(?:account|details|number)\s+(?:they|he|she)\s+'
    r'(?:provided|gave|sent)\b',
  ),
  RegExp(r"\bname\s+you\s+(?:don'?t|do not)\s+recognize\b"),
  RegExp(
    r"\b(?:don'?t|do not)\s+recognize\s+(?:the\s+)?"
    r'(?:name|account|payee|recipient)\b',
  ),
  RegExp(r'\bunfamiliar\s+(?:payee|account|recipient|name)\b'),
  RegExp(r'\bunknown\s+(?:payee|recipient)\b'),
  RegExp(r'\bfirst\s+time\s+(?:sending|paying|transferring)\b'),
  RegExp(r'\bnever\s+(?:sent|paid|transferred)\b[^.!?\n]{0,30}\bbefore\b'),
  RegExp(r'\b(?:updated|changed)\s+(?:bank|account|payment)\s+details\b'),
  RegExp(
    r'\baccount\s+in\s+(?:a\s+)?(?:company\s+)?name\b'
    r'[^.!?\n]{0,30}\brecognize\b',
  ),
  RegExp(r'\bpayee\s+you\s+(?:have\s+)?never\b'),
];

({int start, int end})? _extractPayee(NormalizedText normalized) {
  ({int start, int end})? best;
  for (final (:copy, :mapSpan) in _copies(normalized)) {
    for (final pattern in _payeePatterns) {
      for (final match in pattern.allMatches(copy)) {
        final span = mapSpan(match.start, match.end);
        if (best == null ||
            span.start < best.start ||
            (span.start == best.start && span.end > best.end)) {
          best = span;
        }
      }
    }
  }
  return best;
}

// ---------------------------------------------------------------------------
// Deadlines
// ---------------------------------------------------------------------------

const _hourCounts =
    r'(?:\d+|one|two|three|four|five|six|seven|eight|nine|ten|eleven|'
    r'twelve|twenty[ -]four)';

final List<RegExp> _deadlinePatterns = [
  RegExp(
    r'\bwithin\s+(?:the\s+next\s+)?' +
        _hourCounts +
        r'\s+(?:hours?|minutes?|mins?)\b',
  ),
  RegExp(
    r'\bin\s+the\s+next\s+' + _hourCounts + r'\s+(?:hours?|minutes?|mins?)\b',
  ),
  RegExp(r'\bby\s+(?:the\s+)?end\s+of\s+(?:the\s+)?day\b'),
  RegExp(r'\bbefore\s+(?:midnight|noon|the\s+end\s+of\s+(?:the\s+)?day)\b'),
  RegExp(r'\bexpires?\s+(?:today|tonight|soon)\b'),
  RegExp(r'\bdeadline\s+(?:is\s+)?today\b'),
  RegExp(r'\btoday\s+only\b'),
  RegExp(r'\bas\s+soon\s+as\s+possible\b'),
  RegExp(r'\bright\s+(?:now|away)\b'),
  RegExp(r'\b(?:act|pay|respond|call|click)\s+now\b'),
  RegExp(r'\btime\s+is\s+running\s+out\b'),
  RegExp(r'\blast\s+chance\b'),
  RegExp(r'\bimmediately\b'),
  RegExp(r'\burgently\b'),
  RegExp(r'\burgent\b'),
  RegExp(r'\basap\b'),
  RegExp(r'\btonight\b'),
  RegExp(r'\btoday\b'),
];

List<String> _extractDeadlines(NormalizedText normalized) {
  final found = <({String phrase, ({int start, int end}) span})>[];
  for (final (:copy, :mapSpan) in _copies(normalized)) {
    for (final pattern in _deadlinePatterns) {
      for (final match in pattern.allMatches(copy)) {
        found.add((
          // The copy's wording is the plain form: lowercase, and
          // de-obfuscated in the leet copy ("t0day" -> "today").
          phrase: copy.substring(match.start, match.end),
          span: mapSpan(match.start, match.end),
        ));
      }
    }
  }
  // Longest mention wins where phrases overlap ("expires today" over
  // the "today" inside it); report in text order, de-duplicated.
  found.sort((a, b) {
    final byStart = a.span.start.compareTo(b.span.start);
    if (byStart != 0) return byStart;
    return (b.span.end - b.span.start).compareTo(a.span.end - a.span.start);
  });
  final kept = <({String phrase, ({int start, int end}) span})>[];
  for (final candidate in found) {
    final overlaps = kept.any(
      (k) =>
          candidate.span.start < k.span.end &&
          k.span.start < candidate.span.end,
    );
    if (!overlaps) kept.add(candidate);
  }
  final seen = <String>{};
  return [
    for (final candidate in kept)
      if (seen.add(candidate.phrase)) candidate.phrase,
  ];
}
