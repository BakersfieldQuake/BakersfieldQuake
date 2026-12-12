"""Deterministically build progs/will_player.spr32 (16-direction HD sprite).

Frame layout (used by will_dozer.qc):
  0 .. 15   : Idle standing pose for compass dirs 0..15 (22.5 deg steps, 0=front, 4=left, 8=back, 12=right)
  16 .. 111 : Animated run cycle (6 frames per dir: 16 + d*6 + f, f in 0..5)

Reads source/mm_tools/will_dozer/ref/will_turn_00.png .. will_turn_15.png.
"""
from __future__ import annotations

import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageEnhance

HERE = Path(__file__).resolve().parent
REF_DIR = HERE / "ref"
OUT_SPR = HERE / "assets" / "progs" / "will_player.spr32"

SPR_W = 100
SPR_H = 160
GROUND_Y_REF = 398.0
REF_H = 420.0
SCALE_TO_SPR = SPR_H / REF_H
RUN_FRAMES = 6


def make_run_frame(base: Image.Image, dir_idx: int, phase_idx: int) -> Image.Image:
    """Create a lively stride + torso-bob run frame from a directional cutout."""
    arr = np.array(base, dtype=np.uint8)
    h, w, _ = arr.shape
    theta = 2.0 * math.pi * (phase_idx / float(RUN_FRAMES))
    stride = math.sin(theta)         # -1 .. +1
    bob = abs(math.cos(theta))       # 0 .. 1

    # View-dependent stride projection: front/back views pump knees vertically; side views swing horizontally
    ang = 2.0 * math.pi * (dir_idx / 16.0)
    side_factor = math.sin(ang)      # +/-1 on side views, 0 on front/back
    front_factor = math.cos(ang)     # +/-1 on front/back

    hip_y = int(round(h * 0.54))
    mid_x = w // 2

    out = np.zeros_like(arr)

    # Lower half (legs): split left vs right screen halves so legs alternate stride
    leg_l = Image.fromarray(arr[hip_y:, :mid_x], mode="RGBA")
    leg_r = Image.fromarray(arr[hip_y:, mid_x:], mode="RGBA")

    dx_l = int(round(stride * 7.0 * abs(side_factor)))
    dx_r = -dx_l
    dy_l = int(round(max(0.0, stride) * -5.0 - max(0.0, -stride) * 2.0 * abs(front_factor)))
    dy_r = int(round(max(0.0, -stride) * -5.0 - max(0.0, stride) * 2.0 * abs(front_factor)))

    leg_canvas = Image.new("RGBA", (w, h - hip_y), (0, 0, 0, 0))
    leg_canvas.paste(leg_l, (dx_l, max(-4, dy_l)), leg_l)
    leg_canvas.paste(leg_r, (mid_x + dx_r, max(-4, dy_r)), leg_r)

    # Upper body: slight cheerful bounce & slight shoulder lean
    torso = Image.fromarray(arr[:hip_y + 4, :], mode="RGBA")
    lean_deg = stride * 2.4 * (0.4 + 0.6 * abs(side_factor))
    torso_rot = torso.rotate(lean_deg, resample=Image.Resampling.BILINEAR, center=(mid_x, hip_y))
    bob_y = -int(round(bob * 4.5))

    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.paste(leg_canvas, (0, hip_y), leg_canvas)
    canvas.paste(torso_rot, (0, bob_y), torso_rot)
    return canvas


def build_sprite(out_path: Path = OUT_SPR) -> Path:
    frames: list[tuple[Image.Image, int, int]] = []
    oy = int(round(GROUND_Y_REF * SCALE_TO_SPR))
    ox = -(SPR_W // 2)

    turn_imgs = []
    for d in range(16):
        im = Image.open(REF_DIR / f"will_turn_{d:02d}.png").convert("RGBA").resize((SPR_W, SPR_H), Image.Resampling.LANCZOS)
        # Gentle highlight balance for Zircon's bright outdoor lighting while preserving alpha
        r, g, b, a = im.split()
        rgb = Image.merge("RGB", (r, g, b))
        rgb = ImageEnhance.Brightness(rgb).enhance(0.84)
        rgb = ImageEnhance.Contrast(rgb).enhance(1.06)
        r2, g2, b2 = rgb.split()
        turn_imgs.append(Image.merge("RGBA", (r2, g2, b2, a)))

    # 0..15: Idle
    for im in turn_imgs:
        frames.append((im, ox, oy))

    # 16..111: 6-frame run cycle per direction
    for d, im in enumerate(turn_imgs):
        for k in range(RUN_FRAMES):
            rf = make_run_frame(im, d, k)
            frames.append((rf, ox, oy))

    rad = math.sqrt((SPR_W / 2.0) ** 2 + SPR_H ** 2)
    chunks = [b"IDSP" + struct.pack("<iifiiifi", 32, 0, rad, SPR_W, SPR_H, len(frames), 0.0, 0)]
    for im, fx, fy in frames:
        w, h = im.size
        chunks.append(struct.pack("<i", 0) + struct.pack("<iiii", fx, fy, w, h) + im.tobytes())

    out_path.parent.mkdir(parents=True, exist_ok=True)
    blob = b"".join(chunks)
    out_path.write_bytes(blob)
    print(f"Wrote {out_path} ({len(frames)} frames, {len(blob) / 1e6:.2f} MB)")
    return out_path


if __name__ == "__main__":
    build_sprite()
