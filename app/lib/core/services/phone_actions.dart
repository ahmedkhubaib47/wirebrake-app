import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import 'outside.dart';

/// Opens the dialer or texting app. Replaced in tests.
final uriOpenerProvider = Provider<Future<bool> Function(Uri uri)>(
  (ref) => ref.watch(outsideProvider).open,
);

/// Digits and a leading plus only: nothing else belongs in a phone link.
String cleanPhone(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  return raw.trimLeft().startsWith('+') ? '+$digits' : digits;
}

/// (404) 555-0123 for a U.S. number, otherwise as typed.
String showPhone(String raw) {
  final ten = normalizeUsNumber(raw);
  return ten == null ? raw.trim() : formatUsNumber(ten);
}

/// Opens the dialer with [phone] filled in. Never places the call.
/// True when the dialer opened, which is not the same as a call.
Future<bool> openDialer(
  BuildContext context,
  WidgetRef ref,
  String phone,
) async {
  final messenger = ScaffoldMessenger.of(context);
  if (await _open(ref, Uri(scheme: 'tel', path: cleanPhone(phone)))) {
    return true;
  }
  messenger.showSnackBar(
    SnackBar(content: Text('Dial ${showPhone(phone)} yourself.')),
  );
  return false;
}

/// Opens the texting app with [body] written. The user presses send.
Future<bool> openText(WidgetRef ref, String phone, String body) => _open(
  ref,
  Uri(
    scheme: 'sms',
    path: cleanPhone(phone),
    query: 'body=${Uri.encodeComponent(body)}',
  ),
);

Future<bool> _open(WidgetRef ref, Uri uri) async {
  try {
    return await ref.read(uriOpenerProvider)(uri);
  } catch (_) {
    // Never log the number or the message.
    return false;
  }
}
