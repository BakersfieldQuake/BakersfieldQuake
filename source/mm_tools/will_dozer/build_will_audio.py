"""Process Will's 24 curated voice clips and deterministically synthesize Will Dozer SFX.

Outputs (all 44.1 kHz mono 16-bit PCM WAV) to:
  source/mm_tools/will_dozer/assets/sound/will_dozer/

Voice clips are processed from raw_clips/ (if present) using ffmpeg clarity/loudness
filtering; SFX are synthesized purely deterministically with numpy so CI can rebuild
them byte-identically without ffmpeg.
"""
from __future__ import annotations

import math
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
RAW_DIR = HERE / "raw_clips"
OUT_DIR = HERE / "assets" / "sound" / "will_dozer"
SR = 44100

VOICE_MAP = {
    "clip1-01.wav": "v_chicken_milk.wav",
    "clip1-02.wav": "v_duck_butter.wav",
    "clip1-03.wav": "v_look_up_duck_butter.wav",
    "clip1-04.wav": "v_squirty.wav",
    "clip3-01.wav": "v_movie_pitch.wav",
    "clip3-04.wav": "v_where_come_out.wav",
    "clip3-07.wav": "v_explain_chicken_milk.wav",
    "clip3-09.wav": "v_making_up_movie.wav",
    "clip3-11.wav": "v_tastes_good.wav",
    "clip3-13.wav": "v_how_hot.wav",
    "clip3-14.wav": "v_is_it_sweet.wav",
    "clip3-20.wav": "v_how_t800_makes.wav",
    "clip4-02.wav": "v_buttered_chicken_water.wav",
    "clip4-03.wav": "v_sausage_biscuits.wav",
    "clip4-05.wav": "v_sausage_butter.wav",
    "clip4-06.wav": "v_i_slap_him.wav",
    "clip4-09.wav": "v_slap_grease.wav",
    "clip4-10.wav": "v_nine_inch_sausage.wav",
    "clip4-12.wav": "v_bakoland.wav",
    "clip4-14.wav": "v_terminator_sushi.wav",
    "clip4-15.wav": "v_two_spigots.wav",
    "clip4-16.wav": "v_warm_cold_spigots.wav",
    "clip4-17.wav": "v_cold_one.wav",
    "clip5-01.wav": "v_stanky_muffin.wav",
}


def write_wav(path: Path, samples: np.ndarray, sr: int = SR) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    clipped = np.clip(samples, -0.98, 0.98)
    pcm = np.round(clipped * 32767.0).astype("<i2")
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


def read_wav(path: Path) -> np.ndarray:
    with wave.open(str(path), "rb") as wf:
        raw = wf.readframes(wf.getnframes())
    return np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0


def soft_limit(x: np.ndarray, drive: float = 1.0, ceiling: float = 0.92) -> np.ndarray:
    y = np.tanh(x * drive) / math.tanh(drive) if drive > 1e-4 else x
    peak = float(np.max(np.abs(y))) if len(y) else 0.0
    if peak > ceiling:
        y = y * (ceiling / peak)
    return y


