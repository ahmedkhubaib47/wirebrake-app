// Cross-language signed-bundle verification tests.
//
// The vector below was generated in Python with PyNaCl from the fixed
// test seed bytes 0..31 (see backend/tests/test_signed_bundle.py, which
// asserts the same signature). It is a published test vector, never a
// real signing key. If Dart canonicalization or Ed25519 verification
// drifts from the backend, these tests fail.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wirebrake/core/services/bundle_service.dart';

const _keyId = 'ed25519-56475aa75463474c';
const _publicKeyB64 = 'A6EHv/POEL4dcN0Y50vAmWfk1jCbpQ1fHdyGZBJVMbg=';
const _signatureB64 =
    'WVdCFFBIAtaHzjwb3rlJ4buG9TCtX/vvp12SH8qcFQGzVCraoojB7dY2WthgkWuf36GQKHHoRA/Yq3K8jxPEBA==';

Map<String, dynamic> _payload() => {
  'version': '1.0.0',
  'engine_version': 'test',
  'released_at': '2026-12-16T00:00:00Z',
  'model': {'version': 'v1', 'sha256': 'abc123', 'url': '/v1/bundle/model'},
  'typologies': [
    {'id': 'bank_impersonation', 'name': 'Bank impersonation'},
  ],
};

Map<String, dynamic> _envelope() => {
  'payload': _payload(),
  'signature_b64': _signatureB64,
  'public_key_b64': _publicKeyB64,
  'algorithm': 'ed25519',
  'key_id': _keyId,
};

const _service = BundleService(pinnedKeys: {_keyId: _publicKeyB64});

void main() {
  test('canonical JSON matches the backend byte-for-byte', () {
    expect(
      canonicalJson(_payload()),
      '{"engine_version":"test","model":{"sha256":"abc123",'
      '"url":"/v1/bundle/model","version":"v1"},'
      '"released_at":"2026-12-16T00:00:00Z","typologies":'
      '[{"id":"bank_impersonation","name":"Bank impersonation"}],'
      '"version":"1.0.0"}',
    );
  });

  test('sha512 matches known digests', () {
    String hex(List<int> bytes) =>
        bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    expect(
      hex(sha512(utf8.encode('abc'))),
      'ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a'
      '2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f',
    );
    expect(
      hex(sha512(const [])),
      'cf83e1357eefb8bdf1542850d66d8007d620e4050b5715dc83f4a921d36ce9ce'
      '47d0d13c5d85f2b0ff8318d2877eec2f63b931bd47417a81a538327af927da3e',
    );
  });

  test('valid PyNaCl-signed bundle is accepted', () {
    final verified = _service.verifyEnvelope(_envelope());
    expect(verified.keyId, _keyId);
    expect(verified.payload['version'], '1.0.0');
    // Same through the raw-body entry point a fetcher would use.
    final viaBody = _service.verifyResponseBody(jsonEncode(_envelope()));
    expect(viaBody.payload['released_at'], '2026-12-16T00:00:00Z');
  });

  test('tampered payload is rejected', () {
    final envelope = _envelope();
    (envelope['payload'] as Map<String, dynamic>)['released_at'] =
        '2999-01-01T00:00:00Z';
    expect(
      () => _service.verifyEnvelope(envelope),
      throwsA(isA<BundleRejected>()),
    );
  });

  test('tampered signature is rejected', () {
    final envelope = _envelope();
    final sig = base64Decode(_signatureB64)..[0] ^= 1;
    envelope['signature_b64'] = base64Encode(sig);
    expect(
      () => _service.verifyEnvelope(envelope),
      throwsA(isA<BundleRejected>()),
    );
  });

  test('unsigned bundle is rejected', () {
    final envelope = _envelope()..remove('signature_b64');
    expect(
      () => _service.verifyEnvelope(envelope),
      throwsA(isA<BundleRejected>()),
    );
    final empty = _envelope()..['signature_b64'] = '';
    expect(
      () => _service.verifyEnvelope(empty),
      throwsA(isA<BundleRejected>()),
    );
  });

  test('unpinned key and key mismatch are rejected', () {
    // Default service: no production pin configured yet, fail closed.
    expect(
      () => const BundleService().verifyEnvelope(_envelope()),
      throwsA(isA<BundleRejected>()),
    );
    final wrongId = _envelope()..['key_id'] = 'ed25519-0000000000000000';
    expect(
      () => _service.verifyEnvelope(wrongId),
      throwsA(isA<BundleRejected>()),
    );
    // Attacker keypair claiming the pinned key_id.
    final swapped = _envelope()
      ..['public_key_b64'] = base64Encode(List<int>.filled(32, 7));
    expect(
      () => _service.verifyEnvelope(swapped),
      throwsA(isA<BundleRejected>()),
    );
  });

  test('wrong algorithm and malformed envelopes are rejected', () {
    final envelope = _envelope()..['algorithm'] = 'none';
    expect(
      () => _service.verifyEnvelope(envelope),
      throwsA(isA<BundleRejected>()),
    );
    expect(
      () => _service.verifyResponseBody('not json'),
      throwsA(isA<BundleRejected>()),
    );
    expect(
      () => _service.verifyResponseBody('{"payload":{}}'),
      throwsA(isA<BundleRejected>()),
    );
  });
}
