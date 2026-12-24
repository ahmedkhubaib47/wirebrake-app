import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/services/family_link.dart';

final familyClientProvider = Provider<FamilyClient>((ref) => FamilyClient());

typedef FamilyNews = (FamilyLink link, FamilyEvent event);

class FamilyState {
  const FamilyState({
    this.links = const [],
    this.auto = false,
    this.canNotify = true,
    this.instant = false,
    this.loaded = false,
    this.news,
  });

  final List<FamilyLink> links;

  /// Opt-in: alert without a tap at the strongest warnings.
  final bool auto;

  /// Notifications are allowed on this phone.
  final bool canNotify;

  /// The server can wake this phone, so alerts do not wait for the
  /// 15-minute check.
  final bool instant;
  final bool loaded;

  /// The latest alert or answer that arrived while the app was open.
  final FamilyNews? news;

  bool get ready => links.any((l) => l.joined);

  FamilyState copyWith({
    List<FamilyLink>? links,
    bool? auto,
    bool? canNotify,
    bool? instant,
    bool? loaded,
    FamilyNews? news,
  }) => FamilyState(
    links: links ?? this.links,
    auto: auto ?? this.auto,
    canNotify: canNotify ?? this.canNotify,
    instant: instant ?? this.instant,
    loaded: loaded ?? this.loaded,
    news: news ?? this.news,
  );
}

final familyLiveProvider = NotifierProvider<FamilyLive, FamilyState>(
  FamilyLive.new,
);

class FamilyLive extends Notifier<FamilyState> with WidgetsBindingObserver {
  static const _key = 'family_live_v1';
  static const _every = Duration(seconds: 10);

  /// An automatic alert of one kind is not repeated within this time.
  static const _autoGap = Duration(minutes: 30);

  Timer? _timer;
  bool _checking = false;
  late final Future<void> _load = _read();

