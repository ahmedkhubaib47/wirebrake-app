import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';

/// The card to turn toward bank or store staff. No amounts, names, case
/// details, sound, or spoken label beyond the text itself.
class TellerCardScreen extends StatelessWidget {
  const TellerCardScreen({super.key});

  static const cardText =
      'Could I speak with you privately before I make this payment?';
  static const quietText = 'Please don’t read this aloud.';

  @override
  Widget build(BuildContext context) => PrivateView(
    child: Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // First, and always on screen, so it can be reached fast.
              BigButton(
                label: 'Hide',
                icon: Icons.visibility_off_outlined,
                onPressed: () => context.pushReplacement('/quiet'),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        const Text(
                          cardText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Lora',
                            fontSize: 40,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          quietText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 30,
                            height: 1.35,
                            color: Colors.black,
                          ),
                        ),
                        const SizedBox(height: 40),
                        TextButton(
                          onPressed: () => context.push('/bank-staff'),
                          child: const Text('For bank or store staff'),
                        ),
                        Text(
                          'If your screen is being shared, this card can be seen.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
