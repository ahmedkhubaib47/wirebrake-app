/// Link checker (v3): reads an address and never opens it.
///
/// Before v3 a pasted link went through the message model, which has no
/// idea what a web address is: it called chase.com a scam and passed
/// chase-account-verify.com. Links are now judged only on who owns the
/// address, how it is built, and published complaints.
library;

import 'check.dart';
import 'directory.dart';
import 'safety_pack.dart';

const _shorteners = {
  'bit.ly', 'tinyurl.com', 't.co', 'rb.gy', 'cutt.ly', 'is.gd', 'ow.ly',
  'buff.ly', 'shorturl.at', 'rebrand.ly', 'tiny.cc', 's.id', 'goo.gl',
  'lnkd.in', 't.ly', 'v.gd', 'qrco.de', 'shorturl.asia', 'short.gy',
};

/// Endings that show up far more in scam texts than in ordinary life.
const _riskyEndings = {
  'top', 'icu', 'cfd', 'sbs', 'bond', 'click', 'buzz', 'cyou', 'rest',
  'monster', 'quest', 'win', 'loan', 'vip', 'xin', 'lol', 'mom', 'gdn',
  'work', 'zip', 'mov', 'cam', 'beauty', 'hair', 'ink', 'fit', 'wang',
};

/// Common on real sites too: only counts next to another sign.
const _cheapEndings = {
  'xyz', 'online', 'site', 'live', 'shop', 'store', 'info', 'club', 'pro',
  'support', 'help', 'services', 'finance', 'world', 'today', 'cc', 'ru',
  'cn', 'tk', 'ml', 'ga', 'cf', 'gq', 'pw', 'ws', 'su', 'app', 'link',
};

const _baitWords = {
  'secure', 'security', 'verify', 'verification', 'login', 'signin',
  'account', 'accounts', 'update', 'refund', 'refunds', 'billing', 'bill',
  'support', 'help', 'helpdesk', 'unlock', 'confirm', 'alert', 'alerts',
  'claim', 'reward', 'rewards', 'bonus', 'gift', 'prize', 'pay', 'payment',
  'payments', 'invoice', 'toll', 'tolls', 'tollbill', 'redelivery',
  'delivery', 'package', 'parcel', 'tracking', 'track', 'customs', 'fee',
  'fees', 'benefits', 'card', 'renewal', 'renew', 'suspended', 'limited',
  'wallet', 'online', 'service', 'services', 'center', 'customer', 'auth',
  'notice', 'case', 'recovery', 'relief', 'stimulus', 'now', 'web', 'my',
  'user', 'client', 'access', 'us', 'usa', 'team', 'dept', 'office', 'info',
};

const _neutral = {
  'center', 'team', 'office', 'us', 'usa', 'now', 'case', 'gift', 'track', 'my',
};

/// The strongest bait: two of these, or one with a cheap ending, is enough.
const _strongBait = {
  'verify', 'verification', 'login', 'signin', 'unlock', 'refund',
  'suspended', 'claim', 'redelivery', 'tollbill', 'toll', 'reward',
  'rewards', 'prize', 'bonus', 'wallet', 'secure', 'confirm', 'recovery',
};

const _moneyWords = {
  'coin', 'crypto', 'bitcoin', 'btc', 'usdt', 'forex', 'fx', 'trade',
  'trading', 'trader', 'invest', 'investment', 'profit', 'mining', 'defi',
  'capital', 'exchange', 'vault', 'token', 'slot', 'slots', 'casino', 'bet',
};

/// Free site builders: anyone can publish there in minutes.
const _freeHosts = {
  'weebly.com', 'wixsite.com', 'blogspot.com', 'web.app', 'firebaseapp.com',
  'pages.dev', 'workers.dev', 'netlify.app', 'vercel.app', 'github.io',
  'herokuapp.com', 'glitch.me', 'square.site', 'godaddysites.com',
  'webflow.io', 'framer.app', 'duckdns.org', 'ngrok.io', 'ngrok-free.app',
  'trycloudflare.com', 'r2.dev', 'myshopify.com', 'carrd.co', 'mystrikingly.com',
};

const _twoPartEndings = {
  'co.uk', 'org.uk', 'gov.uk', 'ac.uk', 'com.au', 'net.au', 'gov.au',
  'co.nz', 'co.in', 'com.br', 'com.mx', 'co.za', 'com.pk', 'com.cn',
  'com.hk', 'com.sg', 'co.jp', 'com.tr', 'com.co',
};

