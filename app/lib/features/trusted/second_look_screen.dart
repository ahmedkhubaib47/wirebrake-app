import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../core/storage/storage.dart';
import '../../core/widgets/common.dart';

Future<ShareResultStatus> _chooseApp(String note, Rect origin) async {
  final result = await Share.share(note, sharePositionOrigin: origin);
  return result.status;
}

/// A new local draft, deliberately independent of the message under review.
/// No recipient or incident data goes into the system share sheet.
class SecondLookScreen extends ConsumerStatefulWidget {
  const SecondLookScreen({
    super.key,
    this.chooseApp = _chooseApp,
    this.openUri = launchUrl,
  });

  final Future<ShareResultStatus> Function(String, Rect) chooseApp;
  final Future<bool> Function(Uri) openUri;

  @override
  ConsumerState<SecondLookScreen> createState() => _State();
}

class _State extends ConsumerState<SecondLookScreen> {
  final _draft = TextEditingController(
    text: 'Please call me on my usual number before I send money.',
  );
  String? _shownContactId;
  bool _busy = false;
  bool _openedExternal = false;

  String _mask(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 4) return '•••';
    return '••• ••• ${digits.substring(digits.length - 4)}';
  }

  void _feedback(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _review(BuildContext anchor, [TrustedContact? contact]) async {
    if (_busy) return;
    final note = _draft.text.trim();
    if (note.isEmpty) {
      _feedback('Write a note first.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _openedExternal = false;
    });
    try {
      final agreed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(
            contact == null
                ? 'Share this note?'
                : 'Text ${contact.name} at ${_mask(contact.phone)}?',
          ),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(note, style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 16),
              Text(
                contact == null
                    ? 'Your phone will show sharing options. Choose a person '
                          'you already know. Check the recipient before sending.'
                    : 'Check the number and note in your texting app before sending.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(contact == null ? 'Choose app' : 'Open Messages'),
            ),
          ],
        ),
      );
      if (agreed != true || !mounted || !anchor.mounted) return;
      if (ModalRoute.of(context)?.isCurrent != true) return;
      if (contact == null) {
        // Anchor the native popover to the actual button on iPad.
        final box = anchor.findRenderObject()! as RenderBox;
        final origin = box.localToGlobal(Offset.zero) & box.size;
        final status = await widget.chooseApp(note, origin);
        if (!mounted || status == ShareResultStatus.dismissed) return;
        setState(() => _openedExternal = true);
      } else {
        final uri = Uri(
          scheme: 'sms',
          path: contact.phone,
          query: 'body=${Uri.encodeComponent(note)}',
        );
        await _open(uri);
      }
    } catch (_) {
      _feedback(
        'Sharing couldn’t open. Copy the note or call someone you trust.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(Uri uri) async {
    try {
      if (await widget.openUri(uri)) {
        if (mounted) setState(() => _openedExternal = true);
        return;
      }
    } catch (_) {
      // Never log the phone number or draft. Never fall through to sharing.
    }
    _feedback(
      'Couldn’t open that app. You can call a number you already know.',
    );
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
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Choose someone you trust who is independent of the request. '
              'Nothing is sent automatically.',
              style: TextStyle(fontSize: 21, height: 1.4),
            ),
            SectionCard(
              title: 'Your private note',
              icon: Icons.edit_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Only the words below go to the app you choose. Leave out '
                    'security codes, safe words and account details.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _draft,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 900,
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    decoration: const InputDecoration(
                      labelText: 'Edit note',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const Text(
                    'Choose WhatsApp, Messages or another available app.',
                  ),
                  const SizedBox(height: 12),
                  Builder(
                    builder: (anchor) => BigButton(
                      label: 'Review and share',
                      icon: Icons.share_outlined,
                      onPressed: _busy ? null : () => _review(anchor),
                    ),
                  ),
                ],
              ),
            ),
            if (_openedExternal) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: const Text(
                  'Did you reach someone? Only you can check whether a '
                  'message was sent or a call happened.',
                  style: TextStyle(fontSize: 21),
                ),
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
            if (contacts.isEmpty)
              const Text(
                'You can share without saving a contact in WireBrake. '
                'You can also call someone using a number you already know.',
              ),
            for (final c in contacts)
              SectionCard(
                title: c.name,
                icon: Icons.person_outline,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _shownContactId == c.id ? c.phone : _mask(c.phone),
                      style: const TextStyle(fontSize: 21),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _shownContactId = _shownContactId == c.id ? null : c.id;
                      }),
                      child: Text(
                        _shownContactId == c.id ? 'Hide number' : 'Show number',
                      ),
                    ),
                    const Text('Review the note above for a text message.'),
                    const SizedBox(height: 12),
                    BigButton(
                      label: 'Ask for a call',
                      icon: Icons.sms_outlined,
                      onPressed: _busy ? null : () => _review(context, c),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => _open(Uri(scheme: 'tel', path: c.phone)),
                      child: const Text('Call someone I trust'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            const Text(
              'Hang up and call back using a number you already know. '
              'A familiar voice, caller ID or video can be faked. '
              'Your safe word is only an extra check. Never say it first. '
              'A correct word cannot clear a warning.',
              style: TextStyle(fontSize: 21, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
