"""Build Lean 1.5x HD Naked Fast-Driving progs/wheelman.spr32 Atlas & Meta for zz_wewcannon.pk3.

Enhances the original Woo Cannon projectile (216x153 = 1.5x resolution / 2.25x pixel
density of original 144x102, paired with WC_SCALE = 0.6945) directly from full-res studio
plates in source/mm_tools/ref/ (ZERO pants — keeps authentic bare naked Wheelman!):
  - Removes `idle` (old 0..7) and `fire-wheels` (old 136..167) completely!
  - Driving Fast 8 smooth frames/dir (0..63) + Screaming 4f/dir (64..95) + TurboWheel 4f/dir (144..175)
  - Above90 3f/dir (96..119), Below90 3f/dir (120..143), Above45 3f/dir (176..199)
  - Lean 200f + 2px edge bleed + unbiased 6-bit RGB packing (~2.9 MiB pk3 zip, ~9.7 MiB VRAM)

Outputs:
  - source/mm_tools/wew_cannon/assets/wheelman_hd_atlas.png
  - source/mm_tools/wew_cannon/assets/wheelman_hd_meta.json
  - <scratch>/audit_proj_hd.png

    python3.13 source/mm_tools/wew_cannon/build_wheelman_proj_hd.py
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
from scipy import ndimage

HERE = Path(__file__).resolve().parent
MM_TOOLS = HERE.parent
MOD_DIR = MM_TOOLS.parent.parent
if str(MM_TOOLS) not in sys.path:
    sys.path.insert(0, str(MM_TOOLS))

import build_wheelman_sprite as bws
import wheelman_boom360 as b360
import wheelman_fx as fx
import wheelman_stunts as stunts

ASSETS_DIR = HERE / "assets"
ATLAS_PNG = ASSETS_DIR / "wheelman_hd_atlas.png"
META_JSON = ASSETS_DIR / "wheelman_hd_meta.json"
SCRATCH_DIR = Path(r"C:\Users\qxdc\.gemini\antigravity\brain\b6d81259-b951-4afd-9268-f10db80115b2\scratch")

HD_W, HD_H = 216, 153       # Exact 1.5x of original 144x102 SPR_CANVAS (WC_SCALE = 0.6945)
HD_GROUND = 138             # Exact 1.5x of SPR_GROUND=92
BASE_OX = -(HD_W // 2)      # -108
BASE_OY = HD_GROUND         # 138


def _enhance_hd_frame(im_rgba: Image.Image) -> Image.Image:
    """Upscale/place onto WIDE_CANVAS (480x340), resize cleanly with Lanczos to 288x204,
    apply vivid crisp un-murked tone & interior unsharp clarity without halos."""
    if im_rgba.size == bws.WIDE_CANVAS:
        wide = im_rgba
    else:
        wide = Image.new("RGBA", bws.WIDE_CANVAS, (0, 0, 0, 0))
        ox_w = (bws.WIDE_CANVAS[0] - im_rgba.width) // 2
        oy_w = bws.WIDE_GROUND - bws.GROUND
        wide.alpha_composite(im_rgba, (ox_w, oy_w))

    # Premultiplied Lanczos downsample 480x340 -> 288x204
    arr = np.asarray(wide.convert("RGBA"), dtype=np.float32)
    a = arr[..., 3:4] / 255.0
    pm = np.dstack([arr[..., :3] * a, arr[..., 3]])
    pm_im = Image.fromarray(np.clip(pm, 0, 255).astype(np.uint8), "RGBA").resize((HD_W, HD_H), Image.LANCZOS)
    pma = np.asarray(pm_im, dtype=np.float32)
    wa = pma[..., 3:4] / 255.0
    rgb = np.where(wa > 1e-4, pma[..., :3] / np.maximum(wa, 1e-4), 0.0)
    rgb = np.clip(rgb, 0, 255).astype(np.uint8)
    alpha_u8 = np.clip(pma[..., 3], 0, 255).astype(np.uint8)
    alpha_u8[alpha_u8 < 10] = 0

    # Rich HD contrast & natural punchy brightness (fixes murky 0.50x original dimness!)
    rgb_im = Image.fromarray(rgb, "RGB")
    rgb_im = ImageEnhance.Contrast(rgb_im).enhance(1.12)
    rgb_im = ImageEnhance.Brightness(rgb_im).enhance(0.84)
    rgb_im = ImageEnhance.Color(rgb_im).enhance(1.06)
    sharp_arr = np.asarray(rgb_im.filter(ImageFilter.UnsharpMask(radius=0.80, percent=38, threshold=2)), dtype=np.float32)
    base_arr = np.asarray(rgb_im, dtype=np.float32)
    interior = (alpha_u8 >= 225).astype(np.float32)[..., None]
    out_rgb = np.clip(np.round(base_arr * (1.0 - interior) + sharp_arr * interior), 0, 255).astype(np.uint8)
    out_rgb[alpha_u8 == 0] = 0
    return Image.fromarray(np.dstack([out_rgb, alpha_u8]), "RGBA")


def _tight_crop_and_bleed(im: Image.Image, is_center: bool = False) -> tuple[int, int, Image.Image]:
    rgba = np.asarray(im.convert("RGBA"), dtype=np.uint8).copy()
    rgba[rgba[..., 3] <= 10, 3] = 0
    rgba[rgba[..., 3] >= 248, 3] = 255
    h, w = rgba.shape[:2]
    ys, xs = np.nonzero(rgba[..., 3] > 0)
    if len(xs) == 0:
        return (-1, 1, Image.new("RGBA", (2, 2), (0, 0, 0, 0)))
    x0 = max(0, int(xs.min()) - 1)
    y0 = max(0, int(ys.min()) - 1)
    x1 = min(w, int(xs.max()) + 2)
    y1 = min(h, int(ys.max()) + 2)
    sub = rgba[y0:y1, x0:x1].copy()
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
    cw, ch = sub.shape[1], sub.shape[0]
    if is_center:
        ox, oy = -(cw // 2), ch // 2
    else:
        ox, oy = BASE_OX + x0, BASE_OY - y0
    return ox, oy, Image.fromarray(sub, "RGBA")


def _save_atlas(frames_packed: list[tuple[int, int, Image.Image]]) -> None:
    atlas_w = 2048
    x, y, row_h = 0, 0, 0
    coords = []
    for _, _, im in frames_packed:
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
    mw, mh = 0, 0
    for (ox, oy, im), (px, py, w, h) in zip(frames_packed, coords):
        atlas.paste(im, (px, py))
        meta_frames.append([int(ox), int(oy), int(px), int(py), int(w), int(h)])
        mw, mh = max(mw, w), max(mh, h)

    ASSETS_DIR.mkdir(parents=True, exist_ok=True)
    atlas.save(ATLAS_PNG, format="PNG", optimize=True)
    meta_obj = {
        "stype": 2,
        "rad": round(0.5 * math.hypot(mw, mh), 4),
        "mw": int(mw),
        "mh": int(mh),
        "nf": int(len(frames_packed)),
        "atlas_wh": [int(atlas_w), int(atlas_h)],
        "frames": meta_frames,
    }
    META_JSON.write_text(json.dumps(meta_obj, separators=(",", ":")), encoding="utf-8")
    print(f"Saved {ATLAS_PNG.name}: {atlas_w}x{atlas_h} ({ATLAS_PNG.stat().st_size} B), nf={len(frames_packed)}, max={mw}x{mh}")


def _render_turbo_wheelie_frame(base_roll_im: Image.Image, d: int, ph: float) -> Image.Image:
    """Clean, artifact-free HD Turbo Wheelie bounce & rock built from intact HD Driving plates
    (no torn wheel masks, no crescent slices, no detached shadows)."""
    W, H = base_roll_im.size
    t = 2.0 * math.pi * ph
    hop = -11.0 * abs(math.sin(t))
    sign_s = -1.0 if d in (1, 2, 3) else 1.0
    rock = 10.5 * math.sin(t) * sign_s
    # Smooth rigid hop + rock around wheel axle pivot
    out = base_roll_im.rotate(rock, resample=Image.BICUBIC, center=(W * 0.5, bws.GROUND - 12.0))
    return out.transform((W, H), Image.AFFINE, (1, 0, 0, 0, 1, -hop), resample=Image.BICUBIC)


def main() -> None:
    print("[1/4] Building 8 naked 360° HD master views (zero pants!)...")
    master_views, ref_skin = bws.build_master_8_views()
    norm_views = [bws.place_view_on_canvas(im, ws, d) for d, (im, ws) in enumerate(master_views)]

    print("[2/4] Building HD overhead (+90°/+45°) & below (-90°) pitch views...")
    vert_raw = fx.build_vertical_pitch_views(
        bws.VIEWS_DIR, ref_skin, bws.key_studio_magenta, bws.inpaint_region_with_surrounding_skin,
        bws.calibrate_skin_to_ref, bws.rot_ell_grid,
    )
    vert_norm = {pk: fx.normalize_vertical_view(im, pk, bws.CANVAS) for pk, im in vert_raw.items()}

    roll_grid, scream_grid = [], []
    for d in range(8):
        base_im, c_specs = norm_views[d]
        d_r, d_s = [], []
        for k in range(12):
            ph = k / 12.0
            r_im = bws.animate_wheelman_frame(base_im, d, ph, c_specs, mode="roll")
            d_r.append(r_im)
            s_im = fx.apply_scream_face_and_body(r_im, d, ph, c_specs, ground_y=bws.GROUND, intensity=1.10, sound_waves=True)
            d_s.append(s_im)
        roll_grid.append(d_r)
        scream_grid.append(d_s)

    vert_dict_12 = {
        pk: [fx.animate_vertical_pitch_frame(vert_norm[pk], pk, k / 12.0, scream=False) for k in range(12)]
        for pk in ("above90", "above45", "below90")
    }
    above45_8dir_3 = fx.build_above45_8dir_roll(
        bws.VIEWS_DIR, ref_skin, bws.key_studio_magenta, bws.inpaint_region_with_surrounding_skin,
        bws.calibrate_skin_to_ref, bws.rot_ell_grid, vert_dict_12["above45"], bws.CANVAS,
    )
    parts_360 = b360.extract_all_360_parts(norm_views, scream_grid, vert_norm)
    stunt_kit = stunts.extract_stunt_sprite_kit(norm_views, vert_norm, parts_360)

    print("[3/4] Packing 200 lean 216x153 (1.5x HD) frames (NO idle, NO fire-wheels)...")
    # Lean 200-frame HD contract (matches wcannon.qc / triple_wheeled.qc):
    #   0..63    (64) : Driving Fast HD   (0 + d*8 + k, k=0..7)
    #   64..95   (32) : Screaming Air HD  (64 + d*4 + k, k=0..3)
    #   96..119  (24) : Above90 HD        (96 + d*3 + k, centered)
    #   120..143 (24) : Below90 HD        (120 + d*3 + k)
    #   144..175 (32) : TurboWheel HD     (144 + d*4 + k)
    #   176..199 (24) : Above45 HD        (176 + d*3 + k, centered)
    raw_frames: list[tuple[Image.Image, bool]] = []

    for d in range(8):
        for k in (0, 1, 3, 4, 6, 7, 9, 10):
            raw_frames.append((roll_grid[d][k], False))
    for d in range(8):
        for idx_s in (0, 3, 6, 9):
            raw_frames.append((scream_grid[d][idx_s], False))
    for d in range(8):
        for k in range(3):
            raw_frames.append((vert_dict_12["above90"][k * 4].rotate(-d * 45.0, resample=Image.BICUBIC, expand=False), True))
    for d in range(8):
        for k in range(3):
            raw_frames.append((vert_dict_12["below90"][k * 4].rotate(+d * 45.0, resample=Image.BICUBIC, expand=False), False))
    for d in range(8):
        for k in range(4):
            raw_frames.append((_render_turbo_wheelie_frame(roll_grid[d][k * 3], d, (k + 1) / 4.0), False))
    for d in range(8):
        for k in range(3):
            raw_frames.append((above45_8dir_3[d][k], True))

    assert len(raw_frames) == 200
    packed = [_tight_crop_and_bleed(_enhance_hd_frame(im), is_center=ctr) for im, ctr in raw_frames]
    _save_atlas(packed)

    print("[4/4] Writing HD audit contact sheet...")
    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)
    cw, ch = 220, 175
    rows_spec = [
        ("DriveFast(f0)",  0,   8, 0),
        ("DriveFast(f4)",  0,   8, 4),
        ("Screaming(f0)",  64,  4, 0),
        ("TurboWheel(k1)", 144, 4, 1),
        ("Above90(f0)",    96,  3, 0),
        ("Above45(f0)",    176, 3, 0),
    ]
    sheet = Image.new("RGB", (cw * 8, ch * len(rows_spec)), (22, 26, 34))
    dr = ImageDraw.Draw(sheet)
    for ri, (lbl, base, fpd, kf) in enumerate(rows_spec):
        for d in range(8):
            ox, oy, fim = packed[base + d * fpd + kf]
            c = Image.new("RGBA", (HD_W, HD_H), (0, 0, 0, 0))
            if base in (96, 176):
                c.paste(fim, (HD_W // 2 - fim.width // 2, HD_H // 2 - fim.height // 2))
            else:
                c.paste(fim, (ox - BASE_OX, BASE_OY - oy))
            tile = Image.new("RGBA", (cw, ch), (30 + 6 * ((ri + d) % 2), 34, 44, 255))
            thumb = c.resize((cw - 8, int(round((cw - 8) * HD_H / HD_W))), Image.LANCZOS)
            tile.alpha_composite(thumb, (4, 18))
            sheet.paste(tile.convert("RGB"), (d * cw, ri * ch))
            dr.text((d * cw + 6, ri * ch + 2), f"{lbl} d{d}", fill=(120, 240, 175))
    ap = SCRATCH_DIR / "audit_proj_hd.png"
    sheet.save(ap, optimize=True)
    print(f"Wrote HD audit sheet: {ap} ({sheet.size[0]}x{sheet.size[1]})")


if __name__ == "__main__":
    main()
