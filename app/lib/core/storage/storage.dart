import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// User settings. Stored locally in shared_preferences, except the backend
/// API key, which lives in secure storage (see [SecureVault]).
class AppSettings {
  const AppSettings({
    this.elderMode = false,
    this.storeVerdicts = false,
    this.backendEnabled = false,
    this.backendUrl = '',
    this.shareAnonymousCounts = false,
    this.countersBackendUrl = '',
    this.updateListsDaily = false,
    this.listsCheckedOn = '',
  });

  /// Bigger text, high contrast, larger touch targets.
  final bool elderMode;

  /// Opt-in: keep a list of past verdicts (risk level + date only, never
  /// the checked message). Off by default.
  final bool storeVerdicts;

  /// Opt-in: ask an optional backend for a second opinion. Off by default.
  final bool backendEnabled;
  final String backendUrl;

  /// Opt-in: send anonymous aggregate counters (event type, friction
  /// level, scam type, amount band, rail, outcome, versions, date) to
  /// the counters server below. Off by default; no message text, names,
  /// or exact amounts are ever sent.
  final bool shareAnonymousCounts;
  final String countersBackendUrl;

  /// Opt-in: download the public safety lists once a day. Off by default.
  final bool updateListsDaily;

  /// `YYYY-MM-DD` of the last daily download attempt.
  final String listsCheckedOn;

  AppSettings copyWith({
    bool? elderMode,
    bool? storeVerdicts,
    bool? backendEnabled,
    String? backendUrl,
    bool? shareAnonymousCounts,
    String? countersBackendUrl,
    bool? updateListsDaily,
    String? listsCheckedOn,
  }) {
    return AppSettings(
      elderMode: elderMode ?? this.elderMode,
      storeVerdicts: storeVerdicts ?? this.storeVerdicts,
      backendEnabled: backendEnabled ?? this.backendEnabled,
      backendUrl: backendUrl ?? this.backendUrl,
      shareAnonymousCounts: shareAnonymousCounts ?? this.shareAnonymousCounts,
      countersBackendUrl: countersBackendUrl ?? this.countersBackendUrl,
      updateListsDaily: updateListsDaily ?? this.updateListsDaily,
      listsCheckedOn: listsCheckedOn ?? this.listsCheckedOn,
    );
  }

  Map<String, dynamic> toJson() => {
    'elderMode': elderMode,
    'storeVerdicts': storeVerdicts,
    'backendEnabled': backendEnabled,
    'backendUrl': backendUrl,
    'shareAnonymousCounts': shareAnonymousCounts,
    'countersBackendUrl': countersBackendUrl,
    'updateListsDaily': updateListsDaily,
    'listsCheckedOn': listsCheckedOn,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    elderMode: json['elderMode'] as bool? ?? false,
    storeVerdicts: json['storeVerdicts'] as bool? ?? false,
    backendEnabled: json['backendEnabled'] as bool? ?? false,
    backendUrl: json['backendUrl'] as String? ?? '',
    shareAnonymousCounts: json['shareAnonymousCounts'] as bool? ?? false,
    countersBackendUrl: json['countersBackendUrl'] as String? ?? '',
    updateListsDaily: json['updateListsDaily'] as bool? ?? false,
    listsCheckedOn: json['listsCheckedOn'] as String? ?? '',
  );
}

/// A trusted family member or friend the user can alert. Local only;
/// contacts are never uploaded.
class TrustedContact {
  const TrustedContact({
    required this.id,
    required this.name,
    required this.phone,
    required this.relationship,
  });

  final String id;
  final String name;
  final String phone;
  final String relationship;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'relationship': relationship,
  };

  factory TrustedContact.fromJson(Map<String, dynamic> json) => TrustedContact(
    id: json['id'] as String,
    name: json['name'] as String,
    phone: json['phone'] as String,
    relationship: json['relationship'] as String? ?? '',
  );
}

/// The bank's own phone number, typed by the user from their card. Only a
/// name and a public phone number: never a card or account number.
class SavedBank {
  const SavedBank({
    required this.id,
    required this.name,
    required this.phone,
    this.savedAt,
  });

  final String id;
  final String name;

  /// Ten digits.
  final String phone;

  /// When the user typed it in from a card or statement. Null for numbers
  /// saved before 5.0.
  final DateTime? savedAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'savedAt': savedAt?.toIso8601String(),
  };

  factory SavedBank.fromJson(Map<String, dynamic> json) => SavedBank(
    id: json['id'] as String,
    name: json['name'] as String,
    phone: json['phone'] as String,
    savedAt: DateTime.tryParse(json['savedAt'] as String? ?? ''),
  );
}

/// Record that an alert was composed for a contact. Contains no message
/// content, only the risk level and time.
class AlertRecord {
  const AlertRecord({
    required this.at,
    required this.level,
    required this.contactName,
  });

  final DateTime at;
  final String level;
  final String contactName;

  Map<String, dynamic> toJson() => {
    'at': at.toIso8601String(),
    'level': level,
    'contactName': contactName,
  };

  factory AlertRecord.fromJson(Map<String, dynamic> json) => AlertRecord(
    at: DateTime.parse(json['at'] as String),
    level: json['level'] as String,
    contactName: json['contactName'] as String,
  );
}

/// A past verdict, kept only when the user opts in. Risk level, score and
/// date only; the checked text is never stored.
class VerdictRecord {
  const VerdictRecord({
    required this.at,
    required this.level,
    required this.score,
  });

  final DateTime at;
  final String level;
  final double score;

