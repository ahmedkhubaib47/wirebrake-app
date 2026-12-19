/// QR content preview (v1.0): classify decoded QR text locally and
/// neutralize it. Never fetch, open, call, join a network, or start a
/// payment. A code that decodes is not thereby genuine.
library;

class QrPreview {
  const QrPreview({required this.kind, required this.display, required this.flags});
  final String kind;
  final String display;
  final List<String> flags;
}

QrPreview previewQrContent(String raw) {
  final text = raw.trim();
  final flags = <String>[];
  String kind = 'text';
  var display = text;
  final lower = text.toLowerCase();
  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    kind = 'website link';
    final uri = Uri.tryParse(text);
    final host = uri?.host ?? '';
    display = host.isEmpty ? 'Unrecognized link' : 'Website: $host';
    if (host.contains('xn--')) flags.add('The address uses look-alike characters.');
    if (RegExp(r'^\d+\.\d+\.\d+\.\d+$').hasMatch(host)) {
      flags.add('The address is a raw number, not a named website.');
    }
    flags.add('WireBrake will not open this link.');
  } else if (lower.startsWith('wifi:')) {
    kind = 'Wi-Fi network';
    display = 'Wi-Fi join request (not joined)';
    flags.add('Joining an unknown network can expose your traffic.');
  } else if (lower.startsWith('tel:') || lower.startsWith('sms:')) {
    kind = 'phone or text';
    display = 'Phone/text request (not started)';
  } else if (lower.contains('pay') || lower.startsWith('bitcoin:') ||
      lower.startsWith('ethereum:')) {
    kind = 'payment instruction';
    display = 'Payment instruction (treated as untrusted)';
    flags.add('Check in the Payment Brake before paying anyone.');
  }
  if (text.length > 500) flags.add('Unusually long code content.');
  return QrPreview(kind: kind, display: display, flags: flags);
}
