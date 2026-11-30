"""Builds zz_menufont.pk3: crisp readable sans-serif menu fonts (DroidSans).

    python -I source/mm_tools/menufont/build_menufont_pk3.py [output_pk3] [--verify-repro]

Reproducible: fixed 1980-01-01 zip timestamps, sorted entry order, fixed permissions, ZIP_DEFLATED.
"""
import argparse
import hashlib
import zipfile
from pathlib import Path

FIXED_DATE = (1980, 1, 1, 0, 0, 0)
FILE_ATTR = 0o100644 << 16

HERE = Path(__file__).resolve().parent
ASSETS = HERE / "assets"


def build_pk3(out_path: Path) -> bytes:
    reg = ASSETS / "DroidSans.ttf"
    bold = ASSETS / "DroidSans-Bold.ttf"
    for p in (reg, bold):
        if not p.is_file():
            raise FileNotFoundError(f"missing font asset: {p}")

    entries = {
        "fonts/menu_droid.ttf": reg.read_bytes(),
        "fonts/menu_droid_bold.ttf": bold.read_bytes(),
    }

    out_path.parent.mkdir(parents=True, exist_ok=True)
    tmp = out_path.with_suffix(".pk3.tmp")
    with zipfile.ZipFile(tmp, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for name in sorted(entries):
            info = zipfile.ZipInfo(name, date_time=FIXED_DATE)
            info.external_attr = FILE_ATTR
            info.create_system = 3
            info.compress_type = zipfile.ZIP_DEFLATED
            zf.writestr(info, entries[name])
    tmp.replace(out_path)
    return out_path.read_bytes()


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("out_pk3", type=Path, nargs="?", default=Path("zz_menufont.pk3"), help="Output zz_menufont.pk3 path")
    ap.add_argument("--verify-repro", action="store_true", help="Build twice and assert identical SHA-256")
    args = ap.parse_args()

    b1 = build_pk3(args.out_pk3)
    h1 = hashlib.sha256(b1).hexdigest()
    if args.verify_repro:
        b2 = build_pk3(args.out_pk3)
        h2 = hashlib.sha256(b2).hexdigest()
        if h1 != h2:
            raise SystemExit(f"Reproducibility check failed: {h1} != {h2}")
    print(f"wrote {args.out_pk3} ({len(b1)} bytes, sha256={h1})")


if __name__ == "__main__":
    main()
