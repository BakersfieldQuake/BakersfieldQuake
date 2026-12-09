#!/usr/bin/env python3
"""Build the reproducible BakersfieldQuake overlay package: zz_grenade.pk3.

Never touches bakersfield.pk3 or quake15/q15.pk3!
Extracts the regular Combat+ grenade model (progs/grenade.mdl) from
quake15/q15.pk3 so it overrides the JohnWave head grenade in bakersfield.pk3.

Usage:
  python -I source/mm_tools/build_grenade_pk3.py <path to q15.pk3> [out_pk3] [--verify-repro]
"""
from __future__ import annotations

import argparse
import hashlib
import sys
import tempfile
import zipfile
from pathlib import Path

FIXED_DATE = (1980, 1, 1, 0, 0, 0)
FILE_ATTR = 0o100644 << 16
GRENADE_ENTRY = "progs/grenade.mdl"


def build_pk3(q15_pk3: Path, out_pk3: Path) -> None:
    if not q15_pk3.is_file():
        sys.exit(f"missing base q15.pk3: {q15_pk3}")

    with zipfile.ZipFile(q15_pk3, "r") as src:
        try:
            data = src.read(GRENADE_ENTRY)
        except KeyError:
            sys.exit(f"{q15_pk3} does not contain {GRENADE_ENTRY}")

    if data[:4] != b"IDPO":
        sys.exit(f"{GRENADE_ENTRY} in {q15_pk3} has unexpected header {data[:4]!r} (expected b'IDPO')")

    out_pk3.parent.mkdir(parents=True, exist_ok=True)
    tmp = out_pk3.with_suffix(".pk3.tmp")
    with zipfile.ZipFile(tmp, "w") as zf:
        info = zipfile.ZipInfo(GRENADE_ENTRY, date_time=FIXED_DATE)
        info.external_attr = FILE_ATTR
        info.create_system = 3
        info.compress_type = zipfile.ZIP_DEFLATED
        zf.writestr(info, data, compresslevel=9)
    tmp.replace(out_pk3)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("q15_pk3", type=Path, help="Path to quake15/q15.pk3")
    ap.add_argument("out_pk3", type=Path, nargs="?", help="Output zz_grenade.pk3 path")
    ap.add_argument("--verify-repro", action="store_true", help="Build twice and verify identical SHA-256")
    args = ap.parse_args()

    out_pk3 = args.out_pk3 or (Path.cwd() / "zz_grenade.pk3")
    build_pk3(args.q15_pk3, out_pk3)
    digest = hashlib.sha256(out_pk3.read_bytes()).hexdigest()
    print(f"wrote {out_pk3} ({out_pk3.stat().st_size} bytes, sha256={digest})")

    if args.verify_repro:
        with tempfile.TemporaryDirectory() as td:
            second = Path(td) / "zz_grenade_second.pk3"
            build_pk3(args.q15_pk3, second)
            digest2 = hashlib.sha256(second.read_bytes()).hexdigest()
            if digest != digest2:
                sys.exit(f"reproducibility check failed: {digest} != {digest2}")
        print("reproducibility check passed (byte-identical)")


if __name__ == "__main__":
    main()
