import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';
import '../../app/providers.dart';
import '../../core/widgets/common.dart';
import '../protection/check_result_view.dart';

/// QR preview (v1.0; camera in v3): scan a code, or paste its text, to
/// see what it asks for.
/// WireBrake never opens, calls, joins, or pays from a code.
class QrPreviewScreen extends ConsumerStatefulWidget {
  const QrPreviewScreen({super.key});
  @override
  ConsumerState<QrPreviewScreen> createState() => _State();
}

class _State extends ConsumerState<QrPreviewScreen> {
  final _controller = TextEditingController();
  QrPreview? _preview;
  CheckResult? _link;

  void _show() {
    final text = _controller.text.trim();
    setState(() {
      _preview = previewQrContent(text);
      _link = _preview!.kind == 'website link'
          ? LinkChecker(pack: ref.read(safetyPackProvider)).check(text)
          : null;
    });
  }

  Future<void> _scan() async {
    final text = await ref.read(deviceServiceProvider).scanQr();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No code was scanned.')));
      return;
    }
    _controller.text = text;
    _show();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Check a QR code')),
      body: ListView(
        cacheExtent: 10000,
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Scan the code, or paste what it contains. A code that scans is '
            'not proof it is genuine. WireBrake will not open links, '
            'join networks, call numbers, or start payments.',
            style: TextStyle(fontSize: 21, height: 1.4),
          ),
          const SizedBox(height: 16),
          if (Theme.of(context).platform == TargetPlatform.android) ...[
            BigButton(
              label: 'Scan with the camera',
              icon: Icons.photo_camera_outlined,
              onPressed: _scan,
            ),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _controller,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'QR code contents'),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Preview safely',
            icon: Icons.qr_code_scanner,
            onPressed: _show,
          ),
          if (_preview != null) ...[
            const SizedBox(height: 16),
            SectionCard(
              title: _preview!.kind,
              icon: Icons.info_outline,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_preview!.display, style: const TextStyle(fontSize: 21)),
                  for (final f in _preview!.flags) Text('• $f'),
                ],
              ),
            ),
            if (_link != null && _link!.subject.isNotEmpty) ...[
              CheckResultView(result: _link!),
              const SizedBox(height: 12),
            ],
            BigButton(
              label: "I'm about to pay",
              icon: Icons.pan_tool_outlined,
              onPressed: () => context.push('/brake'),
            ),
          ],
        ],
      ),
    );
  }
}
