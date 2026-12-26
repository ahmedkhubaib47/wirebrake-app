/// The moves a scam has to make, whatever words it uses (v6).
///
/// The 5.0 rules were close to the examples they were written from, and new
/// wording got past them. These describe the move instead: a relative with a
/// new number who needs money, a fee before money is released, a check that
/// must be partly sent back. Each one only asks the user to check another
/// way, unless the move has no honest version.
library;

import 'models.dart';
import 'scam_scripts.dart';

const _danger = RiskLevel.danger;
const _caution = RiskLevel.suspicious;

ScriptPattern _m(SignalType t, String re, String why,
        [RiskLevel floor = _caution]) =>
    ScriptPattern(t, re, floor == _danger ? 0.40 : 0.28, why, floor: floor);

const _family =
    r"\b(mum|mom|mommy|mama|dad|daddy|papa|nan|nana|gran|granny|grandma|"
    r"grandpa|grandad|auntie|uncle)\b";
const _pay = r"(pay|send|transfer|lend|wire|cover|money|bill|rent|\$ ?\d)";
const _apps = r"(zelle|cash ?app|venmo|gift cards?|prepaid cards?|crypto|"
    r"bitcoin|usdt|wire)";

const _familyWhy =
    'A relative on a new number is one of the most copied messages. Call the '
    'number you already had for them.';
const _reverseWhy =
    'Sending money never cancels a payment. A real bank stops a charge '
    'itself.';
const _accountWhy =
    'A bank does not open an account for you to move your money into. That '
    'account belongs to them.';
const _releaseWhy =
    'They want money before you can get money. Real fees come out of what '
    'you are owed.';
const _recoverWhy =
    'People who find you and offer to get lost money back are usually a '
    'second scam.';
const _tradeWhy =
    'Tips from a mentor, group or app you met online are how fake trading '
    'sites bring people in.';
const _farWhy =
    'Someone stuck far away who needs a bill or fee paid is a common story in '
    'romance scams.';
const _checkWhy =
    'A check can bounce weeks later. The part you sent on is then your own '
    'money.';
const _workWhy = 'Paid tasks that later ask you to top up are a common scam.';
const _lawWhy =
    'Courts and police do not clear a warrant or fine with a payment by phone '
    'or link.';
const _idWhy =
    'These numbers open accounts in your name. The agency already has yours.';
const _lockWhy =
    'Real warnings do not give a phone number to call. Close it, or restart '
    'the device.';
const _changedWhy =
    'Changed payment details are a common trick. Call a number you already '
    'had before you pay.';
const _giftWhy =
    'Requests for gift cards that will be paid back later are almost always '
    'false.';
const _unseenWhy =
    'They want money for something you have not seen, from someone you cannot '
    'meet.';
const _prizeWhy = 'You never pay to receive a prize.';
const _cutWhy =
    'A utility gives written notice and more than one way to pay. Call the '
    'number on your bill.';
const _onlyWhy = 'They only accept a kind of payment that is hard to get back.';
const _lineWhy =
    'Keeping you on the phone stops you from checking with anyone else.';
const _strandedWhy =
    'A sudden problem and a request for money. Check by calling a number you '
    'already had.';

