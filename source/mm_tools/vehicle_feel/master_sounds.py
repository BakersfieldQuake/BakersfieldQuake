#!/usr/bin/env python3
"""Turn the raw ElevenLabs mp3s (generate_raw.py) into the game's sounds: assets/*.ogg, mono 44.1 kHz.

    python master_sounds.py <raw dir> [name ...]

Needs ffmpeg and numpy. Run by hand when a sound changes and commit assets/; CI only packs them (build_vehfeel_pk3.py).

Continuous sounds are short windowed "grains" that the QC starts again before the last one has faded (a looping sample
cannot change pitch while it plays in this engine). A Hann window and a hop of half its length add up to constant volume:
  engines  <set>_id / _lo / _hi   0.56 s, next after 0.28 s at pitch 100 (VF_HOP in veh_feel.qc)
  parked   <set>_idle             2.0 s, every 1.0 s
  tyres    *_skid slide_wet scrape 0.6 s, every 0.3 s
  fire     fire_small fire_big steam 1.8 s, every 0.9 s
For engines the hop is cut where the recording repeats itself best (autocorrelation), so the overlap does not phase.
"""
import os, subprocess, sys
import numpy as np

SR = 44100
HOP = 0.28
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets")


def load(p):
    d = subprocess.run(["ffmpeg", "-v", "error", "-threads", "4", "-i", p, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
                       capture_output=True, check=True).stdout
    return np.frombuffer(d, np.float32).astype(np.float64)


def save(name, x, q=4):
    os.makedirs(OUT, exist_ok=True)
    x = np.clip(x, -0.98, 0.98); p = os.path.join(OUT, name + ".ogg")
    for _ in range(4):          # vorbis overshoots loud peaks by up to 2.5 dB, and the game then cuts them off: turn it down until they fit
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(q), p],
                       input=x.astype(np.float32).tobytes(), check=True)
        pk = float(np.max(np.abs(load(p))))
        if pk <= 0.985: break
        x = x * 0.96 / pk


def rms(x):
    return float(np.sqrt(np.mean(x * x)) + 1e-9)


def band(x, lo, hi):
    f = np.fft.rfftfreq(len(x), 1 / SR); X = np.fft.rfft(x)
    g = np.ones_like(f)
    if lo: g *= 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 4)
    if hi: g *= 1 / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * g, len(x))


def limit(x, target, drive=1.0):
    """to rms target, peaks rounded off"""
    x = x * (target / rms(x)) * drive
    return np.tanh(x * 0.95) / 0.95


def resample(x, n):
    return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)


def hann(n):
    return 0.5 - 0.5 * np.cos(2 * np.pi * np.arange(n) / n)


def even(g):
    """a windowed grain that is started again every half length: take the pulsing out of the sum"""
    h = len(g) // 2; y = np.tile(g[:h] + g[h:2 * h], 3); b = int(0.1 * SR)
    env = np.sqrt(np.convolve(y * y, np.ones(b) / b, "same"))[h:2 * h]
    k = np.clip((rms(y) / (env + 1e-6)), 0.25, 4) ** 0.85
    return g[:2 * h] * np.concatenate([k, k])


def best_period(x, lo=0.25, hi=0.31):
    """(start, lag) in samples where x repeats itself best"""
    d = 8; y = band(x, 40, 2200)[::d]; sr = SR / d; best = (-9, 0, 0)
    a0, a1 = int(0.35 * sr), int(len(y) - (2 * hi + 0.35) * sr)
    for t in range(a0, max(a0 + 1, a1), int(0.04 * sr)):
        for L in range(int(lo * sr), int(hi * sr)):
            a, b = y[t:t + L], y[t + L:t + 2 * L]
            c = float(a @ b / (np.sqrt((a @ a) * (b @ b)) + 1e-9))
            if c > best[0]: best = (c, t * d, L * d)
    # to the sample
    c0, t, L = best; z = band(x, 40, 5000); top = (-9, L)
    for l in range(L - 2 * d, L + 2 * d + 1):
        a, b = z[t:t + l], z[t + l:t + 2 * l]
        if len(b) < l: continue
        c = float(a @ b / (np.sqrt((a @ a) * (b @ b)) + 1e-9))
        if c > top[0]: top = (c, l)
    return top[0], t, top[1]


def engine(x, target):
    x = band(x, 50, 9000)
    x = x / rms(x) + 0.9 * band(x, 300, 5000) / (rms(band(x, 300, 5000)) + 0.35 * rms(x))      # so small speakers hear it too
    c, t, L = best_period(x)
    g = resample(x[t:t + 2 * L], int(2 * HOP * SR))
    return even(limit(g, target) * hann(len(g))), c


def steady(x, dur):
    """the loudest stretch of dur seconds that stays even"""
    n = int(dur * SR); b = int(0.05 * SR); e = np.array([rms(x[i:i + b]) for i in range(0, len(x) - b, b)]); k = n // b
    s = [(np.mean(e[i:i + k]) - 1.2 * np.std(e[i:i + k]), i) for i in range(2, max(3, len(e) - k - 1))]
    i = max(s)[1] * b
    g = x[i:i + n]
    return np.pad(g, (0, n - len(g)))


def grain(x, dur, target, lo=60, hi=12000):
    g = steady(band(x, lo, hi), dur)
    # even out the volume inside the grain, or the loop pumps
    b = int(0.04 * SR); env = np.sqrt(np.convolve(g * g, np.ones(b) / b, "same")) + 1e-4
    g = g * np.minimum(3, rms(g) / env) ** 0.6
    return even(limit(g, target) * hann(len(g)))


