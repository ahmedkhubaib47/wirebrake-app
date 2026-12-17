/// Pinned Ed25519 public keys for signed update bundles.
///
/// The app trusts a bundle only if its key_id appears here AND the
/// envelope's public_key_b64 matches the pinned value exactly. A key
/// served by the backend is never trusted on its own.
///
/// This map is intentionally EMPTY until a production key is generated
/// with backend/tools/generate_bundle_key.py: with no pin, every bundle
/// is rejected and the app keeps its built-in model/taxonomy
/// (fail-closed). To enable bundle updates:
///   1. Run the generate script; store the private seed only in the
///      backend secret store / environment.
///   2. Add the printed `'key_id': 'public_key_b64'` entry below.
///   3. Ship that app build BEFORE configuring the backend key.
/// Rotation: pin the next key alongside the current one, ship, switch
/// the backend, then remove the old pin in a later release. Full
/// procedure in docs/signed-bundles.md.
library;

class BundleConfig {
  const BundleConfig._();

  /// key_id -> base64-encoded 32-byte Ed25519 public key.
  static const Map<String, String> pinnedPublicKeys = {
    // 'ed25519-0123456789abcdef': '<base64 public key from generate script>',
  };
}
