"""Deterministically build progs/will_player.spr32 (5-elevation 16-direction HD sprite).

Frame layout (used by will_dozer.qc):
  Pitch ring p in {0=Eye(0), 1=Above(+26), 2=Steep(+54), 3=TopDown(+82), 4=Below(-24)},
  base = p * 112:
    base + 0..15   : Idle standing pose (16 azimuths, 22.5 deg steps: 0=front, 4=left, 8=back, 12=right)
    base + 16..111 : Articulated 6-frame walk cycle per dir (base + 16 + d*6 + f, f in 0..5)
  560 .. 575       : 16-frame clean spinning power-up / transformation sequence (no glow)

Reads source/mm_tools/will_dozer/ref/will_turn_00.png .. will_turn_15.png.
"""
from __future__ import annotations

import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

HERE = Path(__file__).resolve().parent
REF_DIR = HERE / "ref"
OUT_SPR = HERE / "assets" / "progs" / "will_player.spr32"

SPR_W = 112
SPR_H = 180
GROUND_Y_REF = 398.0
REF_H = 420.0
SCALE_TO_SPR = SPR_H / REF_H
RUN_FRAMES = 6
RING_STRIDE = 16 + 16 * RUN_FRAMES  # 112 frames per elevation ring
TRANSFORM_FRAMES = 16


def _sample_bilinear(arr: np.ndarray, sx: np.ndarray, sy: np.ndarray) -> np.ndarray:
    """Bilinear sample RGBA float32 array cleanly with transparent border clamping."""
    h, w, _ = arr.shape
    x0 = np.floor(sx).astype(np.int32)
    y0 = np.floor(sy).astype(np.int32)
    fx = (sx - x0)[..., None]
    fy = (sy - y0)[..., None]

    valid = (sx >= 0.0) & (sx <= (w - 1.0)) & (sy >= 0.0) & (sy <= (h - 1.0))
    x0c = np.clip(x0, 0, w - 1)
    y0c = np.clip(y0, 0, h - 1)
    x1c = np.clip(x0 + 1, 0, w - 1)
    y1c = np.clip(y0 + 1, 0, h - 1)

    c00 = arr[y0c, x0c]
    c10 = arr[y0c, x1c]
    c01 = arr[y1c, x0c]
    c11 = arr[y1c, x1c]
    out = (
        c00 * (1.0 - fx) * (1.0 - fy)
        + c10 * fx * (1.0 - fy)
        + c01 * (1.0 - fx) * fy
        + c11 * fx * fy
    )
    out[~valid] = 0.0
    return out


def _project_elevation(im: Image.Image, pitch_deg: float) -> Image.Image:
    """Smooth pinhole-free 3D cylindrical elevation warp preserving head, torso & shoes."""
    if abs(pitch_deg) < 1.0:
        return im
    arr = np.array(im, dtype=np.float32)
    h, w, _ = arr.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    # Smooth normalized vertical coordinate u in [0=feet .. 1=top of head]
    anchor_y = h * 0.94
    u = np.clip((anchor_y - yy) / (h * 0.89), 0.0, 1.35)
    nx = (xx - w * 0.5) / (w * 0.34)
    cyl = np.maximum(0.0, 1.0 - np.minimum(1.0, nx * nx * 0.65))

    if pitch_deg > 42.0:
        # Steep Above (+54 deg): heavy vertical foreshortening, crown & broad shoulders dominate
        scale_v = 0.56
        u_src = np.power(np.clip(u / scale_v, 0.0, 1.45), 0.86)
        sy = anchor_y - u_src * (h * 0.89) - 9.0 * cyl * np.clip(u, 0.20, 1.0)
        sx = w * 0.5 + (xx - w * 0.5) / (1.0 + 0.24 * np.clip(u - 0.30, -0.2, 0.85))
        shade = 0.84 + 0.20 * np.clip(u, 0.0, 1.0)
    elif pitch_deg > 0:
        # Above (+26 deg looking down): upper body expands slightly closer, lower legs foreshorten
        scale_v = 0.81
        u_src = np.power(np.clip(u / scale_v, 0.0, 1.4), 0.93)
        sy = anchor_y - u_src * (h * 0.89) - 4.0 * cyl * np.clip(u, 0.25, 1.0)
        sx = w * 0.5 + (xx - w * 0.5) / (1.0 + 0.12 * np.clip(u - 0.35, -0.2, 0.8))
        shade = 0.90 + 0.14 * np.clip(u, 0.0, 1.0)
    else:
        # Below (-24 deg looking up): legs & boots loom large, torso tapers cleanly up, chin stays sharp.
        scale_v = 0.84
        u_src = np.power(np.clip(u / scale_v, 0.0, 1.4), 1.08)
        sy = anchor_y - u_src * (h * 0.89) + 3.5 * cyl * np.clip(u, 0.15, 0.95)
        sx = w * 0.5 + (xx - w * 0.5) / (1.0 - 0.11 * np.clip(u - 0.30, -0.2, 0.8))
        shade = 0.86 + 0.15 * (1.0 - np.clip(u, 0.0, 1.0))

    warped = _sample_bilinear(arr, sx, sy)
    warped[:, :, :3] = np.clip(warped[:, :, :3] * shade[:, :, None], 0.0, 255.0)
    return Image.fromarray(np.rint(warped).astype(np.uint8), mode="RGBA")


