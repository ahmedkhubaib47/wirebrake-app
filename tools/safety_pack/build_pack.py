"""Build and sign the safety lists the app downloads.

Numbers: FTC Do Not Call complaint files (public domain, updated each
weekday). The FTC does not verify complaints and callers fake numbers, so
one complaint is not enough: a number needs MIN_COMPLAINTS in the window.
Official callback numbers are always left out.

Platforms: data/safety_pack.json, edited by a person. Names are never
added by this script.

The build fails, and the old lists stay published, when the source looks
wrong: too few files, too few numbers, or a sudden change in size.

    python tools/safety_pack/build_pack.py --out dist \
        [--previous old/pack.json] [--from-dir folder-of-csv]

The private key is read from SAFETY_LISTS_PRIVATE_KEY.
"""

from __future__ import annotations

import argparse
import base64
import csv
import io
import json
import os
import re
import sys
import urllib.error
import urllib.request
from collections import Counter
from datetime import date, timedelta
from pathlib import Path

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec

REPO = Path(__file__).resolve().parents[2]
SOURCE = ("https://www.ftc.gov/sites/default/files/"
          "DNC_Complaint_Numbers_{day}.csv")
WINDOW_DAYS = 30
MIN_FILES = 12
MIN_COMPLAINTS = 3
MIN_NUMBERS = 500
MAX_NUMBERS = 200_000
MAX_CHANGE = 3.0
VALID = re.compile(r"[2-9]\d{2}[2-9]\d{6}")


class BuildError(Exception):
    pass


def official_numbers() -> set[str]:
    text = (REPO / "engine/lib/src/directory.dart").read_text("utf-8")
    found = set(re.findall(r"phone: '(\d{10})'", text))
    if len(found) < 5:
        raise BuildError("could not read the official numbers")
    return found


def count_file(raw: bytes, counts: Counter) -> int:
    """Add one CSV file. Returns rows used."""
    reader = csv.reader(io.StringIO(raw.decode("utf-8", "replace")))
    header = [re.sub(r"[^a-z]", "", h.lower()) for h in next(reader, [])]
    if "companyphonenumber" not in header:
        raise BuildError(f"unexpected columns: {header[:8]}")
    column = header.index("companyphonenumber")
    used = 0
    for row in reader:
        if len(row) <= column:
            continue
        digits = re.sub(r"\D", "", row[column])
        if len(digits) == 11 and digits[0] == "1":
            digits = digits[1:]
        if VALID.fullmatch(digits):
            counts[digits] += 1
            used += 1
    return used


def download(today: date) -> list[bytes]:
    files = []
    for back in range(WINDOW_DAYS + 1):
        day = today - timedelta(days=back)
        if day.weekday() >= 5:  # weekend data is in Monday's file
            continue
        request = urllib.request.Request(
            SOURCE.format(day=day.isoformat()),
            headers={"User-Agent": "WireBrake-safety-lists/3.0"})
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                files.append(response.read(50_000_000))
        except (urllib.error.URLError, TimeoutError) as error:
            print(f"skipped {day}: {error}", file=sys.stderr)
    return files


def build(files: list[bytes], today: date, previous: dict | None,
          min_files: int = MIN_FILES, min_numbers: int = MIN_NUMBERS) -> dict:
    if len(files) < min_files:
        raise BuildError(f"only {len(files)} daily files; need {min_files}")
    counts: Counter = Counter()
    for raw in files:
        count_file(raw, counts)
    for number in official_numbers():
        counts.pop(number, None)
    kept = sorted(((n, c) for n, c in counts.items() if c >= MIN_COMPLAINTS),
                  key=lambda item: (-item[1], item[0]))[:MAX_NUMBERS]
    if len(kept) < min_numbers:
        raise BuildError(f"only {len(kept)} numbers; need {min_numbers}")
    if previous and previous.get("numbers"):
        ratio = len(kept) / len(previous["numbers"])
        if not 1 / MAX_CHANGE <= ratio <= MAX_CHANGE:
            raise BuildError(f"size changed {ratio:.2f}x since the last list; "
                             "check the source by hand")
    platforms = json.loads(
        (REPO / "data/safety_pack.json").read_text("utf-8"))["platforms"]
    return {
        "schema": 1,
        "version": today.strftime("%Y%m%d"),
        "generated": today.isoformat(),
        "numbers": dict(sorted(kept)),
        "platforms": platforms,
    }


def sign(pack: bytes, pem: str) -> tuple[bytes, str]:
    key = serialization.load_pem_private_key(pem.encode(), password=None)
    if not (isinstance(key, ec.EllipticCurvePrivateKey)
            and isinstance(key.curve, ec.SECP256R1)):
        raise BuildError("the signing key must be an ECDSA P-256 key")
    signature = key.sign(pack, ec.ECDSA(hashes.SHA256()))
    key.public_key().verify(signature, pack, ec.ECDSA(hashes.SHA256()))
    public = key.public_key().public_bytes(
        serialization.Encoding.DER,
        serialization.PublicFormat.SubjectPublicKeyInfo)
    return signature, base64.b64encode(public).decode("ascii")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--previous", type=Path)
    parser.add_argument("--from-dir", type=Path)
    parser.add_argument("--public-key", default="",
                        help="fail unless the private key matches this one")
    args = parser.parse_args()
    today = date.today()
    previous = None
    if args.previous and args.previous.is_file():
        previous = json.loads(args.previous.read_text("utf-8"))
    pem = os.environ.get("SAFETY_LISTS_PRIVATE_KEY", "")
    try:
        if not pem:
            raise BuildError("SAFETY_LISTS_PRIVATE_KEY is not set")
        files = ([p.read_bytes() for p in sorted(args.from_dir.glob("*.csv"))]
                 if args.from_dir else download(today))
        pack = build(files, today, previous)
        raw = json.dumps(pack, separators=(",", ":")).encode("utf-8")
        signature, public = sign(raw, pem)
        if args.public_key and public != args.public_key:
            raise BuildError("the private key does not match the app's key")
    except BuildError as error:
        print(f"not published: {error}", file=sys.stderr)
        return 1
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "pack.json").write_bytes(raw)
    (args.out / "pack.sig").write_bytes(signature)
    print(f"{len(pack['numbers'])} numbers, {len(pack['platforms'])} "
          f"platforms, {len(raw)} bytes, version {pack['version']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
