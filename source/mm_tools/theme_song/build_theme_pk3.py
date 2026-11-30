#!/usr/bin/env python3
"""Pack the main menu theme song into zz_theme.pk3 (sound/bako/theme.ogg), played by source/menu_qc/menu_theme.qc.

The ogg is committed as is, not encoded here: Vorbis encoders differ between versions, and players would re-download
it for nothing. To replace the song (1.5 s of silence at the end before it loops; LOOPSTART=0 is what loops it):
  ffmpeg -i song.wav -af apad=pad_dur=1.5 -map_metadata -1 -c:a libvorbis -q:a 5 -fflags +bitexact -flags:a +bitexact \
         -metadata LOOPSTART=0 assets/theme.ogg

  python -I build_theme_pk3.py --pk3 <zz_theme.pk3> [--verify-repro]
"""
import argparse
import hashlib
import sys
import zipfile
from pathlib import Path

SOURCE = Path(__file__).resolve().parent / "assets" / "theme.ogg"
ENTRY = "sound/bako/theme.ogg"
FIXED_DATE = (1980, 1, 1, 0, 0, 0)
FILE_ATTR = 0o100644 << 16


def write_pk3(path: Path) -> str:
    data = SOURCE.read_bytes()
    if data[:4] != b"OggS" or b"LOOPSTART=0" not in data[:8192]:
        sys.exit(f"{SOURCE}: not an Ogg file tagged LOOPSTART=0 (the theme would play once and stop)")
    path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path, "w") as z:
        info = zipfile.ZipInfo(ENTRY, date_time=FIXED_DATE)
        info.external_attr = FILE_ATTR
        info.compress_type = zipfile.ZIP_STORED
        z.writestr(info, data)
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    print(f"{path}: {ENTRY} sha256 {digest}")
    return digest


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--pk3", type=Path, required=True, help="write zz_theme.pk3")
    ap.add_argument("--verify-repro", action="store_true", help="build the pk3 twice and require identical bytes")
    a = ap.parse_args()
    first = write_pk3(a.pk3)
    if a.verify_repro:
        tmp = a.pk3.with_suffix(".repro.pk3")
        second = write_pk3(tmp)
        tmp.unlink()
        if first != second:
            sys.exit("NOT REPRODUCIBLE: two builds differ")
        print("reproducible: OK")


if __name__ == "__main__":
    main()
