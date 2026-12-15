"""Build Full 360° (8-direction) Lean 128x128 HD Wheelman Animations for the Woo Cannon.

Replaces turn_robot with 360° Cowboy Rodeo, deduplicates Comedy Wheelie (128..167) and places
Stand & Surf (5f) at 40..79, scales cleanly to 128x128 (1.6x HD, 2.56x pixels over orig 80x80)
with 2px edge-bleed and 6-bit unbiased RGB packing -> 696 frames (~4.4 MiB pk3 zip).

    python3.13 source/mm_tools/wew_cannon/build_wheelman_360_suite.py
"""
from __future__ import annotations

import base64
import io
import json
import math
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps
from scipy import ndimage

HERE = Path(__file__).resolve().parent
MM_TOOLS = HERE.parent
MOD_DIR = MM_TOOLS.parent.parent

for p in (str(MM_TOOLS), str(MM_TOOLS / "wheelman_actions")):
    if p not in sys.path:
        sys.path.insert(0, p)

import build_hd_npc_sprites as hd
import wheelman_actions_core as core

W_C, H_C = 360, 360
GY = 330
OUT_N = 128
BASE_OX = -64
BASE_OY = 118

NEW10_REF = MM_TOOLS / "wheelman_actions" / "new10_ref"
ORIG_REF = MM_TOOLS / "wheelman_actions" / "ref"
RIG3D_DIR = MM_TOOLS / "wheelman_actions" / "rig3d"
ASSETS_DIR = HERE / "assets"
ATLAS_PNG = ASSETS_DIR / "wheelman_dance_160_atlas.png"
META_JSON = ASSETS_DIR / "wheelman_dance_160_meta.json"
SCRATCH_DIR = Path(r"C:\Users\qxdc\.gemini\antigravity\brain\b6d81259-b951-4afd-9268-f10db80115b2\scratch")
OUT_HTML = MOD_DIR / "docs" / "wheelman_360_game_preview.html"


# ---------------------------------------------------------------------------
# Keying & Rigid Geometry Helpers
# ---------------------------------------------------------------------------

def _keep_largest_component(arr: np.ndarray, alpha_thresh: int = 32) -> np.ndarray:
    lbl, num = ndimage.label(arr[..., 3] > alpha_thresh)
    if num > 1:
        sizes = ndimage.sum(arr[..., 3] > alpha_thresh, lbl, range(1, num + 1))
        main_id = 1 + int(np.argmax(sizes))
        keep = ndimage.binary_dilation(lbl == main_id, iterations=1)
        arr = arr.copy()
        arr[~keep, 3] = 0
        arr[arr[..., 3] == 0, :3] = 0
    return arr


def _key_plate_im(im: Image.Image, keep_main_only: bool = True, alpha_floor: int = 36) -> Image.Image:
    km = core.key_studio_magenta(im)
    arr = np.asarray(km, dtype=np.float32).copy()
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    mag = (np.minimum(r, b) - g > 20.0) & (r > 70.0) & (b > 70.0)
    warm = (r - b) > 15.0
    arr[mag & (~warm), 3] = 0.0
    arr[arr[..., 3] < float(alpha_floor), 3] = 0.0
    if keep_main_only:
        arr = _keep_largest_component(arr.astype(np.uint8), alpha_thresh=alpha_floor).astype(np.float32)
    else:
        lbl, num = ndimage.label(arr[..., 3] > alpha_floor)
        if num > 1:
            sizes = ndimage.sum(arr[..., 3] > alpha_floor, lbl, range(1, num + 1))
            main_id = 1 + int(np.argmax(sizes))
            dist = ndimage.distance_transform_edt(lbl != main_id)
            keep = (lbl == main_id) | ((sizes[lbl - 1] >= 18) & (dist < 42.0))
            keep = np.where(lbl == 0, False, keep)
            keep = ndimage.binary_dilation(keep, iterations=1)
            arr[~keep, 3] = 0.0
    arr[arr[..., 3] == 0, :3] = 0.0
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def _key_plate(path: Path, keep_main_only: bool = True, alpha_floor: int = 36) -> Image.Image:
    return _key_plate_im(Image.open(path), keep_main_only=keep_main_only, alpha_floor=alpha_floor)


def _split_2x2(path: Path, keep_main_only: bool = True, alpha_floor: int = 36, pad: int = 6) -> list[Image.Image]:
    im = Image.open(path)
    W, H = im.size
    hx, hy = W // 2, H // 2
    boxes = [
        (pad, pad, hx - pad, hy - pad),
        (hx + pad, pad, W - pad, hy - pad),
        (pad, hy + pad, hx - pad, H - pad),
        (hx + pad, hy + pad, W - pad, H - pad),
    ]
    return [_key_plate_im(im.crop(b), keep_main_only=keep_main_only, alpha_floor=alpha_floor) for b in boxes]


def _soften_rim_glare(im: Image.Image, max_lum: float = 202.0) -> Image.Image:
    arr = np.asarray(im, dtype=np.float32).copy()
    a = arr[..., 3] > 60
    rgb = arr[..., :3]
    lum = 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]
    chroma = rgb.max(axis=-1) - rgb.min(axis=-1)
    rb = rgb[..., 0] - rgb[..., 2]
    is_glare = a & (lum > max_lum) & (chroma < 26.0) & (rb < 14.0)
    if np.any(is_glare):
        scale = np.clip(max_lum / np.maximum(lum, 1.0), 0.78, 1.0)
        arr[..., :3] = np.clip(rgb * np.where(is_glare, scale, 1.0)[..., None], 0.0, 255.0)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def _clean_alpha_floor(im: Image.Image, floor: int = 18) -> Image.Image:
    arr = np.asarray(im, dtype=np.uint8).copy()
    arr[arr[..., 3] < floor, 3] = 0
    arr[arr[..., 3] == 0, :3] = 0
    return Image.fromarray(arr, "RGBA")


def _skin(im: Image.Image, skin_samples, strength: float = 0.34) -> Image.Image:
    return core.calibrate_skin_to_ref(im, skin_samples, strength=strength)


def _norm(im: Image.Image, target_h: float = 248.0, max_w: float = 268.0, ground_y: int = GY) -> Image.Image:
    return core.normalize_to_canvas(im, target_h=target_h, max_w=max_w, ground_y=ground_y, canvas_wh=(W_C, H_C))


def _rigid(arr_u8: np.ndarray, piv_x: float, piv_y: float, deg: float, tx: float = 0.0, ty: float = 0.0, sx: float = 1.0, sy: float = 1.0) -> np.ndarray:
    H, W = arr_u8.shape[:2]
    yg, xg = np.mgrid[0:H, 0:W].astype(np.float32)
    rad = math.radians(deg)
    c, s_r = math.cos(-rad), math.sin(-rad)
    qx = (xg - tx - piv_x) / max(0.30, sx)
    qy = (yg - ty - piv_y) / max(0.30, sy)
    mx = (piv_x + qx * c - qy * s_r).astype(np.float32)
    my = (piv_y + qx * s_r + qy * c).astype(np.float32)
    return core.premul_remap(arr_u8, mx, my)


