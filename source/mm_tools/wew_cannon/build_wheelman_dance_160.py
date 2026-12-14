"""Build a crisp 160x160 progs/wheelman_dance.spr32 (exact 2x scale of 80x80, preserving
all 496 frame indices and grounded/centered origin ratios) plus an interactive HTML
side-by-side comparison inspector in docs/wheelman_dance_160_compare.html.

    python -I source/mm_tools/wew_cannon/build_wheelman_dance_160.py

Writes preview sprite to:
  source/mm_tools/out/wheelman_dance_160/wheelman_dance.spr32
Writes HTML inspector to:
  docs/wheelman_dance_160_compare.html
"""
from __future__ import annotations

import base64
import io
import json
import math
import os
import struct
import sys
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageFilter, ImageOps

HERE = Path(__file__).resolve().parent
MM_TOOLS = HERE.parent
MOD_DIR = MM_TOOLS.parent.parent
COMBAT_ROOT = MOD_DIR.parent
DEV_DIR = COMBAT_ROOT / "_bakersfield_dev"

for p in (str(MM_TOOLS), str(MM_TOOLS / "wheelman_actions")):
    if p not in sys.path:
        sys.path.insert(0, p)

import build_hd_npc_sprites as hd
import build_npc_death_anims as death
import build_wheelman_dance as dance_oh
import wheelman_actions_core as core

BASE_PK3 = MOD_DIR / "bakersfield.pk3"
ACTIONS_SPR = DEV_DIR / "progs" / "wheelman_actions.spr32"
OUT_SPR = MM_TOOLS / "out" / "wheelman_dance_160" / "wheelman_dance.spr32"
OUT_HTML = MOD_DIR / "docs" / "wheelman_dance_160_compare.html"

TARGET_N = 160
SCALE_K = 2  # 160 / 80 = 2.0 (360 * 4/9 = 160; base_ox=-80, base_oy=148)
BASE_OX = -40 * SCALE_K  # -80
BASE_OY = 74 * SCALE_K   # 148
WORKERS = min(8, os.cpu_count() or 4)

# Exact mapping from build_hd_npc_sprites.build_wheelman_dance (496 frames total)
BANK_SPECS = [
    (0, 10),
    (448, 10),
    (352, 12),
    (80, 10),
    (528, 12),
    (160, 12),
    (256, 12),
    (720, 14),
]

ANIM_META = [
    {"id": 0, "name": "0 · Run Stuck Bar",      "start": 0,   "fpd": 5, "kind": "ground", "note": "wc_anim 0 + crowd_npcs"},
    {"id": 1, "name": "1 · Run Overhead Bar",   "start": 40,  "fpd": 5, "kind": "ground", "note": "wc_anim 1"},
    {"id": 2, "name": "2 · Crazy Disco Dance",  "start": 80,  "fpd": 6, "kind": "ground", "note": "wc_anim 2"},
    {"id": 3, "name": "3 · Hands Up & Kick",    "start": 128, "fpd": 5, "kind": "ground", "note": "wc_anim 3"},
    {"id": 4, "name": "4 · Spin Bar Cyclone",   "start": 168, "fpd": 6, "kind": "ground", "note": "wc_anim 4"},
    {"id": 5, "name": "5 · Weightlift Clean",   "start": 216, "fpd": 6, "kind": "ground", "note": "wc_anim 5 + mm_tank"},
    {"id": 6, "name": "6 · Throw Rig Windup",   "start": 264, "fpd": 6, "kind": "ground", "note": "wc_anim 6"},
    {"id": 7, "name": "7 · Turn Into Robot",    "start": 312, "fpd": 7, "kind": "ground", "note": "wc_anim 7 (step 4..6 loop)"},
    {"id": 8, "name": "Death Plank Fall",       "start": 368, "fpd": 4, "kind": "ground", "note": "crowd_npcs death frames"},
    {"id": 9, "name": "Overhead 45° Dance",     "start": 400, "fpd": 6, "kind": "center", "note": "wc_dancer dz > 0.58*hd"},
    {"id": 10,"name": "Overhead 90° Dance",     "start": 448, "fpd": 6, "kind": "center", "note": "wc_dancer dz > 1.73*hd"},
]


def parse_spr32_bytes(data: bytes):
    """Parse an IDSP v32 buffer into (header_tuple, list[(ox, oy, w, h, raw_bytes)])."""
    if data[:4] != b"IDSP":
        raise RuntimeError("Not an IDSP sprite")
    ver, stype, rad, mw, mh, nf, bl, synctype = struct.unpack("<iifiiifi", data[4:36])
    if ver != 32:
        raise RuntimeError(f"Expected IDSP v32, got v{ver}")
    frames = []
    off = 36
    for _ in range(nf):
        ft, ox, oy, w, h = struct.unpack_from("<iiiii", data, off)
        off += 20
        nbytes = w * h * 4
        raw = data[off:off + nbytes]
        off += nbytes
        frames.append((ox, oy, w, h, raw))
    return (ver, stype, rad, mw, mh, bl, synctype), frames


