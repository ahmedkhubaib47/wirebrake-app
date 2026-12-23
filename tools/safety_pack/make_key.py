"""Make the signing key for the safety lists. Run once, on your own computer.

    pip install cryptography
    python tools/safety_pack/make_key.py lists-key.pem

The file is the private key. Put its contents in the GitHub secret
SAFETY_LISTS_PRIVATE_KEY, keep one offline copy, and never commit it.
The printed line is the public key: it goes in the repository variable
WIREBRAKE_LISTS_KEY. See docs/safety-lists.md.
"""

from __future__ import annotations

import base64
import os
import sys

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec


def public_key_b64(key: ec.EllipticCurvePrivateKey) -> str:
    return base64.b64encode(key.public_key().public_bytes(
        serialization.Encoding.DER,
        serialization.PublicFormat.SubjectPublicKeyInfo)).decode("ascii")


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    key = ec.generate_private_key(ec.SECP256R1())
    pem = key.private_bytes(serialization.Encoding.PEM,
                            serialization.PrivateFormat.PKCS8,
                            serialization.NoEncryption())
    # O_EXCL: never overwrite an existing key. 0600: owner only.
    fd = os.open(sys.argv[1], os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "wb") as out:
        out.write(pem)
    print(public_key_b64(key))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
