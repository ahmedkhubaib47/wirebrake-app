import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';
import '../../core/services/counters.dart';
import '../../core/services/device_service.dart';
import '../../core/services/outside.dart';
import '../../core/storage/storage.dart';
import '../cases/case_book.dart';

/// Tells the user what a real tap would have opened.
typedef PracticeNotice = Future<void> Function(String title, String text);

/// A separate copy of the app's state for one practice story.
///
/// It shares nothing with the real app: storage is in memory, the phone
/// checks are pretend, and nothing can open the dialer, send a text, reach
/// the internet, or copy to the clipboard. It ends when the story closes.
ProviderContainer practiceWorld(
  PracticeScenario story, {
  required PracticeNotice notice,
  bool checkersOff = false,
}) {
  final store = LocalStore(_MemoryPrefs());
  final empty = story.id == 'nothing_set_up';
  final device = DeviceService(
    _PracticeChannel({'onCall': story.onCall, 'setReminder': !empty}),
  );
  return ProviderContainer(
    overrides: [
      localStoreProvider.overrideWithValue(store),
      vaultProvider.overrideWithValue(MemoryVault()),
      startingCaseProvider.overrideWithValue(story.seed?.call()),
      deviceServiceProvider.overrideWithValue(device),
      outsideProvider.overrideWithValue(PracticeOutside(notice)),
      if (checkersOff) engineProvider.overrideWithValue(NoEngine()),
      counterServiceProvider.overrideWithValue(
        CounterService(sender: (_, _) async {}),
      ),
      if (!empty) ...[
        contactsProvider.overrideWith(_PracticePeople.new),
        banksProvider.overrideWith(_PracticeBank.new),
      ],
    ],
  );
}

/// 555-01xx numbers are set aside for stories.
class _PracticePeople extends ContactsNotifier {
  @override
  List<TrustedContact> build() => [
    const TrustedContact(
      id: 'p1',
      name: 'Jo',
      relationship: 'friend',
      phone: '404-555-0101',
    ),
  ];
}

class _PracticeBank extends BanksNotifier {
  @override
  List<SavedBank> build() => [
    SavedBank(
      id: 'b1',
      name: 'First Example Bank',
      phone: '4045550142',
      savedAt: DateTime(2026),
    ),
  ];
}

/// Every checker switched off: any use of it fails.
class NoEngine extends ScamEngine {
  @override
  AnalysisResult analyze(String text, {double? amountUsd}) =>
      throw StateError('No checker');
}

class PracticeOutside extends Outside {
  const PracticeOutside(this.notice);

  final PracticeNotice notice;

  @override
  Future<bool> open(Uri uri) async {
    final number = uri.path;
    await switch (uri.scheme) {
      'tel' => notice(
        'Your phone’s dialer would open',
        '${number.isEmpty ? 'You would type the number.' : 'It would show $number.'} '
            'You would press call yourself.',
      ),
      'sms' => notice(
        'Your texting app would open',
        'It would say: “${uri.queryParameters['body'] ?? ''}” '
            'You would press send yourself.',
      ),
      _ => notice('A web page would open', uri.host),
    };
    return true;
  }

  @override
  Future<ShareResultStatus> chooseApp(String note, Rect origin) async {
    await notice('You would choose an app', note);
    return ShareResultStatus.dismissed;
  }

  @override
  Future<void> shareText(String text, {String? subject}) =>
      notice('You would choose where to share it', text);

  @override
  Future<void> shareFile(
    Uint8List bytes, {
    required String name,
    required String type,
    String? subject,
  }) => notice('You would choose where to share it', name);

  @override
  Future<void> printPdf(Future<Uint8List> Function() make, String name) =>
      notice('Your printer would open', name);

  @override
  Future<void> copy(String text) => notice('This would be copied', text);
}

class _PracticeChannel extends MethodChannel {
  _PracticeChannel(this._answers) : super('com.wirebrake.app/practice');

  final Map<String, Object?> _answers;

  @override
  Future<T?> invokeMethod<T>(String method, [Object? arguments]) async =>
      _answers[method] as T?;
}

class _MemoryPrefs implements SharedPreferences {
  final _values = <String, Object>{};

  @override
  String? getString(String key) => _values[key] as String?;

  @override
  Future<bool> setString(String key, String value) async {
    _values[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    _values.remove(key);
    return true;
  }

  @override
  Future<bool> clear() async {
    _values.clear();
    return true;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}
