import 'package:flutter/material.dart';
import '../../core/widgets/common.dart';

/// My payment rules (v0.7): readable sentences the user chooses.
/// Rules only remind; they never message anyone or authorize payment.
class PaymentRulesScreen extends StatefulWidget {
  const PaymentRulesScreen({super.key});
  @override
  State<PaymentRulesScreen> createState() => _State();
}

class _State extends State<PaymentRulesScreen> {
  final Map<String, bool> _rules = {
    'I never pay by gift card codes.': true,
    'I hang up and call back on a number I already know.': true,
    'I ask someone I trust before sending money to someone new.': false,
    'I wait a day before large payments I did not plan.': false,
    'I never move savings because a caller told me to.': true,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My payment rules')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Your rules, in your words. Turn any rule off at any time. '
            'Rules remind you; they never send messages or approve a '
            'payment.',
            style: TextStyle(fontSize: 21, height: 1.4),
          ),
          const SizedBox(height: 16),
          for (final e in _rules.entries)
            SectionCard(
              title: e.key,
              icon: Icons.rule_outlined,
              child: SwitchListTile(
                title: Text(e.value ? 'Rule on' : 'Rule off'),
                value: e.value,
                onChanged: (v) => setState(() => _rules[e.key] = v),
              ),
            ),
        ],
      ),
    );
  }
}
