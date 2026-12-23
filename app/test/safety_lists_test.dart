import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/services/device_service.dart';
import 'package:wirebrake/core/services/safety_lists.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

class _FakeDevice extends DeviceService {
  _FakeDevice({this.accept = true});

  final bool accept;
  String? saved;
  List<String> numbers = [];

  @override
  Future<bool> savePack({
    required Uint8List pack,
    required Uint8List signature,
    required Uint8List key,
    required List<String> numbers,
  }) async {
    if (!accept) return false;
    saved = utf8.decode(pack);
    this.numbers = numbers;
    return true;
  }

  @override
  Future<String?> loadPack(Uint8List key) async => saved;
}

Uint8List _pack(String version) => utf8.encode(
  jsonEncode({
    'schema': 1,
    'version': version,
    'generated': '2026-12-23',
    'numbers': {'4045550123': 4},
    'platforms': <Object>[],
  }),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const builtIn = SafetyPack(
    version: '20261222',
    platforms: [ReportedPlatform(name: 'X', source: 'S')],
  );

  SafetyLists lists(
    DeviceService device, {
    Uint8List? pack,
    String key = 'AAAA',
    String url = 'https://lists.example/',
    List<Uri>? asked,
  }) => SafetyLists(
    device: device,
    publicKey: key,
    baseUrl: url,
    download: (uri, max) async {
      asked?.add(uri);
      return uri.path.endsWith('.sig') ? Uint8List(8) : pack;
    },
  );

  test('a newer verified list is added to the built-in one', () async {
    final device = _FakeDevice();
    final (outcome, pack) = await lists(
      device,
      pack: _pack('20261223'),
    ).update(builtIn: builtIn, current: builtIn);
    expect(outcome, ListsUpdate.updated);
    expect(pack!.reportedNumbers['4045550123'], 4);
    expect(pack.platforms.single.name, 'X');
    expect(device.numbers, ['4045550123']);
    final loaded = await lists(device).load(builtIn);
    expect(loaded.version, '20261223');
  });

  test('a list that fails the signature check changes nothing', () async {
    final (outcome, pack) = await lists(
      _FakeDevice(accept: false),
      pack: _pack('20261223'),
    ).update(builtIn: builtIn, current: builtIn);
    expect(outcome, ListsUpdate.failed);
    expect(pack, isNull);
  });

  test('older or equal lists are refused', () async {
    for (final version in ['20261221', '20261222']) {
      final device = _FakeDevice();
      final (outcome, _) = await lists(
        device,
        pack: _pack(version),
      ).update(builtIn: builtIn, current: builtIn);
      expect(outcome, ListsUpdate.current);
      expect(device.saved, isNull);
    }
  });

  test('no key: nothing is downloaded', () async {
    final asked = <Uri>[];
    final (outcome, _) = await lists(
      _FakeDevice(),
      key: '',
      asked: asked,
      pack: _pack('20261223'),
    ).update(builtIn: builtIn, current: builtIn);
    expect(outcome, ListsUpdate.notSetUp);
    expect(asked, isEmpty);
  });

  test('http, broken, and missing files fail closed', () async {
    for (final l in [
      lists(_FakeDevice(), url: 'http://lists.example/', pack: _pack('2')),
      lists(_FakeDevice(), pack: utf8.encode('<html>')),
      lists(_FakeDevice()),
    ]) {
      final (outcome, _) = await l.update(builtIn: builtIn, current: builtIn);
      expect(outcome, ListsUpdate.failed);
    }
  });

  test('without a native side every phone check is unavailable', () async {
    const device = DeviceService(MethodChannel('test/none'));
    expect(await device.onCall(), isFalse);
    expect(await device.remoteControl(), isNull);
    expect(await device.callWarnings(), CallWarnings.unavailable);
    expect(await device.scanQr(), isNull);
  });
}
