import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/services/family_link.dart';
import 'package:wirebrake/features/family_live/family_store.dart';

import 'helpers.dart';

/// The relay's rules, in memory. backend/tests/test_family.py covers the
/// real one.
class FakeRelay {
  final Map<String, Set<String>> phones = {};
  final List<(String channel, Map<String, Object?> event)> events = [];
  final Set<String> ended = {};
  bool offline = false;

  Future<(int, Object?)> post(Uri uri, Map<String, Object?> body) async {
    if (offline) throw const SocketException('offline');
    final channel = body['channel']! as String;
    final phone = body['phone']! as String;
    if (ended.contains(channel)) return (410, null);
    final here = phones.putIfAbsent(channel, () => {});
    final path = uri.pathSegments.last;
    if (path == 'join') {
      if (!here.contains(phone) && here.length >= 2) return (409, null);
      here.add(phone);
      return (200, <String, Object?>{'phones': here.length});
    }
    if (!here.contains(phone)) return (404, null);
    switch (path) {
      case 'send':
        final event = body['event']! as Map<String, Object?>;
        if (!events.any((e) => e.$2['id'] == event['id'])) {
          events.add((channel, event));
        }
        return (201, <String, Object?>{'stored': true, 'pushed': false});
      case 'poll':
        final after = body['after']! as int;
        return (
          200,
          <String, Object?>{
            'events': [
              for (final (i, e) in events.indexed)
                if (i >= after && e.$1 == channel && e.$2['phone'] != phone)
                  e.$2,
            ],
            'next': events.length,
            'phones': here.length,
          },
        );
      default:
        phones.remove(channel);
        ended.add(channel);
        return (200, <String, Object?>{'forgotten': true});
    }
  }

  List<String> get kinds => [for (final e in events) e.$2['kind']! as String];
}

const _server = 'https://alerts.example.org';

FamilyLink _side(FamilyCode code, String name, {String number = ''}) =>
    FamilyLink(
      secret: code.secret,
      server: code.server,
      phone: randomHex(16),
      name: name,
      number: number,
    );