/// Look-alike letters folded to the letter they imitate. Only used to
/// compare against brand names; the user always sees the real address.
const _fold = {
  'а': 'a', 'е': 'e', 'о': 'o', 'р': 'p', 'с': 'c', 'х': 'x', 'у': 'y',
  'і': 'i', 'ѕ': 's', 'ј': 'j', 'ԁ': 'd', 'ɡ': 'g', 'ӏ': 'l', 'ո': 'n',
  'ο': 'o', 'α': 'a', 'ε': 'e', 'ν': 'v', 'ρ': 'p', 'τ': 't', 'κ': 'k',
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', 'è': 'e',
  'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ø': 'o', 'ù': 'u',
  'ú': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n', 'ı': 'i',
  '0': 'o', '1': 'l', '3': 'e', '4': 'a', '5': 's', '7': 't', '8': 'b',
};

final RegExp _invisible =
    RegExp(r'[\u00AD\u200B-\u200F\u202A-\u202E\u2060-\u2069\uFEFF]');

/// Finds web addresses in ordinary text, with or without `https://`.
final RegExp linkPattern = RegExp(
  r'''(?:https?://|hxxps?://|www\.)[^\s<>"')\]]+|(?<![@\w.-])[a-z0-9\u00a1-\uffff](?:[a-z0-9\u00a1-\uffff-]*[a-z0-9\u00a1-\uffff])?(?:\.[a-z0-9\u00a1-\uffff](?:[a-z0-9\u00a1-\uffff-]*[a-z0-9\u00a1-\uffff])?)*\.(?:com|net|org|gov|edu|us|co|io|me|app|ly|top|xyz|click|buzz|info|online|site|live|shop|store|support|help|cc|vip|icu|cfd|sbs|club|pro|win|biz|ru|cn|link|life|world|today|finance|services|bond|cyou|work|loan|uk|ca)(?![\w-])(?:[/?#:][^\s<>"')\]]*)?''',
  caseSensitive: false,
);

class _Address {
  _Address(this.host, this.path, this.userInfo, this.scheme);
  final String host;
  final String path;
  final bool userInfo;
  final String scheme;
}

class LinkChecker {
  const LinkChecker({this.pack = SafetyPack.empty});

  final SafetyPack pack;

