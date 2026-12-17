/// De-obfuscation layer: turns look-alike / spaced-out / leetspeak text
/// into a plain copy the fixed rule patterns can match, while keeping an
/// index map back to the original text so evidence is always quoted
/// verbatim from what the user actually received.
///
/// Scammers mangle keywords to slip past filters: `g1ft cards`,
/// `g i f t cards`, a Cyrillic `а` in `bаnk`, zero-width characters
/// inside words, full-width letters, and so on. [normalizeText] produces
/// two matchable copies:
///
/// * [NormalizedText.text] — lowercased, zero-width characters removed,
///   full-width forms folded to ASCII, Cyrillic/Greek (and a few other)
///   homoglyphs folded to the Latin letters they imitate, and runs of
///   single spaced letters joined (`g i f t` -> `gift`).
/// * [NormalizedText.leetText] — the same copy with common leet
///   substitutions folded (`0->o`, `1->i`, `3->e`, `4->a`, `5->s`,
///   `$->s`), so `g1ft c4rd` and `$end money` also match.
///
/// The leet copy is a *second* copy, never a replacement: it destroys
/// digits (`$5,000` -> `$s,ooo`), so amount and URL patterns must keep
/// running on the plain normalized copy (and, for URLs, on the original
/// text). Rule layers run on both copies and merge the hits.
///
/// Every normalized character maps back to the original offset it came
/// from ([NormalizedText.indexMap]), so a match span in either copy can
/// be turned into the exact original span with
/// [NormalizedText.mapSpan] / [NormalizedText.mapLeetSpan]. That keeps
/// the engine's evidence invariant — `evidence ==
/// original.substring(start, end)` — true even when the quoted evidence
/// contains zero-width characters or spaced-out letters.
library;

/// The result of [normalizeText]: matchable copies of a string plus the
/// maps needed to quote matches from the original.
class NormalizedText {
  NormalizedText({
    required this.original,
    required this.text,
    required List<int> indexMap,
    required this.leetText,
    required List<int> leetIndexMap,
  })  : indexMap = List.unmodifiable(indexMap),
        leetIndexMap = List.unmodifiable(leetIndexMap);

  /// The text exactly as supplied.
  final String original;

  /// Lowercased, de-obfuscated copy (see library docs).
  final String text;

  /// `indexMap[i]` is the offset in [original] of the character that
  /// produced `text[i]`. Length always equals `text.length`. Offsets are
  /// Dart string (UTF-16 code unit) offsets, matching `RegExp` match
  /// offsets and [String.substring].
  final List<int> indexMap;

  /// [text] with leet substitutions folded (`0->o`, `1->i`, `3->e`,
  /// `4->a`, `5->s`, `$->s`). Same length as [text].
  final String leetText;

  /// Index map for [leetText]. Leet folding is one-for-one, so this
  /// currently equals [indexMap]; it is exposed separately so callers do
  /// not have to rely on that.
  final List<int> leetIndexMap;

  /// Maps a `[start, end)` span in [text] to the `[start, end)` span in
  /// [original] it came from. The original end is the offset just after
  /// the last mapped character, so removed characters *inside* the span
  /// (zero-width marks, the spaces in `g i f t`) are included in the
  /// quoted evidence, while removed characters after it are not.
  ({int start, int end}) mapSpan(int start, int end) =>
      _mapSpan(indexMap, start, end);

  /// Like [mapSpan], for a span in [leetText].
  ({int start, int end}) mapLeetSpan(int start, int end) =>
      _mapSpan(leetIndexMap, start, end);

  /// The original substring a `[start, end)` span in [text] came from.
  String originalSubstring(int start, int end) {
    final span = mapSpan(start, end);
    return original.substring(span.start, span.end);
  }

  ({int start, int end}) _mapSpan(List<int> map, int start, int end) {
    if (start < 0 || end < start || end > map.length) {
      throw RangeError(
        'span [$start, $end) is outside the normalized text '
        '(length ${map.length})',
      );
    }
    if (start == end) {
      final at = start < map.length ? map[start] : original.length;
      return (start: at, end: at);
    }
    return (start: map[start], end: map[end - 1] + 1);
  }

  @override
  String toString() => 'NormalizedText("$text", leet: "$leetText")';
}

/// Characters that render invisibly and are used to break up keywords:
/// zero-width space / non-joiner / joiner, byte-order mark, word joiner,
/// and the soft hyphen.
const _invisible = {0x200B, 0x200C, 0x200D, 0xFEFF, 0x2060, 0x00AD};

/// Space-like characters folded to a plain space (ideographic space is
/// also covered by the full-width fold, but is listed here for clarity).
const _spaces = {
  0x00A0, // no-break space
  0x1680, // ogham space mark
  0x2000, 0x2001, 0x2002, 0x2003, 0x2004, 0x2005, 0x2006, 0x2007,
  0x2008, 0x2009, 0x200A, // en/em/thin/hair spaces
  0x202F, // narrow no-break space
  0x205F, // medium mathematical space
  0x3000, // ideographic space
};