def shot(x, target, drive=1.0, sub=0.0, lo=30, tail=-48, pre=0.004):
    x = band(x, lo, None); pk = np.max(np.abs(x)); thr = pk * 0.06
    i = max(0, int(np.argmax(np.abs(x) > thr)) - int(pre * SR)); x = x[i:]
    b = int(0.03 * SR); e = np.array([rms(x[j:j + b]) for j in range(0, len(x) - b, b)])
    live = np.nonzero(e > np.max(e) * 10 ** (tail / 20))[0]
    x = x[: min(len(x), (live[-1] + 2) * b)].copy()
    if sub:
        t = np.arange(len(x)) / SR; f = 30 + 52 * np.exp(-t * 7); ph = 2 * np.pi * np.cumsum(f) / SR
        x = x / np.max(np.abs(x)) + sub * np.sin(ph) * np.exp(-t * 3.6) * np.minimum(1, t / 0.006)
    n = min(len(x) // 3, int(0.12 * SR)); x[-n:] *= np.linspace(1, 0, n) ** 1.5
    loud = rms(x[: int(0.5 * SR)]); x = np.tanh(x * target / loud * drive * 0.95) / 0.95
    return x


SETS = "truck sedan van coupe rig bus gt golf tuk".split()
# name: (rms of the first half second, drive, synthetic sub bass)
SHOTS = {
    "boom_car1": (0.60, 1.7, 0.7), "boom_car2": (0.60, 1.7, 0.7), "boom_car3": (0.60, 1.7, 0.6),
    "boom_heavy1": (0.62, 1.8, 0.9), "boom_heavy2": (0.62, 1.8, 0.9), "boom_kart1": (0.5, 1.4, 0.35), "boom_kart2": (0.5, 1.4, 0.35),
    "boom_far": (0.26, 1, 0.3), "boom_second": (0.36, 1.1, 0.5), "tank_boom": (0.64, 1.9, 1.0),
    "debris": (0.16, 1, 0), "ignite": (0.28, 1.1, 0.3), "backfire1": (0.30, 1.1, 0.2), "backfire2": (0.26, 1.1, 0.1),
    "crash1": (0.30, 1.1, 0.25), "crash2": (0.30, 1.1, 0.25), "crash_heavy": (0.34, 1.15, 0.5), "bump1": (0.2, 1, 0.15), "bump2": (0.2, 1, 0.1),
    "kart_crash": (0.24, 1, 0.1), "land1": (0.24, 1, 0.25), "land2": (0.28, 1.05, 0.4), "land_kart": (0.2, 1, 0.1), "splash": (0.2, 1, 0),
    "whoosh": (0.16, 1, 0), "nitro": (0.2, 1, 0), "rkt_fire": (0.3, 1.1, 0.3), "rkt_load": (0.16, 1, 0), "rkt_lock": (0.12, 1, 0),
    "rkt_up": (0.16, 1, 0), "roof_thud": (0.22, 1, 0.15),
}
SKIDS = {"kart_skid": 0.14, "tank_skid": 0.2, "dozer_skid": 0.18, "slide_wet": 0.15, "scrape": 0.16}


def main():
    raw = sys.argv[1]; want = set(sys.argv[2:]); log = []
    def go(n): return not want or n in want
    def r(n): return load(os.path.join(raw, n + ".mp3"))
    for s in SETS + ["tank", "kart"]:
        loud = {"tank": 0.24, "rig": 0.2, "bus": 0.2, "gt": 0.2, "golf": 0.15, "kart": 0.15}.get(s, 0.18)
        if go(s + "_idle"):
            x = r(s + "_idle"); g, c = engine(x, loud * 0.8); save(s + "_id", g); log.append((s + "_id", c))
            if s != "tank": save(s + "_idle", grain(x, 2.0, loud * 0.75, 38, 9000))
        for k in ("lo", "hi"):
            if s != "kart" and go(s + "_" + k):
                g, c = engine(r(s + "_" + k), loud * (1 if k == "lo" else 1.08)); save(s + "_" + k, g); log.append((s + "_" + k, c))
        if go(s + "_start"): save(s + "_start", shot(r(s + "_start"), 0.2))
        if s != "tank":
            if go(s + "_horn"): save(s + "_horn", shot(r(s + "_horn"), 0.2, lo=80))
        if s not in ("kart", "tank") and go(s + "_skid"): save(s + "_skid", grain(r(s + "_skid"), 0.6, 0.16, 120))
    for i in range(1, 7):
        for k in ("lo", "hi"):
            n = "kart%d_%s" % (i, k)
            if go(n): g, c = engine(r(n), 0.16 if k == "lo" else 0.17); save(n, g); log.append((n, c))
    for n, t in SKIDS.items():
        if go(n): save(n, grain(r(n), 0.6, t, 70))
    for n, t in (("fire_small", 0.12), ("fire_big", 0.2), ("steam", 0.08)):
        if go(n): save(n, grain(r(n), 1.8, t, 45))
    for n, (t, d, sub) in SHOTS.items():
        x = r(n) if go(n) else None
        if n == "boom_kart1" and go(n): x = x * np.minimum(1, np.exp(-(np.arange(len(x)) / SR - 0.5) * 1.6))      # its spring is louder than its bang
        if go(n): save(n, shot(x, t, d, sub), 5 if n.startswith(("boom", "tank")) else 4)
    for n, c in log: print("%-10s repeat %.2f" % (n, c))


if __name__ == "__main__":
    main()
