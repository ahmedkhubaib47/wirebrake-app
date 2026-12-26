import 'package:flutter/material.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../services/defang.dart';

/// WireBrake design tokens.
///
/// Identity: a brake pedal at night. Deep ink-navy surfaces, one signal-red
/// brand accent, amber reserved for caution. Risk colors are always paired
/// with an icon and a text label, never color alone.
///
/// Every foreground/background pair here is chosen for WCAG AA contrast on
/// the dark surfaces below. Text styles in theme.dart carry explicit colors
/// for the same reason: nothing may inherit an assumed color.
abstract final class WireBrakeColors {
  static const navyHeader = Color(0xFF122B49);
  static const gold = Color(0xFFFFCC4D);
  static const focusRing = Color(0xFF1976DD);

  /// App background (deep ink navy).
  static const ink = Color(0xFFFFFCF5); // warm white background

  /// Raised surface: cards, sheets, inputs.
  static const surface = Color(0xFFFFFFFF);

  /// Higher surface: chips, icon containers, pressed states.
  static const surfaceHigh = Color(0xFFF3EFE3);

  /// Hairline borders on dark surfaces.
  static const outline = Color(0xFF94A3B1);

  /// Primary text on ink/surface.
  static const textPrimary = Color(0xFF122B49); // navy ink

  /// Secondary text on ink/surface (still AA at body sizes).
  static const textSecondary = Color(0xFF354E67);

  /// Brand signal red: primary actions, logo mark.
  static const brake = Color(0xFFA12C1F); // warning

  /// Darker red for filled surfaces carrying white text (AA).
  static const brakeDeep = Color(0xFF124FA1); // action blue

  /// Steel-blue accent for informational icons and links.
  static const steel = Color(0xFF124FA1);

  // Legacy names kept for call sites; values retuned for the dark system.
  static const navy = ink;
  static const teal = steel;
  static const tealLight = Color(0xFFE8EFF8);
  static const amber = Color(0xFF7A4D00);
  static const amberLight = Color(0xFFFFF1C6);
  static const danger = Color(0xFFA12C1F);
  static const dangerLight = Color(0xFFFDECEA);
  static const safe = Color(0xFF1B6B3A);
  static const safeLight = Color(0xFFE6F4EA);
}

/// Spacing scale (4pt base).
abstract final class WbSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
}

/// Corner radius scale.
abstract final class WbRadius {
  static const sm = 12.0;
  static const md = 18.0;
  static const lg = 24.0;
}

Color riskColor(RiskLevel level) => switch (level) {
  // Slate, not green. A green tick reads as "safe", which WireBrake
  // never knows.
  RiskLevel.low => WireBrakeColors.textSecondary,
  RiskLevel.suspicious => WireBrakeColors.amber,
  RiskLevel.danger => WireBrakeColors.danger,
};

Color riskBackground(RiskLevel level) => switch (level) {
  RiskLevel.low => WireBrakeColors.surfaceHigh,
  RiskLevel.suspicious => WireBrakeColors.amberLight,
  RiskLevel.danger => WireBrakeColors.dangerLight,
};

IconData riskIcon(RiskLevel level) => switch (level) {
  RiskLevel.low => Icons.info_outline,
  RiskLevel.suspicious => Icons.warning_amber_rounded,
  RiskLevel.danger => Icons.dangerous,
};

String riskLabel(RiskLevel level) => switch (level) {
  RiskLevel.low => 'I can’t tell',
  RiskLevel.suspicious => 'Check before you act',
  RiskLevel.danger => 'Stop and verify',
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
  SignalType.investmentLure => 'Promising easy money',
  SignalType.strangerContact => 'A stranger making friends',
};

/// The WireBrake mark: a red brake octagon with a pause glyph.
/// Drawn, not an asset, so it stays crisp at every size.
class BrakeMark extends StatelessWidget {
  const BrakeMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'WireBrake',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: WireBrakeColors.brakeDeep,
          borderRadius: BorderRadius.circular(size * 0.30),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.85),
            width: size * 0.045,
          ),
        ),
        child: Icon(
          Icons.pause_rounded,
          color: Colors.white,
          size: size * 0.62,
        ),
      ),
    );
  }
}

/// Big, easy-to-tap action button. Filled = signal red; outlined = quiet
/// surface button. Minimum height grows in elder mode through the theme.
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
    final fg = WireBrakeColors.textPrimary;
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, color: fg),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(color: fg),
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: double.infinity,
        child: filled
            ? FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: WireBrakeColors.gold,
                  foregroundColor: WireBrakeColors.textPrimary,
                  minimumSize: const Size(64, 70),
                  side: const BorderSide(
                    color: WireBrakeColors.navyHeader,
                    width: 2,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: onPressed,
                child: child,
              )
            : OutlinedButton(onPressed: onPressed, child: child),
      ),
    );
  }
}

