"""Fly-by sounds: the whoosh you hear when a shot only just misses you (synthesised from scratch, no samples).

Each clip is a pass-by: it starts a moment before the shot is closest, swells, then falls in pitch and level as
it goes away (a hand-shaped Doppler curve). flyby.qc fires the sound at the closest point, so the swell is short.
  flyby/rocket.wav   Rocket Launcher   sharp band-passed hiss-whoosh
  flyby/zing.wav     CCC Laser Cannon  thin high whine
  flyby/snap1..3.wav Chaingun Cannon   supersonic crack with a tiny zip tail
  flyby/dash.wav     Rob Dob dash      mid whoosh with a faint electronic buzz
  flyby/pickle.wav   Pickle Surprise   wet, wobbly swish
  flyby/heavy.wav    Wheelman Cannon   low, wide rush of air
  flyby/net.wav      Cyrax Net         flapping, ropey whoosh

Deterministic (seeded noise, no clock), so zz_flyby.pk3 is byte-identical on every build.

  python -I make_flyby_sounds.py --wav-dir <dir>                       writes <dir>/flyby/*.wav
  python -I make_flyby_sounds.py --pk3 <zz_flyby.pk3> [--verify-repro]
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
PEAK = 29000


class BandPass:
    """Chamberlin state-variable filter; cutoff and resonance may change every sample."""

    def __init__(self) -> None:
        self.low = 0.0
        self.band = 0.0

    def step(self, x: float, fc: float, q: float) -> tuple:
        f = 2 * math.sin(math.pi * min(fc, 7000.0) / RATE)
        self.low += f * self.band
        high = x - self.low - self.band / q
        self.band += f * high
        return self.low, self.band, high


def pass_curve(t: float, t0: float, width: float, bend: float) -> tuple:
    """(pitch factor, level) of a source passing at t0: above 1 on approach, below 1 going away."""
    u = (t - t0) / width
    pitch = 1.0 - bend * math.tanh(u)
    level = 1.0 / (1.0 + u * u) if u < 0 else 1.0 / (1.0 + 0.45 * u * u)
    return pitch, level


def edges(t: float, dur: float) -> float:
    return min(1.0, t / 0.003, (dur - t) / 0.008)


def to_wav(s: list) -> bytes:
    peak = max(abs(x) for x in s) or 1.0
    pcm = array.array("h", [int(round(x / peak * PEAK)) for x in s])
    out = io.BytesIO()
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(pcm.tobytes())
    return out.getvalue()


def noise_whoosh(seed: int, dur: float, t0: float, width: float, bend: float, bands: tuple, wobble=None) -> list:
    """Noise through moving band-passes. bands: (centre Hz, Q, gain). wobble(t) scales the cutoff, if given."""
    rng = random.Random(seed)
    filters = [BandPass() for _ in bands]
    s = []
    for i in range(int(RATE * dur)):
        t = i / RATE
        pitch, level = pass_curve(t, t0, width, bend)
        w = wobble(t) if wobble else 1.0
        x = rng.uniform(-1, 1)
        v = 0.0
        for flt, (fc, q, gain) in zip(filters, bands):
            v += gain * flt.step(x, fc * pitch * w, q)[1]
        s.append(v * level * edges(t, dur))
    return s


def rocket() -> bytes:
    s = noise_whoosh(4101, 0.55, 0.05, 0.06, 0.45, ((3400, 1.4, 1.0), (7000, 2.0, 0.35), (520, 1.0, 0.45)))
    return to_wav(s)


def zing() -> bytes:
    dur, t0 = 0.36, 0.04
    rng = random.Random(4102)
    hiss = BandPass()
    phase = 0.0
    s = []
    for i in range(int(RATE * dur)):
        t = i / RATE
        pitch, level = pass_curve(t, t0, 0.045, 0.38)
        f = 3300 * pitch * (1 + 0.012 * math.sin(2 * math.pi * 37 * t))
        phase += 2 * math.pi * f / RATE
        v = math.sin(phase) + 0.22 * math.sin(2 * phase) + 0.08 * math.sin(3 * phase)
        v += 0.5 * hiss.step(rng.uniform(-1, 1), 5200 * pitch, 3.0)[1]
        s.append(v * level * edges(t, dur))
    return to_wav(s)


def snap(seed: int, crack_ms: float, zip_hz: float) -> bytes:
    dur = 0.09
    rng = random.Random(seed)
    hp = BandPass()
    zf = BandPass()
    c = crack_ms / 1000
    s = []
    for i in range(int(RATE * dur)):
        t = i / RATE
        v = 0.0
        if t < c:  # N-wave: the sonic boom of a passing bullet
            v += 1.0 - 2.0 * t / c
        v += 0.9 * hp.step(rng.uniform(-1, 1), 6500, 0.8)[2] * math.exp(-t / 0.004)
        pitch = 1.0 - 0.6 * min(1.0, t / 0.06)
        v += 0.35 * zf.step(rng.uniform(-1, 1), zip_hz * pitch, 4.0)[1] * math.exp(-t / 0.03)
        s.append(v * min(1.0, (dur - t) / 0.008))
    return to_wav(s)


def dash() -> bytes:
    dur, t0 = 0.5, 0.05
    base = noise_whoosh(4104, dur, t0, 0.08, 0.4, ((1200, 0.9, 1.0), (2600, 1.6, 0.35)))
    s = []
    phase = 0.0
    for i, v in enumerate(base):
        t = i / RATE
        pitch, level = pass_curve(t, t0, 0.08, 0.4)
        phase += 2 * math.pi * 230 * pitch / RATE
        buzz = 1.0 if math.sin(phase) > 0 else -1.0
        s.append(v + 0.05 * buzz * level * edges(t, dur))
    return to_wav(s)


def pickle() -> bytes:
    dur = 0.5
    wet = noise_whoosh(4105, dur, 0.05, 0.07, 0.5, ((700, 1.1, 1.0), (1500, 6.0, 0.35)),
                       wobble=lambda t: 1.0 + 0.4 * math.sin(2 * math.pi * 17 * t))
    s = []
    for i, v in enumerate(wet):
        t = i / RATE
        blip = 0.0
        if 0.06 < t < 0.14:  # a little bloop, like something squishy going past
            u = (t - 0.06) / 0.08
            blip = 0.5 * math.sin(2 * math.pi * (380 + 520 * u) * t) * math.sin(math.pi * u)
        s.append(v + blip * 0.6)
    return to_wav(s)


def heavy() -> bytes:
    dur, t0 = 0.7, 0.06
    air = noise_whoosh(4106, dur, t0, 0.11, 0.35, ((260, 0.7, 1.0), (900, 1.0, 0.55), (2400, 1.4, 0.18)))
    s = []
    phase = 0.0
    for i, v in enumerate(air):
        t = i / RATE
        pitch, level = pass_curve(t, t0, 0.11, 0.35)
        phase += 2 * math.pi * 62 * pitch / RATE
        s.append(v + 0.12 * math.sin(phase) * level * edges(t, dur))
    return to_wav(s)


def net() -> bytes:
    flap = noise_whoosh(4107, 0.5, 0.05, 0.08, 0.3, ((1500, 1.0, 1.0), (520, 1.2, 0.6)))
    s = []
    for i, v in enumerate(flap):
        t = i / RATE
        s.append(v * (0.35 + 0.65 * abs(math.sin(2 * math.pi * 11 * t))))
    return to_wav(s)


def sounds() -> dict:
    return {
        "flyby/rocket.wav": rocket(),
        "flyby/zing.wav": zing(),
        "flyby/snap1.wav": snap(4131, 0.9, 5200),
        "flyby/snap2.wav": snap(4132, 1.1, 4600),
        "flyby/snap3.wav": snap(4133, 0.8, 5800),
        "flyby/dash.wav": dash(),
        "flyby/pickle.wav": pickle(),
        "flyby/heavy.wav": heavy(),
        "flyby/net.wav": net(),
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
    ap.add_argument("--wav-dir", type=Path, help="write <dir>/flyby/*.wav")
    ap.add_argument("--pk3", type=Path, help="write zz_flyby.pk3")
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