/// Homoglyphs folded to the Latin letter they imitate. Keys are UTF-16
/// code units; values are single lowercase Latin letters. Both cases are
/// listed because folding happens alongside lowercasing.
const _lookAlikes = <int, String>{
  // Cyrillic lowercase: а е о р с у х ѕ і ј һ к м н т в г п є ё ї ґ
  0x0430: 'a', 0x0435: 'e', 0x043E: 'o', 0x0440: 'p', 0x0441: 'c',
  0x0443: 'y', 0x0445: 'x', 0x0455: 's', 0x0456: 'i', 0x0458: 'j',
  0x04BB: 'h', 0x043A: 'k', 0x043C: 'm', 0x043D: 'h', 0x0442: 't',
  0x0432: 'b', 0x0433: 'r', 0x043F: 'n', 0x0454: 'e', 0x0451: 'e',
  0x0457: 'i', 0x0491: 'r',
  // Cyrillic uppercase: А В Е К М Н О Р С Т Х Ѕ І Ј Һ Є Ё Ї Ґ
  0x0410: 'a', 0x0412: 'b', 0x0415: 'e', 0x041A: 'k', 0x041C: 'm',
  0x041D: 'h', 0x041E: 'o', 0x0420: 'p', 0x0421: 'c', 0x0422: 't',
  0x0425: 'x', 0x0405: 's', 0x0406: 'i', 0x0408: 'j', 0x04BA: 'h',
  0x0404: 'e', 0x0401: 'e', 0x0407: 'i', 0x0490: 'r',
  // Greek lowercase: α β ε η ι κ μ ν ο π ρ σ ς τ υ χ ω
  0x03B1: 'a', 0x03B2: 'b', 0x03B5: 'e', 0x03B7: 'n', 0x03B9: 'i',
  0x03BA: 'k', 0x03BC: 'u', 0x03BD: 'v', 0x03BF: 'o', 0x03C0: 'n',
  0x03C1: 'p', 0x03C3: 'o', 0x03C2: 'c', 0x03C4: 't', 0x03C5: 'u',
  0x03C7: 'x', 0x03C9: 'w',
  // Greek uppercase: Α Β Ε Η Ι Κ Μ Ν Ο Ρ Τ Χ Ζ
  0x0391: 'a', 0x0392: 'b', 0x0395: 'e', 0x0397: 'h', 0x0399: 'i',
  0x039A: 'k', 0x039C: 'm', 0x039D: 'n', 0x039F: 'o', 0x03A1: 'p',
  0x03A4: 't', 0x03A7: 'x', 0x0396: 'z',
  // Armenian look-alikes: օ ս ե ա
  0x0585: 'o', 0x057D: 'u', 0x0565: 'e', 0x0561: 'a',
  // Latin Extended / symbols that imitate plain letters.
  0x0251: 'a', // ɑ latin alpha
  0x0131: 'i', // ı dotless i
  0x017F: 's', // ſ long s
  0x2113: 'l', // ℓ script small l
  0x2018: "'", 0x2019: "'", // curly single quotes -> apostrophe
  0x201C: '"', 0x201D: '"', // curly double quotes
  0x02BC: "'", // modifier letter apostrophe
};

/// Leet substitutions folded in [NormalizedText.leetText] only.
const _leet = <String, String>{
  '0': 'o',
  '1': 'i',
  '3': 'e',
  '4': 'a',
  '5': 's',
  '\$': 's',
};

/// Normalizes [original] for pattern matching. See the library docs for
/// the exact folds, applied in this order per character: lowercase,
/// invisible-character removal, full-width to ASCII, homoglyph folding;
/// then runs of single spaced letters are joined.
NormalizedText normalizeText(String original) {
  final chars = <String>[];
  final map = <int>[];

  for (var i = 0; i < original.length; i++) {
    var unit = original.codeUnitAt(i);
    if (_invisible.contains(unit)) continue;
    if (_spaces.contains(unit)) {
      chars.add(' ');
      map.add(i);
      continue;
    }
    // Full-width ASCII (！..～) folds to plain ASCII; U+3000 is handled
    // as a space above.
    if (unit >= 0xFF01 && unit <= 0xFF5E) unit -= 0xFEE0;

    final lookAlike = _lookAlikes[unit];
    if (lookAlike != null) {
      chars.add(lookAlike);
      map.add(i);
      continue;
    }
    // Lowercase. This is almost always one code unit, but a few
    // characters expand (e.g. İ -> i + combining dot); every produced
    // unit maps back to the same original offset.
    final lowered = String.fromCharCode(unit).toLowerCase();
    for (var j = 0; j < lowered.length; j++) {
      chars.add(lowered[j]);
      map.add(i);
    }
  }

  final joined = _joinSpacedLetters(chars, map);
  final text = joined.chars.join();
  final leetText = joined.chars.map((c) => _leet[c] ?? c).join();

  return NormalizedText(
    original: original,
    text: text,
    indexMap: joined.map,
    leetText: leetText,
    leetIndexMap: joined.map,
  );
}

