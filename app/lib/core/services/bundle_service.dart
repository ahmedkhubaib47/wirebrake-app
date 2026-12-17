/// Verification of Ed25519-signed update bundles (GET /v1/bundle).
///
/// Why hand-rolled: the detection engine is dependency-free and no
/// maintained Ed25519 package was available offline in the pub cache, so
/// adding one would have meant a new network-fetched dependency for a
/// single verify operation. Verification (unlike signing) needs no
/// secret handling and no randomness, and this implementation is small,
/// pure Dart (BigInt arithmetic), and pinned down by a cross-language
/// test vector generated with PyNaCl
/// (app/test/bundle_verify_test.dart, backend/tests/test_signed_bundle.py).
/// See docs/signed-bundles.md for the protocol and key rotation.
///
/// Fail-closed rules -- a bundle is applied only if ALL hold:
///  * envelope carries payload, signature_b64, public_key_b64,
///    algorithm == 'ed25519', and a key_id;
///  * key_id is pinned in BundleConfig and public_key_b64 matches the
///    pinned key exactly (a server-supplied key is never trusted);
///  * the signature verifies over the canonical JSON of the payload.
/// Unsigned, tampered, or unpinned-key bundles throw [BundleRejected];
/// callers must keep using the previously installed bundle.
library;

import 'dart:convert';

import 'bundle_config.dart';

class BundleRejected implements Exception {
  BundleRejected(this.reason);
  final String reason;
  @override
  String toString() => 'BundleRejected: $reason';
}

class VerifiedBundle {
  const VerifiedBundle({required this.payload, required this.keyId});

  /// The signed manifest. Only read update data from here, never from
  /// unsigned envelope fields.
  final Map<String, dynamic> payload;
  final String keyId;
}

class BundleService {
  const BundleService({this.pinnedKeys = BundleConfig.pinnedPublicKeys});

  /// key_id -> base64 Ed25519 public key pinned in the app.
  final Map<String, String> pinnedKeys;

  /// Parse and verify a /v1/bundle response body. Throws
  /// [BundleRejected] on any problem; returns the payload only when the
  /// signature checks out against a pinned key.
  VerifiedBundle verifyResponseBody(String body) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw BundleRejected('response is not valid JSON');
    }
    if (decoded is! Map<String, dynamic>) {
      throw BundleRejected('envelope is not a JSON object');
    }
    return verifyEnvelope(decoded);
  }

  VerifiedBundle verifyEnvelope(Map<String, dynamic> envelope) {
    final payload = envelope['payload'];
    final signatureB64 = envelope['signature_b64'];
    final publicKeyB64 = envelope['public_key_b64'];
    final algorithm = envelope['algorithm'];
    final keyId = envelope['key_id'];
    if (payload is! Map<String, dynamic>) {
      throw BundleRejected('missing or invalid payload');
    }
    if (algorithm != 'ed25519') {
      throw BundleRejected('missing or unsupported algorithm');
    }
    if (signatureB64 is! String || signatureB64.isEmpty) {
      throw BundleRejected('unsigned bundle');
    }
    if (publicKeyB64 is! String || keyId is! String) {
      throw BundleRejected('missing key identification');
    }
    final pinned = pinnedKeys[keyId];
    if (pinned == null) {
      throw BundleRejected('unpinned key_id: $keyId');
    }
    if (pinned != publicKeyB64) {
      throw BundleRejected('public key does not match the pinned key');
    }
    final List<int> signature;
    final List<int> publicKey;
    try {
      signature = base64Decode(signatureB64);
      publicKey = base64Decode(pinned);
    } on FormatException {
      throw BundleRejected('malformed base64 in envelope');
    }
    final message = utf8.encode(canonicalJson(payload));
    if (!ed25519Verify(message, signature, publicKey)) {
      throw BundleRejected('signature verification failed');
    }
    return VerifiedBundle(payload: payload, keyId: keyId);
  }
}

/// Canonical JSON: object keys sorted recursively, compact separators,
/// strings JSON-escaped, non-ASCII left unescaped (UTF-8 when encoded).
/// Must byte-match the backend's canonical_json_bytes. Payload values
/// are restricted to strings, integers, booleans, null, arrays, and
/// objects -- doubles are rejected because their rendering is not
/// portable enough to re-serialize canonically.
String canonicalJson(Object? value) {
  if (value == null || value is bool || value is int) {
    return jsonEncode(value);
  }
  if (value is String) return jsonEncode(value);
  if (value is List) {
    return '[${value.map(canonicalJson).join(',')}]';
  }
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    final entries = keys.map(
      (k) => '${jsonEncode(k)}:${canonicalJson(value[k])}',
    );
    return '{${entries.join(',')}}';
  }
  throw BundleRejected(
    'payload contains a non-canonical value: ${value.runtimeType}',
  );
}

