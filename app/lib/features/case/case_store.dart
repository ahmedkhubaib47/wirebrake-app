import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/storage/storage.dart';

/// On-device storage for the case timeline.
///
/// This is the one place the app keeps message text, and only because
/// the user explicitly adds messages to a case: a timeline without the
/// messages is not useful. The messages live in secure storage as JSON,
/// are never uploaded, and the whole case can be deleted with one tap
/// (see [deleteCase]). The checker and conversation screens still store
/// nothing.
class CaseStore {
  CaseStore(this._vault);

  final SecureVault _vault;

  static const _key = 'case_messages_v1';

  /// All case messages, oldest first. Corrupt or missing data reads as
  /// an empty case rather than crashing.
  Future<List<CaseMessage>> load() async {
    final raw = await _vault.read(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final messages =
          decoded
              .map((e) => CaseMessage.fromJson(e as Map<String, dynamic>))
              .where((m) => m.text.trim().isNotEmpty)
              .toList()
            ..sort((a, b) => a.date.compareTo(b.date));
      return messages;
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<CaseMessage> messages) =>
      _vault.write(_key, jsonEncode(messages.map((m) => m.toJson()).toList()));

  /// Adds one message and returns the updated case, oldest first.
  Future<List<CaseMessage>> add(CaseMessage message) async {
    final messages = [...await load(), message]
      ..sort((a, b) => a.date.compareTo(b.date));
    await save(messages);
    return messages;
  }

  /// Removes the message at [index] in date order.
  Future<List<CaseMessage>> removeAt(int index) async {
    final messages = await load();
    if (index < 0 || index >= messages.length) return messages;
    messages.removeAt(index);
    await save(messages);
    return messages;
  }

  /// Deletes the whole case from the device.
  Future<void> deleteCase() => _vault.delete(_key);
}

final caseStoreProvider = Provider<CaseStore>(
  (ref) => CaseStore(ref.watch(vaultProvider)),
);