def _spin_treads_clean(rgba_u8: np.ndarray, phase_01: float, y_lo: int, y_hi: int, d: int = 0) -> np.ndarray:
    out = rgba_u8.astype(np.float32).copy()
    H, W = out.shape[:2]
    yg, xg = np.mgrid[0:H, 0:W].astype(np.float32)
    pa = out[..., 3] > 140
    lum = 0.299 * out[..., 0] + 0.587 * out[..., 1] + 0.114 * out[..., 2]
    rb = out[..., 0] - out[..., 2]
    is_side = d in (2, 6)
    x_zone = np.ones((H, W), dtype=bool) if is_side else (np.abs(xg - W * 0.5) > 42.0)
    is_tire = pa & (yg >= y_lo) & (yg <= y_hi) & x_zone & (rb < 14.0) & (lum < 72.0) & (lum > 10.0)
    if not np.any(is_tire):
        return rgba_u8
    yc = 0.5 * (y_lo + y_hi)
    wave = np.sin(8.5 * (yg - yc) / 26.0 - phase_01 * 2.0 * math.pi * 5.0) * 14.0
    out[..., :3] = np.clip(out[..., :3] + (wave * is_tire)[..., None], 0.0, 255.0)
    return out.astype(np.uint8)


def _mirror_dirs(d04: list[list[Image.Image]]) -> list[list[Image.Image]]:
    return [
        d04[0],
        d04[1],
        d04[2],
        d04[3],
        d04[4],
        [ImageOps.mirror(f) for f in d04[3]],
        [ImageOps.mirror(f) for f in d04[2]],
        [ImageOps.mirror(f) for f in d04[1]],
    ]


def _build_compact_rig3d_360(target_bar_w: float = 176.0, n_frames: int = 10) -> list[list[Image.Image]]:
    """Build 8-dir proportional 3D PBR Mega Man bar sprites (~0.68x standing height).
    Uses slight yaw (rig_d1/d7) on d=2/6 so BOTH circular wheels & steel bar stay distinct.
    """
    R = 320
    sc = target_bar_w / 247.0
    sz = max(8, int(round(R * sc)))
    dir_pick = {0: 0, 1: 1, 2: 1, 3: 3, 4: 4, 5: 5, 6: 7, 7: 7}
    out = []
    for d in range(8):
        src_d = dir_pick[d]
        dir_spins = []
        for f in range(n_frames):
            si = int((f * 8 / n_frames)) % 8
            p = RIG3D_DIR / f"rig_d{src_d}_s{si}.png"
            src = np.asarray(Image.open(p).convert("RGBA"), dtype=np.float32)
            pa = src[..., 3] > 90
            lum = 0.299 * src[..., 0] + 0.587 * src[..., 1] + 0.114 * src[..., 2]
            is_chr = pa & (lum > 110.0)
            ph = f / float(n_frames)
            src[..., :3] = np.clip(src[..., :3] + (math.sin(ph * 4.0 * math.pi) * 14.0 * is_chr)[..., None], 0.0, 255.0)
            im = Image.fromarray(np.clip(src, 0, 255).astype(np.uint8), "RGBA").resize((sz, sz), Image.LANCZOS)
            dir_spins.append(_soften_rim_glare(im, max_lum=206.0))
        out.append(dir_spins)
    return out


# ---------------------------------------------------------------------------
# 360° ANIMATION BUILDERS (d = 0..7)
# ---------------------------------------------------------------------------

def build_360_sprint_clean(skin_samples) -> list[list[Image.Image]]:
    """5f/dir Clean 360° Sprint w/ Mega Man (0..39)."""
    def clean_r180(im: Image.Image) -> Image.Image:
        arr = np.asarray(im, dtype=np.uint8).copy()
        H, W = arr.shape[:2]
        yg, xg = np.mgrid[0:H, 0:W]
        spike = (xg > int(0.55 * W)) & (yg > int(0.21 * H)) & (yg < int(0.39 * H))
        arr[spike & (arr[..., 0] > 80) & (xg > int(0.57 * W)) & (yg < int(0.285 * H)), 3] = 0
        arr = _keep_largest_component(arr, alpha_thresh=20)
        return Image.fromarray(arr, "RGBA")

    r000 = _soften_rim_glare(_norm(_skin(_key_plate(ORIG_REF / "run_000.jpg"), skin_samples), target_h=244.0, max_w=256.0, ground_y=GY))
    r045a = _soften_rim_glare(_norm(_skin(_key_plate(ORIG_REF / "run_045_a.jpg"), skin_samples), target_h=242.0, max_w=258.0, ground_y=GY))
    r045b = _soften_rim_glare(_norm(_skin(_key_plate(ORIG_REF / "run_045_b.jpg"), skin_samples), target_h=242.0, max_w=258.0, ground_y=GY))
    r090 = _soften_rim_glare(_norm(_skin(_key_plate(ORIG_REF / "run_090_a.jpg"), skin_samples), target_h=238.0, max_w=264.0, ground_y=GY))
    r135a = _soften_rim_glare(_norm(_skin(_key_plate(ORIG_REF / "run_135_a.jpg"), skin_samples), target_h=242.0, max_w=258.0, ground_y=GY))
    r135b = _soften_rim_glare(_norm(_skin(_key_plate(ORIG_REF / "run_135_b.jpg"), skin_samples), target_h=242.0, max_w=258.0, ground_y=GY))
    r180 = _soften_rim_glare(_norm(_skin(clean_r180(_key_plate(ORIG_REF / "run_180.jpg")), skin_samples), target_h=244.0, max_w=256.0, ground_y=GY))

    pairs = [
        (r000, ImageOps.mirror(r000)),
        (r045a, r045b),
        (r090, r090),
        (r135a, r135b),
        (r180, ImageOps.mirror(r180)),
    ]
    cx = W_C * 0.5
    n_f = 5
    d04 = []
    for d in range(5):
        pa = np.array(pairs[d][0])
        pb = np.array(pairs[d][1])
        seq = []
        for f in range(n_f):
            ph = f / float(n_f)
            t = 2.0 * math.pi * ph
            src = pa if f in (0, 1, 2) else pb
            sign = 1.0 if f in (0, 1, 2) else -1.0
            bounce_y = -11.0 * abs(math.sin(t)) + 2.0
            lean_deg = 5.5 * sign * math.sin(t)
            sq = 1.0 - 0.05 * math.cos(2.0 * t)
            spun = _spin_treads_clean(src, ph * 1.8, 155, 295, d=d)
            mf = _rigid(spun, cx, 318.0, deg=lean_deg, ty=bounce_y, sy=sq)
            seq.append(_clean_alpha_floor(Image.fromarray(mf, "RGBA")))
        d04.append(seq)
    return _mirror_dirs(d04)


