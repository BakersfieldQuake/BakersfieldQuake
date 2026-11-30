"""THE JOHN BOMB: sounds (22050 Hz mono 16-bit, like the rest of the mod), into <game>/sound/johnbomb/.

  activate / swell / explode / wave    the user's four remixes from "funny remixes" (see REMIXES)
  click / match                        lighting the wick: a lighter click, then a match strike
  fuse / clunk / quake / boom / can_launch / can_clank / tornado / money / pickup
                      synthesised, or layered from sounds already in the game's pk3s (jb_bomb_boom, cash_register,
                      cash_flutter, jv_fly02 "My name is John", jb_match_light).

python3 build_jbm_sounds.py [--remixes DIR] [--game DIR] [--pk3dir DIR]
"""
import argparse
import io
import os
import subprocess
import sys
import tempfile
import zipfile

import numpy as np
import scipy.io.wavfile as wavfile
from scipy import signal

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
SR = 22050
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.abspath(os.path.join(HERE, "..")))
import jbm_key as jk  # noqa: E402

REMIX_DIR = os.path.join(jk.SOUND_ROOT, "funny remixes")
RNG = np.random.default_rng(1999)


def to_float(x):
    if x.dtype == np.uint8:
        x = (x.astype(np.float32) - 128.0) / 128.0
    elif x.dtype == np.int16:
        x = x.astype(np.float32) / 32768.0
    elif x.dtype == np.int32:
        x = x.astype(np.float32) / 2147483648.0
    else:
        x = x.astype(np.float32)
    if x.ndim > 1:
        x = x.mean(axis=1)
    return x


