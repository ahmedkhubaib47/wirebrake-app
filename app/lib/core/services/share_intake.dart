import 'package:flutter/services.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

/// Receives text shared into WireBrake from other apps (Android
/// ACTION_SEND, text/plain). The native side is in MainActivity.kt.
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
      return text == null ? null : ScamEngine.clampInput(text);
    } catch (_) {
      return null;
    }
  }

  /// Text shared while the app is already running.
  void onSharedText(void Function(String text) handler) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedText' && call.arguments is String) {
        handler(ScamEngine.clampInput(call.arguments as String));
      }
      return null;
    });
  }
}