def build_360_hands_up_kick_clean(skin_samples) -> list[list[Image.Image]]:
    """5f/dir Comedy Wheelie Hands-Up & Kick Hop (40..79 & 128..167)."""
    raw = [
        _norm(_skin(_key_plate(ORIG_REF / "hands_000.jpg"), skin_samples), target_h=238.0, max_w=262.0, ground_y=324),
        _norm(_skin(_key_plate(ORIG_REF / "hands_045.jpg"), skin_samples), target_h=238.0, max_w=262.0, ground_y=324),
        _norm(_skin(ImageOps.mirror(_key_plate(ORIG_REF / "hands_090.jpg")), skin_samples), target_h=234.0, max_w=262.0, ground_y=324),
        _norm(_skin(_key_plate(ORIG_REF / "hands_135.jpg"), skin_samples), target_h=238.0, max_w=262.0, ground_y=324),
        _norm(_skin(_key_plate(ORIG_REF / "hands_180.jpg"), skin_samples), target_h=238.0, max_w=262.0, ground_y=324),
    ]
    n_f = 5
    d04 = []
    for d in range(5):
        arr = np.array(raw[d])
        arr_m = np.array(ImageOps.mirror(raw[d])) if d in (0, 4) else arr
        seq = []
        for f in range(n_f):
            ph = f / float(n_f)
            t = 2.0 * math.pi * ph
            src = arr if (f < 3 or d not in (0, 4)) else arr_m
            hop_y = -15.0 * abs(math.sin(t)) ** 1.15
            rock_deg = 10.5 * math.sin(t)
            squash = 1.0 - 0.065 * math.cos(2.0 * t)
            spun = _spin_treads_clean(src, math.sin(t) * 0.55, 200, 330, d=d)
            rocked = _rigid(spun, W_C * 0.5, 286.0, deg=rock_deg, ty=hop_y, sy=squash)
            seq.append(_clean_alpha_floor(_soften_rim_glare(Image.fromarray(rocked, "RGBA"))))
        d04.append(seq)
    return _mirror_dirs(d04)


def build_360_cowboy_rodeo(skin_samples) -> list[list[Image.Image]]:
    """7f/dir Mechanical-Bull Cowboy Rodeo (replaces Turn Into Robot at 312..367) — canonical barefoot Wheelman."""
    q = _split_2x2(NEW10_REF / "cowboy_rodeo_2x2.jpg", keep_main_only=True, alpha_floor=44)
    raw0 = _key_plate(NEW10_REF / "cowboy_rodeo.jpg", keep_main_only=True, alpha_floor=52)
    plates = [_soften_rim_glare(_norm(_skin(p, skin_samples), target_h=242.0, max_w=252.0, ground_y=322)) for p in [raw0] + q]

    n_f = 7
    cx = W_C * 0.5
    d04 = []
    for d in range(5):
        arr = np.array(plates[d])
        seq = []
        for f in range(n_f):
            ph = f / float(n_f)
            if f in (0, 1):
                buck, hop, tx, sq = -10.5, -11.0, -3.5, 1.03
            elif f == 2:
                buck, hop, tx, sq = 2.5, 3.0, 2.5, 0.93
            elif f in (3, 4):
                buck, hop, tx, sq = 11.5, -13.0, 4.5, 1.03
            else:
                buck, hop, tx, sq = -3.0 * (6 - f), -5.0 * (6 - f) * 0.5, 0.0, 0.96
            spun = _spin_treads_clean(arr, ph * 1.4, 210, 328, d=d)
            mf = _rigid(spun, cx, 286.0, deg=buck, tx=tx, ty=hop, sy=sq)
            seq.append(_clean_alpha_floor(Image.fromarray(mf, "RGBA")))
        d04.append(seq)
    return _mirror_dirs(d04)


def build_360_welding_mask_only(skin_samples) -> list[list[Image.Image]]:
    """8f/dir Welding Mask Only — Real Photorealistic Visor Down <-> Flipped UP across all 8 angles (496..559)."""
    qd = _split_2x2(NEW10_REF / "welding_mask_down_2x2.jpg", keep_main_only=True, alpha_floor=40)
    qu = _split_2x2(NEW10_REF / "welding_mask_up_2x2.jpg", keep_main_only=True, alpha_floor=40)
    down0 = _key_plate(NEW10_REF / "visor_down.jpg", keep_main_only=True, alpha_floor=40)
    up0 = _key_plate(NEW10_REF / "visor_up.jpg", keep_main_only=True, alpha_floor=40)

    down_all = [_soften_rim_glare(_norm(_skin(p, skin_samples), target_h=252.0, max_w=262.0, ground_y=320)) for p in [down0] + qd]
    up_all = [_soften_rim_glare(_norm(_skin(p, skin_samples), target_h=252.0, max_w=262.0, ground_y=320)) for p in [up0] + qu]

    yg, xg = np.mgrid[0:H_C, 0:W_C].astype(np.float32)
    cx = W_C * 0.5
    n_f = 8
    d04 = []
    for d in range(5):
        u_arr = np.array(up_all[d])
        d_arr = np.array(down_all[d])
        seq = []
        for f in range(n_f):
            ph = f / float(n_f)
            t = 2.0 * math.pi * ph
            if f in (0, 1, 7):
                src = d_arr
                tilt = -6.0 if f == 1 else -1.5
            elif f == 2:
                src = u_arr
                tilt = -6.0
            else:
                src = u_arr
                tilt = 4.0 * math.sin(2.0 * math.pi * (f - 2) / 5.0)
            foot_free = np.clip((GY - 6.0 - yg) / 28.0, 0.0, 1.0)
            bounce = -9.5 * abs(math.sin(2.0 * t)) * foot_free
            bar_w = np.clip((yg - 165.0) / 24.0, 0.0, 1.0) * np.clip((260.0 - yg) / 24.0, 0.0, 1.0)
            bar_dy = -10.0 * math.sin(2.0 * t) * bar_w
            warped = core.premul_remap(src, xg, (yg - (bounce + bar_dy)).astype(np.float32))
            head_w = np.clip((132.0 - yg) / 26.0, 0.0, 1.0)
            if abs(tilt) > 0.2:
                rad = np.radians(tilt * head_w).astype(np.float32)
                ca, sa = np.cos(-rad), np.sin(-rad)
                hx = (cx + (xg - cx) * ca - (yg - 120.0) * sa).astype(np.float32)
                hy = (120.0 + (xg - cx) * sa + (yg - 120.0) * ca).astype(np.float32)
                warped = core.premul_remap(warped, hx, hy)
            warped = _spin_treads_clean(warped, ph, 170, 260, d=d)
            stage = Image.fromarray(warped, "RGBA")
            if d in (0, 1, 2) and f in (0, 1, 7):
                ov = Image.new("RGBA", (W_C, H_C), (0, 0, 0, 0))
                gx_v = int(cx - (10 if d == 0 else 18) + (f % 3) * 8)
                ImageDraw.Draw(ov).line([(gx_v, 76), (gx_v + 6, 94)], fill=(220, 240, 255, 115), width=2)
                stage.alpha_composite(ov.filter(ImageFilter.GaussianBlur(radius=0.9)))
            seq.append(_clean_alpha_floor(_soften_rim_glare(stage)))
        d04.append(seq)
    return _mirror_dirs(d04)


