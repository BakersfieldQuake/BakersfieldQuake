"""Build distinctive, hilarious 22050 Hz 16-bit mono PCM WAV sound effects for all 3 Flying Vehicles:
  - Janky Propeller Plane (`plane_*`)
  - Eric's Head (`eric_*`)
  - Will Riding Mega Man (`will_*`)

Runs strictly on Python 3.12 + numpy (no scipy) for 100% deterministic CI builds.
"""
from __future__ import annotations

import io
import math
import os
import wave
import zipfile
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parent.parent.parent
SR = 22050


def wav_bytes_mono16(samples: np.ndarray, sr: int = SR) -> bytes:
    x = np.asarray(samples, dtype=np.float64)
    if len(x) > 0:
        x = x - np.mean(x)
    fade = min(int(0.005 * sr), len(x) // 4)
    if fade > 1:
        ramp = np.linspace(0.0, 1.0, fade)
        x[:fade] *= ramp
        x[-fade:] *= ramp[::-1]
    x = np.clip(x, -0.96, 0.96)
    pcm = np.round(x * 32767.0).astype("<i2")
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())
    return buf.getvalue()


def _onepole_lp(x: np.ndarray, cutoff_hz: float, sr: int = SR) -> np.ndarray:
    rc = 1.0 / (2.0 * math.pi * max(cutoff_hz, 1.0))
    dt = 1.0 / sr
    alpha = dt / (rc + dt)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += alpha * (x[i] - acc)
        y[i] = acc
    return y


def _onepole_hp(x: np.ndarray, cutoff_hz: float, sr: int = SR) -> np.ndarray:
    return x - _onepole_lp(x, cutoff_hz, sr)


def _bandpass(x: np.ndarray, lo_hz: float, hi_hz: float, sr: int = SR) -> np.ndarray:
    return _onepole_lp(_onepole_hp(x, lo_hz, sr), hi_hz, sr)


def _norm_lim(x: np.ndarray, target_pk: float = 0.90) -> np.ndarray:
    pk = float(np.max(np.abs(x))) + 1e-9
    y = (x / pk) * target_pk
    return 0.94 * np.tanh(y / 0.94)


def _load_pk3_wav_mono(z: zipfile.ZipFile, path: str, target_sr: int = SR) -> np.ndarray:
    with wave.open(io.BytesIO(z.read(path)), "rb") as w:
        sr, ch, sw, nf = w.getframerate(), w.getnchannels(), w.getsampwidth(), w.getnframes()
        raw = w.readframes(nf)
    if sw == 1:
        arr = (np.frombuffer(raw, dtype=np.uint8).astype(np.float64) - 128.0) / 128.0
    elif sw == 2:
        arr = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
    else:
        raise ValueError(f"Unsupported sample width {sw} in {path}")
    if ch > 1:
        arr = arr.reshape(-1, ch).mean(axis=1)
    if sr != target_sr and len(arr) > 1:
        new_len = max(1, int(round(len(arr) * (target_sr / float(sr)))))
        t_old = np.linspace(0.0, 1.0, len(arr))
        t_new = np.linspace(0.0, 1.0, new_len)
        arr = np.interp(t_new, t_old, arr)
    return arr


# ==============================================================================
# 1. JANKY PROPELLER PLANE SFX
# ==============================================================================

def synth_plane_putter(seed: int, dur: float = 0.34, rpm_hz: float = 16.0, misfire: bool = False) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    out = np.zeros(n, dtype=np.float64)
    # Uneven coughing lawnmower cylinder pops
    period = 1.0 / rpm_hz
    tk = 0.015
    k = 0
    while tk < dur - 0.03:
        amp = 0.85 if not (misfire and k % 3 == 1) else 0.32
        jitter = rng.uniform(-0.004, 0.004)
        tt = np.maximum(0.0, t - (tk + jitter))
        mask = (t >= tk + jitter) & (tt < 0.07)
        f = 72.0 + 95.0 * np.exp(-tt[mask] / 0.012)
        pop = amp * np.sin(2.0 * math.pi * f * tt[mask]) * np.exp(-tt[mask] / 0.022)
        out[mask] += pop
        tk += period * (1.28 if (misfire and k % 3 == 1) else rng.uniform(0.92, 1.08))
        k += 1
    # Wooden prop blade slap + exhaust rasp
    noise = _bandpass(rng.standard_normal(n), 280.0, 1900.0)
    mod = 0.5 + 0.5 * np.sin(2.0 * math.pi * rpm_hz * t)
    out += 0.38 * noise * mod
    if misfire:
        # Backfire pop near end!
        tb = dur * 0.68
        m = (t >= tb) & (t < tb + 0.08)
        tt = t[m] - tb
        out[m] += 0.9 * rng.standard_normal(int(np.sum(m))) * np.exp(-tt / 0.018)
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.35
    return _norm_lim(out * env, 0.88)


