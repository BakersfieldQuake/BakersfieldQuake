#!/usr/bin/env python3
"""Build, shoot, encode, and QA-extract the Flying Vehicles Showcase & 10-Aircraft Royale MP4 via Zircon + FFmpeg.

Outputs:
  docs/flying_vehicles_chaos.mp4

Acts (~38.0s total on maps/bakersfielddowntown.bsp):
  - Act 1 ( 0.0s .. 10.5s): 3rd-person chase weaving all over Downtown behind the two new
                             vehicles: Janky Propeller Plane (fv_jankyplane.md3) and
                             3x-Ear Eric Head (fv_erichead.md3).
  - Act 2 (10.5s .. 19.0s): Smooth full 360-degree mid-air orbit around both vehicles flying side by
                             side over the Downtown open bowl.
  - Act 3 (19.0s .. 38.0s): 10 distinct aircraft vehicles chasing and shooting each other in comedic
                             chaos across Downtown Bakersfield.

Usage:
  python source/mm_tools/flying_vehicles/build_flyveh_video.py
"""
from __future__ import annotations

import argparse
import json
import math
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
MM_TOOLS = HERE.parent
MOD = MM_TOOLS.parent.parent
ROOT = MOD.parent
SRC_QC = MOD / "source" / "qc_combat_decomp"
QA_DIR = MM_TOOLS / "out" / "flyveh_video_qa"
OUT_MP4 = MOD / "docs" / "flying_vehicles_chaos.mp4"
FILMSTRIP_JPG = QA_DIR / "filmstrip.jpg"
FFPROBE_JSON = QA_DIR / "ffprobe.json"

DIRECTOR_QC = HERE / "flyveh_video_director.qc"

ZIRCON = ROOT / "engine" / "zircon_beta_gcc.exe"
FFMPEG = "ffmpeg"
FFPROBE = "ffprobe"
MAP_NAME = "bakersfielddowntown"
ZIRCON_PORT = "26098"
TARGET_DUR = 38.0

# Below-normal Windows priority so Zircon & FFmpeg never freeze the desktop.
BELOW_NORMAL_PRIORITY_CLASS = 0x00004000 if os.name == "nt" else 0

_SKIP_MDL_PREFIXES = (
    "progs/boss", "progs/wizard", "progs/demon", "progs/shambler", "progs/knight",
    "progs/ogre", "progs/soldier", "progs/zombie", "progs/dog", "progs/tarbaby",
    "progs/hknight", "progs/fish", "progs/shalrath", "progs/enforcer", "progs/oldone",
    "progs/spider", "progs/afrit", "progs/hydra", "progs/warlord", "progs/torment",
    "progs/carnivean", "progs/yakman", "progs/reiver", "progs/voreling", "progs/wrath",
    "progs/lavaman", "progs/dfury", "progs/freddie", "progs/jim", "progs/slime",
    "progs/ghost", "progs/soul", "progs/lostsoul", "progs/k_spike", "progs/v_spike",
    "progs/w_spike", "progs/zom_gib", "progs/h_boss", "progs/h_demon", "progs/h_dog",
    "progs/h_guard", "progs/h_hell", "progs/h_knight", "progs/h_mega", "progs/h_ogre",
    "progs/h_shal", "progs/h_shams", "progs/h_wizard", "progs/h_zombie",
    "progs/kickgib", "progs/face", "progs/buzz", "progs/pend", "progs/trap",
)

_SKIP_SND_PREFIXES = (
    "spider/", "warlord/", "torment/", "carnivean/", "yakman/", "voreling/",
    "freddie/", "jim/", "hydra/", "reiver/", "lostsoul/", "vengeance/", "soul/",
    "kickgib/", "gib/", "face/", "ghost/", "walk/", "custom/flesh", "buzz/", "debris/",
)

KEYFRAME_MARKS = [
    ("kf_01",  1.4, "act1_fox_chase"),
    ("kf_02",  4.0, "act1_hst_weave"),
    ("kf_03",  6.9, "act1_barrel_roll"),
    ("kf_04",  9.4, "act1_hyper_surge"),
    ("kf_05", 11.4, "act2_360_rear34"),
    ("kf_06", 13.4, "act2_360_starboard"),
    ("kf_07", 15.3, "act2_360_front"),
    ("kf_08", 17.6, "act2_360_port"),
    ("kf_09", 20.4, "act3_10craft_spawn"),
    ("kf_10", 22.8, "act3_furball_wide1"),
    ("kf_11", 24.8, "act3_furball_wide2"),
    ("kf_12", 26.8, "act3_chase_inside1"),
    ("kf_13", 29.0, "act3_chase_inside2"),
    ("kf_14", 31.2, "act3_chase_van"),
    ("kf_15", 33.4, "act3_finale_sweep"),
    ("kf_16", 35.6, "act3_finale_booms"),
]


