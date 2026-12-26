/// Turns a short typed message into facts and wishes (v7). No model.
///
/// Fixed patterns only. The text is read clause by clause, so "I haven't
/// paid the $150 fee" and "I sent $1,000" stay two different things. What
/// someone else said ("the message says call this number") is evidence: it
/// can describe pressure, but it can never become a request from the user.
library;

import '../case_file.dart';
import '../recovery_routes.dart';

/// What the user wants, asks, or is describing.
enum GuideIntent {
  // danger first
  crisis,
  emergency,
  // controls
  stop,
  startOver,
  back,
  wrong,
  yes,
  no,
  unsure,
  again,
  why,
  source,
  readAloud,
  hello,
  thanks,
  ability,
  whoAreYou,
  ashamed,
  // facts and situations
  pressure,
  bankCalled,
  government,
  familyTrouble,
  techSupport,
  romance,
  prize,
  job,
  recoveryOffer,
  courier,
  sentOther,
  receivedMoney,
  notPaid,
  routine,
  calledBack,
  // questions
  isItReal,
  shouldPay,
  guarantee,
  invest,
  howMuch,
  whatToSay,
  whatNow,
  whoToCall,
  noAnswer,
  reached,
  didNotCall,
  saidNo,
  // actions
  noContact,
  callBank,
  callPerson,
  callThem,
  textPerson,
  typedNumber,

  /// Someone else told them to call, text, or tap something.
  evidence,

  /// "Should I give them my card number?"
  shouldShare,

  /// "I read them the numbers": which numbers depends on what came before.
  readNumbers,

  /// "I called my bank" doesn't say whether anyone answered.
  called,
  cantAfford,
  policeOrReport,
  teller,
  compare,
  remind,
  save,
  report,
  recover,
  protectAccount,
  checkMessage,
  worried,
  savedCase,
}

enum HeardStage { sent, notSent, asked }

/// A payment or a request in one clause.
class HeardPayment {
  const HeardPayment(
    this.stage, {
    this.minor,
    this.method,
    this.daysAgo,
    this.another = false,
    this.about = false,
    this.notMe = false,
    this.same = false,
  });

  final HeardStage stage;
  final int? minor;
  final RecoveryMethod? method;
  final int? daysAgo;

  /// "another", "again", "also": a new one, not the same one repeated.
  final bool another;
  final bool about;

  /// "They took it": the user did not make the payment.
  final bool notMe;

  /// "I did it", "I bought them": whatever was being asked for.
  final bool same;
}

class Heard {
  Heard(this.shown);

  /// The user's words with numbers, codes and links hidden.
  final String shown;
  final intents = <GuideIntent>{};
  final payments = <HeardPayment>[];
  final shared = <SharedThing>{};
  final notShared = <SharedThing>{};
  final pressures = <Pressure>{};
  DemandReason? reason;

  /// A way of paying that was named, whoever used it.
  RecoveryMethod? method;

  /// How somebody else wants to be paid.
  RecoveryMethod? toldMethod;

  /// A way of paying the user says they did not use.
  final notMethods = <RecoveryMethod>{};
  int? minor;
  int? daysAgo;
  bool wire = false;
  bool card = false;
  bool cash = false;
  bool correction = false;
  bool hidSomething = false;
  bool spanish = false;

  /// "Like always": the user says this payment is a normal one.
  bool usual = false;

  /// Someone in the user's life sent money, not the user.
  bool helperPaid = false;

  /// "my daughter", "Jo": who to call or text.
  String? person;

  /// Several things to do in one message, in the order typed.
  final wishes = <GuideIntent>[];

  bool has(GuideIntent i) => intents.contains(i);

  /// True when something was understood.
  bool get anything =>
      intents.isNotEmpty ||
      payments.isNotEmpty ||
      shared.isNotEmpty ||
      notShared.isNotEmpty ||
      pressures.isNotEmpty ||
      reason != null ||
      method != null ||
      minor != null ||
      wire ||
      card ||
      cash;
}

// --------------------------------------------------------------- hiding

final _secrets = <(RegExp, String)>[
  (RegExp(r'(https?://|www\.)\S+', caseSensitive: false), '[link hidden]'),
  (RegExp(r'\S+@\S+\.\S+'), '[email hidden]'),
  (
    RegExp(
      r'\b((?:pass ?word|pin|pass ?code|code|otp)\s*(?:is|was|=|:)\s*)'
      r'(?!not\b|the\b|a\b|from\b|for\b|in\b|on\b|what\b|still\b|gone\b)\S+',
      caseSensitive: false,
    ),
    '[hidden]',
  ),
  (RegExp(r'\b\d{3}-\d{2}-\d{4}\b'), '[number hidden]'),
  // Six or more digits, unless written as money: $125,000 or 125000 dollars.
  (
    RegExp(
        r'(?<![\$\d,.])\+?\(?\d(?:[ .()-]{0,2}\d){5,}(?!\s*(?:dollars|bucks|usd))\b'),
    '[number hidden]',
  ),
];

/// Hides codes, long numbers, links and addresses. It can miss some, which
/// is why the guide asks people to leave them out.
String hideSecrets(String raw) {
  var text = raw;
  for (final (pattern, label) in _secrets) {
    text = text.replaceAllMapped(
      pattern,
      (m) => m.groupCount > 0 && m[1] != null && label == '[hidden]'
          ? '${m[1]}$label'
          : label,
    );
  }
  return text;
}

// ------------------------------------------------------------ normalizing

const _short = {
  "can't": 'can not',
  "won't": 'will not',
  "shan't": 'shall not',
  'cannot': 'can not',
  'cant': 'can not',
  'wont': 'will not',
  'dont': 'do not',
  'didnt': 'did not',
  'doesnt': 'does not',
  'havent': 'have not',
  'hasnt': 'has not',
  'hadnt': 'had not',
  'isnt': 'is not',
  'wasnt': 'was not',
  'arent': 'are not',
  'couldnt': 'could not',
  'wouldnt': 'would not',
  'shouldnt': 'should not',
  'aint': 'have not',
  "ain't": 'have not',
  'ive': 'i have',
  'im': 'i am',
  'theyre': 'they are',
  'theyve': 'they have',
  'hes': 'he is',
  'shes': 'she is',
  'whats': 'what is',
  'thats': 'that is',
  'wanna': 'want to',
  'gonna': 'going to',
  'gotta': 'got to',
  'u': 'you',
  'pls': 'please',
  'plz': 'please',
  'ur': 'your',
  'cuz': 'because',
  'acct': 'account',
  'payed': 'paid',
  'fedexed': 'shipped by fedex',
  'overnighted': 'shipped overnight',
  'idk': 'i do not know',
  'dunno': 'do not know',
  'payd': 'paid',
  'sended': 'sent',
  'recieved': 'received',
  'buyed': 'bought',
  'zell': 'zelle',
  'zele': 'zelle',
  'zelled': 'sent zelle',
  'venmoed': 'sent venmo',
  'venmod': 'sent venmo',
  'cashapp': 'cash app',
  'cashapped': 'sent cash app',
  'giftcard': 'gift card',
  'giftcards': 'gift cards',
  'pswd': 'password',
  'passcode': 'code',
  'txt': 'text',
  'mum': 'mom',
  'nope': 'no',
  'nah': 'no',
  'yeah': 'yes',
  'yep': 'yes',
  'yup': 'yes',
  'yea': 'yes',
};

/// Ordinary words only. Names, banks and payment companies are never
/// guessed from a misspelling.
const _spellable = [
  'transfer',
  'transferred',
  'transferring',
  'password',
  'security',
  'investment',
  'withdraw',
  'withdrawal',
  'yesterday',
  'tomorrow',
  'pressure',
  'pressuring',
  'reminder',
  'tuition',
  'payment',
  'message',
  'scammer',
  'someone',
  'account',
  'savings',
  'already',
  'another',
  'additional',
  'computer',
  'shared',
  'answered',
  'recover',
  'mistake',
  'privately',
];

/// Real words that sit one letter from a word above.
const _real = {
  'scared', 'spared', 'stored', 'shares', 'sharer', 'scammed', 'scanner', //
  'messages', 'messaged', 'messaging', 'withdrew', 'withdrawn', 'commuter',
  'pavement', 'recovery', 'reminded', 'secured', 'answers', 'pressures',
};

bool _oneOff(String a, String b) {
  if (a == b) return true;
  final d = a.length - b.length;
  if (d.abs() > 1) return false;
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  if (d == 0) {
    if (a.substring(i + 1) == b.substring(i + 1)) return true;
    return i + 1 < a.length &&
        a[i] == b[i + 1] &&
        a[i + 1] == b[i] &&
        a.substring(i + 2) == b.substring(i + 2);
  }
  return d > 0
      ? a.substring(i + 1) == b.substring(i)
      : a.substring(i) == b.substring(i + 1);
}

