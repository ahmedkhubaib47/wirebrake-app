#!/usr/bin/env python3
"""Generate an Ed25519 bundle-signing keypair for WireBrake.

Usage:
    python backend/tools/generate_bundle_key.py

Prints the environment variables for the backend and the public key to
pin in the app (app/lib/core/services/bundle_config.dart). The private
seed is printed once, to your terminal only: put it straight into the
deployment secret store / environment. Never commit it, never paste it
into an issue, chat, or document. See docs/signed-bundles.md for the
rotation procedure.
"""

from __future__ import annotations

import base64
import hashlib

from nacl.signing import SigningKey


def main() -> None:
    key = SigningKey.generate()
    seed_b64 = base64.b64encode(bytes(key)).decode("ascii")
    public_b64 = base64.b64encode(bytes(key.verify_key)).decode("ascii")
    key_id = "ed25519-" + hashlib.sha256(
        bytes(key.verify_key)).hexdigest()[:16]
    print("# Backend environment (secret store only -- never commit):")
    print(f"WIREBRAKE_BUNDLE_SIGNING_KEY={seed_b64}")
    print(f"WIREBRAKE_BUNDLE_KEY_ID={key_id}")
    print()
    print("# Pin in app/lib/core/services/bundle_config.dart:")
    print(f"#   '{key_id}': '{public_b64}',")
    print()
    print("# Ship an app build containing the pin BEFORE switching the")
    print("# backend to this key, or installed apps will reject bundles.")


if __name__ == "__main__":
    main()