bool _isLetter(String c) {
  final u = c.codeUnitAt(0);
  return u >= 0x61 && u <= 0x7A; // a-z (text is already lowercased)
}

/// A character that can appear as one token of a spaced-out word. Leet
/// characters are allowed so `g 1 f t` joins to `g1ft` and then folds to
/// `gift` in the leet copy; a run still needs at least two real letters,
/// so spaced digit sequences (`1 2 3`) are left alone.
bool _isSpacedToken(String c) =>
    _isLetter(c) ||
    (c.codeUnitAt(0) >= 0x30 && c.codeUnitAt(0) <= 0x39) ||
    c == '\$';

/// Words a spaced-out run can be segmented into. A run has no word
/// boundaries (`s e n d a w i r e` is one run of single letters), so
/// joining blindly would produce `sendawire` and match nothing.
/// Segmenting against common words — payment/scam vocabulary plus the
/// small words that glue phrases together — recovers `send a wire`,
/// `gift cards`, and `dont tell`, while a single known word (`arrest`)
/// still joins as one. Runs that do not segment join whole.
const _spacedWords = {
  // Small glue words.
  'a', 'i', 'am', 'an', 'at', 'by', 'do', 'go', 'id', 'in', 'is', 'it',
  'me', 'my', 'no', 'of', 'on', 'or', 'qr', 'to', 'up', 'us', 'we',
  'and', 'the', 'for', 'with', 'from', 'this', 'that', 'your', 'you',
  'they', 'them', 'their', 'she', 'her', 'his', 'our', 'via', 'into',
  'over', 'before', 'after', 'only', 'just', 'please', 'thanks', 'thank',
  'hello', 'hi', 'hey', 'yes', 'not', 'never', 'dont', 'cant', 'wont',
  'will', 'would', 'can', 'could', 'should', 'must', 'now', 'right',
  'away', 'soon', 'today', 'tonight', 'someone', 'anyone', 'anybody',
  'everyone', 'nobody', 'something', 'nothing',
  // Payment and scam vocabulary.
  'send', 'pay', 'paid', 'buy', 'get', 'move', 'transfer', 'wire',
  'money', 'cash', 'funds', 'savings', 'balance', 'payment', 'invoice',
  'bill', 'amount', 'dollar', 'dollars', 'grand', 'thousand', 'million',
  'hundred', 'gift', 'card', 'cards', 'certificate', 'prepaid', 'debit',
  'credit', 'bank', 'branch', 'staff', 'employee', 'insider', 'wallet',
  'address', 'crypto', 'bitcoin', 'ethereum', 'token', 'trading',
  'investment', 'profit', 'profits', 'guaranteed', 'returns', 'double',
  'zelle', 'venmo', 'paypal', 'apple', 'steam', 'google', 'play',
  'target', 'walmart', 'amazon', 'visa', 'courier', 'check', 'deposit',
  'withdraw', 'hand', 'leave', 'mail', 'overnight', 'envelope',
  'package', 'delivery', 'refund', 'claim', 'prize', 'winner',
  'selected', 'grant', 'loan', 'tax', 'taxes', 'benefits', 'suspended',
  'locked', 'frozen', 'compromised', 'suspicious', 'activity',
  'transaction', 'unauthorized', 'fraud', 'department', 'security',
  'support', 'technician', 'computer', 'infected', 'virus', 'malware',
  'hacker', 'screen', 'remote', 'access', 'control', 'connect',
  'download', 'software', 'install', 'anydesk', 'teamviewer', 'update',
  'confirm', 'verify', 'identity', 'details', 'number', 'phone',
  'changed', 'lost', 'broken', 'new', 'unknown', 'unfamiliar',
  'stranger', 'family', 'mother', 'father', 'brother', 'sister',
  'husband', 'wife', 'children', 'kids', 'mom', 'dad', 'son',
  'daughter', 'grandma', 'grandpa', 'safe', 'secure', 'protected',
  'processing', 'release', 'fee', 'fine', 'penalty', 'legal', 'action',
  'court', 'police', 'sheriff', 'officer', 'badge', 'case',
  'investigation', 'secret', 'confidential', 'between', 'account',
  'arrest', 'warrant', 'jail', 'prison', 'bail', 'lawyer', 'emergency',
  'hospital', 'accident', 'stranded', 'help', 'need', 'needs', 'want',
  'wants', 'asked', 'told', 'saying', 'said', 'says', 'tell', 'keep',
  'call', 'click', 'open', 'follow', 'enter', 'read', 'give', 'share',
  'link', 'login', 'password', 'code', 'pin', 'otp', 'urgent',
  'urgently', 'immediately', 'quickly', 'hurry', 'expires', 'deadline',
  'final', 'notice', 'warning', 'last', 'chance', 'act', 'irs', 'fbi',
  'social', 'medicare', 'microsoft', 'norton', 'mcafee', 'chase',
  'romance', 'partner', 'dating', 'online', 'overseas', 'deployed',
  'military', 'customs', 'plane', 'ticket', 'job', 'task', 'commission',
  'equipment', 'payroll', 'assignment', 'mystery', 'shopper',
  'recovery', 'recover', 'stolen', 'chargeback', 'toll', 'unpaid',
  'license', 'plate', 'vehicle', 'registration', 'renewal',
  'subscription', 'antivirus', 'agent', 'alert', 'avoid', 'authority',
};