def _extract_swatch(im: Image.Image, x0f: float, x1f: float, y0f: float, y1f: float) -> tuple[int, int, int]:
    """Sample median opaque RGB from a normalized box of an input RGBA image."""
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape
    sub = arr[int(h * y0f):max(int(h * y0f) + 1, int(h * y1f)), int(w * x0f):max(int(w * x0f) + 1, int(w * x1f))]
    ok = sub[:, :, 3] > 180
    if not np.any(ok):
        return (120, 110, 95)
    vals = sub[ok][:, :3]
    med = np.median(vals, axis=0)
    return (int(med[0]), int(med[1]), int(med[2]))


def _make_topdown_frame(turn_imgs: list[Image.Image], dir_idx: int, phase_idx: int | None) -> Image.Image:
    """Synthesize a crisp 82-deg top-down overhead view of Will for azimuth dir_idx and optional walk phase.

    Viewer looks down from overhead: dir_idx=0 points Will facing bottom of screen (+Y screen forward),
    dir_idx=8 faces top of screen, dir_idx=4/12 face right/left matching billboarded camera azimuth.
    """
    canvas = Image.new("RGBA", (SPR_W, SPR_H), (0, 0, 0, 0))
    arr_out = np.zeros((SPR_H, SPR_W, 4), dtype=np.float32)

    hair_col = _extract_swatch(turn_imgs[8], 0.42, 0.58, 0.04, 0.11)
    skin_col = _extract_swatch(turn_imgs[0], 0.44, 0.56, 0.10, 0.17)
    shirt_im = turn_imgs[dir_idx]
    shirt_arr = np.array(shirt_im, dtype=np.float32)
    pants_col = _extract_swatch(turn_imgs[0], 0.36, 0.64, 0.62, 0.80)
    shoe_col = _extract_swatch(turn_imgs[0], 0.34, 0.66, 0.89, 0.96)

    # Azimuth relative to screen: viewer sits overhead offset toward the direction camera is looking FROM.
    # For eye-dir d: 0=facing viewer (nose toward bottom of card), 8=facing away (nose toward top).
    ang = 2.0 * math.pi * (dir_idx / 16.0)
    # Screen facing unit vector (fx, fy): d=0 -> (0, +1) down; d=4 -> (+1, 0) right; d=8 -> (0, -1) up
    fx, fy = math.sin(ang), math.cos(ang)
    rx, ry = math.cos(ang), -math.sin(ang)  # Will's lateral (right-to-left shoulder axis)

    stride = 0.0
    arm_sw = 0.0
    if phase_idx is not None:
        theta = 2.0 * math.pi * (phase_idx / float(RUN_FRAMES))
        stride = math.sin(theta)
        arm_sw = math.sin(theta + math.pi)

    cx, cy = SPR_W * 0.5, SPR_H * 0.58
    yy, xx = np.mgrid[0:SPR_H, 0:SPR_W].astype(np.float32)
    dx = xx - cx
    dy = yy - cy
    # Local body-aligned coordinates: u_lat across shoulders, u_fwd along forward facing
    u_lat = dx * rx + dy * ry
    u_fwd = dx * fx + dy * fy

    def paint_ellipse(lat0: float, fwd0: float, r_lat: float, r_fwd: float, col: tuple[int, int, int], shade_fn=None):
        dl = (u_lat - lat0) / max(1.0, r_lat)
        df = (u_fwd - fwd0) / max(1.0, r_fwd)
        r2 = dl * dl + df * df
        cov = np.clip((1.0 - r2) * 3.8, 0.0, 1.0)
        m = cov > 0.01
        if not np.any(m):
            return
        sh = 1.0 - 0.18 * np.clip(r2[m], 0.0, 1.0)
        if shade_fn is not None:
            sh *= shade_fn(u_lat[m], u_fwd[m])
        a = cov[m]
        for ch in range(3):
            arr_out[m, ch] = arr_out[m, ch] * (1.0 - a) + col[ch] * sh * a
        arr_out[m, 3] = np.clip(arr_out[m, 3] + a * 255.0 * (1.0 - arr_out[m, 3] / 255.0), 0.0, 255.0)

    # 1. Shoes / Cargo feet poking ahead/behind during walk stride
    for side_s, st_dir in ((-1.0, stride), (1.0, -stride)):
        f_foot = 6.0 + st_dir * 16.0
        l_foot = side_s * 10.5
        paint_ellipse(l_foot, f_foot, 6.2, 10.2, shoe_col)
        paint_ellipse(l_foot, f_foot - st_dir * 3.5, 7.2, 8.0, pants_col)

    # 2. Cargo waist / hips seen slightly from behind/top edge
    paint_ellipse(0.0, -2.5, 19.5, 13.5, pants_col)

    # 3. Torso & Plaid Shoulders sampled cleanly from matching angle photo shirt band
    # Blend shirt fabric swatch with slight vertical drape & woven plaid micro-grid
    shirt_base = _extract_swatch(shirt_im, 0.32, 0.68, 0.22, 0.45)
    for side_s, a_dir in ((-1.0, arm_sw), (1.0, -arm_sw)):
        # Short sleeves + swinging forearms & hands
        paint_ellipse(side_s * 23.0, a_dir * 11.0, 6.5, 9.0, skin_col)
        paint_ellipse(side_s * 21.5, a_dir * 6.5, 8.8, 10.5, shirt_base)

    # Broad plaid shoulders + chest/back
    def plaid_shade(ul, uf):
        grid = 0.94 + 0.06 * np.cos(ul * 1.1) * np.cos(uf * 1.1)
        return grid
    paint_ellipse(0.0, 0.0, 23.5, 15.5, shirt_base, shade_fn=plaid_shade)

    # 4. Head: forehead/nose/goatee rim peeking slightly toward u_fwd > 0 + dark curly hair crown
    paint_ellipse(0.0, 5.5, 10.0, 9.5, skin_col)
    paint_ellipse(0.0, 0.5, 11.4, 12.6, hair_col)

    # Also sample subtle directional shading across the overhead crown
    res = Image.fromarray(np.clip(np.rint(arr_out), 0, 255).astype(np.uint8), mode="RGBA")
    return res