String _spell(String word) {
  if (word.length < 6 || !RegExp(r'^[a-z]+$').hasMatch(word)) return word;
  if (_spellable.contains(word) || _real.contains(word)) return word;
  for (final good in _spellable) {
    // "transfers" and "accounts" are words, not mistakes.
    if (word.startsWith(good)) return word;
    if (word[0] == good[0] && _oneOff(word, good)) return good;
  }
  return word;
}

const _units = {
  'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, //
  'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12,
  'thirteen': 13, 'fourteen': 14, 'fifteen': 15, 'sixteen': 16,
  'seventeen': 17, 'eighteen': 18, 'nineteen': 19, 'twenty': 20,
  'thirty': 30, 'forty': 40, 'fifty': 50, 'sixty': 60, 'seventy': 70,
  'eighty': 80, 'ninety': 90,
};

/// "five hundred" becomes "500 dollars". Only with hundred, thousand or
/// grand, so "two people" stays as it is.
String _numberWords(String text) => text.replaceAllMapped(
      RegExp(
        '\\b(a|${_units.keys.join('|')}|\\d{1,3})'
        '(?: (hundred))?(?: (thousand|grand))?'
        '(?: and)?(?: (${_units.keys.join('|')})(?= hundred))?(?: (hundred))?'
        '(?: dollars| bucks)?\\b',
      ),
      (m) {
        if (m[2] == null && m[3] == null) return m[0]!;
        var n = m[1] == 'a' ? 1 : _units[m[1]] ?? int.parse(m[1]!);
        if (m[2] != null) n *= 100;
        if (m[3] != null) n *= 1000;
        if (m[4] != null && m[5] != null) n += _units[m[4]]! * 100;
        return '\$$n';
      },
    );

/// Lower case, plain quotes, contractions opened, money as "$1000".
String plainWords(String raw) {
  var t = raw
      .toLowerCase()
      .replaceAll(RegExp('[‘’`´]'), "'")
      .replaceAll(RegExp('[“”«»]'), '"')
      .replaceAll(RegExp(r'(?<=\d),(?=\d{3}\b)'), '')
      .replaceAllMapped(RegExp(r'\$? ?(\d+(?:\.\d+)?) ?k\b'),
          (m) => '\$${(double.parse(m[1]!) * 1000).round()}')
      .replaceAllMapped(RegExp(r'\$ +(?=\d)'), (_) => r'$')
      .replaceAllMapped(
          RegExp(r'\b(\d+(?:\.\d{1,2})?) ?(?:dollars?|bucks|usd)\b'),
          (m) => '\$${m[1]}')
      .replaceAll(RegExp(r'\$\$+'), r'$');
  t = t.replaceAllMapped(RegExp(r"[a-z]+(?:'[a-z]+)?"), (m) {
    final w = m[0]!;
    final short = _short[w];
    if (short != null) return short;
    if (w.endsWith("n't")) return '${w.substring(0, w.length - 3)} not';
    for (final (end, full) in const [
      ("'ve", ' have'),
      ("'re", ' are'),
      ("'m", ' am'),
      ("'ll", ' will'),
      ("'d", ' would'),
    ]) {
      if (w.endsWith(end)) return w.substring(0, w.length - end.length) + full;
    }
    if (const {"it's", "he's", "she's", "that's", "what's", "who's", "there's"}
        .contains(w)) {
      return '${w.substring(0, w.length - 2)} is';
    }
    return _spell(w);
  });
  return _numberWords(t).replaceAll(RegExp(r'[ \t]+'), ' ').trim();
}

// ---------------------------------------------------------------- clauses

class _Clause {
  _Clause(this.own, this.told);

  /// What the user says themselves.
  final String own;

  /// What somebody else said or wrote.
  final String told;
}

final _breaks = RegExp(
  r'[.!?;\n]+(?=\s|$)|'
  r',\s*(?=(?:and |but |then |now |so )?(?:they|he|she|i|we|my|the|it|someone|now|please|can|do|not|no money|no payment)\b)|'
  r'\s(?:but|because|although|though|then)\s|'
  r'\sand (?=(?:they|he|she|i|we|now|my|someone|then|the (?:caller|bank|man|woman))\b)',
);

const _teller = r"(?:they|he|she|someone|somebody|the caller|caller|a caller|"
    r"(?:the|this|a|that|my|an) (?:\w+ ){0,2}(?:message|text|email|letter|"
    r"pop ?up|recording|voicemail|man|woman|person|guy|agent|officer|adviser|advisor|"
    r"scammer|bank|company|daughter|son|friend|boss|manager|landlord|contractor|pastor|neighbou?r|mom|mother|dad|father|husband|wife|sister|brother|nephew|niece|grandson|granddaughter|cousin|lawyer|broker|boyfriend|girlfriend|website|app|screen|people|number)|"
    r"scammers?|people|(?:the )?(?:irs|fbi|police|microsoft|amazon))";

final _reported = RegExp(
  "\\b$_teller(?: (?:just|also|now|keeps?|kept|is|are|was|were|has|have|from \\w+(?: \\w+)?|on the phone|online|claiming [\\w ]{1,30}?|who [\\w ]{1,25}?))*"
  r" (?:says?|said|saying|reads|tells?|told|telling|asks?|asked|asking|wants?|"
  r"wanted|needs?|insists?|instructed|instructs?|(?:text|email|messag|call|phon)ed (?:me |us )?(?:to|and|saying|that)|demands?|demanding|claims?|claimed|"
  r"keep telling|warned|threatened|pressur\w+|making|forcing)\b"
  r"(?: (?:me|us|that|to|for))*",
);

_Clause _split(String clause) {
  final m = _reported.firstMatch(clause);
  if (m == null) return _Clause(clause, '');
  // "They said I sent $500" is still about the user, but it is their claim.
  return _Clause(
    clause.substring(0, m.start).trim(),
    clause.substring(m.start).trim(),
  );
}

// ----------------------------------------------------------------- words

RegExp _r(String s) => RegExp(s);

final _methodWords = <(RegExp, RecoveryMethod)>[
  (
    _r(r'\b(?:bitcoin|crypto|btc)(?:currency)? (?:atm|machine|kiosk)s?\b|\b(?:bitcoin|crypto|btc) (?:at|from|in|into|through|using|with) (?:a |an |the )?(?:\w+ )?(?:atm|machine|kiosk)\b'),
    RecoveryMethod.cryptoAtm
  ),
  (
    _r(r'\b(?:bitcoin|btc|crypto|cryptocurrency|ethereum|usdt|tether|coinbase|binance|kraken)\b'),
    RecoveryMethod.crypto
  ),
  (
    _r(r'\b(?:gift cards?|(?:apple|steam|google play|target|amazon|itunes|vanilla|walmart|ebay) (?:gift )?cards?)\b'),
    RecoveryMethod.giftCard
  ),
  (_r(r'\bzelle\b'), RecoveryMethod.zelle),
  (
    _r(r'\b(?:venmo|cash app|paypal|pay pal|apple pay|google pay|payment app)\b'),
    RecoveryMethod.paymentApp
  ),
  (
    _r(r'\b(?:western union|money ?gram|ria|remitly|money transfer (?:company|service)|wire service|transfer company)\b'),
    RecoveryMethod.moneyTransfer
  ),
  (
    _r(r'\b(?:bank (?:transfer|wire)|wired? (?:it |money |the money |\$\d+ )?(?:from|through|with|at|by) (?:my |the )?bank|(?:through|from|with) my bank|ach|online banking|my bank account|bank account transfer)\b'),
    RecoveryMethod.bankTransfer
  ),
  (_r(r'\bcredit card\b'), RecoveryMethod.creditCard),
  (_r(r'\b(?:debit card|atm card)\b'), RecoveryMethod.debitCard),
  (
    _r(r"\b(?:(?:cashier'?s|personal|paper|a|the|my|by|with|wrote a|mailed a) (?:check|cheque)|money order)\b(?! (?:with|on|if|whether|this|it|in|bounced|cleared|was|did|has|came|is|they|he|she)\b)"),
    RecoveryMethod.check
  ),
];

final _cashMail = _r(
    r'\bcash\b.*\b(?:mail|mailed|post office|usps|envelope)\b|\b(?:mailed|mail)\b.*\bcash\b');
final _cashShip = _r(
    r'\bcash\b.*\b(?:fedex|ups|shipped|overnight(?:ed)?|parcel|package)\b|\b(?:shipped|fedex|ups|overnighted)\b.*\bcash\b');
final _cashHand = _r(
    r'\b(?:cash|gold|money)\b.*\b(?:handed|courier|driver|picked (?:it )?up|in person|came to|pick(?:ed)? up)\b|\b(?:handed|gave)\b.*\b(?:cash|gold)\b');
final _wire = _r(r'\bwir(?:e|ed|ing)(?: transfer(?:red)?)?\b');
final _card = _r(
    r'\b(?:my|a|by|with|on|the) (?:visa |mastercard |amex )?card\b|\b(?:visa|mastercard|amex)\b');

