import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../core/services/counters.dart';
import '../core/services/device_service.dart';
import '../core/services/engine_service.dart';
import '../core/services/explain_service.dart';
import '../core/services/safety_lists.dart';
import '../core/services/speech_service.dart';
import '../core/storage/storage.dart';

/// Overridden in main() once shared_preferences is ready, and in tests.
final localStoreProvider = Provider<LocalStore>(
  (ref) => throw UnimplementedError('localStoreProvider must be overridden'),
);

/// Secure storage for the safe word and backend API key.
final vaultProvider = Provider<SecureVault>((ref) => DeviceSecureVault());

/// The on-device detection engine. Overridden in main() after the ML
/// weights asset is loaded (or found missing); defaults to rules-only.
final engineProvider = Provider<ScamEngine>((ref) => ScamEngine());

/// Phone checks and tools (Android only; quiet no-ops elsewhere).
final deviceServiceProvider = Provider<DeviceService>(
  (ref) => const DeviceService(),
);

final safetyListsProvider = Provider<SafetyLists>(
  (ref) => SafetyLists(device: ref.watch(deviceServiceProvider)),
);

/// Lists shipped with the app. Overridden in main() once loaded.
final builtInListsProvider = Provider<SafetyPack>((ref) => SafetyPack.empty);

/// Published complaint lists in use: built in, plus the last verified
/// download. Overridden with the saved copy at startup.
final safetyPackProvider = NotifierProvider<SafetyPackNotifier, SafetyPack>(
  SafetyPackNotifier.new,
);

class SafetyPackNotifier extends Notifier<SafetyPack> {
  @override
  SafetyPack build() => ref.watch(builtInListsProvider);

  /// Loads the saved copy, then updates if the user asked for that and it
  /// has not been tried today.
  Future<void> start({DateTime? now}) async {
    final lists = ref.read(safetyListsProvider);
    state = await lists.load(ref.read(builtInListsProvider));
    final settings = ref.read(settingsProvider);
    final today = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
    if (!settings.updateListsDaily || settings.listsCheckedOn == today) return;
    await ref
        .read(settingsProvider.notifier)
        .update(settings.copyWith(listsCheckedOn: today));
    await update();
  }

  Future<ListsUpdate> update() async {
    final (outcome, pack) = await ref
        .read(safetyListsProvider)
        .update(builtIn: ref.read(builtInListsProvider), current: state);
    if (pack != null) state = pack;
    return outcome;
  }

  Future<void> reset() async {
    await ref.read(deviceServiceProvider).clearPack();
    state = ref.read(builtInListsProvider);
  }
}

final backendClientProvider = Provider<BackendClient>((ref) => BackendClient());

/// Anonymous counters (opt-in, off by default). Fire-and-forget.
final counterServiceProvider = Provider<CounterService>(
  (ref) => CounterService(),
);

/// "Explain this to me": on-device model when available and validated,
/// template explanation otherwise. The verdict is never the model's.
final explainServiceProvider = Provider<ExplainService>(
  (ref) => OnDeviceExplainer(),
);

final speechServiceProvider = Provider<SpeechService>(
  (ref) => FlutterTtsSpeechService(),
);

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(localStoreProvider).loadSettings();

  Future<void> update(AppSettings settings) async {
    state = settings;
    await ref.read(localStoreProvider).saveSettings(settings);
  }

  Future<void> setElderMode(bool value) =>
      update(state.copyWith(elderMode: value));

  Future<void> setStoreVerdicts(bool value) =>
      update(state.copyWith(storeVerdicts: value));

  Future<void> setBackend({bool? enabled, String? url}) =>
      update(state.copyWith(backendEnabled: enabled, backendUrl: url));

  Future<void> setUpdateLists(bool value) =>
      update(state.copyWith(updateListsDaily: value));

  Future<void> setCounters({bool? share, String? url}) => update(
    state.copyWith(shareAnonymousCounts: share, countersBackendUrl: url),
  );

  void reset() => state = const AppSettings();
}

final contactsProvider =
    NotifierProvider<ContactsNotifier, List<TrustedContact>>(
      ContactsNotifier.new,
    );

class ContactsNotifier extends Notifier<List<TrustedContact>> {
  @override
  List<TrustedContact> build() => ref.watch(localStoreProvider).loadContacts();

  Future<void> add(TrustedContact contact) async {
    state = [...state, contact];
    await ref.read(localStoreProvider).saveContacts(state);
  }

  Future<void> remove(String id) async {
    state = state.where((c) => c.id != id).toList();
    await ref.read(localStoreProvider).saveContacts(state);
  }

  void reset() => state = [];
}

final banksProvider = NotifierProvider<BanksNotifier, List<SavedBank>>(
  BanksNotifier.new,
);

class BanksNotifier extends Notifier<List<SavedBank>> {
  @override
  List<SavedBank> build() => ref.watch(localStoreProvider).loadBanks();

  Future<void> add(SavedBank bank) async {
    state = [...state, bank];
    await ref.read(localStoreProvider).saveBanks(state);
  }

  Future<void> remove(String id) async {
    state = state.where((b) => b.id != id).toList();
    await ref.read(localStoreProvider).saveBanks(state);
  }

  void reset() => state = [];
}

final alertsProvider = NotifierProvider<AlertsNotifier, List<AlertRecord>>(
  AlertsNotifier.new,
);

class AlertsNotifier extends Notifier<List<AlertRecord>> {
  @override
  List<AlertRecord> build() => ref.watch(localStoreProvider).loadAlerts();

  Future<void> record(AlertRecord alert) async {
    state = [alert, ...state];
    await ref.read(localStoreProvider).saveAlerts(state);
  }

  void reset() => state = [];
}

final verdictsProvider =
    NotifierProvider<VerdictsNotifier, List<VerdictRecord>>(
      VerdictsNotifier.new,
    );

class VerdictsNotifier extends Notifier<List<VerdictRecord>> {
  @override
  List<VerdictRecord> build() => ref.watch(localStoreProvider).loadVerdicts();

  /// Keeps only level, score and date. The checked text is never stored.
  Future<void> record(AnalysisResult result) async {
    final record = VerdictRecord(
      at: DateTime.now(),
      level: result.level.name,
      score: result.score,
    );
    state = [record, ...state].take(100).toList();
    await ref.read(localStoreProvider).saveVerdicts(state);
  }

  void reset() => state = [];
}

/// Whether a family safe word has been set up. Never exposes the word
/// itself to the widget tree beyond the safe-word screens.
final safeWordSetProvider = FutureProvider<bool>((ref) async {
  final phrase = await ref.watch(vaultProvider).read(VaultKeys.safeWordPhrase);
  return phrase != null && phrase.isNotEmpty;
});