/// Segments [folded] (a spaced run, leet-folded for lookup) into known
/// words, preferring the fewest words and then the longest first word.
/// Returns the word lengths, or null when no full segmentation exists.
List<int>? _segmentSpaced(String folded) {
  final n = folded.length;
  // best[i] = (word count, first word length) for the suffix from i.
  final best = List<({int words, int first})?>.filled(n + 1, null);
  best[n] = (words: 0, first: 0);
  for (var i = n - 1; i >= 0; i--) {
    ({int words, int first})? chosen;
    for (var len = 1; len <= 14 && i + len <= n; len++) {
      if (best[i + len] == null) continue;
      if (!_spacedWords.contains(folded.substring(i, i + len))) continue;
      final candidate = (words: best[i + len]!.words + 1, first: len);
      if (chosen == null ||
          candidate.words < chosen.words ||
          (candidate.words == chosen.words && len > chosen.first)) {
        chosen = candidate;
      }
    }
    best[i] = chosen;
  }
  if (best[0] == null) return null;
  final lengths = <int>[];
  var i = 0;
  while (i < n) {
    final len = best[i]!.first;
    lengths.add(len);
    i += len;
  }
  return lengths;
}

/// Joins runs of at least three single characters separated by single
/// spaces: `buy g i f t cards` -> `buy gift cards`. The spaces are
/// dropped from the copy but the index map keeps pointing at the
/// original letters, so a match on `gift` quotes `g i f t` verbatim.
/// A run spanning several words (`g i f t c a r d s`, `s e n d a
/// w i r e`) is segmented back into words where possible; see
/// [_spacedWords].
///
/// Only single-space separation is joined (not dots or tabs), and a run
/// must be whole tokens: `g i f t cards` joins the four single letters
/// and stops before the multi-letter word.
({List<String> chars, List<int> map}) _joinSpacedLetters(
  List<String> chars,
  List<int> map,
) {
  final outChars = <String>[];
  final outMap = <int>[];
  var i = 0;
  while (i < chars.length) {
    // Find the end of a candidate run starting at i: single tokens
    // separated by exactly one space, not glued to a longer word on
    // either side.
    var end = i;
    if (_isSpacedToken(chars[i]) && (i == 0 || !_isSpacedToken(chars[i - 1]))) {
      while (end + 2 < chars.length &&
          chars[end + 1] == ' ' &&
          _isSpacedToken(chars[end + 2]) &&
          (end + 3 >= chars.length || !_isSpacedToken(chars[end + 3]))) {
        end += 2;
      }
    }
    final runLength = (end - i) ~/ 2 + 1;
    final letters = [
      for (var k = i; k <= end; k += 2) chars[k],
    ].where(_isLetter).length;
    if (end > i && runLength >= 3 && letters >= 2) {
      final tokenAt = [for (var k = i; k <= end; k += 2) k];
      final folded = tokenAt.map((k) => _leet[chars[k]] ?? chars[k]).join();
      final segments = _segmentSpaced(folded);
      if (segments == null) {
        for (final k in tokenAt) {
          outChars.add(chars[k]);
          outMap.add(map[k]);
        }
      } else {
        var token = 0;
        for (var s = 0; s < segments.length; s++) {
          if (s > 0) {
            // The space between words maps to the original space after
            // the previous word's last letter.
            outChars.add(' ');
            outMap.add(map[tokenAt[token - 1] + 1]);
          }
          for (var j = 0; j < segments[s]; j++, token++) {
            outChars.add(chars[tokenAt[token]]);
            outMap.add(map[tokenAt[token]]);
          }
        }
      }
      i = end + 1;
    } else {
      outChars.add(chars[i]);
      outMap.add(map[i]);
      i++;
    }
  }
  return (chars: outChars, map: outMap);
}