def synth_plane_takeoff() -> np.ndarray:
    rng = np.random.default_rng(1001)
    dur = 0.72
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Starter wheeze crank -> coughing catch -> sputtering rev!
    f_rev = 10.0 + 18.0 * (t / dur) ** 1.4
    ph = 2.0 * math.pi * np.cumsum(f_rev) / SR
    pulses = np.maximum(0.0, np.sin(ph)) ** 3
    thump = np.sin(2.0 * math.pi * (85.0 + 55.0 * (t / dur)) * t) * pulses
    chuff = _bandpass(rng.standard_normal(n), 220.0, 2400.0) * (0.35 + 0.65 * pulses)
    creak = 0.22 * np.sin(2.0 * math.pi * (340.0 + 90.0 * np.sin(14.0 * t)) * t) * np.exp(-t / 0.45)
    return _norm_lim(thump + 0.55 * chuff + creak, 0.90)


def synth_plane_boost() -> np.ndarray:
    rng = np.random.default_rng(1002)
    dur = 0.65
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # High-RPM rattling prop buzz + wind whistle + loose plank rattle
    buzz = np.sin(2.0 * math.pi * (95.0 + 45.0 * np.sin(math.pi * t / dur)) * t)
    buzz += 0.5 * np.sin(2.0 * math.pi * 190.0 * t)
    wind = _bandpass(rng.standard_normal(n), 450.0, 3800.0)
    rattle = 0.35 * np.sin(2.0 * math.pi * 24.0 * t) * wind
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.5
    return _norm_lim((0.55 * buzz + 0.7 * wind + rattle) * env, 0.90)


def synth_plane_fire() -> np.ndarray:
    rng = np.random.default_rng(1003)
    dur = 0.24
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Spring-loaded clunky bolt launch: THWACK + metallic PING!
    thwack = np.sin(2.0 * math.pi * (160.0 * np.exp(-t / 0.03) + 55.0) * t) * np.exp(-t / 0.045)
    ping = 0.42 * np.sin(2.0 * math.pi * 980.0 * t) * np.exp(-t / 0.09)
    snap = 0.65 * _bandpass(rng.standard_normal(n), 800.0, 4200.0) * np.exp(-t / 0.025)
    return _norm_lim(thwack + ping + snap, 0.90)


def synth_plane_bolt_hit() -> np.ndarray:
    rng = np.random.default_rng(1004)
    dur = 0.26
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    ding = 0.6 * np.sin(2.0 * math.pi * 1420.0 * t) * np.exp(-t / 0.07)
    ding += 0.4 * np.sin(2.0 * math.pi * 2180.0 * t) * np.exp(-t / 0.05)
    crunch = 0.7 * _bandpass(rng.standard_normal(n), 600.0, 3600.0) * np.exp(-t / 0.04)
    return _norm_lim(ding + crunch, 0.88)


def synth_plane_hit() -> np.ndarray:
    rng = np.random.default_rng(1005)
    dur = 0.48
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Wood crack + cartoon spring BOING + rattling loose screws!
    crack = _bandpass(rng.standard_normal(n), 350.0, 3800.0) * np.exp(-t / 0.045)
    f_boing = 180.0 + 130.0 * np.sin(2.0 * math.pi * 16.0 * t) * np.exp(-t / 0.25)
    boing = 0.65 * np.sin(2.0 * math.pi * np.cumsum(f_boing) / SR) * np.exp(-t / 0.28)
    rattle = 0.35 * np.sin(2.0 * math.pi * 1650.0 * t) * np.maximum(0.0, np.sin(2.0 * math.pi * 28.0 * t)) * np.exp(-t / 0.32)
    return _norm_lim(crack + boing + rattle, 0.92)


