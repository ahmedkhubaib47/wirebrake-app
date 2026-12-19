import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/common.dart';

/// Account-exposure help (v0.5 static reviewed fallback, expanded v0.8).
/// Guidance source: FTC, "What To Do if You Were Scammed",
/// consumer.ftc.gov/articles/what-do-if-you-were-scammed (verified 2026-12-19).
class ExposureScreen extends StatelessWidget {
  const ExposureScreen({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('I shared a code or personal details')),
    body: ListView(
      cacheExtent: 10000,
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Act now, through a number you already know',
          style: TextStyle(
            fontFamily: 'Lora',
            fontSize: 34,
            height: 41 / 34,
            fontWeight: FontWeight.w700,
            color: WireBrakeColors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          '1. Call your bank or the company using the number on your card or statement. Tell them you shared a code or password. Ask them to secure the account.',
          style: TextStyle(fontSize: 21, height: 30 / 21),
        ),
        const SizedBox(height: 12),
        const Text(
          '2. Do not use a number from the message or caller. Do not share another code. Real bank staff will not ask for your one-time code.',
          style: TextStyle(fontSize: 21, height: 30 / 21),
        ),
        const SizedBox(height: 12),
        const Text(
          '3. If you shared a password, change it from a device you trust, and change it anywhere else you used it.',
          style: TextStyle(fontSize: 21, height: 30 / 21),
        ),
        const SizedBox(height: 12),
        const Text(
          '4. If someone can control your device, stop using it for banking and get help from a trusted device first.',
          style: TextStyle(fontSize: 21, height: 30 / 21),
        ),
        const SizedBox(height: 20),
        BigButton(
          label: 'I also sent money',
          icon: Icons.receipt_long_outlined,
          onPressed: () => c.push('/recovery'),
        ),
        const SizedBox(height: 12),
        BigButton(
          label: 'Check a message',
          icon: Icons.forum_outlined,
          filled: false,
          onPressed: () => c.push('/checker'),
        ),
        const SizedBox(height: 16),
        const Text(
          'Source: Federal Trade Commission, consumer.ftc.gov (checked December 19, 2026).',
          style: TextStyle(fontSize: 17, color: WireBrakeColors.textSecondary),
        ),
      ],
    ),
  );
}
