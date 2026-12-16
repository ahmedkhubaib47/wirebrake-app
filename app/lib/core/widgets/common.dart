import 'package:flutter/material.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// Calm, trustworthy palette. Amber and red are reserved for risk.
abstract final class WireBrakeColors {
  static const navy = Color(0xFF0F2A43);
  static const teal = Color(0xFF0E6B6B);
  static const tealLight = Color(0xFFE3F0EF);
  static const amber = Color(0xFFB7791F);
  static const amberLight = Color(0xFFFBF0D9);
  static const danger = Color(0xFFB3261E);
  static const dangerLight = Color(0xFFF9E3E1);
  static const safe = Color(0xFF1E7A34);
  static const safeLight = Color(0xFFE2F2E5);
}

Color riskColor(RiskLevel level) => switch (level) {
  RiskLevel.low => WireBrakeColors.safe,
  RiskLevel.suspicious => WireBrakeColors.amber,
  RiskLevel.danger => WireBrakeColors.danger,
};

Color riskBackground(RiskLevel level) => switch (level) {
  RiskLevel.low => WireBrakeColors.safeLight,
  RiskLevel.suspicious => WireBrakeColors.amberLight,
  RiskLevel.danger => WireBrakeColors.dangerLight,
};

String riskLabel(RiskLevel level) => switch (level) {
  RiskLevel.low => 'Looks low risk',
  RiskLevel.suspicious => 'Suspicious',
  RiskLevel.danger => 'Danger: likely a scam',
};

/// Plain-English name for each warning sign.
String signalLabel(SignalType type) => switch (type) {
  SignalType.impersonation => 'Pretending to be someone trusted',
  SignalType.emergency => 'A sudden emergency',
  SignalType.secrecy => 'Asking you to keep it secret',
  SignalType.urgency => 'Rushing you to act now',
  SignalType.isolation => 'Trying to cut you off from others',
  SignalType.authority => 'Using authority to scare you',
  SignalType.unusualPayment => 'An unusual way to pay',
  SignalType.remoteAccess => 'Asking to control your device',
  SignalType.credentialRequest => 'Asking for a code or password',
  SignalType.linkRisk => 'A risky link',
  SignalType.moneyRequest => 'Asking for money',
};

/// Big, easy-to-tap action button. Minimum height grows in elder mode
/// through the theme.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.filled = true,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon),
        const SizedBox(width: 12),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: double.infinity,
        child: filled
            ? FilledButton(onPressed: onPressed, child: child)
            : OutlinedButton(onPressed: onPressed, child: child),
      ),
    );
  }
}

/// Traffic-light verdict indicator: green, amber, red.
class TrafficLight extends StatelessWidget {
  const TrafficLight({super.key, required this.level});

  final RiskLevel level;

  @override
  Widget build(BuildContext context) {
    Widget lamp(RiskLevel lampLevel, Color color) {
      final active = lampLevel == level;
      return Container(
        width: 44,
        height: 44,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: active ? color : color.withValues(alpha: 0.18),
          border: Border.all(
            color: active ? color : color.withValues(alpha: 0.4),
            width: active ? 3 : 1,
          ),
        ),
        child: active
            ? const Icon(Icons.check, color: Colors.white, size: 26)
            : null,
      );
    }

    return Semantics(
      label: 'Risk level: ${riskLabel(level)}',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          lamp(RiskLevel.low, WireBrakeColors.safe),
          lamp(RiskLevel.suspicious, WireBrakeColors.amber),
          lamp(RiskLevel.danger, WireBrakeColors.danger),
        ],
      ),
    );
  }
}

/// A calm card with a heading, used across features.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.icon,
  });

  final String title;
  final Widget child;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: WireBrakeColors.teal),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}