def _warp_leg_scissors(arr: np.ndarray, hip_y: int, stride: float, lift: float, is_side: float, right_side: bool) -> Image.Image:
    """Smoothly shear/lift a leg slice from hip_y down without harsh horizontal or vertical tears."""
    h, w, _ = arr.shape
    sub = arr[hip_y:, :].astype(np.float32)
    lh = sub.shape[0]
    yy, xx = np.mgrid[0:lh, 0:w].astype(np.float32)
    t = np.clip(yy / max(1.0, float(lh - 1)), 0.0, 1.0)

    # Forward/back swing in pixels along X (large on side views, subtle sway on front/back)
    dx = stride * (3.5 + 11.5 * is_side) * t
    # Knee bend lifts foot off floor proportional to upward leg phase
    dy = -lift * (7.0 + 3.0 * (1.0 - is_side)) * (0.25 + 0.75 * t)

    sx = xx - dx
    sy = yy - dy
    res = _sample_bilinear(sub, sx, sy)

    # Clean smooth mask when on front/back views so only one trouser leg moves at a time
    if is_side < 0.75:
        mid_x = w * 0.5
        blend_w = 5.0 + 18.0 * is_side
        if right_side:
            w_lr = np.clip((xx - (mid_x - blend_w)) / (2.0 * blend_w), 0.0, 1.0)
        else:
            w_lr = np.clip(((mid_x + blend_w) - xx) / (2.0 * blend_w), 0.0, 1.0)
        res[:, :, 3] *= w_lr

    # Keep top 8px of hip opaque behind shirt hem so pelvis joins torso without any gap
    top_fade = np.clip((yy + 2.0) / 5.0, 0.25, 1.0)
    res[:, :, 3] *= top_fade
    return Image.fromarray(np.rint(res).astype(np.uint8), mode="RGBA")