const _sentVerb =
    r'(?:paid|sent|wired|transferred|gave|given|handed|mailed|shipped|deposited|bought|purchased|spent|lost|invested|put in|put|loaded|used)';
const _baseVerb =
    r'(?:pay|paid|send|sent|wire|wired|transfer|transferred|give|given|gave|buy|bought|spend|spent|deposit|deposited|move|moved)';
const _harmless =
    r'(?:screenshots?|photos?|pictures?|emails?|messages?|texts?|letters?|address|receipt|reply|name)';

final _notSent = _r(
  '\\b(?:have|has|had|did|will|would|am|is|was)? ?(?<!can |could |do |does |to )not (?:yet |actually |even |really |already |going to |gonna |to )?(?:been )?$_baseVerb\\b|'
  '\\b(?:never|nothing|no money|without)\\b(?: \\w+){0,3} ?(?:$_baseVerb|out|left|gone)\\b|'
  r'\bno money (?:sent|yet|out|has|was|went|at all)|^(?:but |and |just )?(?:no|not any|not the) (?:money|payment)$|\bnot (?:yet|sent|paid)\b|\bhave not yet\b|'
  r'\b(?:no payment|nothing) (?:yet|sent|paid)\b',
);
final _sent = _r(
  '\\b(?:i|we)'
  '(?: (?:have|had|has|already|just|also|even|accidentally|stupidly|only|did|finally|then|went and))* $_sentVerb\\b|'
  '\\b(?:i|we) have been (?:wiring|sending|paying|giving|mailing|transferring|buying)\\b|'
  '^(?:yes |already |just |also |ok |so |well |and |no |actually )*$_sentVerb\\b|'
  r'\b(?:money|payment|transfer|wire|funds?|it(?! (?:was|is) \$)) (?:has |have |is |was |already |just |for )*(?:\$\d+|gone|went|left|sent|cleared|posted)\b|'
  r'^(?:yes |no |actually )?(?:it was|that was|by|through|with) (?:a |an |by |through |with |my |in )*(?:bank |personal |cashiers? )?(?:wires?|wire transfer|zelle|venmo|paypal|cash app|gift cards?|check|bitcoin|crypto|western union|moneygram|credit card|debit card|bank transfer|cash)\b(?! (?:scam|request))|'
  r'\b(?:driver|courier|man|woman|guy|they|he|she) (?:already |just |has |have )*(?:picked (?:it )?up|collected|came and (?:got|took))\b.*\b(?:cash|gold|money|\$?\d{3,}|it)\b|'
  r'\b(?:i|we) (?:already |just )?(?:wrote|made out)(?: \w+){0,3} (?:a )?(?:check|cheque)\b|'
  r'\b(?:already|just) (?:paid|sent|wired|did it)\b|\bi did (?:pay|send|it)\b|\bi (?:have )?fell for (?:it|this|a)\b|\bi got scammed\b|\bi (?:have been|was|got) (?:scammed|tricked|robbed|cheated)\b(?! into (?:reading|giving|sharing|telling|sending (?:a |the |my )?(?:code|photo|picture)))',
);
final _theyPaid = _r(
  '\\bmy $_rel (?:\\w+ ){0,3}(?:sent|paid|gave|lost|wired|got scammed|was scammed|been scammed)\\b',
);
final _took = _r(
  r'\b(?:they|he|she|someone|hackers?|somebody) (?:got|broke|hacked|logged|went)(?: \w+){1,6} and (?:took|stole|moved|sent|transferred|withdrew|spent|emptied|drained)\b|'
  r'\b(?:they|he|she|someone|scammers?|hackers?|somebody|(?:the|my|a) \w+) (?:have |has |just |already )*(?:took|stole|withdrew|taken|stolen|drained|emptied|charged|transferred|moved)\b'
  r'|\b(?:card|account) (?:was|is|has been|got) (?:charged|drained|debited|emptied)\b|\bmoney (?:is|was) (?:missing|stolen|taken)\b|\b(?:a )?(?:charge|payment|transfer)s? i (?:did|do) not (?:make|recognize|know)\b|\bi did not (?:make|authorize) (?:it|this|that|the)\b',
);
final _received = _r(
    r'\b(?:they|he|she|someone|the company|a company)(?: \w+)? (?:paid|sent|gave|mailed|deposited|refunded)(?: \w+){0,3} (?:me|us|in(?:to)? my)\b(?= *$|(?: \S+){0,5} ?(?:money|\$\d+|check|cheque|deposit|refund|funds|payment|cash|too much|back|account)\b)|\bi (?:got|received) (?:a |some |too much |extra )?(?:check|refund|money|payment|deposit)\b');
final _giftRead = _r(
    r'\b(?:read|gave|give|told|sent|texted|scratched)\b(?: \w+){0,6} (?:numbers?|codes?|back|pictures?|photos?)\b(?: \w+){0,4} (?:gift )?cards?\b|\b(?:card|gift card) (?:numbers|codes)\b');
final _asks = _r(
    r'\b(?:wants?|asks?|asked|asking|asking for|needs?|demands?|demanding|requests?|owe|owes|another|additional|more|extra|fee|fees|tax|taxes|charge|second|next|pay|send)\b');
final _future = _r(
    r'\b(?:should|about to|going to|supposed to|have to|need to|want to|can|could|before i|if i|do i|must|will|thinking (?:of|about)|deciding|asked to|told to) (?:i |we )?(?:just |now )?(?:be )?(?:pay|paying|send|sending|give|buy|buying|wire|transfer|move|do it)\b|\babout to (?:pay|send|buy|wire)\b');

final _money = _r(
    r'(about |around |almost |roughly |nearly |over |maybe )?\$(\d{1,9}(?:\.\d{1,2})?)\b');
final _bare = _r(
    '\\b$_sentVerb(?: \\w+){0,2} (about |around )?(\\d{2,7})\\b(?! ?(?:times?|days?|weeks?|months?|hours?|minutes?|years?|people|digits?|%|am|pm|/|payments?|cards?|codes?))');
final _countCards = _r(r'\bgift\b');

final _shareVerb =
    '(?:gave|give|given|told|tell|sent|send|shared|share|read|typed|entered|texted|provided|put in|confirmed|showed|said|reading|giving|sharing|telling|gave out)';
final _things = <(RegExp, SharedThing)>[
  (
    _r(r'\b(?:code|codes|otp|(?:six|6|four|4|five|5)[ -]digits?|verification|number (?:that )?(?:they|you|he|she|it|the bank) (?:just )?(?:texted|sent|emailed))\b'),
    SharedThing.code
  ),
  (
    _r(r'\b(?:password|pin|login|log in|username|sign in)\b'),
    SharedThing.password
  ),
  (
    _r(r'\b(?:social security|ssn|social|medicare number|my id|license|licence|passport|date of birth)\b'),
    SharedThing.identity
  ),
  (
    _r(r'\b(?:card number|account number|bank info|bank information|bank details|account details|routing number|card details|card info)\b'),
    SharedThing.cardNumber
  ),
];
final _screenShared = _r(
  r'\b(?:any ?desk|team ?viewer|quick ?support|remote access)\b|'
  r'\b(?:they|he|she|someone|caller|somebody) (?:can |could |is |are |has |have |still )*(?:\w+ly )?(?:see|seeing|control|controls|controlling|controlled|access|accessed|watch|watching|connected|took over|taken over|got into|in)\b(?: \w+){0,3} (?:my |the )?(?:screen|computer|phone|laptop|device|pc)\b|'
  r'\b(?:let|gave|giving) (?:them|him|her|someone)(?: \w+){0,4} (?:my |the )?(?:computer|laptop|pc|device|screen|phone(?! number))\b|'
  r'\b(?:sharing|share|shared) my screen\b|\bscreen ?shar(?:e|ing)\b|\bcontrol of my (?:phone|computer|laptop|screen)\b',
);

const _rel =
    r'(?:daughter|son|wife|husband|spouse|partner|sister|brother|mom|mother|dad|father|parents|friend|neighbou?r|niece|nephew|grandson|granddaughter|grandchild|cousin|aunt|uncle|family|kids?|child|children|caregiver|girlfriend|boyfriend|roommate|pastor|doctor|lawyer)';
const _callVerb = r'(?:call|phone|ring|dial|telephone|facetime)';
const _textVerb =
    r'(?:text|message|sms|write to|send (?:a |an )?(?:text|message|sms) to|ask|contact|tell|reach out to|get hold of)';