def build_360_factory_welding(skin_samples) -> list[list[Image.Image]]:
    """8f/dir Welding Factory Torch & Bouncing Sparks (560..623) — canonical barefoot closed-helmet welder."""
    q = _split_2x2(NEW10_REF / "factory_welder_2x2.jpg", keep_main_only=False, alpha_floor=44)
    p0 = _key_plate(NEW10_REF / "welding_squat.jpg", keep_main_only=False, alpha_floor=40)
    # Trim stray cable tip far right in TR (90°) cleanly & match side wheel size
    target_hs = [242.0, 242.0, 224.0, 240.0, 242.0]
    plates = [
        _soften_rim_glare(_norm(_skin(p, skin_samples), target_h=th, max_w=264.0, ground_y=GY))
        for p, th in zip([p0] + q, target_hs)
    ]

    yg, xg = np.mgrid[0:H_C, 0:W_C].astype(np.float32)
    cx = W_C * 0.5
    n_f = 8
    d04 = []
    for d in range(5):
        base = np.array(plates[d])
        lum = 0.299 * base[..., 0] + 0.587 * base[..., 1] + 0.114 * base[..., 2]
        arc_pts = np.nonzero((base[..., 3] > 190) & (lum > 232) & (yg > 195) & (yg < 305))
        ax = float(np.median(arc_pts[1])) if len(arc_pts[1]) > 4 else (cx - 28.0 if d == 2 else cx)
        ay = float(np.median(arc_pts[0])) if len(arc_pts[0]) > 4 else (286.0 if d == 4 else 258.0)

        rng = np.random.default_rng(7100 + d * 37)
        n_sp = 24
        sp_b = rng.integers(0, n_f, size=n_sp)
        sp_ang = rng.uniform(-math.pi * 0.92, -math.pi * 0.08, size=n_sp)
        sp_spd = rng.uniform(7.5, 16.5, size=n_sp)
        sp_life = rng.integers(3, 7, size=n_sp)

        seq = []
        for f in range(n_f):
            ph = f / float(n_f)
            t = 2.0 * math.pi * ph
            foot_free = np.clip((GY - 10.0 - yg) / 28.0, 0.0, 1.0)
            dy_b = 3.0 * math.sin(2.0 * t) * foot_free
            dx_arm = 4.5 * math.sin(2.0 * t) * np.clip((268.0 - yg) / 28.0, 0.0, 1.0) * np.clip((yg - 150.0) / 28.0, 0.0, 1.0)
            warped = core.premul_remap(base, (xg - dx_arm).astype(np.float32), (yg - dy_b).astype(np.float32))

            arc_f = 0.5 + 0.5 * abs(math.sin(f * 2.1 + d * 0.7))
            wf = warped.astype(np.float32)
            falloff = np.exp(-(np.hypot(xg - ax, yg - ay) / 76.0) ** 2) * (wf[..., 3] > 80) * arc_f
            wf[..., 0] = np.clip(wf[..., 0] + falloff * 24.0, 0, 255)
            wf[..., 1] = np.clip(wf[..., 1] + falloff * 32.0, 0, 255)
            wf[..., 2] = np.clip(wf[..., 2] + falloff * 52.0, 0, 255)
            stage = Image.fromarray(wf.astype(np.uint8), "RGBA")

            ov = Image.new("RGBA", (W_C, H_C), (0, 0, 0, 0))
            dr = ImageDraw.Draw(ov)
            cur_ax = ax + 3.5 * math.sin(2.0 * t)
            r_arc = 8 + int(9 * arc_f)
            if d in (0, 1, 2):
                dr.ellipse([cur_ax - r_arc, ay - r_arc, cur_ax + r_arc, ay + r_arc], fill=(140, 205, 255, int(170 * arc_f)))
                dr.ellipse([cur_ax - 4, ay - 4, cur_ax + 4, ay + 4], fill=(255, 255, 255, 255))
            for i in range(n_sp):
                age = (f - sp_b[i]) % n_f
                if age >= sp_life[i]:
                    continue
                dt = float(age)
                vx0, vy0 = math.cos(sp_ang[i]) * sp_spd[i], math.sin(sp_ang[i]) * sp_spd[i]
                sx_p, sy_p = cur_ax + vx0 * dt, ay + vy0 * dt + 1.45 * dt * dt
                if sy_p > GY:
                    sy_p = GY - (sy_p - GY) * 0.45
                fade = max(0.0, 1.0 - age / float(sp_life[i]))
                dr.line([(sx_p - vx0 * 0.45, sy_p - 2.0), (sx_p, sy_p)], fill=(255, int(190 + 65 * fade), int(70 + 160 * fade), int(255 * fade)), width=2)
                dr.ellipse([sx_p - 2, sy_p - 2, sx_p + 2, sy_p + 2], fill=(255, 252, 230, int(255 * fade)))
            ov_u8 = np.asarray(ov.filter(ImageFilter.GaussianBlur(radius=0.6)), dtype=np.uint8).copy()
            if d in (3, 4):
                ov_u8[(warped[..., 3] > 180) & (yg < 275), 3] = 0
            stage.alpha_composite(Image.fromarray(ov_u8, "RGBA"))
            seq.append(_clean_alpha_floor(stage))
        d04.append(seq)
    return _mirror_dirs(d04)


def _load_surf_5angles(skin_samples) -> tuple[list[Image.Image], list[Image.Image]]:
    """Return (surf_with_prop_removed_cleanly, surf_raw_photos) for canonical barefoot dark-haired Wheelman."""
    q = _split_2x2(NEW10_REF / "skateboard_surf_2x2.jpg", keep_main_only=True, alpha_floor=40)
    p0 = _key_plate(NEW10_REF / "skateboard_flip.jpg", keep_main_only=True, alpha_floor=40)
    raw = [_soften_rim_glare(_norm(_skin(p, skin_samples), target_h=232.0, max_w=270.0, ground_y=304)) for p in [p0] + q]

    men_clean = []
    yg, xg = np.mgrid[0:H_C, 0:W_C]
    for d, im in enumerate(raw):
        arr = np.asarray(im, dtype=np.uint8).copy()
        if d > 0:
            # Erase outer tires & thin chrome axle rod strictly, then keep_largest_component strips ALL floating ankle specks!
            lum = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]
            rb = arr[..., 0].astype(np.int16) - arr[..., 2].astype(np.int16)
            mech = core.detect_mech_hardware_mask(arr.astype(np.float32))
            # Wheels/axle sit at y >= 248 and either are neutral chrome/rubber outside/under feet
            is_low_mech = (yg >= 252) & mech & (rb < 16)
            # In d=2 side profile bottom tire overlaps lower calf below y=268; keep warm skin above y=276
            is_skin = (rb >= 16) & (lum > 72)
            erase = is_low_mech & (~is_skin)
            # Clip any leftover metal below y=288
            erase |= (yg >= 288)
            arr[ndimage.binary_dilation(erase, iterations=1) & (~is_skin), 3] = 0
            arr[arr[..., 3] == 0, :3] = 0
            arr = _keep_largest_component(arr, alpha_thresh=30)
        men_clean.append(core.normalize_to_canvas(Image.fromarray(arr, "RGBA"), target_h=222.0, max_w=268.0, ground_y=286, canvas_wh=(W_C, H_C)))
    return men_clean, raw


def _rig_bottom_anchor_y(rig_im: Image.Image) -> int:
    rarr = np.asarray(rig_im)
    rys = np.nonzero(rarr[..., 3] > 24)[0]
    return int(rys.max()) if len(rys) else rig_im.size[1] - 1


