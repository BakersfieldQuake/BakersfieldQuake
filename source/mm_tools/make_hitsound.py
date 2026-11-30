"""Hit sounds: tactile low-mid impact "thwack / crunch" when a shot lands (no metallic bell "ding").

Synthesised from scratch deterministically (no samples):
  - Pitch-swept membrane thump (fundamental dropping rapidly on impact + damped 2nd harmonic warmth)
  - Crisp 3 ms transient snap (no high ringing overtones)
  - Stronger, deeper impact punch with higher damage tiers:
      mmhit1.wav  under 25 damage   (tight light tap)
      mmhit2.wav  25-59 damage      (punchy mid thump)
      mmhit3.wav  60 and up         (heavy meaty crunch/thud)
hitsound.qc picks the file and plays it only on the attacker's client.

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

# (filename, start_hz, end_hz, decay_s, dur_s, snap_amt)
TIERS = (
    ("misc/mmhit1.wav", 340.0, 165.0, 0.016, 0.055, 0.42),
    ("misc/mmhit2.wav", 285.0, 125.0, 0.022, 0.075, 0.50),
    ("misc/mmhit3.wav", 230.0, 88.0,  0.030, 0.095, 0.62),
)


def hit_thwack(f_start: float, f_end: float, decay: float, dur: float, snap_amt: float, seed: int) -> bytes:
    rng = random.Random(seed)
    n = int(RATE * dur)
    s = []
    phase = 0.0
    lp = 0.0
    lp2 = 0.0
    for i in range(n):
        t = i / RATE
        attack = min(1.0, t / 0.0006)
        # Rapid pitch drop gives a crisp meaty impact thump instead of a ringing tone
        f_inst = f_end + (f_start - f_end) * math.exp(-t / 0.010)
        phase += 2.0 * math.pi * f_inst / RATE
        env = math.exp(-t / decay)
        body = math.sin(phase) * env + 0.24 * math.sin(phase * 2.0) * math.exp(-t / (decay * 0.55))

        # Tight band-limited transient snap (~3 ms), smoothed so there is no metallic ping
        snap = 0.0
        if t < 0.0045:
            lp += 0.35 * (rng.uniform(-1.0, 1.0) - lp)
            lp2 += 0.35 * (lp - lp2)
            snap = snap_amt * lp2 * math.exp(-t / 0.0014)

        tail = min(1.0, (dur - t) / 0.005)
        s.append(attack * tail * (body + snap))
    peak = max(abs(x) for x in s) or 1.0
    pcm = array.array("h", [int(round(x / peak * 28500)) for x in s])
    out = io.BytesIO()
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    return out.getvalue()


def sounds() -> dict:
    return {
        name: hit_thwack(fs, fe, dec, dur, snap, 2900 + k)
        for k, (name, fs, fe, dec, dur, snap) in enumerate(TIERS)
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
