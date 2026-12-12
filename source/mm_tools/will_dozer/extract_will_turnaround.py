"""Extract, studio-key, and normalize 16 directional turnaround PNGs of Will.

Reads extracted video frames from scratch and writes 16 clean, floor-aligned RGBA
cutouts to:
  source/mm_tools/will_dozer/ref/will_turn_00.png .. will_turn_15.png
"""
from __future__ import annotations

from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
REF_DIR = HERE / "ref"
SCRATCH_FRAMES = Path(
    r"C:\Users\heh\.gemini\antigravity\brain\bac6c54c-3092-415f-826f-a8de40dd2516\scratch\will_frames"
)

OUT_W, OUT_H = 260, 420
TOP_Y = 18
GROUND_Y = 398


def key_studio_white(rgb: np.ndarray) -> np.ndarray:
    """Flood-fill studio backdrop, remove trapped arm/leg gaps and floor shadow."""
    h, w, _ = rgb.shape
    r = rgb[:, :, 0].astype(np.float32)
    g = rgb[:, :, 1].astype(np.float32)
    b = rgb[:, :, 2].astype(np.float32)

    max_c = np.maximum(np.maximum(r, g), b)
    min_c = np.minimum(np.minimum(r, g), b)
    sat = max_c - min_c
    luma = 0.299 * r + 0.587 * g + 0.114 * b

    y_grid = np.broadcast_to(np.arange(h)[:, None], (h, w))
    x_grid = np.broadcast_to(np.arange(w)[None, :], (h, w))

    # Primary white studio backdrop
    bg_cand = (luma >= 234.0) & (sat <= 16.0)
    # Soft gray studio floor shadow near feet (y >= 88% height)
    shadow_band = (y_grid >= int(h * 0.88)) & (luma >= 182.0) & (sat <= 16.0)
    bg_cand = bg_cand | shadow_band

    # Flood fill from all 4 borders
    bg = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if bg_cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))
    for y in range(1, h - 1):
        for x in (0, w - 1):
            if bg_cand[y, x] and not bg[y, x]:
                bg[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and bg_cand[ny, nx]:
                bg[ny, nx] = True
                q.append((ny, nx))

    # Also remove enclosed pure-white gaps trapped between arms/torso and between legs/shoes
    # Exclude the small white undershirt V-neck region around upper chest (y 14%..24%, x 42%..58%)
    neck_zone = (
        (y_grid >= int(h * 0.13)) & (y_grid <= int(h * 0.24))
        & (x_grid >= int(w * 0.41)) & (x_grid <= int(w * 0.59))
    )
    hole_cand = (luma >= 240.0) & (sat <= 12.0) & (~bg) & (~neck_zone)
    # Expand holes slightly into adjacent bright backdrop fringes
    hole_seeds = np.argwhere(hole_cand)
    for sy, sx in hole_seeds:
        if bg[sy, sx]:
            continue
        # Only remove connected components with at least 12 pixels (avoids tiny specular glints)
        comp = [(int(sy), int(sx))]
        bg[sy, sx] = True
        idx = 0
        while idx < len(comp):
            cy, cx = comp[idx]
            idx += 1
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < h and 0 <= nx < w and not bg[ny, nx] and bg_cand[ny, nx] and not neck_zone[ny, nx]:
                    bg[ny, nx] = True
                    comp.append((ny, nx))
        if len(comp) < 12:
            for cy, cx in comp:
                bg[cy, cx] = False

    alpha = np.where(bg, 0.0, 255.0).astype(np.float32)

    # Anti-aliased border feather + spill suppression against white halos
    fg = ~bg
    pad = np.pad(bg, 1, mode="constant", constant_values=True)
    adj_bg = fg & (pad[:-2, 1:-1] | pad[2:, 1:-1] | pad[1:-1, :-2] | pad[1:-1, 2:])
    edge_ramp = np.clip((242.0 - luma) / 42.0, 0.12, 1.0)
    alpha = np.where(adj_bg & (sat < 22.0) & (luma > 196.0), edge_ramp * 255.0, alpha)

    # Darken bright neutral edge fringe slightly so no bright white outline shows in-game
    defringe = adj_bg & (sat < 22.0) & (luma > 196.0)
    rgb_out = rgb.astype(np.float32)
    for c in range(3):
        rgb_out[:, :, c] = np.where(defringe, rgb_out[:, :, c] * 0.78, rgb_out[:, :, c])

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(rgb_out, 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(np.round(alpha), 0, 255).astype(np.uint8)
    return rgba


def normalize_cutout(rgba: np.ndarray) -> Image.Image:
    alpha = rgba[:, :, 3]
    ys, xs = np.where(alpha > 24)
    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    crop = Image.fromarray(rgba[y0 : y1 + 1, x0 : x1 + 1], mode="RGBA")
    cw, ch = crop.size
    target_h = GROUND_Y - TOP_Y
    scale = target_h / float(ch)
    nw = max(1, int(round(cw * scale)))
    resized = crop.resize((nw, target_h), Image.Resampling.LANCZOS)

    ra = np.array(resized)[:, :, 3]
    upper_mask = ra[: int(target_h * 0.65), :] > 32
    _, uxs = np.where(upper_mask)
    cx = float(np.mean(uxs)) if len(uxs) else nw * 0.5

    canvas = Image.new("RGBA", (OUT_W, OUT_H), (0, 0, 0, 0))
    paste_x = int(round(OUT_W * 0.5 - cx))
    canvas.paste(resized, (paste_x, TOP_Y), resized)
    return canvas


def main() -> None:
    REF_DIR.mkdir(parents=True, exist_ok=True)
    total_frames = 145
    step = (total_frames - 1) / 16.0
    sheet = Image.new("RGBA", (OUT_W * 4, OUT_H * 4), (40, 44, 52, 255))
    for d in range(16):
        f_idx = int(round(d * step)) + 1
        src = SCRATCH_FRAMES / f"f_{f_idx:03d}.png"
        rgb = np.array(Image.open(src).convert("RGB"))
        rgba = key_studio_white(rgb)
        norm = normalize_cutout(rgba)
        out_path = REF_DIR / f"will_turn_{d:02d}.png"
        norm.save(out_path, optimize=True)
        sheet.paste(norm, ((d % 4) * OUT_W, (d // 4) * OUT_H), norm)
    sheet_path = SCRATCH_FRAMES.parent / "will_16dir_sheet.png"
    sheet.save(sheet_path)
    print(f"Updated 16-dir cutouts and contact sheet: {sheet_path}")


if __name__ == "__main__":
    main()
