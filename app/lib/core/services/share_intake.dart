import 'package:flutter/services.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// Receives text shared into WireBrake from other apps (Android
/// ACTION_SEND or ACTION_PROCESS_TEXT, text/plain). The native side is in MainActivity.kt.
/// No SMS or call-log permissions are involved: the user chooses to
/// share a message into the app.
class ShareIntake {
  ShareIntake([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel('com.wirebrake.app/share');

  final MethodChannel _channel;

  /// Text the app was launched with, if any.
  Future<String?> initialSharedText() async {
    try {
      final text = await _channel.invokeMethod<String>('getInitialSharedText');
      return _validText(text);
    } catch (_) {
      return null;
    }
  }

  /// Text shared while the app is already running.
  void onSharedText(void Function(String text) handler) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedText') {
        final text = _validText(call.arguments);
        if (text != null) handler(text);
      }
      return null;
    });
  }

  // Never silently drop a suffix that could contain the warning sign.
  static String? _validText(Object? value) {
    if (value is! String || value.length > ScamEngine.maxInputChars) {
      return null;
    }
    final text = value.trim();
    return text.isEmpty ? null : text;
  }

  void dispose() => _channel.setMethodCallHandler(null);
}
