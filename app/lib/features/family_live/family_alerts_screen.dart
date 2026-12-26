import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/providers.dart';
import '../../core/services/endpoint.dart';
import '../../core/services/family_link.dart';
import '../../core/services/outside.dart';
import '../../core/services/phone_actions.dart';
import '../../core/widgets/common.dart';
import 'family_status.dart';
import 'family_store.dart';

String familyProblemWords(FamilyProblem problem) => switch (problem) {
  FamilyProblem.offline =>
    'WireBrake could not reach the alert server. Check your internet and '
        'try again.',
  FamilyProblem.full =>
    'This code already links two phones. Make a new code for a new phone.',
  FamilyProblem.ended ||
  FamilyProblem.unknown => 'This link has ended. Make a new code.',
  FamilyProblem.busy => 'Too many tries. Wait a minute and try again.',
};

/// Link two phones, see alerts, and answer them.
class FamilyAlertsScreen extends ConsumerStatefulWidget {
  const FamilyAlertsScreen({super.key});

  @override
  ConsumerState<FamilyAlertsScreen> createState() => _FamilyAlertsScreenState();
}

class _FamilyAlertsScreenState extends ConsumerState<FamilyAlertsScreen> {
  final _name = TextEditingController();
  final _number = TextEditingController();
  final _code = TextEditingController();
  final _server = TextEditingController();
  bool _haveCode = false;
  bool _busy = false;
  String? _error;

  FamilyLive get _live => ref.read(familyLiveProvider.notifier);

  @override
  void initState() {
    super.initState();
    _live.start().then((_) => _live.check());
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _code.dispose();
    _server.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final text = await ref.read(deviceServiceProvider).scanQr();
    if (!mounted || text == null) return;
    setState(() {
      _code.text = text;
      _error = FamilyCode.parse(text) == null
          ? 'That is not a WireBrake code.'
          : null;
    });
  }