def resize_and_crisp(arr360: np.ndarray, size: int = TARGET_N) -> np.ndarray:
    """Premultiplied area downscale 360->160 with interior-masked crisp micro-detail sharpening."""
    scaled = hd.resize_rgba_premul(arr360, size, size)
    # Interior mask avoids boosting overshoot along 1px alpha silhouette boundaries.
    alpha = scaled[..., 3]
    interior = (alpha >= 235).astype(np.float32)
    rgb_im = Image.fromarray(scaled[..., :3], "RGB").filter(
        ImageFilter.UnsharpMask(radius=0.80, percent=38, threshold=2)
    )
    sharp_rgb = np.asarray(rgb_im, dtype=np.float32)
    orig_rgb = scaled[..., :3].astype(np.float32)
    w = interior[..., None]
    out_rgb = np.clip(np.round(orig_rgb * (1.0 - w) + sharp_rgb * w), 0, 255).astype(np.uint8)
    # Also ensure crisp semi-alpha edge doesn't drop to noisy sub-pixel haze
    out_a = np.where(alpha < 10, 0, alpha).astype(np.uint8)
    return np.dstack([out_rgb, out_a])


def pack_spr32_bytes(packed_frames: list[tuple[int, int, int, int, bytes]], sprite_type: int = 2) -> bytes:
    max_cw = max(f[2] for f in packed_frames)
    max_ch = max(f[3] for f in packed_frames)
    rad = 0.5 * math.hypot(max_cw, max_ch)
    buf = bytearray(b"IDSP")
    buf += struct.pack("<iifiiifi", 32, sprite_type, rad, max_cw, max_ch, len(packed_frames), 0.0, 0)
    for ox, oy, cw, ch, raw in packed_frames:
        buf += struct.pack("<iiiii", 0, ox, oy, cw, ch)
        buf += raw
    return bytes(buf)


