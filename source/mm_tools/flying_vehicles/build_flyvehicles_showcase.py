#!/usr/bin/env python3
"""Build 100% self-contained Interactive 3D Flying Vehicles Showcase HTML:
  docs/flying_vehicles_showcase.html

Reads all 6 MD3s, textures, .skin mappings, and WAVs directly from zz_flyvehicles.pk3
so the showcase always reflects the exact packaged game assets.
"""
from __future__ import annotations

import base64
import gzip
import io
import json
import os
import sys
import tempfile
import wave
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
MM_TOOLS_DIR = HERE.parent
REPO_ROOT = MM_TOOLS_DIR.parent.parent

for _p in (str(HERE), str(MM_TOOLS_DIR)):
    if _p not in sys.path:
        sys.path.insert(0, _p)

import common as C  # noqa: E402
import md3lib  # noqa: E402


def _b64_gz(arr: np.ndarray) -> str:
    return base64.b64encode(gzip.compress(arr.tobytes(), compresslevel=6)).decode("ascii")


def _encode_md3_for_webgl(md3_bytes: bytes) -> dict:
    tmp = tempfile.mktemp(".md3")
    try:
        Path(tmp).write_bytes(md3_bytes)
        m = md3lib.read(tmp)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)

    nf = m["nframes"]
    surfs_out = []
    tot_v = 0
    tot_t = 0
    for s in m["surfaces"]:
        nv = len(s["st"])
        nt = len(s["tris"])
        tot_v += nv
        tot_t += nt

        # Pack quantized delta-encoded positions (int16 * 64) & normals (int8 * 127)
        pos_arr = np.zeros((nf, nv, 4), dtype=np.int16)
        nrm_arr = np.zeros((nf, nv, 4), dtype=np.int8)
        for fi, (vv, nn) in enumerate(s["frames"]):
            v_np = np.asarray(vv, dtype=np.float32)
            n_np = np.asarray(nn, dtype=np.float32)
            pos_arr[fi, :, :3] = np.clip(np.rint(v_np * 64.0), -32767, 32767).astype(np.int16)
            nrm_arr[fi, :, :3] = np.clip(np.rint(n_np * 127.0), -127, 127).astype(np.int8)

        # Delta-encode frame-to-frame for massive gzip compression
        pos_delta = pos_arr.copy()
        pos_delta[1:] = pos_arr[1:] - pos_arr[:-1]
        nrm_delta = nrm_arr.copy()
        nrm_delta[1:] = (nrm_arr[1:].astype(np.int16) - nrm_arr[:-1].astype(np.int16)).astype(np.int8)

        uv_arr = np.asarray(s["st"], dtype=np.float32)
        tris_arr = np.asarray(s["tris"], dtype=np.uint16)
        edges_set = set()
        for a, b, c in s["tris"]:
            edges_set.add((min(a, b), max(a, b)))
            edges_set.add((min(b, c), max(b, c)))
            edges_set.add((min(c, a), max(c, a)))
        edges_arr = np.asarray(sorted(edges_set), dtype=np.uint16)

        surfs_out.append({
            "name": s["name"],
            "shader": s["shader"],
            "nv": nv,
            "nt": nt,
            "ne": len(edges_arr),
            "pos": _b64_gz(pos_delta),
            "nrm": _b64_gz(nrm_delta),
            "uv": _b64_gz(uv_arr),
            "tris": _b64_gz(tris_arr),
            "edges": _b64_gz(edges_arr),
        })
    return {"nf": nf, "nv": tot_v, "nt": tot_t, "surfaces": surfs_out}