def make_run_frame(base: Image.Image, dir_idx: int, phase_idx: int) -> Image.Image:
    """Create a lively, silhouette-preserving walk frame with true leg/arm stride across all 16 angles."""
    arr = np.array(base, dtype=np.uint8)
    h, w, _ = arr.shape
    theta = 2.0 * math.pi * (phase_idx / float(RUN_FRAMES))
    stride = math.sin(theta)
    stride_opp = -stride
    lift_l = max(0.0, math.sin(theta + 0.35))
    lift_r = max(0.0, math.sin(theta + math.pi + 0.35))
    bob = abs(math.cos(theta))

    ang = 2.0 * math.pi * (dir_idx / 16.0)
    is_side = abs(math.sin(ang))
    side_sign = 1.0 if math.sin(ang) >= 0.0 else -1.0

    hip_y = int(round(h * 0.54))
    sh_y = int(round(h * 0.25))
    waist_y = int(round(h * 0.59))
    mid_x = w // 2

    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    # --- Smooth Scissor Legs (no vertical slice holes on side views!) ---
    if is_side >= 0.55:
        # On side/3-quarter views, narrow trouser profile lets back leg (dimmer) & front leg alternate cleanly
        leg_back = _warp_leg_scissors(arr, hip_y, stride_opp * 0.95, lift_r, is_side, right_side=True)
        # Slightly shade rear leg for crisp leg-crossing readability
        lb_arr = np.array(leg_back, dtype=np.float32)
        lb_arr[:, :, :3] *= 0.82
        leg_back = Image.fromarray(lb_arr.astype(np.uint8), mode="RGBA")
        leg_front = _warp_leg_scissors(arr, hip_y, stride * 0.95, lift_l, is_side, right_side=False)
        canvas.paste(leg_back, (0, hip_y), leg_back)
        canvas.paste(leg_front, (0, hip_y), leg_front)
    else:
        leg_l = _warp_leg_scissors(arr, hip_y, stride * 0.7, lift_l, is_side, right_side=False)
        leg_r = _warp_leg_scissors(arr, hip_y, stride_opp * 0.7, lift_r, is_side, right_side=True)
        if stride < 0:
            canvas.paste(leg_l, (0, hip_y), leg_l)
            canvas.paste(leg_r, (0, hip_y), leg_r)
        else:
            canvas.paste(leg_r, (0, hip_y), leg_r)
            canvas.paste(leg_l, (0, hip_y), leg_l)

    # --- Upper Body & Smoothly Deformed Arm Swing (NEVER detaches shirt front/back!) ---
    upper_f = arr[:waist_y, :].astype(np.float32)
    uh, uw, _ = upper_f.shape
    yy, xx = np.mgrid[0:uh, 0:uw].astype(np.float32)
    arm_t = np.clip((yy - sh_y) / max(1.0, float(waist_y - sh_y)), 0.0, 1.0)

    if is_side < 0.55:
        # Front / back / shallow 3-quarter: left & right outer columns are outer arms
        off_l = np.clip((mid_x - w * 0.21 - xx) / 8.0, 0.0, 1.0) * arm_t
        off_r = np.clip((xx - (mid_x + w * 0.21)) / 8.0, 0.0, 1.0) * arm_t
        dy_arm = stride * 5.0 * off_l + stride_opp * 5.0 * off_r
        dx_arm = -stride * 2.5 * off_l + stride_opp * 2.5 * off_r
    else:
        # Side / deep 3-quarter: subtle smooth swing localized on near-side arm center without cutting shirt contours!
        arm_cx = mid_x + side_sign * (w * 0.03)
        dist_arm = np.exp(-(((xx - arm_cx) / (w * 0.14)) ** 2)) * np.exp(-(((yy - h * 0.42) / (h * 0.14)) ** 2))
        # Also detect warm skin forearm tones (R > B + 18) inside lower arm region so sleeve+hand swing crisply
        skin_w = np.clip((upper_f[:, :, 0] - upper_f[:, :, 2] - 12.0) / 24.0, 0.0, 1.0) * arm_t
        w_arm = np.clip(np.maximum(dist_arm * 0.75, skin_w), 0.0, 1.0) * arm_t
        dx_arm = stride_opp * 8.0 * w_arm * arm_t
        dy_arm = -abs(stride_opp) * 2.5 * w_arm * arm_t

    upper_warped = _sample_bilinear(upper_f, xx - dx_arm, yy - dy_arm)
    # Keep shirt hem solid over hip join, tapering softly only at bottom 4px
    hip_overlap = np.clip((yy - (hip_y + 4)) / 6.0, 0.0, 1.0)
    upper_warped[:, :, 3] *= (1.0 - 0.65 * hip_overlap * (1.0 - np.clip(arm_t, 0.0, 0.35)))

    torso_im = Image.fromarray(np.rint(upper_warped).astype(np.uint8), mode="RGBA")
    lean_deg = stride * 2.8 * (0.35 + 0.65 * is_side)
    torso_rot = torso_im.rotate(lean_deg, resample=Image.Resampling.BILINEAR, center=(mid_x, hip_y - 4))

    bob_y = -int(round(bob * 4.5))
    canvas.paste(torso_rot, (0, bob_y), torso_rot)
    return canvas