def build_360_stand_bar_surf(skin_samples) -> list[list[Image.Image]]:
    """8f/dir True-Scale Stand & Surf · Fast Wheels (896..959) — proportional 3D wheelbar + dynamic surf carve!"""
    men_clean, _ = _load_surf_5angles(skin_samples)
    rig_spins = _build_compact_rig3d_360(target_bar_w=178.0, n_frames=8)
    cx = W_C * 0.5
    n_f = 8
    d04 = []
    for d in range(5):
        man_u8 = np.array(men_clean[d])
        seq = []
        for f in range(n_f):
            ph = f / float(n_f)
            t = 2.0 * math.pi * ph
            # Bold dynamic surf carve & knee pump so every direction visibly surfs (mean diff >> 10!)
            vib_y = -12.0 * abs(math.sin(t)) + math.sin(2.0 * t) * 4.0
            vib_x = 8.0 * math.cos(t)
            bal_tilt = 15.0 * math.sin(t)
            squash = 1.0 - 0.08 * abs(math.sin(t))

            rig_im = rig_spins[d][f]
            rw, _ = rig_im.size
            rig_top = int(round(GY - _rig_bottom_anchor_y(rig_im)))

            man_f = _rigid(man_u8, cx, 286.0, deg=bal_tilt, tx=vib_x, ty=vib_y, sy=squash)
            stage = Image.new("RGBA", (W_C, H_C), (0, 0, 0, 0))
            core.paste_rotated_rgba(stage, rig_im, cx + vib_x * 0.35, rig_top + rig_im.size[1] * 0.5 + vib_y * 0.35, angle_deg=bal_tilt * 0.45)
            stage.alpha_composite(Image.fromarray(man_f, "RGBA"))
            seq.append(_clean_alpha_floor(stage))
        d04.append(seq)
    return _mirror_dirs(d04)


def build_360_skateboard_kickflip(skin_samples) -> list[list[Image.Image]]:
    """10f/dir Air-Toss -> Catch -> Skateboard Kickflip (624..703) — canonical barefoot Wheelman + clean boots/toes."""
    low_plates = [
        _soften_rim_glare(_norm(_skin(_key_plate(ORIG_REF / f), skin_samples), target_h=228.0, max_w=264.0, ground_y=320))
        for f in ("lift_low_000.jpg", "lift_low_045.jpg", "lift_low_090.jpg", "lift_low_135.jpg", "lift_low_180.jpg")
    ]
    men_clean, _ = _load_surf_5angles(skin_samples)
    rig_spins = _build_compact_rig3d_360(target_bar_w=172.0, n_frames=10)

    cx = W_C * 0.5
    n_f = 10
    d04 = []
    for d in range(5):
        low_u8 = np.array(low_plates[d])
        man_u8 = np.array(men_clean[d])
        seq = []
        for f in range(n_f):
            stage = Image.new("RGBA", (W_C, H_C), (0, 0, 0, 0))
            if f in (0, 1):
                u = f / 1.0
                mf = _rigid(low_u8, cx, 318.0, deg=0.0, ty=7.0 * u - 4.0, sy=1.0 - 0.07 * u)
                stage.alpha_composite(Image.fromarray(mf, "RGBA"))
            elif f in (2, 3):
                u = (f - 2) / 1.0
                mf = _rigid(man_u8, cx, 232.0, deg=-5.0 * (1.0 - u), ty=14.0 - 44.0 * u)
                rig_im = rig_spins[d][f]
                bar_y = 54.0 + 186.0 * u
                core.paste_rotated_rgba(stage, rig_im, cx, bar_y, angle_deg=(1.0 - u) * 18.0, sx=1.0, sy=max(0.76, abs(math.cos(u * 0.9 * math.pi))))
                stage.alpha_composite(Image.fromarray(mf, "RGBA"))
            elif f in (4, 5, 6, 7):
                u = (f - 4) / 3.0
                hop_dy = -34.0 * math.sin(math.pi * (0.2 + 0.65 * u))
                mf = _rigid(man_u8, cx, 224.0, deg=7.0 * math.sin(2.0 * math.pi * u), ty=hop_dy)
                rig_im = rig_spins[d][f]
                flip_sy = max(0.75, 0.86 + 0.14 * math.cos(2.0 * math.pi * u))
                tilt = 22.0 * math.sin(2.0 * math.pi * u)
                core.paste_rotated_rgba(stage, rig_im, cx, 296.0 + hop_dy, angle_deg=tilt, sx=1.0, sy=flip_sy)
                stage.alpha_composite(Image.fromarray(mf, "RGBA"))
            else:
                u = (f - 8) / 1.0
                drop = (1.0 - u) ** 2 * 12.0
                squash = 1.0 - 0.08 * math.sin(math.pi * (0.3 + 0.5 * u))
                rig_im = rig_spins[d][f]
                rw, _ = rig_im.size
                rig_top = int(round(GY - _rig_bottom_anchor_y(rig_im) - drop))
                mf = _rigid(man_u8, cx, 286.0, deg=4.0 * (1.0 - u), ty=-drop, sy=squash)
                stage.alpha_composite(rig_im, (int(round(cx - rw * 0.5)), rig_top))
                stage.alpha_composite(Image.fromarray(mf, "RGBA"))
            seq.append(_clean_alpha_floor(stage))
        d04.append(seq)
    return _mirror_dirs(d04)


def build_360_backflip(skin_samples) -> list[list[Image.Image]]:
    """8f/dir 360° Acrobatic Backflip (704..767) — 100% BAREFOOT, dark tires, vertical 0°/180° flips."""
    q_bf = _split_2x2(NEW10_REF / "backflip_barefoot_2x2.jpg", keep_main_only=True, alpha_floor=40)
    q_cb = _split_2x2(NEW10_REF / "cannonball_2x2.jpg", keep_main_only=True, alpha_floor=40)
    raw0 = _key_plate(ORIG_REF / "lift_low_000.jpg", keep_main_only=True, alpha_floor=40)
    # 0=sym front tuck, 45=q_bf[0], 90=q_bf[1], 135=q_cb[2] (135° barefoot arch!), 180=q_bf[3] (180° barefoot rear!)
    tucks = [_soften_rim_glare(_norm(_skin(p, skin_samples), target_h=186.0, max_w=240.0, ground_y=276)) for p in [raw0, q_bf[0], q_bf[1], q_cb[2], q_bf[3]]]
    stands = [
        _soften_rim_glare(_norm(_skin(_key_plate(ORIG_REF / f), skin_samples), target_h=236.0, max_w=252.0, ground_y=320))
        for f in ("throw_windup_000.jpg", "throw_windup_045.jpg", "throw_windup_090.jpg", "throw_windup_135.jpg", "throw_windup_180.jpg")
    ]

    cx = W_C * 0.5
    n_f = 8
    d04 = []
    for d in range(5):
        s_u8 = np.array(stands[d])
        t_u8 = np.array(tucks[d])
        seq = []
        for f in range(n_f):
            if f == 0:
                mf = _rigid(s_u8, cx, 314.0, deg=-10.0, ty=5.0, sy=0.90)
            elif f <= 6:
                u = (f - 1) / 5.0
                hop_y = -28.0 * math.sin(math.pi * u)
                if d == 0:
                    # f=4 (u=0.6): -36 - 0.6*240 = -180.0° exact upside-down vertical symmetry!
                    rot_deg = -36.0 - u * 240.0
                    mf = _rigid(t_u8, cx, 198.0, deg=rot_deg, ty=hop_y)
                else:
                    rot_deg = -145.0 + u * 290.0
                    mf = _rigid(t_u8, cx, 192.0, deg=rot_deg, ty=hop_y)
            else:
                mf = _rigid(s_u8, cx, 314.0, deg=7.0, ty=-4.0, sy=0.92)
            seq.append(_clean_alpha_floor(Image.fromarray(mf, "RGBA")))
        d04.append(seq)
    return _mirror_dirs(d04)