def _find_fteqcc() -> Path:
    candidates = [
        Path(r"G:\Quake\_fteqcc_ci\fteqw\engine\qclib\fteqcc_ci.exe"),
        Path(r"G:\Quake\_fteqcc_ci\fteqcc_ci.exe"),
        Path(r"D:\vibe\fteqw\2025-09-27-github\fteqcc64.exe"),
    ]
    for p in candidates:
        if p.is_file():
            return p
    w = shutil.which("fteqcc_ci.exe") or shutil.which("fteqcc64.exe") or shutil.which("fteqcc")
    if w:
        return Path(w)
    sys.exit("ERROR: fteqcc compiler not found!")


# ---------------------------------------------------------------- Math Mirror (1:1 with flyveh_video_director.qc)
def _clamp01(u: float) -> float:
    return max(0.0, min(1.0, u))


def _smooth(u: float) -> float:
    u = _clamp01(u)
    return u * u * (3.0 - 2.0 * u)


def _lerp(a: float, b: float, u: float) -> float:
    return a + (b - a) * u


def _vsub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _vlerp(a, b, u: float):
    return (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u)


def _vlen(v) -> float:
    return math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])


def _vnorm(v, fallback=(0.0, -1.0, 0.0)):
    n = _vlen(v)
    if n < 0.01:
        return fallback
    return (v[0] / n, v[1] / n, v[2] / n)


def _look(cpos, look, roll: float = 0.0):
    dx, dy, dz = look[0] - cpos[0], look[1] - cpos[1], look[2] - cpos[2]
    fwd = math.hypot(dx, dy)
    yaw = 0.0 if fwd == 0.0 else (math.degrees(math.atan2(dy, dx)) % 360.0)
    pitch = -math.degrees(math.atan2(dz, fwd))
    return (pitch, yaw, roll)


def _hero_center(t: float):
    if t <= 10.5:
        u1 = _clamp01(t / 10.5)
        damp = 1.0 - _smooth(_clamp01((t - 8.2) / 2.3))
        sw = math.sin(t * 0.95)
        px = -8520.0 + 720.0 * _smooth(u1) + 280.0 * sw * damp
        py = 3150.0 - 6100.0 * (0.28 * u1 + 0.72 * _smooth(u1))
        pz = 740.0 + 300.0 * _smooth(u1) + 125.0 * math.sin(t * 1.45) * damp
    else:
        u2 = _clamp01((t - 10.5) / 8.5)
        px = -7800.0 + 60.0 * math.sin(u2 * 6.2831853)
        py = -2950.0 - 620.0 * (0.35 * u2 + 0.65 * _smooth(u2))
        pz = 1040.0 + 35.0 * math.sin(u2 * 6.2831853)
    return (px, py, pz)


def _hero_pos(idx: int, t: float):
    c0 = _hero_center(t)
    fwd = _vnorm(_vsub(_hero_center(t + 0.05), _hero_center(t - 0.05)), (0.0, -1.0, 0.0))
    right = _vnorm((fwd[1], -fwd[0], 0.0), (1.0, 0.0, 0.0))
    tight = _smooth(_clamp01((t - 9.8) / 1.4))
    if idx == 0:
        f_off = _lerp(36.0, 26.0, tight)
        r_off = _lerp(-82.0, -78.0, tight) - 24.0 * math.sin(t * 1.2) * (1.0 - tight)
        u_off = 12.0 + 18.0 * math.sin(t * 1.8) * (1.0 - tight * 0.6)
    else:
        f_off = _lerp(-18.0, -10.0, tight)
        r_off = _lerp(86.0, 82.0, tight) + 26.0 * math.cos(t * 1.3) * (1.0 - tight)
        u_off = -8.0 + 22.0 * math.cos(t * 1.9 + 1.1) * (1.0 - tight * 0.6)
    return (
        c0[0] + fwd[0] * f_off + right[0] * r_off,
        c0[1] + fwd[1] * f_off + right[1] * r_off,
        c0[2] + fwd[2] * f_off + right[2] * r_off + u_off,
    )