final _patterns = <(GuideIntent, RegExp)>[
  (
    GuideIntent.crisis,
    _r(r'\b(?:kill(?:ing)? myself|suicid\w*|end(?:ing)? (?:it all|my life|everything)|take my (?:own )?life|(?:want|wish|ready) (?:to|i could|i would|i was) (?:die|dead|be dead|just die)|do not want to (?:live|be here|be alive|wake up|go on)|better off dead|better off without me|no reason to live|nothing (?:left )?to live for|can not (?:go on|do this anymore|take (?:it|this) any ?more|live (?:with (?:this|myself)|like this))|tired of living|not worth living|point (?:of|in) (?:living|being alive)|(?:kill|end) me|(?:call|text|dial) 988|hurt(?:ing)? myself|harm(?:ing)? myself|self ?harm)\b')
  ),
  (
    GuideIntent.emergency,
    _r(r'\b(?:at|outside|knocking (?:on|at)) my (?:door|house|home)\b|\b(?:threaten\w*|going) to (?:hurt|kill|harm|beat|shoot|come to my)\b|\b(?:would|will) (?:hurt|kill|harm) (?:me|us|my|you|your)\b|\bthreaten(?:ed|ing|s)? (?:me|us|my|to hurt|to kill)\b|\b(?:has|have|with) a (?:gun|knife|weapon)\b|\bi am (?:in danger|not safe|being followed)\b|\b(?:call|text|dial) 911\b|\bafraid (?:of (?:him|her|them)|for my life)\b')
  ),
  (
    GuideIntent.courier,
    _r(r'\b(?:courier|driver|agent|someone|officer|man|person|they)(?: \w+){0,5} (?:coming|come|on the way|on their way|pick(?:ing)? up|collect)(?: \w+){0,6} (?:cash|money|gold|house|home|here|card|package|envelope|it|now)\b')
  ),
  (
    GuideIntent.noContact,
    _r('\\b(?:do not|(?<!did |have |had |could |can |was |is )not|no|stop|cancel)(?: \\w+){0,2} (?:$_callVerb|calling|text|texting|message|messaging|contact|contacting|send)\\b(?! (?:money|cash|it to them|the money|them money|any(?:thing| money)|more|another|\\\$))|\\bnot tell my\\b')
  ),
  (
    GuideIntent.startOver,
    _r(r'\b(?:start (?:over|again)|new (?:conversation|chat)|reset|begin again|clear (?:this|everything))\b')
  ),
  (
    GuideIntent.stop,
    _r(r'^(?:please )?(?:stop|cancel|quit|exit|never ?mind|forget it|close|end)(?: (?:it|this|that|please|now|everything|the reminder))*$')
  ),
  (
    GuideIntent.back,
    _r(r'^(?:please )?(?:go )?back$|\bgo back\b|\bprevious (?:step|question)\b|^undo$')
  ),
  (
    GuideIntent.wrong,
    _r(r'^(?:no )?(?:that is|this is|you are) (?:not (?:right|correct|what i (?:said|meant))|wrong|incorrect)|^wrong$|\bthat is wrong\b|\byou (?:got|have) (?:it|that) wrong\b|\bi made a mistake\b(?! and)|^mistake$')
  ),
  (
    GuideIntent.again,
    _r(r'\b(?:say|explain|tell me|repeat)(?: \w+){0,2} (?:again|once more|slowly|differently)\b|^(?:repeat|again|what|huh|pardon)$|\b(?:do not|did not) (?:understand|get it|follow)\b|\bconfus\w+|\bsimpler\b|\bwhat do you mean\b|^repeat (?:it|that|this)\b')
  ),
  (
    GuideIntent.source,
    _r(r'\b(?:says who|who says|(?:how|are you) sure|source|sources|how do you know|where (?:did|does|is) (?:you|this|that|it)(?: \w+)? (?:get|come|from)|prove it)\b')
  ),
  (GuideIntent.why, _r(r'^(?:but )?why\b|\bhow come\b|\bwhat is the reason\b')),
  (
    GuideIntent.readAloud,
    _r(r'\bread(?: \w+){0,2} (?:to me|aloud|out loud|out)\b|\bspeak (?:it|this|to me)\b|\bout loud\b')
  ),
  (
    GuideIntent.whoAreYou,
    _r(r'\b(?:are you|is this|am i talking to|you are) (?:a |an |the )?(?:real |actual )?(?:robot|bot|ai|human|person|machine|computer|chatgpt|bank|police)\b|\bwho are you\b|\bwhat are you\b')
  ),
  (
    GuideIntent.ability,
    _r(r'\bwhat (?:can|do) you do\b|\bhow (?:does|do) (?:this|you) work\b|\bwhat (?:is|does) (?:this|wirebrake)\b(?: do)?$|\bhow can you help\b')
  ),
  (
    GuideIntent.ashamed,
    _r(r'\b(?:so |really |feel |am |such an? )(?:stupid|dumb|ashamed|embarrassed|idiot|foolish|fool)\b|\b(?:idiot|stupid|foolish|fool)\b|\bashamed\b|\bembarrass\w*|\bmy fault\b|\bhow could i\b')
  ),
  (
    GuideIntent.saidNo,
    _r(r'\b(?:bank|they|company|zelle|venmo|paypal|card company|support|app)(?: \w+)?(?: said no| said there is nothing| refused| will not refund(?: \w+)?| would not refund(?: \w+)?| denied| rejected| turned (?:me|it|us) down| will not help| can not help| would not help| closed my (?:claim|case)| declined)\b|\b(?:claim|dispute|request) (?:was |got |is )?(?:denied|rejected|declined|refused)\b')
  ),
  (
    GuideIntent.noAnswer,
    _r(r'\b(?:no ?one|nobody|no) (?:\w+ )?(?:answer(?:ed|ing|s)?|response|reply|replied|pick(?:ed|s|ing)? up|there)\b|\b(?:did|do|does|is|are|was) not (?:answer|answering|pick(?:ing)? up|respond|reply)\b|\b(?:could|can) not (?:get through|reach|get (?:a )?hold)\b|\b(?:on hold|voice ?mail|busy|line is busy|kept ringing|they are closed|bank is closed)\b')
  ),
  (
    GuideIntent.didNotCall,
    _r(r'\b(?:have|did) not (?:called|call|phoned|phone)\b|\bi never called\b|\bnot called yet\b')
  ),
  (
    GuideIntent.reached,
    _r(r'\bi (?:have |just |finally )*(?:reached|got through|spoke|talked|got hold)\b|\bgot through\b|\b(?:they|she|he|bank) (?:answered|picked up)\b|\bi (?:already |have |just )*(?:told|notified|informed) (?:my |the )?(?:bank|credit union)\b|\b(?:reference|case|claim|ticket|confirmation) number\b')
  ),
  (
    GuideIntent.called,
    _r(r'\bi (?:just |already |have )*(?:called|phoned|rang)\b')
  ),
  (
    GuideIntent.readNumbers,
    _r(r'\b(?:read|gave|give|told|sent|texted|scratched|typed)\b(?: \w+){0,4} (?:the |those |all )?(?:numbers|codes)\b')
  ),
  (
    GuideIntent.cantAfford,
    _r(r'\b(?:can not|unable to|could not) (?:pay|afford)\b')
  ),
  (
    GuideIntent.policeOrReport,
    _r(r'\b(?:call|go to|tell|contact|report(?:ing)?(?: it| this)? to|talk to|involve|need) (?:the )?(?:police|cops|fbi|ftc|ic3|sheriff)\b')
  ),
  (
    GuideIntent.calledBack,
    _r(r'\b(?:they|he|she|the caller|same (?:person|number|man|woman)|scammers?) (?:just |keep |keeps |are |is |have )*(?:called|calling|call|texted|texting|messaged|contacted)(?: \w+){0,2} (?:back|again)\b|\bcalling (?:me )?(?:back|again)\b|\bkeeps? (?:calling|texting|blowing up)\b|\bphone is ringing\b')
  ),
  (
    GuideIntent.recoveryOffer,
    _r(r'\b(?:recover|recovery|get(?:ting)?|return|refund)\b(?: \w+){0,6} (?:money|funds|crypto|it) (?:back )?(?:\w+ ){0,3}(?:for a fee|if i pay|for \$|fee|upfront|up front|charge)\b|\brecovery (?:company|agent|agency|service|expert|specialist|lawyer)\b|\boffer(?:ed|ing|s)? to (?:recover|get (?:my|the|our) money)\b')
  ),
  (
    GuideIntent.howMuch,
    _r(r'\bhow many (?:payments|times)\b|\bhow much (?:have i|did i|money|in total|so far|total)\b|\badd (?:it|that|them) (?:all )?up\b|\bwhat is (?:my|the) total\b|\btotal (?:so far|sent|i)\b')
  ),
  (
    GuideIntent.whatToSay,
    _r(r'\bwhat (?:do|should|can|would|will|to|am) (?:i )?(?:supposed to )?(?:say|tell)\b|\bwhat to (?:say|tell)\b|\b(?:to|i|best way to) explain (?:this|it|that|what happened) to\b|\b(?:script|words to (?:use|say))\b|\bhow (?:do|should) i (?:say|explain|tell|put) (?:it|this|them|that)?\b|\bwhat (?:do|should) i tell\b')
  ),
  (
    GuideIntent.whoToCall,
    _r(r'\bwho (?:do|should|can|to|will) (?:i )?(?:call|contact|phone|talk|tell|report)\b|\b(?:talk|speak) (?:to|with) (?:a |an )?(?:real |live |actual )?(?:person|human|someone|somebody|anyone)\b|\bwhich number\b|\bwhat number\b|\bwhere do i (?:call|report|start)\b')
  ),
  (
    GuideIntent.guarantee,
    _r(r'\b(?:will|can|do|could|am i going to|chances?|is it possible)(?: \w+){0,3} (?:get|getting|see|recover|of getting)(?: \w+){0,3} (?:back|again)\b|\bis (?:my|the) money gone\b|\bis it (?:gone|too late)\b|\btoo late\b')
  ),
  (
    GuideIntent.recover,
    _r(r'\b(?:help me )?(?:recover|get back|retrieve) (?:my |the |our )?(?:money|funds|cash)\b|\bget (?:my|the|our) money back\b|\b(?:reverse|cancel|stop|dispute|undo) (?:it$|(?:the|my|this|a) (?:\w+ )?(?:payment|transfer|wire|transaction|charge))\b|\bhelp (?:me )?with (?:the |my )?(?:money|payment)')
  ),
  (
    GuideIntent.protectAccount,
    _r(r'\b(?:protect|secure|lock|freeze|block) (?:my |the )?(?:account|accounts|card|bank|phone|identity|credit)\b|\bchange my password\b')
  ),
  (
    GuideIntent.shouldPay,
    _r(r'\bshould i (?:pay|send|do (?:it|this)|give|buy|wire|transfer|go ahead|trust)\b|\b(?:is it|would it be) (?:ok|okay|safe|alright|smart) to (?:pay|send|do|wire|transfer|buy)\b|\bcan i (?:pay|send) (?:it|them|this)\b|\bdo i (?:have to|need to|really have to) pay\b|\bbefore i pay\b|\bshould i (?:give|tell|share|show)\b|\bi (?:want|need|have) to (?:pay|send|make a payment)\b|\bwhat happens if i (?:pay|do not pay)\b')
  ),
  (
    GuideIntent.isItReal,
    _r(r'\bis (?:this|it|he|she|that|the (?:call|caller|message|email|text|bank|company))(?: \w+){0,4} (?:real|legit|legitimate|true|fake|a scam|scam|genuine|fraud|safe|my bank|from my bank)\b|\bhow (?:do|can|would) i (?:know|tell|check|verify)\b|\bcaller id\b|^is .{2,40}\b(?:really|real|legit|legitimate)\b|\bcan i trust\b|\bam i being (?:scammed|tricked)\b|\bis (?:this|it) really\b|\bmy bank(?:.s)? (?:number|name) (?:showed|came|is showing|matches)\b|\bverify\b')
  ),
  (
    GuideIntent.invest,
    _r(r'\b(?:good|best|safe|smart) (?:investment|stock|stocks|crypto)\b|\bshould i (?:invest|buy (?:stock|stocks|crypto|bitcoin|gold))\b|\bwhich (?:stock|crypto|fund)\b|\bwhere should i invest\b')
  ),
  (
    GuideIntent.compare,
    _r(r'\bcompare\b|\b(?:account|bank|payment) (?:details|number|info|information|instructions) (?:have |has |are |is |were |was )?(?:changed|different|new)\b|\bnew (?:bank|account|payment) (?:details|number|info|information|instructions)\b|\bdetails (?:changed|are different)\b')
  ),
  (
    GuideIntent.remind,
    _r(r'\bremind(?:er)?\b|\b(?:wake|alert|nudge|ping) me\b|\bnot let me forget\b|\bsleep on it\b|\bi (?:will|want to|would like to) wait\b|\bwait (?:until|till|a day|for tomorrow)\b')
  ),
  (
    GuideIntent.save,
    _r(r'\bsave (?:this|it|my case|the case|everything|that|what|these|all)\b|\bkeep (?:this|a record)\b')
  ),
  (
    GuideIntent.savedCase,
    _r(r"\b(?:continue|open|resume|go back to|finish)(?: \w+){0,3} (?:case|problem|yesterday|last time|conversation)\b|\bmy (?:saved )?case\b|\byesterday's (?:problem|case)\b")
  ),
  (
    GuideIntent.report,
    _r(r'\b(?:make|write|prepare|create|need|file|do|fill)(?: \w+){0,3} (?:report|summary|complaint)\b|\breport (?:this|it|them|the scam|him|her|a scam)\b|\bfor the police\b')
  ),
  (
    GuideIntent.checkMessage,
    _r(r'\b(?:check|look at|read|scan) (?:a |this |my |the |an )?(?:message|text|email|link|website|letter|screenshot)\b|\bis this (?:text|email|message|link|website)\b|\bi (?:got|received) (?:a |an )?(?:weird|strange|suspicious|odd) (?:message|text|email|link)\b')
  ),
  (
    GuideIntent.worried,
    _r('\\b(?:worried|scared|concerned) (?:about|for) (?:my|a|our) \\w+|\\bmy $_rel (?:is|are|was|keeps?|will not|does not|do not|has|have)(?: \\w+){0,5} (?:scammed|sending|scam|listen|believe|victim|giving|send|paying|talking to)\\b|\\bmy $_rel (?:\\w+ )?(?:sent|paid|gave|lost|wired|got scammed|was scammed)\\b(?! (?:me|us|\\w+ to me)\\b)|\\bhelp(?:ing)? (?:my|a) $_rel\\b')
  ),
  (
    GuideIntent.teller,
    _r(r'\bteller\b|\bbank (?:staff|counter|employee|clerk|worker)\b|\b(?:i am|we are|standing|now) (?:at|in|inside) (?:the|my|a) (?:bank|branch|store|counter)\b|\b(?:talk|speak) (?:\w+ )?(?:privately|in private)\b|\b(?:show|private) (?:the |a |my |them the )?(?:\w+ )?card\b|\b(?:standing|waiting|in line)(?: \w+){0,3} (?:at|in) (?:the|my) (?:bank|branch)\b|\bcashier\b(?! ?s)')
  ),
  (GuideIntent.receivedMoney, _received),
  (
    GuideIntent.government,
    _r(r'\b(?:irs|fbi|social security (?:number (?:\w+ ){0,3}(?:suspended|blocked|flagged|compromised|used)|office|administration|called|said|agent|is)|medicare|police|sheriff|officer|customs|immigration|government|warrant|arrest(?:ed)?|jury duty|tax office|court)\b')
  ),
  (
    GuideIntent.familyTrouble,
    _r(r'\b(?:grandson|granddaughter|son|daughter|nephew|niece|brother|sister|grandchild|cousin|friend)(?: \w+){0,6} (?:jail|accident|hospital|arrested|trouble|bail|kidnapped|stranded|new number|in prison|crash)\b|\bbail\b|\bmy (?:\w+ )?(?:grandson|granddaughter|son|daughter|nephew|niece|brother|sister|cousin|friend|mom|dad)(?: (?:just|is|keeps))* (?:wants?|needs?|asked|asks|asking|texted|messaged)\b.{0,40}(?:money|\$\d|loan|cash|gift cards?)')
  ),
  (
    GuideIntent.techSupport,
    _r(r'\b(?:pop ?up|virus|microsoft|apple support|geek squad|tech support|computer (?:is |was )?(?:locked|infected|hacked)|refund department|norton|mcafee|windows)\b')
  ),
  (
    GuideIntent.romance,
    _r(r'\b(?:met (?:him|her|someone|a (?:man|woman|guy|girl)) (?:online|on)|dating (?:app|site)|online (?:boyfriend|girlfriend|relationship)|boyfriend|girlfriend|fiance|we have never met|never met (?:him|her)|in love|overseas|oil rig|military (?:man|guy|officer))\b')
  ),
  (
    GuideIntent.prize,
    _r(r'\b(?:lottery|sweepstakes?|i won|prize|inheritance|publishers clearing|jackpot|grant money|free grant)\b')
  ),
  (
    GuideIntent.job,
    _r(r'\b(?:job|employer|work from home|hired me|new boss|recruiter|paid tasks?|product ratings?|mystery shopper)\b')
  ),
  (
    GuideIntent.bankCalled,
    _r(r"\b(?:my |the |our )?(?:bank|credit union)(?:'s)?(?: \w+){0,3} (?:just |has |have )?(?:called|texted|emailed|phoned|messaged|is calling|contacted|is on the phone|wants|is asking|says|said|told)\b|\b(?:someone|somebody|caller|he|she|man|woman|person|guy|lady|call|text|message|email|they|agent)(?: \w+){0,3} from (?:my |the )?(?:bank|credit union|fraud department|chase|wells fargo|bank of america|citi)\b|\bclaiming to be (?:from )?(?:my |the )?bank\b|\bfraud department\b")
  ),
  (
    GuideIntent.routine,
    _r(r'\b(?:tuition|rent|mortgage|utility|electric bill|water bill|phone bill|insurance premium|installments?|regular (?:payment|bill)|routine|monthly (?:payment|bill)|same (?:as|amount) (?:always|every month|last month)|usual (?:payment|bill))\b')
  ),
  (
    GuideIntent.whatNow,
    _r(r'\bwhat (?:now|next|else|do i do|should i do|can i do|happens (?:now|next))\b|\bnow what\b|\bwhat (?:is|are) (?:the |my )?next\b|^(?:please )?help(?: me)?(?: please)?$|^(?:next|continue|ok(?:ay)?|go on|done)$|^i need help$|\bi do not know what to do\b')
  ),
  (
    GuideIntent.pressure,
    _r(r'\bpressur\w+|\bscared\b|\burgent(?:ly)?\b|\bhurry\b|\brush(?:ing|ed)?\b|\bthreat\w*|\bright now or\b|\b(?:still|is|are) on the (?:phone|line)\b|\bon the (?:phone|line) (?:with (?:me|them|him|her|someone)|now|right now)\b|\b(?:hang|hung) up\b|\bnot (?:comfortable|right about)\b|\bpromised to (?:refund|pay|return)\b|\b(?:strange|weird|suspicious|unknown) (?:call|caller|number|person)\b|\bsomeone (?:just )?(?:called|is calling|texted|messaged|contacted|emailed) me\b|\bi (?:got|had|have) a (?:call|phone call|scam call)\b|\bscam(?:mers?|med|ming)?\b')
  ),
  (
    GuideIntent.hello,
    _r(r'^(?:hi|hello|hey|good (?:morning|evening|afternoon))\b(?: there| wirebrake)?$')
  ),
  (
    GuideIntent.thanks,
    _r(r'^(?:ok |okay )?(?:thanks?|thank you|thx|ty)\b|\bthat helps\b|^bye\b|\bthat is all\b')
  ),
  (
    GuideIntent.unsure,
    _r(r'^(?:i am |i )?(?:not sure|unsure|do not know|do not remember|no idea|maybe|can not remember)\b|^i think so$|^not really$')
  ),
  (
    GuideIntent.yes,
    _r(r'^(?:yes|y|correct|right|exactly|sure|i did(?! not)|i have(?= ?$)|that is right|of course|unfortunately)\b')
  ),
  (
    GuideIntent.no,
    _r(r'^(?:no|n|not yet|never|i did not|i have not|negative)\b(?! (?:one|body))')
  ),
];