def _tex_uri(png_bytes: bytes, bright_lift: float = 1.45, additive: bool = False) -> str:
    im = Image.open(io.BytesIO(png_bytes)).convert("RGB")
    if not additive and bright_lift != 1.0:
        arr = np.clip(np.asarray(im, dtype=np.float32) * bright_lift, 0, 255).astype(np.uint8)
        im = Image.fromarray(arr, "RGB")
    buf = io.BytesIO()
    im.save(buf, format="PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode("ascii")


def _wav_info_uri(wav_bytes: bytes) -> dict:
    with wave.open(io.BytesIO(wav_bytes), "rb") as w:
        dur = w.getnframes() / float(w.getframerate())
    return {
        "dur": round(dur, 2),
        "uri": "data:audio/wav;base64," + base64.b64encode(wav_bytes).decode("ascii"),
    }


def build_showcase(pk3_path: Path, out_html: Path) -> None:
    with zipfile.ZipFile(pk3_path, "r") as z:
        textures_map = {}
        for name in sorted(z.namelist()):
            if name.startswith("progs/") and name.endswith(".png"):
                key = name[:-4]
                is_fx = key.endswith("_fx")
                textures_map[key] = _tex_uri(z.read(name), bright_lift=(1.0 if is_fx else 1.45), additive=is_fx)

        def pack_veh(vid, title, subtitle, impulse_cmd, desc, model_path, proj_path, proj_name, proj_desc,
                     skin0_map, skin1_map, proj_skin_map, fx_theme, sfx_list):
            veh_m = _encode_md3_for_webgl(z.read(model_path))
            proj_m = _encode_md3_for_webgl(z.read(proj_path))
            sfx_out = []
            for s_id, s_label, s_role, s_path in sfx_list:
                info = _wav_info_uri(z.read(s_path))
                sfx_out.append({"id": s_id, "label": s_label, "role": s_role, "dur": info["dur"], "uri": info["uri"]})
            return {
                "id": vid,
                "title": title,
                "subtitle": subtitle,
                "impulse": impulse_cmd,
                "desc": desc,
                "model": veh_m,
                "projModel": proj_m,
                "projName": proj_name,
                "projDesc": proj_desc,
                "skin0": skin0_map,
                "skin1": skin1_map,
                "projSkin": proj_skin_map,
                "fxTheme": fx_theme,
                "sounds": sfx_out,
            }

        vehicles = [
            pack_veh(
                "jankyplane",
                "1. Janky Propeller Plane",
                "Wooden Crate Biplane · Flexing Canvas Wings · Seated Quake Ranger",
                "impulse 147",
                "Duct-taped plywood fuselage with wet-noodle canvas wings that wobble asymmetrically, uneven sputtering 2-blade prop, dangling bicycle wheels, and the Quake 1 Ranger gripping a broomstick inside the open cockpit.",
                "progs/fv_jankyplane.md3",
                "progs/fv_janky_bolt.md3",
                "Rusty Hex-Bolt",
                "Oversized spinning rusty bolt with a crooked duct-taped wooden tail fin that rattles & smokes on launch.",
                {"plane_wood": "progs/fv_janky_wood", "plane_fx": "progs/fv_janky_wood", "ranger_pilot": "progs/fv_ranger"},
                {"plane_wood": "progs/fv_janky_wood_hurt", "plane_fx": "progs/fv_janky_wood", "ranger_pilot": "progs/fv_ranger"},
                {"bolt": "progs/fv_janky_wood"},
                {"fireColor": [0.96, 0.68, 0.25], "smokeColor": [0.45, 0.43, 0.40], "additiveSurfs": ["plane_fx"]},
                [
                    ("putter1", "Engine Putter #1", "Cruise 2-stroke chug", "sound/flyvehicles/plane_putter1.wav"),
                    ("putter2", "Engine Putter #2", "Misfire & backfire pop", "sound/flyvehicles/plane_putter2.wav"),
                    ("putter3", "Engine Putter #3", "High-RPM wobble chug", "sound/flyvehicles/plane_putter3.wav"),
                    ("takeoff", "Sputter Takeoff", "Starter crank & cough", "sound/flyvehicles/plane_takeoff.wav"),
                    ("boost", "Rattling Boost", "Redline prop rattle & wind", "sound/flyvehicles/plane_boost.wav"),
                    ("fire", "Fire Rusty Bolt", "Spring-loaded THWACK-PING", "sound/flyvehicles/plane_fire.wav"),
                    ("proj_hit", "Bolt Impact", "Metallic ding & splinter", "sound/flyvehicles/plane_bolt_hit.wav"),
                    ("hit", "Wing Damage / Pain", "Wood crack + cartoon boing", "sound/flyvehicles/plane_hit.wav"),
                    ("flip", "Crazy Flip (R)", "Wood groan & kazoo whoosh", "sound/flyvehicles/plane_flip.wav"),
                    ("horn", "Bulb Horn (V)", "Wheezy AHOOGA honk", "sound/flyvehicles/plane_horn.wav"),
                    ("crash", "Crash Sequence", "Stuka whistle -> shatter boom", "sound/flyvehicles/plane_crash.wav"),
                ],
            ),
            pack_veh(
                "erichead",
                "2. Eric's Head (3x Giant Ears)",
                "Colossal 3x Flapping Dumbo Ears · Screaming Jaw · Four Loko Launcher",
                "impulse 148",
                "Reconstructed from Eric's head with 3x scaled giant Dumbo ornithopter ears (~162u wingspan) that flap, feather, and panic-flail independently while his jaw drops wide to spit Watermelon Four Loko cans.",
                "progs/fv_erichead.md3",
                "progs/fv_fourloko.md3",
                "Watermelon Four Loko 24oz",
                "Spinning 24oz Watermelon Four Loko tallboy can that explodes into sticky/tipsy fizzy watermelon mist.",
                {"head": "progs/fv_erichead", "ear_left": "progs/fv_erichead", "ear_right": "progs/fv_erichead"},
                {"head": "progs/fv_erichead_hurt", "ear_left": "progs/fv_erichead_hurt", "ear_right": "progs/fv_erichead_hurt"},
                {"can_label": "progs/fv_fourloko_label", "can_metal": "progs/fv_fourloko_metal"},
                {"fireColor": [0.95, 0.28, 0.58], "smokeColor": [0.22, 0.90, 0.42], "additiveSurfs": []},
                [
                    ("flap1", "Ear Flap #1", "Meaty ear downstroke", "sound/flyvehicles/eric_flap1.wav"),
                    ("flap2", "Ear Flap #2", "Mid-pitch ear slap", "sound/flyvehicles/eric_flap2.wav"),
                    ("flap3", "Ear Flap #3", "Rapid panic ear snap", "sound/flyvehicles/eric_flap3.wav"),
                    ("takeoff", "Ear-Clap Takeoff", "Double ear launch", "sound/flyvehicles/eric_takeoff.wav"),
                    ("boost", "Supersonic Ear Roar", "Wind rush & ear flutter", "sound/flyvehicles/eric_boost.wav"),
                    ("fire", "Spit Four Loko", "Tab psssht + can launch", "sound/flyvehicles/eric_fire.wav"),
                    ("proj_hit", "Four Loko Splat", "Aluminum bonk + fizz splash", "sound/flyvehicles/eric_loko_hit.wav"),
                    ("hit", "Head Slap / Pain", "Slap + wobbling ear flub", "sound/flyvehicles/eric_hit.wav"),
                    ("flip", "Crazy Flip (R)", "Helicopter ear-whir whoop", "sound/flyvehicles/eric_flip.wav"),
                    ("voice1", "Voice Clip #1 (V)", "Canis Lupus Fantasy", "sound/flyvehicles/eric_voice1.wav"),
                    ("voice2", "Voice Clip #2", "Doppler scream", "sound/flyvehicles/eric_voice2.wav"),
                    ("crash", "Crash Sequence", "Doppler scream + ear splat", "sound/flyvehicles/eric_crash.wav"),
                ],
            ),
            pack_veh(
                "willmegaman",
                "3. Will Riding Mega Man",
                "Turnaround-Textured Will · Chrome Mega Man Bar · Twin Spinning Tires",
                "impulse 149",
                "Built from Will's 360 turnaround video riding the chrome Mega Man bar: kicking his boots, leaning into turns, gripping the handlebars as the giant tires spin and wobble mid-air while firing mini Mega Man bars.",
                "progs/fv_willmegaman.md3",
                "progs/fv_minibar.md3",
                "Mini Mega Man Bar",
                "Spinning miniature chrome Mega Man bar with dual mini-tires & sparking nose tip that blasts targets back.",
                {"mm_bar": "progs/fv_megaman", "mm_wheel_l": "progs/fv_megaman", "mm_wheel_r": "progs/fv_megaman", "will_body": "progs/fv_will", "spark_fx": "progs/fv_will_fx"},
                {"mm_bar": "progs/fv_megaman_hurt", "mm_wheel_l": "progs/fv_megaman_hurt", "mm_wheel_r": "progs/fv_megaman_hurt", "will_body": "progs/fv_will_hurt", "spark_fx": "progs/fv_will_fx"},
                {"minibar": "progs/fv_megaman", "miniwheels": "progs/fv_megaman", "minispark": "progs/fv_will_fx"},
                {"fireColor": [1.0, 0.78, 0.25], "smokeColor": [0.95, 0.55, 0.18], "additiveSurfs": ["spark_fx", "minispark"]},
                [
                    ("hum1", "Axle Hum #1", "Electric bar buzz + sizzle", "sound/flyvehicles/will_hum1.wav"),
                    ("hum2", "Axle Hum #2", "Mid-RPM tire whir", "sound/flyvehicles/will_hum2.wav"),
                    ("hum3", "Axle Hum #3", "High-RPM spark crackle", "sound/flyvehicles/will_hum3.wav"),
                    ("takeoff", "Tire-Chirp Takeoff", "Pneumatic skrrt + turbine", "sound/flyvehicles/will_takeoff.wav"),
                    ("boost", "Spark Turbo Boost", "High-voltage whine & sparks", "sound/flyvehicles/will_boost.wav"),
                    ("fire", "Launch Mini Bar", "Chrome zing + spark zap", "sound/flyvehicles/will_fire.wav"),
                    ("proj_hit", "Mini Bar Impact", "Heavy clang + rubber boing", "sound/flyvehicles/will_bar_hit.wav"),
                    ("hit", "Wobble Hit / Pain", "Metallic clank + tire boing", "sound/flyvehicles/will_hit.wav"),
                    ("flip", "Crazy Flip (R)", "Turbo tire spin & whistle", "sound/flyvehicles/will_flip.wav"),
                    ("horn", "Mega Man Horn (V)", "Mega Mayaaaan!", "sound/flyvehicles/will_horn.wav"),
                    ("crash", "Crash Sequence", "Spinout whistle + clang boom", "sound/flyvehicles/will_crash.wav"),
                ],
            ),
        ]

    payload = {
        "clips": C.CLIPS,
        "textures": textures_map,
        "vehicles": vehicles,
    }
    payload_json = json.dumps(payload, separators=(",", ":"))
    html = HTML_TEMPLATE.replace("__SHOWCASE_DATA__", payload_json)
    out_html.parent.mkdir(parents=True, exist_ok=True)
    out_html.write_text(html, encoding="utf-8")
    print(f"Wrote {out_html} ({out_html.stat().st_size:,} bytes)")


HTML_TEMPLATE = r'''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>BakersfieldQuake · New Flying Vehicles 3D Showcase</title>
<style>
:root {
  --bg: #070b13;
  --panel: #0f1626;
  --card: #131c31;
  --line: rgba(255,255,255,0.12);
  --cyan: #38bdf8;
  --mint: #34d399;
  --amber: #fbbf24;
  --rose: #fb7185;
  --text: #eef4fc;
  --muted: #94a3b8;
  color-scheme: dark;
}
* { box-sizing: border-box; }
html, body {
  margin: 0;
  height: 100%;
  background: var(--bg);
  color: var(--text);
  font: 13.5px/1.45 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
}
.mono { font-family: ui-monospace, "Cascadia Mono", Consolas, monospace; }
.app {
  display: grid;
  grid-template-rows: auto 1fr;
  min-height: 100vh;
}
header {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 12px 20px;
  background: rgba(11,17,30,0.95);
  border-bottom: 1px solid var(--line);
}
.brand h1 { margin: 0; font-size: 19px; font-weight: 800; letter-spacing: -0.01em; }
.brand p { margin: 2px 0 0; color: var(--muted); font-size: 12px; }
.veh-tabs { display: flex; flex-wrap: wrap; gap: 8px; }
.veh-tab {
  appearance: none;
  background: var(--card);
  color: var(--text);
  border: 1px solid var(--line);
  border-radius: 10px;
  padding: 8px 14px;
  font: 600 13px/1.2 inherit;
  cursor: pointer;
  transition: 0.15s border-color, 0.15s background, 0.15s transform;
}
.veh-tab:hover { border-color: rgba(56,189,248,0.55); transform: translateY(-1px); }
.veh-tab.active {
  background: linear-gradient(135deg, rgba(56,189,248,0.22), rgba(52,211,153,0.16));
  border-color: var(--cyan);
  box-shadow: 0 0 0 1px rgba(56,189,248,0.25) inset;
}
.main-grid {
  display: grid;
  grid-template-columns: minmax(0, 1fr) 410px;
  min-height: 0;
}
@media (max-width: 1080px) {
  .main-grid { grid-template-columns: 1fr; }
}
.stage-col {
  position: relative;
  min-height: 540px;
  background: radial-gradient(circle at 50% 35%, #162441 0%, #090e1a 72%);
  overflow: hidden;
}
canvas#gl {
  width: 100%;
  height: 100%;
  display: block;
  cursor: grab;
  touch-action: none;
}
canvas#gl.drag { cursor: grabbing; }
.hud-top {
  position: absolute;
  top: 14px; left: 16px; right: 16px;
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 10px;
  pointer-events: none;
}
.badge-box {
  background: rgba(9,14,26,0.78);
  border: 1px solid var(--line);
  border-radius: 10px;
  padding: 8px 12px;
  backdrop-filter: blur(6px);
  max-width: 560px;
}
.badge-box h2 { margin: 0; font-size: 16px; font-weight: 800; }
.badge-box .sub { color: var(--cyan); font-size: 12px; margin-top: 2px; }
.badge-box p { margin: 5px 0 0; color: var(--muted); font-size: 12px; }
.hud-btm {
  position: absolute;
  bottom: 14px; left: 16px; right: 16px;
  display: flex;
  flex-wrap: wrap;
  justify-content: space-between;
  align-items: center;
  gap: 8px;
  pointer-events: none;
}
.pill-bar {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  pointer-events: auto;
  background: rgba(9,14,26,0.82);
  border: 1px solid var(--line);
  border-radius: 10px;
  padding: 6px 8px;
}
.btn {
  appearance: none;
  background: rgba(255,255,255,0.06);
  color: var(--text);
  border: 1px solid var(--line);
  border-radius: 7px;
  padding: 5px 10px;
  font: 600 12px/1.2 inherit;
  cursor: pointer;
}
.btn:hover { background: rgba(56,189,248,0.16); border-color: rgba(56,189,248,0.5); }
.btn.active { background: rgba(56,189,248,0.25); border-color: var(--cyan); color: #fff; }
.btn.fx-fire { border-color: rgba(251,191,36,0.55); color: #fde68a; }
.btn.fx-hit { border-color: rgba(251,113,133,0.55); color: #fecdd3; }
.btn.fx-crash { border-color: rgba(239,68,68,0.65); background: rgba(239,68,68,0.16); color: #fca5a5; }
.side-col {
  background: var(--panel);
  border-left: 1px solid var(--line);
  padding: 14px 16px 24px;
  overflow-y: auto;
  display: flex;
  flex-direction: column;
  gap: 16px;
}
.sec-title {
  margin: 0 0 8px;
  font-size: 11.5px;
  font-weight: 800;
  text-transform: uppercase;
  letter-spacing: 0.08em;
  color: var(--mint);
  display: flex;
  justify-content: space-between;
  align-items: center;
}
.clip-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 6px;
}
.clip-btn {
  text-align: left;
  background: var(--card);
  border: 1px solid var(--line);
  border-radius: 8px;
  padding: 7px 9px;
  color: var(--text);
  cursor: pointer;
}
.clip-btn:hover { border-color: rgba(56,189,248,0.5); }
.clip-btn.active {
  border-color: var(--cyan);
  background: rgba(56,189,248,0.18);
}
.clip-btn .cname { font-weight: 700; font-size: 12px; display: block; }
.clip-btn .cmeta { color: var(--muted); font-size: 10.5px; }
.scrub-row {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-top: 8px;
  color: var(--muted);
  font-size: 11.5px;
}
.scrub-row input[type=range] { flex: 1; accent-color: var(--cyan); }
.sfx-list {
  display: flex;
  flex-direction: column;
  gap: 6px;
}
.sfx-btn {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 8px;
  background: var(--card);
  border: 1px solid var(--line);
  border-radius: 8px;
  padding: 7px 10px;
  color: var(--text);
  cursor: pointer;
  text-align: left;
}
.sfx-btn:hover { border-color: rgba(52,211,153,0.6); }
.sfx-btn.playing { border-color: var(--mint); background: rgba(52,211,153,0.14); }
.sfx-btn .sname { font-weight: 700; font-size: 12px; }
.sfx-btn .srole { color: var(--muted); font-size: 11px; }
.sfx-btn .sdur { color: var(--cyan); font-size: 11px; white-space: nowrap; }
.stats-card {
  background: var(--card);
  border: 1px solid var(--line);
  border-radius: 8px;
  padding: 9px 11px;
  font-size: 11.5px;
  color: var(--muted);
}
.stats-card b { color: var(--text); }
</style>
</head>
<body>
<div class="app">
  <header>
    <div class="brand">
      <h1>BakersfieldQuake · Flying Vehicles 3D Showcase</h1>
      <p>Drag to rotate 360° · Scroll to zoom · Test all 12 John Bird-matched animations, FX bursts, projectiles &amp; custom sounds</p>
    </div>
    <div class="veh-tabs" id="veh-tabs"></div>
  </header>

  <div class="main-grid">
    <div class="stage-col" id="stage-col">
      <canvas id="gl"></canvas>
      <div class="hud-top">
        <div class="badge-box">
          <h2 id="v-title">Loading...</h2>
          <div class="sub mono" id="v-sub"></div>
          <p id="v-desc"></p>
        </div>
        <div class="pill-bar">
          <button class="btn active" id="btn-mode-veh">Vehicle</button>
          <button class="btn" id="btn-mode-proj">Projectile</button>
          <button class="btn" id="btn-hurt">Hurt Skin</button>
          <button class="btn" id="btn-wire">Wireframe</button>
          <button class="btn active" id="btn-spin">360° Spin</button>
        </div>
      </div>

      <div class="hud-btm">
        <div class="pill-bar">
          <button class="btn" data-cam="hero">3/4 Hero</button>
          <button class="btn" data-cam="front">Front</button>
          <button class="btn" data-cam="left">Side L</button>
          <button class="btn" data-cam="right">Side R</button>
          <button class="btn" data-cam="back">Rear</button>
          <button class="btn" data-cam="top">Top</button>
        </div>
        <div class="pill-bar">
          <button class="btn fx-fire" id="fx-fire">💥 Fire Projectile</button>
          <button class="btn" id="fx-boost">⚡ Boost FX</button>
          <button class="btn" id="fx-flip">🌀 Crazy Flip</button>
          <button class="btn fx-hit" id="fx-hit">💢 Pain / Hit</button>
          <button class="btn fx-crash" id="fx-crash">🔥 Crash Tumble</button>
        </div>
      </div>
    </div>

    <aside class="side-col">
      <div>
        <div class="sec-title">
          <span>Animations (180 Frames · 12 Clips)</span>
          <button class="btn active" id="btn-play">⏸ Pause</button>
        </div>
        <div class="clip-grid" id="clip-grid"></div>
        <div class="scrub-row">
          <span class="mono" id="lbl-frame">f000</span>
          <input type="range" id="frame-scrub" min="0" max="15" value="0">
          <span class="mono" id="lbl-fps">14fps</span>
        </div>
      </div>

      <div>
        <div class="sec-title">
          <span>Custom Soundboard (22kHz Mono WAV)</span>
          <span class="mono" id="sfx-count"></span>
        </div>
        <div class="sfx-list" id="sfx-list"></div>
      </div>

      <div class="stats-card mono" id="mesh-stats"></div>
    </aside>
  </div>
</div>

<script id="showcase-data" type="application/json">__SHOWCASE_DATA__</script>
<script>
(() => {
  const DATA = JSON.parse(document.getElementById('showcase-data').textContent);
  const $ = id => document.getElementById(id);

  // Decompress gzip base64 typed arrays using DecompressionStream (supported in all modern browsers)
  async function gunzipB64(b64) {
    const bin = atob(b64);
    const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    const ds = new DecompressionStream('gzip');
    const stream = new Blob([bytes]).stream().pipeThrough(ds);
    const buf = await new Response(stream).arrayBuffer();
    return buf;
  }

  const canvas = $('gl');
  const gl = canvas.getContext('webgl2', { antialias: true, alpha: false });
  if (!gl) { alert('WebGL2 is required to view the 3D showcase.'); return; }

  function mkProg(vsSrc, fsSrc) {
    const sh = (type, src) => {
      const s = gl.createShader(type);
      gl.shaderSource(s, src);
      gl.compileShader(s);
      if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s));
      return s;
    };
    const p = gl.createProgram();
    gl.attachShader(p, sh(gl.VERTEX_SHADER, vsSrc));
    gl.attachShader(p, sh(gl.FRAGMENT_SHADER, fsSrc));
    gl.linkProgram(p);
    if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
    return p;
  }

  const progLit = mkProg(`#version 300 es
    precision highp float;
    layout(location=0) in vec3 aP0;
    layout(location=1) in vec3 aP1;
    layout(location=2) in vec3 aN0;
    layout(location=3) in vec3 aN1;
    layout(location=4) in vec2 aUV;
    uniform mat4 uMVP;
    uniform mat4 uModel;
    uniform float uFrac;
    out vec3 vN;
    out vec2 vUV;
    void main() {
      vec3 p = mix(aP0, aP1, uFrac) * (1.0 / 64.0);
      vec3 n = normalize(mix(aN0, aN1, uFrac));
      vN = mat3(uModel) * n;
      vUV = aUV;
      gl_Position = uMVP * vec4(p, 1.0);
    }`, `#version 300 es
    precision highp float;
    uniform sampler2D uTex;
    uniform float uAdditive;
    uniform float uWire;
    in vec3 vN;
    in vec2 vUV;
    out vec4 outCol;
    void main() {
      if (uWire > 0.5) { outCol = vec4(0.30, 0.85, 1.0, 0.85); return; }
      vec4 tex = texture(uTex, vUV);
      if (uAdditive > 0.5) {
        outCol = vec4(tex.rgb, 1.0);
        return;
      }
      vec3 n = normalize(vN);
      vec3 l1 = normalize(vec3(0.55, 0.35, 0.85));
      vec3 l2 = normalize(vec3(-0.65, -0.45, 0.35));
      float d = 0.42 + 0.52 * max(0.0, dot(n, l1)) + 0.20 * max(0.0, dot(n, l2));
      outCol = vec4(tex.rgb * d, 1.0);
    }`);

  const progPt = mkProg(`#version 300 es
    precision highp float;
    layout(location=0) in vec3 aPos;
    layout(location=1) in vec4 aCol;
    layout(location=2) in float aSz;
    uniform mat4 uVP;
    out vec4 vCol;
    void main() {
      vCol = aCol;
      gl_Position = uVP * vec4(aPos, 1.0);
      gl_PointSize = aSz;
    }`, `#version 300 es
    precision highp float;
    in vec4 vCol;
    out vec4 outCol;
    void main() {
      vec2 d = gl_PointCoord - 0.5;
      float r = dot(d, d);
      if (r > 0.25) discard;
      float a = vCol.a * (1.0 - r * 4.0);
      outCol = vec4(vCol.rgb, a);
    }`);

  // Upload all textures
  const glTex = {};
  for (const [k, uri] of Object.entries(DATA.textures)) {
    const tex = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, tex);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([150,150,170,255]));
    const img = new Image();
    img.onload = () => {
      gl.bindTexture(gl.TEXTURE_2D, tex);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, img);
      gl.generateMipmap(gl.TEXTURE_2D);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    };
    img.src = uri;
    glTex[k] = tex;
  }

  async function decodeModel(src) {
    const surfs = [];
    for (const s0 of src.surfaces) {
      const pRaw = new Int16Array(await gunzipB64(s0.pos));
      const nRaw = new Int8Array(await gunzipB64(s0.nrm));
      const uv = new Float32Array(await gunzipB64(s0.uv));
      const tris = new Uint16Array(await gunzipB64(s0.tris));
      const edges = new Uint16Array(await gunzipB64(s0.edges));
      const stride = s0.nv * 4;
      for (let i = stride; i < pRaw.length; i++) pRaw[i] += pRaw[i - stride];
      for (let i = stride; i < nRaw.length; i++) nRaw[i] += nRaw[i - stride];

      const vao = gl.createVertexArray();
      gl.bindVertexArray(vao);
      const bPos = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, bPos); gl.bufferData(gl.ARRAY_BUFFER, pRaw, gl.STATIC_DRAW);
      const bNrm = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, bNrm); gl.bufferData(gl.ARRAY_BUFFER, nRaw, gl.STATIC_DRAW);
      const bUv = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, bUv); gl.bufferData(gl.ARRAY_BUFFER, uv, gl.STATIC_DRAW);
      gl.enableVertexAttribArray(4); gl.vertexAttribPointer(4, 2, gl.FLOAT, false, 0, 0);
      const ibTris = gl.createBuffer(); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ibTris); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, tris, gl.STATIC_DRAW);
      const ibEdges = gl.createBuffer(); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, ibEdges); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, edges, gl.STATIC_DRAW);
      surfs.push({ name: s0.name, shader: s0.shader, nv: s0.nv, nt: s0.nt, ne: s0.ne, strideBytesP: s0.nv * 8, strideBytesN: s0.nv * 4, vao, bPos, bNrm, ibTris, ibEdges, lastF0: -1, lastF1: -1 });
    }
    return { nf: src.nf, nv: src.nv, nt: src.nt, surfaces: surfs };
  }

  // Matrix math
  function mat4Mul(a, b) {
    const o = new Float32Array(16);
    for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) {
      o[c*4+r] = a[r]*b[c*4] + a[4+r]*b[c*4+1] + a[8+r]*b[c*4+2] + a[12+r]*b[c*4+3];
    }
    return o;
  }
  function mat4Persp(fovDeg, asp, zn, zf) {
    const f = 1.0 / Math.tan(fovDeg * Math.PI / 360), nf = 1 / (zn - zf);
    return new Float32Array([f/asp,0,0,0, 0,f,0,0, 0,0,(zf+zn)*nf,-1, 0,0,2*zf*zn*nf,0]);
  }
  function mat4Look(eye, tgt, up) {
    const z = [eye[0]-tgt[0], eye[1]-tgt[1], eye[2]-tgt[2]];
    let l = Math.hypot(...z) || 1; z[0]/=l; z[1]/=l; z[2]/=l;
    const x = [up[1]*z[2]-up[2]*z[1], up[2]*z[0]-up[0]*z[2], up[0]*z[1]-up[1]*z[0]];
    l = Math.hypot(...x) || 1; x[0]/=l; x[1]/=l; x[2]/=l;
    const y = [z[1]*x[2]-z[2]*x[1], z[2]*x[0]-z[0]*x[2], z[0]*x[1]-z[1]*x[0]];
    return new Float32Array([
      x[0], y[0], z[0], 0,
      x[1], y[1], z[1], 0,
      x[2], y[2], z[2], 0,
      -(x[0]*eye[0]+x[1]*eye[1]+x[2]*eye[2]),
      -(y[0]*eye[0]+y[1]*eye[1]+y[2]*eye[2]),
      -(z[0]*eye[0]+z[1]*eye[1]+z[2]*eye[2]), 1
    ]);
  }
  function mat4Identity() { return new Float32Array([1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1]); }
  function mat4RotZ(rad) {
    const c = Math.cos(rad), s = Math.sin(rad);
    return new Float32Array([c,s,0,0, -s,c,0,0, 0,0,1,0, 0,0,0,1]);
  }

  // Particle & flying projectile FX system
  const ptVao = gl.createVertexArray();
  const ptBuf = gl.createBuffer();
  gl.bindVertexArray(ptVao);
  gl.bindBuffer(gl.ARRAY_BUFFER, ptBuf);
  gl.bufferData(gl.ARRAY_BUFFER, 4096 * 32, gl.DYNAMIC_DRAW);
  gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 32, 0);
  gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 4, gl.FLOAT, false, 32, 12);
  gl.enableVertexAttribArray(2); gl.vertexAttribPointer(2, 1, gl.FLOAT, false, 32, 28);

  // Ground reference grid
  const gridVerts = [];
  for (let i = -160; i <= 160; i += 20) {
    const a = (i === 0) ? 0.35 : 0.14;
    gridVerts.push(i, -160, 0, 0.35, 0.72, 1.0, a, 4, i, 160, 0, 0.35, 0.72, 1.0, a, 4);
  }
  const gridVao = gl.createVertexArray();
  const gridBuf = gl.createBuffer();
  gl.bindVertexArray(gridVao); gl.bindBuffer(gl.ARRAY_BUFFER, gridBuf);
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(gridVerts), gl.STATIC_DRAW);
  gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.FLOAT, false, 32, 0);

  // Audio player
  let curAudio = null;
  function playAudio(vIdx, sfxId) {
    const veh = DATA.vehicles[vIdx];
    const item = veh.sounds.find(s => s.id === sfxId) || veh.sounds[0];
    if (!item) return;
    if (curAudio) { curAudio.pause(); curAudio = null; }
    document.querySelectorAll('.sfx-btn.playing').forEach(el => el.classList.remove('playing'));
    const btn = document.querySelector(`.sfx-btn[data-sfx="${item.id}"]`);
    if (btn) btn.classList.add('playing');
    const a = new Audio(item.uri);
    curAudio = a;
    a.onended = () => { if (btn) btn.classList.remove('playing'); };
    a.play().catch(() => {});
  }

  // State
  const st = {
    vIdx: 0,
    clipIdx: 0,
    playing: true,
    projMode: false,
    hurt: false,
    wire: false,
    spin: true,
    clock: 0,
    manualK: 0,
    az: 0.58,
    el: 0.24,
    dist: 128,
    tgtZ: 34,
    particles: [],
    shots: [],
    decoded: [],
  };

  function spawnParticles(org, count, col, spd, life, sz) {
    for (let i = 0; i < count; i++) {
      const th = Math.random() * 6.283, ph = (Math.random() - 0.35) * 2.4;
      const v = spd * (0.4 + 0.8 * Math.random());
      st.particles.push({
        x: org[0] + (Math.random()-0.5)*14,
        y: org[1] + (Math.random()-0.5)*14,
        z: org[2] + (Math.random()-0.5)*10,
        vx: Math.cos(th) * Math.cos(ph) * v,
        vy: Math.sin(th) * Math.cos(ph) * v,
        vz: Math.sin(ph) * v + 40,
        col, age: 0, life: life * (0.7 + 0.6 * Math.random()), sz
      });
    }
  }

  function selectClipById(id) {
    const idx = DATA.clips.findIndex(c => c.id === id);
    if (idx >= 0) {
      st.clipIdx = idx;
      st.clock = 0;
      st.manualK = 0;
      updateClipUI();
    }
  }

  function updateClipUI() {
    const c = DATA.clips[st.clipIdx];
    document.querySelectorAll('.clip-btn').forEach((b, i) => b.classList.toggle('active', i === st.clipIdx));
    $('frame-scrub').max = c.count - 1;
    $('lbl-fps').textContent = `${c.fps}fps`;
  }

  function selectVehicle(idx) {
    st.vIdx = idx;
    st.projMode = false;
    st.hurt = false;
    st.particles = [];
    st.shots = [];
    $('btn-mode-veh').classList.add('active');
    $('btn-mode-proj').classList.remove('active');
    $('btn-hurt').classList.remove('active');
    const vehDist = idx === 1 ? 210 : 128;
    const vehTgtZ = idx === 1 ? 50 : 34;
    st.dist = vehDist;
    st.tgtZ = vehTgtZ;

    const v = DATA.vehicles[idx];
    document.querySelectorAll('.veh-tab').forEach((b, i) => b.classList.toggle('active', i === idx));
    $('v-title').textContent = v.title;
    $('v-sub').textContent = `${v.subtitle} · ${v.impulse}`;
    $('v-desc').textContent = v.desc;

    // Build soundboard
    $('sfx-count').textContent = `${v.sounds.length} clips`;
    const list = $('sfx-list');
    list.innerHTML = '';
    v.sounds.forEach(s => {
      const btn = document.createElement('button');
      btn.className = 'sfx-btn';
      btn.dataset.sfx = s.id;
      btn.innerHTML = `<div><div class="sname">▶ ${s.label}</div><div class="srole">${s.role}</div></div><div class="sdur mono">${s.dur.toFixed(2)}s</div>`;
      btn.onclick = () => playAudio(st.vIdx, s.id);
      list.appendChild(btn);
    });

    const vm = v.model;
    const pm = v.projModel;
    $('mesh-stats').innerHTML =
      `<b>Vehicle MD3:</b> ${vm.nf} frames · ${vm.surfaces.length} surfs · ${vm.nv.toLocaleString()} verts / ${vm.nt.toLocaleString()} tris<br>` +
      `<b>Projectile (${v.projName}):</b> ${pm.nv} verts / ${pm.nt} tris<br>` +
      `<b>Controls in-game:</b> ${v.impulse} summon · WASD+Mouse fly · SPACE climb · SHIFT boost · CLICK fire · R flip · V horn/voice · K cam · H exit`;
  }

  // Build static tabs & clip buttons
  DATA.vehicles.forEach((v, i) => {
    const b = document.createElement('button');
    b.className = 'veh-tab' + (i === 0 ? ' active' : '');
    b.textContent = v.title;
    b.onclick = () => selectVehicle(i);
    $('veh-tabs').appendChild(b);
  });

  DATA.clips.forEach((c, i) => {
    const b = document.createElement('button');
    b.className = 'clip-btn' + (i === 0 ? ' active' : '');
    b.innerHTML = `<span class="cname">${c.label}</span><span class="cmeta mono">f${c.start}..${c.start+c.count-1} · ${c.fps}fps</span>`;
    b.onclick = () => {
      if (st.projMode) { st.projMode = false; $('btn-mode-veh').classList.add('active'); $('btn-mode-proj').classList.remove('active'); st.dist = st.vIdx === 1 ? 210 : 128; st.tgtZ = st.vIdx === 1 ? 50 : 34; }
      selectClipById(c.id);
    };
    $('clip-grid').appendChild(b);
  });

  // Toolbar events
  $('btn-play').onclick = () => {
    st.playing = !st.playing;
    $('btn-play').classList.toggle('active', st.playing);
    $('btn-play').textContent = st.playing ? '⏸ Pause' : '▶ Play';
  };
  $('btn-mode-veh').onclick = () => {
    st.projMode = false;
    $('btn-mode-veh').classList.add('active'); $('btn-mode-proj').classList.remove('active');
    st.dist = st.vIdx === 1 ? 210 : 128; st.tgtZ = st.vIdx === 1 ? 50 : 34;
  };
  $('btn-mode-proj').onclick = () => {
    st.projMode = true;
    $('btn-mode-proj').classList.add('active'); $('btn-mode-veh').classList.remove('active');
    st.dist = 36; st.tgtZ = 0;
  };
  $('btn-hurt').onclick = () => { st.hurt = !st.hurt; $('btn-hurt').classList.toggle('active', st.hurt); };
  $('btn-wire').onclick = () => { st.wire = !st.wire; $('btn-wire').classList.toggle('active', st.wire); };
  $('btn-spin').onclick = () => { st.spin = !st.spin; $('btn-spin').classList.toggle('active', st.spin); };
  $('frame-scrub').oninput = e => {
    st.playing = false;
    $('btn-play').classList.remove('active'); $('btn-play').textContent = '▶ Play';
    st.manualK = parseInt(e.target.value, 10) || 0;
  };

  document.querySelectorAll('[data-cam]').forEach(b => {
    b.onclick = () => {
      st.spin = false; $('btn-spin').classList.remove('active');
      const m = b.dataset.cam;
      if (m === 'hero')  { st.az = 0.58; st.el = 0.24; }
      if (m === 'front') { st.az = 0.0;  st.el = 0.08; }
      if (m === 'left')  { st.az = 1.57; st.el = 0.08; }
      if (m === 'right') { st.az = -1.57; st.el = 0.08; }
      if (m === 'back')  { st.az = 3.14; st.el = 0.10; }
      if (m === 'top')   { st.az = 0.0;  st.el = 1.38; }
    };
  });

  // FX Preview Buttons
  $('fx-fire').onclick = () => {
    const v = DATA.vehicles[st.vIdx];
    selectClipById('combat_whip');
    spawnParticles([28, 0, 30], 45, v.fxTheme.fireColor, 140, 0.85, 11);
    st.shots.push({ x: 26, y: 0, z: 30, vx: 185, age: 0, life: 1.4 });
    playAudio(st.vIdx, 'fire');
    setTimeout(() => {
      spawnParticles([180, 0, 30], 70, v.fxTheme.smokeColor, 175, 1.0, 14);
      playAudio(st.vIdx, 'proj_hit');
    }, 650);
  };
  $('fx-boost').onclick = () => {
    const v = DATA.vehicles[st.vIdx];
    selectClipById('fast_fly');
    spawnParticles([-18, 0, 28], 65, v.fxTheme.fireColor, 180, 0.9, 12);
    playAudio(st.vIdx, 'boost');
  };
  $('fx-flip').onclick = () => {
    const v = DATA.vehicles[st.vIdx];
    selectClipById('crazy_flip');
    spawnParticles([0, 0, 32], 50, v.fxTheme.smokeColor, 120, 0.9, 10);
    playAudio(st.vIdx, 'flip');
  };
  $('fx-hit').onclick = () => {
    const v = DATA.vehicles[st.vIdx];
    selectClipById('hit_flail');
    st.hurt = true; $('btn-hurt').classList.add('active');
    spawnParticles([0, 0, 34], 85, [1.0, 0.35, 0.22], 190, 1.0, 13);
    playAudio(st.vIdx, 'hit');
    setTimeout(() => { st.hurt = false; $('btn-hurt').classList.remove('active'); }, 900);
  };
  $('fx-crash').onclick = () => {
    selectClipById('crash_spin');
    st.hurt = true; $('btn-hurt').classList.add('active');
    spawnParticles([0, 0, 30], 110, [1.0, 0.48, 0.14], 230, 1.3, 16);
    spawnParticles([0, 0, 36], 65, [0.35, 0.35, 0.38], 130, 1.5, 22);
    playAudio(st.vIdx, 'crash');
  };

  // 360 Orbit mouse/touch controls
  let drag = false, lx = 0, ly = 0;
  canvas.addEventListener('pointerdown', e => {
    drag = true; lx = e.clientX; ly = e.clientY;
    canvas.classList.add('drag'); canvas.setPointerCapture(e.pointerId);
  });
  canvas.addEventListener('pointermove', e => {
    if (!drag) return;
    const dx = e.clientX - lx, dy = e.clientY - ly;
    lx = e.clientX; ly = e.clientY;
    st.az -= dx * 0.009;
    st.el = Math.max(-0.55, Math.min(1.42, st.el + dy * 0.008));
  });
  const endDrag = () => { drag = false; canvas.classList.remove('drag'); };
  canvas.addEventListener('pointerup', endDrag);
  canvas.addEventListener('pointercancel', endDrag);
  canvas.addEventListener('wheel', e => {
    e.preventDefault();
    st.dist = Math.max(18, Math.min(440, st.dist * Math.exp(e.deltaY * 0.0011)));
  }, { passive: false });

  function drawMd3(md3, f0, f1, frac, mvp, mMat, skinMap, addSurfs) {
    gl.useProgram(progLit);
    const uMVP = gl.getUniformLocation(progLit, 'uMVP');
    const uMod = gl.getUniformLocation(progLit, 'uModel');
    const uFrac = gl.getUniformLocation(progLit, 'uFrac');
    const uAdd = gl.getUniformLocation(progLit, 'uAdditive');
    const uWire = gl.getUniformLocation(progLit, 'uWire');
    const uTex = gl.getUniformLocation(progLit, 'uTex');
    gl.uniformMatrix4fv(uMVP, false, mvp);
    gl.uniformMatrix4fv(uMod, false, mMat);
    gl.uniform1f(uFrac, frac);

    for (const passAdd of [false, true]) {
      for (const s of md3.surfaces) {
        const isAdd = addSurfs.includes(s.name);
        if (isAdd !== passAdd) continue;

        gl.bindVertexArray(s.vao);
        if (s.lastF0 !== f0) {
          gl.bindBuffer(gl.ARRAY_BUFFER, s.bPos);
          gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 3, gl.SHORT, false, 8, f0 * s.strideBytesP);
          gl.bindBuffer(gl.ARRAY_BUFFER, s.bNrm);
          gl.enableVertexAttribArray(2); gl.vertexAttribPointer(2, 3, gl.BYTE, true, 4, f0 * s.strideBytesN);
          s.lastF0 = f0;
        }
        if (s.lastF1 !== f1) {
          gl.bindBuffer(gl.ARRAY_BUFFER, s.bPos);
          gl.enableVertexAttribArray(1); gl.vertexAttribPointer(1, 3, gl.SHORT, false, 8, f1 * s.strideBytesP);
          gl.bindBuffer(gl.ARRAY_BUFFER, s.bNrm);
          gl.enableVertexAttribArray(3); gl.vertexAttribPointer(3, 3, gl.BYTE, true, 4, f1 * s.strideBytesN);
          s.lastF1 = f1;
        }

        const texKey = skinMap[s.name] || s.shader;
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, glTex[texKey] || glTex[s.shader]);
        gl.uniform1i(uTex, 0);

        if (isAdd) {
          gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE); gl.depthMask(false);
          gl.uniform1f(uAdd, 1.0);
        } else {
          gl.disable(gl.BLEND); gl.depthMask(true);
          gl.uniform1f(uAdd, 0.0);
        }

        if (st.wire) {
          gl.uniform1f(uWire, 1.0);
          gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, s.ibEdges);
          gl.drawElements(gl.LINES, s.ne * 2, gl.UNSIGNED_SHORT, 0);
        } else {
          gl.uniform1f(uWire, 0.0);
          gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, s.ibTris);
          gl.drawElements(gl.TRIANGLES, s.nt * 3, gl.UNSIGNED_SHORT, 0);
        }
      }
    }
    gl.disable(gl.BLEND);
    gl.depthMask(true);
  }

  async function init() {
    for (const v of DATA.vehicles) {
      st.decoded.push({
        veh: await decodeModel(v.model),
        proj: await decodeModel(v.projModel),
      });
    }
    selectVehicle(0);
    updateClipUI();

    let prevT = performance.now() * 0.001;
    let spinRad = 0;

    function tick() {
      const now = performance.now() * 0.001;
      const dt = Math.min(0.05, Math.max(0.001, now - prevT));
      prevT = now;

      const dpr = Math.min(2, window.devicePixelRatio || 1);
      const cw = Math.floor(canvas.clientWidth * dpr);
      const ch = Math.floor(canvas.clientHeight * dpr);
      if (canvas.width !== cw || canvas.height !== ch) { canvas.width = cw; canvas.height = ch; }
      gl.viewport(0, 0, cw, ch);
      gl.clearColor(0.04, 0.06, 0.11, 1.0);
      gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
      gl.enable(gl.DEPTH_TEST);

      const clip = DATA.clips[st.clipIdx];
      if (st.playing && !st.projMode) {
        st.clock += dt * clip.fps;
      }
      const kFloat = st.playing ? (st.clock % clip.count) : st.manualK;
      const k0 = Math.floor(kFloat) % clip.count;
      const k1 = (k0 + 1) % clip.count;
      const frac = st.playing ? (kFloat - Math.floor(kFloat)) : 0.0;
      const f0 = clip.start + k0;
      const f1 = clip.start + k1;

      if (!st.projMode) {
        $('frame-scrub').value = String(k0);
        $('lbl-frame').textContent = `f${String(f0).padStart(3, '0')}`;
      } else {
        $('lbl-frame').textContent = 'proj';
      }

      if (st.spin && !drag) spinRad += dt * 0.55;
      const eyeX = st.dist * Math.cos(st.el) * Math.cos(st.az);
      const eyeY = st.dist * Math.cos(st.el) * Math.sin(st.az);
      const eyeZ = st.tgtZ + st.dist * Math.sin(st.el);
      const P = mat4Persp(44, cw / Math.max(1, ch), 2.0, 2000.0);
      const V = mat4Look([eyeX, eyeY, eyeZ], [0, 0, st.tgtZ], [0, 0, 1]);
      const VP = mat4Mul(P, V);

      const vData = DATA.vehicles[st.vIdx];
      const dec = st.decoded[st.vIdx];
      const mMat = st.spin ? mat4RotZ(spinRad) : mat4Identity();
      const mvp = mat4Mul(VP, mMat);

      if (st.projMode) {
        drawMd3(dec.proj, 0, 0, 0, mvp, mMat, vData.projSkin, vData.fxTheme.additiveSurfs);
      } else {
        const skin = st.hurt ? vData.skin1 : vData.skin0;
        drawMd3(dec.veh, f0, f1, frac, mvp, mMat, skin, vData.fxTheme.additiveSurfs);
      }

      // Update & draw flying projectile shots
      for (let i = st.shots.length - 1; i >= 0; i--) {
        const s = st.shots[i];
        s.age += dt;
        s.x += s.vx * dt;
        if (s.age >= s.life) { st.shots.splice(i, 1); continue; }
        const sm = new Float32Array([
          Math.cos(s.age*12), Math.sin(s.age*12), 0, 0,
          -Math.sin(s.age*12), Math.cos(s.age*12), 0, 0,
          0, 0, 1, 0,
          s.x, s.y, s.z, 1
        ]);
        const sWorld = mat4Mul(mMat, sm);
        drawMd3(dec.proj, 0, 0, 0, mat4Mul(VP, sWorld), sWorld, vData.projSkin, vData.fxTheme.additiveSurfs);
      }

      // Update & draw particles
      if (st.particles.length > 0) {
        const pVerts = [];
        for (let i = st.particles.length - 1; i >= 0; i--) {
          const p = st.particles[i];
          p.age += dt;
          if (p.age >= p.life) { st.particles.splice(i, 1); continue; }
          p.vz -= 120 * dt;
          p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
          const a = 1.0 - p.age / p.life;
          pVerts.push(p.x, p.y, p.z, p.col[0], p.col[1], p.col[2], a, p.sz);
        }
        if (pVerts.length > 0) {
          gl.useProgram(progPt);
          gl.uniformMatrix4fv(gl.getUniformLocation(progPt, 'uVP'), false, VP);
          gl.enable(gl.BLEND); gl.blendFunc(gl.SRC_ALPHA, gl.ONE); gl.depthMask(false);
          gl.bindVertexArray(ptVao);
          gl.bindBuffer(gl.ARRAY_BUFFER, ptBuf);
          gl.bufferSubData(gl.ARRAY_BUFFER, 0, new Float32Array(pVerts));
          gl.drawArrays(gl.POINTS, 0, pVerts.length / 8);
          gl.disable(gl.BLEND); gl.depthMask(true);
        }
      }

      requestAnimationFrame(tick);
    }
    requestAnimationFrame(tick);
  }
  init();
})();
</script>
</body>
</html>
'''


if __name__ == "__main__":
    build_showcase(REPO_ROOT / "zz_flyvehicles.pk3", REPO_ROOT / "docs" / "flying_vehicles_showcase.html")