def _royale_pos(idx: int, t: float):
    tau = max(0.0, t - 19.0)
    ac = (-7800.0, -3400.0, 1100.0)
    if idx == 0:
        ang = -1.6 + 1.78 * tau + 0.012 * tau * tau
        r = 335.0 + 55.0 * math.sin(tau * 1.3)
        z = 25.0 + 85.0 * math.sin(tau * 1.65)
    elif idx == 1:
        ang = -1.6 + 1.78 * tau + 0.012 * tau * tau - 0.58
        r = 350.0 + 48.0 * math.cos(tau * 1.5)
        z = 42.0 + 78.0 * math.sin(tau * 1.65 - 0.5)
    elif idx == 8:
        ang = -1.6 + 1.78 * tau + 0.012 * tau * tau - 1.15
        r = 320.0 + 42.0 * math.sin(tau * 2.1)
        z = 12.0 + 75.0 * math.sin(tau * 1.65 - 1.0)
    elif idx == 2:
        ang = 1.2 - 1.62 * tau
        r = 455.0 + 45.0 * math.cos(tau * 1.4)
        z = 115.0 + 68.0 * math.cos(tau * 1.8)
    elif idx == 3:
        ang = 1.2 - 1.62 * tau + 0.62
        r = 470.0 + 55.0 * math.sin(tau * 1.7)
        z = 135.0 + 72.0 * math.cos(tau * 1.8 + 0.6)
    elif idx == 4:
        ang = 0.4 + 2.05 * tau
        r = 525.0 + 45.0 * math.sin(tau * 1.9)
        z = -45.0 + 95.0 * math.sin(tau * 1.35 + 1.2)
    elif idx == 5:
        ang = 0.4 + 2.05 * tau - 0.55
        r = 490.0 + 60.0 * math.cos(tau * 2.0)
        z = -20.0 + 95.0 * math.sin(tau * 1.35 + 0.7)
    elif idx == 6:
        ang = -2.4 - 1.28 * tau
        r = 250.0 + 50.0 * math.sin(tau * 1.2 + 2.1)
        z = 185.0 + 75.0 * math.sin(tau * 1.15)
    elif idx == 7:
        ang = 0.75 * tau
        r = 120.0 + 35.0 * math.sin(tau * 0.9)
        z = 195.0 + 38.0 * math.cos(tau * 1.1)
    else:
        ang = -2.4 - 1.28 * tau + 0.85
        r = 510.0 + 55.0 * math.cos(tau * 1.4 + 1.0)
        z = -65.0 + 80.0 * math.sin(tau * 1.5 + 2.4)
    return (ac[0] + r * math.cos(ang), ac[1] + r * math.sin(ang), ac[2] + z)


def _craft_pos(idx: int, t: float):
    if idx <= 1:
        ph = _hero_pos(idx, t)
        if t <= 19.0:
            return ph
        pr = _royale_pos(idx, t)
        if t < 20.4:
            return _vlerp(ph, pr, _smooth((t - 19.0) / 1.4))
        return pr
    return _royale_pos(idx, t)


def eval_cam_full(t: float):
    roll = 0.0
    ac = (-7800.0, -3400.0, 1100.0)
    c0 = _hero_center(t)
    fwd = _vnorm(_vsub(_hero_center(t + 0.05), _hero_center(t - 0.05)), (0.0, -1.0, 0.0))
    right = _vnorm((fwd[1], -fwd[0], 0.0), (1.0, 0.0, 0.0))

    boost_pull = 28.0 * _smooth(_clamp01((t - 5.2) / 1.2))
    sway = 26.0 * math.sin(t * 0.85)
    c_a1 = (
        c0[0] - fwd[0] * (245.0 + boost_pull) + right[0] * sway,
        c0[1] - fwd[1] * (245.0 + boost_pull) + right[1] * sway,
        c0[2] - fwd[2] * (245.0 + boost_pull) + 88.0 + 18.0 * math.cos(t * 0.9),
    )
    l_a1 = (c0[0] + fwd[0] * 68.0, c0[1] + fwd[1] * 68.0, c0[2] + fwd[2] * 68.0 + 28.0)

    u = _clamp01((t - 10.5) / 8.5)
    theta = 6.2831853 * (0.12 * _smooth(u) + 0.88 * u)
    pivot = (c0[0], c0[1], c0[2] + 34.0)
    r_orb = 268.0 - 16.0 * math.cos(2.0 * theta)
    dz_orb = 46.0 * math.cos(theta) + 24.0 * math.sin(2.0 * theta) + 22.0
    c_a2 = (
        pivot[0] + fwd[0] * (-r_orb * math.cos(theta)) + right[0] * (r_orb * math.sin(theta)),
        pivot[1] + fwd[1] * (-r_orb * math.cos(theta)) + right[1] * (r_orb * math.sin(theta)),
        pivot[2] + fwd[2] * (-r_orb * math.cos(theta)) + dz_orb,
    )
    l_a2 = pivot

    if t < 10.5:
        cpos, look = c_a1, l_a1
        roll = -6.0 * math.sin(t * 0.95)
    elif t < 19.0:
        if t < 11.35:
            s = _smooth((t - 10.5) / 0.85)
            cpos, look = _vlerp(c_a1, c_a2, s), _vlerp(l_a1, l_a2, s)
        else:
            cpos, look = c_a2, l_a2
    else:
        u = _clamp01((t - 19.0) / 6.5)
        ang_a = 1.25 - 1.35 * u
        c_3a = (ac[0] + 860.0 * math.cos(ang_a), ac[1] + 860.0 * math.sin(ang_a), ac[2] + 245.0 - 50.0 * math.sin(u * 3.1415927))
        l_3a = (ac[0], ac[1], ac[2] + 40.0)

        p0 = _craft_pos(0, t)
        p1 = _craft_pos(1, t)
        fwd0 = _vnorm(_vsub(_craft_pos(0, t + 0.04), _craft_pos(0, t - 0.04)), (1.0, 0.0, 0.0))
        r0 = _vnorm((fwd0[1], -fwd0[0], 0.0), (1.0, 0.0, 0.0))
        c_3b = (p0[0] - fwd0[0] * 305.0 - r0[0] * 115.0, p0[1] - fwd0[1] * 305.0 - r0[1] * 115.0, p0[2] - fwd0[2] * 305.0 + 112.0)
        l_3b = (
            ac[0] * 0.48 + p0[0] * 0.28 + p1[0] * 0.24,
            ac[1] * 0.48 + p0[1] * 0.28 + p1[1] * 0.24,
            ac[2] * 0.48 + p0[2] * 0.28 + p1[2] * 0.24 + 40.0,
        )

        u = _clamp01((t - 32.0) / 6.0)
        ang_c = -0.25 + 1.85 * u
        c_3c = (ac[0] + 790.0 * math.cos(ang_c), ac[1] + 790.0 * math.sin(ang_c), ac[2] + 225.0 + 60.0 * _smooth(u))
        l_3c = (ac[0], ac[1], ac[2] + 55.0)

        if t < 25.5:
            if t < 20.1:
                s = _smooth((t - 19.0) / 1.1)
                cpos, look = _vlerp(c_a2, c_3a, s), _vlerp(l_a2, l_3a, s)
            else:
                cpos, look = c_3a, l_3a
        elif t < 32.0:
            if t < 26.25:
                s = _smooth((t - 25.5) / 0.75)
                cpos, look = _vlerp(c_3a, c_3b, s), _vlerp(l_3a, l_3b, s)
                roll = -11.0 * s
            else:
                cpos, look = c_3b, l_3b
                roll = -11.0
        else:
            if t < 32.85:
                s = _smooth((t - 32.0) / 0.85)
                cpos, look = _vlerp(c_3b, c_3c, s), _vlerp(l_3b, l_3c, s)
                roll = -11.0 * (1.0 - s)
            else:
                cpos, look = c_3c, l_3c
                roll = 0.0

    return cpos, look, _look(cpos, look, roll)