  /// Checks the first address found in [input]. Never opens it.
  CheckResult check(String input) {
    final cleaned = _clean(input);
    final address = _parse(cleaned);
    if (address == null) {
      return const CheckResult(
        status: CheckStatus.unknown,
        subject: '',
        headline: 'That does not look like a web address',
        reasons: [
          CheckReason('not_a_link',
              'Paste the whole link, for example www.example.com.'),
        ],
        nextStep: 'If the link came in a message, check the whole message '
            'instead.',
      );
    }
    if (address.scheme != 'http' && address.scheme != 'https') {
      return CheckResult(
        status: CheckStatus.suspicious,
        subject: address.scheme,
        headline: 'Do not open this link',
        reasons: const [
          CheckReason('odd_scheme',
              'This is not a normal web page link. It can run something on '
                  'your phone.'),
        ],
        nextStep: _pauseStep,
      );
    }

    final host = address.host;
    final folded = _foldHost(host);
    final reasons = <CheckReason>[];
    var strong = false;

    void add(String id, String text, {bool isStrong = true}) {
      reasons.add(CheckReason(id, text));
      strong = strong || isStrong;
    }

    if (address.userInfo) {
      add('hidden_destination',
          'The first part of this link is a disguise. It really goes to '
              '$host.');
    }

    final reported = pack.platformForHost(host);
    if (reported != null) {
      reasons.insert(
        0,
        CheckReason('reported',
            'This address appears in complaints published by '
                '${reported.source}. Complaints are not proof, but do not '
                'send money there.'),
      );
      return CheckResult(
        status: CheckStatus.reported,
        subject: host,
        headline: 'People have reported this address',
        reasons: reasons,
        nextStep: _pauseStep,
      );
    }

    final official = officialOrgForHost(host);
    final isGov = host.endsWith('.gov') || host.endsWith('.mil');
    if (!address.userInfo && (official != null || isGov)) {
      return CheckResult(
        status: CheckStatus.official,
        subject: host,
        organization: official?.name,
        headline: official != null
            ? 'This is a real ${official.name} address'
            : 'This is a U.S. government address',
        reasons: [
          CheckReason(
            'official',
            official != null
                ? '$host belongs to ${official.name}.'
                : 'Only government offices can use addresses ending in '
                    '.gov or .mil.',
          ),
          const CheckReason(
              'official_caution',
              'Scammers sometimes put a real link next to a fake phone '
                  'number. The link being real does not make the rest of '
                  'the message real.'),
        ],
        nextStep: 'Type the address yourself or use the official app. Do '
            'not use phone numbers from the message.',
      );
    }

    if (_ipv4.hasMatch(host) || host.startsWith('[')) {
      add('raw_ip',
          'This link uses a raw number where a company name should be. '
              'Banks and agencies do not do that.');
    }

    final labels = host.split('.');
    final foldedLabels = folded.split('.');
    final ending = labels.last;
    final registrable = registrableDomain(host);
    final registrableLabel = _foldHost(registrable).split('.').first;
    final free = _freeHosts.contains(registrable) ||
        _freeHosts.any((f) => host.endsWith('.$f'));

    if (host.contains('xn--') || host.runes.any((r) => r > 127)) {
      add('disguised_letters',
          'This address uses special letters that can imitate ordinary '
              'ones.');
    }

    final org = _imitated(foldedLabels, registrableLabel, free);
    if (org != null) {
      add('lookalike',
          'This address uses the name ${org.name}, but it does not belong '
              'to ${org.name}. The real one is ${org.domains.first}.');
    }

    if (_shorteners.contains(registrable)) {
      add('shortened',
          'This is a shortened link. You cannot see where it really goes.');
    }

    // "paypal.com.example.ru": a full address hidden inside another one.
    if (labels.length > 2 &&
        !_shorteners.contains(registrable) &&
        labels
            .sublist(0, labels.length - registrable.split('.').length)
            .any((l) => const {'com', 'gov', 'org', 'net'}.contains(l))) {
      add('nested_address',
          'This link is built to look like one address but goes to '
              '$registrable.');
    }

    if (_riskyEndings.contains(ending)) {
      add('risky_ending',
          'Addresses ending in .$ending are used in a lot of scam texts.');
    }

    final tokens = folded
        .split(RegExp(r'[.-]'))
        .expand((t) => [t, ..._splitBait(t)])
        .toSet();
    final bait = tokens.where(_strongBait.contains).toList();
    final money = tokens.where(_moneyWords.contains).toList();
    final cheap = _cheapEndings.contains(ending);
    if (bait.length >= 2 || (bait.isNotEmpty && (cheap || free))) {
      add('bait_words',
          'The address is made of words like "${bait.first}" to look '
              'official. Real companies use their own name.');
    }
    if (money.isNotEmpty && (cheap || _riskyEndings.contains(ending))) {
      add('money_site',
          'This looks like a money or trading site on a throwaway kind of '
              'address. Fake trading sites are built this way.');
    }
    if (RegExp(r'\.(apk|exe|msi|dmg|scr|bat)($|[?#])', caseSensitive: false)
        .hasMatch(address.path)) {
      add('download',
          'This link downloads an app or program. Install apps only from '
              'the official app store.');
    }
    if (free && org == null && bait.length < 2) {
      add('free_site',
          'This page is on a free website builder that anyone can use.',
          isStrong: false);
    }
    if (address.scheme == 'http' && cleaned.toLowerCase().startsWith('http:')) {
      add('not_encrypted',
          'This link is not encrypted. Do not type anything private there.',
          isStrong: false);
    }

    if (strong) {
      // Lead with the reason that names the company.
      final lead = reasons.indexWhere((r) => r.id == 'lookalike');
      if (lead > 0) reasons.insert(0, reasons.removeAt(lead));
      return CheckResult(
        status: CheckStatus.suspicious,
        subject: host,
        organization: org?.name,
        headline: org != null
            ? 'This is not a real ${org.name} address'
            : 'Do not open this link',
        reasons: reasons,
        nextStep: _pauseStep,
      );
    }
    return CheckResult(
      status: CheckStatus.unknown,
      subject: host,
      headline: 'We do not know this address',
      reasons: [
        const CheckReason('no_match',
            'It is not on our lists and nothing about the way it is built '
                'stands out. That does not mean it is safe.'),
        ...reasons,
      ],
      nextStep: 'If it came out of the blue, do not open it. Go to the '
          'company yourself by typing its address or using its app.',
    );
  }