def make_transform_frame(turn_imgs: list[Image.Image], step_idx: int) -> Image.Image:
    """Clean spinning power-up / transformation frame with ZERO glow or halo."""
    d = step_idx % 16
    t = step_idx / float(TRANSFORM_FRAMES)
    hover = int(round(-5.0 * (0.5 + 0.5 * math.sin(2.0 * math.pi * t))))
    im = turn_imgs[d]
    out = Image.new("RGBA", (SPR_W, SPR_H), (0, 0, 0, 0))
    out.paste(im, (0, hover), im)
    return out


def build_sprite(out_path: Path = OUT_SPR) -> Path:
    frames: list[tuple[Image.Image, int, int]] = []
    oy = int(round(GROUND_Y_REF * SCALE_TO_SPR))
    ox = -(SPR_W // 2)

    turn_imgs: list[Image.Image] = []
    for d in range(16):
        im = Image.open(REF_DIR / f"will_turn_{d:02d}.png").convert("RGBA").resize((SPR_W, SPR_H), Image.Resampling.LANCZOS)
        r, g, b, a = im.split()
        rgb = Image.merge("RGB", (r, g, b))
        rgb = ImageEnhance.Brightness(rgb).enhance(0.86)
        rgb = ImageEnhance.Contrast(rgb).enhance(1.07)
        r2, g2, b2 = rgb.split()
        turn_imgs.append(Image.merge("RGBA", (r2, g2, b2, a)))

    # Pitch Rings:
    #   0 = Eye (0 deg), 1 = Above (+26 deg), 2 = Steep-Above (+54 deg),
    #   3 = Top-Down (+82 deg), 4 = Below (-24 deg)
    elev_pitches = (0.0, 26.0, 54.0, 82.0, -24.0)
    top_oy = SPR_H // 2
    for pitch_deg in elev_pitches:
        if pitch_deg > 75.0:
            for d in range(16):
                frames.append((_make_topdown_frame(turn_imgs, d, None), ox, top_oy))
            for d in range(16):
                for k in range(RUN_FRAMES):
                    frames.append((_make_topdown_frame(turn_imgs, d, k), ox, top_oy))
            continue

        elev_idles = [_project_elevation(im, pitch_deg) for im in turn_imgs]
        for im in elev_idles:
            frames.append((im, ox, oy))
        for d, im_eye in enumerate(turn_imgs):
            for k in range(RUN_FRAMES):
                rf = make_run_frame(im_eye, d, k)
                rf_elev = _project_elevation(rf, pitch_deg)
                frames.append((rf_elev, ox, oy))

    # Transformation & clean powerup spin frames (560..575)
    for k in range(TRANSFORM_FRAMES):
        frames.append((make_transform_frame(turn_imgs, k), ox, oy))

    # Use SPR_VP_PARALLEL (type=2) so elevated and +82 deg top-down sprite rings face the camera cleanly
    rad = math.sqrt((SPR_W / 2.0) ** 2 + SPR_H ** 2)
    chunks = [b"IDSP" + struct.pack("<iifiiifi", 32, 2, rad, SPR_W, SPR_H, len(frames), 0.0, 0)]
    for im, f_ox, f_oy in frames:
        chunks.append(struct.pack("<iiiii", 0, f_ox, f_oy, SPR_W, SPR_H))
        chunks.append(im.tobytes())

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_bytes(b"".join(chunks))
    return out_path


if __name__ == "__main__":
    p = build_sprite()
    print(f"Built {p} ({p.stat().st_size / 1e6:.2f} MB)")