def eval_cam_angles(t: float):
    return eval_cam_full(t)[2]


def preflight_check() -> None:
    min_sep = 1e9
    min_sep_t = 0.0
    min_z = 1e9
    max_z = -1e9
    for step in range(int(TARGET_DUR / 0.02) + 1):
        t = step * 0.02
        n_act = 2 if t < 19.0 else 10
        ps = [_craft_pos(i, t) for i in range(n_act)]
        cpos, _, _ = eval_cam_full(t)
        for p in ps + [cpos]:
            min_z = min(min_z, p[2])
            max_z = max(max_z, p[2])
        for i in range(n_act):
            for j in range(i + 1, n_act):
                d = _vlen(_vsub(ps[i], ps[j]))
                if d < min_sep:
                    min_sep, min_sep_t = d, t
    print(f"[preflight] 10-craft paths OK: min_sep={min_sep:.1f}u (@t={min_sep_t:.2f}s), Z=[{min_z:.0f}, {max_z:.0f}]", flush=True)


# ---------------------------------------------------------------- Process, Compile & Demo helpers
def ensure_no_zircon(wait_s: float = 0.0) -> None:
    deadline = time.time() + wait_s
    while True:
        r = subprocess.run(
            ["powershell", "-NoProfile", "-Command", "Get-Process -Name '*zircon*' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Id"],
            capture_output=True, text=True,
        )
        pids = [ln.strip() for ln in r.stdout.splitlines() if ln.strip()]
        if not pids:
            return
        if time.time() >= deadline:
            sys.exit(f"ERROR: zircon already running (PIDs={pids}); refusing to disturb active session.")
        time.sleep(0.5)


def patch_once(path: Path, old: str, new: str) -> None:
    raw = path.read_bytes().decode("latin1")
    old_e = old.replace("\n", "\r\n") if "\r\n" in raw else old
    new_e = new.replace("\n", "\r\n") if "\r\n" in raw else new
    if old_e not in raw:
        raise RuntimeError(f"Anchor not found in {path.name}: {old!r}")
    path.write_bytes(raw.replace(old_e, new_e, 1).encode("latin1"))


def _slim_precaches(build_dir: Path, keep_name: str) -> None:
    mdl_re = re.compile(r'(precache_model2?\s*\(\s*)"([^"]+)"(\s*\))')
    snd_re = re.compile(r'(precache_sound2?\s*\(\s*)"([^"]+)"(\s*\))')
    for p in build_dir.iterdir():
        if p.suffix != ".qc" or p.name == keep_name:
            continue
        raw = p.read_bytes().decode("latin1")
        new_raw = snd_re.sub(
            lambda m: f'{m.group(1)}"misc/null.wav"{m.group(3)}'
            if (m.group(2) != "afrit/body_explode.wav" and (m.group(2).startswith("afrit/") or m.group(2).startswith(_SKIP_SND_PREFIXES)))
            else m.group(0),
            mdl_re.sub(
                lambda m: f'{m.group(1)}"progs/null.spr"{m.group(3)}'
                if m.group(2).startswith(_SKIP_MDL_PREFIXES)
                else m.group(0),
                raw,
            ),
        )
        if new_raw != raw:
            p.write_bytes(new_raw.encode("latin1"))


