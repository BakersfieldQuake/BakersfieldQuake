"""Build reproducible zz_willdozer.pk3 overlay for BakersfieldQuake.

Usage:
  python -I source/mm_tools/build_willdozer_pk3.py [output_pk3] [--verify-repro]

Stages all generated assets inside a temporary directory cleanly (leaving no generated
binaries in the repo tree), combines them with the curated Will voice WAVs under
source/mm_tools/will_dozer/assets/sound/will_dozer/v_*.wav, and packs a deterministic
zip overlay:
  - progs/will_player.md3 and progs/will_player.png
  - progs/will_dozer.md3
  - progs/will_dozer.md3_{0,1}.skin
  - progs/wd_*.png
  - scripts/will_dozer.shader
  - sound/will_dozer/*.wav
"""
from __future__ import annotations

import argparse
import hashlib
import shutil
import sys
import tempfile
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
WD_DIR = HERE / "will_dozer"
VOICE_SRC_DIR = WD_DIR / "assets" / "sound" / "will_dozer"

if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))
if str(WD_DIR) not in sys.path:
    sys.path.insert(0, str(WD_DIR))

import build_bakersfieldish_pk3  # noqa: E402
import build_city_props  # noqa: E402
import build_will_audio  # noqa: E402
import build_will_dozer_md3  # noqa: E402
import build_will_player  # noqa: E402

STORE_EXTS = {".png", ".jpg", ".jpeg", ".ogg"}


def _build_staged_pk3(out_pk3: Path) -> bytes:
    with tempfile.TemporaryDirectory() as tmp:
        stage = Path(tmp) / "assets"
        stage_snd = stage / "sound" / "will_dozer"
        stage_snd.mkdir(parents=True, exist_ok=True)

        # Copy checked-in Will voice WAVs
        voice_wavs = sorted(VOICE_SRC_DIR.glob("v_*.wav"))
        if not voice_wavs:
            raise FileNotFoundError(f"No v_*.wav clips found in {VOICE_SRC_DIR}")
        for wav in voice_wavs:
            shutil.copy2(wav, stage_snd / wav.name)

        # Build Will, realistic AO-baked 3D Will Dozer MD3, glow aura, city props, glass/boulder debris & deterministic SFX
        build_will_player.build_player(stage / "progs")
        build_will_dozer_md3.build_md3(stage)
        build_city_props.build_all(stage)
        build_bakersfieldish_pk3.build_textures(stage / "progs")
        build_bakersfieldish_pk3.build_models(stage / "progs")
        build_will_audio.synth_sfx(stage_snd)

        entries: list[tuple[str, Path]] = []
        for p in sorted(stage.rglob("*")):
            if p.is_file():
                entries.append((p.relative_to(stage).as_posix(), p))
        entries.sort(key=lambda item: item[0])

        out_pk3.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(out_pk3, "w") as zf:
            for arcname, src in entries:
                zi = zipfile.ZipInfo(arcname, date_time=(1980, 1, 1, 0, 0, 0))
                zi.external_attr = 0o644 << 16
                if src.suffix.lower() in STORE_EXTS:
                    zi.compress_type = zipfile.ZIP_STORED
                    zf.writestr(zi, src.read_bytes())
                else:
                    zi.compress_type = zipfile.ZIP_DEFLATED
                    zf.writestr(zi, src.read_bytes(), compresslevel=9)

        data = out_pk3.read_bytes()
        digest = hashlib.sha256(data).hexdigest()[:16]
        print(f"Built {out_pk3} ({len(entries)} files, {len(data) / 1e6:.2f} MB, sha256:{digest})")
        return data


def main() -> None:
    ap = argparse.ArgumentParser(description="Build reproducible zz_willdozer.pk3")
    ap.add_argument(
        "output",
        nargs="?",
        default=str(HERE.parent.parent / "build" / "zz_willdozer.pk3"),
        help="Output .pk3 path",
    )
    ap.add_argument(
        "--verify-repro",
        action="store_true",
        help="Build twice independently and verify identical SHA-256 bytes",
    )
    args = ap.parse_args()
    out_pk3 = Path(args.output)
    b1 = _build_staged_pk3(out_pk3)
    if args.verify_repro:
        with tempfile.TemporaryDirectory() as tmp2:
            b2 = _build_staged_pk3(Path(tmp2) / out_pk3.name)
        if b1 != b2:
            raise SystemExit(
                f"ERROR: zz_willdozer.pk3 build is not deterministic! "
                f"{hashlib.sha256(b1).hexdigest()[:16]} != {hashlib.sha256(b2).hexdigest()[:16]}"
            )
        print(f"Verified byte-for-byte reproducible: sha256={hashlib.sha256(b1).hexdigest()[:16]}")


if __name__ == "__main__":
    main()
