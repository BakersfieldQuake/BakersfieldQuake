"""Hit sounds: crisp, audible tactile hit-confirmation "tick / thwack" when a shot lands.

Synthesised from scratch deterministically (no samples):
  - Clear struck-metal/polymer transient (modes 1 : 2.18 : 3.92) that cuts through gunfire & explosions
  - Crisp 2.5 ms broadband snap + punchy low-mid thump on impact
  - Distinct rising feedback with higher damage tiers:
      mmhit1.wav  under 25 damage   (tight crisp tap)
      mmhit2.wav  25-59 damage      (punchier mid hit)
      mmhit3.wav  60 and up         (heavy high-presence impact)
hitsound.qc picks the file and CSQC plays it locally at the player's viewpoint.

Deterministic (seeded noise, no clock), so zz_hitsound.pk3 is byte-identical on every build.

  python -I make_hitsound.py --wav-dir <dir>                       writes <dir>/misc/mmhit1..3.wav
  python -I make_hitsound.py --pk3 <zz_hitsound.pk3> [--verify-repro]
"""
import argparse
import array
import hashlib
import io
import math
import random
import sys
import wave
import zipfile
from pathlib import Path

RATE = 44100
FIXED_DATE = (1980, 1, 1, 0, 0, 0)
FILE_ATTR = 0o100644 << 16
MODES = ((1.0, 1.00, 0.055), (2.18, 0.48, 0.026), (3.92, 0.22, 0.012))   # (ratio, gain, decay_s)

# (filename, base_hz, length_scale, thump_hz)
TIERS = (
    ("misc/mmhit1.wav", 980.0,  1.00, 240.0),
    ("misc/mmhit2.wav", 1260.0, 1.08, 210.0),
    ("misc/mmhit3.wav", 1580.0, 1.18, 175.0),
)


def hit_confirm(f0: float, length: float, f_thump: float, seed: int) -> bytes:
    rng = random.Random(seed)
    dur = 0.135 * length
    n = int(RATE * dur)
    s = []
    phase_thump = 0.0
    lp = 0.0
    for i in range(n):
        t = i / RATE
        attack = min(1.0, t / 0.0006)
        v = 0.0
        for ratio, gain, decay in MODES:
            v += gain * math.sin(2.0 * math.pi * f0 * ratio * t) * math.exp(-t / (decay * length))
        # Tactile chesty punch underneath the high-presence tick
        f_inst = (f_thump * 0.55) + (f_thump * 0.45) * math.exp(-t / 0.012)
        phase_thump += 2.0 * math.pi * f_inst / RATE
        v += 0.45 * math.sin(phase_thump) * math.exp(-t / (0.022 * length))
        # Crisp 2.5 ms filtered noise attack transient
        if t < 0.0025:
            lp += 0.55 * (rng.uniform(-1.0, 1.0) - lp)
            v += 0.60 * lp * (1.0 - t / 0.0025)
        tail = min(1.0, (dur - t) / 0.004)
        s.append(attack * tail * v)
    peak = max(abs(x) for x in s) or 1.0
    pcm = array.array("h", [int(round(x / peak * 29500)) for x in s])
    out = io.BytesIO()
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    return out.getvalue()


def sounds() -> dict:
    return {
        name: hit_confirm(f0, ln, ft, 2900 + k)
        for k, (name, f0, ln, ft) in enumerate(TIERS)
    }


def write_pk3(path: Path) -> str:
    path.parent.mkdir(parents=True, exist_ok=True)
    snd = sounds()
    with zipfile.ZipFile(path, "w") as z:
        for name in sorted(snd):
            info = zipfile.ZipInfo("sound/" + name, date_time=FIXED_DATE)
            info.external_attr = FILE_ATTR
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, snd[name], compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    print(f"{path}: {', '.join(sorted(snd))} sha256 {digest}")
    return digest


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--wav-dir", type=Path, help="write <dir>/misc/mmhit1..3.wav")
    ap.add_argument("--pk3", type=Path, help="write zz_hitsound.pk3")
    ap.add_argument("--verify-repro", action="store_true", help="build the pk3 twice and require identical bytes")
    a = ap.parse_args()
    if not a.wav_dir and not a.pk3:
        ap.error("give --wav-dir and/or --pk3")
    if a.wav_dir:
        for name, data in sounds().items():
            p = a.wav_dir / name
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(data)
            print("wrote", p)
    if a.pk3:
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