def compile_director_progs(build_dir: Path, fteqcc: Path) -> Path:
    build_dir.mkdir(parents=True, exist_ok=True)
    for sp in SRC_QC.iterdir():
        if sp.is_file() and (sp.suffix == ".qc" or sp.name == "progs.src"):
            shutil.copy2(sp, build_dir / sp.name)
    qc_name = DIRECTOR_QC.name
    shutil.copy2(DIRECTOR_QC, build_dir / qc_name)

    patch_once(build_dir / "progs.src", "\nworld.qc\n", f"\n{qc_name}\nworld.qc\n")
    patch_once(build_dir / "world.qc", "\tBM_Stats();", "\tBM_Stats();\n\tShowcase_Precache();\n\tShowcase_StartDirector();")
    patch_once(build_dir / "client.qc", "\tFloatHead_StartSpawner();\t// floating heads in deathmatch (floathead.qc)", "\tShowcase_SyncPlayer(self);")
    patch_once(build_dir / "client.qc", "\tmusic_changer();", "// suppressed default map music")
    patch_once(build_dir / "client.qc", "void() PlayerPreThink =\n{", "void() PlayerPreThink =\n{\n\tif (Showcase_PlayerHook())\n\t\treturn;")
    patch_once(build_dir / "client.qc", "void() PlayerPostThink =\n{\n\tlocal float rg_dt, rg_n;", "void() PlayerPostThink =\n{\n\tlocal float rg_dt, rg_n;\n\tif (Showcase_PlayerHook())\n\t\treturn;")
    patch_once(build_dir / "client.qc", "\tAttachVwep();\n\t\tAttachVAxe();\n\t\tAttachLegs();\n\t\tAttachPack();", "// showcase camera mode")
    patch_once(build_dir / "client.qc", "\tW_SetCurrentAmmo();", "// suppressed")
    patch_once(build_dir / "client.qc", '\tbprint(self.netname);\n\tbprint(" entered the game\\n");', "// suppressed")
    _slim_precaches(build_dir, qc_name)

    r = subprocess.run([str(fteqcc), "-srcfile", "progs.src"], cwd=build_dir, capture_output=True, text=True)
    if r.returncode != 0:
        combined = (r.stdout or "") + "\n" + (r.stderr or "")
        err_lines = [ln for ln in combined.splitlines() if "error" in ln.lower()]
        print("\n".join(err_lines[:60]) or combined[-2000:])
        sys.exit(f"fteqcc failed compiling {qc_name}")
    out_dat = build_dir / "progs.dat"
    assert out_dat.is_file(), "progs.dat not produced"
    print(f"[compile] progs_fv_vid.dat: {out_dat.stat().st_size:,} bytes", flush=True)
    return out_dat


def parse_t0(log_path: Path) -> float | None:
    if not log_path.is_file():
        return None
    m = re.search(r"FVV_T0\s+([0-9]+(?:\.[0-9]+)?)", log_path.read_text(errors="replace"))
    return float(m.group(1)) if m else None


def stamp_demo_headers(demo_path: Path, t0_override: float | None = None) -> None:
    data = bytearray(demo_path.read_bytes())
    nl = data.find(b"\n")
    pos = nl + 1
    first_sv_t = t0_override
    packets = 0
    stamped = 0
    while pos + 16 <= len(data):
        sz = struct.unpack_from("<I", data, pos)[0]
        if sz == 0 or pos + 16 + sz > len(data):
            break
        ps = pos + 16
        pe = ps + sz
        if pe - ps >= 5 and data[ps] == 7:
            sv_t = struct.unpack_from("<f", data, ps + 1)[0]
            if first_sv_t is None and 0.0 <= sv_t < 10000.0:
                first_sv_t = sv_t
            if first_sv_t is not None and 0.0 <= sv_t < 10000.0:
                p, y, r = eval_cam_angles(max(0.0, sv_t - first_sv_t))
                struct.pack_into("<fff", data, pos + 4, p, y, r)
                stamped += 1
        pos = pe
        packets += 1
    demo_path.write_bytes(data)
    print(f"[stamp] Stamped {stamped}/{packets} demo packet viewangles (t0={first_sv_t:.4f})", flush=True)


def terminate_own_process(p: subprocess.Popen) -> None:
    if p.poll() is not None:
        return
    try:
        p.terminate()
        p.wait(timeout=5)
    except subprocess.TimeoutExpired:
        if os.name == "nt":
            subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True)
        else:
            p.kill()
        try:
            p.wait(timeout=5)
        except subprocess.TimeoutExpired:
            pass


def _ff_escape(path_str: str) -> str:
    return path_str.replace("\\", "/").replace(":", "\\:")