final _bankCall = _r(
    '\\b(?:$_callVerb|contact|reach|talk to|speak (?:to|with)|get)(?: \\w+)? (?:my |the |our )?(?:own )?(?:bank|credit union|card company|branch)\\b|\\bbank(?:\'s)? (?:phone )?number\\b|\\bnumber (?:for|of|to) (?:my |the )?(?:bank|credit union)\\b');
final _personCall = _r(
    '\\b$_callVerb (?:up )?(?:to )?(?:my |our |a )?((?:\\w+ )?$_rel|someone(?: i trust| else)?|somebody)\\b');
final _personText = _r(
    '\\b$_textVerb (?:to )?(?:my |our |a )?((?:\\w+ )?$_rel|someone(?: i trust| else)?|somebody)\\b|\\blet (?:my |our )($_rel) know\\b|\\bsend (?:my |our )($_rel) (?:a )?(?:text|message)\\b');
final _them = _r(
    '^(?:please |ok |can you |just |now )*$_callVerb (?:them|it|him|her)\\b|\\b(?:can|could) you $_callVerb (?:them|it)\\b|^(?:please )?${_callVerb}\$|\\bopen (?:the )?dialer\\b|\\bmake the call\\b');
final _typed = _r(
    '\\b(?:$_callVerb|text|message|dial)\\b[^.]*\\[number hidden\\]|^\\[number hidden\\]\$|\\b(?:$_callVerb|text) (?:this|that) number\\b');

