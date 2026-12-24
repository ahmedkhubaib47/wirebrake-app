/// The slow scam (v3.1): signs spread over a long chat.
///
/// Romance and trading scams rarely contain one alarming message. A
/// stranger is friendly for weeks, moves the chat to another app, avoids
/// meeting, then talks about money. Each message looks harmless; the
/// combination does not. This looks for the combination and quotes where
/// each sign appears.
library;

import 'models.dart';

/// Signs in the order these scams usually unfold.
enum ChatSign {
  stranger('A stranger started it'),
  affection('Close or loving very quickly'),
  movedApp('Wanted to move to another app'),
  excuse('Reasons not to meet or video call'),
  investing('Talk of easy money or trading'),
  moneyAsk('Asked you for money'),
  secrecy('Asked you to keep it quiet'),
  payToWithdraw('Pay first to get money out');

  const ChatSign(this.label);

  /// Plain words for the screen.
  final String label;
}

class ChatSignHit {
  const ChatSignHit(this.sign, this.start, this.quote);

  final ChatSign sign;

  /// Position in the checked text.
  final int start;

  /// Exact words from the chat.
  final String quote;
}

class ChatPattern {
  const ChatPattern({required this.signs, required this.level});

  /// First appearance of each sign, in the order they appear in the chat.
  final List<ChatSignHit> signs;

  /// Minimum level this combination justifies. `low` means the chat
  /// check adds nothing, never that the chat is fine.
  final RiskLevel level;

  bool has(ChatSign sign) => signs.any((s) => s.sign == sign);
}

final Map<ChatSign, RegExp> _patterns = {
  ChatSign.stranger: _re(
    r"\b(wrong (number|person)|who is this|is this (\w+)\?|got your number|found your (profile|number)|saw your (profile|photo|picture)|add(ed)? you (by mistake|on)|nice to meet you|numero equivocado|n[uú]mero equivocado)\b",
  ),
  ChatSign.affection: _re(
    r"\b(my (love|dear|darling|queen|king|sweetheart)|i (love|adore) you|i miss you|soul ?mate|(meant|destined) to (meet|be)|marry (me|you)|our future|you are (so )?(special|beautiful|kind)|never felt (like )?this|mi amor|te amo|te extra[nñ]o)\b",
  ),
  ChatSign.movedApp: _re(
    r"\b(add|text|message|write|chat|talk|contact|move|switch|come|continue|find|escr[ií]beme|h[aá]blame)\b[^.!?\n]{0,30}\b(whats ?app|telegram|signal|wechat|line app|hangouts|google chat|zangi|viber)\b",
  ),
  ChatSign.excuse: _re(
    r"\b(camera|video|webcam|mic|microphone)\b[^.!?\n]{0,25}\b(broken|not working|doesn'?t work|bad|damaged)\b|\b(can'?t|cannot|not able to|not allowed to)\b[^.!?\n]{0,25}\b(video( call)?|meet|call|face ?time)\b|\b(oil rig|offshore|deployed|deployment|peacekeeping|on a (ship|vessel|mission)|working overseas|working abroad)\b",
  ),
  ChatSign.investing: _re(
    r"\b(trading|crypto(currency)?|bitcoin|btc|usdt|forex|gold trad\w*|(investment|trading) (platform|app|account|plan)|short[- ]term (trade|contract|node)|(daily|weekly|guaranteed) (profit|return)s?|make (some )?(extra )?money (together|online)|teach you (how )?to (trade|invest|earn)|inversi[oó]n|criptomonedas?)\b",
  ),
  ChatSign.moneyAsk: _re(
    r"\b(send|lend|loan|borrow|wire|transfer|zelle|pay|deposit|invest|give)\b[^.!?\n]{0,35}(\$ ?\d|\b\d[\d,.]* ?(dollars|usd|usdt|bucks)\b)|\b(send|lend|loan|give|need)\b[^.!?\n]{0,15}\b(me|us)\b[^.!?\n]{0,20}\b(money|some cash|gift cards?|the funds)\b|\bneed (some )?(money|cash|help paying)\b|\b(gift|steam|itunes|apple) cards?\b|\b(necesito|m[aá]ndame|env[ií]ame|pr[eé]stame)\b[^.!?\n]{0,20}\b(dinero|plata|d[oó]lares)\b",
  ),
  ChatSign.secrecy: _re(
    r"\b(don'?t|do not|never) (tell|mention|show|share)\b[^.!?\n]{0,30}\b(anyone|anybody|family|bank|friends?|son|daughter|husband|wife|kids|children|them|this)\b|\b(our (little )?secret|between us|keep (this|it) (secret|private|quiet|between))\b|\bno (se )?l[eo]s? digas?\b",
  ),
  ChatSign.payToWithdraw: _re(
    r"\b(tax|fee|deposit|verification|margin|unlock|unfreeze)\b[^.!?\n]{0,60}\b(withdraw\w*|cash ?out|release|payout)\b|\b(withdraw\w*|cash ?out|payout)\b[^.!?\n]{0,60}\b(tax|fee|deposit|verification|margin|unlock|unfreeze)\b",
  ),
};

RegExp _re(String source) =>
    RegExp(source, caseSensitive: false, unicode: true);

/// Reads a whole chat. [text] is one string, in order, oldest first.
ChatPattern readChat(String text) {
  final signs = <ChatSignHit>[];
  _patterns.forEach((sign, pattern) {
    final match = pattern.firstMatch(text);
    if (match == null) return;
    signs.add(ChatSignHit(sign, match.start, match.group(0)!));
  });
  signs.sort((a, b) => a.start.compareTo(b.start));

  bool has(ChatSign s) => signs.any((h) => h.sign == s);
  final closeness = [
    ChatSign.stranger,
    ChatSign.affection,
    ChatSign.movedApp,
    ChatSign.excuse,
  ].where(has).length;
  final money = has(ChatSign.investing) || has(ChatSign.moneyAsk);

  final RiskLevel level;
  if (has(ChatSign.payToWithdraw) &&
          (has(ChatSign.investing) || closeness > 0) ||
      money && closeness >= 3 ||
      money && closeness >= 2 && has(ChatSign.secrecy)) {
    level = RiskLevel.danger;
  } else if (money && closeness >= 2 ||
      money && closeness >= 1 && has(ChatSign.secrecy) ||
      has(ChatSign.investing) && has(ChatSign.stranger)) {
    level = RiskLevel.suspicious;
  } else {
    level = RiskLevel.low;
  }
  return ChatPattern(signs: signs, level: level);
}

/// [result] raised to at least the level the chat pattern justifies.
/// Never lowers anything.
AnalysisResult raiseForChat(AnalysisResult result, ChatPattern pattern) {
  if (pattern.level.index <= result.level.index && !result.cantTell) {
    return result;
  }
  if (pattern.level == RiskLevel.low) return result;
  final level = pattern.level.index > result.level.index
      ? pattern.level
      : result.level;
  final danger = level == RiskLevel.danger;
  final least = danger ? 0.65 : 0.35;
  return AnalysisResult(
    score: result.score < least ? least : result.score,
    rawScore: result.rawScore,
    level: level,
    hits: result.hits,
    typologies: result.typologies,
    extraction: result.extraction,
    headline: danger
        ? 'This chat follows a known scam pattern'
        : 'Be careful: this chat has scam signs',
    nextStep: 'Do not send money, and pause if you already have. '
        'Show this chat to someone who does not know this person. '
        'Ask for a live video call. Someone who always has a reason to '
        'say no may not be who they say.',
  );
}