def build_360_somersault_cannonball(skin_samples) -> list[list[Image.Image]]:
    """8f/dir Tucked Forward Super Cannonball Roll (768..831)."""
    q = _split_2x2(NEW10_REF / "cannonball_2x2.jpg", keep_main_only=True, alpha_floor=40)
    raw0 = _key_plate(ORIG_REF / "lift_low_000.jpg", keep_main_only=True, alpha_floor=40)
    plates = [_soften_rim_glare(_norm(_skin(p, skin_samples), target_h=196.0, max_w=230.0, ground_y=292)) for p in [raw0] + q]

    cx = W_C * 0.5
    piv_y = 200.0
    n_f = 8
    d04 = []
    for d in range(5):
        u8 = np.array(plates[d])
        seq = []
        for f in range(n_f):
            ph = f / float(n_f)
            hop_y = -26.0 * abs(math.sin(math.pi * ph)) ** 1.15
            rot_deg = -ph * 360.0
            mf = _rigid(u8, cx, piv_y, deg=rot_deg, ty=hop_y)
            seq.append(_clean_alpha_floor(Image.fromarray(mf, "RGBA")))
        d04.append(seq)
    return _mirror_dirs(d04)


def build_360_ninja_bo_kick(skin_samples) -> list[list[Image.Image]]:
    """8f/dir Ninja Master Bo-Staff Twirl & Flying Kick (832..895) — canonical barefoot Wheelman."""
    q = _split_2x2(NEW10_REF / "ninja_kick_2x2.jpg", keep_main_only=True, alpha_floor=42)
    raw0 = _key_plate(NEW10_REF / "ninja_kick.jpg", keep_main_only=True, alpha_floor=42)
    kicks = [_soften_rim_glare(_norm(_skin(p, skin_samples), target_h=232.0, max_w=270.0, ground_y=288)) for p in [raw0] + q]
    wus = [
        _soften_rim_glare(_norm(_skin(_key_plate(ORIG_REF / f), skin_samples), target_h=230.0, max_w=266.0, ground_y=GY))
        for f in ("lift_low_000.jpg", "lift_low_045.jpg", "lift_low_090.jpg", "lift_low_135.jpg", "lift_low_180.jpg")
    ]

    cx = W_C * 0.5
    n_f = 8
    d04 = []
    for d in range(5):
        wu_u8 = np.array(wus[d])
        nk_u8 = np.array(kicks[d])
        seq = []
        for f in range(n_f):
            if f <= 1:
                u = f / 1.0
                mf = _rigid(wu_u8, cx, GY, deg=-7.0 * u, ty=6.0 * u, sy=1.0 - 0.08 * u)
            elif f <= 6:
                u = (f - 2) / 4.0
                hop = -38.0 * math.sin(math.pi * u)
                tx = 12.0 * math.sin(math.pi * u) * (-1.0 if d in (1, 2, 3) else 1.0)
                tilt = -9.0 + 18.0 * u
                mf = _rigid(nk_u8, cx, 205.0, deg=tilt, tx=tx, ty=hop)
                mf = _spin_treads_clean(mf, u * 1.8, 45, 295, d=d)
            else:
                mf = _rigid(wu_u8, cx, GY, deg=5.0, ty=-4.0, sy=0.92)
            seq.append(_clean_alpha_floor(Image.fromarray(mf, "RGBA")))
        d04.append(seq)
    return _mirror_dirs(d04)


# ---------------------------------------------------------------------------
# Atlas Encoding & Audit Contact Sheets
# ---------------------------------------------------------------------------

def _to_160(im360: Image.Image) -> np.ndarray:
    arr360 = np.asarray(im360, dtype=np.uint8)
    scaled = hd.resize_rgba_premul(arr360, OUT_N, OUT_N)
    alpha = scaled[..., 3]
    interior = (alpha >= 228).astype(np.float32)
    rgb_im = Image.fromarray(scaled[..., :3], "RGB").filter(ImageFilter.UnsharpMask(radius=0.65, percent=32, threshold=2))
    sharp = np.asarray(rgb_im, dtype=np.float32)
    orig = scaled[..., :3].astype(np.float32)
    w = interior[..., None]
    out_rgb = np.clip(np.round(orig * (1.0 - w) + sharp * w), 0, 255).astype(np.uint8)
    out_a = np.where(alpha <= 10, 0, np.where(alpha >= 248, 255, alpha)).astype(np.uint8)
    out_rgb[out_a == 0] = 0
    return np.dstack([out_rgb, out_a])