  static const _pauseStep =
      'Do not open it and do not type anything into it. If it claims to be '
      'a company you use, open their app or call the number on your card or '
      'statement.';
}

final RegExp _ipv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');

String _clean(String input) => input
    .replaceAll(_invisible, '')
    .replaceAll('[.]', '.')
    .replaceAll('(.)', '.')
    .replaceAll(RegExp('hxxp', caseSensitive: false), 'http')
    .trim();

_Address? _parse(String text) {
  final odd = RegExp(r'^(javascript|data|intent|file|market|vbscript):',
          caseSensitive: false)
      .firstMatch(text);
  if (odd != null) return _Address('', '', false, odd[1]!.toLowerCase());
  var raw = linkPattern.firstMatch(text)?.group(0);
  // An address whose ending is not in the pattern, typed on its own.
  if (raw == null &&
      RegExp(r'^[^\s/@]+\.[^\s/@.]{2,}(/\S*)?$').hasMatch(text)) {
    raw = text;
  }
  if (raw == null) return null;
  raw = raw.replaceFirst(RegExp(r'[.,!?;:]+$'), '');
  var scheme = 'https';
  final s = RegExp(r'^([a-z]+)://', caseSensitive: false).firstMatch(raw);
  var rest = raw;
  if (s != null) {
    scheme = s[1]!.toLowerCase();
    rest = raw.substring(s.end);
  }
  final cut = rest.indexOf(RegExp(r'[/?#\\]'));
  var authority = cut < 0 ? rest : rest.substring(0, cut);
  final path = cut < 0 ? '' : rest.substring(cut);
  final at = authority.lastIndexOf('@');
  final userInfo = at >= 0;
  if (userInfo) authority = authority.substring(at + 1);
  if (!authority.startsWith('[')) {
    authority = authority.replaceFirst(RegExp(r':\d*$'), '');
  }
  var host = authority.toLowerCase().replaceFirst(RegExp(r'\.+$'), '');
  host = host.replaceFirst(RegExp(r'^www\.'), '');
  if (host.isEmpty || (!host.contains('.') && !host.startsWith('['))) {
    return null;
  }
  return _Address(host, path, userInfo, scheme);
}

String _foldHost(String host) {
  final out = StringBuffer();
  for (final label in host.split('.')) {
    if (out.isNotEmpty) out.write('.');
    final text = label.startsWith('xn--') ? _decodePunycode(label) : label;
    for (final r in text.runes) {
      final c = String.fromCharCode(r);
      out.write(_fold[c] ?? c);
    }
  }
  return out.toString();
}

/// RFC 3492 decoder for one `xn--` label. Returns the input unchanged on
/// malformed data.
String _decodePunycode(String label) {
  final input = label.substring(4);
  final output = <int>[];
  final dash = input.lastIndexOf('-');
  if (dash > 0) output.addAll(input.substring(0, dash).codeUnits);
  var index = dash > 0 ? dash + 1 : 0;
  var n = 128, i = 0, bias = 72;
  while (index < input.length) {
    final oldI = i;
    var w = 1;
    for (var k = 36;; k += 36) {
      if (index >= input.length) return label;
      final c = input.codeUnitAt(index++);
      final digit = c >= 97 && c <= 122
          ? c - 97
          : c >= 48 && c <= 57
              ? c - 22
              : -1;
      if (digit < 0) return label;
      i += digit * w;
      final t = k <= bias ? 1 : (k >= bias + 26 ? 26 : k - bias);
      if (digit < t) break;
      w *= 36 - t;
      if (w > 0x7fffffff) return label;
    }
    final size = output.length + 1;
    var delta = oldI == 0 ? (i - oldI) ~/ 700 : (i - oldI) ~/ 2;
    delta += delta ~/ size;
    var k = 0;
    while (delta > 455) {
      delta ~/= 35;
      k += 36;
    }
    bias = k + (36 * delta) ~/ (delta + 38);
    n += i ~/ size;
    i %= size;
    if (n > 0x10FFFF) return label;
    output.insert(i++, n);
  }
  return String.fromCharCodes(output);
}

