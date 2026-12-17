import 'models.dart';
import 'normalize.dart';

/// Layer 2: scam typology matchers.
///
/// Each typology is a set of weighted cues drawn from published FTC/IC3
/// scam patterns. Confidence is a noisy-or combination of the cues that
/// fired, so one strong cue can suggest a typology but several agreeing
/// cues are needed for high confidence. Matches below
/// [typologyThreshold] are not reported.
class _Cue {
  _Cue(String source, this.weight)
      : regex = RegExp(source, caseSensitive: false);

  final RegExp regex;
  final double weight;
}

class _Typology {
  const _Typology(this.id, this.name, this.cues);

  final String id;
  final String name;
  final List<_Cue> cues;
}

/// Minimum confidence for a typology to be reported.
const double typologyThreshold = 0.30;

_Cue _c(String source, double weight) => _Cue(source, weight);

final List<_Typology> _typologies = [
  _Typology('grandparent_distress', 'Grandparent / family emergency scam', [
    _c(
      r"\b(grandma|grandpa|grandmother|grandfather|nana|papa|mom|mum|dad)\b[^.!?\n]{0,60}\b(new (number|phone)|lost my phone|it'?s me|this is (your|me))\b",
      0.45,
    ),
    _c(
      r"\b(grandson|granddaughter|son|daughter)\b[^.!?\n]{0,60}\b(arrested|in jail|in (the )?hospital|accident|detained|in trouble|bail)\b",
      0.45,
    ),
    _c(
      r"\b(bail(?:\s+(?:money|payment))?|post bail|lawyer (will|is going to) call|public defender)\b",
      0.35,
    ),
    _c(r"\b(don'?t|do not) tell (mom|dad|mother|father|your parents)\b", 0.30),
    _c(
      r"\b(unknown|unfamiliar) number\b[^.!?\n]{0,80}\b(daughter|son|grandson|granddaughter|hospital)\b",
      0.35,
    ),
    _c(r"\b(safe word|family code word)\b", 0.10),
  ]),
  _Typology('bank_impersonation', 'Bank impersonation scam', [
    _c(
      r"\b(fraud (department|team|prevention)|security (department|team) (at|from)|bank'?s fraud|from (your|the) bank)\b",
      0.40,
    ),
    _c(
      r"\b(suspicious (transaction|charge|activity)|unauthorized (transaction|charge|transfer)|someone (is|has) (using|accessed) your account)\b",
      0.35,
    ),
    _c(
      r"\b(move|transfer) (your |the )?(money|funds|savings) to (a |an )?(safe|secure|new|protected) account\b",
      0.55,
    ),
    _c(
      r"\b(branch staff|staff at (my|your|the) (local )?branch|employees? (are|is) (being )?(watched|investigated|stealing)|insider (at|in) (the|your) bank)\b",
      0.45,
    ),
    _c(
      r"\b(withdraw (the )?cash\b[^.!?\n]{0,60}\b(courier|hand|evidence|checked)|hand (the )?cash to (a|the|our) courier|courier (they|we) (will send|send))\b",
      0.50,
    ),
    _c(
      r"\b(account (has been |was )?(locked|frozen|suspended|compromised)|verify your account (now|immediately|to (unlock|restore)))\b",
      0.30,
    ),
    _c(
      r"\b(investigator\b[^.!?\n]{0,60}\b(bank|branch|account)|case (number|reference)\b[^.!?\n]{0,40}\b(bank|account|fraud))\b",
      0.30,
    ),
  ]),
  _Typology(
    'government_impersonation',
    'Government impersonation scam (IRS / SSA / Medicare)',
    [
      _c(
        r"\b(irs|internal revenue service|social security administration|ssa|medicare|medicaid|treasury department|department of treasury)\b",
        0.40,
      ),
      _c(
        r"\b(social security (number|benefits?) (has been |is )?(suspended|compromised|flagged|frozen)|benefits? (will be |are )?(suspended|stopped|terminated))\b",
        0.45,
      ),
      _c(
        r"\b(taxes? (you )?owe|back taxes|tax (debt|fraud|evasion|penalty)|arrest warrant|warrant for your arrest)\b",
        0.40,
      ),
      _c(
        r"\b(driving (licence|license) has expired|license (has )?expired|licence (has )?expired|penalty is due|customs (fee|charge|duty)|sheriff'?s office)\b",
        0.35,
      ),
      _c(
        r"\b(medicare (card|number|coverage) (will|is)|new medicare card|verify your medicare)\b",
        0.40,
      ),
      _c(
        r"\b(pay (the )?(penalty|fine|tax(es)?) (now|today|immediately|by (gift card|wire|bitcoin)))\b",
        0.40,
      ),
      _c(
        r"\b(government grant|selected for a grant|grant money\b[^.!?\n]{0,50}\b(released|processing|fee)|processing (fee|cost) before the grant)\b",
        0.45,
      ),
    ],
  ),
  _Typology('tech_support', 'Tech support scam', [
    _c(
      r"\b(microsoft|apple|geek squad|norton|mcafee) (support|security|technician|team|refund|subscription|renewal)\b",
      0.40,
    ),
    _c(
      r"\b(computer (is |has been )?(infected|compromised|hacked|locked)|virus (detected|found|on your)|malware|hackers? (are|is) (in|on) your (computer|network|account))\b",
      0.40,
    ),
    _c(
      r"\b(anydesk|teamviewer|quicksupport|remote (access|desktop)|connect(ed)? to (your|my) computer|share your screen)\b",
      0.45,
    ),
    _c(
      r"\b(pop[- ]?up (said|warning|told|appeared)|warning (on|popped up on) (my|your) (computer|screen)|searched online for a support number|support number (i|we) found online)\b",
      0.35,
    ),
    _c(
      r"\b(printer support|support (contract|plan|subscription) (for|renewal)|refund (for|from) (the )?(support|subscription|antivirus))\b",
      0.30,
    ),
    _c(
      r"\b(call (this|the) (number|support) (immediately|now)|do not (turn off|restart|shut down) your computer)\b",
      0.30,
    ),
  ]),
  _Typology('toll_fee', 'Toll / unpaid fee scam', [
    _c(
      r"\b(unpaid toll|toll (fee|charge|balance|violation|road)|outstanding toll|toll(s)? (due|owed|payment))\b",
      0.50,
    ),
    _c(
      r"\b(e-?zpass|sunpass|fastrak|i-?pass|peach pass|txtag|good to go pass)\b",
      0.40,
    ),
    _c(
      r"\b(license plate\b[^.!?\n]{0,50}\b(toll|fee|pay|balance)|pay (your |the )?(toll|fee) (now|today|online|at|via))\b",
      0.35,
    ),
    _c(
      r"\b(final notice\b[^.!?\n]{0,50}\b(toll|fee)|avoid (a )?(late fee|penalty)\b[^.!?\n]{0,40}\b(toll|pay))\b",
      0.30,
    ),
  ]),
  _Typology('delivery', 'Delivery / package scam', [
    _c(
      r"\b(package|parcel|delivery|shipment) (could not|can'?t|cannot|was unable to) be delivered|delivery (failed|attempt failed|on hold|held)|redelivery\b",
      0.45,
    ),
    _c(
      r"\b(usps|fedex|ups|dhl|postal service)\b[^.!?\n]{0,60}\b(package|delivery|address|fee|held|confirm|tracking)\b",
      0.35,
    ),
    _c(
      r"\b(confirm (your )?(delivery |shipping )?address\b[^.!?\n]{0,40}\b(fee|pay|link|click)|address (confirmation|verification) fee|small (fee|charge) to (release|redeliver|deliver))\b",
      0.40,
    ),
    _c(
      r"\b(package (is )?(held|waiting|at (the|our) (warehouse|facility))|tracking number\b[^.!?\n]{0,40}\b(pay|fee|confirm|click))\b",
      0.30,
    ),
  ]),
  _Typology('investment_crypto', 'Investment / crypto scam', [
    _c(
      r"\b(guaranteed (returns?|profits?|income)|returns? of (about )?\d+\s*(percent|%) (a|per) (month|week)|double your money|risk[- ]free (investment|returns?|profits?))\b",
      0.50,
    ),
    _c(
      r"\b(crypto(currency)?|bitcoin|ethereum|token (presale|launch|sale)|presale|new token|wallet address|send (it |money )?to (a |the |that )?wallet)\b",
      0.35,
    ),
    _c(
      r"\b(trading (platform|group|signals?)|investment (opportunity|group|adviser|advisor)|adviser i found (through|on) social media|advisor (from|on) (social media|instagram|telegram|whatsapp))\b",
      0.40,
    ),
    _c(
      r"\b(screenshots? of (client )?profits?|early buyers making|large gains|client profits|profits? (every|each) (day|week|month))\b",
      0.35,
    ),
    _c(
      r"\b(initial deposit\b[^.!?\n]{0,50}\b(invest|trading|account|platform)|deposit (to|into) (the |your )?(trading|investment) (account|platform))\b",
      0.35,
    ),
  ]),
  _Typology('romance', 'Romance scam', [
    _c(
      r"\b(online (partner|boyfriend|girlfriend|dating)|dating (app|site)|met (him|her|them) online|never met (in person|face to face))\b",
      0.40,
    ),
    _c(
      r"\b(partner|boyfriend|girlfriend|fianc[eé])\b[^.!?\n]{0,70}\b(overseas|deployed|military|oil rig|stuck|stranded|account (is )?(restricted|frozen|locked))\b",
      0.45,
    ),
    _c(
      r"\b(couples help each other|if you (really )?love me|my (darling|dear|love)\b[^.!?\n]{0,50}\b(send|money|help|pay|gift))\b",
      0.35,
    ),
    _c(
      r"\b(gift (box|package) (held|stuck) (at|in) customs|customs (fee|charge) for (the|my) (gift|package)|plane ticket (to|so (he|she|they) can) (visit|come|fly))\b",
      0.40,
    ),
    _c(
      r"\b(pass it on to (their|his|her) (business )?contact|send (it|money) (in)?to my account first)\b",
      0.35,
    ),
  ]),
  _Typology('employment_task', 'Employment / task scam', [
    _c(
      r"\b(mystery shopper|secret shopper|task (job|platform|app)|earn (commission|money) (by|for) (liking|rating|completing)|like (videos|posts) (to earn|for money)|product (rating|review) job)\b",
      0.50,
    ),
    _c(
      r"\b(recruited online|job offer\b[^.!?\n]{0,60}\b(check|deposit|equipment|whatsapp|telegram|text)|work from home\b[^.!?\n]{0,50}\b(check|deposit|send|equipment))\b",
      0.40,
    ),
    _c(
      r"\b(check (to|for) (fund|buy) (my|your) (first assignment|equipment)|deposit (the|this) check\b[^.!?\n]{0,60}\b(send|forward|spend|assignment)|equipment check|payroll check\b[^.!?\n]{0,40}\b(send|forward|deposit))\b",
      0.50,
    ),
    _c(
      r"\b(first assignment|assignment came by email|evaluate a payment service|reshipping|package (handler|forwarding) job)\b",
      0.40,
    ),
    _c(
      r"\b(commission (per|for each) task|daily tasks? (to earn|for)|vip tasks?)\b",
      0.40,
    ),
  ]),
  _Typology('recovery_scam', 'Recovery scam', [
    _c(
      r"\b(recover (your |the )?(lost |stolen )?(money|funds|crypto|bitcoin|investment)|recovery (agent|service|company|lawyer|firm)|get your money back|money back (guaranteed|service))\b",
      0.50,
    ),
    _c(
      r"\b(we (have |already )?(recovered|found|located) your (money|funds|crypto)|your (lost )?(funds|money|crypto) (have been|were) recovered)\b",
      0.55,
    ),
    _c(
      r"\b(upfront fee\b[^.!?\n]{0,50}\b(recover|release|refund)|pay (a |the )?(fee|tax) (to|before) (release|recover|get) (your|the) (money|funds|refund))\b",
      0.45,
    ),
    _c(
      r"\b(scam (victim|loss) (recovery|refund)|refund of (your )?(scam|fraud) (losses|money)|chargeback (service|company|agent))\b",
      0.45,
    ),
  ]),
];

/// Returns typologies matching [text] at or above [typologyThreshold],
/// strongest first.
///
/// Cues run on the normalized and leet copies of the text (see
/// normalize.dart), so an obfuscated cue (`g1ft card`, `bаnk fraud
/// department` with a Cyrillic а) still counts toward its typology. A
/// cue fires at most once however many copies it matches in.
List<TypologyMatch> matchTypologies(String text) {
  final normalized = normalizeText(text);
  final copies = [normalized.text, normalized.leetText];
  final matches = <TypologyMatch>[];
  for (final typology in _typologies) {
    var miss = 1.0; // noisy-or accumulator: product of (1 - weight)
    for (final cue in typology.cues) {
      if (copies.any(cue.regex.hasMatch)) miss *= (1.0 - cue.weight);
    }
    final confidence = (1.0 - miss).clamp(0.0, 0.97);
    if (confidence >= typologyThreshold) {
      matches.add(
        TypologyMatch(
          id: typology.id,
          name: typology.name,
          confidence: confidence,
        ),
      );
    }
  }
  matches.sort((a, b) => b.confidence.compareTo(a.confidence));
  return matches;
}