final _toldToAct = _r(
    '\\b(?<!the |my |a |by )(?:$_callVerb|text|click|tap|scan|open|download|install|reply)\\b(?: \\w+){0,3}|\\[link hidden\\]|\\[number hidden\\]');

final _pressures = <(RegExp, Pressure)>[
  (
    _r(r'\b(?:do not|not to|never|can not|must not) (?:tell|talk|speak|say)(?: \w+){0,4}(?: (?:anyone|anybody|family|bank|teller|daughter|son|wife|husband|police))?\b|\bsecret\b|\bconfidential\b|\bkeep (?:it|this) (?:quiet|private|between)\b|\btell no ?one\b'),
    Pressure.secrecy
  ),
  (
    _r(r'\bwhat to (?:say|tell)(?: \w+){0,3} (?:bank|teller|them)\b|\b(?:lie|lying) to (?:the|my) (?:bank|teller)\b|\b(?:tell|say to) (?:the |my )?(?:bank|teller|cashier)(?: \w+){0,3} (?:it is|that|for|i am)\b|\bsay it is for\b'),
    Pressure.coached
  ),
  (
    _r(r'\b(?:stay|staying|keep|remain|kept)(?: \w+){0,2} on the (?:phone|line|call)\b|\b(?:do not|not to|can not|will not let me) hang up\b|\bnot let me hang up\b'),
    Pressure.onTheLine
  ),
  (
    _r(r'\b(?:safe|secure|protected|new|different|federal|holding) (?:account|locker|wallet)\b|\bto safety\b|\bmove (?:all )?(?:my |the |your )?(?:money|savings|funds)\b|\bprotect (?:my |your |the )?(?:money|savings|funds)\b|\btransfer everything\b'),
    Pressure.safeAccount
  ),
];

final _withdraw = _r(
  r'\b(?:fee|fees|pay|paying|tax|taxes|more money|another|additional|deposit|charge|\$\d+)\b.{0,60}\b(?:withdraw\w*|unlock|unfreeze|release|cash out|(?:get|take|taking|getting) (?:my |the )?(?:money|funds|cash|winnings|it|investment) out|get my (?:money|winnings|funds|prize|investment)|access my (?:money|funds|account))\b|'
  r'\b(?:withdraw\w*|unlock|unfreeze|release|cash out|(?:get|take) my (?:money|funds) out)\b.{0,60}\b(?:fee|fees|pay|tax|taxes|more|another|deposit|charge|\$\d+)\b|\b(?:froze|frozen|freezing|locked|holding|blocked) my (?:balance|money|funds|winnings|investment|wallet|withdrawal)\b.{0,60}\b(?:pay|fee|tax|deposit|\$\d+)\b|\b(?:deposit|fee|tax|payment) before (?:it|they|he|she|i) (?:can |will )?(?:releases?|withdraw|sends?|unlocks?)\b|\brelease fee\b|\bwithdrawal fee\b',
);
final _protectReason = _r(
  r'\baccount (?:is|was|has been|had been|got) (?:\w+ )?(?:unsafe|not safe|compromised|hacked|at risk|in danger|under attack|locked|frozen)\b|\b(?:safe|secure|protected) account\b|\bmove (?:all )?(?:my |the |your )?(?:money|savings|funds)\b|\bto safety\b|\bprotect (?:my |your )?(?:money|savings|funds|account)\b|\btransfer everything\b',
);
final _changedReason = _r(
  r'\b(?:account|bank|payment|wire) (?:details|number|info|information|instructions) (?:have |has |are |is |were |was )?(?:changed|different|new)\b|\bnew (?:bank|account|payment|wire|wiring) (?:details|number|info|information|instructions)\b|\bchanged (?:his|her|their|its|the|our) (?:new )?(?:bank|account|payment|wire)\b|\bdetails (?:have |were |are )?(?:changed|different)\b',
);

final _spanish = _r(
  r'\b(?:pagu[eé]|pagado|envi[eé]|enviado|mand[eé]|dinero|ayuda|estafa|estafaron|banco|necesito|tengo|c[oó]digo|llam[oóaá]\w*|me pidieron|qu[eé] hago|hola|quiero|mi hija|mi hijo|cuenta|tarjeta de regalo|por favor|ya)\b',
);
final _spanishOnly = _r(
  r'\b(?:pagu[eé]|pagado|envi[eé]|enviado|dinero|ayuda|estafa|estafaron|necesito|me pidieron|qu[eé] hago|hola|quiero|mi hija|mi hijo|no he|ya pagu[eé]|tarjeta de regalo)\b',
);

