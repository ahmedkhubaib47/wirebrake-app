import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/app/theme.dart';
import 'package:wirebrake/core/services/defang.dart';
import 'package:wirebrake/core/services/explain_service.dart';
import 'package:wirebrake/core/widgets/common.dart';

void main() {
  group('defangForDisplay', () {
    test('scheme URL becomes hxxps with spaced dots', () {
      expect(
        defangForDisplay('verify at https://secure-bank.example.com/verify'),
        'verify at hxxps://secure-bank . example . com/verify',
      );
      expect(
        defangForDisplay('go to http://bit.ly/abc123 now'),
        'go to hxxp://bit . ly/abc123 now',
      );
    });

    test('bare and www domains get spaced dots', () {
      expect(
        defangForDisplay('visit www.example.com or example.org/help'),
        'visit www . example . com or example . org/help',
      );
    });

    test('email becomes [at] with spaced dots', () {
      expect(
        defangForDisplay('email help@bank-support.example.com today'),
        'email help [at] bank-support . example . com today',
      );
    });

    test('phone numbers get spaced digits', () {
      expect(
        defangForDisplay('call 1-800-555-0123 right away'),
        'call 1 - 8 0 0 - 5 5 5 - 0 1 2 3 right away',
      );
      expect(
        defangForDisplay('call (800) 555-0123'),
        'call (8 0 0) 5 5 5 - 0 1 2 3',
      );
      expect(defangForDisplay('call 5550123456'), 'call 5 5 5 0 1 2 3 4 5 6');
    });

    test('IP addresses get spaced dots', () {
      expect(
        defangForDisplay('at 192.168.1.1 now'),
        'at 192 . 168 . 1 . 1 now',
      );
    });

    test('ordinary words, amounts, and short numbers are untouched', () {
      const text =
          'Send \$1,000.00 by Friday, e.g. before 5 pm. '
          'The code is 123456 and lunch is at 12:30.';
      expect(defangForDisplay(text), text);
      expect(defangForDisplay('do not tell anyone'), 'do not tell anyone');
    });

    test('defanging is idempotent', () {
      const text =
          'see https://secure-bank.example.com or call '
          '1-800-555-0123 or email help@example.com';
      final once = defangForDisplay(text);
      expect(defangForDisplay(once), once);
    });

    test('containsContactPattern catches live and defanged forms', () {
      expect(containsContactPattern('visit https://example.com'), isTrue);
      expect(containsContactPattern('visit hxxps://example . com'), isTrue);
      expect(containsContactPattern('mail help [at] example . com'), isTrue);
      expect(
        containsContactPattern('call 1 - 8 0 0 - 5 5 5 - 0 1 2 3'),
        isTrue,
      );
      expect(
        containsContactPattern('call your bank on a number you trust'),
        isFalse,
      );
    });
  });

  group('EvidenceQuote widget', () {
    testWidgets('renders defanged, plain, non-tappable text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(elderMode: false),
          home: const Scaffold(
            body: EvidenceQuote(
              text:
                  'verify at https://secure-bank.example.com/verify '
                  'or call 1-800-555-0123',
            ),
          ),
        ),
      );

      // Defanged rendering: no live link or number anywhere.
      expect(
        find.textContaining('hxxps://secure-bank . example . com/verify'),
        findsOneWidget,
      );
      expect(find.textContaining('https://'), findsNothing);
      expect(find.textContaining('1-800-555-0123'), findsNothing);
      expect(find.textContaining('1 - 8 0 0'), findsOneWidget);

      // Non-tappable by construction: plain Text only — no selectable
      // text, no rich-text link spans, no gesture/ink tap targets
      // inside the quote.
      final quote = find.byType(EvidenceQuote);
      expect(
        find.descendant(of: quote, matching: find.byType(SelectableText)),
        findsNothing,
      );
      expect(
        find.descendant(of: quote, matching: find.byType(GestureDetector)),
        findsNothing,
      );
      expect(
        find.descendant(of: quote, matching: find.byType(InkWell)),
        findsNothing,
      );
      final textWidget = tester.widget<Text>(
        find.descendant(of: quote, matching: find.byType(Text)),
      );
      expect(textWidget.textSpan, isNull);
    });
  });

  group('explain output defanging', () {
    const message =
        'Verify now at https://secure-bank.example.com/verify '
        'or call 1-800-555-0123. Do not tell anyone.';
    ExplainInput input() => const ExplainInput(
      verdict: 'danger',
      signIds: ['linkRisk', 'secrecy'],
      evidenceBySignId: {
        'linkRisk': 'https://secure-bank.example.com/verify',
        'secrecy': 'Do not tell anyone',
      },
      messageText: message,
    );

    test('template explanation: exact quote kept, display defanged', () async {
      final explanation = await const TemplateExplainer().explain(input());
      final link = explanation.signs.firstWhere((s) => s.signId == 'linkRisk');
      // Internal quote stays the exact substring...
      expect(link.quote, 'https://secure-bank.example.com/verify');
      expect(message.contains(link.quote), isTrue);
      // ...but what renders is defanged.
      expect(link.displayQuote, 'hxxps://secure-bank . example . com/verify');
      expect(link.displayQuote, isNot(contains('https://')));
      // Read-aloud text carries no contact details at all.
      expect(explanation.spokenText, isNot(contains('example')));
      expect(explanation.spokenText, isNot(contains('555')));
    });

    test('validated model output: display quote defanged', () {
      final raw = jsonEncode({
        'signs': [
          {
            'sign_id': 'linkRisk',
            'sentence': 'It contains a risky link. Do not tap it.',
            'quote': 'https://secure-bank.example.com/verify',
          },
        ],
        'next_step_ids': ['dont_pay'],
      });
      final explanation = validateModelExplanation(raw, input());
      expect(explanation, isNotNull);
      expect(
        explanation!.signs.single.displayQuote,
        'hxxps://secure-bank . example . com/verify',
      );
    });

    test('model sentence smuggling a defanged link is rejected', () {
      final raw = jsonEncode({
        'signs': [
          {
            'sign_id': 'linkRisk',
            'sentence': 'Check hxxps://secure-bank . example . com instead.',
            'quote': 'https://secure-bank.example.com/verify',
          },
        ],
        'next_step_ids': ['dont_pay'],
      });
      expect(validateModelExplanation(raw, input()), isNull);
    });

    test('model returning a defanged quote is rejected (not exact)', () {
      final raw = jsonEncode({
        'signs': [
          {
            'sign_id': 'linkRisk',
            'sentence': 'It contains a risky link. Do not tap it.',
            'quote': 'hxxps://secure-bank . example . com/verify',
          },
        ],
        'next_step_ids': ['dont_pay'],
      });
      expect(validateModelExplanation(raw, input()), isNull);
    });
  });
}