  Map<String, dynamic> toJson() => {
    'at': at.toIso8601String(),
    'level': level,
    'score': score,
  };

  factory VerdictRecord.fromJson(Map<String, dynamic> json) => VerdictRecord(
    at: DateTime.parse(json['at'] as String),
    level: json['level'] as String,
    score: (json['score'] as num).toDouble(),
  );
}

/// What the user decided at the brake: continued, stopped, or postponed.
/// Stored locally only (level, rail, amount band, date); never the
/// message and never the exact amount.
class BrakeOutcomeRecord {
  const BrakeOutcomeRecord({
    required this.at,
    required this.outcome,
    required this.frictionLevel,
    required this.rail,
    required this.amountBand,
  });

  final DateTime at;

  /// 'continued', 'stopped', or 'postponed'.
  final String outcome;
  final int frictionLevel;
  final String rail;
  final String amountBand;

  Map<String, dynamic> toJson() => {
    'at': at.toIso8601String(),
    'outcome': outcome,
    'frictionLevel': frictionLevel,
    'rail': rail,
    'amountBand': amountBand,
  };

  factory BrakeOutcomeRecord.fromJson(Map<String, dynamic> json) =>
      BrakeOutcomeRecord(
        at: DateTime.parse(json['at'] as String),
        outcome: json['outcome'] as String,
        frictionLevel: (json['frictionLevel'] as num?)?.toInt() ?? 0,
        rail: json['rail'] as String? ?? 'other',
        amountBand: json['amountBand'] as String? ?? 'unknown',
      );
}

/// Non-secret local storage backed by shared_preferences.
class LocalStore {
  LocalStore(this._prefs);

  final SharedPreferences _prefs;

  static const _settingsKey = 'settings';
  static const _contactsKey = 'contacts';
  static const _alertsKey = 'alerts';
  static const _verdictsKey = 'verdicts';
  static const _brakeOutcomesKey = 'brake_outcomes';
  static const _banksKey = 'banks';
  static const _recoveryKey = 'recovery_progress';

  AppSettings loadSettings() {
    final raw = _prefs.getString(_settingsKey);
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) =>
      _prefs.setString(_settingsKey, jsonEncode(settings.toJson()));

  List<TrustedContact> loadContacts() =>
      _loadList(_contactsKey, (json) => TrustedContact.fromJson(json));

  Future<void> saveContacts(List<TrustedContact> contacts) => _prefs.setString(
    _contactsKey,
    jsonEncode(contacts.map((c) => c.toJson()).toList()),
  );

  List<SavedBank> loadBanks() =>
      _loadList(_banksKey, (json) => SavedBank.fromJson(json));

  Future<void> saveBanks(List<SavedBank> banks) => _prefs.setString(
    _banksKey,
    jsonEncode(banks.map((b) => b.toJson()).toList()),
  );

  /// Where the user was in the recovery steps: how and when they paid,
  /// and which steps are done. No names or amounts.
  Map<String, dynamic>? loadRecovery() {
    try {
      final raw = _prefs.getString(_recoveryKey);
      return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveRecovery(Map<String, dynamic>? progress) async {
    if (progress == null) {
      await _prefs.remove(_recoveryKey);
    } else {
      await _prefs.setString(_recoveryKey, jsonEncode(progress));
    }
  }

  List<AlertRecord> loadAlerts() =>
      _loadList(_alertsKey, (json) => AlertRecord.fromJson(json));

  Future<void> saveAlerts(List<AlertRecord> alerts) => _prefs.setString(
    _alertsKey,
    jsonEncode(alerts.map((a) => a.toJson()).toList()),
  );

  List<VerdictRecord> loadVerdicts() =>
      _loadList(_verdictsKey, (json) => VerdictRecord.fromJson(json));

  Future<void> saveVerdicts(List<VerdictRecord> verdicts) => _prefs.setString(
    _verdictsKey,
    jsonEncode(verdicts.map((v) => v.toJson()).toList()),
  );

  List<BrakeOutcomeRecord> loadBrakeOutcomes() =>
      _loadList(_brakeOutcomesKey, (json) => BrakeOutcomeRecord.fromJson(json));

  Future<void> saveBrakeOutcomes(List<BrakeOutcomeRecord> outcomes) =>
      _prefs.setString(
        _brakeOutcomesKey,
        jsonEncode(outcomes.map((o) => o.toJson()).toList()),
      );

  Future<void> recordBrakeOutcome(BrakeOutcomeRecord outcome) async {
    final all = [outcome, ...loadBrakeOutcomes()].take(200).toList();
    await saveBrakeOutcomes(all);
  }

  List<T> _loadList<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((e) => fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> deleteAll() => _prefs.clear();
}

/// Secret storage. The family safe word and the optional backend API key
/// live here and nowhere else.
abstract class SecureVault {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<void> deleteAll();
}

class DeviceSecureVault implements SecureVault {
  DeviceSecureVault([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);

  @override
  Future<void> deleteAll() => _storage.deleteAll();
}

/// In-memory vault for tests and previews. Never used in the real app.
class MemoryVault implements SecureVault {
  MemoryVault([Map<String, String>? seed]) : _values = {...?seed};

  final Map<String, String> _values;

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }

  @override
  Future<void> deleteAll() async {
    _values.clear();
  }
}

/// Keys used in secure storage.
abstract final class VaultKeys {
  static const safeWordPhrase = 'safeword_phrase';
  static const safeWordWhoKnows = 'safeword_who_knows';
  static const backendApiKey = 'backend_api_key';
}
