# Signed update bundles

> **Historical.** The app stopped including this verifier in 3.0. Updates
> now use signed safety lists: [safety-lists.md](safety-lists.md). The
> backend endpoint described here still exists but the app does not call it.

`GET /v1/bundle` returns an Ed25519-signed manifest so the app can tell
a genuine typology/model update from one served by a compromised or
spoofed server. The previous hash-only manifest detected corruption,
not malice: a hash served by the same server proves nothing.

## Envelope

```json
{
  "payload": {
    "version": "1.0.0",
    "engine_version": "...",
    "typologies": [ ... ],
    "signal_types": [ ... ],
    "model": {"version": "...", "sha256": "...", "url": "/v1/bundle/model"},
    "released_at": "2026-12-16T00:00:00Z",
    "bundle_sha256": "<sha256 of canonical payload core>"
  },
  "signature_b64": "<64-byte Ed25519 signature, base64>",
  "public_key_b64": "<32-byte Ed25519 public key, base64>",
  "algorithm": "ed25519",
  "key_id": "ed25519-<first 16 hex of sha256(public key)>"
}
```

- The signature covers the **canonical JSON** of `payload`: object keys
  sorted recursively, compact separators, UTF-8, non-ASCII unescaped.
  Payload values are restricted to strings, integers, booleans, null,
  arrays, and objects (no floats — their rendering is not portable).
- `payload.bundle_sha256` is the SHA-256 of the canonical payload
  *without* that field (corruption check). `payload.model.sha256`
  binds the model weights: verify downloaded weights against it before
  use — the signature over the payload is what makes that digest
  trustworthy.
- `public_key_b64` in the envelope is informational only. The app
  trusts a bundle only when `key_id` is pinned in
  `app/lib/core/services/bundle_config.dart` and the envelope key
  matches the pin exactly.

## App verification (fail closed)

`BundleService.verifyResponseBody` / `verifyEnvelope`
(`app/lib/core/services/bundle_service.dart`) must gate any bundle
application: unsigned, tampered, wrong-algorithm, unpinned-key, or
key-mismatched bundles throw `BundleRejected` and the app keeps its
built-in model/taxonomy. Only read update data from the verified
`payload`, never from unsigned envelope fields.

Verification is pure Dart with no new dependency: the engine is
dependency-free and no maintained Ed25519 package was available
offline, so the app implements cofactorless Ed25519 verification
(`[S]B == R + [H(R||A||M)]A`, `S < L`, canonical encodings,
small-order points rejected) plus SHA-512, both over `BigInt`.
Verification needs no secrets or randomness. Correctness is pinned by
a cross-language test vector generated with PyNaCl
(`backend/tests/test_signed_bundle.py` ↔
`app/test/bundle_verify_test.dart`, fixed test seed — never a real key).

Note: the app does not fetch bundles yet. When fetching is wired up,
the response body must pass through `BundleService` before anything
from it is applied, and model weights must be checked against the
signed `model.sha256`.

## Backend key handling

- `WIREBRAKE_BUNDLE_SIGNING_KEY`: base64-encoded 32-byte Ed25519 seed,
  from the environment / secret store only. Never commit it, never put
  it in an image layer or document.
- `WIREBRAKE_BUNDLE_KEY_ID` (optional): stable identifier; defaults to
  `ed25519-<sha256(public key)[:16]>`.
- **No key configured → `GET /v1/bundle` returns 503.** The backend
  never serves an unsigned bundle. A malformed key also returns 503.
- `WIREBRAKE_ALLOW_DEV_KEY=1` (local development only): sign with an
  ephemeral per-process key (`key_id: dev-ephemeral`). No shipped app
  pins that key, so production apps reject those bundles. Never set
  this in production.

## Generating and pinning a production key

```bash
python backend/tools/generate_bundle_key.py
```

1. Put the printed `WIREBRAKE_BUNDLE_SIGNING_KEY` /
   `WIREBRAKE_BUNDLE_KEY_ID` into the backend secret store (not yet
   active if rotating — see below).
2. Add the printed `'key_id': 'public_key_b64'` entry to
   `BundleConfig.pinnedPublicKeys` in
   `app/lib/core/services/bundle_config.dart`.
3. Ship that app build **before** the backend starts signing with the
   key, or installed apps will reject every bundle (they keep working
   on the built-in model — rejection is safe, just stale).

Until step 2 ships, the pin map is empty and the app rejects all
bundles by design.

## Rotation and compromise

Routine rotation:

1. Generate the new key; add its pin **alongside** the current pin.
2. Ship the app build with both pins; wait for reasonable adoption.
3. Switch the backend environment to the new key.
4. Remove the old pin in a later app release.

Compromise of the private seed: anyone holding it can sign bundles
that pinned apps accept, so treat it like a release-signing key
(secret store, least-privilege access, no copies in repos or chats).
If compromised, rotate as above but remove the old pin in the same
release that adds the new one, and switch the backend immediately;
apps that have not updated will keep accepting the compromised key
until they do — there is no server-side revocation channel, which is
the main limitation of pinning. A second limitation: signatures do
not prevent rollback to an older, validly signed bundle; when bundle
fetching is wired up, the app should also refuse a `released_at`
older than the bundle it already has.