def resample(x, sr_from, sr_to=SR):
    if sr_from == sr_to:
        return x
    g = np.gcd(int(sr_from), int(sr_to))
    return signal.resample_poly(x, sr_to // g, sr_from // g).astype(np.float32)


def load_wav(data_or_path):
    sr, x = wavfile.read(io.BytesIO(data_or_path) if isinstance(data_or_path, (bytes, bytearray)) else data_or_path)
    return resample(to_float(x), sr)


def norm(x, peak=0.93):
    m = float(np.max(np.abs(x))) or 1.0
    return (x / m * peak).astype(np.float32)


def fade(x, a=0.005, b=0.03):
    x = x.copy()
    na, nb = int(a * SR), int(b * SR)
    if na:
        x[:na] *= np.linspace(0, 1, na)
    if nb:
        x[-nb:] *= np.linspace(1, 0, nb)
    return x


def save(path, x):
    x = np.clip(x, -1, 1)
    wavfile.write(path, SR, np.round(x * 32767).astype(np.int16))


def ffmpeg_filter(x, af, sr=SR):
    """Run x through an ffmpeg audio filter chain (chorus, flanger, aecho, rubberband...)."""
    with tempfile.TemporaryDirectory() as td:
        a, b = os.path.join(td, "a.wav"), os.path.join(td, "b.wav")
        save(a, x)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", a, "-af", af, "-ar", str(sr), "-ac", "1", b], check=True)
        return load_wav(b)


def reverb(x, secs=1.6, wet=0.35, damp=3000):
    n = int(secs * SR)
    t = np.arange(n) / SR
    ir = RNG.standard_normal(n).astype(np.float32) * np.exp(-t * 6.9 / secs)
    ir = signal.lfilter(*signal.butter(2, damp / (SR / 2)), ir).astype(np.float32)
    ir[0] = 0
    ir /= np.sqrt((ir ** 2).sum()) + 1e-9
    y = signal.fftconvolve(np.concatenate([x, np.zeros(n, np.float32)]), ir)[: len(x) + n]
    dry = np.concatenate([x, np.zeros(n, np.float32)])
    return (dry * (1 - wet) + y * wet * 2.2).astype(np.float32)


def denoise(x, floor_db=-30.0):
    """Spectral gate: the 8-bit hiss sits under the voice; subtract a noise profile from the quietest frames."""
    f, t, Z = signal.stft(x, SR, nperseg=1024, noverlap=768)
    mag = np.abs(Z)
    prof = np.percentile(mag, 12, axis=1, keepdims=True)
    gain = np.clip((mag - 1.6 * prof) / np.maximum(mag, 1e-9), 10 ** (floor_db / 20), 1)
    gain = signal.convolve2d(gain, np.ones((3, 5)) / 15, mode="same", boundary="symm")
    _, y = signal.istft(Z * gain, SR, nperseg=1024, noverlap=768)
    return y[: len(x)].astype(np.float32)


def eq_warm(x):
    lo = signal.lfilter(*signal.butter(2, 180 / (SR / 2), "low"), x)
    hp = signal.lfilter(*signal.butter(2, 70 / (SR / 2), "high"), x)
    pres = signal.lfilter(*signal.butter(2, [1800 / (SR / 2), 4200 / (SR / 2)], "band"), x)
    return (hp + 0.35 * lo + 0.35 * pres).astype(np.float32)


def onsets(x, thr=0.25):
    """Syllable starts: rises of the 20 ms envelope through thr of its max."""
    win = int(0.02 * SR)
    env = np.sqrt(np.convolve(x ** 2, np.ones(win) / win, "same"))
    env /= env.max() + 1e-9
    above = env > thr
    return [i for i in range(1, len(x)) if above[i] and not above[i - 1]]


# The user's own remixes (outside git, like the source videos): when each one plays is set in johnbomb.qc
REMIXES = {
    "activate": "good-good-good__broken-cd.wav",                 # the wick has caught
    "swell": "superwave-reversed__super-slow-talk.wav",          # builds up to the blast
    "explode": "superwave-wobble__broken-cd.wav",                # the blast and the can storm
    "wave": "superwave-wobble__super-slow-talk.wav",             # inside the water tornado
    "hello_wind": "hello-2__wind-up.wav",                        # the blast draws one of explode / wave / these two
    "hello_ghost": "hello-2__ghost.wav",
    # picking the bomb up: one of these at random
    "pickup0": "../bakoquake remixes/friends-thats-good__yodel.wav",
    "pickup1": "../bakoquake remixes/funny-quakeahh__yodel.wav",
    "pickup2": "../bakoquake remixes/funny-heh__slide-whistle.wav",
    "pickup3": "../bakoquake remixes/funny-gg__yodel.wav",
    "pickup4": "../bakoquake remixes/funny-goooood__ta-da.wav",
    "pickup5": "../bakoquake remixes/friends-interesting__ta-da.wav",
    "pickup6": "../bakoquake remixes/friends-gowewd__yodel.wav",
    "pickup7": "../bakoquake remixes/funny-huh__gremlin.wav",
    "pickup8": "../bakoquake remixes/funny-durr__ta-da.wav",
    "pickup9": "fart3__yodel.wav",
    "pickup10": "chicken__yodel.wav",
    "pickup11": "calc__ta-da.wav",
    "pickup12": "../bakoquake remixes/funny-quakeahh__slide-whistle.wav",
    "pickup13": "../bakoquake remixes/friends-no__slide-whistle.wav",
    "army1": "../bakoquake remixes/john-bird-jv-fly09__clone-army.wav",    # inside the water wave
    "army2": "../bakoquake remixes/john-bird-jv-fly15__clone-army.wav",
    # the tornado barrage, from both remix folders
    "crazy0": "../bakoquake remixes/friends-johnnnny__spiral-up.wav",
    "crazy1": "../bakoquake remixes/friends-johnnnny__slide-whistle.wav",
    "crazy2": "../bakoquake remixes/friends-wave__spiral-down.wav",
    "crazy3": "../bakoquake remixes/friends-wave__gremlin.wav",
    "crazy4": "../bakoquake remixes/funny-waveofhair__spiral-up.wav",
    "crazy5": "../bakoquake remixes/funny-waveofhair__tiny-crowd.wav",
    "crazy6": "damnit-my-wave__yodel.wav",
    "crazy7": "damnit-my-wave__opera.wav",
    "crazy8": "../bakoquake remixes/john-bird-jv-fly07__yodel.wav",
    "crazy9": "../bakoquake remixes/john-bird-jv-fly02__spiral-up.wav",
    "crazy10": "../bakoquake remixes/john-bird-jb-ask-hairspray__falling-down-stairs.wav",
    "crazy11": "../bakoquake remixes/john-bird-jv-fly03__polka.wav",
    "crazy12": "../bakoquake remixes/bikes-bell-ring__polka.wav",
    "crazy13": "../bakoquake remixes/bikes-bell-ring__clone-army.wav",
    "throw1": "../bakoquake remixes/john-bird-jv-fly04__wind-down.wav",    # pressing fire: one of these three
    "throw2": "../bakoquake remixes/john-bird-jv-fly05__wind-down.wav",
    "throw3": "../bakoquake remixes/john-bird-jv-fly06__wind-down.wav",
}


# the spin and explosion clips are pushed up to this RMS level (dBFS) so they sit on top of the mayhem; the sound
# channel is already at full volume, so the loudness has to be in the file
LOUD = {**{"crazy%d" % i: -10.0 for i in range(14)}, **{"pickup%d" % i: -11.0 for i in range(14)}, "army1": -7.5, "army2": -7.5, "throw1": -9.0, "throw2": -9.0, "throw3": -9.0, "swell": -8.0, "explode": -7.5, "wave": -7.5, "hello_wind": -7.5, "hello_ghost": -8.0}


def rms_db(y):
    return 20 * np.log10(np.sqrt(np.mean(y ** 2)) + 1e-9)


def maximize(y, target_db):
    """Soft-clip limiter: raise the drive until the clip reaches target_db, peaks staying at 0.97."""
    drive = 1.0
    out = y
    while drive < 12.0 and rms_db(out) < target_db:
        drive *= 1.12
        out = norm(np.tanh(drive * y / 0.97), 0.97)
    return out


# John saying "floating" (cut from his "Hmm, they seem to be floating"), as he says it, with one quiet echo after
# (stretching or a heavy echo made the word unrecognisable)
FLOATING_SRC = os.path.join(jk.SOUND_ROOT, "Larry Clips/Larry John Memes/_celeb_John/hmfloating.wav")
FLOATING_CUT = (1.36, 2.06)


def floating(src, out):
    x = load_wav(src)
    word = fade(norm(x[int(FLOATING_CUT[0] * SR):int(FLOATING_CUT[1] * SR)], 0.97), 0.012, 0.05)
    y = ffmpeg_filter(np.concatenate([word, np.zeros(int(0.6 * SR), np.float32)]), "aecho=1.0:0.9:520:0.22")
    y = maximize(norm(y, 0.97), -10.0)
    save(os.path.join(out, "floating.wav"), fade(y, 0.003, 0.1))
    print("  floating    %.2f s  <- %s" % (len(y) / SR, os.path.basename(src)))


def remixes(folder, out):
    for name, src in sorted(REMIXES.items()):
        y = norm(load_wav(os.path.join(folder, src)), 0.97)
        if name in LOUD:
            y = maximize(y, LOUD[name])
        save(os.path.join(out, name + ".wav"), fade(y, 0.003, 0.03))
        print("  %-11s %.2f s  %6.1f dB rms  <- %s" % (name, len(y) / SR, rms_db(y), src))


# ---------------------------------------------------------------- synthesis helpers
def tone(freq, secs, decay, phase_noise=0.0):
    t = np.arange(int(secs * SR)) / SR
    f = freq * (1 + phase_noise * RNG.standard_normal(len(t)).cumsum() / SR)
    return (np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * decay)).astype(np.float32)