// ------------------------------------------------------------------ Ed25519
// Cofactorless verification: [S]B == R + [H(R || A || M)]A, with S < L,
// canonical point encodings, and small-order A/R rejected.

final BigInt _p = (BigInt.one << 255) - BigInt.from(19);
final BigInt _l =
    (BigInt.one << 252) +
    BigInt.parse('27742317777372353535851937790883648493');
final BigInt _d = _mod(
  -BigInt.from(121665) * BigInt.from(121666).modInverse(_p),
);
final BigInt _i = BigInt.two.modPow((_p - BigInt.one) ~/ BigInt.from(4), _p);

BigInt _mod(BigInt x) => x % _p;

class _Point {
  const _Point(this.x, this.y, this.z, this.t);
  final BigInt x, y, z, t;
  static final identity = _Point(
    BigInt.zero,
    BigInt.one,
    BigInt.one,
    BigInt.zero,
  );
}

_Point _add(_Point p1, _Point p2) {
  final a = _mod((p1.y - p1.x) * (p2.y - p2.x));
  final b = _mod((p1.y + p1.x) * (p2.y + p2.x));
  final c = _mod(BigInt.two * _d * p1.t * p2.t);
  final d = _mod(BigInt.two * p1.z * p2.z);
  final e = _mod(b - a);
  final f = _mod(d - c);
  final g = _mod(d + c);
  final h = _mod(b + a);
  return _Point(_mod(e * f), _mod(g * h), _mod(f * g), _mod(e * h));
}

_Point _scalarMul(_Point point, BigInt scalar) {
  var result = _Point.identity;
  var addend = point;
  var k = scalar;
  while (k > BigInt.zero) {
    if (k.isOdd) result = _add(result, addend);
    addend = _add(addend, addend);
    k = k >> 1;
  }
  return result;
}

bool _pointsEqual(_Point a, _Point b) =>
    _mod(a.x * b.z) == _mod(b.x * a.z) && _mod(a.y * b.z) == _mod(b.y * a.z);

BigInt _littleEndian(List<int> bytes) {
  var value = BigInt.zero;
  for (var i = bytes.length - 1; i >= 0; i--) {
    value = (value << 8) | BigInt.from(bytes[i]);
  }
  return value;
}

/// Decode a compressed Edwards point; null if not a valid curve point.
_Point? _decodePoint(List<int> bytes) {
  if (bytes.length != 32) return null;
  final sign = (bytes[31] >> 7) & 1;
  final yBytes = List<int>.of(bytes)..[31] = bytes[31] & 0x7f;
  final y = _littleEndian(yBytes);
  if (y >= _p) return null; // non-canonical encoding
  final y2 = _mod(y * y);
  final u = _mod(y2 - BigInt.one);
  final v = _mod(_d * y2 + BigInt.one);
  var x = _mod(
    u * v.modInverse(_p),
  ).modPow((_p + BigInt.from(3)) ~/ BigInt.from(8), _p);
  if (_mod(x * x) != _mod(u * v.modInverse(_p))) {
    x = _mod(x * _i);
    if (_mod(x * x) != _mod(u * v.modInverse(_p))) return null;
  }
  if (x == BigInt.zero && sign == 1) return null;
  if ((x.isOdd ? 1 : 0) != sign) x = _p - x;
  return _Point(x, y, BigInt.one, _mod(x * y));
}

_Point get _basePoint {
  // By = 4/5; Bx is the even root (sign bit 0).
  final by = _mod(BigInt.from(4) * BigInt.from(5).modInverse(_p));
  final bytes = List<int>.filled(32, 0);
  var v = by;
  for (var i = 0; i < 32; i++) {
    bytes[i] = (v & BigInt.from(0xff)).toInt();
    v = v >> 8;
  }
  return _decodePoint(bytes)!;
}

bool _isSmallOrder(_Point point) =>
    _pointsEqual(_scalarMul(point, BigInt.from(8)), _Point.identity);

/// Verify an Ed25519 [signature] (64 bytes) over [message] for the
/// 32-byte [publicKey]. Returns false on any malformed input.
bool ed25519Verify(
  List<int> message,
  List<int> signature,
  List<int> publicKey,
) {
  if (signature.length != 64 || publicKey.length != 32) return false;
  final rBytes = signature.sublist(0, 32);
  final s = _littleEndian(signature.sublist(32));
  if (s >= _l) return false;
  final a = _decodePoint(publicKey);
  final r = _decodePoint(rBytes);
  if (a == null || r == null) return false;
  if (_isSmallOrder(a) || _isSmallOrder(r)) return false;
  final h = _littleEndian(sha512([...rBytes, ...publicKey, ...message])) % _l;
  final left = _scalarMul(_basePoint, s);
  final right = _add(r, _scalarMul(a, h));
  return _pointsEqual(left, right);
}

