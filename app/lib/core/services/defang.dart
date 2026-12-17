/// Display-layer defanging of quoted evidence (v0.4).
///
/// Evidence quotes are the scammer's exact words, and the engine keeps
/// them as exact substrings internally (`isValidEvidence`). But a
/// quoted link, phone number, or email must never be usable from the
/// verdict screen: a frightened user must not be able to tap, copy,
/// or easily retype the attacker's contact details from inside
/// WireBrake's own warning. So everything rendered from a quote goes
/// through [defangForDisplay] first:
///
/// - `https://secure-bank.example.com/verify`
///   -> `hxxps://secure-bank . example . com/verify`
/// - `www.example.com` -> `www . example . com`
/// - `help@bank.example.com` -> `help [at] bank . example . com`
/// - `1-800-555-0123` -> `1 - 8 0 0 - 5 5 5 - 0 1 2 3`
///
/// The result is still readable as evidence ("that is the link they
/// sent") but is not a tappable, copy-pasteable, or auto-detectable
/// link/number. Defanging is idempotent: defanging an already
/// defanged string changes nothing, so widgets and the explainer can
/// both apply it without double-spacing.
///
/// Ordinary words, amounts (`$1,000.00`), and short numbers are left
/// alone; only contact-shaped patterns are touched. This is a
/// display transform only — it must never be applied to the stored
/// evidence or used to validate quotes, which stay exact.
library;

final _emailPattern = RegExp(
  r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+',
  caseSensitive: false,
);

final _schemeUrlPattern = RegExp(
  r'https?://[^\s<>"\)\]]+',
  caseSensitive: false,
);

final _ipPattern = RegExp(r'\b\d{1,3}(?:\.\d{1,3}){3}\b');

/// Bare domains (`example.com`, `bit.ly/abc`, `www.example.co.uk`).
/// The TLD list is deliberately explicit so ordinary dotted words
/// (`e.g.`, decimals, version numbers) are not mangled.
final _domainPattern = RegExp(
  r'\b(?:[a-z0-9-]+\.)+(?:com|net|org|gov|edu|mil|io|co|info|biz|xyz|'
  r'top|click|link|ly|me|tv|cc|us|uk|ca|au|de|fr|in|pk|site|online|'
  r'live|app|dev|bank|secure|support|help|verify|login|account)'
  r'(?:/[^\s<>"\)\]]*)?',
  caseSensitive: false,
);

/// Phone-like: 7+ digits allowing spaces, dashes, dots, parentheses,
/// and a leading +. Amounts and ISO dates are excluded in the
/// replacement callback.
final _phonePattern = RegExp(r'\+?\d[\d\s().-]{5,}\d');

final _isoDatePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

String _spaceDots(String s) => s.replaceAll('.', ' . ');

String _spaceDigitRuns(String s) =>
    s.replaceAllMapped(RegExp(r'\d+'), (m) => m.group(0)!.split('').join(' '));

/// Returns [text] with links, emails, and phone-like numbers made
/// safe to display. See the library doc for the exact transforms.
String defangForDisplay(String text) {
  var out = text;

  // Emails first, so the domain step cannot half-defang them.
  out = out.replaceAllMapped(_emailPattern, (m) {
    final email = m.group(0)!;
    final at = email.indexOf('@');
    final local = _spaceDots(email.substring(0, at));
    final domain = _spaceDots(email.substring(at + 1));
    return '$local [at] $domain';
  });

  // Scheme URLs: hxxp(s) + spaced dots. Trailing sentence
  // punctuation stays outside the defanged URL.
  out = out.replaceAllMapped(_schemeUrlPattern, (m) {
    var url = m.group(0)!;
    var trailing = '';
    while (url.isNotEmpty && '.,!?;:'.contains(url[url.length - 1])) {
      trailing = url[url.length - 1] + trailing;
      url = url.substring(0, url.length - 1);
    }
    final schemeEnd = url.indexOf('://');
    final scheme = url.substring(0, schemeEnd).toLowerCase();
    final rest = _spaceDots(url.substring(schemeEnd + 3));
    // http -> hxxp, https -> hxxps.
    return '${scheme.replaceFirst('tt', 'xx')}://$rest$trailing';
  });

  // IP addresses before bare domains / phone numbers.
  out = out.replaceAllMapped(_ipPattern, (m) => _spaceDots(m.group(0)!));

  // Bare domains and www. links.
  out = out.replaceAllMapped(_domainPattern, (m) => _spaceDots(m.group(0)!));

  // Phone-like digit sequences: space every digit so the number
  // cannot be tapped, auto-detected, or copy-pasted as-is.
  out = out.replaceAllMapped(_phonePattern, (m) {
    final match = m.group(0)!;
    final digits = match.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7) return match;
    if (_isoDatePattern.hasMatch(match.trim())) return match;
    // Already-defanged IP/domain digits (`192 . 168 . 1 . 1`).
    if (match.contains(' . ')) return match;
    // An amount like $1000000 is money, not a phone number.
    if (m.start > 0 && out[m.start - 1] == r'$') return match;
    final spaced = _spaceDigitRuns(
      match.replaceAll('-', ' - ').replaceAll('.', ' . '),
    );
    return spaced.replaceAll(RegExp(r' {2,}'), ' ');
  });

  return out;
}

/// True when [text] contains a contact pattern in either live or
/// already-defanged form. Used to reject model-generated explanation
/// sentences that smuggle the attacker's contact details back in,
/// defanged or not: generated sentences must contain no contact
/// details at all, only the quoted evidence may show them (defanged
/// at display time).
bool containsContactPattern(String text) {
  if (_emailPattern.hasMatch(text) ||
      _schemeUrlPattern.hasMatch(text) ||
      _domainPattern.hasMatch(text) ||
      _ipPattern.hasMatch(text)) {
    return true;
  }
  // Defanged forms: hxxp(s)://, [at], [.] / (dot), spaced-dot domains.
  final lower = text.toLowerCase();
  if (lower.contains('hxxp://') ||
      lower.contains('hxxps://') ||
      lower.contains('[at]') ||
      lower.contains('[.]') ||
      lower.contains('(dot)')) {
    return true;
  }
  if (RegExp(
    r'\b[a-z0-9-]+\s\.\s(?:com|net|org|gov|io|info|xyz|top|click|link)\b',
    caseSensitive: false,
  ).hasMatch(text)) {
    return true;
  }
  for (final match in _phonePattern.allMatches(text)) {
    final digits = match.group(0)!.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 7 &&
        !_isoDatePattern.hasMatch(match.group(0)!.trim())) {
      return true;
    }
  }
  return false;
}
