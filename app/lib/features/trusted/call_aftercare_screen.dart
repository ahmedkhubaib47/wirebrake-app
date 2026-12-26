import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/common.dart';

/// Manual "Someone just called me" route. No call-log access: the person
/// opens this themselves. Optional call warnings are separate, in Phone
/// protection (v3).
class CallAftercareScreen extends StatelessWidget {
  const CallAftercareScreen({super.key});
  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Someone just called me')),
    body: ListView(
      cacheExtent: 10000,
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Did the caller ask you to move money?',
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
          'A familiar voice, caller ID, or video can be faked. Hang up and call back using a number you already know.',
          style: TextStyle(fontSize: 21, height: 30 / 21),
        ),
        const SizedBox(height: 20),
        BigButton(
          label: 'Yes — help me pause',
          icon: Icons.pan_tool_outlined,
          onPressed: () => c.push('/more-money'),
        ),
        const SizedBox(height: 12),
        BigButton(
          label: "I'm not sure",
          icon: Icons.help_outline,
          filled: false,
          onPressed: () => c.push('/brake'),
        ),
        const SizedBox(height: 12),
        BigButton(
          label: 'Find an official number',
          icon: Icons.phone_forwarded_outlined,
          filled: false,
          onPressed: () => c.push('/official'),
        ),
        const SizedBox(height: 12),
        BigButton(
          label: 'No',
          icon: Icons.check,
          filled: false,
          onPressed: () => c.pop(),
        ),
      ],
    ),
  );
}