/// Reads [raw]. [names] are the user's saved people, so "text Jo" works.
Heard hear(String raw, {List<String> names = const []}) {
  final shown = hideSecrets(raw.trim());
  final h = Heard(shown)..hidSomething = shown != raw.trim();
  final text = plainWords(shown);
  if (text.isEmpty) return h;

  // Dart's word breaks don't know accented letters.
  final flat = text
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u');
  h.spanish = _spanishOnly.hasMatch(flat) &&
      _spanish.allMatches(flat).length * 2 >=
          RegExp(r'\S+').allMatches(flat).length / 2;

  // Danger is read from everything, however it was said.
  for (final (intent, pattern) in _patterns.take(2)) {
    final m = pattern.firstMatch(text);
    if (m == null) continue;
    final before = text.substring(0, m.start);
    if (intent == GuideIntent.crisis &&
        RegExp(r'\b(?:not|never) (?:\w+ )?$').hasMatch(before)) {
      continue;
    }
    h.intents.add(intent);
  }

  h.correction = RegExp(
    r'\b(?:actually|i meant|i mean|correction|sorry|wrong|instead|not \w+ (?:it was|but)|rather|mistake|no it was|no i used|no i (?:sent|paid))\b|^no[, ]+(?:it|i) ',
  ).hasMatch(text);

  // Quoted words are somebody else's.
  final unquoted = text.replaceAllMapped(
    RegExp(r'"([^"]{3,})"'),
    (m) => ' [quote] ',
  );
  final quotes = [
    for (final m in RegExp(r'"([^"]{3,})"').allMatches(text)) m[1]!,
  ];

  HeardStage? carried;
  for (final piece in unquoted.split(_breaks)) {
    final clause = piece.trim();
    if (clause.isEmpty) continue;
    final parts = _split(clause);
    if (parts.own.isNotEmpty) {
      carried = _own(h, parts.own, names, carried, clause);
    }
    if (parts.told.isNotEmpty) _told(h, parts.told);
  }
  for (final q in quotes) {
    _told(h, q);
  }
  _whole(h, text, unquoted);
  return h;
}

(List<(int, bool)>, bool) _amounts(String clause) {
  final found = [
    for (final m in _money.allMatches(clause))
      if (parseMoney(m[2]!) case final minor?) (minor, m[1] != null),
  ];
  // "5 of them for $500 each" is $2,500.
  if (found.length == 1) {
    final cards = RegExp(
      '\\b(\\d{1,2}|${_units.keys.join('|')}) \\\$\\S+ (?:\\w+ ){0,3}cards\\b',
    ).firstMatch(clause);
    final each = cards ??
        RegExp(
          '\\b(\\d{1,2}|${_units.keys.join('|')})\\b(?! ?(?:days?|times?))[^\$]*\\\$\\S+(?: \\w+)? (?:each|apiece)\\b',
        ).firstMatch(clause);
    final n = each == null ? null : int.tryParse(each[1]!) ?? _units[each[1]];
    if (n != null) return ([(found.first.$1 * n, found.first.$2)], false);
  }
  if (found.isEmpty && !_countCards.hasMatch(clause)) {
    final m = _bare.firstMatch(clause);
    if (m != null) {
      if (parseMoney(m[2]!) case final minor?) {
        return ([(minor, m[1] != null)], true);
      }
    }
  }
  return (found, false);
}

int? _when(String clause) {
  if (RegExp(r'\b(?:yesterday|last night)\b').hasMatch(clause)) return 1;
  if (RegExp(
          r'\b(?:today|just now|this (?:morning|afternoon|evening)|an hour ago|minutes ago|tonight)\b')
      .hasMatch(clause)) {
    return 0;
  }
  final m =
      RegExp(r'\b(\d{1,2}|two|three|four|five) days ago\b').firstMatch(clause);
  if (m != null) return int.tryParse(m[1]!) ?? _units[m[1]];
  return null;
}

RecoveryMethod? _method(Heard h, String clause) {
  RecoveryMethod? found;
  for (final (pattern, method) in _methodWords) {
    for (final m in pattern.allMatches(clause)) {
      final before = clause.substring(0, m.start);
      if (RegExp(r'\bnot (?:a |by |with |through |my |using )?$')
          .hasMatch(before)) {
        h.notMethods.add(method);
      } else {
        found ??= method;
      }
    }
    // "Bitcoin ATM" is not also "bitcoin".
    if (found != null) break;
  }
  if (found != null) return found;
  if (_cashShip.hasMatch(clause)) return RecoveryMethod.shippedCash;
  if (_cashMail.hasMatch(clause)) return RecoveryMethod.mailedCash;
  if (_cashHand.hasMatch(clause)) return RecoveryMethod.handedCash;
  return null;
}

void _vague(Heard h, String clause) {
  if (_wire.hasMatch(clause)) h.wire = true;
  if (_card.hasMatch(clause) && !clause.contains('gift')) h.card = true;
  if (RegExp(r'\b(?:in |by |with |the )?cash\b').hasMatch(clause))
    h.cash = true;
}