def synth_plane_flip() -> np.ndarray:
    dur = 0.46
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Wood creak + comical kazoo slide-whistle!
    f_wh = 320.0 + 520.0 * np.sin(math.pi * t / dur)
    wh = np.tanh(2.5 * np.sin(2.0 * math.pi * np.cumsum(f_wh) / SR)) * 0.45
    creak = 0.35 * np.sin(2.0 * math.pi * (140.0 + 40.0 * np.sin(22.0 * t)) * t)
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.5
    return _norm_lim((wh + creak) * env, 0.88)


def synth_plane_horn() -> np.ndarray:
    dur = 0.55
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Wheezy bulb-horn AHOOGA!
    f = np.where(t < 0.16, 260.0 + 180.0 * (t / 0.16), np.where(t < 0.32, 440.0, 440.0 - 150.0 * ((t - 0.32) / 0.23)))
    ph = 2.0 * math.pi * np.cumsum(f) / SR
    reed = np.tanh(3.2 * np.sin(ph)) + 0.35 * np.sin(2.0 * ph)
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.4
    return _norm_lim(reed * env, 0.88)


def synth_plane_crash() -> np.ndarray:
    rng = np.random.default_rng(1006)
    dur = 1.25
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    out = np.zeros(n, dtype=np.float64)
    # 0.0..0.68s: Cartoon descending Stuka whistle + fluttering prop
    m1 = t < 0.72
    f_dive = 960.0 - 720.0 * (t[m1] / 0.72) + 32.0 * np.sin(2.0 * math.pi * 15.0 * t[m1])
    out[m1] += 0.55 * np.sin(2.0 * math.pi * np.cumsum(f_dive) / SR) * np.clip(t[m1] / 0.10, 0, 1)
    # 0.65..1.25s: Giant wooden plank shatter + sad boing + boom!
    m2 = t >= 0.62
    tt = t[m2] - 0.62
    boom = np.sin(2.0 * math.pi * (42.0 + 110.0 * np.exp(-tt / 0.06)) * tt) * np.exp(-tt / 0.18)
    splinter = _bandpass(rng.standard_normal(int(np.sum(m2))), 240.0, 4200.0) * np.exp(-tt / 0.22)
    out[m2] += 0.9 * boom + 0.85 * splinter
    return _norm_lim(out, 0.93)


# ==============================================================================
# 2. ERIC'S HEAD SFX
# ==============================================================================

