import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';

/// Where Hide leads: a plain date, no mention of money or a scam. The case
/// is still open behind it.
class QuietScreen extends StatelessWidget {
  const QuietScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();
    return PrivateView(
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Text(
                    DateFormat('EEEE').format(now),
                    textAlign: TextAlign.center,
                    style: textTheme.displaySmall,
                  ),
                  Text(
                    DateFormat('MMMM d').format(now),
                    textAlign: TextAlign.center,
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 40),
                  BigButton(
                    label: 'Go back',
                    icon: Icons.arrow_back,
                    filled: false,
                    onPressed: () =>
                        context.canPop() ? context.pop() : context.go('/'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
