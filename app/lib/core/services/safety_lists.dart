import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import 'device_service.dart';

/// Public half of the key that signs the safety lists: base64 of the
/// X.509 public key printed by `tools/safety_pack/make_key.py`.
///
/// Empty means no update is ever accepted and the lists built into the
/// app are used. The private half must never be in this repository. See
/// docs/safety-lists.md.
const safetyListsPublicKey = String.fromEnvironment('WIREBRAKE_LISTS_KEY');

/// Fixed address. The request carries nothing about the user or what
/// they checked.
const safetyListsUrl = String.fromEnvironment(
  'WIREBRAKE_LISTS_URL',
  defaultValue:
      'https://raw.githubusercontent.com/ahmedkhubaib47/wirebrake-app/data-pack/',
);

enum ListsUpdate { updated, current, failed, notSetUp }

/// Lists shipped inside the app.
Future<SafetyPack> loadBuiltInLists() async {
  try {
    final raw = await rootBundle.loadString('assets/safety_pack.json');
    return SafetyPack.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {
    return SafetyPack.empty;
  }
}

/// Downloads, verifies, and stores the published complaint lists. Any
/// doubt keeps the lists already on the phone.
class SafetyLists {
  SafetyLists({
    this.device = const DeviceService(),
    this.publicKey = safetyListsPublicKey,
    this.baseUrl = safetyListsUrl,
    Future<Uint8List?> Function(Uri url, int maxBytes)? download,
  }) : _download = download ?? _get;

  final DeviceService device;
  final String publicKey;
  final String baseUrl;
  final Future<Uint8List?> Function(Uri url, int maxBytes) _download;

  static const _maxPack = 8 * 1024 * 1024;
  static const _maxSignature = 1024;

  bool get isSetUp => publicKey.isNotEmpty;

  Uint8List get _key {
    try {
      return base64Decode(publicKey);
    } on FormatException {
      return Uint8List(0);
    }
  }

  /// [builtIn] plus the last verified download, if there is one.
  Future<SafetyPack> load(SafetyPack builtIn) async {
    if (!isSetUp) return builtIn;
    final raw = await device.loadPack(_key);
    if (raw == null) return builtIn;
    try {
      final saved = SafetyPack.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      return builtIn.mergedWith(saved);
    } catch (_) {
      return builtIn;
    }
  }

  /// Returns what happened and, when updated, the new lists.
  Future<(ListsUpdate, SafetyPack?)> update({
    required SafetyPack builtIn,
    required SafetyPack current,
  }) async {
    if (!isSetUp) return (ListsUpdate.notSetUp, null);
    final base = Uri.tryParse(baseUrl);
    if (base == null || base.scheme != 'https') {
      return (ListsUpdate.failed, null);
    }
    try {
      final signature = await _download(
        base.resolve('pack.sig'),
        _maxSignature,
      );
      final bytes = await _download(base.resolve('pack.json'), _maxPack);
      if (signature == null || bytes == null) {
        return (ListsUpdate.failed, null);
      }
      final pack = SafetyPack.fromJson(
        jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
      );
      // Never go back to an older list, even a correctly signed one.
      if (!current.isOlderThan(pack)) return (ListsUpdate.current, null);
      final saved = await device.savePack(
        pack: bytes,
        signature: signature,
        key: _key,
        numbers: pack.reportedNumbers.keys.toList(),
      );
      if (!saved) return (ListsUpdate.failed, null);
      return (ListsUpdate.updated, builtIn.mergedWith(pack));
    } catch (_) {
      return (ListsUpdate.failed, null);
    }
  }

  static Future<Uint8List?> _get(Uri url, int maxBytes) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(url);
      request.followRedirects = false;
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode != 200) return null;
      final out = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 20))) {
        out.add(chunk);
        if (out.length > maxBytes) return null;
      }
      return out.takeBytes();
    } finally {
      client.close(force: true);
    }
  }
}