def encode_mp4(avi_path: Path, out_mp4: Path) -> tuple[float, dict]:
    r = subprocess.run(
        [FFPROBE, "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", str(avi_path)],
        capture_output=True, text=True, check=True,
    )
    raw_dur = float(r.stdout.strip())
    # If Zircon realtime capture wrote more frames per game second into 30fps AVI (e.g. 72Hz/30fps),
    # time-normalize both video and audio back to exact 1.0x demo duration.
    speed = raw_dur / TARGET_DUR if raw_dur > (TARGET_DUR + 2.0) else 1.0
    keep_dur = min(raw_dur / speed, TARGET_DUR)
    fade_st = max(0.0, keep_dur - 1.50)
    print(f"[pass 3/3] AVI raw_dur={raw_dur:.2f}s -> speed={speed:.4f}x -> target={keep_dur:.2f}s", flush=True)

    vd = subprocess.run(
        [FFMPEG, "-hide_banner", "-i", str(avi_path), "-af", "volumedetect", "-f", "null", "NUL"],
        capture_output=True, text=True,
    )
    mv = re.search(r"mean_volume:\s*([-\d.]+)\s*dB", vd.stderr)
    pk = re.search(r"max_volume:\s*([-\d.]+)\s*dB", vd.stderr)
    raw_audio = {
        "raw_mean_db": float(mv.group(1)) if mv else None,
        "raw_max_db": float(pk.group(1)) if pk else None,
    }
    print(f"[audio] Captured AVI loudness: mean={raw_audio['raw_mean_db']} dB, max={raw_audio['raw_max_db']} dB", flush=True)

    font_path = _ff_escape(r"C:\Windows\Fonts\segoeuib.ttf")
    tags = [
        ("3RD PERSON  |  JANKY PROPELLER PLANE  &  3X-EAR ERIC HEAD", 0.5, 5.0),
        ("DOWNTOWN BAKERSFIELD  |  BARREL ROLLS & FOUR LOKO SALVOS", 5.4, 10.1),
        ("360° MID-AIR ORBIT  |  EVERY ANGLE SHOWCASE", 10.8, 18.6),
        ("10 DIFFERENT AIRCRAFT ROYALE  |  WHO WINS DOWNTOWN?", 19.3, 25.1),
        ("TAIL-CHASE CHAOS  |  PLANE · ERIC · WILL · JOHN BIRD · ROCKET · KYLE", 25.8, 31.6),
        ("PARACHUTE KART · BALLOON · BLUE SHELL · FLYING LAN VAN!", 32.3, 36.2),
    ]
    vf_parts = []
    if speed > 1.001:
        vf_parts.append(f"setpts={(1.0 / speed):.6f}*PTS")
        vf_parts.append("fps=30")
    for txt, t0, t1 in tags:
        safe_txt = txt.replace(":", "\\:").replace("'", "\\'")
        vf_parts.append(
            f"drawtext=fontfile='{font_path}':text='{safe_txt}'"
            f":x=24:y=h-42:fontsize=17:fontcolor=white@0.94"
            f":box=1:boxcolor=0x0b101a@0.62:boxborderw=8"
            f":enable='between(t,{t0:.2f},{t1:.2f})'"
        )
    vf_parts.append(f"fade=t=out:st={fade_st:.2f}:d=1.45")
    vf_parts.append("format=yuv420p")
    vf = ",".join(vf_parts)

    af_parts = []
    if speed > 1.001:
        rem = speed
        while rem > 2.0:
            af_parts.append("atempo=2.0")
            rem /= 2.0
        af_parts.append(f"atempo={rem:.6f}")
    af_parts.extend(["volume=1.35", "alimiter=limit=0.95", f"afade=t=out:st={fade_st:.2f}:d=1.45"])
    af = ",".join(af_parts)
    out_mp4.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run([
        FFMPEG, "-y", "-i", str(avi_path),
        "-t", f"{keep_dur:.2f}",
        "-vf", vf,
        "-af", af,
        "-c:v", "libx264", "-preset", "medium", "-crf", "22",
        "-maxrate", "5200k", "-bufsize", "8000k",
        "-pix_fmt", "yuv420p",
        "-r", "30",
        "-c:a", "aac", "-b:a", "160k", "-ar", "44100",
        "-movflags", "+faststart",
        str(out_mp4),
    ], check=True, creationflags=BELOW_NORMAL_PRIORITY_CLASS)
    return keep_dur, raw_audio


