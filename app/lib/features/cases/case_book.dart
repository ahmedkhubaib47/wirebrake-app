import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../app/providers.dart';

/// The one place case facts live. Every screen reads and changes the same
/// [CaseBookState.current] case, so nothing is typed twice.
///
/// A case starts as a temporary session in memory. It is written to the
/// phone's secure storage only after the user chooses to save it.
class CaseBookState {
  const CaseBookState({
    this.saved = const [],
    this.current,
    this.previous,
    this.loaded = false,
    this.saveFailed = false,
  });

  /// Newest change first.
  final List<CaseFile> saved;
  final CaseFile? current;

  /// The case before the last change, for Undo.
  final CaseFile? previous;
  final bool loaded;
  final bool saveFailed;

  bool get isSaved => current != null && saved.any((c) => c.id == current!.id);
}

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
    '${Random.secure().nextInt(1 << 30).toRadixString(36)}';

/// Set only by practice, to open a story part way through.
final startingCaseProvider = Provider<CaseFile?>((ref) => null);

final caseBookProvider = NotifierProvider<CaseBook, CaseBookState>(
  CaseBook.new,
);

class CaseBook extends Notifier<CaseBookState> {
  static const _key = 'cases_v5';
  static const _oldTracks = 'money_tracks_v1';
  static const _oldMessages = 'case_messages_v1';

  late final Future<void> _load = _read();
  CaseFile? _blank;

  @override
  CaseBookState build() =>
      CaseBookState(current: ref.read(startingCaseProvider));

  Future<void> start() => _load;

  /// The open case, or an empty one that is not stored anywhere.
  CaseFile get current => state.current ?? (_blank ??= _new());

  CaseFile _new() {
    final now = DateTime.now();
    return CaseFile(id: newId(), createdAt: now, updatedAt: now);
  }

  Future<void> _read() async {
    final vault = ref.read(vaultProvider);
    var cases = <CaseFile>[];
    var readable = true;
    try {
      final raw = await vault.read(_key);
      if (raw != null) {
        final json = jsonDecode(raw);
        if (json is Map && json['cases'] is List) {
          cases = [
            for (final c in json['cases'] as List) ?CaseFile.fromJson(c),
          ];
        }
      }
    } catch (_) {
      // Leave whatever is stored alone rather than writing over it.
      readable = false;
    }
    final moved = readable ? await _moveOldRecords(cases) : null;
    final all = [...(moved ?? cases)]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    state = CaseBookState(
      // A case saved while this was loading is kept.
      saved: [
        ...state.saved,
        for (final c in all)
          if (!state.saved.any((s) => s.id == c.id)) c,
      ],
      current: state.current,
      previous: state.previous,
      loaded: true,
      saveFailed: !readable,
    );
  }

  /// Brings records from 3.1 and 4.0 into cases. The old copies are deleted
  /// only after the new ones are written. Fixed ids make a repeat harmless.
  Future<List<CaseFile>?> _moveOldRecords(List<CaseFile> cases) async {
    final vault = ref.read(vaultProvider);
    final store = ref.read(localStoreProvider);
    final now = DateTime.now();
    final found = <CaseFile>[];
    try {
      final tracks = await vault.read(_oldTracks);
      if (tracks != null && jsonDecode(tracks) is List) {
        for (final t in jsonDecode(tracks) as List) {
          if (CaseFile.fromMoneyTrack(t, now) case final c?) found.add(c);
        }
      }
      final messages = await vault.read(_oldMessages);
      if (messages != null && jsonDecode(messages) is List) {
        final list = [
          for (final m in jsonDecode(messages) as List)
            if (m is Map) Map<String, Object?>.from(m),
        ];
        if (list.isNotEmpty) {
          found.add(
            CaseFile(
              id: 'messages-1',
              createdAt: now,
              updatedAt: now,
              title: 'Saved messages',
              messages: list,
            ),
          );
        }
      }
      final recovery = store.loadRecovery();
      if (recovery != null) {
        found.add(
          CaseFile(
            id: 'recovery-1',
            createdAt: now,
            updatedAt: now,
            title: 'Earlier recovery steps',
            methods: {?methodForRail(recovery['rail']?.toString())},
            paidAt: DateTime.tryParse(recovery['paidAt']?.toString() ?? ''),
            doneSteps: {
              planStarted,
              if (recovery['done'] is List)
                ...(recovery['done'] as List).whereType<String>(),
            },
          ),
        );
      }
      if (found.isEmpty) {
        await vault.delete(_oldTracks);
        return null;
      }
      final all = [
        ...cases,
        for (final c in found)
          if (!cases.any((old) => old.id == c.id)) c,
      ];
      await _write(all);
      await vault.delete(_oldTracks);
      await vault.delete(_oldMessages);
      await store.saveRecovery(null);
      return all;
    } catch (_) {
      // Nothing was deleted, so the next start tries again.
      return [...cases, ...found];
    }
  }