void main() {
  late FakeRelay relay;
  late FamilyClient client;
  final code = FamilyCode.create(_server);

  setUp(() {
    relay = FakeRelay();
    client = FamilyClient(post: relay.post);
  });

  /// This phone, already linked, with the other side to act through.
  Future<(MemoryVaultSeed, FamilyLink)> linked({
    String name = 'Sara',
    bool auto = false,
  }) async {
    final me = _side(code, name, number: '4045550123');
    final other = _side(code, 'Me');
    await client.join(me);
    await client.join(other);
    return (
      {
        'family_live_v1': jsonEncode({
          'auto': auto,
          'links': [me.copyWith(joined: true).toJson()],
        }),
      },
      other,
    );
  }

  group('signing', () {
    final vectors =
        jsonDecode(File('../data/family_link_vectors.json').readAsStringSync())
            as Map<String, dynamic>;
    final event = FamilyEvent.fromJson(vectors['event'])!;
    final secret = vectors['secret'] as String;

    test('matches Android and the server', () {
      expect(event.genuine(secret), isTrue);
      expect(
        FamilyLink(secret: secret, server: '', phone: '', name: '').channel,
        vectors['channel'],
      );
    });

    test('a changed event is refused', () {
      final json = event.toJson();
      expect(
        FamilyEvent.fromJson({...json, 'kind': 'stop'})!.genuine(secret),
        isFalse,
      );
      expect(event.genuine('another secret'), isFalse);
    });

    test('an event has no room for names, text, or exact amounts', () {
      final sent = newFamilyEvent(
        _side(code, 'Sara Khan'),
        FamilyKinds.aboutToPay,
        amount: 4312,
        rail: 'giftCard',
      );
      final text = jsonEncode(sent.toJson());
      expect(text, isNot(contains('Sara')));
      expect(text, isNot(contains('4312')));
      expect(sent.band, '500_5000');
      expect(sent.rail, 'gift_card');
    });
  });

  test('a code is found in a pasted text and must use https', () {
    final found = FamilyCode.parse('Paste this: ${code.text} thanks');
    expect(found?.secret, code.secret);
    expect(found?.server, _server);
    expect(FamilyCode.parse('hello'), isNull);
    expect(
      FamilyCode.parse(FamilyCode(code.secret, 'http://evil.example').text),
      isNull,
    );
  });

  test('an unsigned event from the server is ignored', () async {
    final me = _side(code, 'Sara');
    final other = _side(code, 'Me');
    await client.join(me);
    await client.join(other);
    await client.send(
      other,
      FamilyEvent(
        id: randomHex(16),
        kind: FamilyKinds.calling,
        at: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        phone: other.phone,
        mac: '0' * 64,
      ),
    );
    final (_, events) = await client.poll(me);
    expect(events, isEmpty);
  });

  testWidgets('making a code waits for the other phone', (t) async {
    await pumpApp(
      t,
      overrides: [familyClientProvider.overrideWithValue(client)],
    );
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Family alerts'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(0), 'Sara');
    await t.enterText(find.byType(TextField).at(2), 'http://plain.example.org');
    await t.tap(find.text('Make the code'));
    await t.pumpAndSettle();
    expect(find.textContaining('starts with https'), findsOneWidget);

    await t.enterText(find.byType(TextField).at(2), _server);
    await t.tap(find.text('Make the code'));
    await t.pumpAndSettle();
    expect(find.textContaining('Waiting for their phone'), findsOneWidget);
    expect(relay.phones.values.single, hasLength(1));
  });

  testWidgets('one tap alerts family, and STOP is impossible to miss', (
    t,
  ) async {
    final (seed, sara) = await linked();
    await pumpApp(
      t,
      vaultSeed: seed,
      overrides: [familyClientProvider.overrideWithValue(client)],
    );
    await t.tap(find.text('Help me now'));
    await t.pumpAndSettle();
    expect(relay.kinds, isEmpty); // nothing without a tap
    await t.tap(find.text('Alert Sara'));
    await t.pumpAndSettle();
    expect(relay.kinds, ['help']);
    expect(find.textContaining('has not picked it up yet'), findsOneWidget);

    final (_, got) = await client.poll(sara);
    await client.send(
      sara,
      newFamilyEvent(sara, FamilyKinds.stop, re: got.single.id),
    );
    await t.pump(const Duration(seconds: 11));
    await t.pumpAndSettle();
    expect(find.text('Sara says STOP'), findsOneWidget);
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(find.text('Sara says STOP. Do not pay.'), findsOneWidget);
  });

  testWidgets('an alert can be answered with STOP', (t) async {
    final (seed, mom) = await linked(name: 'Mom');
    await client.send(mom, newFamilyEvent(mom, FamilyKinds.help));
    await pumpApp(
      t,
      vaultSeed: seed,
      overrides: [familyClientProvider.overrideWithValue(client)],
    );
    expect(find.text('Mom needs your help now'), findsOneWidget);
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Say STOP'));
    await t.pumpAndSettle();
    expect(relay.kinds, ['help', 'got', 'stop']);
    expect(find.text('Call Mom'), findsOneWidget);
  });

  testWidgets('automatic alerts are sent once, and only if chosen', (t) async {
    final (seed, _) = await linked(auto: true);
    await pumpApp(
      t,
      vaultSeed: seed,
      overrides: [familyClientProvider.overrideWithValue(client)],
    );
    for (var i = 0; i < 2; i++) {
      await t.tap(find.text('Help me now'));
      await t.pumpAndSettle();
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
    }
    expect(relay.kinds, ['help']);
  });

  testWidgets('a server that lost its data is joined again', (t) async {
    final (seed, sara) = await linked();
    await pumpApp(
      t,
      vaultSeed: seed,
      overrides: [familyClientProvider.overrideWithValue(client)],
    );
    relay.phones.clear();
    await t.pump(const Duration(seconds: 11));
    await t.pumpAndSettle();
    expect(relay.phones.values.single, hasLength(1));
    expect(await client.join(sara), isTrue);
  });

  testWidgets('a failed alert says to call', (t) async {
    final (seed, _) = await linked();
    await pumpApp(
      t,
      vaultSeed: seed,
      overrides: [familyClientProvider.overrideWithValue(client)],
    );
    relay.offline = true;
    await t.tap(find.text('Help me now'));
    await t.pumpAndSettle();
    await t.tap(find.text('Alert Sara'));
    await t.pumpAndSettle();
    expect(find.textContaining('Call Sara instead'), findsOneWidget);
  });

  testWidgets('family alerts fit a small phone with large text', (t) async {
    final (seed, mom) = await linked(name: 'Mom');
    await client.send(mom, newFamilyEvent(mom, FamilyKinds.paid));
    await pumpApp(
      t,
      vaultSeed: seed,
      viewSize: const Size(360, 720),
      textScale: 2,
      overrides: [familyClientProvider.overrideWithValue(client)],
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}

typedef MemoryVaultSeed = Map<String, String>;