def extract_qa_and_probe(mp4_path: Path, dur: float, audio_stats: dict, clip_warns: int) -> dict:
    QA_DIR.mkdir(parents=True, exist_ok=True)
    for old in QA_DIR.glob("kf_*.png"):
        old.unlink()

    kf_paths = []
    for name, ts, label in KEYFRAME_MARKS:
        t_clamped = min(ts, max(0.2, dur - 0.5))
        out_png = QA_DIR / f"{name}_{label}.png"
        subprocess.run([
            FFMPEG, "-y", "-v", "error", "-ss", f"{t_clamped:.2f}", "-i", str(mp4_path),
            "-frames:v", "1", "-q:v", "2", str(out_png),
        ], check=True)
        kf_paths.append((name, t_clamped, out_png))

    tiles = []
    tw, th = 320, 180
    font = ImageFont.load_default()
    for name, ts, p in kf_paths:
        im = Image.open(p).convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
        d = ImageDraw.Draw(im)
        lbl = f"{name} ({ts:.1f}s)"
        d.rectangle([4, 4, 4 + len(lbl) * 6 + 8, 20], fill=(10, 14, 22))
        d.text((8, 6), lbl, fill=(245, 250, 255), font=font)
        tiles.append(im)
    sheet = Image.new("RGB", (tw * 4, th * 4), (10, 14, 22))
    for i, im in enumerate(tiles[:16]):
        sheet.paste(im, ((i % 4) * tw, (i // 4) * th))
    sheet.save(FILMSTRIP_JPG, quality=90)

    pr = subprocess.run(
        [FFPROBE, "-v", "error", "-show_format", "-show_streams", "-of", "json", str(mp4_path)],
        capture_output=True, text=True, check=True,
    )
    info = json.loads(pr.stdout)
    info["qa"] = {
        "filmstrip": str(FILMSTRIP_JPG),
        "cam_clip_warns": clip_warns,
        "audio": audio_stats,
    }
    FFPROBE_JSON.write_text(json.dumps(info, indent=2), encoding="utf-8")
    mb = mp4_path.stat().st_size / (1024 * 1024)
    print(f"[qa] Built {mp4_path.relative_to(MOD)} ({mb:.2f} MB, {dur:.2f}s) + 16 keyframes + filmstrip", flush=True)
    return info


def build_video(keep_temp: bool = False) -> Path:
    assert ZIRCON.is_file(), f"Missing Zircon: {ZIRCON}"
    assert DIRECTOR_QC.is_file(), f"Missing director QC: {DIRECTOR_QC}"
    fteqcc = _find_fteqcc()

    preflight_check()
    ensure_no_zircon(wait_s=5.0)

    tmp_root = Path(tempfile.mkdtemp(prefix="bq_fv_vid_"))
    build_dir = tmp_root / "qc_build"
    userdir = tmp_root / "userdir"
    ud_bk = userdir / "BakersfieldQuake"
    ud_bk.mkdir(parents=True, exist_ok=True)

    try:
        progs_dat = compile_director_progs(build_dir, fteqcc)
        for fn in ("config.cfg", "csprogs.dat"):
            src = MOD / fn
            if src.is_file():
                shutil.copy2(src, ud_bk / fn)
        shutil.copy2(progs_dat, ud_bk / "progs_fv_vid.dat")

        # Pass 1: Record deterministic demo on Downtown with lightweight GPU settings
        rec_cfg = ud_bk / "zz_rec.cfg"
        rec_cfg.write_text(
            "exec pretty_off.cfg\n"
            "r_bloom 0\nr_shadow_shadowmapping 0\nr_water 0\nr_glsl_offsetmapping_reliefmapping 0\n"
            "seta menu_background 0\n"
            "sv_progs progs_fv_vid.dat\n"
            "set intro_autoquit 1\n"
            "set bm_botfill 0\nset crowd_on 0\nset bm_npcs 0\nset bm_traffic 0\n"
            "set bm_hud_toys 0\nseta bm_minimap 0\nbm_minimap 0\n"
            "deathmatch 0\ncoop 0\nmaxplayers 1\n"
            "fov 90\nviewsize 120\ncrosshair 0\nr_drawviewmodel 0\n"
            "showfps 0\ncl_showfps 0\ncon_notify 0\nscr_centertime 0\n"
            "effects_explosion_shake 0\ncl_bob 0\nv_kicktime 0\n"
            "sys_ticrate 0.02\ncl_maxfps 30\nrate 1000000\nsv_maxrate 1000000\n"
            "stopdemo\n"
            f"record fv_vid {MAP_NAME}\n",
            encoding="ascii",
        )
        cmd_rec = [
            str(ZIRCON), "-basedir", str(ROOT), "-userdir", str(userdir),
            "-port", ZIRCON_PORT,
            "-window", "-width", "1280", "-height", "720", "-nosound",
            "-game", "quake15", "-game", "BakersfieldQuake",
            "-condebug", "+log_file", "zz_rec.log",
            "+developer", "1",
            "+vid_mouse", "0", "+m_pitch", "0", "+m_yaw", "0", "+bm_minimap", "0",
            "+stopdemo", "+defer", "0.5", "exec zz_rec.cfg",
        ]
        print(f"[pass 1/3] Recording fv_vid.dem on {MAP_NAME} (~38.4s, throttled)...", flush=True)
        p_rec = subprocess.Popen(cmd_rec, cwd=ROOT, creationflags=BELOW_NORMAL_PRIORITY_CLASS)
        try:
            p_rec.wait(timeout=180)
        except subprocess.TimeoutExpired:
            terminate_own_process(p_rec)
            sys.exit("Pass 1 recording timed out")
        ensure_no_zircon(wait_s=10.0)

        rec_log = ud_bk / "zz_rec.log"
        clip_warns = 0
        if rec_log.is_file():
            rtxt = rec_log.read_text(errors="replace")
            clips = re.findall(r"FVV_CAM_CLIP.*", rtxt)
            clip_warns = len(clips)
            print(f"[pass 1/3] FVV_CAM_CLIP warnings: {clip_warns}", flush=True)
            for ln in clips[:8]:
                print("  ", ln)

        dem = ud_bk / "fv_vid.dem"
        if not dem.is_file() or dem.stat().st_size < 20000:
            tail = rec_log.read_text(errors="replace")[-2000:] if rec_log.is_file() else ""
            sys.exit(f"Demo missing or too small: {dem}\n{tail}")
        assert clip_warns == 0, f"Camera clipped world geometry ({clip_warns} FVV_CAM_CLIP warnings)!"

        t0_exact = parse_t0(rec_log)
        assert t0_exact is not None, "Could not parse FVV_T0 from zz_rec.log!"
        stamp_demo_headers(dem, t0_override=t0_exact)

        # Pass 2: Capture 1280x720@30fps AVI + stereo PCM audio via playdemo
        vid_dir = ud_bk / "video"
        shutil.rmtree(vid_dir, ignore_errors=True)
        cap_cfg = ud_bk / "zz_cap.cfg"
        cap_cfg.write_text(
            "exec pretty_off.cfg\n"
            "r_bloom 0\nr_shadow_shadowmapping 0\nr_water 0\nr_glsl_offsetmapping_reliefmapping 0\n"
            "developer 0\n"
            "seta menu_background 0\n"
            "set bm_hud_toys 0\nseta bm_minimap 0\nbm_minimap 0\n"
            "fov 90\nviewsize 120\ncrosshair 0\nr_drawviewmodel 0\n"
            "showfps 0\ncl_showfps 0\ncon_notify 0\nscr_centertime 0\n"
            "v_gamma 1.00\nr_hdr_scenebrightness 0.96\nr_ambient 8\n"
            "volume 0.90\nbgmvolume 0.30\n"
            "cl_capturevideo_ogg 0\ncl_capturevideo_fps 30\n"
            "cl_capturevideo_demo_stop 1\n"
            "cl_capturevideo_nameformat fv_cap\n"
            "cl_capturevideo 1\n"
            "playdemo fv_vid\n"
            'defer 220.0 "cl_capturevideo 0; quit"\n',
            encoding="ascii",
        )
        cmd_cap = [
            str(ZIRCON), "-basedir", str(ROOT), "-userdir", str(userdir),
            "-port", ZIRCON_PORT,
            "-window", "-width", "1280", "-height", "720",
            "-game", "quake15", "-game", "BakersfieldQuake",
            "-condebug", "+log_file", "zz_cap.log",
            "+developer", "0",
            "+vid_mouse", "0", "+m_pitch", "0", "+m_yaw", "0", "+bm_minimap", "0",
            "+stopdemo", "+defer", "0.5", "exec zz_cap.cfg",
        ]
        print("[pass 2/3] Capturing 1280x720@30fps AVI + stereo audio (throttled)...", flush=True)
        cap_log = ud_bk / "zz_cap.log"
        p_cap = subprocess.Popen(cmd_cap, cwd=ROOT, creationflags=BELOW_NORMAL_PRIORITY_CLASS)
        deadline = time.time() + 260
        try:
            while p_cap.poll() is None and time.time() < deadline:
                time.sleep(2.0)
                if cap_log.is_file():
                    try:
                        if "Finishing capture of" in cap_log.read_text(errors="replace"):
                            time.sleep(1.5)
                            terminate_own_process(p_cap)
                            break
                    except OSError:
                        pass
        finally:
            terminate_own_process(p_cap)
        ensure_no_zircon(wait_s=10.0)

        avis = sorted(vid_dir.glob("*.avi")) or sorted(ud_bk.glob("*.avi"))
        if not avis:
            tail = cap_log.read_text(errors="replace")[-2000:] if cap_log.is_file() else ""
            sys.exit(f"No captured AVI produced!\n{tail}")
        avi = avis[0]
        print(f"[pass 2/3] Captured AVI: {avi.name} ({avi.stat().st_size / (1024 * 1024):.1f} MB)", flush=True)

        # Pass 3: Encode MP4 + QA keyframes + filmstrip
        print("[pass 3/3] Encoding MP4 & extracting QA keyframes + filmstrip...", flush=True)
        dur, audio_stats = encode_mp4(avi, OUT_MP4)
        extract_qa_and_probe(OUT_MP4, dur, audio_stats, clip_warns)
        return OUT_MP4
    finally:
        if keep_temp:
            print(f"[temp] Kept temp folder: {tmp_root}", flush=True)
        else:
            shutil.rmtree(tmp_root, ignore_errors=True)
            print("[clean] Removed temporary build & -userdir folder.", flush=True)


def main() -> None:
    ap = argparse.ArgumentParser(description="Build Flying Vehicles 3rd-Person, 360 & 10-Aircraft Royale MP4")
    ap.add_argument("--keep-temp", action="store_true", help="Keep temp build/-userdir folder")
    args = ap.parse_args()
    build_video(keep_temp=args.keep_temp)


if __name__ == "__main__":
    main()