def build_160_frames() -> tuple[list[tuple[int, int, int, int, bytes]], dict]:
    if not ACTIONS_SPR.is_file():
        raise FileNotFoundError(f"Missing master 360x360 sprite: {ACTIONS_SPR}")

    print(f"[1/3] Reading master 360x360 frames from {ACTIONS_SPR} ...")
    _, wa_frames = parse_spr32_bytes(ACTIONS_SPR.read_bytes())
    assert len(wa_frames) == 832, f"Expected 832 frames in {ACTIONS_SPR}, got {len(wa_frames)}"

    ordered_raw: list[np.ndarray] = []
    for src_base, src_stride in BANK_SPECS:
        for d in range(8):
            for k in range(0, src_stride, 2):
                ox, oy, w, h, raw = wa_frames[src_base + d * src_stride + k]
                assert w == 360 and h == 360, f"Unexpected master frame size {(w, h)}"
                ordered_raw.append(np.frombuffer(raw, dtype=np.uint8).reshape(h, w, 4).copy())
    assert len(ordered_raw) == 368

    print(f"[2/3] Scaling 368 base action frames 360x360 -> {TARGET_N}x{TARGET_N} + generating death/overhead...")
    with ThreadPoolExecutor(max_workers=WORKERS) as ex:
        scaled_base = list(ex.map(lambda fr: resize_and_crisp(fr, TARGET_N), ordered_raw))
    with ThreadPoolExecutor(max_workers=WORKERS) as ex:
        packed_base = list(ex.map(lambda fr: hd.tight_crop_and_bleed(fr, BASE_OX, BASE_OY), scaled_base))

    # Death frames 368..399 (8 dirs x 4 steps from run_stuck pose d*5, matching build_npc_death_anims.py)
    def _build_death_task(ds: tuple[int, int]):
        d_idx, s_idx = ds
        ox, oy, cw, ch, raw = packed_base[d_idx * 5]
        src_rgba = np.frombuffer(raw, dtype=np.uint8).reshape(ch, cw, 4).copy()
        return death.synthesize_fall_step(src_rgba, ox, oy, d_idx, s_idx, "wheelman_plank")

    death_tasks = [(d_idx, s_idx) for d_idx in range(8) for s_idx in range(4)]
    with ThreadPoolExecutor(max_workers=WORKERS) as ex:
        packed_death = list(ex.map(_build_death_task, death_tasks))

    # Overhead dance frames 400..447 (above45) & 448..495 (above90) directly from 896x1200 studio plates
    skin_samples, _ = core.load_authentic_skin_ref()
    act_ref = MM_TOOLS / "wheelman_actions" / "ref"
    clean45 = dance_oh.clean_dance_overhead_plate(str(act_ref / "dance_above_45.jpg"), 0.625, skin_samples)
    clean90 = dance_oh.clean_dance_overhead_plate(str(act_ref / "dance_above_90.jpg"), 0.605, skin_samples)
    norm45 = dance_oh.center_on_square_canvas(clean45, 360, max_span=292.0)
    norm90 = dance_oh.center_on_square_canvas(clean90, 360, max_span=268.0)
    anim45_6 = dance_oh.animate_overhead_dance_6(norm45, is_above90=False)
    anim90_6 = dance_oh.animate_overhead_dance_6(norm90, is_above90=True)

    above90_8dir = [
        [fr.rotate(-d * 45.0, resample=Image.BICUBIC, expand=False) for fr in anim90_6]
        for d in range(8)
    ]
    above45_8dir = [None] * 8
    above45_8dir[0] = anim45_6
    above45_8dir[1] = [fr.rotate(-38.0, resample=Image.BICUBIC, expand=False) for fr in anim45_6]
    above45_8dir[7] = [ImageOps.mirror(fr) for fr in above45_8dir[1]]
    for d in (2, 3, 4, 5, 6):
        above45_8dir[d] = above90_8dir[d]

    def _pack_overhead(grid8):
        out = []
        for d in range(8):
            for k in range(6):
                toned = np.asarray(core.tone_for_darkplaces(grid8[d][k]), dtype=np.uint8)
                arr160 = resize_and_crisp(toned, TARGET_N)
                _, _, cw, ch, raw = hd.tight_crop_and_bleed(arr160, -(TARGET_N // 2), TARGET_N // 2)
                out.append((-(cw // 2), ch // 2, cw, ch, raw))
        return out

    packed_a45 = _pack_overhead(above45_8dir)
    packed_a90 = _pack_overhead(above90_8dir)

    packed_all = packed_base + packed_death + packed_a45 + packed_a90
    assert len(packed_all) == 496

    # Stats for display
    max_cw = max(f[2] for f in packed_all)
    max_ch = max(f[3] for f in packed_all)
    return packed_all, {"max_w": max_cw, "max_h": max_ch}


def encode_frame_png_b64(frame_tuple: tuple[int, int, int, int, bytes]) -> dict:
    """Encodes a sprite frame into base64 RGBA PNG (preserving raw alpha for crisp preview & bleed masking)."""
    ox, oy, cw, ch, raw = frame_tuple
    arr = np.frombuffer(raw, dtype=np.uint8).reshape(ch, cw, 4).copy()
    # Note: tight_crop_and_bleed bleeds RGB into alpha==0 pixels for GPU bilinear filtering;
    # keep alpha intact, and PNG compresses flat alpha==0 RGB regions cleanly too.
    buf = io.BytesIO()
    Image.fromarray(arr, "RGBA").save(buf, format="PNG", optimize=False, compress_level=6)
    return {
        "ox": int(ox),
        "oy": int(oy),
        "w": int(cw),
        "h": int(ch),
        "b64": base64.b64encode(buf.getvalue()).decode("ascii"),
    }


def build_html(old_frames: list, new_frames: list, spr_bytes_len: int, old_len: int, stats: dict) -> str:
    print(f"[3/3] Encoding {len(old_frames)}x2 frames to PNG for HTML inspector ...")
    with ThreadPoolExecutor(max_workers=WORKERS) as ex:
        old_enc = list(ex.map(encode_frame_png_b64, old_frames))
    with ThreadPoolExecutor(max_workers=WORKERS) as ex:
        new_enc = list(ex.map(encode_frame_png_b64, new_frames))

    old_max_w = max(f["w"] for f in old_enc)
    old_max_h = max(f["h"] for f in old_enc)
    payload = {
        "old": {"label": "Current (80x80)", "sizeBytes": old_len, "maxW": old_max_w, "maxH": old_max_h, "frames": old_enc},
        "new": {"label": "Crisp 160x160", "sizeBytes": spr_bytes_len, "maxW": stats["max_w"], "maxH": stats["max_h"], "frames": new_enc},
        "anims": ANIM_META,
    }
    data_json = json.dumps(payload, separators=(",", ":"))

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>Wheelman Dance Sprite Upgrade: 80×80 vs Crisp 160×160</title>
<style>
  :root {{
    --bg: #0f1218;
    --panel: #171c26;
    --panel2: #1e2533;
    --border: #2c364b;
    --text: #e6ecf5;
    --muted: #8f9bb3;
    --accent: #ff8c2a;
    --good: #34d399;
    --old: #60a5fa;
  }}
  * {{ box-sizing: border-box; }}
  body {{
    margin: 0;
    font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif;
    background: var(--bg);
    color: var(--text);
    line-height: 1.4;
  }}
  header {{
    padding: 18px 24px;
    border-bottom: 1px solid var(--border);
    background: linear-gradient(180deg, #161b26 0%, #10141c 100%);
    display: flex;
    flex-wrap: wrap;
    justify-content: space-between;
    align-items: center;
    gap: 14px;
  }}
  header h1 {{
    margin: 0;
    font-size: 20px;
    letter-spacing: 0.3px;
  }}
  header .sub {{
    color: var(--muted);
    font-size: 13px;
    margin-top: 4px;
  }}
  .pills {{ display: flex; flex-wrap: wrap; gap: 8px; }}
  .pill {{
    background: var(--panel2);
    border: 1px solid var(--border);
    padding: 6px 10px;
    border-radius: 8px;
    font-size: 12px;
    color: var(--muted);
  }}
  .pill b {{ color: var(--text); }}
  .pill.good b {{ color: var(--good); }}
  .pill.old b {{ color: var(--old); }}

  .wrap {{
    max-width: 1440px;
    margin: 0 auto;
    padding: 18px 22px 42px;
    display: grid;
    grid-template-columns: 300px 1fr;
    gap: 18px;
  }}
  @media (max-width: 980px) {{
    .wrap {{ grid-template-columns: 1fr; }}
  }}
  .sidebar {{
    background: var(--panel);
    border: 1px solid var(--border);
    border-radius: 12px;
    padding: 14px;
    height: fit-content;
  }}
  .sidebar h2 {{
    margin: 0 0 10px;
    font-size: 13px;
    text-transform: uppercase;
    letter-spacing: 0.08em;
    color: var(--muted);
  }}
  .anim-list {{
    display: flex;
    flex-direction: column;
    gap: 6px;
  }}
  .anim-btn {{
    width: 100%;
    text-align: left;
    background: var(--panel2);
    border: 1px solid var(--border);
    color: var(--text);
    border-radius: 8px;
    padding: 8px 10px;
    cursor: pointer;
    font-size: 13px;
    display: flex;
    justify-content: space-between;
    align-items: center;
    gap: 8px;
  }}
  .anim-btn:hover {{ border-color: #465574; }}
  .anim-btn.active {{
    border-color: var(--accent);
    background: #28211a;
  }}
  .anim-btn small {{ color: var(--muted); font-size: 11px; }}

  .main {{ display: flex; flex-direction: column; gap: 16px; }}
  .toolbar {{
    background: var(--panel);
    border: 1px solid var(--border);
    border-radius: 12px;
    padding: 12px 14px;
    display: flex;
    flex-wrap: wrap;
    gap: 10px 14px;
    align-items: center;
  }}
  .ctrl {{
    display: flex;
    align-items: center;
    gap: 6px;
    font-size: 12px;
    color: var(--muted);
  }}
  button.btn, select {{
    background: var(--panel2);
    border: 1px solid var(--border);
    color: var(--text);
    border-radius: 7px;
    padding: 6px 10px;
    font-size: 12px;
    cursor: pointer;
  }}
  button.btn.on {{
    border-color: var(--accent);
    background: #2e241b;
    color: #ffd3a8;
  }}
  .stage-grid {{
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 14px;
  }}
  @media (max-width: 820px) {{
    .stage-grid {{ grid-template-columns: 1fr; }}
  }}
  .card {{
    background: var(--panel);
    border: 1px solid var(--border);
    border-radius: 12px;
    overflow: hidden;
    display: flex;
    flex-direction: column;
  }}
  .card-head {{
    padding: 10px 14px;
    border-bottom: 1px solid var(--border);
    display: flex;
    justify-content: space-between;
    align-items: center;
    font-size: 13px;
    font-weight: 600;
  }}
  .card-head .tag {{
    font-size: 11px;
    padding: 2px 7px;
    border-radius: 99px;
    background: var(--panel2);
    color: var(--muted);
    font-weight: 500;
  }}
  .card-head .tag.new {{ color: var(--good); border: 1px solid rgba(52,211,153,.35); }}
  .card-head .tag.old {{ color: var(--old); border: 1px solid rgba(96,165,250,.35); }}

  .viewport {{
    position: relative;
    height: 360px;
    display: flex;
    align-items: center;
    justify-content: center;
    user-select: none;
    cursor: grab;
    overflow: hidden;
  }}
  .viewport:active {{ cursor: grabbing; }}
  .bg-checker {{
    background-color: #1b2029;
    background-image:
      linear-gradient(45deg, #232a36 25%, transparent 25%),
      linear-gradient(-45deg, #232a36 25%, transparent 25%),
      linear-gradient(45deg, transparent 75%, #232a36 75%),
      linear-gradient(-45deg, transparent 75%, #232a36 75%);
    background-size: 24px 24px;
    background-position: 0 0, 0 12px, 12px -12px, -12px 0;
  }}
  .bg-dark {{ background: #0c0e13; }}
  .bg-stone {{
    background: radial-gradient(circle at 50% 65%, #3b352c 0%, #24211c 58%, #151412 100%);
  }}
  .bg-light {{ background: #cfd6e2; }}
  .hud {{
    position: absolute;
    bottom: 8px;
    left: 10px;
    right: 10px;
    display: flex;
    justify-content: space-between;
    font-size: 11px;
    color: #b7c2d6;
    background: rgba(10, 12, 18, 0.72);
    padding: 4px 8px;
    border-radius: 6px;
    pointer-events: none;
  }}

  .wipe-card {{
    background: var(--panel);
    border: 1px solid var(--border);
    border-radius: 12px;
    overflow: hidden;
  }}
  .wipe-stage {{
    position: relative;
    height: 360px;
    cursor: ew-resize;
    user-select: none;
  }}
  .wipe-stage canvas {{
    position: absolute;
    inset: 0;
    width: 100%;
    height: 100%;
  }}
  .wipe-line {{
    position: absolute;
    top: 0;
    bottom: 0;
    width: 2px;
    background: var(--accent);
    pointer-events: none;
    box-shadow: 0 0 12px rgba(255,140,42,.8);
  }}
  .wipe-badge {{
    position: absolute;
    top: 10px;
    font-size: 11px;
    font-weight: 600;
    padding: 3px 8px;
    border-radius: 6px;
    background: rgba(10,12,18,.78);
    border: 1px solid var(--border);
    pointer-events: none;
  }}

  .strip-card {{
    background: var(--panel);
    border: 1px solid var(--border);
    border-radius: 12px;
    padding: 12px 14px;
  }}
  .strip-grid {{
    display: grid;
    grid-template-columns: repeat(8, minmax(0, 1fr));
    gap: 8px;
    margin-top: 10px;
  }}
  @media (max-width: 900px) {{
    .strip-grid {{ grid-template-columns: repeat(4, minmax(0, 1fr)); }}
  }}
  .dir-cell {{
    background: var(--panel2);
    border: 1px solid var(--border);
    border-radius: 8px;
    padding: 6px;
    text-align: center;
    cursor: pointer;
  }}
  .dir-cell.active {{ border-color: var(--accent); }}
  .dir-cell canvas {{
    width: 100%;
    height: 110px;
    display: block;
  }}
  .dir-cell span {{
    display: block;
    font-size: 11px;
    color: var(--muted);
    margin-top: 2px;
  }}
</style>
</head>
<body>
<header>
  <div>
    <h1>Wheelman Dance Sprite Upgrade — 80×80 vs Crisp 160×160</h1>
    <div class="sub">All 496 frames matched to exact world size &bull; Drag any canvas left/right to orbit all 8 directions (360°)</div>
  </div>
  <div class="pills">
    <div class="pill old">Current: <b>80×80</b> (max {old_max_w}×{old_max_h}, {old_len/1048576:.2f} MiB)</div>
    <div class="pill good">New Crisp: <b>160×160</b> (max {stats['max_w']}×{stats['max_h']}, {spr_bytes_len/1048576:.2f} MiB)</div>
    <div class="pill">QC scale adjustment needed: <b>0.50×</b> (e.g. 1.40 → 0.70)</div>
  </div>
</header>

<div class="wrap">
  <aside class="sidebar">
    <h2>11 Animation Banks (496f)</h2>
    <div class="anim-list" id="anim-list"></div>
  </aside>

  <section class="main">
    <div class="toolbar">
      <button class="btn on" id="btn-play">Pause</button>
      <button class="btn on" id="btn-orbit">Auto-Orbit: ON</button>
      <div class="ctrl">Dir <select id="sel-dir"></select></div>
      <div class="ctrl">FPS <input id="rng-fps" type="range" min="1" max="24" value="12" /><span id="lbl-fps">12</span></div>
      <div class="ctrl">Size <select id="sel-zoom">
        <option value="2.2" selected>In-Game Match (2.2× world / 1.1× 160px)</option>
        <option value="1.0">Native 1:1 (80px vs 160px pixels)</option>
        <option value="3.5">Close-Up (3.5×)</option>
        <option value="5.0">Pixel Loupe (5.0×)</option>
      </select></div>
      <div class="ctrl">Filter <select id="sel-filter">
        <option value="smooth" selected>Smooth (GPU bilinear)</option>
        <option value="pixel">Nearest-Neighbor (Crisp Pixels)</option>
      </select></div>
      <div class="ctrl">Brightness <select id="sel-tone">
        <option value="studio" selected>Studio Preview (2× HDR untone)</option>
        <option value="raw">Raw DarkPlaces .spr32 Pixels</option>
      </select></div>
      <div class="ctrl">BG <select id="sel-bg">
        <option value="bg-stone" selected>Arena Stone</option>
        <option value="bg-checker">Checkerboard</option>
        <option value="bg-dark">Dark</option>
        <option value="bg-light">Light</option>
      </select></div>
      <div class="ctrl">Step <button class="btn" id="btn-prev">◀</button><span id="lbl-step">0/0</span><button class="btn" id="btn-next">▶</button></div>
    </div>

    <div class="stage-grid">
      <div class="card">
        <div class="card-head">
          <span>Before · Existing <code style="color:var(--old)">80×80</code></span>
          <span class="tag old" id="tag-old">—</span>
        </div>
        <div class="viewport bg-stone" id="vp-old">
          <canvas id="cv-old" width="640" height="360"></canvas>
          <div class="hud"><span id="hud-old-l">frame 0</span><span id="hud-old-r">dir 0</span></div>
        </div>
      </div>

      <div class="card">
        <div class="card-head">
          <span>After · Crisp <code style="color:var(--good)">160×160</code> (from 360×360 / 896×1200)</span>
          <span class="tag new" id="tag-new">—</span>
        </div>
        <div class="viewport bg-stone" id="vp-new">
          <canvas id="cv-new" width="640" height="360"></canvas>
          <div class="hud"><span id="hud-new-l">frame 0</span><span id="hud-new-r">dir 0</span></div>
        </div>
      </div>
    </div>

    <div class="wipe-card">
      <div class="card-head">
        <span>Interactive Split Wipe Comparison (drag divider across Wheelman)</span>
        <span class="tag">Left: 80×80 &nbsp;|&nbsp; Right: Crisp 160×160</span>
      </div>
      <div class="wipe-stage bg-stone" id="wipe-stage">
        <canvas id="cv-wipe-new" width="1080" height="360"></canvas>
        <canvas id="cv-wipe-old" width="1080" height="360"></canvas>
        <div class="wipe-line" id="wipe-line" style="left:50%"></div>
        <div class="wipe-badge" style="left:12px;color:var(--old)">OLD 80×80</div>
        <div class="wipe-badge" style="right:12px;color:var(--good)">NEW 160×160</div>
      </div>
    </div>

    <div class="strip-card">
      <div style="display:flex;justify-content:space-between;align-items:center">
        <b style="font-size:13px">All 8 Directions (360° Live Crisp 160×160 Preview)</b>
        <span style="font-size:12px;color:var(--muted)">Click any angle to lock view</span>
      </div>
      <div class="strip-grid" id="strip-grid"></div>
    </div>
  </section>
</div>

<script>
const DATA = {data_json};
const DIR_NAMES = ["0° Front", "45° F-Left", "90° Left", "135° B-Left", "180° Back", "225° B-Right", "270° Right", "315° F-Right"];

let animIdx = 0;
let dirIdx = 0;
let stepIdx = 0;
let playing = true;
let autoOrbit = true;
let fps = 12;
let zoomMode = 2.2;
let filterMode = "smooth";
let toneMode = "studio";
let bgClass = "bg-stone";
let wipeFrac = 0.5;
let lastTick = performance.now();
let accum = 0;
let orbitAccum = 0;

// Decode all images once into offscreen canvases (both raw and 2x studio-bright)
const IMG_CACHE = {{ old: [], new: [] }};
const BRIGHT_CACHE = {{ old: [], new: [] }};

function makeBrightCanvas(img) {{
  const c = document.createElement("canvas");
  c.width = img.width;
  c.height = img.height;
  const ctx = c.getContext("2d");
  ctx.drawImage(img, 0, 0);
  const id = ctx.getImageData(0, 0, c.width, c.height);
  const d = id.data;
  for (let i = 0; i < d.length; i += 4) {{
    if (d[i + 3] === 0) continue;
    d[i]     = Math.min(255, Math.round(d[i] * 2.0));
    d[i + 1] = Math.min(255, Math.round(d[i + 1] * 2.0));
    d[i + 2] = Math.min(255, Math.round(d[i + 2] * 2.0));
  }}
  ctx.putImageData(id, 0, 0);
  return c;
}}

let loadedCount = 0;
const totalFrames = DATA.old.frames.length + DATA.new.frames.length;

function loadAll(onReady) {{
  for (const key of ["old", "new"]) {{
    const list = DATA[key].frames;
    IMG_CACHE[key] = new Array(list.length);
    BRIGHT_CACHE[key] = new Array(list.length);
    list.forEach((f, idx) => {{
      const img = new Image();
      img.onload = () => {{
        IMG_CACHE[key][idx] = img;
        BRIGHT_CACHE[key][idx] = makeBrightCanvas(img);
        loadedCount++;
        if (loadedCount === totalFrames) onReady();
      }};
      img.src = "data:image/png;base64," + f.b64;
    }});
  }}
}}

function frameIndexFor(anim, d, k) {{
  if (anim.id === 7) {{
    // wcannon.qc 7-step Turn Into Robot: intro 0..3 then loop 4..6
    const step = k < 4 ? k : 4 + ((k - 4) % 3);
    return anim.start + d * 7 + step;
  }}
  return anim.start + d * anim.fpd + (k % anim.fpd);
}}

function setupUI() {{
  const al = document.getElementById("anim-list");
  DATA.anims.forEach((a, i) => {{
    const b = document.createElement("button");
    b.className = "anim-btn" + (i === 0 ? " active" : "");
    b.innerHTML = `<span>${{a.name}}</span><small>${{a.fpd}}f × 8</small>`;
    b.onclick = () => {{
      animIdx = i;
      stepIdx = 0;
      document.querySelectorAll(".anim-btn").forEach((el, j) => el.classList.toggle("active", j === i));
      renderAll();
    }};
    al.appendChild(b);
  }});

  const sd = document.getElementById("sel-dir");
  DIR_NAMES.forEach((nm, d) => {{
    const o = document.createElement("option");
    o.value = d;
    o.textContent = nm;
    sd.appendChild(o);
  }});
  sd.onchange = () => {{
    dirIdx = +sd.value;
    autoOrbit = false;
    document.getElementById("btn-orbit").classList.remove("on");
    document.getElementById("btn-orbit").textContent = "Auto-Orbit: OFF";
    renderAll();
  }};

  const sg = document.getElementById("strip-grid");
  DIR_NAMES.forEach((nm, d) => {{
    const cell = document.createElement("div");
    cell.className = "dir-cell" + (d === 0 ? " active" : "");
    cell.innerHTML = `<canvas width="180" height="160"></canvas><span>${{nm}}</span>`;
    cell.onclick = () => {{
      dirIdx = d;
      sd.value = String(d);
      autoOrbit = false;
      document.getElementById("btn-orbit").classList.remove("on");
      document.getElementById("btn-orbit").textContent = "Auto-Orbit: OFF";
      renderAll();
    }};
    sg.appendChild(cell);
  }});

  document.getElementById("btn-play").onclick = (e) => {{
    playing = !playing;
    e.target.classList.toggle("on", playing);
    e.target.textContent = playing ? "Pause" : "Play";
  }};
  document.getElementById("btn-orbit").onclick = (e) => {{
    autoOrbit = !autoOrbit;
    e.target.classList.toggle("on", autoOrbit);
    e.target.textContent = "Auto-Orbit: " + (autoOrbit ? "ON" : "OFF");
  }};
  document.getElementById("rng-fps").oninput = (e) => {{
    fps = +e.target.value;
    document.getElementById("lbl-fps").textContent = fps;
  }};
  document.getElementById("sel-zoom").onchange = (e) => {{ zoomMode = +e.target.value; renderAll(); }};
  document.getElementById("sel-filter").onchange = (e) => {{ filterMode = e.target.value; renderAll(); }};
  document.getElementById("sel-tone").onchange = (e) => {{ toneMode = e.target.value; renderAll(); }};
  document.getElementById("sel-bg").onchange = (e) => {{
    bgClass = e.target.value;
    for (const id of ["vp-old", "vp-new", "wipe-stage"]) {{
      const el = document.getElementById(id);
      el.classList.remove("bg-stone", "bg-checker", "bg-dark", "bg-light");
      el.classList.add(bgClass);
    }}
  }};
  document.getElementById("btn-prev").onclick = () => {{
    playing = false;
    document.getElementById("btn-play").classList.remove("on");
    document.getElementById("btn-play").textContent = "Play";
    const fpd = DATA.anims[animIdx].fpd;
    stepIdx = (stepIdx - 1 + fpd) % fpd;
    renderAll();
  }};
  document.getElementById("btn-next").onclick = () => {{
    playing = false;
    document.getElementById("btn-play").classList.remove("on");
    document.getElementById("btn-play").textContent = "Play";
    const fpd = DATA.anims[animIdx].fpd;
    stepIdx = (stepIdx + 1) % fpd;
    renderAll();
  }};

  // Drag left/right on side-by-side viewports to spin 360°
  for (const id of ["vp-old", "vp-new"]) {{
    const el = document.getElementById(id);
    let dragging = false, startX = 0, startDir = 0;
    el.addEventListener("pointerdown", (e) => {{
      dragging = true; startX = e.clientX; startDir = dirIdx;
      el.setPointerCapture(e.pointerId);
    }});
    el.addEventListener("pointermove", (e) => {{
      if (!dragging) return;
      const delta = Math.round((e.clientX - startX) / 36);
      const next = ((startDir - delta) % 8 + 8) % 8;
      if (next !== dirIdx) {{
        dirIdx = next;
        sd.value = String(dirIdx);
        autoOrbit = false;
        document.getElementById("btn-orbit").classList.remove("on");
        document.getElementById("btn-orbit").textContent = "Auto-Orbit: OFF";
        renderAll();
      }}
    }});
    el.addEventListener("pointerup", () => {{ dragging = false; }});
  }}

  // Wipe slider drag
  const ws = document.getElementById("wipe-stage");
  let wdrag = false;
  function updateWipe(clientX) {{
    const r = ws.getBoundingClientRect();
    wipeFrac = Math.max(0.05, Math.min(0.95, (clientX - r.left) / r.width));
    document.getElementById("wipe-line").style.left = (wipeFrac * 100).toFixed(2) + "%";
    renderWipe();
  }}
  ws.addEventListener("pointerdown", (e) => {{ wdrag = true; ws.setPointerCapture(e.pointerId); updateWipe(e.clientX); }});
  ws.addEventListener("pointermove", (e) => {{ if (wdrag) updateWipe(e.clientX); }});
  ws.addEventListener("pointerup", () => {{ wdrag = false; }});
}}

function drawAnchored(ctx, key, fIdx, cw, ch, effScale) {{
  const meta = DATA[key].frames[fIdx];
  const src = (toneMode === "studio" ? BRIGHT_CACHE : IMG_CACHE)[key][fIdx];
  if (!src) return;
  const anim = DATA.anims[animIdx];
  const anchorX = cw * 0.5;
  const anchorY = anim.kind === "center" ? ch * 0.5 : ch * 0.84;
  ctx.clearRect(0, 0, cw, ch);
  ctx.imageSmoothingEnabled = (filterMode === "smooth");
  ctx.imageSmoothingQuality = "high";
  const dx = anchorX + meta.ox * effScale;
  const dy = anchorY - meta.oy * effScale;
  const dw = meta.w * effScale;
  const dh = meta.h * effScale;
  ctx.drawImage(src, dx, dy, dw, dh);
}}

function scaleFor(key, mult) {{
  if (zoomMode === 1.0) return 1.0;
  return key === "old" ? zoomMode * mult * 2.0 : zoomMode * mult;
}}

function renderWipe() {{
  const a = DATA.anims[animIdx];
  const fIdx = frameIndexFor(a, dirIdx, stepIdx);
  const cOld = document.getElementById("cv-wipe-old");
  const cNew = document.getElementById("cv-wipe-new");
  const w = cNew.width, h = cNew.height;
  const ctxNew = cNew.getContext("2d");
  const ctxOld = cOld.getContext("2d");
  drawAnchored(ctxNew, "new", fIdx, w, h, scaleFor("new", 0.92));
  ctxOld.clearRect(0, 0, w, h);
  ctxOld.save();
  ctxOld.beginPath();
  ctxOld.rect(0, 0, w * wipeFrac, h);
  ctxOld.clip();
  drawAnchored(ctxOld, "old", fIdx, w, h, scaleFor("old", 0.92));
  ctxOld.restore();
}}

function renderAll() {{
  const a = DATA.anims[animIdx];
  const fIdx = frameIndexFor(a, dirIdx, stepIdx);
  const cOld = document.getElementById("cv-old");
  const cNew = document.getElementById("cv-new");
  drawAnchored(cOld.getContext("2d"), "old", fIdx, cOld.width, cOld.height, scaleFor("old", 0.9));
  drawAnchored(cNew.getContext("2d"), "new", fIdx, cNew.width, cNew.height, scaleFor("new", 0.9));
  renderWipe();

  const mo = DATA.old.frames[fIdx];
  const mn = DATA.new.frames[fIdx];
  document.getElementById("tag-old").textContent = `${{mo.w}}×${{mo.h}}`;
  document.getElementById("tag-new").textContent = `${{mn.w}}×${{mn.h}}`;
  document.getElementById("hud-old-l").textContent = `frame #${{fIdx}} (${{mo.w}}×${{mo.h}})`;
  document.getElementById("hud-new-l").textContent = `frame #${{fIdx}} (${{mn.w}}×${{mn.h}})`;
  document.getElementById("hud-old-r").textContent = DIR_NAMES[dirIdx];
  document.getElementById("hud-new-r").textContent = DIR_NAMES[dirIdx];
  document.getElementById("lbl-step").textContent = `${{stepIdx + 1}}/${{a.fpd}}`;

  const cells = document.querySelectorAll("#strip-grid .dir-cell");
  cells.forEach((cell, d) => {{
    cell.classList.toggle("active", d === dirIdx);
    const cv = cell.querySelector("canvas");
    const dfIdx = frameIndexFor(a, d, stepIdx);
    drawAnchored(cv.getContext("2d"), "new", dfIdx, cv.width, cv.height, 0.88);
  }});
}}

function tick(now) {{
  const dt = Math.min(0.1, (now - lastTick) / 1000);
  lastTick = now;
  if (playing) {{
    accum += dt;
    const stepDur = 1 / Math.max(1, fps);
    if (accum >= stepDur) {{
      accum %= stepDur;
      stepIdx = (stepIdx + 1) % DATA.anims[animIdx].fpd;
      renderAll();
    }}
  }}
  if (autoOrbit) {{
    orbitAccum += dt;
    if (orbitAccum >= 0.42) {{
      orbitAccum = 0;
      dirIdx = (dirIdx + 1) % 8;
      document.getElementById("sel-dir").value = String(dirIdx);
      renderAll();
    }}
  }}
  requestAnimationFrame(tick);
}}

loadAll(() => {{
  setupUI();
  renderAll();
  requestAnimationFrame(tick);
}});
</script>
</body>
</html>
"""


def main() -> None:
    if not BASE_PK3.is_file():
        raise FileNotFoundError(f"Missing {BASE_PK3}")
    with zipfile.ZipFile(BASE_PK3) as z:
        old_bytes = z.read("progs/wheelman_dance.spr32")
    _, old_frames = parse_spr32_bytes(old_bytes)
    assert len(old_frames) == 496

    packed_all, stats = build_160_frames()
    spr_bytes = pack_spr32_bytes(packed_all, sprite_type=2)

    OUT_SPR.parent.mkdir(parents=True, exist_ok=True)
    tmp_spr = OUT_SPR.with_suffix(".spr32.tmp")
    tmp_spr.write_bytes(spr_bytes)
    os.replace(tmp_spr, OUT_SPR)
    print(f"wrote {OUT_SPR} ({len(packed_all)} frames, max={stats['max_w']}x{stats['max_h']}, {len(spr_bytes)/1048576:.2f} MiB)")

    html = build_html(old_frames, packed_all, len(spr_bytes), len(old_bytes), stats)
    OUT_HTML.parent.mkdir(parents=True, exist_ok=True)
    tmp_html = OUT_HTML.with_suffix(".html.tmp")
    tmp_html.write_text(html, encoding="utf-8")
    os.replace(tmp_html, OUT_HTML)
    print(f"wrote {OUT_HTML} ({len(html)/1048576:.2f} MiB)")


if __name__ == "__main__":
    main()
