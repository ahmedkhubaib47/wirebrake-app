import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/services/explain_service.dart';
import 'package:wirebrake/core/widgets/common.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// Plain-words guard (v0.4 audit): user-facing wording must not use
/// security jargon. The banned words may appear in engine *patterns*
/// (matching what a scammer wrote) but never in what WireBrake says.
void main() {
  const banned = ['phishing', 'smishing', 'vishing', 'malware', 'spoof'];

  void expectPlain(String what, String text) {
    for (final word in banned) {
      expect(
        text.toLowerCase(),
        isNot(contains(word)),
        reason: '$what contains jargon "$word": $text',
      );
    }
  }

  test('warning-sign labels are plain words', () {
    for (final type in SignalType.values) {
      expectPlain('signalLabel(${type.name})', signalLabel(type));
    }
  });

  test('risk labels are plain words', () {
    for (final level in RiskLevel.values) {
      expectPlain('riskLabel(${level.name})', riskLabel(level));
    }
  });

  test('explanation templates and next steps are plain words', () {
    templateSentences.forEach((id, sentence) {
      expectPlain('templateSentences[$id]', sentence);
    });
    nextSteps.forEach((id, step) {
      expectPlain('nextSteps[$id]', step);
    });
  });

  test('engine headlines, next steps, and explanations are plain words', () {
    final engine = ScamEngine();
    const samples = [
      'Hi Grandma, it is me, I lost my phone. I am in jail and need '
          '\$2,000 by wire transfer for bail right now. '
          'Please do not tell Mom.',
      'Your account has been locked. Verify at https://example.com '
          'and read out the code we sent you immediately.',
      'This is Microsoft support. Your computer is infected. '
          'Let me connect to your computer right now.',
      'Hi Mom, Sunday lunch is at one. Love, Sarah',
    ];
    for (final text in samples) {
      final result = engine.analyze(text);
      expectPlain('headline', result.headline);
      expectPlain('nextStep', result.nextStep);
      for (final hit in result.hits) {
        expectPlain('hit explanation (${hit.type.name})', hit.explanation);
      }
      for (final match in result.typologies) {
        expectPlain('typology name (${match.id})', match.name);
      }
    }
  });
}