def synth_eric_flap(seed: int, pitch_mul: float = 1.0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    dur = 0.28
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Meaty fleshy Dumbo ear THWUMP-SLAP!
    f = (145.0 * np.exp(-t / 0.045) + 48.0) * pitch_mul
    thump = 0.75 * np.sin(2.0 * math.pi * np.cumsum(f) / SR) * np.exp(-t / 0.075)
    slap = 0.60 * _bandpass(rng.standard_normal(n), 220.0, 1400.0) * np.exp(-0.5 * ((t - 0.045) / 0.025) ** 2)
    return _norm_lim(thump + slap, 0.88)


def synth_eric_takeoff() -> np.ndarray:
    f1 = synth_eric_flap(2001, 1.05)
    f2 = synth_eric_flap(2002, 1.22)
    out = np.zeros(int(0.50 * SR), dtype=np.float64)
    out[:len(f1)] += f1
    off = int(0.15 * SR)
    out[off:off + len(f2)] += f2
    return _norm_lim(out, 0.90)


def synth_eric_boost() -> np.ndarray:
    rng = np.random.default_rng(2003)
    dur = 0.62
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Rapid ear-flutter + wind scream!
    wind = _bandpass(rng.standard_normal(n), 320.0, 2900.0)
    mod = 0.45 + 0.55 * np.abs(np.sin(2.0 * math.pi * 11.0 * t))
    whistle = 0.28 * np.sin(2.0 * math.pi * np.cumsum(720.0 + 380.0 * np.sin(math.pi * t / dur)) / SR)
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.5
    return _norm_lim((wind * mod + whistle) * env, 0.90)


def synth_eric_fire(z_foreloco: zipfile.ZipFile | None) -> np.ndarray:
    # Fizzy Four Loko tab pop + launch thump!
    rng = np.random.default_rng(2004)
    dur = 0.28
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    pssh = 0.75 * _bandpass(rng.standard_normal(n), 1800.0, 6800.0) * np.exp(-t / 0.065)
    thunk = 0.80 * np.sin(2.0 * math.pi * (190.0 * np.exp(-t / 0.035) + 65.0) * t) * np.exp(-t / 0.05)
    if z_foreloco is not None and "sound/foreloco/can_open.wav" in z_foreloco.namelist():
        pop = _load_pk3_wav_mono(z_foreloco, "sound/foreloco/can_open.wav")[:n]
        if len(pop) < n:
            pop = np.pad(pop, (0, n - len(pop)))
        return _norm_lim(0.65 * pop + 0.55 * thunk + 0.35 * pssh, 0.90)
    return _norm_lim(pssh + thunk, 0.90)


def synth_eric_loko_hit(z_foreloco: zipfile.ZipFile | None) -> np.ndarray:
    rng = np.random.default_rng(2005)
    dur = 0.38
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Aluminum can BONK + fizzy watermelon splatter!
    bonk = 0.65 * np.sin(2.0 * math.pi * (540.0 + 180.0 * np.exp(-t / 0.02)) * t) * np.exp(-t / 0.08)
    fizz = 0.75 * _bandpass(rng.standard_normal(n), 1400.0, 5800.0) * np.exp(-t / 0.14)
    splat = 0.50 * _bandpass(rng.standard_normal(n), 280.0, 1100.0) * np.exp(-t / 0.06)
    if z_foreloco is not None and "sound/foreloco/boing_hit.wav" in z_foreloco.namelist():
        bh = _load_pk3_wav_mono(z_foreloco, "sound/foreloco/boing_hit.wav")[:n]
        if len(bh) < n:
            bh = np.pad(bh, (0, n - len(bh)))
        return _norm_lim(0.55 * bh + 0.50 * bonk + 0.50 * fizz, 0.90)
    return _norm_lim(bonk + fizz + splat, 0.90)


def synth_eric_hit() -> np.ndarray:
    rng = np.random.default_rng(2006)
    dur = 0.42
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    slap = 0.8 * _bandpass(rng.standard_normal(n), 400.0, 3200.0) * np.exp(-t / 0.04)
    wob = 0.7 * np.sin(2.0 * math.pi * np.cumsum(210.0 + 120.0 * np.sin(2.0 * math.pi * 18.0 * t)) / SR) * np.exp(-t / 0.26)
    return _norm_lim(slap + wob, 0.90)


def synth_eric_flip() -> np.ndarray:
    dur = 0.45
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    f = 340.0 + 380.0 * np.sin(math.pi * t / dur)
    whoop = 0.6 * np.sin(2.0 * math.pi * np.cumsum(f) / SR)
    whir = 0.4 * np.sin(2.0 * math.pi * 16.0 * t) * np.sin(2.0 * math.pi * 180.0 * t)
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.5
    return _norm_lim((whoop + whir) * env, 0.88)


def synth_eric_crash(z_bako: zipfile.ZipFile) -> np.ndarray:
    rng = np.random.default_rng(2007)
    dur = 1.35
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    out = np.zeros(n, dtype=np.float64)
    if "sound/eric_cannon/doppler_scream.wav" in z_bako.namelist():
        scr = _load_pk3_wav_mono(z_bako, "sound/eric_cannon/doppler_scream.wav")
        ln = min(int(0.85 * SR), len(scr))
        out[:ln] += 0.75 * scr[:ln] * np.exp(-np.maximum(0.0, t[:ln] - 0.55) / 0.25)
    m2 = t >= 0.68
    tt = t[m2] - 0.68
    boom = np.sin(2.0 * math.pi * (44.0 + 120.0 * np.exp(-tt / 0.06)) * tt) * np.exp(-tt / 0.18)
    splat = _bandpass(rng.standard_normal(int(np.sum(m2))), 350.0, 4200.0) * np.exp(-tt / 0.20)
    out[m2] += 0.90 * boom + 0.75 * splat
    return _norm_lim(out, 0.93)


# ==============================================================================
# 3. WILL RIDING MEGA MAN SFX
# ==============================================================================

def synth_will_hum(seed: int, dur: float = 0.36, base_hz: float = 92.0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Electric Mega Man axle buzz + rubber tire whir + spark sizzle
    motor = 0.50 * np.sin(2.0 * math.pi * base_hz * t) + 0.28 * np.sin(2.0 * math.pi * base_hz * 2.02 * t)
    sizzle = 0.42 * _bandpass(rng.standard_normal(n), 1900.0, 6200.0) * (0.4 + 0.6 * (np.sin(2.0 * math.pi * 24.0 * t) > 0.3))
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.35
    return _norm_lim((motor + sizzle) * env, 0.86)


def synth_will_takeoff() -> np.ndarray:
    rng = np.random.default_rng(3001)
    dur = 0.60
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Tire chirp + rising electric turbine + spark pop!
    f_mot = 110.0 + 380.0 * (t / dur) ** 1.3
    mot = 0.60 * np.sin(2.0 * math.pi * np.cumsum(f_mot) / SR)
    chirp = 0.55 * np.sin(2.0 * math.pi * 1650.0 * t) * np.exp(-0.5 * ((t - 0.08) / 0.045) ** 2)
    spk = 0.45 * _bandpass(rng.standard_normal(n), 2200.0, 6500.0) * np.exp(-t / 0.25)
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.4
    return _norm_lim((mot + chirp + spk) * env, 0.90)


def synth_will_boost() -> np.ndarray:
    rng = np.random.default_rng(3002)
    dur = 0.62
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    f = 280.0 + 460.0 * np.sin(math.pi * t / dur)
    whine = 0.55 * np.sin(2.0 * math.pi * np.cumsum(f) / SR) + 0.25 * np.sin(2.0 * math.pi * 140.0 * t)
    crackle = 0.60 * _bandpass(rng.standard_normal(n), 1600.0, 6200.0)
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.45
    return _norm_lim((whine + crackle) * env, 0.90)


def synth_will_fire() -> np.ndarray:
    rng = np.random.default_rng(3003)
    dur = 0.28
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Chrome bar launch: metallic ZING + punchy zap!
    f = 820.0 * np.exp(-t / 0.07) + 180.0
    zap = 0.70 * np.sin(2.0 * math.pi * np.cumsum(f) / SR) * np.exp(-t / 0.14)
    spk = 0.65 * _bandpass(rng.standard_normal(n), 1500.0, 6000.0) * np.exp(-t / 0.045)
    return _norm_lim(zap + spk, 0.90)


def synth_will_bar_hit() -> np.ndarray:
    rng = np.random.default_rng(3004)
    dur = 0.36
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    # Heavy chrome CLANG + rubber tire BOING + spark burst!
    clang = 0.55 * np.sin(2.0 * math.pi * 640.0 * t) * np.exp(-t / 0.12) + 0.35 * np.sin(2.0 * math.pi * 1190.0 * t) * np.exp(-t / 0.08)
    boing = 0.60 * np.sin(2.0 * math.pi * np.cumsum(140.0 + 95.0 * np.sin(2.0 * math.pi * 14.0 * t)) / SR) * np.exp(-t / 0.20)
    pop = 0.65 * _bandpass(rng.standard_normal(n), 450.0, 4000.0) * np.exp(-t / 0.04)
    return _norm_lim(clang + boing + pop, 0.90)


def synth_will_hit() -> np.ndarray:
    rng = np.random.default_rng(3005)
    dur = 0.42
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    boing = 0.75 * np.sin(2.0 * math.pi * np.cumsum(190.0 + 130.0 * np.sin(2.0 * math.pi * 16.0 * t)) / SR) * np.exp(-t / 0.24)
    clank = 0.60 * np.sin(2.0 * math.pi * 780.0 * t) * np.exp(-t / 0.08)
    thud = 0.65 * _bandpass(rng.standard_normal(n), 180.0, 2200.0) * np.exp(-t / 0.05)
    return _norm_lim(boing + clank + thud, 0.90)


def synth_will_flip() -> np.ndarray:
    dur = 0.45
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    f = 420.0 + 540.0 * np.sin(math.pi * t / dur)
    whistle = 0.65 * np.sin(2.0 * math.pi * np.cumsum(f) / SR)
    tire = 0.35 * np.sin(2.0 * math.pi * 120.0 * t) * (0.5 + 0.5 * np.sin(2.0 * math.pi * 22.0 * t))
    env = np.sin(math.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.45
    return _norm_lim((whistle + tire) * env, 0.88)


def synth_will_crash() -> np.ndarray:
    rng = np.random.default_rng(3006)
    dur = 1.28
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float64) / SR
    out = np.zeros(n, dtype=np.float64)
    m1 = t < 0.68
    f_spin = 1120.0 - 820.0 * (t[m1] / 0.68) + 45.0 * np.sin(2.0 * math.pi * 19.0 * t[m1])
    out[m1] += 0.55 * np.sin(2.0 * math.pi * np.cumsum(f_spin) / SR) * np.clip(t[m1] / 0.08, 0, 1)
    m2 = t >= 0.60
    tt = t[m2] - 0.60
    boom = np.sin(2.0 * math.pi * (46.0 + 135.0 * np.exp(-tt / 0.06)) * tt) * np.exp(-tt / 0.18)
    clang = 0.65 * np.sin(2.0 * math.pi * 590.0 * tt) * np.exp(-tt / 0.18)
    boing = 0.50 * np.sin(2.0 * math.pi * np.cumsum(155.0 + 90.0 * np.sin(2.0 * math.pi * 15.0 * tt)) / SR) * np.exp(-tt / 0.34)
    sparks = 0.70 * _bandpass(rng.standard_normal(int(np.sum(m2))), 900.0, 5600.0) * np.exp(-tt / 0.18)
    out[m2] += 0.85 * boom + clang + boing + sparks
    return _norm_lim(out, 0.93)


# ==============================================================================
# BUILD ALL SOUNDS IN MEMORY
# ==============================================================================

def build_all_sounds(bakersfield_pk3: Path, foreloco_pk3: Path | None = None) -> dict[str, bytes]:
    z_bako = zipfile.ZipFile(bakersfield_pk3, "r")
    z_loko = zipfile.ZipFile(foreloco_pk3, "r") if (foreloco_pk3 is not None and foreloco_pk3.is_file()) else None

    try:
        sfx: dict[str, np.ndarray] = {
            # Janky Propeller Plane
            "sound/flyvehicles/plane_putter1.wav": synth_plane_putter(101, 0.34, 15.5, False),
            "sound/flyvehicles/plane_putter2.wav": synth_plane_putter(102, 0.36, 14.0, True),
            "sound/flyvehicles/plane_putter3.wav": synth_plane_putter(103, 0.32, 17.5, False),
            "sound/flyvehicles/plane_takeoff.wav": synth_plane_takeoff(),
            "sound/flyvehicles/plane_boost.wav": synth_plane_boost(),
            "sound/flyvehicles/plane_fire.wav": synth_plane_fire(),
            "sound/flyvehicles/plane_bolt_hit.wav": synth_plane_bolt_hit(),
            "sound/flyvehicles/plane_hit.wav": synth_plane_hit(),
            "sound/flyvehicles/plane_flip.wav": synth_plane_flip(),
            "sound/flyvehicles/plane_horn.wav": synth_plane_horn(),
            "sound/flyvehicles/plane_crash.wav": synth_plane_crash(),

            # Eric's Head
            "sound/flyvehicles/eric_flap1.wav": synth_eric_flap(201, 0.96),
            "sound/flyvehicles/eric_flap2.wav": synth_eric_flap(202, 1.05),
            "sound/flyvehicles/eric_flap3.wav": synth_eric_flap(203, 1.14),
            "sound/flyvehicles/eric_takeoff.wav": synth_eric_takeoff(),
            "sound/flyvehicles/eric_boost.wav": synth_eric_boost(),
            "sound/flyvehicles/eric_fire.wav": synth_eric_fire(z_loko),
            "sound/flyvehicles/eric_loko_hit.wav": synth_eric_loko_hit(z_loko),
            "sound/flyvehicles/eric_hit.wav": synth_eric_hit(),
            "sound/flyvehicles/eric_flip.wav": synth_eric_flip(),
            "sound/flyvehicles/eric_crash.wav": synth_eric_crash(z_bako),

            # Will Riding Mega Man
            "sound/flyvehicles/will_hum1.wav": synth_will_hum(301, 0.36, 88.0),
            "sound/flyvehicles/will_hum2.wav": synth_will_hum(302, 0.36, 98.0),
            "sound/flyvehicles/will_hum3.wav": synth_will_hum(303, 0.36, 108.0),
            "sound/flyvehicles/will_takeoff.wav": synth_will_takeoff(),
            "sound/flyvehicles/will_boost.wav": synth_will_boost(),
            "sound/flyvehicles/will_fire.wav": synth_will_fire(),
            "sound/flyvehicles/will_bar_hit.wav": synth_will_bar_hit(),
            "sound/flyvehicles/will_hit.wav": synth_will_hit(),
            "sound/flyvehicles/will_flip.wav": synth_will_flip(),
            "sound/flyvehicles/will_crash.wav": synth_will_crash(),
        }

        # Curated voice / horn clips from bakersfield.pk3 + flying_vehicles/sfx (normalized & loudness-leveled)
        if "sound/eric_cannon/canislupusfantasy2.wav" in z_bako.namelist():
            sfx["sound/flyvehicles/eric_voice1.wav"] = _norm_lim(_load_pk3_wav_mono(z_bako, "sound/eric_cannon/canislupusfantasy2.wav"), 0.90)
        if "sound/eric_cannon/doppler_scream.wav" in z_bako.namelist():
            sfx["sound/flyvehicles/eric_voice2.wav"] = _norm_lim(_load_pk3_wav_mono(z_bako, "sound/eric_cannon/doppler_scream.wav"), 0.88)
        sfx_dir = HERE / "sfx"
        for idx, fname in (
            (3, "CanisLupusFantasy.wav"),
            (4, "canislupusfantasyooooo.wav"),
            (5, "heyericwhatsup.wav"),
            (6, "internet.wav"),
        ):
            fpath = sfx_dir / fname
            if fpath.is_file():
                with wave.open(str(fpath), "rb") as w:
                    sr, ch, sw, nf = w.getframerate(), w.getnchannels(), w.getsampwidth(), w.getnframes()
                    raw = w.readframes(nf)
                if sw == 1:
                    arr = (np.frombuffer(raw, dtype=np.uint8).astype(np.float64) - 128.0) / 128.0
                elif sw == 2:
                    arr = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
                else:
                    raise ValueError(f"Unsupported sample width {sw} in {fpath}")
                if ch > 1:
                    arr = arr.reshape(-1, ch).mean(axis=1)
                if sr != SR and len(arr) > 1:
                    new_len = max(1, int(round(len(arr) * (SR / float(sr)))))
                    arr = np.interp(np.linspace(0.0, 1.0, new_len), np.linspace(0.0, 1.0, len(arr)), arr)
                sfx[f"sound/flyvehicles/eric_voice{idx}.wav"] = _norm_lim(arr, 0.90)
        if "sound/friends/megamayan.wav" in z_bako.namelist():
            sfx["sound/flyvehicles/will_horn.wav"] = _norm_lim(_load_pk3_wav_mono(z_bako, "sound/friends/megamayan.wav"), 0.90)
        elif "sound/weapons/megahorn.wav" in z_bako.namelist():
            sfx["sound/flyvehicles/will_horn.wav"] = _norm_lim(_load_pk3_wav_mono(z_bako, "sound/weapons/megahorn.wav"), 0.90)
    finally:
        z_bako.close()
        if z_loko is not None:
            z_loko.close()

    return {k: wav_bytes_mono16(v) for k, v in sfx.items()}


if __name__ == "__main__":
    fore = REPO_ROOT / "zz_foreloco.pk3"
    snds = build_all_sounds(REPO_ROOT / "bakersfield.pk3", fore if fore.is_file() else None)
    for k, b in sorted(snds.items()):
        print(f"{k}: {len(b):,} bytes")
