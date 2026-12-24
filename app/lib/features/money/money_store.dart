import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/storage/storage.dart';

/// What the user typed into the money tracker. Encrypted on this phone,
/// never uploaded, and removed by "Delete all my data".
class MoneyStore {
  MoneyStore(this._vault);

  final SecureVault _vault;

  static const _key = 'money_tracks_v1';

  Future<List<MoneyTrack>> load() async {
    try {
      final raw = await _vault.read(_key);
      if (raw == null) return [];
      return [
        for (final item in jsonDecode(raw) as List) ?MoneyTrack.fromJson(item),
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<MoneyTrack> tracks) => _vault.write(
    _key,
    jsonEncode([for (final track in tracks) track.toJson()]),
  );
}

final moneyStoreProvider = Provider<MoneyStore>(
  (ref) => MoneyStore(ref.watch(vaultProvider)),
);
