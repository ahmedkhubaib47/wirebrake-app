import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'brake_policy.dart';
import 'counters.dart';
import 'endpoint.dart';

/// Live alerts between two linked phones.
///
/// Both phones hold one random secret, passed by QR code or text. From it
/// they derive the channel the server files events under, and the key that
/// signs every event. The server gets the channel, never the secret, so it
/// cannot invent an alert or an answer.
///
/// An event is a word from a fixed list, a coarse amount band, a way of
/// paying, and a time. There is no field for a name or a message, and no
/// "ok to pay" answer: a wrong tap must not approve a scam.
///
/// The same rules are in FamilyRules.kt and backend/app/family.py. All
/// three are checked against data/family_link_vectors.json.
const String defaultFamilyUrl = String.fromEnvironment('WIREBRAKE_FAMILY_URL');

abstract final class FamilyKinds {
  static const linked = 'linked';
  static const help = 'help';
  static const aboutToPay = 'about_to_pay';
  static const paid = 'paid';
  static const test = 'test';
  static const got = 'got';
  static const stop = 'stop';
  static const calling = 'calling';

  static const alerts = {help, aboutToPay, paid, test};
}

String _hash(String text) => sha256.convert(utf8.encode(text)).toString();

String randomHex(int bytes) {
  final random = Random.secure();
  return [
    for (var i = 0; i < bytes; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

class FamilyEvent {
  const FamilyEvent({
    required this.id,
    required this.kind,
    required this.at,
    required this.phone,
    this.re = '',
    this.band = 'unknown',
    this.rail = 'unknown',
    this.mac = '',
  });

  final String id;
  final String kind;

  /// The alert this answers.
  final String re;
  final String band;
  final String rail;

  /// Seconds since 1970.
  final int at;

  /// A random id for the sending phone on this link.
  final String phone;
  final String mac;

  DateTime get time => DateTime.fromMillisecondsSinceEpoch(at * 1000);

  /// Worth interrupting someone for. Anything older than a day is history.
  bool get isNews =>
      (FamilyKinds.alerts.contains(kind) ||
          kind == FamilyKinds.stop ||
          kind == FamilyKinds.calling) &&
      DateTime.now().difference(time) < const Duration(days: 1);

  String sign(String secret) {
    final key = sha256.convert(utf8.encode('wirebrake-family-mac:$secret'));
    final line = ['1', id, kind, re, band, rail, '$at', phone].join('|');
    return Hmac(sha256, key.bytes).convert(utf8.encode(line)).toString();
  }

  FamilyEvent signed(String secret) => FamilyEvent(
    id: id,
    kind: kind,
    re: re,
    band: band,
    rail: rail,
    at: at,
    phone: phone,
    mac: sign(secret),
  );

  /// False for anything the other phone did not sign.
  bool genuine(String secret) {
    final expected = sign(secret);
    if (mac.length != expected.length) return false;
    var difference = 0;
    for (var i = 0; i < expected.length; i++) {
      difference |= expected.codeUnitAt(i) ^ mac.codeUnitAt(i);
    }
    return difference == 0;
  }

  Map<String, Object> toJson() => {
    'id': id,
    'kind': kind,
    're': re,
    'band': band,
    'rail': rail,
    'at': at,
    'phone': phone,
    'mac': mac,
  };

  static FamilyEvent? fromJson(Object? json) => switch (json) {
    {
      'id': final String id,
      'kind': final String kind,
      're': final String re,
      'band': final String band,
      'rail': final String rail,
      'at': final int at,
      'phone': final String phone,
      'mac': final String mac,
    } =>
      FamilyEvent(
        id: id,
        kind: kind,
        re: re,
        band: band,
        rail: rail,
        at: at,
        phone: phone,
        mac: mac,
      ),
    _ => null,
  };
}

/// The same receipt from the app and from the background check, so the
/// server keeps one.
String receiptId(String alertId, String phone) =>
    _hash('wirebrake-family-got:$alertId:$phone').substring(0, 32);

/// One linked person.
class FamilyLink {
  const FamilyLink({
    required this.secret,
    required this.server,
    required this.phone,
    required this.name,
    this.number = '',
    this.after = 0,
    this.joined = false,
    this.events = const [],
  });

  final String secret;

  /// https address, no trailing slash.
  final String server;

  /// This phone's random id on this link.
  final String phone;

  /// Typed on this phone only. Never sent.
  final String name;
  final String number;

  /// Last event read from the server.
  final int after;

  /// The other phone has joined.
  final bool joined;

  /// Newest first, both directions.
  final List<FamilyEvent> events;

  String get channel => _hash('wirebrake-family-channel:$secret');

  bool mine(FamilyEvent event) => event.phone == phone;

  static const _keep = 60;

  FamilyLink withEvents(Iterable<FamilyEvent> added, {int? after}) {
    final byId = {
      for (final e in events) e.id: e,
      for (final e in added) e.id: e,
    };
    final all = byId.values.toList()..sort((a, b) => b.at.compareTo(a.at));
    return copyWith(events: all.take(_keep).toList(), after: after);
  }

  FamilyLink copyWith({int? after, bool? joined, List<FamilyEvent>? events}) =>
      FamilyLink(
        secret: secret,
        server: server,
        phone: phone,
        name: name,
        number: number,
        after: after ?? this.after,
        joined: joined ?? this.joined,
        events: events ?? this.events,
      );

  Map<String, Object> toJson() => {
    'secret': secret,
    'server': server,
    'phone': phone,
    'name': name,
    'number': number,
    'after': after,
    'joined': joined,
    'events': [for (final e in events) e.toJson()],
  };

  static FamilyLink? fromJson(Object? json) => switch (json) {
    {
      'secret': final String secret,
      'server': final String server,
      'phone': final String phone,
      'name': final String name,
      'number': final String number,
      'after': final int after,
      'joined': final bool joined,
      'events': final List<Object?> events,
    } =>
      FamilyLink(
        secret: secret,
        server: server,
        phone: phone,
        name: name,
        number: number,
        after: after,
        joined: joined,
        events: [for (final e in events) ?FamilyEvent.fromJson(e)],
      ),
    _ => null,
  };
}

/// What the second phone scans or pastes.
class FamilyCode {
  const FamilyCode(this.secret, this.server);

  final String secret;
  final String server;

  static const _prefix = 'WBF1';
  static final _secret = RegExp(r'^[A-Za-z0-9_-]{43}$');

  static FamilyCode create(String server) {
    final random = Random.secure();
    final bytes = [for (var i = 0; i < 32; i++) random.nextInt(256)];
    return FamilyCode(base64Url.encode(bytes).replaceAll('=', ''), server);
  }

  String get text =>
      '$_prefix.$secret.'
      '${base64Url.encode(utf8.encode(server)).replaceAll('=', '')}';

  /// Finds a code anywhere in [raw], so a whole pasted text works.
  static FamilyCode? parse(String raw) {
    final found = RegExp(
      '$_prefix\\.([A-Za-z0-9_-]{43})\\.([A-Za-z0-9_-]{8,400})',
    ).firstMatch(raw);
    if (found == null || !_secret.hasMatch(found[1]!)) return null;
    try {
      final server = utf8.decode(
        base64Url.decode(base64Url.normalize(found[2]!)),
      );
      final base = serverBaseUri(server);
      return base == null ? null : FamilyCode(found[1]!, base.toString());
    } on FormatException {
      return null;
    }
  }
}

/// Rounded amounts and known ways of paying only.
FamilyEvent newFamilyEvent(
  FamilyLink link,
  String kind, {
  String re = '',
  double? amount,
  String? rail,
  String? id,
  DateTime? now,
}) => FamilyEvent(
  id: id ?? randomHex(16),
  kind: kind,
  re: re,
  band: amountBand(amount),
  rail: counterRail(rail),
  at: (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000,
  phone: link.phone,
).signed(link.secret);

enum FamilyProblem {
  offline,

  /// Two phones already use the code.
  full,

  /// Someone removed the link.
  ended,

  /// The server does not know this phone, for example after it lost its
  /// data. Joining again repairs it.
  unknown,
  busy,
}

class FamilyException implements Exception {
  const FamilyException(this.problem);

  final FamilyProblem problem;
}

typedef FamilyPost =
    Future<(int status, Object? body)> Function(
      Uri uri,
      Map<String, Object?> body,
    );

Future<(int, Object?)> _httpPost(Uri uri, Map<String, Object?> body) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.postUrl(uri);
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(body));
    final response = await request.close().timeout(const Duration(seconds: 10));
    final bytes = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 10))) {
      bytes.addAll(chunk);
      if (bytes.length > 256 * 1024) return (0, null);
    }
    Object? json;
    try {
      json = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      json = null;
    }
    return (response.statusCode, json);
  } finally {
    client.close(force: true);
  }
}