// ------------------------------------------------------------------- SHA-512
// BigInt implementation (messages here are small manifest payloads, so
// speed is irrelevant next to portability and auditability).

final List<BigInt> _sha512H = [
  BigInt.parse('6a09e667f3bcc908', radix: 16),
  BigInt.parse('bb67ae8584caa73b', radix: 16),
  BigInt.parse('3c6ef372fe94f82b', radix: 16),
  BigInt.parse('a54ff53a5f1d36f1', radix: 16),
  BigInt.parse('510e527fade682d1', radix: 16),
  BigInt.parse('9b05688c2b3e6c1f', radix: 16),
  BigInt.parse('1f83d9abfb41bd6b', radix: 16),
  BigInt.parse('5be0cd19137e2179', radix: 16),
];

final List<BigInt> _sha512K = [
  BigInt.parse('428a2f98d728ae22', radix: 16),
  BigInt.parse('7137449123ef65cd', radix: 16),
  BigInt.parse('b5c0fbcfec4d3b2f', radix: 16),
  BigInt.parse('e9b5dba58189dbbc', radix: 16),
  BigInt.parse('3956c25bf348b538', radix: 16),
  BigInt.parse('59f111f1b605d019', radix: 16),
  BigInt.parse('923f82a4af194f9b', radix: 16),
  BigInt.parse('ab1c5ed5da6d8118', radix: 16),
  BigInt.parse('d807aa98a3030242', radix: 16),
  BigInt.parse('12835b0145706fbe', radix: 16),
  BigInt.parse('243185be4ee4b28c', radix: 16),
  BigInt.parse('550c7dc3d5ffb4e2', radix: 16),
  BigInt.parse('72be5d74f27b896f', radix: 16),
  BigInt.parse('80deb1fe3b1696b1', radix: 16),
  BigInt.parse('9bdc06a725c71235', radix: 16),
  BigInt.parse('c19bf174cf692694', radix: 16),
  BigInt.parse('e49b69c19ef14ad2', radix: 16),
  BigInt.parse('efbe4786384f25e3', radix: 16),
  BigInt.parse('0fc19dc68b8cd5b5', radix: 16),
  BigInt.parse('240ca1cc77ac9c65', radix: 16),
  BigInt.parse('2de92c6f592b0275', radix: 16),
  BigInt.parse('4a7484aa6ea6e483', radix: 16),
  BigInt.parse('5cb0a9dcbd41fbd4', radix: 16),
  BigInt.parse('76f988da831153b5', radix: 16),
  BigInt.parse('983e5152ee66dfab', radix: 16),
  BigInt.parse('a831c66d2db43210', radix: 16),
  BigInt.parse('b00327c898fb213f', radix: 16),
  BigInt.parse('bf597fc7beef0ee4', radix: 16),
  BigInt.parse('c6e00bf33da88fc2', radix: 16),
  BigInt.parse('d5a79147930aa725', radix: 16),
  BigInt.parse('06ca6351e003826f', radix: 16),
  BigInt.parse('142929670a0e6e70', radix: 16),
  BigInt.parse('27b70a8546d22ffc', radix: 16),
  BigInt.parse('2e1b21385c26c926', radix: 16),
  BigInt.parse('4d2c6dfc5ac42aed', radix: 16),
  BigInt.parse('53380d139d95b3df', radix: 16),
  BigInt.parse('650a73548baf63de', radix: 16),
  BigInt.parse('766a0abb3c77b2a8', radix: 16),
  BigInt.parse('81c2c92e47edaee6', radix: 16),
  BigInt.parse('92722c851482353b', radix: 16),
  BigInt.parse('a2bfe8a14cf10364', radix: 16),
  BigInt.parse('a81a664bbc423001', radix: 16),
  BigInt.parse('c24b8b70d0f89791', radix: 16),
  BigInt.parse('c76c51a30654be30', radix: 16),
  BigInt.parse('d192e819d6ef5218', radix: 16),
  BigInt.parse('d69906245565a910', radix: 16),
  BigInt.parse('f40e35855771202a', radix: 16),
  BigInt.parse('106aa07032bbd1b8', radix: 16),
  BigInt.parse('19a4c116b8d2d0c8', radix: 16),
  BigInt.parse('1e376c085141ab53', radix: 16),
  BigInt.parse('2748774cdf8eeb99', radix: 16),
  BigInt.parse('34b0bcb5e19b48a8', radix: 16),
  BigInt.parse('391c0cb3c5c95a63', radix: 16),
  BigInt.parse('4ed8aa4ae3418acb', radix: 16),
  BigInt.parse('5b9cca4f7763e373', radix: 16),
  BigInt.parse('682e6ff3d6b2b8a3', radix: 16),
  BigInt.parse('748f82ee5defb2fc', radix: 16),
  BigInt.parse('78a5636f43172f60', radix: 16),
  BigInt.parse('84c87814a1f0ab72', radix: 16),
  BigInt.parse('8cc702081a6439ec', radix: 16),
  BigInt.parse('90befffa23631e28', radix: 16),
  BigInt.parse('a4506cebde82bde9', radix: 16),
  BigInt.parse('bef9a3f7b2c67915', radix: 16),
  BigInt.parse('c67178f2e372532b', radix: 16),
  BigInt.parse('ca273eceea26619c', radix: 16),
  BigInt.parse('d186b8c721c0c207', radix: 16),
  BigInt.parse('eada7dd6cde0eb1e', radix: 16),
  BigInt.parse('f57d4f7fee6ed178', radix: 16),
  BigInt.parse('06f067aa72176fba', radix: 16),
  BigInt.parse('0a637dc5a2c898a6', radix: 16),
  BigInt.parse('113f9804bef90dae', radix: 16),
  BigInt.parse('1b710b35131c471b', radix: 16),
  BigInt.parse('28db77f523047d84', radix: 16),
  BigInt.parse('32caab7b40c72493', radix: 16),
  BigInt.parse('3c9ebe0a15c9bebc', radix: 16),
  BigInt.parse('431d67c49c100d4c', radix: 16),
  BigInt.parse('4cc5d4becb3e42b6', radix: 16),
  BigInt.parse('597f299cfc657e2a', radix: 16),
  BigInt.parse('5fcb6fab3ad6faec', radix: 16),
  BigInt.parse('6c44198c4a475817', radix: 16),
];

