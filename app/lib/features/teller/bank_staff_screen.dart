import 'package:flutter/material.dart';

import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';

/// For the teller or store clerk. The customer hands over the phone, or
/// staff read it aloud in private. Holds no customer details.
class BankStaffScreen extends StatelessWidget {
  const BankStaffScreen({super.key});

  /// Asked first, in private.
  static const first = [
    'Is anyone telling you what to say today?',
    'Would you like time to contact someone independently?',
  ];

  static const questions = [
    'Did someone call, text, or message you about this today?',
    'Is anyone on the phone with you now, or waiting outside?',
    'Did someone tell you not to talk to us?',
    'Have you met the person getting this money, face to face?',
    'Were you told your money is not safe where it is?',
    'Do you have to pay to get other money back or unlocked?',
  ];

  static const signs = [
    'A phone call that is still open, or an earpiece',
    'Rushing, or looking at messages before answering',
    'A story that sounds practiced, such as "home repairs"',
    'A new payee, a first large withdrawal, or many gift cards',
    'Fear of the police or of losing an account',
  ];

  static const actions = [
    'Move to a private place and ask them to end any call.',
    'Do not argue. Ask the questions and listen.',
    'Offer to call their family or trusted contact with them.',
    'Follow your own institution\'s procedures. They decide what happens.',
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    Widget list(List<String> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text('• $item', style: textTheme.bodyLarge),
          ),
      ],
    );
    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('For bank or store staff')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'This customer asked to speak with you privately. Please keep '
              'your voice low.',
              style: textTheme.titleLarge,
            ),
            SectionCard(
              title: 'You could ask',
              icon: Icons.question_answer_outlined,
              child: list(first),
            ),
            Text(
              'Please follow your own institution’s procedures.',
              style: textTheme.titleMedium,
            ),
            SectionCard(
              title: 'If you have time',
              icon: Icons.help_outline,
              child: list(questions),
            ),
            SectionCard(
              title: 'Signs of pressure',
              icon: Icons.visibility_outlined,
              child: list(signs),
            ),
            SectionCard(
              title: 'What helps',
              icon: Icons.volunteer_activism_outlined,
              child: list(actions),
            ),
          ],
        ),
      ),
    );
  }
}
