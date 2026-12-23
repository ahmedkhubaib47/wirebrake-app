/// Scripts scammers use that the v1 rules missed (v3).
///
/// Sources for the patterns: FTC and CFTC consumer alerts and state
/// investment-scam trackers. Each entry can set a minimum level, so a
/// quoted, unmistakable demand ("pay the tax to withdraw") can never be
/// averaged away by the statistical model.
library;

import 'models.dart';

class ScriptPattern {
  ScriptPattern(this.type, String source, this.weight, this.explanation,
      {this.floor})
      : regex = RegExp(source, caseSensitive: false, unicode: true);

  final SignalType type;
  final RegExp regex;
  final double weight;
  final String explanation;

  /// Minimum verdict when this is found and not negated.
  final RiskLevel? floor;
}

/// "We never ask customers to…": an organization describing its own rule.
final RegExp _ownPolicy = RegExp(
  r"\b(we|they|bank|irs|agency|company|police|officers?)( will| would)? never\b"
  r"[^.!?,;:\n]{0,45}$",
  caseSensitive: false,
);

bool isOwnPolicy(String text, int start) {
  final from = start > 70 ? start - 70 : 0;
  return _ownPolicy.hasMatch(text.substring(from, start));
}

/// "We will never ask you to…", "do not…", "no gift cards": the sentence
/// warns against the thing, so it must not set a minimum level.
final RegExp _negated = RegExp(
  r"\b(never|not|no|nobody|don'?t|won'?t|doesn'?t|didn'?t|isn'?t|without|avoid|"
  r"beware|nunca|ning[uú]n|ninguna|jam[aá]s)\b[^.!?,;:\n]{0,45}$",
  caseSensitive: false,
);

bool isNegated(String text, int start) {
  final from = start > 70 ? start - 70 : 0;
  return _negated.hasMatch(text.substring(from, start));
}

const _withdrawWhy =
    'They want a payment before you can take your own money out. Real '
    'companies take fees from the balance. This is how fake platforms get '
    'one last payment.';
const _giftWhy =
    'Nobody real is ever paid with gift card codes. Once you read out a code '
    'the money is gone.';
const _pickupWhy =
    'No bank, agency, or lawyer sends someone to your home to collect cash or '
    'gold.';
const _safeAccountWhy =
    'Your money does not need to be moved to be protected. "Safe account" '
    'means the scammer\'s account.';
const _lureWhy =
    'Easy, fast profit is the bait in fake trading platforms. Small early '
    'withdrawals are allowed so you trust it and put in more.';
const _strangerWhy =
    'A friendly "wrong number" text that keeps chatting is how many '
    'investment and romance scams begin.';
const _jobWhy =
    'Easy online work with high daily pay is a common scam. Later you are '
    'told to pay in before you can be paid.';
const _recoveryWhy =
    'People who promise to get lost money back for a fee are usually a '
    'second scam.';
const _codeWhy =
    'A code sent to your phone is a key to your account. Anyone who asks for '
    'it is trying to get in.';
const _remoteWhy =
    'This app lets another person see and control your screen, including your '
    'bank app.';

ScriptPattern _s(SignalType t, String re, double w, String why,
        [RiskLevel? floor]) =>
    ScriptPattern(t, re, w, why, floor: floor);

const _danger = RiskLevel.danger;
const _caution = RiskLevel.suspicious;