  Future<void> _link() async {
    final name = _name.text.trim();
    FamilyCode? code;
    String? error;
    if (name.isEmpty) {
      error = 'Type their name.';
    } else if (_haveCode) {
      code = FamilyCode.parse(_code.text);
      if (code == null) error = 'That is not a WireBrake code.';
    } else {
      final server = serverBaseUri(
        defaultFamilyUrl.isNotEmpty ? defaultFamilyUrl : _server.text,
      );
      if (server == null) {
        error = 'Type the alert server address. It starts with https://';
      } else {
        code = FamilyCode.create(server.toString());
      }
    }
    if (code != null &&
        ref
            .read(familyLiveProvider)
            .links
            .any((l) => l.secret == code!.secret)) {
      error = 'This phone already uses that code. Use it on the other phone.';
    }
    if (error != null || code == null) {
      setState(() => _error = error);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final link = await _live.add(code, name, cleanPhone(_number.text));
      if (link.joined) await _live.send(link, FamilyKinds.linked);
      if (!mounted) return;
      setState(() {
        _name.clear();
        _number.clear();
        _code.clear();
        _haveCode = false;
      });
    } on FamilyException catch (e) {
      if (mounted) setState(() => _error = familyProblemWords(e.problem));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final family = ref.watch(familyLiveProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Family alerts')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Link your phone with someone you trust. One tap tells them you '
            'need help, and they can answer STOP.',
            style: textTheme.bodyLarge,
          ),
          if (family.links.isNotEmpty && !family.canNotify)
            SectionCard(
              title: 'Notifications are off',
              icon: Icons.notifications_off_outlined,
              child: Text(
                'This phone cannot show family alerts while WireBrake is '
                'closed. Turn on notifications for WireBrake in your phone\'s '
                'settings.',
                style: textTheme.bodyLarge,
              ),
            ),
          for (final link in family.links)
            _LinkCard(key: ValueKey(link.secret), link: link),
          _linkForm(textTheme),
          if (family.links.isNotEmpty) ...[
            SectionCard(
              title: 'Alert without a tap',
              icon: Icons.bolt_outlined,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: family.auto,
                onChanged: _live.setAuto,
                title: const Text('Tell them automatically'),
                subtitle: const Text(
                  'When you open Help me now, reach the strongest brake, or '
                  'start the steps after paying.',
                ),
              ),
            ),
            Text(
              family.instant
                  ? 'Alerts reach this phone right away when it is online.'
                  : 'While WireBrake is closed, an alert can take 15 minutes '
                        'or longer to reach this phone. In an emergency, call.',
              style: textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'The server sees that a phone asked for help, a rough amount, '
            'the way to pay, and the time. It never gets names, phone '
            'numbers, or messages, and deletes alerts after 7 days.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  Widget _linkForm(TextTheme textTheme) {
    final contacts = ref.watch(contactsProvider);
    return SectionCard(
      title: 'Link a phone',
      icon: Icons.add_link,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Only link someone you know in person. If a caller asks you to '
            'link their phone, hang up.',
            style: textTheme.bodyLarge,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (value, label) in const [
                (false, 'Make a code'),
                (true, 'I have a code'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _haveCode == value,
                  onSelected: (_) => setState(() {
                    _haveCode = value;
                    _error = null;
                  }),
                ),
              for (final contact in contacts.take(4))
                ActionChip(
                  avatar: const Icon(Icons.person_outline),
                  label: Text(contact.name),
                  onPressed: () => setState(() {
                    _name.text = contact.name;
                    _number.text = contact.phone;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            style: textTheme.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Their name',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _number,
            maxLength: 20,
            keyboardType: TextInputType.phone,
            style: textTheme.bodyLarge,
            decoration: const InputDecoration(
              labelText: 'Their phone number',
              helperText: 'Kept on this phone, for the call button.',
              helperMaxLines: 3,
              counterText: '',
            ),
          ),
          if (_haveCode) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _code,
              minLines: 2,
              maxLines: 5,
              autocorrect: false,
              enableSuggestions: false,
              style: textTheme.bodyLarge,
              decoration: const InputDecoration(labelText: 'Paste the code'),
            ),
            if (Theme.of(context).platform == TargetPlatform.android) ...[
              const SizedBox(height: 12),
              BigButton(
                label: 'Scan the code',
                icon: Icons.qr_code_scanner,
                filled: false,
                onPressed: _scan,
              ),
            ],
          ] else if (defaultFamilyUrl.isEmpty) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _server,
              keyboardType: TextInputType.url,
              autocorrect: false,
              style: textTheme.bodyLarge,
              decoration: const InputDecoration(
                labelText: 'Alert server address',
                helperText:
                    'This version has no server built in. Without one, use '
                    '"Ask my family" to send a text.',
                helperMaxLines: 5,
              ),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _error!,
                style: textTheme.bodyLarge?.copyWith(
                  color: WireBrakeColors.danger,
                ),
              ),
            ),
          const SizedBox(height: 12),
          BigButton(
            label: _busy
                ? 'Linking...'
                : _haveCode
                ? 'Link this phone'
                : 'Make the code',
            icon: Icons.add_link,
            onPressed: _busy ? null : _link,
          ),
        ],
      ),
    );
  }
}

class _LinkCard extends ConsumerWidget {
  const _LinkCard({super.key, required this.link});

