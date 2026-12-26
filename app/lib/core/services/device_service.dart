import 'package:flutter/services.dart';

import 'family_link.dart';

/// An app found on this phone, for the screen-control check.
class DeviceApp {
  const DeviceApp({required this.package, required this.label});

  final String package;
  final String label;

  static List<DeviceApp> listFrom(Object? raw) => [
    if (raw is List)
      for (final item in raw)
        if (item is Map && item['package'] is String)
          DeviceApp(
            package: item['package'] as String,
            label: item['label'] as String? ?? item['package'] as String,
          ),
  ];
}

class RemoteControlReport {
  const RemoteControlReport({
    this.apps = const [],
    this.accessibility = const [],
  });

  /// Known screen-control apps that are installed.
  final List<DeviceApp> apps;

  /// Apps from outside the system that may read and press the screen.
  final List<DeviceApp> accessibility;

  bool get isEmpty => apps.isEmpty && accessibility.isEmpty;
}

enum CallWarnings { on, off, muted, unavailable }

/// Phone checks and tools. The native side is DeviceBridge.kt. On iPhone,
/// in tests, or on any error every method returns its "not available"
/// value: these are extras, and the app must work without them.
class DeviceService {
  const DeviceService([
    this._channel = const MethodChannel('com.wirebrake.app/device'),
  ]);

  final MethodChannel _channel;

  Future<T?> _ask<T>(String method, [Map<String, Object?>? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<bool> onCall() async => await _ask<bool>('onCall') ?? false;

  /// Null when this phone cannot be checked.
  Future<RemoteControlReport?> remoteControl() async {
    final raw = await _ask<Map<Object?, Object?>>('remoteControl');
    if (raw == null) return null;
    return RemoteControlReport(
      apps: DeviceApp.listFrom(raw['apps']),
      accessibility: DeviceApp.listFrom(raw['accessibility']),
    );
  }

  Future<bool> openAppInfo(String package) async =>
      await _ask<bool>('openAppInfo', {'package': package}) ?? false;

  Future<bool> openAccessibility() async =>
      await _ask<bool>('openAccessibility') ?? false;

  static CallWarnings _warnings(String? raw) =>
      CallWarnings.values.where((v) => v.name == raw).firstOrNull ??
      CallWarnings.unavailable;

  Future<CallWarnings> callWarnings() async =>
      _warnings(await _ask<String>('callWarnings'));

  Future<CallWarnings> enableCallWarnings() async =>
      _warnings(await _ask<String>('enableCallWarnings'));

  Future<bool> openCallSettings() async =>
      await _ask<bool>('openCallSettings') ?? false;

  /// Blocks screenshots and screen sharing of the current screen.
  Future<void> secureScreen(bool on) => _ask<void>('secureScreen', {'on': on});

  /// The QR code's contents, or null when closed or not available.
  Future<String?> scanQr() => _ask<String>('scanQr');

  /// Words in a picture the user picks. Null: nothing picked or not
  /// available. Empty: no words found.
  Future<String?> readPicture() => _ask<String>('readPicture');

  /// Words from several pictures, in the order chosen. Same results as
  /// [readPicture].
  Future<String?> readPictures() => _ask<String>('readPictures');

  /// Offers the "Help me now" button for the phone's home screen. False
  /// when this phone cannot.
  Future<bool> offerWidget() async => await _ask<bool>('offerWidget') ?? false;

  /// Offers the "Help me now" tile for quick settings. False when this
  /// phone cannot.
  Future<bool> offerTile() async => await _ask<bool>('offerTile') ?? false;

  /// Shows a private reminder at [at]. Its text never mentions money, a
  /// name, or a case. False when notifications are off; null when this
  /// phone cannot remind.
  Future<bool?> setReminder(String id, DateTime at) =>
      _ask<bool>('setReminder', {'id': id, 'at': at.millisecondsSinceEpoch});

  Future<void> cancelReminder(String id) =>
      _ask<void>('cancelReminder', {'id': id});

  /// Deletes copies made for sharing or printing.
  Future<void> clearShared() => _ask<void>('clearShared');

  Future<void> cancelReminders() => _ask<void>('cancelReminders');

  /// Gives Android the links to check while the app is closed. An empty
  /// list stops the check. True when alerts can be shown; null when this
  /// phone cannot check in the background.
  Future<bool?> watchFamily(List<FamilyLink> links) =>
      _ask<bool>('familyWatch', {
        'links': [
          for (final link in links)
            {
              'secret': link.secret,
              'server': link.server,
              'phone': link.phone,
              'name': link.name,
              'number': link.number,
            },
        ],
      });

  /// Where the server can wake this phone. Null without Firebase.
  Future<String?> familyPushAddress() => _ask<String>('familyPush');

  /// Screens Android may ask for while the app is open.
  static const openableRoutes = {
    '/help',
    '/brake',
    '/before',
    '/recovery',
    '/paid',
    '/family-live',
    '/cases',
  };

  void onOpenRoute(void Function(String route)? handler) {
    _channel.setMethodCallHandler(
      handler == null
          ? null
          : (call) async {
              final route = call.arguments;
              if (call.method == 'openRoute' &&
                  route is String &&
                  openableRoutes.contains(route)) {
                handler(route);
              }
              return null;
            },
    );
  }

  /// The last saved safety lists, only if the signature still verifies.
  Future<String?> loadPack(Uint8List key) =>
      _ask<String>('loadPack', {'key': key});

  /// Saves the lists. False when the signature does not verify.
  Future<bool> savePack({
    required Uint8List pack,
    required Uint8List signature,
    required Uint8List key,
    required List<String> numbers,
  }) async =>
      await _ask<bool>('savePack', {
        'pack': pack,
        'signature': signature,
        'key': key,
        'numbers': numbers,
      }) ??
      false;

  Future<void> clearPack() => _ask<void>('clearPack');
}