/// The part of a host someone actually registered: `a.b.example.co.uk`
/// becomes `example.co.uk`.
String registrableDomain(String host) {
  if (_ipv4.hasMatch(host)) return host;
  final labels = host.split('.');
  if (labels.length <= 2) return host;
  final lastTwo = labels.sublist(labels.length - 2).join('.');
  final keep = _twoPartEndings.contains(lastTwo) ? 3 : 2;
  return labels.sublist(labels.length - keep).join('.');
}

/// The organization that owns [host], or null.
OfficialOrg? officialOrgForHost(String host) {
  for (final org in officialOrgs) {
    for (final d in org.domains) {
      if (host == d || host.endsWith('.$d')) return org;
    }
  }
  return null;
}

/// Splits run-together words: `refundcenter` -> `refund`, `center`.
Iterable<String> _splitBait(String token) sync* {
  for (final set in [_strongBait, _moneyWords]) {
    for (final w in set) {
      if (w.length < 4 || token.length <= w.length) continue;
      final rest = token.startsWith(w)
          ? token.substring(w.length)
          : token.endsWith(w)
              ? token.substring(0, token.length - w.length)
              : null;
      if (rest != null && (_isBait(rest) || _moneyWords.contains(rest))) {
        yield w;
        if (_strongBait.contains(rest)) yield rest;
      }
    }
  }
}

bool _isBait(String w) => _baitWords.contains(w) || _strongBait.contains(w);

/// The organization whose name [foldedLabels] borrows, or null.
///
/// Matching is on whole words, not substrings, so purchase.com is not
/// mistaken for Chase, applebees.com for Apple, or startups.com for UPS.
OfficialOrg? _imitated(
    List<String> foldedLabels, String registrableLabel, bool freeHost) {
  final words = <String>{
    for (final l in foldedLabels.take(foldedLabels.length - 1)) ...l.split('-'),
  };
  final joined = <String>{
    for (final l in foldedLabels.take(foldedLabels.length - 1))
      l.replaceAll('-', ''),
  };
  for (final org in officialOrgs) {
    for (final brand in org.brands) {
      // The brand as its own word: chase-verify.com, usps.example.top.
      if (words.contains(brand)) {
        // A short brand alone ("ups-and-downs.com") needs a bait word too.
        if (brand.length > 3 ||
            words.any((w) => w != brand && _isBait(w)) ||
            words.length == 1) {
          return org;
        }
      }
      for (final j in joined) {
        if (brand.length >= 8 && j.contains(brand)) return org;
        // The brand glued to a bait word: chaselogin.com, myfedexhelp.com.
        final at = j.indexOf(brand);
        if (at >= 0 && j.length > brand.length && brand.length >= 4) {
          final before = j.substring(0, at);
          final after = j.substring(at + brand.length);
          // "chasecenter.com" is a sports arena: a neutral word glued on
          // is not enough by itself.
          if (!_neutral.contains('$before$after') &&
              (before.isEmpty || _isBait(before)) &&
              (after.isEmpty || _isBait(after) || _allBait(after))) {
            return org;
          }
        }
      }
      // One letter off: paypa1.com, amazom.com.
      if (brand.length >= 6 &&
          registrableLabel != brand &&
          words.any((w) =>
              w.length >= brand.length - 1 && _oneEditApart(w, brand))) {
        return org;
      }
    }
  }
  return null;
}

bool _allBait(String s) {
  for (var i = 2; i <= s.length - 2; i++) {
    if (_isBait(s.substring(0, i)) && _isBait(s.substring(i))) return true;
  }
  return false;
}

bool _oneEditApart(String a, String b) {
  if ((a.length - b.length).abs() > 1 || a == b) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  // Swapped neighbours: amaozn.
  if (a.length == b.length &&
      i + 1 < a.length &&
      a[i] == b[i + 1] &&
      a[i + 1] == b[i] &&
      a.substring(i + 2) == b.substring(i + 2)) {
    return true;
  }
  if (a.length == b.length) return a.substring(i + 1) == b.substring(i + 1);
  return a.length > b.length
      ? a.substring(i + 1) == b.substring(i)
      : a.substring(i) == b.substring(i + 1);
}