  Future<void> _write(List<CaseFile> cases) => ref
      .read(vaultProvider)
      .write(
        _key,
        jsonEncode({
          'schema': CaseFile.schema,
          'cases': [for (final c in cases) c.toJson()],
        }),
      );

  void _set({
    List<CaseFile>? saved,
    CaseFile? current,
    CaseFile? previous,
    bool close = false,
    bool? saveFailed,
  }) {
    state = CaseBookState(
      saved: saved ?? state.saved,
      current: close ? null : current ?? state.current,
      previous: previous,
      loaded: state.loaded,
      saveFailed: saveFailed ?? state.saveFailed,
    );
  }

  /// Changes the open case. Saved cases are written straight away; a
  /// temporary one stays in memory.
  Future<void> change(CaseFile Function(CaseFile c) edit) async {
    final before = current;
    final after = edit(before);
    if (identical(before, after)) return;
    await _replace(after.copyWith(updatedAt: DateTime.now()), before);
  }

  Future<void> _replace(CaseFile next, CaseFile? before) async {
    _blank = null;
    if (!state.isSaved) {
      _set(current: next, previous: before);
      return;
    }
    final saved = [
      next,
      for (final c in state.saved)
        if (c.id != next.id) c,
    ];
    _set(saved: saved, current: next, previous: before);
    await _persist(saved);
  }

  Future<bool> _persist(List<CaseFile> saved) async {
    // Never write before the stored cases have been read.
    await _load;
    try {
      await _write(state.saved);
      if (state.saveFailed) {
        _set(previous: state.previous, saveFailed: false);
      }
      return true;
    } catch (_) {
      _set(previous: state.previous, saveFailed: true);
      return false;
    }
  }

  /// Takes back the last change.
  Future<void> undo() async {
    final before = state.previous;
    if (before == null || before.id != state.current?.id) return;
    await _replace(before, null);
  }

  /// Adds a message to the open case. A checker that fails must not stop
  /// the user from keeping it, so it is then added without a label.
  Future<void> addMessage(ScamEngine engine, String text, DateTime at) {
    CaseMessage message;
    try {
      message = CaseMessage.fromAnalysis(text, at, engine.analyze(text));
    } catch (_) {
      message = CaseMessage(text: text, date: at);
    }
    return change(
      (c) => c.copyWith(
        messages: [...c.messages, message.toJson()]
          ..sort((a, b) => '${a['date']}'.compareTo('${b['date']}')),
      ),
    );
  }

  /// Keeps the open case on this phone. False when it could not be stored.
  Future<bool> save({String? title}) async {
    await _load;
    final c = current.copyWith(title: title, updatedAt: DateTime.now());
    _blank = null;
    final saved = [
      c,
      for (final other in state.saved)
        if (other.id != c.id) other,
    ];
    _set(saved: saved, current: c);
    return _persist(saved);
  }

  /// Makes [facts] the open case. Not stored unless that case already is.
  /// The caller asks first when an unsaved case would be dropped.
  Future<void> adopt(CaseFile facts) async {
    await _load;
    if (state.current?.id != facts.id) _dropReminderIfUnsaved();
    _blank = null;
    _set(current: facts);
    if (state.isSaved) await change((_) => facts);
  }