final List<ScriptPattern> scriptPatterns = [
  // ---- pay to withdraw
  _s(
      SignalType.unusualPayment,
      r"\b(pay|deposit|top[- ]?up|send|transfer|settle|cover|add)\b[^.!?\n]{0,60}\b(tax(es)?|fees?|charges?|deposit|percent|margin|verification|\d+)\b[^.!?\n]{0,45}\b(to|before|so (you|we)( can)?|in order to|and then)\b[^.!?\n]{0,30}\b(withdraw\w*|cash[- ]?out|unlock\w*|release|unfreeze|(claim|receive|get) (your |the )?(winnings?|prize|payout|funds))\b",
      0.40,
      _withdrawWhy,
      _danger),
  _s(
      SignalType.unusualPayment,
      r"\b(withdraw(al|als|ing)?|cash[- ]?out|winnings|payout|jackpot)\b[^\n]{0,80}\b(must|need to|have to|required to|should|first|please)\b[^\n]{0,25}\b(pay|deposit|top[- ]?up|send|transfer|settle)\b",
      0.38,
      _withdrawWhy,
      _danger),
  _s(
      SignalType.unusualPayment,
      r"\b(cash[- ]?out|withdraw)\b[^.!?\n]{0,15},? (please )?(top[- ]?up|deposit|recharge|pay)\b",
      0.40,
      _withdrawWhy,
      _danger),
  // ---- gift card codes
  _s(
      SignalType.unusualPayment,
      r"\b(buy|get|purchase|pick up|grab)\b[^.!?\n]{0,50}\b(gift|steam|itunes|google play|apple|vanilla|razer|target|walmart|amazon|ebay) (gift )?cards?\b[^\n]{0,90}\b(codes?|numbers?|pins?|scratch|photos?|pictures?|pics?|back of)\b",
      0.40,
      _giftWhy,
      _danger),
  // ---- cash or gold collected at the door
  _s(
      SignalType.unusualPayment,
      r"\b(courier|agent|driver|officer|marshal|someone|lawyer|bondsman|representative)\b[^.!?\n]{0,45}\b(pick(s|ed)?[- ]?up|collect|come (by|to|over)|will come|coming|meet you)\b[^\n]{0,60}\b(cash|money|gold|envelope|bars?|funds|home|house|door)\b",
      0.36,
      _pickupWhy,
      _caution),
  _s(
      SignalType.unusualPayment,
      r"\b(convert|withdraw|turn|move|change|liquidate)\b[^.!?\n]{0,45}\b(savings?|money|funds|account|retirement|401k|ira)\b[^.!?\n]{0,30}\b(gold|silver|cash|bitcoin|crypto)\b[^.!?\n]{0,60}\b(protect|secure|safe|safeguard|investigation|courier|agent)\w*\b",
      0.40,
      _pickupWhy,
      _danger),
  // ---- the "safe account"
  _s(
      SignalType.unusualPayment,
      r"\b(move|transfer|send|put)\b[^.!?\n]{0,30}\b(money|funds|savings|balance)\b[^.!?\n]{0,25}\b(to|into|in)\b[^.!?\n]{0,20}\b(safe|secure|secured|protected|federal|treasury|government)\b[^.!?\n]{0,15}\b(account|wallet|locker|vault)\b",
      0.40,
      _safeAccountWhy,
      _danger),
  // ---- threats from "the government"
  _s(
      SignalType.authority,
      r"\b(your|the) (ssn|social security( number)?|medicare( number| card)?|number|benefits|identity)\b[^.!?\n]{0,40}\b(suspend|block|cancel|compromis|frozen|terminat|linked to)\w*\b|\b(you('ll| will)( be)?|be) (arrested|deported|jailed|prosecuted)\b|\b(warrant|police|marshals?|deputies)\b[^.!?\n]{0,40}\b(your arrest|will (come|arrest)|to your (home|house|door))\b",
      0.30,
      'Real agencies write letters. They do not threaten arrest by phone or '
          'text.',
      _caution),
  _s(
      SignalType.urgency,
      r"\bpress (1|one)\b[^.!?\n]{0,60}\b(speak|talk|connect|agent|officer|representative|avoid)\w*\b",
      0.16,
      'A recording that asks you to press a key is trying to get you on the '
          'line with a scammer.'),
  // ---- "your account is locked, tap here"
  _s(
      SignalType.credentialRequest,
      r"\b(account|card|kyc|payment|billing|apple[- ]?id|wallet|membership|subscription)\b[^\n]{0,60}\b(suspend|lock|limit|restrict|block|on hold|expire|clos|disabl|deactivat|declin|unable to process|problem process)\w*\b[^\n]{0,90}\b(click|tap|link|update|verify|confirm|submit|reactivate|unlock|restore|log ?in|visit|call)\b",
      0.28,
      'A locked account is the most common excuse to get you onto a fake '
          'page. Open the real app and look there.',
      _caution),
  // ---- remote access
  _s(
      SignalType.remoteAccess,
      r"\b(download|install|open|get|use)\b[^.!?\n]{0,30}\b(any ?desk|team ?viewer|quick ?support|rust ?desk|air ?droid|ultra ?viewer|zoho assist|supremo|screen ?connect)\b",
      0.34,
      _remoteWhy,
      _caution),
  _s(
      SignalType.remoteAccess,
      r"\b(any ?desk|team ?viewer|quick ?support|rust ?desk|air ?droid|ultra ?viewer|zoho assist|supremo|screen ?connect)\b[^\n]{0,60}\b(read|tell|give|send)\b[^.!?\n]{0,25}\b(number|code|id|address)\b",
      0.40,
      _remoteWhy,
      _danger),
  // ---- codes
  _s(
      SignalType.credentialRequest,
      r"\b(read|tell|give|send|text|forward)\b[^.!?\n]{0,15}\b(me|us|back)\b[^.!?\n]{0,30}\b((6|six|4|four)[- ]digit|one[- ]time|verification|security|confirmation|login)\b[^.!?\n]{0,10}\b(code|number|pin|passcode)\b",
      0.34,
      _codeWhy,
      _caution),
  // ---- investment lure
  _s(
      SignalType.investmentLure,
      r"\b(made|make|earn(ed|ing)?|profits?|returns?|gain(s|ed)?|up)\b[^.!?\n]{0,30}\b\d{1,4} ?(%|percent)[^.!?\n]{0,25}\b(day|daily|week(ly)?|month(ly)?|hours?|guaranteed)\b",
      0.32,
      _lureWhy,
      _caution),
  _s(
      SignalType.investmentLure,
      r"\b(uncle|aunt|cousin|mentor|teacher|professor|analyst|assistant|insider|friend)\b[^.!?\n]{0,25}\b(works?|knows?|trades?|makes?|made|taught|teaches me|shows?|showed|helps?|guides?|gives?)\b[^.!?\n]{0,35}\b(trad(e|ing)|gold|crypto|forex|bitcoin|invest\w*|signals?)\b",
      0.30,
      _lureWhy,
      _caution),
  _s(
      SignalType.investmentLure,
      r"\b(start|begin|try)\b[^.!?\n]{0,20}\bsmall (amount|deposit|investment|sum)\b|\bwithdraw (it )?(at )?any ?time\b",
      0.22,
      _lureWhy),
  _s(
      SignalType.investmentLure,
      r"\b(guaranteed|risk[- ]free|no risk|zero risk)\b[^.!?\n]{0,25}\b(profits?|returns?|income|winnings?|earnings)\b|\b(double|triple|10x) your (money|investment|bitcoin|crypto|deposit)\b",
      0.36,
      _lureWhy,
      _caution),
  _s(
      SignalType.investmentLure,
      r"\b(join|add you to|invite you to)\b[^.!?\n]{0,40}\b(vip|trading|investment|stock|signals?|crypto)\b[^.!?\n]{0,20}\b(group|channel|chat|community)\b",
      0.30,
      _lureWhy,
      _caution),
  // ---- friendly stranger
  _s(
      SignalType.strangerContact,
      r"\b(wrong (number|person)|saved the wrong|number was (saved|given)|added (you )?by mistake)\b[^\n]{0,140}\b(kind|nice|friends?|fate|destiny|how is your day|where are you|live in|work in|i am|i'm|my name|meet you|chat)\b",
      0.32,
      _strangerWhy,
      _caution),
  // ---- task and job scams
  _s(
      SignalType.investmentLure,
      r"\b(part[- ]?time|remote|online|work from home|flexible|simple)\b[^\n]{0,60}\b(job|work|position|tasks?|role)\b[^\n]{0,120}\b(earn|paid|pay|salary|income|\$|commission)\b[^\n]{0,40}\b\d{2,4}\b[^\n]{0,40}\b(day|daily|hour|week|minutes)\b",
      0.32,
      _jobWhy,
      _caution),
  _s(
      SignalType.investmentLure,
      r"\b(rate|like|review|optimi[sz]e|boost)\b[^.!?\n]{0,25}\b(apps?|products?|videos?|hotels?|orders?|listings?)\b[^\n]{0,70}\b(earn|paid|commission|\$ ?\d+|\d+ ?(usd|usdt|dollars))\b",
      0.34,
      _jobWhy,
      _caution),
  // ---- recovery of lost money
  _s(
      SignalType.impersonation,
      r"\b(recover|get back|retrieve|trace)\b[^.!?\n]{0,30}\b(lost|stolen|scammed)\b[^.!?\n]{0,20}\b(money|funds|crypto|bitcoin|assets|investment)\b",
      0.32,
      _recoveryWhy,
      _caution),

  // ---- Spanish ------------------------------------------------------
  _s(
      SignalType.secrecy,
      r"\bno (se )?l[eo]s? (digas?|cuentes?|diga|comentes?)\b|\bno (se lo )?(digas?|cuentes?) (a )?(nadie|mi|tu|su)\b|\bes un secreto\b|\bqued[ae] entre nosotros\b",
      0.26,
      'Le piden guardar el secreto. / They want you to keep it secret, a '
          'classic scam sign.'),
  _s(
      SignalType.impersonation,
      r"\b(abuel[ao]|abuelit[ao]|mam[aá]|pap[aá]|t[ií][ao])\b[^.!?\n]{0,30}\bsoy (yo|tu|su)\b|\b(cambi[eé] de n[uú]mero|(este es )?mi nuevo n[uú]mero|perd[ií] mi (tel[eé]fono|celular))\b",
      0.24,
      'Dice ser de la familia. Llame al número que ya tiene. / They claim to '
          'be family. Call the number you already have.'),
  _s(
      SignalType.emergency,
      r"\b(tuve|tuvo|hubo) un (accidente|choque)\b|\b(en el hospital|en la c[aá]rcel|arrestad[ao]|detenid[ao]|preso|fianza)\b",
      0.16,
      'Una emergencia repentina. / A sudden emergency used to rush you.'),
  _s(
      SignalType.moneyRequest,
      r"\b(necesito|env[ií][ae]\w*|m[aá]nd[ae]\w*|transfier[ae]\w*|pag(a|ue|ar)\w*|deposit[ae]\w*)\b[^.!?\n]{0,40}(\$ ?\d|\b\d[\d.,]* ?(d[oó]lares|usd|pesos)\b|\b(dinero|plata|efectivo)\b)",
      0.16,
      'Piden dinero. / They are asking for money.'),
  _s(
      SignalType.urgency,
      r"\b(urgente|ahora mismo|de inmediato|inmediatamente|hoy mismo|lo antes posible|[uú]ltimo aviso)\b",
      0.13,
      'Lo apuran para que no piense. / They are rushing you.'),
  _s(
      SignalType.unusualPayment,
      r"\btarjetas? de regalo\b[^\n]{0,90}\b(c[oó]digos?|n[uú]meros?|foto|raspe?)\b|\b(compr[ae]|consig[ae])\b[^.!?\n]{0,30}\btarjetas? de regalo\b",
      0.40,
      'Nadie real cobra con tarjetas de regalo. / Nobody real is paid with '
          'gift cards.',
      _danger),
  _s(
      SignalType.authority,
      r"\b(orden de arresto|ser[aá] (arrestad|deportad)[ao]|deportaci[oó]n|(seguro social|cuenta|beneficios)[^.!?\n]{0,30}(suspendid|bloquead|cancelad)[ao]s?)\b",
      0.22,
      'Usan amenazas para asustarlo. / They use threats to scare you.',
      _caution),
  _s(
      SignalType.credentialRequest,
      r"\b(d[ií]game|env[ií]eme|m[aá]nd[ae]me|l[eé]ame|comparta|deme)\b[^.!?\n]{0,30}\b(c[oó]digo|clave|contrase[nñ]a|pin)\b",
      0.34,
      'Un código es la llave de su cuenta. / A code is the key to your '
          'account.',
      _caution),
  _s(
      SignalType.unusualPayment,
      r"\b(gan[oó]|ganaste|ha ganado|premio|loter[ií]a|retirar)\b[^\n]{0,80}\b(pagar?|pague|deposit[ae]r?)\b[^.!?\n]{0,30}\b(impuestos?|cargos?|tarifa|comisi[oó]n|cuota)\b",
      0.40,
      'Nunca se paga para recibir un premio. / You never pay to receive a '
          'prize.',
      _danger),
];

