import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/common.dart';

/// Teller Card (v0.6): private content and navigation removed. Show this
/// screen to bank or store staff. Exact reviewed wording; no amounts,
/// names, or case details.
class TellerCardScreen extends StatelessWidget {
  const TellerCardScreen({super.key});

  static const cardText =
      'I may be under pressure to send money. Could we speak privately '
      'before I continue?';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(23),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Text(
                          cardText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Lora',
                            fontSize: 40,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            color: WireBrakeColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 24),
                        Text(
                          'Please do not ask me about this in front of other '
                          'people.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 30,
                            height: 1.35,
                            color: WireBrakeColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              BigButton(
                label: 'For bank or store staff',
                icon: Icons.support_agent_outlined,
                filled: false,
                onPressed: () => context.push('/bank-staff'),
              ),
              const SizedBox(height: 12),
              BigButton(
                label: 'Close',
                icon: Icons.close,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