final BigInt _mask64 = (BigInt.one << 64) - BigInt.one;

BigInt _rotr(BigInt x, int n) => ((x >> n) | (x << (64 - n))) & _mask64;

List<int> sha512(List<int> message) {
  final bitLength = message.length * 8;
  final padded = List<int>.of(message)..add(0x80);
  while (padded.length % 128 != 112) {
    padded.add(0);
  }
  for (var i = 15; i >= 0; i--) {
    padded.add((bitLength >> (8 * i)) & 0xff);
  }
  final h = List<BigInt>.of(_sha512H);
  for (var offset = 0; offset < padded.length; offset += 128) {
    final w = List<BigInt>.filled(80, BigInt.zero);
    for (var i = 0; i < 16; i++) {
      var word = BigInt.zero;
      for (var j = 0; j < 8; j++) {
        word = (word << 8) | BigInt.from(padded[offset + i * 8 + j]);
      }
      w[i] = word;
    }
    for (var i = 16; i < 80; i++) {
      final s0 = _rotr(w[i - 15], 1) ^ _rotr(w[i - 15], 8) ^ (w[i - 15] >> 7);
      final s1 = _rotr(w[i - 2], 19) ^ _rotr(w[i - 2], 61) ^ (w[i - 2] >> 6);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & _mask64;
    }
    var a = h[0], b = h[1], c = h[2], d = h[3];
    var e = h[4], f = h[5], g = h[6], hh = h[7];
    for (var i = 0; i < 80; i++) {
      final s1 = _rotr(e, 14) ^ _rotr(e, 18) ^ _rotr(e, 41);
      final ch = (e & f) ^ ((~e & _mask64) & g);
      final t1 = (hh + s1 + ch + _sha512K[i] + w[i]) & _mask64;
      final s0 = _rotr(a, 28) ^ _rotr(a, 34) ^ _rotr(a, 39);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final t2 = (s0 + maj) & _mask64;
      hh = g;
      g = f;
      f = e;
      e = (d + t1) & _mask64;
      d = c;
      c = b;
      b = a;
      a = (t1 + t2) & _mask64;
    }
    final vars = [a, b, c, d, e, f, g, hh];
    for (var i = 0; i < 8; i++) {
      h[i] = (h[i] + vars[i]) & _mask64;
    }
  }
  final out = <int>[];
  for (final word in h) {
    for (var i = 7; i >= 0; i--) {
      out.add(((word >> (8 * i)) & BigInt.from(0xff)).toInt());
    }
  }
  return out;
}
