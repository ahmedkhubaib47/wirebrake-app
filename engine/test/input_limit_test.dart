import 'package:test/test.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

void main() {
  group('input length limit', () {
    test('short text is untouched', () {
      expect(ScamEngine.clampInput('hello'), 'hello');
    });

    test('long text is cut to the limit', () {
      final long = 'a' * (ScamEngine.maxInputChars + 500);
      expect(ScamEngine.clampInput(long).length, ScamEngine.maxInputChars);
    });

    test('a surrogate pair is never split', () {
      // U+1F600 is two UTF-16 code units; place its high half at the cut.
      final text = '${'a' * (ScamEngine.maxInputChars - 1)}\u{1F600}tail';
      final clamped = ScamEngine.clampInput(text);
      expect(clamped.length, ScamEngine.maxInputChars - 1);
      expect(text.startsWith(clamped), isTrue);
    });

    test('a huge message is analyzed, and evidence still quotes the '
        'original text', () {
      const scam = 'URGENT: This is the IRS. You owe back taxes and a '
          'warrant will be issued today. Do not tell anyone. Stay on '
          'the phone and wire \$5,000 immediately to avoid arrest. ';
      // Padding with filler, not repetition: repeating the scam text
      // dilutes the density-based rules score (danger -> suspicious),
      // which is a scoring property, not what this test checks.
      final text = scam +
          'The weather is nice today and we went for a walk in the '
                  'park with the dog. ' *
              3000; // over 200,000 characters
      // Warm up JIT so the bound measures analysis, not compilation.
      ScamEngine().analyze('hello');
      final watch = Stopwatch()..start();
      final result = ScamEngine().analyze(text);
      watch.stop();
      expect(result.level, RiskLevel.danger);
      for (final hit in result.hits) {
        expect(text.substring(hit.start, hit.end), hit.evidence);
      }
      // Generous bound: the point is that it cannot run away.
      expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
    });
  });
}