class FamilyClient {
  FamilyClient({FamilyPost? post}) : _post = post ?? _httpPost;

  final FamilyPost _post;

  Future<Map<String, Object?>> _call(
    FamilyLink link,
    String path, [
    Map<String, Object?> more = const {},
  ]) async {
    final base = serverBaseUri(link.server);
    if (base == null) throw const FamilyException(FamilyProblem.offline);
    final int status;
    final Object? body;
    try {
      (status, body) = await _post(endpointUri(base, '/v1/family/$path'), {
        'channel': link.channel,
        'phone': link.phone,
        ...more,
      });
    } catch (_) {
      // Never log: the address and channel would be in the error.
      throw const FamilyException(FamilyProblem.offline);
    }
    if ((status == 200 || status == 201) && body is Map<String, Object?>) {
      return body;
    }
    throw FamilyException(switch (status) {
      409 => FamilyProblem.full,
      404 => FamilyProblem.unknown,
      410 => FamilyProblem.ended,
      429 => FamilyProblem.busy,
      _ => FamilyProblem.offline,
    });
  }

  /// Adds this phone. True when both phones are linked.
  Future<bool> join(FamilyLink link, {String? pushToken}) async =>
      (await _call(link, 'join', {'push_token': pushToken}))['phones'] == 2;

  Future<void> send(FamilyLink link, FamilyEvent event) =>
      _call(link, 'send', {'event': event.toJson()});

  /// New genuine events from the other phone, and the updated link.
  Future<(FamilyLink, List<FamilyEvent>)> poll(FamilyLink link) async {
    final body = await _call(link, 'poll', {'after': link.after});
    final events = body['events'];
    final known = {for (final e in link.events) e.id};
    final fresh = [
      if (events is List)
        for (final json in events)
          if (FamilyEvent.fromJson(json) case final e?
              when e.genuine(link.secret) &&
                  !link.mine(e) &&
                  !known.contains(e.id))
            e,
    ];
    final next = body['next'];
    return (
      link
          .withEvents(fresh, after: next is int ? next : null)
          .copyWith(joined: body['phones'] == 2),
      fresh,
    );
  }

  Future<void> forget(FamilyLink link) => _call(link, 'forget');
}
