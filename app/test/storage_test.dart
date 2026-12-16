import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wirebrake/core/storage/storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<LocalStore> freshStore() async {
    SharedPreferences.setMockInitialValues({});
    return LocalStore(await SharedPreferences.getInstance());
  }

  test('settings default to privacy-first values', () async {
    final store = await freshStore();
    final settings = store.loadSettings();
    expect(settings.elderMode, isFalse);
    expect(settings.storeVerdicts, isFalse);
    expect(settings.backendEnabled, isFalse);
    expect(settings.backendUrl, isEmpty);
  });

  test('settings round-trip through storage', () async {
    final store = await freshStore();
    await store.saveSettings(
      const AppSettings(
        elderMode: true,
        storeVerdicts: true,
        backendEnabled: true,
        backendUrl: 'https://example.org',
      ),
    );
    final loaded = store.loadSettings();
    expect(loaded.elderMode, isTrue);
    expect(loaded.storeVerdicts, isTrue);
    expect(loaded.backendEnabled, isTrue);
    expect(loaded.backendUrl, 'https://example.org');
  });

  test('contacts round-trip and can be removed', () async {
    final store = await freshStore();
    expect(store.loadContacts(), isEmpty);
    await store.saveContacts(const [
      TrustedContact(
        id: '1',
        name: 'Sara',
        phone: '4045550123',
        relationship: 'daughter',
      ),
    ]);
    final loaded = store.loadContacts();
    expect(loaded.single.name, 'Sara');
    expect(loaded.single.relationship, 'daughter');
    await store.saveContacts([]);
    expect(store.loadContacts(), isEmpty);
  });

  test('alert history stores level and time only', () async {
    final store = await freshStore();
    await store.saveAlerts([
      AlertRecord(
        at: DateTime(2026, 12, 16, 10),
        level: 'danger',
        contactName: 'Sara',
      ),
    ]);
    final loaded = store.loadAlerts();
    expect(loaded.single.level, 'danger');
    expect(loaded.single.contactName, 'Sara');
    expect(loaded.single.at, DateTime(2026, 12, 16, 10));
  });

  test('verdict records keep level, score, date - no text field', () async {
    final store = await freshStore();
    await store.saveVerdicts([
      VerdictRecord(
        at: DateTime(2026, 12, 16),
        level: 'suspicious',
        score: 0.5,
      ),
    ]);
    final loaded = store.loadVerdicts();
    expect(loaded.single.level, 'suspicious');
    expect(loaded.single.score, 0.5);
    expect(loaded.single.toJson().keys, containsAll(['at', 'level', 'score']));
    expect(loaded.single.toJson().length, 3);
  });

  test('deleteAll clears local storage', () async {
    final store = await freshStore();
    await store.saveSettings(const AppSettings(elderMode: true));
    await store.deleteAll();
    expect(store.loadSettings().elderMode, isFalse);
  });

  test('memory vault behaves like secure storage', () async {
    final vault = MemoryVault();
    expect(await vault.read(VaultKeys.safeWordPhrase), isNull);
    await vault.write(VaultKeys.safeWordPhrase, 'purple mailbox');
    expect(await vault.read(VaultKeys.safeWordPhrase), 'purple mailbox');
    await vault.delete(VaultKeys.safeWordPhrase);
    expect(await vault.read(VaultKeys.safeWordPhrase), isNull);
    await vault.write('a', '1');
    await vault.deleteAll();
    expect(await vault.read('a'), isNull);
  });

  test('corrupt stored JSON falls back to defaults', () async {
    SharedPreferences.setMockInitialValues({
      'settings': 'not json',
      'contacts': 'also not json',
    });
    final store = LocalStore(await SharedPreferences.getInstance());
    expect(store.loadSettings().elderMode, isFalse);
    expect(store.loadContacts(), isEmpty);
  });
}
