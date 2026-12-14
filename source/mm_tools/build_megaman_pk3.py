"""Builds zz_megaman.pk3 cleanly and reproducibly from source:
  - progs/v_megaman.md3 (stabilized Mega-Slinger Mk.II viewmodel: zero shooting wheel jitter/collapse)

Usage:
    python -I source/mm_tools/build_megaman_pk3.py [output pk3]
"""
import argparse
import os
import sys
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import md3lib
import mmw_animations

FIXED_DATE = (1980, 1, 1, 0, 0, 0)
FILE_ATTR = 0o100644 << 16


def build_v_megaman_bytes() -> bytes:
    """Build progs/v_megaman.md3 bytes via mmw_animations with stabilized wheel curves."""
    surfs, names = mmw_animations.build_slinger_gun_md3_surfaces()
    nf = len(surfs[0]["frames"])
    with tempfile.TemporaryDirectory() as td:
        out_md3 = os.path.join(td, "v_megaman.md3")
        md3lib.write(out_md3, dict(name="v_megaman", surfaces=surfs, nframes=nf, frame_names=names))
        with open(out_md3, "rb") as f:
            return f.read()


def write_pk3(out_path: Path, entries: dict[str, bytes]) -> None:
    """Write a deterministic pk3 with sorted deflated entries."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    tmp = out_path.with_suffix(".pk3.tmp")
    if tmp.exists():
        tmp.unlink()
    with zipfile.ZipFile(tmp, "w") as zf:
        for name in sorted(entries):
            info = zipfile.ZipInfo(name, date_time=FIXED_DATE)
            info.create_system = 3
            info.external_attr = FILE_ATTR
            zf.writestr(info, entries[name], compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)
    tmp.replace(out_path)


def build_zz_megaman(out_pk3: Path) -> Path:
    """Build BakersfieldQuake/zz_megaman.pk3 cleanly and deterministically."""
    entries = {
        "progs/v_megaman.md3": build_v_megaman_bytes(),
    }
    write_pk3(out_pk3, entries)
    return out_pk3


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("out_pk3", nargs="?", default="zz_megaman.pk3")
    args = ap.parse_args()
    out = build_zz_megaman(Path(args.out_pk3))
    print(f"wrote {out} ({out.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