final List<ScriptPattern> scamMoves = [
  // ---- a relative with a new number
  _m(
      SignalType.impersonation,
      '$_family'
      r"[\s\S]{0,140}\b(dropped|broke|broken|lost|cracked|smashed|damaged|fell|stolen|drowned|died)\b[\s\S]{0,60}\b(number|phone|mobile|friend'?s)\b",
      _familyWhy),
  _m(
      SignalType.impersonation,
      '$_family'
      r"[\s\S]{0,140}\b(new|different|temporary|another|this is my|friend'?s) (number|phone)\b[\s\S]{0,180}\b"
      '$_pay',
      _familyWhy),
  _m(
      SignalType.impersonation,
      '$_family'
      r"[\s\S]{0,140}\b(text|message|whatsapp|reach|save|reply)\b[^.!?\n]{0,20}\b(me )?(on|to)? ?(this|my new) number\b",
      _familyWhy),
  _m(
      SignalType.emergency,
      r"\blost my (wallet|purse|passport|bag|card)\b[\s\S]{0,120}\b(send|lend|wire|transfer)\b",
      _strandedWhy),
  _m(
      SignalType.emergency,
      r"\b(lawyer|attorney|bondsman|officer)\b[^.!?\n]{0,30}\b(says?|said|needs?|wants?)\b[^.!?\n]{0,25}\d[\d,]{2,}",
      _strandedWhy),
  // ---- "send it to stop it"
  _m(
      SignalType.unusualPayment,
      r"\b(reverse|cancel|stop|undo|block|dispute)\b[^.!?\n]{0,40}\b(it|charge|transfer|transaction|payment)?\b[\s\S]{0,60}\b(send|transfer|zelle|move)\b[^.!?\n]{0,40}\b(yourself|your own|matching|the same amount)\b",
      _reverseWhy,
      _danger),
  _m(
      SignalType.unusualPayment,
      r"\b(opened|created|set up|prepared|assigned|made)\b[^.!?\n]{0,30}\b(new|secure|safe|protected|temporary|holding)\b[^.!?\n]{0,20}\b(account|wallet)\b[\s\S]{0,140}\b(move|transfer|send|put|deposit)\b",
      _accountWhy,
      _danger),
  _m(
      SignalType.credentialRequest,
      r"\b(need|read|tell|give|confirm|what (is|are|was|were))\b[^.!?\n]{0,30}\b(code|digits|numbers?|pin)\b[^.!?\n]{0,40}\b(sent|came|come|texted|received|arrived|popped up|appeared)\b",
      'A code sent to your phone is a key to your account.'),
  _m(
      SignalType.credentialRequest,
      r"\b(bank|banking)\b[^.!?\n]{0,15}\b(login|log[- ]in|username|password)\b",
      'Nobody needs your bank sign-in to pay you or help you.'),
  // ---- money before money
  _m(
      SignalType.unusualPayment,
      r"\b(release|unlock|unfreeze|withdraw(al|als)?|payout|winnings|settlement|compensation|commission|inheritance|lost funds|your funds)\b[\s\S]{0,110}\b(refundable|deposit|activation|processing|clearance|stamp duty|tax(es)?|fees?|charges?|costs?|insurance|\d+ ?%)\b[\s\S]{0,50}\b(needed|required|before|first|once|must|pay|paid|settled?|cover|of \$ ?\d)",
      _releaseWhy),
  _m(
      SignalType.unusualPayment,
      r"\b(once|after|when|as soon as|before)\b[^.!?\n]{0,40}\b(refundable|deposit|activation|processing|clearance|stamp duty|tax|filing|legal|fee|charge|cost|\d+ ?%)\b[^.!?\n]{0,30}\b(paid|settled|cleared|received|covered)\b",
      _releaseWhy),
  _m(
      SignalType.unusualPayment,
      r"\b(fee|charge|deposit|tax|cost|duty)\b[^.!?\n]{0,20}\b(is|are) (needed|required|due)\b[^.!?\n]{0,15}\b(before|so|and|to|for)\b[^.!?\n]{0,40}\b(release|refund|unlock|return|withdraw|send (it|them|your))",
      _releaseWhy),
  _m(
      SignalType.unusualPayment,
      r"\b(balance|account|level|wallet)\b[^.!?\n]{0,30}\b(negative|frozen|insufficient|on hold)\b[\s\S]{0,60}\b(top[- ]?up|add|deposit|recharge|fund)\b",
      _releaseWhy),
  // ---- recovery of lost money
  _m(
      SignalType.impersonation,
      r"\b(located|traced|recovered|tracked|found|return)\b[^.!?\n]{0,30}\b(your|the)\b[^.!?\n]{0,15}\b(lost|stolen|missing)? ?(funds|crypto|coins|bitcoin|assets)\b",
      _recoverWhy),
  _m(
      SignalType.impersonation,
      r"\b(help(ing)?|represent(ing)?|assist(ing)?|compensation|owed|list of)\b[^.!?\n]{0,30}\bvictims?\b",
      _recoverWhy),
  // ---- investment
  _m(
      SignalType.investmentLure,
      r"\b(mentor|analysts?|advis[eo]r|trader|coach|assistant|bot|group)\b[\s\S]{0,70}\b(good entry|entry (point|tonight|today)|signals?|(stock|coin|crypto) picks?|trades? for you|place the trades?|put in what)\b",
      _tradeWhy),
  _m(
      SignalType.investmentLure,
      r"\b(averaged|earned|gained|made|profit of|returns? of|up)\b[^.!?\n]{0,12}\b([2-9]\d|\d{3,4}) ?%",
      _tradeWhy),
  _m(
      SignalType.investmentLure,
      r"\b(trading|crypto|forex|investment) (app|platform|site|bot|group|account)\b[\s\S]{0,140}\b(show you|teach you|paid off|quit my|no pressure|changed my life|join)\b",
      _tradeWhy),
  _m(
      SignalType.investmentLure,
      r"\b(presale|pre-sale|airdrop|token (sale|launch)|whitelist(ed)?)\b[\s\S]{0,100}\b(price|fund(ed)?|wallets?|buy|doubles?|launch)\b",
      _tradeWhy),
  // ---- someone far away
  _m(
      SignalType.emergency,
      r"\b(customs|airport|hospital|immigration|embassy|hotel)\b[\s\S]{0,40}\b((will not|won'?t|not) (release|let|discharge)|(is|are) (holding|keeping|detaining)|until)\b[\s\S]{0,160}\b(cover|pay|send|lend|fee|bill|\$ ?\d)",
      _farWhy),
  _m(
      SignalType.emergency,
      r"\b(hate (to ask|asking)|only (one|person) (i have|i can (ask|trust))|no ?one else (to ask|i can ask)|embarrassed to ask)\b[\s\S]{0,140}(\$ ?\d|\b(money|pay|bill|fee|lend|send)\b)",
      _farWhy),
  _m(
      SignalType.emergency,
      r"\b(have(n'?t| not)|never)( yet| actually| even)? met\b[\s\S]{0,180}\b(help|send|money|ticket|papers|visa|\$ ?\d)",
      _farWhy),
  _m(
      SignalType.emergency,
      r"\b(flight|ticket|visa|trip)\b[^.!?\n]{0,30}\bto (see|meet|be with) you\b[\s\S]{0,180}\b(fee|cover|pay|money|send|\$ ?\d)",
      _farWhy),
  // ---- checks and "extra" money
  _m(
      SignalType.unusualPayment,
      r"\b(mail|send|issue|give|write)\b[^.!?\n]{0,12}\b(you )?a (cashier'?s )?(check|cheque)\b[\s\S]{0,140}\b(buy|purchase|vendor|supplier|the rest|difference|leftover)\b",
      _checkWhy,
      _danger),
  _m(
      SignalType.unusualPayment,
      r"\b(send|return|transfer|refund|wire)\b[^.!?\n]{0,20}\b(the )?(rest|difference|extra|remainder|leftover)\b[^.!?\n]{0,15}\bback\b",
      _checkWhy),
  _m(
      SignalType.unusualPayment,
      r"\b(refund\w*|credited|sent|deposited|paid|zero)\b[\s\S]{0,50}\b(by (mistake|accident|error)|too much|extra zero|accidentally|instead of)\b[\s\S]{0,160}\b(send|return|back|gift|difference|my job|fire me)\b",
      _checkWhy),
  // ---- jobs
  _m(
      SignalType.investmentLure,
      r"\b(ratings?|reviews?|likes?|follow|tasks?|sets?|orders?)\b[\s\S]{0,70}\b(get paid|paid (in|per|after|daily)|earn|usdt|commission|we pay)\b[\s\S]{0,60}\b(day|set|tasks?|usdt|top[- ]?up|more|daily|each)\b",
      _workWhy),
  // ---- government
  _m(
      SignalType.authority,
      r"\b(warrant|missed (jury|court)|jury duty|unpaid (ticket|toll|fine|citation))\b[\s\S]{0,130}\b(pay|post(ing)?|clear|settle|resolve)\b[\s\S]{0,60}\b(now|today|tonight|kiosk|bond|bail|link|avoid|phone|machine)\b",
      _lawWhy),
  _m(
      SignalType.credentialRequest,
      r"\b(confirm|provide|verify|need|give|submit|send|read)\b[^.!?\n]{0,40}\b((medicare|social security|tax id|passport)( card)? number|ssn)\b",
      _idWhy),
  _m(
      SignalType.credentialRequest,
      r"\bmedicare\b[^.!?\n]{0,30}\b(new|replac\w+|sending|plastic|chip)\b[^.!?\n]{0,30}\bcards?\b[\s\S]{0,80}\b(confirm|need|give|number|verify)\b",
      _idWhy),
  // ---- a locked computer, a surprise renewal
  _m(
      SignalType.remoteAccess,
      r"\b(computer|pc|laptop|device|windows|mac|phone)\b[^.!?\n]{0,50}\b(locked|infected|virus(es)?|blocked|hacked|errors?|at risk)\b[\s\S]{0,110}\b(call|support|connect|technician|press)\b",
      _lockWhy),
  _m(
      SignalType.impersonation,
      r"\b(renew\w*|subscription|membership|order|charged)\b[\s\S]{0,60}\$ ?\d{2,}[\s\S]{0,110}\b(call|phone|dial)\b[^\n]{0,20}\d{3}",
      'A bill for something you did not buy, with a number to call, is bait. '
          'Check your own card statement.'),
  // ---- changed details, and the boss
  _m(
      SignalType.unusualPayment,
      r"\b(bank|wire|wiring|payment|remittance) (details|info|information|instructions?|account)\b[^.!?\n]{0,25}\b(have |has )?(changed?|new|updated|different|attached)\b|\b(new|updated|changed|different) (bank|wire|wiring|payment) (details|info|information|instructions?|account)\b|\buse (the|this|our) new (bank )?account\b",
      _changedWhy),
  _m(
      SignalType.unusualPayment,
      r"\b(pick up|buy|get|grab|purchase)\b[^.!?\n]{0,30}\b(gift|apple|steam|itunes|google play|amazon|target|visa) (gift )?cards?\b[\s\S]{0,130}\b(reimburse|pay you back|client|urgent|meeting|codes?|scratch|difference|keep calling)\b",
      _giftWhy),
  _m(
      SignalType.isolation,
      r"\b(don'?t|do not|please do not) (call|phone|ring) me\b|\btext (me )?only\b|\b(handle|make|process)\b[^.!?\n]{0,25}\b(payment|transfer|wire)\b[^.!?\n]{0,20}\b(quietly|discreetly|privately)\b",
      _lineWhy),
  _m(
      SignalType.isolation,
      r"\b(stay|remain|keep|stays?)\b[^.!?\n]{0,12}\bon the (line|phone)\b",
      _lineWhy),
  // ---- something never seen
  _m(
      SignalType.unusualPayment,
      r"\b(out of (the country|town|state)|abroad|overseas|deployed|(cannot|can'?t) show)\b[\s\S]{0,140}\b(deposit|first month|rent|fee|send)\b[\s\S]{0,60}\b(keys?|hold it|mail|ship|reserve)\b",
      _unseenWhy),
  _m(
      SignalType.unusualPayment,
      r"\b(ship|shipped|shipping|airline|courier|crate|customs|parcel|package|shipment|delivery)\b[\s\S]{0,70}\b(refundable|insurance|clearance|deposit|fee|charge|customs balance)\b[\s\S]{0,40}\b(before|first|release|is due|needed|required|to (fly|bring|deliver))\b",
      _unseenWhy),
  _m(
      SignalType.unusualPayment,
      r"\b(parcel|package|shipment)\b[\s\S]{0,110}\b(pay|settle)\b[^.!?\n]{0,30}\b(redeliver\w*|delivery|customs|release|clearance|handling)\b",
      _unseenWhy),
  // ---- prizes
  _m(
      SignalType.unusualPayment,
      r"\b(won|winner|picked|selected|chosen|lottery|sweepstakes?|jackpot|prize)\b[\s\S]{0,140}\b(fee|tax(es)?|insurance|processing|up ?front|confidential|deposit)\b",
      _prizeWhy),
  // ---- the power is going off
  _m(
      SignalType.urgency,
      r"\b(shut ?off|disconnect\w*|cut off|turned off)\b[\s\S]{0,130}\b(pay|prepaid|zelle|gift)\b",
      _cutWhy),
  _m(
      SignalType.unusualPayment,
      r"\b(only|just) (take|takes|accept|accepts)\b[^.!?\n]{0,20}\b"
      '$_apps'
      r"\b|\b"
      '$_apps'
      r"\b[^.!?\n]{0,12}\b(is best|only|preferred)\b|\bpay\b[^.!?\n]{0,30}\bprepaid (card|debit)",
      _onlyWhy),
];
