"""pytest tools/safety_pack"""

from __future__ import annotations

import sys
from collections import Counter
from datetime import date
from pathlib import Path

import pytest
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import ec

sys.path.insert(0, str(Path(__file__).parent))
import build_pack as bp  # noqa: E402

HEAD = "Company_Phone_Number,Created_Date,Subject\n"
DAY = date(2026, 12, 23)


def csv_of(*numbers: str) -> bytes:
    return (HEAD + "".join(f"{n},2026-12-22,Other\n" for n in numbers)).encode()


def build(files, previous=None):
    return bp.build(files, DAY, previous, min_files=1, min_numbers=1)


def test_needs_several_complaints():
    pack = build([csv_of("4042550123", "4042550199"),
                  csv_of("14042550123"), csv_of("(404) 255-0123")])
    assert pack["numbers"] == {"4042550123": 3}
    assert pack["version"] == "20261223"
    assert pack["platforms"]


def test_official_numbers_are_never_listed():
    chase = "8009359935"
    assert chase in bp.official_numbers()
    pack = build([csv_of(*[chase] * 50, *["4042550123"] * 3)])
    assert chase not in pack["numbers"]


def test_bad_numbers_are_ignored():
    counts: Counter = Counter()
    assert bp.count_file(csv_of("", "911", "0000000000", "1234567890"),
                         counts) == 0


def test_wrong_file_fails():
    with pytest.raises(bp.BuildError):
        build([b"<html>blocked</html>"])


def test_too_few_files_or_numbers_fails():
    with pytest.raises(bp.BuildError):
        bp.build([csv_of("4042550123")], DAY, None)
    with pytest.raises(bp.BuildError):
        build([csv_of("4042550123")])


def test_sudden_change_fails():
    many = {str(4042550000 + i): 3 for i in range(100)}
    with pytest.raises(bp.BuildError):
        build([csv_of(*["4042550123"] * 3)], previous={"numbers": many})


def test_signature_and_key_type():
    def pem(curve):
        return ec.generate_private_key(curve).private_bytes(
            serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
            serialization.NoEncryption()).decode()
    signature, public = bp.sign(b"pack", pem(ec.SECP256R1()))
    assert signature and public
    with pytest.raises(bp.BuildError):
        bp.sign(b"pack", pem(ec.SECP384R1()))
