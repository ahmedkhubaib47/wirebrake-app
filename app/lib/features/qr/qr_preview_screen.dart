import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';
import '../../core/widgets/common.dart';

/// QR preview (v1.0): paste decoded QR text to see what it asks for.
/// WireBrake never opens, calls, joins, or pays from a code.
class QrPreviewScreen extends StatefulWidget {
  const QrPreviewScreen({super.key});
  @override
  State<QrPreviewScreen> createState() => _State();
}

class _State extends State<QrPreviewScreen> {
  final _controller = TextEditingController();
  QrPreview? _preview;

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
            'Paste what the code contains. A code that scans is not '
            'proof it is genuine. WireBrake will not open links, '
            'join networks, call numbers, or start payments.',
            style: TextStyle(fontSize: 21, height: 1.4),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'QR code contents'),
          ),
          const SizedBox(height: 12),
          BigButton(
            label: 'Preview safely',
            icon: Icons.qr_code_scanner,
            onPressed: () => setState(
              () => _preview = previewQrContent(_controller.text),
            ),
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