/// A numbered circle, for steps to follow in order.
class StepNumber extends StatelessWidget {
  const StepNumber(this.number, {super.key});

  final int number;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: 17,
    backgroundColor: WireBrakeColors.navyHeader,
    child: Text(
      '$number',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
      textScaler: TextScaler.noScaling,
    ),
  );
}

/// Advice as short numbered steps, one sentence each. One long paragraph
/// is hard to follow under stress.
class StepList extends StatelessWidget {
  const StepList(this.text, {super.key});

  final String text;

  static final _sentence = RegExp(r'(?<=[.!?])\s+');

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge;
    final steps = text.trim().split(_sentence);
    if (steps.length == 1) return Text(text, style: style);
    return Column(
      children: [
        for (final (i, step) in steps.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StepNumber(i + 1),
                const SizedBox(width: 12),
                Expanded(child: Text(step, style: style)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Segmented risk meter: three labelled segments (Can't tell / Check /
/// Danger) with the active segment filled and icon-marked. Replaces the
/// old traffic-light lamps; [TrafficLight] remains as an alias.
class RiskMeter extends StatelessWidget {
  const RiskMeter({super.key, required this.level});

  final RiskLevel level;

  @override
  Widget build(BuildContext context) {
    Widget segment(RiskLevel segLevel, String label) {
      final active = segLevel == level;
      final color = riskColor(segLevel);
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: active ? riskBackground(segLevel) : Colors.transparent,
            borderRadius: BorderRadius.circular(WbRadius.sm),
            border: Border.all(
              color: active ? color : WireBrakeColors.outline,
              width: active ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                riskIcon(segLevel),
                color: active ? color : WireBrakeColors.textSecondary,
                size: 24,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: active
                      ? WireBrakeColors.textPrimary
                      : WireBrakeColors.textSecondary,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      label: 'Risk level: ${riskLabel(level)}',
      child: Row(
        children: [
          segment(RiskLevel.low, 'Can’t tell'),
          const SizedBox(width: WbSpace.sm),
          segment(RiskLevel.suspicious, 'Check before you act'),
          const SizedBox(width: WbSpace.sm),
          segment(RiskLevel.danger, 'Danger'),
        ],
      ),
    );
  }
}

/// Backwards-compatible alias for the risk meter.
class TrafficLight extends StatelessWidget {
  const TrafficLight({super.key, required this.level});

  final RiskLevel level;

  @override
  Widget build(BuildContext context) => RiskMeter(level: level);
}

/// Small status pill with icon + label (never color alone).
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String label;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: WireBrakeColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon in a tinted rounded container, used for card headers and rows.
class IconChip extends StatelessWidget {
  const IconChip({
    super.key,
    required this.icon,
    this.color = WireBrakeColors.steel,
    this.background = WireBrakeColors.surfaceHigh,
    this.size = 44,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: WireBrakeColors.outline),
      ),
      child: Icon(icon, color: color, size: size * 0.55),
    );
  }
}

/// A designed section card: dark surface, hairline border, icon chip header.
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
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  IconChip(icon: icon!, size: 40),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Highlighted excerpt of the scammer's own words, styled as evidence:
/// amber tint, left rule, quote mark. Text is always primary-on-tint.
///
/// The quote is defanged for display ([defangForDisplay]): links,
/// phone numbers, and emails inside it render as `hxxps://… . …`,
/// spaced digits, and `[at]`, in a plain [Text] with no tap target,
/// link recognizer, or selectable text — the attacker's contact
/// details must never be usable from inside the warning itself.
/// The exact quote stays exact in the engine result; only the
/// rendering is made safe.
class EvidenceQuote extends StatelessWidget {
  const EvidenceQuote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(WbRadius.sm),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: WireBrakeColors.amberLight,
          border: Border.all(
            color: WireBrakeColors.amber.withValues(alpha: 0.45),
          ),
          borderRadius: BorderRadius.circular(WbRadius.sm),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: WireBrakeColors.amber),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Text(
                    '"${defangForDisplay(text)}"',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontStyle: FontStyle.italic,
                      color: WireBrakeColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A choice the user can turn on and off. Unlike the built-in chips, long
/// words wrap instead of being cut off, at any text size.
class PickChip extends StatelessWidget {
  const PickChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final Text label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    final ink = selected ? Colors.white : WireBrakeColors.textPrimary;
    final onSelected = this.onSelected;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? WireBrakeColors.steel : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: WireBrakeColors.steel),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onSelected == null ? null : () => onSelected(!selected),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Always an icon, so picking one never changes its width and
                  // moves the choices around it.
                  ExcludeSemantics(
                    child: Icon(
                      selected ? Icons.check : Icons.circle_outlined,
                      size: 22,
                      color: ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                      child: label,
                    ),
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