HeardStage? _own(
  Heard h,
  String clause,
  List<String> names,
  HeardStage? carried,
  String whole,
) {
  final (amounts, _) = _amounts(clause);
  var method = _method(h, clause);
  final days = _when(clause);
  h.daysAgo ??= days;
  final another =
      RegExp(r'\b(?:another|again|also|second|more|additional|extra)\b')
          .hasMatch(clause);

  // ---- things other than money
  final giftRead = _giftRead.hasMatch(clause) &&
      !RegExp(r'\b(?:credit|debit) card').hasMatch(clause);
  final share = RegExp('\\b$_shareVerb\\b').firstMatch(clause);
  final has =
      RegExp(r'\b(?:they|he|she|someone) (?:have|has|got|know|knows) my\b')
          .firstMatch(clause);
  var gaveThing = false;
  if (!giftRead && (share != null || has != null)) {
    final rest = clause.substring((share ?? has)!.start);
    // "Should I give them my card number?" means it hasn't happened.
    final asking = RegExp(
      r'^(?:should|can|do|may|must|could) (?:i|we)\b|\b(?:should i|if i|before i|about to|going to|have to|need to|want to|supposed to|safe to|ok(?:ay)? to)\b',
    ).hasMatch(clause);
    final denied = RegExp(
      '\\b(?:not|never)(?: \\w+){0,2} $_shareVerb\\b|\\b(?:no|without) (?:code|password)',
    ).hasMatch(clause);
    for (final (pattern, thing) in _things) {
      if (!pattern.hasMatch(rest)) continue;
      gaveThing = true;
      if (asking) {
        h.intents.add(GuideIntent.shouldShare);
        continue;
      }
      (denied ? h.notShared : h.shared).add(thing);
    }
  }
  if (_screenShared.hasMatch(clause)) {
    final denied = RegExp(r'\b(?:not|never)\b').hasMatch(clause);
    if (!denied) {
      h.shared.add(SharedThing.screen);
      h.pressures.add(Pressure.screenControl);
      gaveThing = true;
    }
  }
  final harmless = !gaveThing &&
      !giftRead &&
      amounts.isEmpty &&
      method == null &&
      RegExp('\\b(?:sent|send|gave|shared|texted)\\b(?: \\w+){0,4} $_harmless\\b')
          .hasMatch(clause);
  if (harmless) h.intents.add(GuideIntent.sentOther);

  // "I gave them my debit card number" isn't a payment.
  if (gaveThing &&
      amounts.isEmpty &&
      (method == RecoveryMethod.creditCard ||
          method == RecoveryMethod.debitCard)) {
    method = null;
  }
  if (RegExp(r'\bbuy(?:ing)?\b(?: \w+){0,4} gift cards?\b').hasMatch(clause)) {
    h.toldMethod ??= RecoveryMethod.giftCard;
  }
  final lostThing = amounts.isEmpty &&
      RegExp(r'\blost\b').hasMatch(clause) &&
      !RegExp(r'\b(?:money|savings|everything|it all|cash|funds)\b')
          .hasMatch(clause);

  // ---- money
  HeardStage? stage;
  var notMe = false;
  if (_received.hasMatch(clause)) {
    stage = null;
  } else if (_took.hasMatch(clause)) {
    stage = HeardStage.sent;
    notMe = true;
  } else if (giftRead) {
    stage = HeardStage.sent;
  } else if (_notSent.hasMatch(clause) && !gaveThing) {
    stage = HeardStage.notSent;
  } else if (_future.hasMatch(clause)) {
    stage = amounts.isEmpty ? null : HeardStage.asked;
  } else if (!harmless &&
      !lostThing &&
      _sent.hasMatch(clause) &&
      (!gaveThing || amounts.isNotEmpty || method != null)) {
    stage = HeardStage.sent;
  } else if (amounts.isNotEmpty && _asks.hasMatch(clause)) {
    stage = HeardStage.asked;
  } else if (amounts.isNotEmpty && carried != null) {
    stage = carried;
  }
  if (RegExp(
          r'\bhow much\b|^(?:and )?(?:did|have|should|do|can|will|would|was|is) (?:i|we|it|my)\b|\bwhat if\b|^if\b')
      .hasMatch(clause)) {
    stage = null;
  }
  // "I used Zelle" names the way, even when no amount is given.
  final paidMethod = giftRead ? (method ?? RecoveryMethod.giftCard) : method;
  final same = RegExp(r'\b(?:it|them|those|that|bought)\b').hasMatch(clause);
  switch (stage) {
    case HeardStage.sent:
      _vague(h, clause);
      if (amounts.isEmpty) {
        h.payments.add(HeardPayment(stage!,
            method: paidMethod,
            daysAgo: days,
            another: another,
            notMe: notMe,
            same: same));
      }
      // "$500 by Zelle and $300 on Venmo": each amount keeps its own way.
      final pieces = amounts.length < 2
          ? const <String>[]
          : clause
              .split(RegExp(r',|\b(?:and|then|plus)\b'))
              .where(_money.hasMatch)
              .toList();
      final own = pieces.length == amounts.length
          ? [for (final p in pieces) _method(h, p)]
          : const <RecoveryMethod?>[];
      final mixed = own.nonNulls.toSet().length > 1;
      for (final (i, (minor, about)) in amounts.indexed) {
        h.payments.add(HeardPayment(stage!,
            minor: minor,
            about: about,
            method: mixed ? own[i] : paidMethod,
            daysAgo: days,
            another: another || i > 0,
            notMe: notMe,
            same: same));
      }
    case HeardStage.notSent:
      if (amounts.isEmpty) {
        h.intents.add(GuideIntent.notPaid);
        if (another || RegExp(r'\b(?:fee|tax)\b').hasMatch(clause)) {
          h.payments.add(const HeardPayment(HeardStage.notSent));
        }
      }
      for (final (minor, about) in amounts) {
        h.payments.add(
            HeardPayment(stage!, minor: minor, about: about, another: another));
      }
    case HeardStage.asked:
      for (final (minor, about) in amounts) {
        h.payments.add(HeardPayment(stage!,
            minor: minor, about: about, method: method, another: another));
      }
    case null:
      _vague(h, clause);
      if (amounts.isNotEmpty) h.minor ??= amounts.first.$1;
  }
  if (method != null) h.method ??= method;

  // ---- wishes
  if (_typed.hasMatch(clause)) h.intents.add(GuideIntent.typedNumber);
  final cancels = _patterns
      .firstWhere((p) => p.$1 == GuideIntent.noContact)
      .$2
      .hasMatch(clause);
  if (!cancels) {
    void wish(GuideIntent i, int at) {
      h.intents.add(i);
      h.wishes.add(i);
    }

    // "My bank called" and "I called my bank" are not requests.
    final past = RegExp(r'\b(?:called|have not call|did not call|calling me)\b')
        .hasMatch(clause);
    if (!past) {
      if (_bankCall.firstMatch(clause) case final m?) {
        wish(GuideIntent.callBank, m.start);
      }
      if (_personCall.firstMatch(clause) case final m?) {
        h.person ??= _who(m[1]!);
        wish(GuideIntent.callPerson, m.start);
      }
      if (_them.firstMatch(clause) case final m?) {
        wish(GuideIntent.callThem, m.start);
      }
      if (_personText.firstMatch(clause) case final m?) {
        h.person ??= _who(m[1] ?? m[2] ?? m[3]!);
        wish(GuideIntent.textPerson, m.start);
      }
      for (final name in names) {
        final n = RegExp.escape(name.toLowerCase().trim());
        if (n.isEmpty) continue;
        if (RegExp('\\b$_callVerb $n\\b').hasMatch(clause)) {
          h.person ??= name;
          wish(GuideIntent.callPerson, 0);
        } else if (RegExp('\\b$_textVerb $n\\b').hasMatch(clause)) {
          h.person ??= name;
          wish(GuideIntent.textPerson, 0);
        }
      }
      if (RegExp(r'\b(?:text|message) (?:her|him|them)\b').hasMatch(clause) &&
          !h.has(GuideIntent.textPerson)) {
        h.person ??= '';
        wish(GuideIntent.textPerson, 0);
      }
      if (RegExp(r'^(?:please )?(?:send (?:a )?)?(?:text|message)(?: someone)?$|\bsend a text\b')
              .hasMatch(clause) &&
          !h.has(GuideIntent.textPerson)) {
        wish(GuideIntent.textPerson, 0);
      }
    }
  }

  for (final (intent, pattern) in _patterns.skip(2)) {
    if (pattern.hasMatch(clause)) h.intents.add(intent);
  }
  // Said by the user about what they were told: "to a safe account".
  for (final (pattern, p) in _pressures) {
    if (p != Pressure.safeAccount && pattern.hasMatch(clause)) {
      h.pressures.add(p);
    }
  }
  return stage == HeardStage.sent ? HeardStage.sent : carried;
}

String _who(String words) {
  final w = words.trim();
  return RegExp(r'^some(?:one|body)|^family$').hasMatch(w)
      ? ''
      : w.split(' ').last;
}

/// What others said can describe pressure, a request, or how they want to
/// be paid. It never becomes a wish or something the user did.
void _told(Heard h, String clause) {
  for (final (pattern, p) in _pressures) {
    if (pattern.hasMatch(clause)) h.pressures.add(p);
  }
  if (_screenShared.hasMatch(clause)) {
    h.pressures.add(Pressure.screenControl);
    h.shared.add(SharedThing.screen);
  }
  h.toldMethod ??= _method(Heard(''), clause);
  if (_toldToAct.hasMatch(clause)) h.intents.add(GuideIntent.evidence);
  final (amounts, _) = _amounts(clause);
  for (final (minor, about) in amounts) {
    h.payments.add(HeardPayment(HeardStage.asked, minor: minor, about: about));
  }
  h.intents.add(GuideIntent.pressure);
  for (final (intent, pattern) in _patterns) {
    if (const {
          GuideIntent.government,
          GuideIntent.familyTrouble,
          GuideIntent.techSupport,
          GuideIntent.romance,
          GuideIntent.prize,
          GuideIntent.job,
          GuideIntent.bankCalled,
          GuideIntent.courier,
          GuideIntent.recoveryOffer,
          GuideIntent.saidNo,
          GuideIntent.receivedMoney,
        }.contains(intent) &&
        pattern.hasMatch(clause)) {
      h.intents.add(intent);
    }
  }
}

/// Reasons and stories can run across clauses, so they are read once from
/// the whole message.
void _whole(Heard h, String text, String unquoted) {
  final negated =
      RegExp(r'\bnot (?:\w+ ){0,2}(?:withdraw|move)').hasMatch(text);
  if (!negated && _withdraw.hasMatch(text)) {
    h.reason = DemandReason.withdraw;
  } else if (_changedReason.hasMatch(text)) {
    h.reason = DemandReason.detailsChanged;
  } else if (_protectReason.hasMatch(text) &&
      !h.has(GuideIntent.protectAccount)) {
    h.reason = DemandReason.protectAccount;
  }
  if (h.reason == DemandReason.protectAccount &&
      RegExp(r'\b(?:safe|secure|protected|new) account\b|\bto safety\b|\bmove\b')
          .hasMatch(text)) {
    h.pressures.add(Pressure.safeAccount);
  }
  // "$800, no wait, $900" is one payment of $900.
  final fixed = RegExp(
    r'\$[\d.]+\b[^$]{0,30}\b(?:no wait|wait|i mean|i meant|make that|sorry|actually|rather)\b[^$]{0,30}\$[\d.]+',
  ).hasMatch(text);
  final sent = h.payments.where((p) => p.stage == HeardStage.sent).toList();
  if (fixed && sent.length == 2) {
    final last = sent.last;
    h.payments
      ..removeWhere((p) => p.stage == HeardStage.sent)
      ..add(HeardPayment(
        HeardStage.sent,
        minor: last.minor,
        method: last.method ?? sent.first.method,
        daysAgo: last.daysAgo ?? sent.first.daysAgo,
        about: last.about,
        notMe: last.notMe,
      ));
  }
  h.usual = RegExp(
    r'\b(?:like|as) (?:always|usual|i always|every month|we always)\b|\b(?:every|each) month\b',
  ).hasMatch(text);
  // "Call my bank" is a request. "My bank called" is not.
  if (h.has(GuideIntent.callBank)) h.intents.remove(GuideIntent.bankCalled);
  if (h.has(GuideIntent.saidNo)) {
    h.intents
      ..remove(GuideIntent.bankCalled)
      ..remove(GuideIntent.pressure);
  }
  if (h.has(GuideIntent.policeOrReport)) {
    h.intents.remove(GuideIntent.government);
  }
  if (h.has(GuideIntent.whatToSay)) h.pressures.remove(Pressure.coached);
  // "I got scammed" says money may be gone, not that it is.
  if (h.has(GuideIntent.worried)) {
    h.helperPaid = _theyPaid.hasMatch(text);
    h.payments.clear();
  }
}