  Future<void> open(String id) async {
    await _load;
    final c = state.saved.where((c) => c.id == id).firstOrNull;
    if (c != null) _set(current: c);
  }

  /// Starts an empty case. A saved one stays saved.
  void startNew() {
    _dropReminderIfUnsaved();
    _blank = null;
    _set(close: true);
  }

  /// Leaves without keeping anything from an unsaved case.
  void forget() => startNew();

  void _dropReportReminders(CaseFile? c) {
    for (final r in c?.reports ?? const <CaseReport>[]) {
      if (r.followUpOn == null) continue;
      unawaited(ref.read(deviceServiceProvider).cancelReminder(r.id));
    }
  }

  void _dropReminderIfUnsaved() {
    final c = state.current;
    if (!state.isSaved) _dropReportReminders(c);
    if (c?.wait != null && !state.isSaved) {
      unawaited(ref.read(deviceServiceProvider).cancelReminder(c!.id));
    }
  }

  /// Deletes a case, its messages, its reminder, and files made from it.
  Future<void> delete(String id) async {
    await _load;
    unawaited(ref.read(deviceServiceProvider).cancelReminder(id));
    _dropReportReminders(
      state.saved.where((c) => c.id == id).firstOrNull ??
          (state.current?.id == id ? state.current : null),
    );
    unawaited(ref.read(deviceServiceProvider).clearShared());
    final saved = [
      for (final c in state.saved)
        if (c.id != id) c,
    ];
    _set(saved: saved, close: state.current?.id == id);
    await _persist(saved);
  }

  /// After "Delete all my data". Storage is already empty.
  void reset() {
    _blank = null;
    unawaited(ref.read(deviceServiceProvider).cancelReminders());
    unawaited(ref.read(deviceServiceProvider).clearShared());
    state = const CaseBookState(loaded: true);
  }

  // ---- reports

  /// Keeps [report] and sets or clears its reminder. True when the phone
  /// will remind the user, null when no day was chosen.
  Future<bool?> putReport(CaseReport report) async {
    await change((c) => c.putReport(report));
    final device = ref.read(deviceServiceProvider);
    final day = report.followUpOn;
    if (day == null || !day.isAfter(DateTime.now())) {
      await device.cancelReminder(report.id);
      return null;
    }
    return await device.setReminder(report.id, day) ?? false;
  }

  Future<void> removeReport(String id) async {
    unawaited(ref.read(deviceServiceProvider).cancelReminder(id));
    await change((c) => c.removeReport(id));
  }

  // ---- waiting

  /// Plans a wait. True when the phone will show a reminder; false when the
  /// plan is only visible in the app.
  Future<bool> wait(DateTime until) async {
    await change((c) => c.copyWith(wait: WaitPlan(until: until)));
    return await ref
            .read(deviceServiceProvider)
            .setReminder(current.id, until) ??
        false;
  }

  Future<void> endWait([WaitLearned? learned]) async {
    unawaited(ref.read(deviceServiceProvider).cancelReminder(current.id));
    await change((c) {
      final plan = c.wait;
      if (plan == null) return c;
      return learned == null
          ? c.copyWith(endWait: true)
          : c.copyWith(
              wait: WaitPlan(until: plan.until, learned: learned),
            );
    });
  }
}

/// Marks that the step-by-step plan was opened (see RecoveryScreen).
const planStarted = 'plan_started';

/// Payment names used by the brake and the 4.0 recovery plan.
RecoveryMethod? methodForRail(String? rail) => switch (rail) {
  'wire' => RecoveryMethod.bankTransfer,
  'p2p' => RecoveryMethod.paymentApp,
  'giftCard' => RecoveryMethod.giftCard,
  'crypto' => RecoveryMethod.crypto,
  'cryptoAtm' => RecoveryMethod.cryptoAtm,
  'cashCourier' => RecoveryMethod.handedCash,
  'overnightMail' => RecoveryMethod.mailedCash,
  'creditCard' => RecoveryMethod.creditCard,
  'check' => RecoveryMethod.check,
  'other' => RecoveryMethod.unsure,
  _ => null,
};
