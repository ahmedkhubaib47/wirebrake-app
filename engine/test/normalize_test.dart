import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  group('normalizeText', () {
    test('plain text is lowercased with an identity index map', () {
      final n = normalizeText('Hello World');
      expect(n.text, 'hello world');
      expect(n.indexMap, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
      expect(n.leetText, 'hello world');
      expect(n.leetIndexMap, n.indexMap);
    });

    test('zero-width characters are removed but stay in quoted spans', () {
      const original = 'g\u200bift cards';
      final n = normalizeText(original);
      expect(n.text, 'gift cards');
      expect(n.indexMap, [0, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
      final span = n.mapSpan(0, 4);
      expect(span, (start: 0, end: 5));
      expect(original.substring(span.start, span.end), 'g\u200bift');
      expect(n.originalSubstring(0, 4), 'g\u200bift');
    });

    test('full-width letters and ideographic space fold to ASCII', () {
      final n = normalizeText('ｇｉｆｔ　ｃａｒｄ');
      expect(n.text, 'gift card');
      expect(n.indexMap, [0, 1, 2, 3, 4, 5, 6, 7, 8]);
    });

    test('Cyrillic and Greek homoglyphs fold to Latin', () {
      expect(normalizeText('b\u0430nk').text, 'bank'); // Cyrillic а
      expect(normalizeText('B\u0410NK').text, 'bank'); // Cyrillic А
      expect(normalizeText('crypt\u03bf').text, 'crypto'); // Greek ο
      expect(normalizeText('payp\u03b1l').text, 'paypal'); // Greek α
      expect(normalizeText('\u0455end').text, 'send'); // Cyrillic ѕ
      expect(normalizeText('g\u0456ft').text, 'gift'); // Cyrillic і
      expect(normalizeText('\u04bbello').text, 'hello'); // Cyrillic һ
      expect(normalizeText('\u03c1ay').text, 'pay'); // Greek ρ
      expect(normalizeText('don\u2019t').text, "don't"); // curly apostrophe
    });

    test('runs of single spaced letters are joined', () {
      const original = 'buy g i f t cards';
      final n = normalizeText(original);
      expect(n.text, 'buy gift cards');
      // The joined word maps back to the spaced-out original.
      expect(n.originalSubstring(4, 8), 'g i f t');
      final span = n.mapSpan(4, 8);
      expect(original.substring(span.start, span.end), 'g i f t');
    });

    test('spaced phrases are segmented back into words', () {
      expect(normalizeText('send a w i r e transfer').text,
          'send a wire transfer');
      expect(normalizeText('buy g i f t c a r d s').text, 'buy gift cards');
      expect(normalizeText('d o n t t e l l anyone').text, 'dont tell anyone');
      expect(normalizeText('s e n d m o n e y').text, 'send money');
      // A single known word starting with a/i is not split.
      expect(normalizeText('a r r e s t warrant').text, 'arrest warrant');
      expect(normalizeText('i n s t a l l this').text, 'install this');
      // Segmented words still quote the spaced original.
      const original = 'send a w i r e transfer';
      final n = normalizeText(original);
      expect(n.originalSubstring(7, 11), 'w i r e');
    });

    test('short or ordinary single letters are not joined', () {
      expect(normalizeText('J R Tolkien wrote a book').text,
          'j r tolkien wrote a book');
      expect(normalizeText('I am a student').text, 'i am a student');
      expect(normalizeText('room 1 2 3').text, 'room 1 2 3');
    });

    test('spaced leet tokens join, then fold in the leet copy', () {
      const original = 'g 1 f t cards';
      final n = normalizeText(original);
      expect(n.text, 'g1ft cards');
      expect(n.leetText, 'gift cards');
      final span = n.mapLeetSpan(0, 4);
      expect(original.substring(span.start, span.end), 'g 1 f t');
    });

    test('leet copy folds 0, 1, 3, 4, 5 and \$ only', () {
      final n = normalizeText('g1ft c4rd \$end p455w0rd');
      expect(n.text, 'g1ft c4rd \$end p455w0rd');
      expect(n.leetText, 'gift card send password');
      expect(n.leetIndexMap, n.indexMap);
    });

    test('leet copy mangles amounts, so the plain copy keeps them', () {
      final n = normalizeText('pay \$5,000');
      expect(n.text, 'pay \$5,000');
      expect(n.leetText, 'pay ss,ooo');
    });

    test('empty spans map to a position, invalid spans throw', () {
      final n = normalizeText('abc');
      expect(n.mapSpan(0, 0), (start: 0, end: 0));
      expect(n.mapSpan(3, 3), (start: 3, end: 3));
      expect(() => n.mapSpan(-1, 2), throwsRangeError);
      expect(() => n.mapSpan(2, 1), throwsRangeError);
      expect(() => n.mapSpan(0, 4), throwsRangeError);
      expect(() => n.mapLeetSpan(0, 4), throwsRangeError);
    });

    test('index map length always matches the normalized text', () {
      for (final text in [
        '',
        'a',
        'g\u200b\u200di\ufefff t',
        'ｆｕｌｌ width ｔｅｘｔ',
        'b\u0430nk \u03bf\u03c1\u03b5n',
        's p a c e d out',
      ]) {
        final n = normalizeText(text);
        expect(n.indexMap.length, n.text.length, reason: text);
        expect(n.leetIndexMap.length, n.leetText.length, reason: text);
        expect(n.leetText.length, n.text.length, reason: text);
      }
    });
  });

  group('obfuscated scam text still triggers signals', () {
    final engine = ScamEngine();

    // Each case: obfuscated text and a signal type it must produce.
    // Evidence for every hit must quote the original exactly.
    final cases = <(String, String, SignalType)>[
      // Spaced-out letters.
      (
        'spaced gift',
        'Buy g i f t cards and read the codes',
        SignalType.unusualPayment
      ),
      (
        'spaced wire',
        'Send money by w i r e transfer',
        SignalType.unusualPayment
      ),
      (
        'spaced bitcoin',
        'Send b i t c o i n to this wallet',
        SignalType.unusualPayment
      ),
      ('spaced secrecy', 'd o n t tell anyone about this', SignalType.secrecy),
      (
        'spaced urgency',
        'a c t now, your account will close',
        SignalType.urgency
      ),
      (
        'spaced remote',
        'Install a n y d e s k so I can connect',
        SignalType.remoteAccess
      ),
      (
        'spaced credential',
        'Tell me the p a s s w o r d',
        SignalType.credentialRequest
      ),
      (
        'spaced bank',
        'This is the b a n k fraud department',
        SignalType.impersonation
      ),
      (
        'spaced arrest',
        'There is an a r r e s t warrant for you',
        SignalType.authority
      ),
      (
        'spaced zelle',
        'Send money by z e l l e right away',
        SignalType.unusualPayment
      ),
      // Homoglyphs.
      ('homoglyph gift', 'Buy g\u0456ft cards', SignalType.unusualPayment),
      (
        'homoglyph wire',
        'Send a wir\u0435 transfer',
        SignalType.unusualPayment
      ),
      (
        'homoglyph bitcoin',
        'Send bitc\u043ein to this wallet',
        SignalType.unusualPayment
      ),
      ('homoglyph secrecy', "d\u043en't tell anyone", SignalType.secrecy),
      (
        'homoglyph bank',
        'This is the b\u0430nk fraud department',
        SignalType.impersonation
      ),
      ('homoglyph secret', 'Keep this s\u0435cret', SignalType.secrecy),
      (
        'homoglyph crypto',
        'Buy crypt\u03bf and send it',
        SignalType.unusualPayment
      ),
      (
        'homoglyph today',
        'Your account expires t\u043eday',
        SignalType.urgency
      ),
      (
        'homoglyph send',
        '\u0455end money by wire transfer',
        SignalType.unusualPayment
      ),
      (
        'homoglyph paypal link',
        'verify at payp\u03b1l-secure.com',
        SignalType.linkRisk
      ),
      // Zero-width characters.
      ('zero-width gift', 'Buy g\u200bift cards', SignalType.unusualPayment),
      (
        'zero-width wire',
        'Send a wi\u200dre transfer',
        SignalType.unusualPayment
      ),
      (
        'zero-width secrecy',
        "do\u200bn\u200b't tell anyone",
        SignalType.secrecy
      ),
      ('zero-width urgency', 'Act imme\ufeffdiately', SignalType.urgency),
      ('zero-width remote', 'Install any\u200cdesk', SignalType.remoteAccess),
      // Full-width.
      ('full-width gift', 'Ｂｕｙ ｇｉｆｔ ｃａｒｄｓ', SignalType.unusualPayment),
      ('full-width wire', 'ｓｅｎｄ ａ ｗｉｒｅ ｔｒａｎｓｆｅｒ', SignalType.unusualPayment),
      ('full-width secrecy', 'ｄｏｎ＇ｔ ｔｅｌｌ anyone', SignalType.secrecy),
      ('full-width urgency', 'ａｃｔ ｎｏｗ', SignalType.urgency),
      ('full-width link', 'verify at ｐａｙｐａｌ－ｓｅｃｕｒｅ．ｃｏｍ', SignalType.linkRisk),
      // Leetspeak.
      ('leet gift', 'Buy g1ft cards', SignalType.unusualPayment),
      ('leet wire', 'Send a w1r3 transfer', SignalType.unusualPayment),
      (
        'leet bitcoin',
        'Send b1tc01n to this wallet',
        SignalType.unusualPayment
      ),
      ('leet secrecy', "d0n't t3ll anyone", SignalType.secrecy),
      ('leet urgency', 'Act n0w', SignalType.urgency),
      (
        'leet credential',
        'Tell me your p455w0rd',
        SignalType.credentialRequest
      ),
      ('leet remote', 'Install anyd35k', SignalType.remoteAccess),
      (
        'leet impersonation',
        'th1s 1s your bank fraud department',
        SignalType.impersonation
      ),
      ('leet zelle', '\$end money by z3lle', SignalType.unusualPayment),
      ('leet link', 'verify at amaz0n-secure.com', SignalType.linkRisk),
      ('leet secret', 'k33p th15 secret', SignalType.secrecy),
      ('leet cards', 'Buy gift c4rds', SignalType.unusualPayment),
      // Combinations.
      (
        'zero-width + leet gift',
        'Buy g\u200b1ft cards',
        SignalType.unusualPayment
      ),
      ('spaced + leet secrecy', 'd o n t t3ll anyone', SignalType.secrecy),
      (
        'leet wire + amount',
        "Send \$5,000 by w1re transfer, don't tell "
            'anyone',
        SignalType.unusualPayment
      ),
    ];

    for (final (name, text, type) in cases) {
      test(name, () {
        final result = engine.analyze(text);
        expect(result.hits.map((h) => h.type), contains(type),
            reason: 'hits: ${result.hits}');
        for (final hit in result.hits) {
          expect(isValidEvidence(text, hit), isTrue,
              reason: 'evidence invariant broken for $hit');
        }
      });
    }

    test('evidence quotes the obfuscation verbatim', () {
      const spaced = 'Buy g i f t cards';
      final spacedHit = engine
          .analyze(spaced)
          .hits
          .firstWhere((h) => h.type == SignalType.unusualPayment);
      expect(spacedHit.evidence, contains('g i f t'));

      const zeroWidth = 'Buy g\u200bift cards';
      final zwHit = engine
          .analyze(zeroWidth)
          .hits
          .firstWhere((h) => h.type == SignalType.unusualPayment);
      expect(zwHit.evidence, contains('\u200b'));

      const homoglyph = 'This is the b\u0430nk fraud department';
      final hgHit = engine
          .analyze(homoglyph)
          .hits
          .firstWhere((h) => h.type == SignalType.impersonation);
      expect(hgHit.evidence, contains('b\u0430nk'));
    });

    test('plain keywords are not double-reported from both copies', () {
      final result = engine.analyze('Buy gift cards now');
      expect(
        result.hits.where((h) => h.type == SignalType.unusualPayment),
        hasLength(1),
      );
    });

    test('link risk still reads the original URL', () {
      for (final text in [
        'verify your account at http://192.168.1.50/login now',
        'claim your refund at bit.ly/abc123 today',
        'verify at paypal-secure.com immediately',
        'verify at xn--pypal-4ve.com now',
      ]) {
        final result = engine.analyze(text);
        final linkHits =
            result.hits.where((h) => h.type == SignalType.linkRisk);
        expect(linkHits, isNotEmpty, reason: text);
        expect(linkHits.first.weight, greaterThan(0.14), reason: text);
        for (final hit in result.hits) {
          expect(isValidEvidence(text, hit), isTrue, reason: text);
        }
      }
    });

    test('homoglyph lookalike domain is flagged as a lookalike', () {
      const text = 'verify at ch\u0430se-verify.com immediately';
      final hit = engine
          .analyze(text)
          .hits
          .firstWhere((h) => h.type == SignalType.linkRisk);
      expect(hit.weight, greaterThan(0.2));
      expect(hit.evidence, 'ch\u0430se-verify.com');
      expect(hit.explanation, contains('chase'));
    });

    test('obfuscated typology cues still match', () {
      final result = engine.analyze(
          'This is the b\u0430nk fraud department. Move your money to a '
          'safe account and do not tell anyone.');
      expect(
          result.typologies.map((t) => t.id), contains('bank_impersonation'));
    });

    test('ordinary text with spaced initials stays low', () {
      final result = engine
          .analyze('J R Tolkien wrote a book. I am a student, see you at 5.');
      expect(result.level, RiskLevel.low);
      expect(result.hits, isEmpty);
    });
  });
}