def _unpack_preserved_source() -> list[tuple[int, int, Image.Image]]:
    prev_png = SCRATCH_DIR / "wheelman_dance_160_atlas_prev.png"
    prev_json = SCRATCH_DIR / "wheelman_dance_160_meta_prev.json"
    src_png = prev_png if prev_png.is_file() else ATLAS_PNG
    src_json = prev_json if prev_json.is_file() else META_JSON
    meta = json.loads(src_json.read_text(encoding="utf-8"))
    atlas = np.asarray(Image.open(src_png).convert("RGBA"), dtype=np.uint8)
    src_n = 160
    src_ox, src_oy = -80, 148
    out = []
    for idx, (ox, oy, px, py, w, h) in enumerate(meta["frames"][:496]):
        crop = Image.fromarray(atlas[py:py + h, px:px + w], "RGBA")
        is_ctr = idx >= 400
        if int(meta.get("mw", 0)) <= 136 and OUT_N == 128:
            # Already 128x128: pass through after packing optimization
            cv = Image.new("RGBA", (OUT_N, OUT_N), (0, 0, 0, 0))
            x_p = (OUT_N // 2 - crop.width // 2) if is_ctr else (int(ox) - BASE_OX)
            y_p = (OUT_N // 2 - crop.height // 2) if is_ctr else (BASE_OY - int(oy))
            cv.paste(crop, (x_p, y_p))
            out.append(_tight_frame_from_160(np.asarray(cv, dtype=np.uint8), is_center=is_ctr))
        else:
            cv160 = Image.new("RGBA", (src_n, src_n), (0, 0, 0, 0))
            x_p = (src_n // 2 - crop.width // 2) if is_ctr else (int(ox) - src_ox)
            y_p = (src_n // 2 - crop.height // 2) if is_ctr else (src_oy - int(oy))
            cv160.paste(crop, (x_p, y_p))
            arr128 = hd.resize_rgba_premul(np.asarray(cv160, dtype=np.uint8), OUT_N, OUT_N)
            arr128[arr128[..., 3] <= 10, 3] = 0
            arr128[arr128[..., 3] >= 248, 3] = 255
            out.append(_tight_frame_from_160(arr128, is_center=is_ctr))
    return out


def _tight_frame_from_160(arr160: np.ndarray, is_center: bool = False) -> tuple[int, int, Image.Image]:
    arr160 = arr160.copy()
    arr160[arr160[..., 3] <= 10, 3] = 0
    arr160[arr160[..., 3] >= 248, 3] = 255
    ys, xs = np.nonzero(arr160[..., 3] > 0)
    if len(xs) == 0:
        return (0, 0, Image.new("RGBA", (2, 2), (0, 0, 0, 0)))
    x0 = max(0, int(xs.min()) - 1)
    y0 = max(0, int(ys.min()) - 1)
    x1 = min(OUT_N, int(xs.max()) + 2)
    y1 = min(OUT_N, int(ys.max()) + 2)
    sub = arr160[y0:y1, x0:x1].copy()
    sub[..., :3] = np.clip(((sub[..., :3].astype(np.uint16) + 2) >> 2) << 2, 0, 252).astype(np.uint8)
    fg = sub[..., 3] >= 32
    if not np.any(fg):
        fg = sub[..., 3] > 0
    tr = sub[..., 3] == 0
    if np.any(fg) and np.any(tr):
        dist, (iy, ix) = ndimage.distance_transform_edt(~fg, return_indices=True)
        near = tr & (dist <= 2.0)
        far = tr & (dist > 2.0)
        sub[near, :3] = sub[iy[near], ix[near], :3]
        sub[far, :3] = 0
    cw, ch = x1 - x0, y1 - y0
    if is_center:
        ox, oy = -(cw // 2), ch // 2
    else:
        ox = BASE_OX + x0
        oy = BASE_OY - y0
    return (ox, oy, Image.fromarray(sub, "RGBA"))


def _flatten_bank(
    dirs8: list[list[Image.Image]],
    is_center: bool = False,
    picks: tuple[int, ...] | None = None,
) -> list[tuple[int, int, Image.Image]]:
    out = []
    for d in range(8):
        seq = dirs8[d] if picks is None else [dirs8[d][k] for k in picks]
        for im in seq:
            out.append(_tight_frame_from_160(_to_160(im), is_center=is_center))
    return out


def _save_atlas_and_meta(all_frames: list[tuple[int, int, Image.Image]]) -> None:
    n = len(all_frames)
    atlas_w = 2048
    x, y, row_h = 0, 0, 0
    coords = []
    for _, _, im in all_frames:
        w, h = im.size
        if x + w > atlas_w:
            y += row_h + 1
            x = 0
            row_h = 0
        coords.append((x, y, w, h))
        x += w + 1
        row_h = max(row_h, h)
    atlas_h = y + row_h + 1

    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    meta_frames = []
    max_w, max_h = 0, 0
    for (ox, oy, im), (px, py, w, h) in zip(all_frames, coords):
        atlas.paste(im, (px, py))
        meta_frames.append([int(ox), int(oy), int(px), int(py), int(w), int(h)])
        max_w = max(max_w, w)
        max_h = max(max_h, h)

    atlas.save(ATLAS_PNG, format="PNG", optimize=True)
    meta_obj = {
        "stype": 2,
        "rad": round(math.hypot(OUT_N * 0.5, OUT_N * 0.5), 4),
        "mw": int(max_w),
        "mh": int(max_h),
        "nf": int(n),
        "atlas_wh": [int(atlas_w), int(atlas_h)],
        "frames": meta_frames,
    }
    META_JSON.write_text(json.dumps(meta_obj, separators=(",", ":")), encoding="utf-8")
    print(f"Saved atlas {ATLAS_PNG.name}: {atlas_w}x{atlas_h} ({ATLAS_PNG.stat().st_size} B), nf={n}, max={max_w}x{max_h}")


def _render_canvas160(ox: int, oy: int, im: Image.Image) -> Image.Image:
    c = Image.new("RGBA", (OUT_N, OUT_N), (0, 0, 0, 0))
    x0 = ox - BASE_OX
    y0 = BASE_OY - oy
    c.paste(im, (x0, y0))
    return c


def _write_audit_sheets(banks_named: list[tuple[str, list[tuple[int, int, Image.Image]], int]], out_dir: Path) -> list[Path]:
    out_dir.mkdir(parents=True, exist_ok=True)
    cell = 152
    cols = 10
    picks = [(0, 0), (0, 1), (1, 0), (1, 1), (2, 0), (2, 1), (3, 0), (4, 0), (4, 1), (6, 0)]
    sheets = []
    half = (len(banks_named) + 1) // 2
    for si, chunk in enumerate((banks_named[:half], banks_named[half:])):
        sheet = Image.new("RGB", (cols * cell, len(chunk) * cell), (28, 32, 42))
        dr = ImageDraw.Draw(sheet)
        for ri, (name, bank, fpd) in enumerate(chunk):
            for ci, (d, use_mid) in enumerate(picks):
                fi = d * fpd + ((fpd // 2) if use_mid else 0)
                ox, oy, fim = bank[fi]
                cv = _render_canvas160(ox, oy, fim).resize((cell - 6, cell - 18), Image.LANCZOS)
                tile = Image.new("RGBA", (cell, cell), (36 + 6 * ((ri + ci) % 2), 40, 52, 255))
                tile.alpha_composite(cv, (3, 15))
                sheet.paste(tile.convert("RGB"), (ci * cell, ri * cell))
                dr.text((ci * cell + 4, ri * cell + 2), f"{name} d{d}:k{fi % fpd}", fill=(120, 240, 175))
        p = out_dir / f"audit_360_sheet{si + 1}.png"
        sheet.save(p, optimize=True)
        sheets.append(p)
        print(f"Wrote audit sheet: {p} ({sheet.size[0]}x{sheet.size[1]})")
    return sheets


def _encode_anim_webp_8dirs(bank: list[tuple[int, int, Image.Image]], fpd: int, fps: int) -> list[str]:
    dur_ms = max(40, int(round(1000.0 / fps)))
    uris = []
    for d in range(8):
        frs = [_render_canvas160(*bank[d * fpd + k]).resize((180, 180), Image.LANCZOS) for k in range(fpd)]
        buf = io.BytesIO()
        frs[0].save(
            buf, format="WEBP", save_all=True, append_images=frs[1:],
            duration=dur_ms, loop=0, lossless=False, quality=88, method=4,
        )
        uris.append("data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode("ascii"))
    return uris


def _write_html_preview(banks_info: list[tuple[str, str, list[tuple[int, int, Image.Image]], int, int]]) -> None:
    cards = []
    for idx, (slug, title, bank, fpd, fps) in enumerate(banks_info):
        uris = _encode_anim_webp_8dirs(bank, fpd, fps)
        cards.append({"id": idx, "slug": slug, "title": title, "fpd": fpd, "fps": fps, "dirs": uris})
    payload = json.dumps(cards)
    html = f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Wheelman 360° In-Game Woo Cannon Suite</title>
<style>
  body {{ margin:0; padding:24px; background:#0d1117; color:#e6edf3; font-family:system-ui,-apple-system,sans-serif; }}
  h1 {{ margin:0 0 6px; font-size:22px; color:#ffa657; }}
  .sub {{ color:#8b949e; margin-bottom:16px; font-size:13px; }}
  .ctrl {{ position:sticky; top:10px; z-index:9; background:#161b22; border:1px solid #30363d; border-radius:10px; padding:12px 16px; margin-bottom:18px; display:flex; align-items:center; gap:14px; flex-wrap:wrap; }}
  .grid {{ display:grid; grid-template-columns:repeat(auto-fill, minmax(230px, 1fr)); gap:14px; }}
  .card {{ background:#161b22; border:1px solid #30363d; border-radius:10px; padding:12px; text-align:center; }}
  .card img {{ width:180px; height:180px; image-rendering:pixelated; background:#0b0f14; border-radius:8px; }}
  .title {{ font-weight:700; margin-top:8px; font-size:14px; color:#f0f6fc; }}
  .meta {{ font-size:12px; color:#79c0ff; margin-top:2px; }}
  button {{ background:#238636; color:#fff; border:none; border-radius:6px; padding:6px 12px; cursor:pointer; font-weight:600; }}
</style>
</head>
<body>
<h1>Wheelman 360° Woo Cannon Suite (128x128 Lean HD In-Game Sprites)</h1>
<div class="sub">All 10 animations + Cowboy Rodeo + Clean Hands-Up Kick in full 8-direction 360° inside <code>progs/wheelman_dance.spr32</code></div>
<div class="ctrl">
  <label>Compass View <strong id="dlbl">d=0 (0° Front)</strong>:
    <input id="dslider" type="range" min="0" max="7" value="0" style="vertical-align:middle">
  </label>
  <button id="spinBtn">Auto-Spin 360°: ON</button>
</div>
<div class="grid" id="grid"></div>
<script>
const DATA = {payload};
const DIRS = ["0° Front","45° F-Left","90° Left","135° B-Left","180° Rear","225° B-Right","270° Right","315° F-Right"];
let curD = 0, autoSpin = true;
const grid = document.getElementById("grid");
const imgs = [];
DATA.forEach(c => {{
  const el = document.createElement("div");
  el.className = "card";
  el.innerHTML = `<img alt="${{c.slug}}"><div class="title">${{c.title}}</div><div class="meta">${{c.fpd}}f × 8 dirs · ${{c.fps}} FPS</div>`;
  grid.appendChild(el);
  imgs.push({{img: el.querySelector("img"), c}});
}});
function render() {{
  document.getElementById("dlbl").textContent = `d=${{curD}} (${{DIRS[curD]}})`;
  document.getElementById("dslider").value = curD;
  imgs.forEach(x => x.img.src = x.c.dirs[curD]);
}}
document.getElementById("dslider").addEventListener("input", e => {{ autoSpin = false; document.getElementById("spinBtn").textContent = "Auto-Spin 360°: OFF"; curD = +e.target.value; render(); }});
document.getElementById("spinBtn").addEventListener("click", () => {{ autoSpin = !autoSpin; document.getElementById("spinBtn").textContent = "Auto-Spin 360°: " + (autoSpin ? "ON" : "OFF"); }});
setInterval(() => {{ if (autoSpin) {{ curD = (curD + 1) % 8; render(); }} }}, 950);
render();
</script>
</body>
</html>"""
    OUT_HTML.write_text(html, encoding="utf-8")
    print(f"Wrote preview HTML: {OUT_HTML} ({OUT_HTML.stat().st_size} B)")


def main() -> None:
    if not ATLAS_PNG.is_file() or not META_JSON.is_file():
        raise FileNotFoundError(f"Expected existing 160x160 atlas & meta in {ASSETS_DIR}")

    print("Loading preserved 160x160 base banks & skin calibration...")
    existing = _unpack_preserved_source()
    if len(existing) != 496:
        raise RuntimeError(f"Expected 496 preserved frames, got {len(existing)}")

    skin_samples, _ = core.load_authentic_skin_ref()

    print("Building 360° unified canonical barefoot Wheelman 10-animation suite (lean 128x128 696f)...")
    b_run         = _flatten_bank(build_360_sprint_clean(skin_samples))                                  # 8*5 = 40f (0..39)
    b_surf        = _flatten_bank(build_360_stand_bar_surf(skin_samples), picks=(0, 1, 3, 5, 7))         # 8*5 = 40f (40..79)
    b_hands_clean = _flatten_bank(build_360_hands_up_kick_clean(skin_samples))                           # 8*5 = 40f (128..167)
    b_cowboy      = _flatten_bank(build_360_cowboy_rodeo(skin_samples))                                  # 8*7 = 56f (312..367)
    b_visor       = _flatten_bank(build_360_welding_mask_only(skin_samples), picks=(0, 2, 4, 5, 7))      # 8*5 = 40f (448..487)
    b_weld        = _flatten_bank(build_360_factory_welding(skin_samples), picks=(0, 2, 4, 6, 7))        # 8*5 = 40f (488..527)
    b_skate       = _flatten_bank(build_360_skateboard_kickflip(skin_samples), picks=(0, 2, 4, 5, 7, 8))# 8*6 = 48f (528..575)
    b_backflip    = _flatten_bank(build_360_backflip(skin_samples), picks=(0, 1, 3, 5, 6))               # 8*5 = 40f (576..615)
    b_cannonball  = _flatten_bank(build_360_somersault_cannonball(skin_samples), picks=(0, 2, 4, 5, 7))  # 8*5 = 40f (616..655)
    b_ninja       = _flatten_bank(build_360_ninja_bo_kick(skin_samples), picks=(0, 2, 4, 6, 7))          # 8*5 = 40f (656..695)

    b_dance       = existing[80:128]
    b_spin_to_thr = existing[168:312]
    b_death       = existing[368:400]
    b_above45     = [existing[400 + d * 6 + k] for d in range(8) for k in (0, 2, 4)]  # 24f (400..423)
    b_above90     = [existing[448 + d * 6 + k] for d in range(8) for k in (0, 2, 4)]  # 24f (424..447)

    all_frames = (
        b_run +               # 0..39
        b_surf +              # 40..79   (deduped: Stand & Surf!)
        b_dance +             # 80..127
        b_hands_clean +       # 128..167 (Comedy Wheelie + mm_tank)
        b_spin_to_thr +       # 168..311 (mm_tank)
        b_cowboy +            # 312..367 (Cowboy Rodeo)
        b_death +             # 368..399 (crowd_npcs)
        b_above45 +           # 400..423
        b_above90 +           # 424..447
        b_visor +             # 448..487
        b_weld +              # 488..527
        b_skate +             # 528..575
        b_backflip +          # 576..615
        b_cannonball +        # 616..655
        b_ninja               # 656..695
    )
    assert len(all_frames) == 696, f"Expected 696 frames, got {len(all_frames)}"

    _save_atlas_and_meta(all_frames)

    audit_banks = [
        ("1.Visor",      b_visor,       5),
        ("2.FactoryWld", b_weld,        5),
        ("3.SkateFlip",  b_skate,       6),
        ("4.Backflip",   b_backflip,    5),
        ("5.Cannonball", b_cannonball,  5),
        ("6.NinjaKick",  b_ninja,       5),
        ("7.Rodeo",      b_cowboy,      7),
        ("8.StandSurf",  b_surf,        5),
        ("9.Wheelie",    b_hands_clean, 5),
        ("10.Sprint",    b_run,         5),
    ]
    _write_audit_sheets(audit_banks, SCRATCH_DIR)

    preview_info = [
        ("welding_mask_only",   "1 · Welding Mask Only (Visor Peek-a-Boo)", b_visor,       5, 10),
        ("factory_welding",     "2 · Welding Factory Torch & Sparks",       b_weld,        5, 12),
        ("skateboard_kickflip", "3 · Air-Toss -> Catch -> Kickflip!",       b_skate,       6, 14),
        ("bar_backflip",        "4 · 360° Acrobatic Backflip",              b_backflip,    5, 14),
        ("somersault_roll",     "5 · Tucked Forward Super Cannonball",      b_cannonball,  5, 15),
        ("ninja_bo_kick",       "6 · Ninja Master Bo-Staff Flying Kick",    b_ninja,       5, 14),
        ("cowboy_rodeo",        "7 · Cowboy Rodeo on Mega Man",             b_cowboy,      7, 14),
        ("stand_bar_surf",      "8 · True-Scale Stand & Surf · Fast Wheels",b_surf,        5, 15),
        ("hands_up_kick_clean", "9 · Comedy Wheelie Hands-Up & Kick",       b_hands_clean, 5, 14),
        ("run_sprint",          "10 · Sprint w/ Mega Man (All 8 Angles)",   b_run,         5, 14),
    ]
    _write_html_preview(preview_info)


if __name__ == "__main__":
    main()