final RegExp _spanishWords = RegExp(
  r"\b(el|la|los|las|que|de|un|una|por|para|con|su|tu|mi|es|est[aá]|necesito|"
  r"hoy|no|le|se|usted|soy|hola|favor|dinero|cuenta|n[uú]mero|tuve|y)\b",
  caseSensitive: false,
  unicode: true,
);

/// True when a short message reads as Spanish.
bool looksSpanish(String text) {
  final words = RegExp(r"[\p{L}']+", unicode: true).allMatches(text).length;
  if (words < 4) return false;
  final hits = _spanishWords.allMatches(text).length;
  return hits >= 3 && hits / words >= 0.3;
}

/// The verdict in Spanish, shown next to the English one.
String spanishVerdict(RiskLevel level) => switch (level) {
      RiskLevel.danger => 'Esto parece una estafa. No mande dinero, no abra '
          'enlaces y no comparta códigos. Cuelgue y llame a la persona o al '
          'banco a un número que usted ya tenía.',
      RiskLevel.suspicious => 'Tenga cuidado. Antes de hacer nada, llame a la '
          'persona, al banco o a la compañía a un número que usted ya tenía.',
      RiskLevel.low => 'No encontramos señales claras de estafa. Eso no '
          'quiere decir que sea seguro. Si algo le parece raro, verifique '
          'primero.',
    };
