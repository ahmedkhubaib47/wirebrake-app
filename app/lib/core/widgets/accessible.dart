import 'package:flutter/material.dart';
import 'common.dart';

/// White toolbar: Read aloud + Text size (brief v0.5).
class ReadingBar extends StatelessWidget {
  const ReadingBar({
    super.key,
    required this.onReadAloud,
    required this.onTextSize,
    this.speaking = false,
  });
  final VoidCallback onReadAloud;
  final VoidCallback onTextSize;
  final bool speaking;
  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
    child: Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onReadAloud,
            icon: Icon(speaking ? Icons.stop : Icons.volume_up),
            label: Text(
              speaking ? 'Stop' : 'Read aloud',
              style: const TextStyle(fontSize: 19),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(60, 60),
              foregroundColor: WireBrakeColors.steel,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onTextSize,
            icon: const Icon(Icons.text_fields),
            label: const Text('Text size', style: TextStyle(fontSize: 19)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(60, 60),
              foregroundColor: WireBrakeColors.steel,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Full-width choice row, one TalkBack target, >=103dp.
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
  });
  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      focusColor: WireBrakeColors.focusRing.withValues(alpha: .25),
      child: Container(
        constraints: const BoxConstraints(minHeight: 103),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: WireBrakeColors.navyHeader, width: 1.6),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Icon(
                icon,
                // Large text needs the width more than the picture does.
                size: MediaQuery.textScalerOf(context).scale(1) > 1.35
                    ? 30
                    : 58,
                color: WireBrakeColors.steel,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontFamily: 'DM Sans',
                      fontSize: 23,
                      height: 29 / 23,
                      fontWeight: FontWeight.w700,
                      color: WireBrakeColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 19,
                        height: 1.35,
                        color: WireBrakeColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const ExcludeSemantics(
              child: Icon(
                Icons.arrow_forward,
                size: 32,
                color: WireBrakeColors.steel,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