def noise(secs):
    return RNG.standard_normal(int(secs * SR)).astype(np.float32)


def band(x, lo, hi, order=2):
    return signal.lfilter(*signal.butter(order, [lo / (SR / 2), hi / (SR / 2)], "band"), x).astype(np.float32)


def lowp(x, f, order=2):
    return signal.lfilter(*signal.butter(order, f / (SR / 2), "low"), x).astype(np.float32)


def env_adsr(n, a, d, s, r):
    e = np.ones(n, np.float32) * s
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    e[:na] = np.linspace(0, 1, na)
    e[na:na + nd] = np.linspace(1, s, nd)
    e[-nr:] *= np.linspace(1, 0, nr)
    return e


def mix(*parts):
    n = max(len(p) + int(o * SR) for o, p in parts)
    y = np.zeros(n, np.float32)
    for o, p in parts:
        i = int(o * SR)
        y[i:i + len(p)] += p
    return y


def sfx(out, pk3dir):
    def pk(pak, name):
        with zipfile.ZipFile(os.path.join(pk3dir, pak)) as z:
            return load_wav(z.read(name))

    # click: the lighter's lid and flint wheel, two sharp metallic ticks
    def tick(f, secs=0.05):
        t = tone(f, secs, 95) + 0.7 * tone(f * 2.37, secs, 130) + 0.5 * tone(f * 3.91, secs, 170)
        return mix((0, t), (0, band(noise(0.008), 2500, 9500) * np.linspace(1.6, 0, int(0.008 * SR))))
    save(os.path.join(out, "click.wav"), norm(fade(mix((0, tick(2100)), (0.085, tick(2750) * 1.2)), 0.001, 0.01), 0.97))
    # match: a rasping strike, the head flaring up, then the game's own match sound under it
    n = int(0.16 * SR)
    rasp = band(noise(0.16), 1800, 9000) * (0.35 + 0.65 * (RNG.random(n) > 0.55)) * np.linspace(0.5, 1.0, n)
    flare = band(noise(0.65), 350, 5200) * env_adsr(int(0.65 * SR), 0.015, 0.16, 0.3, 0.4)
    try:
        match = pk("zz_johnbird.pk3", "sound/john_bird/jb_match_light.wav")
    except KeyError:
        match = np.zeros(1, np.float32)
    save(os.path.join(out, "match.wav"), norm(fade(mix((0, rasp), (0.13, flare * 1.5), (0.1, match * 0.7)), 0.001, 0.05), 0.97))
    # fuse: a crackling hiss, 2.5 s, loops seamlessly enough for a burning wick
    n = int(2.5 * SR)
    hiss = band(noise(2.5), 1800, 7500) * 0.35
    crack = np.zeros(n, np.float32)
    for _ in range(90):
        i = RNG.integers(0, n - 400)
        crack[i:i + 300] += band(noise(300 / SR), 1500, 9000) * np.exp(-np.arange(300) / 40.0) * RNG.uniform(0.4, 1.0)
    fz = hiss * (1 + 0.25 * np.sin(np.arange(n) / SR * 2 * np.pi * 7)) + crack
    save(os.path.join(out, "fuse.wav"), norm(fade(fz, 0.05, 0.05), 0.55))
    # clunk: a bowling ball with two cans strapped on hitting a floor: a deep thud, a hollow knock, tin rattling
    knock = mix((0, tone(185, 0.28, 22)), (0, 0.8 * tone(312, 0.2, 30)), (0, 0.55 * tone(478, 0.14, 42)))
    tin = mix(*[(o, tone(f, 0.2, d) * a) for o, f, d, a in
                [(0.004, 1310, 28, 0.35), (0.012, 2390, 40, 0.22), (0.07, 1470, 45, 0.2), (0.12, 2210, 60, 0.12)]])
    snap = band(noise(0.025), 900, 6000) * np.linspace(1.0, 0, int(0.025 * SR))
    cl = mix((0, 1.5 * tone(68, 0.55, 9)), (0, 0.9 * tone(104, 0.4, 13)), (0, knock), (0, tin), (0, snap * 0.8))
    save(os.path.join(out, "clunk.wav"), norm(fade(np.tanh(cl * 1.6), 0.001, 0.06), 0.99))
    # quake: a long ground rumble with rocks knocking about, strong at first, settling over the whole show
    secs = 20.0          # the whole show
    n = int(secs * SR)
    t = np.arange(n) / SR
    low = lowp(noise(secs), 85, 3) * 7.0
    mid = band(noise(secs), 90, 260) * 1.2 * (0.55 + 0.45 * np.abs(np.sin(2 * np.pi * 6.5 * t)))
    rocks = np.zeros(n, np.float32)
    for _ in range(280):
        i = RNG.integers(0, n - 2000)
        rock = band(noise(RNG.uniform(0.015, 0.06)), 200, 1600)
        k = len(rock)
        rocks[i:i + k] += rock * np.exp(-np.arange(k) / (k / 4.0)) * RNG.uniform(0.2, 0.8)
    level = np.clip(1.15 - 0.55 * t / secs, 0, 1) * np.clip((secs - t) / 0.8, 0, 1)
    save(os.path.join(out, "quake.wav"), norm(fade(np.tanh((low + mid + rocks) * level), 0.02, 0.1), 0.92))
    # boom: jb_bomb_boom + a long sub rumble + debris crackle
    try:
        b0 = pk("zz_johnbird.pk3", "sound/john_bird/jb_bomb_boom.wav")
    except KeyError:
        b0 = np.zeros(1, np.float32)
    rum = lowp(noise(2.2), 120, 3) * np.exp(-np.arange(int(2.2 * SR)) / SR * 2.2) * 6
    deb = band(noise(1.6), 2000, 7000) * np.exp(-np.arange(int(1.6 * SR)) / SR * 3) * 0.4
    save(os.path.join(out, "boom.wav"), norm(fade(mix((0, b0), (0, rum), (0.08, deb))), 0.95))
    # can launch: a pop and a short hiss of escaping spray
    pop = mix((0, tone(420, 0.08, 45)), (0, band(noise(0.04), 800, 4000) * np.linspace(1, 0, int(0.04 * SR))))
    psh = band(noise(0.4), 3000, 9500) * env_adsr(int(0.4 * SR), 0.01, 0.1, 0.5, 0.25)
    save(os.path.join(out, "can_launch.wav"), norm(fade(mix((0, pop), (0.02, psh * 0.7))), 0.85))
    # can clank: a thin metal can hitting something (inharmonic partials)
    cl = sum(tone(f, 0.5, d) * a for f, d, a in [(820, 9, 1), (1390, 12, 0.7), (2270, 15, 0.5), (3310, 20, 0.35), (4870, 26, 0.2)])
    save(os.path.join(out, "can_clank.wav"), norm(fade(mix((0, cl), (0, band(noise(0.03), 2000, 8000) * 0.3)), 0.001, 0.05), 0.85))
    # tornado: rushing water and wind swirling round, the whole wave
    n = int(12.4 * SR)
    t = np.arange(n) / SR
    roar = lowp(noise(12.4), 700, 2) * 1.5
    rush = band(noise(12.4), 900, 4500) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.9 * t))
    bub = np.zeros(n, np.float32)
    for _ in range(380):
        i = RNG.integers(0, n - 2000)
        f = RNG.uniform(300, 900)
        k = int(RNG.uniform(0.02, 0.06) * SR)
        bub[i:i + k] += np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.8, k)) / SR) * np.hanning(k) * 0.25
    tor = (roar + rush + bub) * np.clip(t / 0.6, 0, 1) * np.clip((12.4 - t) / 0.8, 0, 1)
    save(os.path.join(out, "tornado.wav"), norm(tor, 0.85))
    # money: cha-ching, a shower of coins, the bills fluttering
    try:
        reg = pk("zz_kyle.pk3", "sound/kyle/cash_register.wav")
        flut = pk("zz_kyle.pk3", "sound/kyle/cash_flutter.wav")
    except KeyError:
        reg = flut = np.zeros(1, np.float32)
    coins = np.zeros(int(2.0 * SR), np.float32)
    for _ in range(70):
        f = RNG.uniform(2400, 5200)
        c = mix((0, tone(f, 0.18, 30) * 0.3), (0, tone(f * 1.53, 0.12, 40) * 0.15))
        i = int(RNG.uniform(0.1, 1.8) * SR)
        coins[i:i + len(c)] += c[: len(coins) - i] * RNG.uniform(0.3, 1.0)
    save(os.path.join(out, "money.wav"), norm(fade(mix((0, reg), (0.05, coins * 0.6), (0.2, flut * 0.8))), 0.9))
    # fire: a "fwoomph" as it catches, then a roaring, crackling burn for as long as the head can be in the air
    secs = 6.0
    n = int(secs * SR)
    t = np.arange(n) / SR
    roar = (lowp(noise(secs), 420, 2) * 2.6 + band(noise(secs), 500, 2200) * 0.45) * (0.75 + 0.25 * np.sin(2 * np.pi * 11 * t + 3 * np.sin(2 * np.pi * 2.3 * t)))
    crack = np.zeros(n, np.float32)
    for _ in range(420):
        c = band(noise(RNG.uniform(0.003, 0.018)), 1200, 8000)
        i = RNG.integers(0, n - len(c))
        crack[i:i + len(c)] += c * np.exp(-np.arange(len(c)) / (len(c) / 3.0)) * RNG.uniform(0.5, 2.2)
    whoomp = band(noise(0.6), 120, 1400) * env_adsr(int(0.6 * SR), 0.02, 0.15, 0.35, 0.35) * 3.0
    try:
        flame = pk("zz_johnbird.pk3", "sound/john_bird/jb_flame_roar.wav")
    except KeyError:
        flame = np.zeros(1, np.float32)
    save(os.path.join(out, "fire.wav"), norm(fade(np.tanh(mix((0, roar * 0.8 + crack), (0, whoomp), (0, flame * 0.9))), 0.005, 0.2), 0.95))
    # cough: three wet hacks
    def hack(secs, f):
        x = band(noise(secs), f * 0.5, f * 3.2) + 0.8 * band(noise(secs), 120, 420)
        return x * env_adsr(len(x), 0.008, 0.05, 0.35, secs * 0.55)
    save(os.path.join(out, "cough.wav"), norm(fade(np.tanh(mix((0, hack(0.19, 900) * 1.3), (0.24, hack(0.15, 760)), (0.45, hack(0.3, 620) * 1.1)) * 1.8), 0.004, 0.05), 0.95))
    # smack: a bike in the ribs: a fat thud and a rattle of frame and bell
    sm = mix((0, 1.4 * tone(82, 0.3, 14)), (0, band(noise(0.05), 300, 3000) * np.linspace(2.0, 0, int(0.05 * SR))),
             (0.005, 0.5 * tone(640, 0.16, 30)), (0.02, 0.3 * tone(2150, 0.25, 18)), (0.06, 0.2 * tone(1730, 0.2, 24)))
    save(os.path.join(out, "smack.wav"), norm(fade(np.tanh(sm * 1.7), 0.001, 0.04), 0.98))
    print("  sfx: clunk quake click match fuse boom can_launch can_clank tornado money fire cough smack")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--remixes", default=REMIX_DIR)
    ap.add_argument("--game", default=os.path.join(REPO, "build", "johnbomb", "game"))
    ap.add_argument("--pk3dir", default=jk.GAME_DIR)
    args = ap.parse_args()
    out = os.path.join(args.game, "sound", "johnbomb")
    os.makedirs(out, exist_ok=True)
    for old in os.listdir(out):
        os.remove(os.path.join(out, old))
    remixes(args.remixes, out)
    floating(FLOATING_SRC, out)
    sfx(out, args.pk3dir)


if __name__ == "__main__":
    main()