def apply_fade(x: np.ndarray, ms_in: float = 6.0, ms_out: float = 14.0) -> np.ndarray:
    y = x.copy()
    n_in = min(len(y) // 2, int(SR * ms_in / 1000.0))
    n_out = min(len(y) // 2, int(SR * ms_out / 1000.0))
    if n_in > 0:
        y[:n_in] *= np.linspace(0.0, 1.0, n_in)
    if n_out > 0:
        y[-n_out:] *= np.linspace(1.0, 0.0, n_out)
    return y


def process_voice_clips() -> None:
    if not RAW_DIR.is_dir():
        print("raw_clips/ not found; skipping voice re-processing")
        return
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        for src_name, dst_name in sorted(VOICE_MAP.items()):
            src = RAW_DIR / src_name
            if not src.is_file():
                raise FileNotFoundError(f"Missing raw clip: {src}")
            tmp_wav = tmp_dir / dst_name
            # Highpass 85Hz, lowpass 12kHz, presence boost +3dB @ 3.1kHz, gentle compression, silence trim
            af = (
                "highpass=f=85,"
                "lowpass=f=12000,"
                "equalizer=f=240:t=q:w=1.0:g=-1.5,"
                "equalizer=f=3100:t=q:w=1.1:g=3.2,"
                "acompressor=threshold=-21dB:ratio=3.2:attack=6:release=110:makeup=3dB,"
                "silenceremove=start_periods=1:start_duration=0.02:start_threshold=-40dB,"
                "areverse,"
                "silenceremove=start_periods=1:start_duration=0.04:start_threshold=-40dB,"
                "areverse"
            )
            subprocess.run(
                [
                    "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
                    "-i", str(src), "-ac", "1", "-ar", str(SR), "-af", af,
                    str(tmp_wav),
                ],
                check=True,
            )
            samples = read_wav(tmp_wav)
            # Active RMS normalization (ignoring silent gaps) to ~ -14.5 dBFS
            win = int(SR * 0.02)
            if len(samples) > win:
                energy = np.convolve(samples ** 2, np.ones(win) / win, mode="same")
                active = samples[energy > (10 ** (-34 / 10))]
            else:
                active = samples
            rms = float(np.sqrt(np.mean(active ** 2))) if len(active) > 100 else float(np.sqrt(np.mean(samples ** 2)))
            target_rms = 10 ** (-14.5 / 20.0)
            if rms > 1e-6:
                samples = samples * (target_rms / rms)
            samples = soft_limit(samples, drive=1.35, ceiling=0.90)
            samples = apply_fade(samples, ms_in=8.0, ms_out=18.0)
            out_path = OUT_DIR / dst_name
            write_wav(out_path, samples)
            dur = len(samples) / SR
            out_rms = 20.0 * math.log10(float(np.sqrt(np.mean(samples ** 2))) + 1e-9)
            print(f"voice {dst_name:28s} dur={dur:5.2f}s rms={out_rms:5.1f}dB")


def _loop_noise(n: int, rng: np.random.Generator, low_hz: float, high_hz: float) -> np.ndarray:
    """Periodic band-limited noise that wraps seamlessly at length n."""
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    spec = (rng.standard_normal(len(freqs)) + 1j * rng.standard_normal(len(freqs)))
    mask = (freqs >= low_hz) & (freqs <= high_hz)
    spec *= mask
    spec[0] = 0.0
    out = np.fft.irfft(spec, n=n)
    mx = float(np.max(np.abs(out))) or 1.0
    return out / mx


def synth_sfx(out_dir: Path = OUT_DIR) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(20261212)

    # 1. Idle bulldozer diesel loop (1.20s seamless, integer cycle count)
    dur = 1.20
    n = int(SR * dur)
    t = np.arange(n) / SR
    f_chug = 10.0  # 12 chugs per 1.20s
    f_eng = 40.0   # 48 cycles per 1.20s
    pulse = 0.55 + 0.45 * np.sin(2 * math.pi * f_chug * t)
    eng = (
        0.55 * np.sin(2 * math.pi * f_eng * t)
        + 0.35 * np.sin(2 * math.pi * (2 * f_eng) * t + 0.4)
        + 0.22 * np.sin(2 * math.pi * (3 * f_eng) * t)
        + 0.14 * np.tanh(2.5 * np.sin(2 * math.pi * (f_eng * 0.5) * t))
    ) * pulse
    rumble = _loop_noise(n, rng, 55.0, 260.0) * 0.25 * (0.6 + 0.4 * pulse)
    idle = soft_limit(eng * 0.55 + rumble, drive=1.6, ceiling=0.65)
    write_wav(out_dir / "sfx_dozer_idle.wav", idle)

    # 2. Driving bulldozer diesel + metallic track clatter loop (1.20s seamless)
    f_chug_d = 15.0  # 18 chugs per 1.20s
    f_eng_d = 65.0   # 78 cycles per 1.20s
    pulse_d = 0.65 + 0.35 * np.sin(2 * math.pi * f_chug_d * t)
    eng_d = (
        0.55 * np.sin(2 * math.pi * f_eng_d * t)
        + 0.40 * np.sin(2 * math.pi * (2 * f_eng_d) * t)
        + 0.25 * np.sin(2 * math.pi * (3 * f_eng_d) * t)
        + 0.18 * np.sin(2 * math.pi * (4 * f_eng_d) * t)
    ) * pulse_d
    # Track clatter: 12 sharp metallic clicks per 1.20s (10 Hz)
    clank_env = np.exp(-((t * 10.0) % 1.0) * 14.0)
    clank = _loop_noise(n, rng, 500.0, 2400.0) * clank_env * 0.32
    drive = soft_limit(eng_d * 0.52 + _loop_noise(n, rng, 70.0, 420.0) * 0.25 + clank, drive=1.8, ceiling=0.72)
    write_wav(out_dir / "sfx_dozer_drive.wav", drive)

    # 3. Will transform sparkle-boing (0.65s)
    n_tr = int(SR * 0.65)
    tt = np.arange(n_tr) / SR
    boing_f = 220.0 + 480.0 * (1.0 - np.exp(-tt * 7.0)) + 35.0 * np.sin(2 * math.pi * 18.0 * tt)
    phase = 2 * math.pi * np.cumsum(boing_f) / SR
    chime = (
        0.5 * np.sin(phase)
        + 0.28 * np.sin(phase * 1.5)
        + 0.22 * np.sin(2 * math.pi * 880.0 * tt) * np.exp(-tt * 5.0)
        + 0.18 * np.sin(2 * math.pi * 1320.0 * tt) * np.exp(-np.maximum(0.0, tt - 0.12) * 6.0)
    ) * np.exp(-tt * 2.8)
    write_wav(out_dir / "sfx_will_transform.wav", apply_fade(soft_limit(chime, 1.3, 0.85), 4, 25))

    # 4. Dozer spawn slam + hydraulic clank + mini horn (1.25s)
    n_sp = int(SR * 1.25)
    ts = np.arange(n_sp) / SR
    # Thud at t=0.05
    t_hit = np.maximum(0.0, ts - 0.04)
    thud_f = 135.0 * np.exp(-t_hit * 14.0) + 38.0
    thud_ph = 2 * math.pi * np.cumsum(thud_f) / SR
    thud = np.sin(thud_ph) * np.exp(-t_hit * 5.5) * (ts >= 0.04) * 1.1
    crash = rng.standard_normal(n_sp) * np.exp(-t_hit * 9.0) * (ts >= 0.04) * 0.45
    # Mini horn sting at t=0.45..0.95
    horn_env = np.exp(-np.maximum(0.0, ts - 0.80) * 8.0) * ((ts >= 0.42) & (ts <= 1.15))
    horn_ramp = np.clip((ts - 0.42) / 0.03, 0.0, 1.0)
    horn = (
        0.55 * np.tanh(2.2 * np.sin(2 * math.pi * 196.0 * ts))
        + 0.45 * np.tanh(2.2 * np.sin(2 * math.pi * 247.0 * ts))
    ) * horn_env * horn_ramp * 0.55
    spawn_sfx = soft_limit(thud + crash + horn, drive=1.7, ceiling=0.88)
    write_wav(out_dir / "sfx_dozer_spawn.wav", apply_fade(spawn_sfx, 3, 25))

    # 5. Cartoonish deep dual-tone Dozer Air Horn (0.90s)
    n_hn = int(SR * 0.90)
    th = np.arange(n_hn) / SR
    wob = 1.0 + 0.018 * np.sin(2 * math.pi * 9.0 * th) - 0.04 * (th / 0.90) ** 2
    p1 = 2 * math.pi * np.cumsum(148.0 * wob) / SR
    p2 = 2 * math.pi * np.cumsum(186.0 * wob) / SR
    p3 = 2 * math.pi * np.cumsum(296.0 * wob) / SR
    env_h = np.clip(th / 0.025, 0.0, 1.0) * np.clip((0.90 - th) / 0.14, 0.0, 1.0)
    horn_full = (
        0.50 * np.tanh(2.6 * np.sin(p1))
        + 0.45 * np.tanh(2.6 * np.sin(p2))
        + 0.25 * np.sin(p3)
    ) * env_h
    write_wav(out_dir / "sfx_dozer_horn.wav", soft_limit(horn_full, 1.6, 0.88))

    # 6. Kirby inhale wind-up + suction woosh start (0.48s)
    n_ms = int(SR * 0.48)
    tms = np.arange(n_ms) / SR
    f_ms = 110.0 + 540.0 * (tms / 0.48) ** 1.3 + 42.0 * np.sin(2 * math.pi * 22.0 * tms)
    ph_ms = 2 * math.pi * np.cumsum(f_ms) / SR
    wind_ms = _loop_noise(n_ms, rng, 280.0, 2200.0) * (0.3 + 0.7 * (tms / 0.48))
    ms = (
        0.52 * np.sin(ph_ms)
        + 0.25 * np.sin(ph_ms * 2.0)
        + 0.48 * wind_ms
    ) * np.clip(tms / 0.03, 0.0, 1.0)
    write_wav(out_dir / "sfx_mag_start.wav", apply_fade(soft_limit(ms, 1.6, 0.86), 3, 18))

    # 7. Kirby vacuum wind-rush + comedic warbly hoover loop (0.80s seamless)
    dur_ml = 0.80
    n_ml = int(SR * dur_ml)
    tml = np.arange(n_ml) / SR
    ph_ml = 2 * math.pi * (145.0 * tml - (145.0 * 0.16 / (2 * math.pi * 7.5)) * (np.cos(2 * math.pi * 7.5 * tml) - 1.0))
    rush = _loop_noise(n_ml, rng, 340.0, 2600.0) * (0.60 + 0.40 * np.sin(2 * math.pi * 10.0 * tml))
    sub_wind = _loop_noise(n_ml, rng, 95.0, 320.0)
    ml = (
        0.38 * np.sin(ph_ml)
        + 0.22 * np.sin(ph_ml * 2.0 + 0.4)
        + 0.56 * rush
        + 0.32 * sub_wind
    )
    write_wav(out_dir / "sfx_mag_loop.wav", soft_limit(ml, 1.5, 0.78))

    # 8. Cartoonish Kirby "SHWOOP-GULP" suction pops x3 (0.28s each)
    for idx, (f0, f1, gulp_f) in enumerate([(190.0, 1280.0, 340.0), (240.0, 1420.0, 410.0), (170.0, 1080.0, 290.0)], start=1):
        n_sk = int(SR * 0.28)
        tsk = np.arange(n_sk) / SR
        f_sk = f0 + (f1 - f0) * (tsk / 0.16) ** 1.3
        ph_sk = 2 * math.pi * np.cumsum(f_sk) / SR
        woosh_env = np.exp(-tsk * 14.0) * np.clip(tsk / 0.008, 0.0, 1.0)
        # Comedic low bubble-gulp pop at t = 0.10s
        tg = np.maximum(0.0, tsk - 0.10)
        f_g = gulp_f * (1.0 + 0.75 * (1.0 - np.exp(-tg * 28.0)))
        ph_g = 2 * math.pi * np.cumsum(f_g) / SR
        gulp = np.sin(ph_g) * np.exp(-tg * 18.0) * (tsk >= 0.10)
        suck = (0.65 * np.sin(ph_sk) + 0.25 * np.sin(ph_sk * 2.0)) * woosh_env + 0.75 * gulp
        write_wav(out_dir / f"sfx_mag_suck{idx}.wav", apply_fade(soft_limit(suck, 1.5, 0.88), 2, 12))

    # Two-stage steel latch: a sharp pawl click, then a heavy resonant ka-CHUNK.
    t = np.arange(int(.38*SR))/SR
    hit = np.maximum(t-.042, 0)
    clank = np.sin(2*math.pi*1180*t)*np.exp(-105*t)
    for hz,level,decay in [(79,1.35,15),(197,.78,24),(675,.38,16),(1342,.21,12)]:
        clank += level*np.sin(2*math.pi*hz*hit)*np.exp(-decay*hit)
    noise = np.random.default_rng(928).standard_normal(len(t))
    clank += noise*(.4*np.exp(-120*t)+.8*(t>.042)*np.exp(-100*hit))
    write_wav(out_dir / "sfx_mag_chunk.wav", apply_fade(soft_limit(clank,1.95,.96),1,22))

    # A rubbery two-note nose honk slides into a wobbling spring on polarity reversal.
    t = np.arange(int(SR*.91))/SR
    f = 155+330*np.exp(-13*t)+82*np.sin(2*math.pi*(12*t-4*t*t))*np.exp(-2.5*t)
    phase = 2*math.pi*np.cumsum(f)/SR
    boing = np.sin(phase)+.35*np.sin(phase*2)+.17*np.sin(phase*3)
    honk = np.tanh(2*np.sin(phase*1.49))*np.exp(-((t-.16)/.10)**2)
    launch = (boing+.85*honk)*np.exp(-2.9*t)
    write_wav(out_dir / "sfx_mag_launch.wav", apply_fade(soft_limit(launch,1.65,.94),3,50))

    # 10. Dozer catastrophic wreck explosion + metallic spring/clang (1.45s)
    n_wk = int(SR * 1.45)
    twk = np.arange(n_wk) / SR
    f_wk = 160.0 * np.exp(-twk * 6.0) + 34.0
    ph_wk = 2 * math.pi * np.cumsum(f_wk) / SR
    wk_boom = np.sin(ph_wk) * np.exp(-twk * 2.4) * 1.1
    wk_noise = rng.standard_normal(n_wk) * (np.exp(-twk * 4.5) * 0.8 + np.exp(-np.maximum(0.0, twk - 0.25) * 5.0) * (twk >= 0.25) * 0.5)
    t_cl = np.maximum(0.0, twk - 0.45)
    clang = (np.sin(2 * math.pi * 430.0 * t_cl) + 0.7 * np.sin(2 * math.pi * 685.0 * t_cl)) * np.exp(-t_cl * 5.5) * (twk >= 0.45) * 0.35
    wreck = soft_limit(wk_boom + wk_noise + clang, drive=2.0, ceiling=0.92)
    write_wav(out_dir / "sfx_dozer_wreck.wav", apply_fade(wreck, 2, 35))

    # 11. Dozer hydraulic tank jump (boing + air piston hiss, 0.55s)
    n_jp = int(SR * 0.55)
    tjp = np.arange(n_jp) / SR
    f_jp = 115.0 + 340.0 * (1.0 - np.exp(-tjp * 12.0)) + 26.0 * np.sin(2 * math.pi * 24.0 * tjp)
    ph_jp = 2 * math.pi * np.cumsum(f_jp) / SR
    hiss = rng.standard_normal(n_jp) * np.exp(-tjp * 10.0) * 0.45
    jump = (0.72 * np.sin(ph_jp) + 0.28 * np.sin(ph_jp * 1.5)) * np.exp(-tjp * 4.8) + hiss
    write_wav(out_dir / "sfx_dozer_jump.wav", apply_fade(soft_limit(jump, 1.6, 0.88), 2, 20))

    # 12. Building wall smash demolition crunch (1.15s)
    n_sm = int(SR * 1.15)
    tsm = np.arange(n_sm) / SR
    f_sm = 140.0 * np.exp(-tsm * 7.5) + 32.0
    ph_sm = 2 * math.pi * np.cumsum(f_sm) / SR
    crumble = rng.standard_normal(n_sm) * (np.exp(-tsm * 3.8) * 0.90 + 0.35 * np.exp(-np.maximum(0.0, tsm - 0.22) * 5.0) * (tsm >= 0.22))
    smash = 0.85 * np.sin(ph_sm) * np.exp(-tsm * 3.0) + crumble
    write_wav(out_dir / "sfx_wall_smash.wav", apply_fade(soft_limit(smash, 2.0, 0.92), 2, 35))
    print("Synthesized 15 deterministic Will Dozer SFX WAVs.")


if __name__ == "__main__":
    process_voice_clips()
    synth_sfx()