  @override
  FamilyState build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() {
      WidgetsBinding.instance.removeObserver(this);
      _timer?.cancel();
    });
    return const FamilyState();
  }

  /// Loads saved links and starts looking for events while the app is
  /// open. Does nothing on the network until a phone is linked.
  Future<void> start() => _load;

  Future<void> _read() async {
    try {
      final raw = await ref.read(vaultProvider).read(_key);
      final json = raw == null ? null : jsonDecode(raw);
      if (json is Map<String, Object?> && json['links'] is List) {
        state = state.copyWith(
          links: [
            for (final l in json['links']! as List) ?FamilyLink.fromJson(l),
          ],
          auto: json['auto'] == true,
        );
      }
    } catch (_) {
      // Unreadable storage is the same as no links.
    }
    state = state.copyWith(loaded: true);
    if (state.links.isEmpty) return;
    _tick();
    unawaited(_watch());
    unawaited(check());
  }

  @override
  // "state" already means the links here.
  // ignore: avoid_renaming_method_parameters
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) {
      _tick();
      unawaited(check());
    } else if (lifecycle == AppLifecycleState.paused) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _tick() {
    _timer?.cancel();
    _timer = state.links.isEmpty
        ? null
        : Timer.periodic(_every, (_) => unawaited(check()));
  }

  Future<void> _save() async {
    try {
      await ref
          .read(vaultProvider)
          .write(
            _key,
            jsonEncode({
              'auto': state.auto,
              'links': [for (final l in state.links) l.toJson()],
            }),
          );
    } catch (_) {
      // Kept in memory for this session.
    }
  }

  void _replace(FamilyLink link) {
    state = state.copyWith(
      links: [for (final l in state.links) l.secret == link.secret ? link : l],
    );
  }

  /// Gives Android its copy for the background check, and the server a
  /// way to wake this phone.
  Future<void> _watch() async {
    final device = ref.read(deviceServiceProvider);
    final can = await device.watchFamily(state.links);
    if (can != null) state = state.copyWith(canNotify: can);
    if (state.links.isEmpty) return;
    final token = await device.familyPushAddress();
    state = state.copyWith(instant: token != null);
    if (token == null) return;
    for (final link in state.links) {
      try {
        await ref.read(familyClientProvider).join(link, pushToken: token);
      } on FamilyException {
        // The 15-minute check still runs.
      }
    }
  }

  /// Adds a link with this phone on it. Throws [FamilyException].
  Future<FamilyLink> add(FamilyCode code, String name, String number) async {
    await _load;
    final link = FamilyLink(
      secret: code.secret,
      server: code.server,
      phone: randomHex(16),
      name: name,
      number: number,
    );
    final joined = await ref.read(familyClientProvider).join(link);
    final added = link.copyWith(joined: joined);
    state = state.copyWith(links: [...state.links, added]);
    await _save();
    _tick();
    unawaited(_watch());
    return added;
  }

  /// Ends the link on this phone, and on the server when it can be reached.
  /// False means the server still has the link; it expires by itself.
  Future<bool> remove(FamilyLink link) async {
    var done = true;
    try {
      await ref.read(familyClientProvider).forget(link);
    } on FamilyException catch (e) {
      done = e.problem == FamilyProblem.ended;
    }
    state = state.copyWith(
      links: [
        for (final l in state.links)
          if (l.secret != link.secret) l,
      ],
    );
    await _save();
    _tick();
    unawaited(ref.read(deviceServiceProvider).watchFamily(state.links));
    return done;
  }

  Future<void> setAuto(bool value) async {
    state = state.copyWith(auto: value);
    await _save();
  }

  /// Sends one event to [link]. False when it did not get through.
  Future<bool> send(
    FamilyLink link,
    String kind, {
    String re = '',
    double? amount,
    String? rail,
    String? id,
  }) async {
    final event = newFamilyEvent(
      link,
      kind,
      re: re,
      amount: amount,
      rail: rail,
      id: id,
    );
    try {
      await ref.read(familyClientProvider).send(link, event);
    } on FamilyException {
      return false;
    }
    final now = state.links.where((l) => l.secret == link.secret).firstOrNull;
    if (now == null) return true;
    _replace(now.withEvents([event]));
    await _save();
    return true;
  }

  /// Alerts everyone linked. Returns the names it reached the server for.
  Future<List<String>> alert(
    String kind, {
    double? amount,
    String? rail,
  }) async {
    await _load;
    final sent = <String>[];
    for (final link in state.links.where((l) => l.joined).toList()) {
      if (await send(link, kind, amount: amount, rail: rail)) {
        sent.add(link.name);
      }
    }
    return sent;
  }

  /// Sends without a tap, only if the user turned that on.
  Future<void> autoAlert(String kind, {double? amount, String? rail}) async {
    await _load;
    if (!state.auto) return;
    final since = DateTime.now().subtract(_autoGap);
    for (final link in state.links.where((l) => l.joined).toList()) {
      final recent = link.events.any(
        (e) => link.mine(e) && e.kind == kind && e.time.isAfter(since),
      );
      if (!recent) await send(link, kind, amount: amount, rail: rail);
    }
  }

  /// Looks for alerts and answers now.
  Future<void> check() async {
    if (_checking || state.links.isEmpty) return;
    _checking = true;
    try {
      final client = ref.read(familyClientProvider);
      for (final link in state.links.toList()) {
        try {
          final (updated, fresh) = await client.poll(link);
          // The link may have been removed, or an alert sent, meanwhile.
          final now = state.links
              .where((l) => l.secret == link.secret)
              .firstOrNull;
          if (now == null) continue;
          if (fresh.isEmpty &&
              updated.after == now.after &&
              updated.joined == now.joined) {
            continue;
          }
          _replace(
            now
                .withEvents(fresh, after: updated.after)
                .copyWith(joined: updated.joined),
          );
          await _save();
          for (final e in fresh) {
            if (e.isNews) state = state.copyWith(news: (now, e));
            if (FamilyKinds.alerts.contains(e.kind)) {
              await send(
                now,
                FamilyKinds.got,
                re: e.id,
                id: receiptId(e.id, link.phone),
              );
            }
          }
        } on FamilyException catch (e) {
          if (e.problem == FamilyProblem.ended && link.joined) {
            _replace(link.copyWith(joined: false));
            await _save();
          } else if (e.problem == FamilyProblem.unknown) {
            await _rejoin(link);
          }
        }
      }
    } finally {
      _checking = false;
    }
  }

  /// The server lost its data. Start again from its beginning; events
  /// already seen are skipped by id.
  Future<void> _rejoin(FamilyLink link) async {
    try {
      final joined = await ref.read(familyClientProvider).join(link);
      final now = state.links.where((l) => l.secret == link.secret).firstOrNull;
      if (now == null) return;
      _replace(now.copyWith(after: 0, joined: joined || now.joined));
      await _save();
      unawaited(_watch());
    } on FamilyException {
      // Tried again at the next check.
    }
  }

  /// "Delete all my data": also asks the server to forget every link.
  Future<void> reset() async {
    await _load;
    final links = state.links;
    _timer?.cancel();
    state = const FamilyState(loaded: true);
    unawaited(ref.read(deviceServiceProvider).watchFamily(const []));
    for (final link in links) {
      try {
        await ref.read(familyClientProvider).forget(link);
      } on FamilyException {
        // Unused links expire on the server.
      }
    }
  }
}
