import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/providers.dart';
import '../../core/widgets/common.dart';

/// Ask for a second look (v0.7). Preview first, masked number, exact
/// editable draft, explicit action only. WireBrake never sends or
/// calls by itself; opening another app is not proof anything sent.
class SecondLookScreen extends ConsumerStatefulWidget {
  const SecondLookScreen({super.key});
  @override
  ConsumerState<SecondLookScreen> createState() => _State();
}

class _State extends ConsumerState<SecondLookScreen> {
  final _draft = TextEditingController(
    text: 'Please call me on my usual number before I send money.',
  );
  bool _showNumber = false;
  bool _openedExternal = false;

  String _mask(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return '•••';
    return '••• ••• ${digits.substring(digits.length - 4)}';
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Ask for a second look')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'A second pair of eyes stops most scams. Nothing is sent '
            'until you choose, and you can edit every word.',
            style: TextStyle(fontSize: 21, height: 1.4),
          ),
          const SizedBox(height: 16),
          if (contacts.isEmpty)
            const Text(
              'No trusted contact yet. Add one in People I trust, or '
              'call someone using a number you already know.',
              style: TextStyle(fontSize: 21),
            ),
          for (final c in contacts) ...[
            SectionCard(
              title: c.name,
              icon: Icons.person_outline,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _showNumber ? c.phone : _mask(c.phone),
                    style: const TextStyle(fontSize: 21),
                  ),
                  TextButton(
                    onPressed: () =>
                        setState(() => _showNumber = !_showNumber),
                    child: Text(_showNumber ? 'Hide number' : 'Show number'),
                  ),
                  TextField(
                    controller: _draft,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Message draft (you can edit)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'No amounts, case details, safe words, links, or '
                    'quoted messages are included.',
                  ),
                  const SizedBox(height: 12),
                  BigButton(
                    label: 'Ask for a call',
                    icon: Icons.sms_outlined,
                    onPressed: () async {
                      final uri = Uri(
                        scheme: 'sms',
                        path: c.phone,
                        queryParameters: {'body': _draft.text},
                      );
                      final ok = await launchUrl(uri);
                      if (mounted) {
                        setState(() => _openedExternal = ok);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () async {
                      final ok = await launchUrl(
                        Uri(scheme: 'tel', path: c.phone),
                      );
                      if (mounted) setState(() => _openedExternal = ok);
                    },
                    child: const Text('Call someone I trust'),
                  ),
                ],
              ),
            ),
          ],
          if (_openedExternal) ...[
            const SizedBox(height: 16),
            const Text(
              'Did you reach someone? Opening the other app does not '
              'mean a message was sent or a call happened.',
              style: TextStyle(fontSize: 21),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final label in ['Yes', 'No', 'Skip'])
                  ChoiceChip(
                    label: Text(label),
                    selected: false,
                    onSelected: (_) =>
                        setState(() => _openedExternal = false),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'Check another way: hang up and call back using a number '
            'you already know. A familiar voice, caller ID, or video '
            'can be faked. A safe word is only an extra check; never '
            'say it first, and a correct word cannot clear a warning.',
            style: TextStyle(fontSize: 21, height: 1.4),
          ),
        ],
      ),
    );
  }
}