  final FamilyLink link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final live = ref.read(familyLiveProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));

    // Their latest alert, if it still needs an answer.
    final alert = link.events
        .where(
          (e) =>
              !link.mine(e) && FamilyKinds.alerts.contains(e.kind) && e.isNews,
        )
        .firstOrNull;
    final answered =
        alert != null &&
        link.events.any(
          (e) => link.mine(e) && e.re == alert.id && e.kind != FamilyKinds.got,
        );

    return SectionCard(
      title: link.name,
      icon: Icons.phonelink_ring_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!link.joined && link.after == 0 && link.events.isEmpty)
            _Waiting(link: link)
          else if (!link.joined)
            Text(
              'The other phone is no longer linked. Remove this and make a '
              'new code.',
              style: textTheme.bodyLarge,
            )
          else ...[
            if (alert != null) ...[
              _AlertWords(link: link, event: alert),
              const SizedBox(height: 12),
              if (link.number.isNotEmpty) ...[
                BigButton(
                  label: 'Call ${link.name}',
                  icon: Icons.call_outlined,
                  onPressed: () {
                    live.send(link, FamilyKinds.calling, re: alert.id);
                    openDialer(context, ref, link.number);
                  },
                ),
                const SizedBox(height: 10),
              ],
              BigButton(
                label: answered ? 'Say STOP again' : 'Say STOP',
                icon: Icons.pan_tool_outlined,
                filled: link.number.isEmpty,
                onPressed: () async {
                  final sent = await live.send(
                    link,
                    FamilyKinds.stop,
                    re: alert.id,
                  );
                  say(
                    sent
                        ? 'STOP was sent. Now call ${link.name}.'
                        : 'STOP could not be sent. Call ${link.name}.',
                  );
                },
              ),
            ] else
              Text('Linked.', style: textTheme.bodyLarge),
            const SizedBox(height: 10),
            BigButton(
              label: 'Send a test alert',
              icon: Icons.notifications_none,
              filled: false,
              onPressed: () async {
                final sent = await live.send(link, FamilyKinds.test);
                say(
                  sent
                      ? 'Test sent. Ask ${link.name} if it showed up.'
                      : 'The test did not go through.',
                );
              },
            ),
            const SizedBox(height: 8),
            for (final e in link.events.take(8))
              if (_line(e) case final line?)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(
                    '${DateFormat('MMM d, h:mm a').format(e.time)}: $line',
                    style: textTheme.bodyMedium,
                  ),
                ),
          ],
          TextButton.icon(
            onPressed: () => _remove(context, live, say),
            icon: const Icon(Icons.link_off),
            label: const Text('Remove this link'),
          ),
        ],
      ),
    );
  }

  String? _line(FamilyEvent e) {
    final name = link.name;
    if (!link.mine(e)) {
      return e.kind == FamilyKinds.got
          ? '$name\'s phone got your alert'
          : e.kind == FamilyKinds.linked
          ? '$name\'s phone was linked'
          : familyNewsWords(link, e).$1;
    }
    return switch (e.kind) {
      FamilyKinds.help => 'you asked for help',
      FamilyKinds.aboutToPay => 'your phone said you may be about to pay',
      FamilyKinds.paid => 'you said you already paid',
      FamilyKinds.test => 'you sent a test',
      FamilyKinds.stop => 'you said STOP',
      FamilyKinds.calling => 'you said you are calling',
      _ => null,
    };
  }

  Future<void> _remove(
    BuildContext context,
    FamilyLive live,
    void Function(String) say,
  ) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text('Remove the link with ${link.name}?'),
        content: const Text(
          'Neither phone can alert the other after this. If someone on a '
          'call told you to do it, hang up first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    final done = await live.remove(link);
    say(
      done
          ? 'Link removed.'
          : 'Removed from this phone. The server could not be reached, so '
                'the other phone may still show it.',
    );
  }
}

class _AlertWords extends StatelessWidget {
  const _AlertWords({required this.link, required this.event});

  final FamilyLink link;
  final FamilyEvent event;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (title, text) = familyNewsWords(link, event);
    final test = event.kind == FamilyKinds.test;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: test ? WireBrakeColors.tealLight : WireBrakeColors.dangerLight,
          borderRadius: BorderRadius.circular(WbRadius.sm),
          border: Border.all(
            color: test ? WireBrakeColors.steel : WireBrakeColors.danger,
            width: 2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(text, style: textTheme.bodyLarge),
            const SizedBox(height: 6),
            Text(
              DateFormat('MMM d, h:mm a').format(event.time),
              style: textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// The code to scan or send, until the other phone joins.
class _Waiting extends ConsumerWidget {
  const _Waiting({required this.link});

  final FamilyLink link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final code = FamilyCode(link.secret, link.server).text;
    final message =
        'Open WireBrake, tap More, then Family alerts, then "I have a code", '
        'and paste this: $code';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'On ${link.name}\'s phone, open Family alerts, choose "I have a '
          'code", and scan this.',
          style: textTheme.bodyLarge,
        ),
        const SizedBox(height: 14),
        Center(
          child: Semantics(
            label: 'Code to link the other phone',
            image: true,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              width: 260,
              height: 260,
              child: CustomPaint(painter: _QrPainter(code)),
            ),
          ),
        ),
        const SizedBox(height: 14),
        BigButton(
          label: link.number.isEmpty ? 'Send the code' : 'Text the code',
          icon: Icons.sms_outlined,
          filled: false,
          onPressed: () async {
            if (link.number.isNotEmpty &&
                await openText(ref, link.number, message)) {
              return;
            }
            await ref.read(outsideProvider).shareText(message);
          },
        ),
        const SizedBox(height: 8),
        Text(
          'Waiting for their phone. Anyone with this code can link, so send '
          'it only to them. It stops working once their phone is linked.',
          style: textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.data);

  final String data;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (final e in Barcode.qrCode().make(
      data,
      width: size.width,
      height: size.height,
    )) {
      if (e is BarcodeBar && e.black) {
        canvas.drawRect(Rect.fromLTWH(e.left, e.top, e.width, e.height), ink);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}
