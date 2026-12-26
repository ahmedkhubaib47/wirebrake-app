import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Everything that can leave WireBrake goes through here: the dialer, the
/// texting app, web pages, sharing, printing, and the clipboard. Practice
/// mode replaces it, so practice can never call, send, or open anything.
class Outside {
  const Outside();

  /// True when another app opened. That is all it means: not that a call
  /// was made or a message sent.
  Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(
        uri,
        mode: uri.scheme == 'https'
            ? LaunchMode.externalApplication
            : LaunchMode.platformDefault,
      );
    } catch (_) {
      // Never log the address: it can hold a phone number or a message.
      return false;
    }
  }

  /// Offers the user's own apps for [note]. They choose and press send.
  Future<ShareResultStatus> chooseApp(String note, Rect origin) async =>
      (await Share.share(note, sharePositionOrigin: origin)).status;

  Future<void> shareText(String text, {String? subject}) =>
      Share.share(text, subject: subject);

  Future<void> shareFile(
    Uint8List bytes, {
    required String name,
    required String type,
    String? subject,
  }) => Share.shareXFiles([
    XFile.fromData(bytes, name: name, mimeType: type),
  ], subject: subject);

  Future<void> printPdf(Future<Uint8List> Function() make, String name) =>
      Printing.layoutPdf(onLayout: (_) => make(), name: name);

  Future<void> copy(String text) =>
      Clipboard.setData(ClipboardData(text: text));
}

final outsideProvider = Provider<Outside>((ref) => const Outside());
