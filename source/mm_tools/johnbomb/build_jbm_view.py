"""THE JOHN BOMB: the held model, built from the user's ten AI videos the way THE DISK and the Milky Gun are (keyed
video frames on one card MD3, the frame picked per tick through .skin files).

Three complete sets are built for a vote (docs/johnbomb_vote/). Every set has:
  raise   the hand coming up with the head when it is picked up (synthetic: the rest frame swung in from below)
  rest    a subtle hold, played there and back
  tricks  2-3 fidgets that start and end on the rest pose
  ignite  the left hand lights the wick (spray-can business first); "lit" marks the frame the wick catches
  hold    lit and held, there and back, until fire is let go
  throw   the throw; "release" is the frame the head leaves the hand (the game spawns the real one there)

The two AIs framed their clips differently (Gemini: one gloved hand and a bomb-shell head on grey; Grok: the head in
the right hand and a hairspray can in the left, on white). Each set lives on one "canvas" (g = Gemini 1280x720,
k = Grok 1280x704); clips from the other family are scaled and colour-matched onto it, and pose jumps are bridged
with optical-flow morphs or smear frames. Low-res Grok clips are registered onto k0's still with an ECC affine.

python3 build_jbm_view.py [--work DIR] [--sets A,B,C] [--game DIR] [--qc-out FILE] [--skip-build] [--test]
"""
import argparse
import functools
import json
import os
import sys
from multiprocessing import Pool

import cv2
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
MM = os.path.abspath(os.path.join(HERE, ".."))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, MM)
sys.path.insert(0, HERE)
import disk_anim as da  # noqa: E402
import jbm_key as jk  # noqa: E402

WORK = os.path.join(REPO, "build", "johnbomb")

# ---------------------------------------------------------------- canvases and registration
NATIVE = {"g": (1280, 720), "k": (1280, 704)}       # what each family's clips are registered onto
# The canvases grow by this much, limbs extruded along their own slope (extend_limbs), so an arm that leaves the video
# at the left or the bottom carries on until it is off the screen (a diagonal forearm drops below the screen first).
K_LEFT, K_BOTTOM = 520, 200
G_LEFT, G_BOTTOM = 360, 60
CANVAS = {"g": (1280 + G_LEFT, 720 + G_BOTTOM), "k": (1280 + K_LEFT, 704 + K_BOTTOM)}
FAMILY = {"g1": "g", "g2": "g", "g3": "g", "k0": "k", "k1": "k", "k2": "k", "k3": "k", "k4": "k", "crowd": "k"}
# ECC affines (inverse map: canvas -> keyed frame) of each clip's first frame onto its family's reference still
# (k0 / g1 frame 0), measured with tools/reg.py: the 736x400 Grok clips are 1280x696 after upscaling and sit ~5 px off.
REG = {
    "k1": [[1.0, 0.0, 0.0084], [-0.0001, 0.9999, 0.0904]],
    "k2": [[1.0012, -0.0014, 0.0636], [-0.0007, 0.9981, -4.8469]],
    "k3": [[1.0012, -0.0016, 0.1614], [-0.0007, 0.9981, -4.8517]],
    "k4": [[1.0011, -0.0015, 0.1193], [-0.0007, 0.9981, -4.8100]],
    "g2": [[1.0007, 0.0022, -2.3555], [-0.0014, 1.0006, -0.3317]],
    "g3": [[1.0011, 0.0037, -4.1489], [-0.0048, 1.0007, 3.3242]],
}
# the crowd clip on the k canvas (forward map): its lit bomb-head lands where k3's lit head is, bigger, the arm running
# off the right edge
CROWD_XF = (1.36, 1.36, 112.0, 17.0)     # sx, sy, tx, ty: canvas = crowd * s + t
# Grok frames on the Gemini canvas (forward map): a Grok hand is ~1.28x a Gemini one; anchored bottom-right
K2G = 0.90


def fwd_affine(sx, sy, tx, ty):
    return np.float32([[sx, 0, tx], [0, sy, ty]])


def k2g_affine():
    wk, hk = NATIVE["k"]
    wg, hg = CANVAS["g"]
    return fwd_affine(K2G, K2G, wg - wk * K2G + 10, hg - hk * K2G + 8)


def warp_rgba(rgba, m, size, inverse=False):
    f = rgba.astype(np.float32)
    a = f[..., 3:4] / 255.0
    pm = np.dstack([f[..., :3] * a, f[..., 3:4]])
    flags = cv2.INTER_LINEAR | (cv2.WARP_INVERSE_MAP if inverse else 0)
    w = cv2.warpAffine(pm, np.float32(m), size, flags=flags, borderMode=cv2.BORDER_CONSTANT, borderValue=(0, 0, 0, 0))
    al = np.clip(w[..., 3], 0, 255)
    rgb = np.clip(w[..., :3] / np.maximum(al[..., None] / 255.0, 1e-4), 0, 255)
    a8 = np.round(al).astype(np.uint8)
    c8 = np.round(rgb).astype(np.uint8)
    c8[a8 == 0] = 0
    return np.dstack([c8, a8])


def arm_only(rgba):
    """Only blobs that run off the bottom or the right edge (the hands after the head has flown)."""
    h, w = rgba.shape[:2]
    a = rgba[..., 3]
    m = (a > 70).astype(np.uint8)
    n, lbl, _, _ = cv2.connectedComponentsWithStats(m, 8)
    ids = np.unique(np.concatenate([lbl[-3:, :].ravel(), lbl[h // 4:, -3:].ravel(), lbl[h // 2:, :3].ravel()]))
    ids = ids[ids != 0]
    keep = np.isin(lbl, ids).astype(np.uint8)
    keep = cv2.dilate(keep, np.ones((5, 5), np.uint8))
    out = rgba.copy()
    out[..., 3] = np.round(a * cv2.GaussianBlur(keep.astype(np.float32), (5, 5), 1.0)).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


def right_hand_only(rgba):
    """Keep only the right hand + John's head; drop the left hand + hairspray can before firing."""
    h, w = rgba.shape[:2]
    a = rgba[..., 3]
    m = (a > 60).astype(np.uint8)
    n, lbl, stats, cen = cv2.connectedComponentsWithStats(m, 8)
    keep_ids = []
    for k in range(1, n):
        area = stats[k, cv2.CC_STAT_AREA]
        if area < 400:
            continue
        x0, x1 = stats[k, cv2.CC_STAT_LEFT], stats[k, cv2.CC_STAT_LEFT] + stats[k, cv2.CC_STAT_WIDTH]
        cx = cen[k][0]
        if x1 >= int(w * 0.68) or cx >= w * 0.52:
            keep_ids.append(k)
    keep = np.isin(lbl, keep_ids).astype(np.uint8)
    keep = cv2.dilate(keep, np.ones((5, 5), np.uint8))
    out = rgba.copy()
    out[..., 3] = np.round(a * cv2.GaussianBlur(keep.astype(np.float32), (5, 5), 1.0)).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


def left_arm_only(rgba):
    """Keep only the left arm + can (complement of right_hand_only) for smooth entry on fire."""
    h, w = rgba.shape[:2]
    a = rgba[..., 3]
    m = (a > 60).astype(np.uint8)
    n, lbl, stats, cen = cv2.connectedComponentsWithStats(m, 8)
    keep_ids = []
    for k in range(1, n):
        area = stats[k, cv2.CC_STAT_AREA]
        if area < 400:
            continue
        x1 = stats[k, cv2.CC_STAT_LEFT] + stats[k, cv2.CC_STAT_WIDTH]
        cx = cen[k][0]
        if x1 < int(w * 0.68) and cx < w * 0.52:
            keep_ids.append(k)
    keep = np.isin(lbl, keep_ids).astype(np.uint8)
    keep = cv2.dilate(keep, np.ones((5, 5), np.uint8))
    out = rgba.copy()
    out[..., 3] = np.round(a * cv2.GaussianBlur(keep.astype(np.float32), (5, 5), 1.0)).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


# ---------------------------------------------------------------- colour matching across the two AIs
@functools.lru_cache(maxsize=16)
def lab_stats(v, i):
    rgba = jk.keyed(WORK, v, i)
    m = rgba[..., 3] > 160
    lab = cv2.cvtColor(rgba[..., :3], cv2.COLOR_RGB2LAB).astype(np.float32)
    px = lab[m]
    return px.mean(axis=0), px.std(axis=0) + 1e-3


MATCH = {
    # (source video) -> (its reference frame, the target set's reference frame, strength)
    ("k0", "g"): (("k0", 0), ("g1", 0), 0.75),
    ("k3", "g"): (("k3", 124), ("g3", 198), 0.75),
    ("crowd", "k"): (("crowd", 12), ("k3", 120), 0.65),
}


def colour_match(rgba, v, fam):
    key = (v, fam)
    if key not in MATCH:
        return rgba
    (sv, si), (tv, ti), k = MATCH[key]
    ms, ss = lab_stats(sv, si)
    mt, st = lab_stats(tv, ti)
    lab = cv2.cvtColor(rgba[..., :3], cv2.COLOR_RGB2LAB).astype(np.float32)
    # gentler on contrast than on the mean, so faces don't flatten
    scale = 1.0 + (st / ss - 1.0) * 0.5
    out = (lab - ms) * scale + mt
    lab = lab * (1 - k) + out * k
    rgb = cv2.cvtColor(np.clip(lab, 0, 255).astype(np.uint8), cv2.COLOR_LAB2RGB)
    res = rgba.copy()
    res[..., :3] = rgb
    res[res[..., 3] == 0, :3] = 0
    return res


def _extrude_rows(rgba, n_rows):
    """Continue every limb that runs out of the bottom of the frame n_rows further down, along its own slope (the
    Grok clips stop at the wrists; in game the forearms must reach the bottom of the screen)."""
    h, w = rgba.shape[:2]
    a = rgba[..., 3]
    out = np.zeros((h + n_rows, w, 4), np.uint8)
    out[:h] = rgba
    band = 36
    m = (a[h - band:] > 90).astype(np.uint8)
    n, lbl, stats, _ = cv2.connectedComponentsWithStats(m, 8)
    if n <= 1:
        return out
    # the last few rows, averaged (premultiplied) so one noisy row doesn't streak
    f = rgba[h - 6:].astype(np.float32)
    al = f[..., 3:4] / 255.0
    pm = (f[..., :3] * al).mean(axis=0)
    am = f[..., 3].mean(axis=0)
    src_rgb = np.where(am[:, None] > 1, pm / np.maximum(am[:, None] / 255.0, 1e-3), 0)
    slope = np.zeros(w, np.float32)
    inblob = np.zeros(w, bool)
    for b in range(1, n):
        cols_bottom = np.nonzero(lbl[-1] == b)[0]
        rows = np.nonzero((lbl == b).any(axis=1))[0]
        if len(cols_bottom) == 0 or len(rows) < band // 2:
            continue
        top_r = rows.min()
        cols_top = np.nonzero(lbl[top_r] == b)[0]
        if len(cols_top) == 0:
            continue
        s = (cols_bottom.mean() - cols_top.mean()) / float(band - 1 - top_r)
        if stats[b, cv2.CC_STAT_AREA] < 400:
            continue
        slope[cols_bottom.min():cols_bottom.max() + 1] = np.clip(s, -1.6, 1.6)
        inblob[cols_bottom.min():cols_bottom.max() + 1] = True
    xs = np.arange(w, dtype=np.float32)
    # across each limb: a little round shading, so an extruded forearm reads as an arm and not a flat strip
    across = np.ones(w, np.float32)
    for b in range(1, n):
        cb = np.nonzero(lbl[-1] == b)[0]
        if len(cb) > 4:
            t = (cb - cb.min()) / float(max(1, cb.max() - cb.min()))
            across[cb] = 0.78 + 0.22 * np.sin(np.pi * t)
    for k in range(1, n_rows + 1):
        # where each column of the new row comes from in the last row: back along the limb's slope
        # (the slope of the source column, approximated by this column's)
        sx = xs - slope * k
        sx_i = np.clip(np.round(sx).astype(np.int32), 0, w - 1)
        valid = (sx >= 0) & (sx <= w - 1) & inblob[sx_i]
        ramp = min(1.0, k / 40.0)
        shade = 1.0 - 0.22 * (k / float(n_rows))
        ac = 1.0 - (1.0 - across[sx_i]) * ramp
        row_a = np.where(valid, am[sx_i], 0)
        row_c = src_rgb[sx_i] * (shade * ac)[:, None]
        out[h + k - 1, :, :3] = np.clip(np.round(row_c), 0, 255).astype(np.uint8)
        out[h + k - 1, :, 3] = np.clip(np.round(row_a), 0, 255).astype(np.uint8)
    # smooth vertical transition across the join row so there is no horizontal seam
    ext = out[h - 6:].astype(np.float32)
    ext = cv2.GaussianBlur(ext, (1, 7), 0, sigmaY=1.6)
    out[h - 2:] = np.clip(np.round(ext[4:]), 0, 255).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


def extend_limbs(rgba, left, bottom):
    """Grow the canvas by `left` columns (limbs running out of the left edge continue leftwards) and `bottom` rows
    (limbs running out of the bottom continue downwards)."""
    # left: transpose so the left edge becomes the bottom, extrude, transpose back
    t = np.ascontiguousarray(np.flipud(np.transpose(rgba, (1, 0, 2))))      # left column -> bottom row
    t = _extrude_rows(t, left)
    wide = np.ascontiguousarray(np.transpose(np.flipud(t), (1, 0, 2)))
    return _extrude_rows(wide, bottom)


def crowd_floor(rgba):
    """The crowd clip: the ladder and the floor shadow that touch the arm are light and grey; the arm, the glove
    and the straps are not. Below the head, drop light grey pixels and anything left that is not the arm."""
    h, w = rgba.shape[:2]
    hsv = cv2.cvtColor(rgba[..., :3], cv2.COLOR_RGB2HSV)
    y0 = int(h * 0.52)
    pale = (hsv[..., 2] > 120) & (hsv[..., 1] < 55)
    pale[:y0] = False
    out = rgba.copy()
    a = out[..., 3].astype(np.float32)
    a[pale] = 0
    m = (a > 90).astype(np.uint8)
    n, lbl, stats, _ = cv2.connectedComponentsWithStats(m, 8)
    big = np.zeros(n, bool)
    big[1:] = stats[1:, cv2.CC_STAT_AREA] >= 20000
    keep = cv2.dilate(big[lbl].astype(np.uint8), np.ones((5, 5), np.uint8)).astype(np.float32)
    keep = cv2.GaussianBlur(keep, (5, 5), 1.0)
    out[..., 3] = np.round(a * keep).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


def pad_bottom_gap(rgba, look=14):
    """The 736x400 Grok clips, upscaled and registered, end a few rows short of the canvas bottom: copy the last
    filled row down so the limbs still touch the bottom edge (and extend_limbs can carry them on)."""
    h = rgba.shape[0]
    a = rgba[..., 3]
    counts = (a[h - look:] > 60).sum(axis=1)
    if counts.max() == 0:
        return rgba
    # the last complete row: a registered low-res frame's final row is often only partly covered (one arm, not both)
    ref = float(np.median(counts[: look // 2]))
    full = np.nonzero(counts >= 0.95 * ref)[0]
    last = h - look + int(full.max()) if len(full) else h - 1
    if last >= h - 1:
        return rgba
    out = rgba.copy()
    out[last + 1:] = out[last]
    return out


def smoke_feather(rgba, px=150):
    """Smoke and flame that rise out of the top of the video fade over a long ramp instead of ending in a flat line.
    Everything bright or grey in that band fades (smoke, flame, spray); dark solid things (hair, the shell, the wick,
    a glove) only get a short fade."""
    out = rgba.copy()
    n = min(px, out.shape[0])
    ramp = (np.arange(n, dtype=np.float32) / n) ** 1.2
    band = out[:n].astype(np.float32)
    a = band[..., 3]
    lum = band[..., :3].mean(axis=2)
    sat = band[..., :3].max(axis=2) - band[..., :3].min(axis=2)
    smoky = np.clip((lum - 165.0) / 50.0, 0, 1)                  # very bright: flame, white smoke
    smoky = np.maximum(smoky, np.clip((235.0 - a) / 120.0, 0, 1))  # see-through: wisps
    # only what actually rises out of the top of the frame (a plume touching the top edge); a can or a head that
    # merely sits high in the frame stays solid
    m = (out[..., 3] > 20).astype(np.uint8)
    cnt, lbl = cv2.connectedComponents(m, connectivity=8)
    top_ids = np.unique(lbl[:3])
    top_ids = top_ids[top_ids != 0]
    plume = np.isin(lbl[:n], top_ids).astype(np.float32)
    k = 1 - smoky * plume * (1 - ramp[:, None])
    out[:n, :, 3] = np.round(a * k).astype(np.uint8)
    return top_feather(out, 18)


def defringe(rgba):
    """Hair and glove edges keyed off a white backdrop keep a pale rim: choke the matte a touch and darken the
    see-through edge pixels toward the inside colour."""
    a = rgba[..., 3].astype(np.float32)
    er = cv2.erode(a, np.ones((3, 3), np.uint8)).astype(np.float32)
    a2 = a * (0.55 + 0.45 * er / 255.0)
    edge = np.clip((230.0 - a) / 200.0, 0, 1)[..., None]
    rgb = rgba[..., :3].astype(np.float32)
    lum = rgb.mean(axis=2, keepdims=True)
    pale = np.clip((lum - 120) / 100.0, 0, 1)
    rgb = rgb * (1 - 0.35 * edge * pale)
    out = rgba.copy()
    out[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
    out[..., 3] = np.clip(np.round(a2), 0, 255).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


def top_feather(rgba, px=22):
    """Smoke and wick tips that leave the top of the video fade out instead of ending in a hard line."""
    out = rgba.copy()
    ramp = np.clip(np.arange(px, dtype=np.float32) / px, 0, 1) ** 1.5
    out[:px, :, 3] = np.round(out[:px, :, 3].astype(np.float32) * ramp[:, None]).astype(np.uint8)
    return out


# source frames whose can highlight still keys see-through: the clean neighbour stands in
BAD_FRAMES = {"k3": {1: 0, 2: 0, 3: 4, 8: 9}}

# videos (and from which frame) where flame and smoke rise out of the top
SMOKE_FROM = {"g3": 170, "k3": 100, "k4": 55, "crowd": 0}


@functools.lru_cache(maxsize=160)
def canvas_frame(v, i, fam, keep):
    """Keyed frame i of video v on canvas fam."""
    rgba = jk.keyed(WORK, v, BAD_FRAMES.get(v, {}).get(i, i))
    nat = FAMILY[v]
    size = NATIVE[nat]
    if v in REG:
        rgba = warp_rgba(rgba, REG[v], size, inverse=True)
        rgba = pad_bottom_gap(rgba)
    elif v == "crowd":
        rgba = warp_rgba(crowd_floor(rgba), fwd_affine(*CROWD_XF), size)
    elif rgba.shape[1] != size[0] or rgba.shape[0] != size[1]:
        rgba = warp_rgba(rgba, np.eye(2, 3), size)
    # the long fade is for smoke only: elsewhere it ate the silver can balanced high on the head
    smoky = v in SMOKE_FROM and i >= SMOKE_FROM[v]
    rgba = defringe(smoke_feather(rgba) if smoky else top_feather(rgba, 18))
    if keep == "arm":
        rgba = arm_only(rgba)
    elif keep == "right":
        rgba = right_hand_only(rgba)
    elif keep == "left":
        rgba = left_arm_only(rgba)
    if fam != nat:
        rgba = warp_rgba(rgba, k2g_affine(), NATIVE[fam])
    if fam == "k":
        rgba = extend_limbs(rgba, K_LEFT, K_BOTTOM)
    else:
        rgba = extend_limbs(rgba, G_LEFT, G_BOTTOM)
    rgba = colour_match(rgba, v, fam)
    return rgba


# ---------------------------------------------------------------- clip specs
def rng(a, b, step=1.0):
    n = int(round(abs(b - a) / step)) + 1
    return list(np.linspace(a, b, n))


def S(v, positions, keep="all"):
    return ("src", v, [float(p) for p in positions], keep)


def M(n):
    return ("morph", n)


def SM(n):
    return ("smear", n)


def W(n, dx, dy, rot, pivot):
    return ("whip", n, dx, dy, rot, pivot)


ease = da.ease_positions

SETS = {
    "A": dict(
        title="Bomb Shell", fam="g",
        blurb="The Gemini take: John's head in a black bomb shell, one gloved hand. Side-eyes and a wave while you "
              "wait; hairspray whips the hair up, the steel lighter lights the fuse, and it is bowled underhand like the "
              "bowling-ball head it is. Classic orange fire, 14 cans, a blue tornado, paper money.",
        rest=dict(segs=[S("g1", rng(0, 46, 2))], fps=12.0, note="g1 f0-46 at half rate, there and back"),
        tricks=[
            dict(name="Eyes Up", fps=24.0, play="pingpong", back=1.4,
                 segs=[S("g1", [0]), M(5), S("g2", rng(36, 100, 1.3))],
                 note="glides into g2 f36: eyes roll up to the fuse and back"),
            dict(name="Hey Buddy", fps=24.0, play="once",
                 segs=[S("g1", [0]), M(4), S("g2", rng(118, 196, 1.3)), M(6), S("g1", [0])],
                 note="g2 f118-196: the left hand reaches in and waves; settles to rest"),
        ],
        ignite=dict(segs=[S("g1", [0]), M(3), S("g3", rng(6, 120, 3)), S("g3", rng(122, 198, 2))], fps=48.0,
                    lit=("g3", 186.0),
                    note="g3 f6-120 at 6x (the can comes up, the hair whips up), f122-198 at 4x (the steel lighter, the "
                         "fuse catches at f186)"),
        hold=dict(segs=[S("g3", rng(198, 206))], fps=16.0, note="g3 f198-206 there and back: the fuse fizzing"),
        throw=dict(segs=[S("g3", ease(198, 214, 10, power_in=1.5)),
                         W(16, 260, 980, -9, (1560.0, 1180.0))], fps=60.0, release=16,
                   note="an underhand bowl (a bowling-ball-sized head): g3 f198-214 the palm opens under the lit "
                        "head and draws it back, then the arm swings it down and out under the screen (synthetic, "
                        "motion-blurred, pivoting on the shoulder below the screen); the game rolls the real head out "
                        "as it leaves the bottom"),
    ),
    "B": dict(
        title="Hairspray Punk", fam="k",
        blurb="The Grok take: the head in one hand, a can of hairspray in the other. Shakes the can and balances it "
              "on John's head; to light it the hair gets a blast of spray, the can is tossed, a red lighter sets the "
              "hair on fire, and he flings it two-handed. Pink hairspray fire, 18 cans, a magenta-foam tornado.",
        rest=dict(segs=[S("k2", rng(0, 12, 1))], fps=16.0, note="k2 f0-12 (the shared Grok still), there and back"),
        tricks=[
            dict(name="Shake It", fps=24.0, play="pingpong", back=1.3,
                 segs=[S("k2", rng(0, 50, 1))], note="k2 f0-50: the can is shaken and tilted"),
            dict(name="Can Hat", fps=24.0, play="pingpong", back=1.5,
                 segs=[S("k1", rng(0, 120, 2.0))], note="k1 f0-120: the can goes up onto John's head and back"),
        ],
        ignite=dict(segs=[S("k4", rng(1, 62, 2.2)), S("k4", rng(63, 104, 1.45))], fps=48.0, lit=("k4", 92.0),
                    note="k4 f1-62 at 4.4x (a blast of spray, the hair goes up), f63-104 at 2.9x (the can tossed, "
                         "the red lighter, the hair catches at f92)"),
        hold=dict(segs=[S("k4", rng(104, 111))], fps=16.0, note="k4 f104-111 there and back: hair on fire, the lighter held up"),
        throw=dict(segs=[S("k4", ease(104, 116, 10, power_in=1.6)), SM(3),
                         S("k0", ease(124, 128.6, 7, power_in=1.3)),
                         S("k0", ease(129, 136, 9, power_out=1.6), keep="arm")], fps=60.0, release=20,
                   note="k4 f104-116 (wound up with the lighter), smears into k0 f124 (the same flaming head): the "
                        "two-handed overhand fling, the head leaves at f129, empty hands to f141"),
    ),
    "C": dict(
        title="Full Take", fam="k",
        blurb="Smooth 60fps Grok cut: only the right hand holds John's bare head at rest; pressing fire brings the left "
              "hand + hairspray in from offscreen, spikes the hair into a bomb, lights the zippo, holds it flickering, "
              "and flings it forward with a smooth empty-hand follow-through.",
        rest=dict(segs=[S("k0", rng(0, 9, 0.3), keep="right")], fps=48.0,
                  note="k0 f0-9 (right hand + head only, no left hand/can), flow-interpolated ping-pong"),
        tricks=[
            dict(name="Side-Eye", fps=48.0, play="pingpong", back=1.2,
                 segs=[S("k0", [0], keep="right"), M(6), S("k0", rng(38, 52, 0.45), keep="right")],
                 note="k0 f38-52: nervous blink and sideways glance, no left hand"),
            dict(name="Hype Face", fps=48.0, play="pingpong", back=1.25,
                 segs=[S("k0", [0], keep="right"), M(6), S("k0", rng(24, 34, 0.4), keep="right")],
                 note="k0 f24-34: excited open-mouth face, left hand masked out"),
        ],
        ignite=dict(segs=[S("k0", [0], keep="right"), ("enter_left", "k3", 6, 8),
                          S("k3", rng(6, 78, 1.45)), S("k3", rng(79, 126, 1.25)),
                          M(5), S("k4", [130], keep="right")],
                    fps=60.0, lit=("k3", 110.0),
                    note="left hand+hairspray sweeps in on fire, k3 f6-126 sprays/transforms/lights zippo at 60fps, "
                         "glides seamlessly into k4 lit hold"),
        hold=dict(segs=[S("k4", rng(130, 133, 0.25), keep="right")], fps=48.0,
                  note="k4 f130-133 ping-pong: lit bomb head held ready in right hand"),
        throw=dict(segs=[S("k4", ease(130, 127.5, 5, power_in=1.3), keep="right"),
                         S("k4", ease(128, 136, 11, power_in=1.6), keep="right"),
                         S("k4", ease(136.5, 143, 10, power_out=1.4), keep="arm"),
                         W(10, 140, 480, -14, (1650.0, 1200.0))],
                   fps=60.0, release=15,
                   note="k4 f130-143 at 60fps: coil back, crisp forward fling releasing head at frame 15, empty hand "
                        "follow-through off bottom-right"),
    ),
}

RAISE_N = 16
RAISE_FPS = 60.0

# ---------------------------------------------------------------- screen placement
SCREEN_W = 16.0 / 9.0
# canvas -> screen: (canvas height in screen heights, right edge x, bottom edge y). Bottom is below the screen so the
# wrists run off it; the right edge is just past the screen's right edge.
K_CH = 0.58                     # the Grok clip's own 704 rows, in screen heights
K_BOT = 0.985                   # ... and where its bottom row lands (the extruded forearms carry on below)
PLACE = {"g": (0.84 * (720 + G_BOTTOM) / 720.0, SCREEN_W + 0.03, 1.10 + 0.84 * G_BOTTOM / 720.0),
         "k": (K_CH * (704 + K_BOTTOM) / 704.0, SCREEN_W + 0.03, K_BOT + K_CH * K_BOTTOM / 704.0)}
VIEW_X, HALF_W, HALF_H = 14.0, 27.8, 15.6       # the game's view space at depth VIEW_X (as the Milky / THE DISK cards)
# The cards are laid out for fov 111 (like THE DISK's and the Milky Gun's: the view space below). A wider fov shrinks
# them toward the middle of the screen, so they carry on past the bottom and right edges by this much (screen heights):
# the arms still run off the screen up to about fov 123.
VIS_BELOW, VIS_RIGHT = 0.12, 0.06
TEX_W = 640                     # the uniform preview frames (vote page, audit)
TEX_D_TIGHT = 600               # game textures: texels per screen height on the tight card (rest-pose frames)
TEX_D_WIDE = 540                # ... and on the wide card (frames that reach across the screen)
GAME_DIM = 0.60


def place_of(fam):
    ch, rx, by = PLACE[fam]
    w, h = CANVAS[fam]
    s = ch / h
    return s, rx - w * s, by - h * s      # screen units per px, screen x/y of the canvas origin


def to_screen(px, py, fam):
    s, ox, oy = place_of(fam)
    return ox + px * s, oy + py * s


def from_screen(sx, sy, fam):
    s, ox, oy = place_of(fam)
    return (sx - ox) / s, (sy - oy) / s


# ---------------------------------------------------------------- rendering
def src_frames(seg, fam):
    _, v, positions, keep = seg
    out = []
    for p in positions:
        i0 = int(np.floor(p))
        f = p - i0
        a = canvas_frame(v, i0, fam, keep)
        if f < 1e-3:
            out.append(a.copy())
            continue
        b = canvas_frame(v, i0 + 1, fam, keep)
        # optical flow ghosts on big, fast changes (a can shaken, a hair whip): use the nearer real frame there
        if fast_change(v, i0, fam, keep):
            out.append((a if f < 0.5 else b).copy())
        else:
            out.append(da.flow_interp(a, b, f))
    return out


@functools.lru_cache(maxsize=4096)
def fast_change(v, i0, fam, keep):
    a = canvas_frame(v, i0, fam, keep)
    b = canvas_frame(v, i0 + 1, fam, keep)
    sa, sb = a[::4, ::4].astype(np.float32), b[::4, ::4].astype(np.float32)
    m = np.maximum(sa[..., 3], sb[..., 3]) > 40
    if m.sum() < 50:
        return False
    return float(np.abs(sa - sb)[m].mean()) > FAST_MAD


FAST_MAD = 42.0


def enter_left(prev_right, v, src_i, n, fam):
    """Slide the left hand+hairspray can in from offscreen left while blending the right hand onto (v, src_i)."""
    base_r = canvas_frame(v, src_i, fam, "right")
    arm_l = canvas_frame(v, src_i, fam, "left")
    h, w = base_r.shape[:2]
    pm_l = da._premul(arm_l)
    out = []
    for k in range(1, n + 1):
        u = k / float(n)
        e = 1.0 - (1.0 - u) ** 2.2
        r_frame = da.flow_interp(prev_right, base_r, u)
        dx = -560.0 * (1.0 - e)
        mtx = np.float32([[1.0, 0.0, dx], [0.0, 1.0, 80.0 * (1.0 - e)]])
        slid = da._unpremul(cv2.warpAffine(pm_l, mtx, (w, h), flags=cv2.INTER_LINEAR), False)
        al = slid[..., 3:4].astype(np.float32) / 255.0
        comp = r_frame.copy()
        comp[..., :3] = np.clip(np.round(slid[..., :3] * al + r_frame[..., :3] * (1.0 - al)), 0, 255).astype(np.uint8)
        comp[..., 3] = np.maximum(r_frame[..., 3], slid[..., 3])
        out.append(comp)
    return out


def render(segs, fam):
    parts = [src_frames(s, fam) if s[0] == "src" else s for s in segs]
    out = []
    for k, part in enumerate(parts):
        if isinstance(part, tuple):
            if part[0] == "whip":
                out += whip(out[-1], part[1], part[2], part[3], part[4], part[5])
            elif part[0] == "enter_left":
                out += enter_left(out[-1], part[1], part[2], part[3], fam)
            elif part[0] == "smear":
                out += da.smear(out[-1], parts[k + 1][0], part[1])
            else:
                out += da.morph(out[-1], parts[k + 1][0], part[1])
        else:
            out += part
    return out


def whip(a, n, dx, dy, rot, pivot):
    """disk_anim.whip with the motion blur's sample count following the travel in each frame, so a fast swing is one
    smooth streak instead of a ladder of copies."""
    h, w = a.shape[:2]
    pm = da._premul(a)
    out = []
    for k in range(1, n + 1):
        e = 1.0 - (1.0 - k / float(n)) ** 2.2
        e0 = 1.0 - (1.0 - (k - 1) / float(n)) ** 2.2
        travel = (e - e0) * (np.hypot(dx, dy) + abs(rot) * 0.0174533 * np.hypot(w, h))
        taps = int(np.clip(np.ceil(travel / 4.0), 7, 64))
        acc = np.zeros_like(pm)
        for j in range(taps):
            ee = e0 + (e - e0) * j / (taps - 1.0)
            mtx = cv2.getRotationMatrix2D(pivot, rot * ee, 1.0)
            mtx[0, 2] += dx * ee
            mtx[1, 2] += dy * ee
            acc += cv2.warpAffine(pm, mtx, (w, h), flags=cv2.INTER_LINEAR)
        out.append(da._unpremul(acc / taps, False))
    return out


def raise_clip(rest, n=RAISE_N):
    """The rest frame swung up from below-right into place: fast first, settling (ease-out), motion-blurred."""
    h, w = rest.shape[:2]
    pm = da._premul(rest)
    out = []
    dx, dy, rot = 0.16 * w, 0.95 * h, -14.0
    pivot = (w * 0.9, h * 1.1)
    prev = 1.0
    for k in range(n):
        u = (k + 1) / float(n)
        d = (1.0 - u) ** 2.4          # remaining displacement
        acc = np.zeros_like(pm)
        taps = 7
        for j in range(taps):
            dd = d + (prev - d) * (j / (taps - 1.0))
            mtx = cv2.getRotationMatrix2D(pivot, rot * dd, 1.0)
            mtx[0, 2] += dx * dd
            mtx[1, 2] += dy * dd
            acc += cv2.warpAffine(pm, mtx, (w, h), flags=cv2.INTER_LINEAR)
        prev = d
        out.append(da._unpremul(acc / taps, False))
    out[-1] = rest.copy()
    return out


def lit_index(spec, fam):
    """Output frame index where the ignite clip passes the 'lit' source frame."""
    v, src = spec["lit"]
    idx = 0
    for seg in spec["segs"]:
        if seg[0] == "enter_left":
            idx += seg[3]
            continue
        if seg[0] != "src":
            idx += seg[1]
            continue
        for p in seg[2]:
            if seg[1] == v and p >= src:
                return idx
            idx += 1
    return idx - 1


def drop_first(frames, segs, ref_first):
    """A clip whose first segment is just the rest frame (an anchor for a morph) doesn't repeat that frame."""
    if ref_first and segs and segs[0][0] == "src" and len(segs[0][2]) == 1:
        return frames[1:]
    return frames


def build_set(sid):
    spec = SETS[sid]
    fam = spec["fam"]
    fdir = os.path.join(WORK, "full", sid)
    os.makedirs(fdir, exist_ok=True)
    for old in os.listdir(fdir):
        os.remove(os.path.join(fdir, old))
    state = dict(n=0, box=[1 << 20, 1 << 20, 0, 0])

    def save(frames):
        first = state["n"]
        for f in frames:
            f = top_feather(f, 16)
            ys, xs = np.nonzero(f[..., 3] > 8)
            if len(xs):
                b = state["box"]
                b[0], b[1] = min(b[0], int(xs.min())), min(b[1], int(ys.min()))
                b[2], b[3] = max(b[2], int(xs.max()) + 1), max(b[3], int(ys.max()) + 1)
            cv2.imwrite(os.path.join(fdir, "%03d.png" % state["n"]), cv2.cvtColor(f, cv2.COLOR_RGBA2BGRA),
                        [cv2.IMWRITE_PNG_COMPRESSION, 1])
            state["n"] += 1
        return first, len(frames)

    clips = []
    rest = render(spec["rest"]["segs"], fam)
    first, cnt = save(raise_clip(rest[0]))
    clips.append(dict(name="Raise", kind="raise", fps=RAISE_FPS, play="once", first=first, count=cnt,
                      note="synthetic: the rest frame swung up from below"))
    first, cnt = save(rest)
    clips.append(dict(name="Rest", kind="rest", fps=spec["rest"]["fps"], play="pingpong", back=1.0, first=first,
                      count=cnt, note=spec["rest"]["note"]))
    for t in spec["tricks"]:
        fr = render(t["segs"], fam)
        fr = drop_first(fr, t["segs"], True)
        if t["play"] == "once" and t["segs"][-1][0] == "src" and len(t["segs"][-1][2]) == 1:
            fr = fr[:-1]
        first, cnt = save(fr)
        clips.append(dict(name=t["name"], kind="trick", fps=t["fps"], play=t["play"], back=t.get("back", 1.0),
                          first=first, count=cnt, note=t["note"]))
        print("   set %s: %-12s %3d" % (sid, t["name"], cnt), flush=True)
    ig = spec["ignite"]
    fr = render(ig["segs"], fam)
    lit = lit_index(ig, fam)
    if ig["segs"][0][0] == "src" and len(ig["segs"][0][2]) == 1:
        fr = fr[1:]
        lit -= 1
    first, cnt = save(fr)
    clips.append(dict(name="Light the wick", kind="ignite", fps=ig["fps"], play="once", first=first, count=cnt,
                      lit=lit, note=ig["note"]))
    print("   set %s: ignite       %3d (lit at %d = %.2f s)" % (sid, cnt, lit, lit / ig["fps"]), flush=True)
    ho = spec["hold"]
    first, cnt = save(render(ho["segs"], fam))
    clips.append(dict(name="Lit hold", kind="hold", fps=ho["fps"], play="pingpong", back=1.0, first=first, count=cnt,
                      note=ho["note"]))
    th = spec["throw"]
    fr = render(th["segs"], fam)
    while len(fr) > th["release"] + 2 and int((fr[-1][..., 3] > 40).sum()) < 1500:
        fr.pop()          # the hand has left the screen: the game hides the card from here
    first, cnt = save(fr)
    clips.append(dict(name="Throw", kind="throw", fps=th["fps"], play="once", first=first, count=cnt,
                      release=th["release"], note=th["note"]))
    print("   set %s: throw        %3d (release at %d)" % (sid, cnt, th["release"]), flush=True)
    return sid, clips, state["box"], state["n"]


def crop_for(box, fam):
    """The set's union bbox, clipped to what can be on screen (the right and bottom run off the screen)."""
    w, h = CANVAS[fam]
    vx0, vy0 = from_screen(0.0, 0.0, fam)
    vx1, vy1 = from_screen(SCREEN_W + VIS_RIGHT, 1.0 + VIS_BELOW, fam)
    x0 = max(box[0] - 2, int(np.floor(vx0)), 0)
    y0 = max(box[1] - 2, int(np.floor(vy0)), 0)
    x1 = min(box[2] + 2, int(np.ceil(vx1)) + 2, w)
    y1 = min(box[3] + 2, int(np.ceil(vy1)) + 2, h)
    return int(x0), int(y0), int(x1), int(y1)


def crop_resize(rgba, box, tw, th):
    c = rgba[box[1]:box[3], box[0]:box[2]].astype(np.float32)
    a = c[..., 3:4] / 255.0
    pm = np.dstack([c[..., :3] * a, c[..., 3:4]])
    r = cv2.resize(pm, (tw, th), interpolation=cv2.INTER_AREA)
    al = np.clip(r[..., 3], 0, 255)
    rgb = np.clip(r[..., :3] / np.maximum(al[..., None] / 255.0, 1e-4), 0, 255)
    blur = cv2.GaussianBlur(rgb, (0, 0), 0.8)
    rgb = np.clip(rgb + 0.30 * (rgb - blur), 0, 255)
    a8 = np.where(al < 6, 0, np.round(al)).astype(np.uint8)
    c8 = np.round(rgb).astype(np.uint8)
    c8[a8 == 0] = 0
    return np.dstack([c8, a8])


def grade(rgba):
    x = rgba[..., :3].astype(np.float32) / 255.0
    x = np.clip((x - 0.012) / 0.988, 0, 1)
    x = np.power(x, 0.96)
    out = rgba.copy()
    out[..., :3] = np.clip(np.round(x * 255), 0, 255).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


def _preview_one(args):
    sid, skin, box, tw, th = args
    fr = cv2.cvtColor(cv2.imread(os.path.join(WORK, "full", sid, "%03d.png" % skin), cv2.IMREAD_UNCHANGED),
                      cv2.COLOR_BGRA2RGBA)
    Image.fromarray(grade(crop_resize(fr, box, tw, th)), "RGBA").save(
        os.path.join(WORK, "preview", sid, "f%03d.png" % skin), compress_level=4)
    return skin


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sets", default="C")          # the vote winner; A and B can still be built
    ap.add_argument("--game", default=os.path.join(WORK, "game"))
    ap.add_argument("--qc-out", default=os.path.abspath(os.path.join(MM, "..", "qc_combat_decomp", "johnbomb_vm.qc")))
    ap.add_argument("--skip-build", action="store_true")
    args = ap.parse_args()
    set_ids = [s.strip() for s in args.sets.split(",") if s.strip()]
    mpath = os.path.join(WORK, "manifest.json")
    if args.skip_build:
        with open(mpath) as f:
            manifest = json.load(f)
    else:
        manifest = dict(sets={})
        if os.path.exists(mpath):
            with open(mpath) as f:
                manifest = json.load(f)
        print("building sets %s..." % ",".join(set_ids), flush=True)
        with Pool(len(set_ids)) as pool:
            res = pool.map(build_set, set_ids)
        for sid, clips, bb, n in res:
            fam = SETS[sid]["fam"]
            box = crop_for(bb, fam)
            tw = TEX_W
            th = int(round(TEX_W * (box[3] - box[1]) / float(box[2] - box[0])))
            sx0, sy0 = to_screen(box[0], box[1], fam)
            sx1, sy1 = to_screen(box[2], box[3], fam)
            pdir = os.path.join(WORK, "preview", sid)
            os.makedirs(pdir, exist_ok=True)
            for old in os.listdir(pdir):
                os.remove(os.path.join(pdir, old))
            with Pool(12) as pool:
                pool.map(_preview_one, [(sid, k, box, tw, th) for k in range(n)])
            manifest["sets"][sid] = dict(title=SETS[sid]["title"], blurb=SETS[sid]["blurb"], fam=fam, clips=clips,
                                         frames=n, crop=box, tex=[tw, th],
                                         screen=dict(x0=sx0, y0=sy0, x1=sx1, y1=sy1, w=SCREEN_W))
            print("set %s: %d frames, crop %s -> %dx%d, screen x %.3f..%.3f y %.3f..%.3f" %
                  (sid, n, box, tw, th, sx0, sx1, sy0, sy1), flush=True)
        with open(mpath, "w") as f:
            json.dump(manifest, f, indent=1)
    write_game_files(dict(manifest, sets={k: manifest["sets"][k] for k in set_ids}), args.game, args.qc_out)
    with open(mpath, "w") as f:
        json.dump(manifest, f, indent=1)


# ---------------------------------------------------------------- game files
def _alpha_bbox(path):
    a = cv2.imread(path, cv2.IMREAD_UNCHANGED)[..., 3]
    ys, xs = np.nonzero(a > 8)
    if len(xs) == 0:
        return None
    return [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]


def card_rects(sid, m):
    """Two cards per set: a tight one round the rest / hold / raise poses (most frames, sharper) and the wide union
    (frames that reach across the screen). Returns ([tight, wide] canvas rects, per-frame 0/1)."""
    fam = m["fam"]
    with Pool(12) as pool:
        boxes = pool.map(_alpha_bbox, [os.path.join(WORK, "full", sid, "%03d.png" % i) for i in range(m["frames"])])
    tight = [1 << 20, 1 << 20, 0, 0]
    for c in m["clips"]:
        if c["kind"] in ("rest", "hold", "raise"):
            for i in range(c["first"], c["first"] + c["count"]):
                b = boxes[i]
                if b:
                    tight = [min(tight[0], b[0]), min(tight[1], b[1]), max(tight[2], b[2]), max(tight[3], b[3])]
    tight = crop_for([tight[0] - 14, tight[1] - 14, tight[2] + 14, tight[3] + 14], fam)
    wide = list(m["crop"])
    w, h = CANVAS[fam]
    vis = crop_for([0, 0, w, h], fam)          # what of the canvas can be on screen at all
    assign = []
    for b in boxes:
        if b is not None:      # only the part that can be seen has to fit
            b = [max(b[0], vis[0]), max(b[1], vis[1]), min(b[2], vis[2]), min(b[3], vis[3])]
        inside = b is None or (b[0] >= tight[0] and b[1] >= tight[1] and b[2] <= tight[2] and b[3] <= tight[3])
        # frames that only poke a little past the tight card still go wide: nothing may ever be cut
        assign.append(0 if inside else 1)
    return [list(map(int, tight)), list(map(int, wide))], assign


def _game_tex(args):
    sid, i, rect, size, progs = args
    fr = cv2.cvtColor(cv2.imread(os.path.join(WORK, "full", sid, "%03d.png" % i), cv2.IMREAD_UNCHANGED),
                      cv2.COLOR_BGRA2RGBA)
    arr = grade(crop_resize(fr, rect, size[0], size[1]))
    arr[..., :3] = np.clip(np.round(arr[..., :3].astype(np.float32) * GAME_DIM), 0, 255).astype(np.uint8)
    Image.fromarray(arr, "RGBA").save(os.path.join(progs, "jbvm_%s_%03d.png" % (sid.lower(), i)), compress_level=9)
    return i


def write_game_files(manifest, game, qc_out):
    import md3lib
    progs = os.path.join(game, "progs")
    scripts = os.path.join(game, "scripts")
    os.makedirs(progs, exist_ok=True)
    os.makedirs(scripts, exist_ok=True)
    lines = ["// written by mm_tools/johnbomb/build_jbm_view.py: the John Bomb held model, one card per set",
             "// (progs/v_johnbomb_<set>.md3, skin = frame). JBVM_Load (s) fills the jbv_* globals for set s (1 A, 2 B, 3 C).",
             "string\tjbv_model;",
             "float\tjbv_loaded, jbv_tricks, jbv_raise_skin, jbv_raise_count, jbv_raise_fps, jbv_rest_skin, jbv_rest_count, jbv_rest_fps;",
             "float\tjbv_ign_skin, jbv_ign_count, jbv_ign_fps, jbv_ign_lit, jbv_hold_skin, jbv_hold_count, jbv_hold_fps;",
             "float\tjbv_throw_skin, jbv_throw_count, jbv_throw_fps, jbv_throw_rel;",
             "float\tjbv_t0_skin, jbv_t0_count, jbv_t0_fps, jbv_t0_pp, jbv_t0_back, jbv_t1_skin, jbv_t1_count, jbv_t1_fps, jbv_t1_pp, jbv_t1_back;",
             "float\tjbv_t2_skin, jbv_t2_count, jbv_t2_fps, jbv_t2_pp, jbv_t2_back;",
             "float\tjbc_skin, jbc_count, jbc_fps, jbc_pp, jbc_back;\t// the trick playing (johnbomb.qc JBM_Trick)",
             "void(float s) JBVM_Load =", "{", "\tif (s == jbv_loaded)", "\t\treturn;", "\tjbv_loaded = s;"]
    Image.fromarray(np.zeros((4, 4, 4), np.uint8), "RGBA").save(os.path.join(progs, "jbm_vmclear.png"))
    with open(os.path.join(scripts, "johnbomb_vmclear.shader"), "w", newline="\n") as sh:
        sh.write("// the John Bomb held model's unused card (build_jbm_view.py)\nprogs/jbm_vmclear\n{\n\tcull none\n"
                 "\tnomipmaps\n\tsurfaceparm nodraw\n\t{\n\t\tclampmap progs/jbm_vmclear\n\t\tblendfunc blend\n\t}\n}\n")
    present = sorted(manifest["sets"])
    keep = [s.lower() for s in present]
    for sub in (progs, scripts):
        for old in os.listdir(sub):      # sets that are not being shipped leave nothing behind
            for tag in ("jbvm_", "v_johnbomb_", "johnbombvm_"):
                if old.startswith(tag) and old[len(tag)] not in keep:
                    os.remove(os.path.join(sub, old))
    for n, sid in enumerate(present):
        m = manifest["sets"][sid]
        sl = sid.lower()
        for old in os.listdir(progs):
            if old.startswith("jbvm_%s_" % sl) or old.startswith("v_johnbomb_%s.md3_" % sl):
                os.remove(os.path.join(progs, old))
        fam = m["fam"]
        rects, assign = card_rects(sid, m)
        tex_sizes = []
        for k, (r, d) in enumerate(zip(rects, (TEX_D_TIGHT, TEX_D_WIDE))):
            sx0, sy0 = to_screen(r[0], r[1], fam)
            sx1, sy1 = to_screen(r[2], r[3], fam)
            tex_sizes.append((int(round((sx1 - sx0) * d)), int(round((sy1 - sy0) * d))))
        with Pool(12) as pool:
            pool.map(_game_tex, [(sid, i, rects[assign[i]], tex_sizes[assign[i]], progs) for i in range(m["frames"])])
        with open(os.path.join(scripts, "johnbombvm_%s.shader" % sl), "w", newline="\n") as sh:
            sh.write("// written by mm_tools/johnbomb/build_jbm_view.py (John Bomb set %s: %s)\n" % (sid, m["title"]))
            for i in range(m["frames"]):
                name = "progs/jbvm_%s_%03d" % (sl, i)
                sh.write("%s\n{\n\tcull none\n\tnomipmaps\n\t{\n\t\tclampmap %s\n\t\tblendfunc blend\n\t\trgbGen lightingDiffuse\n\t}\n}\n"
                         % (name, name))
                with open(os.path.join(progs, "v_johnbomb_%s.md3_%d.skin" % (sl, i)), "w", newline="\n") as sk:
                    if assign[i] == 0:
                        sk.write("card_t,%s\ncard_w,progs/jbm_vmclear\n" % name)
                    else:
                        sk.write("card_t,progs/jbm_vmclear\ncard_w,%s\n" % name)
        surfs = []
        for k, r in enumerate(rects):
            sx0, sy0 = to_screen(r[0], r[1], fam)
            sx1, sy1 = to_screen(r[2], r[3], fam)

            def vy(sx):
                return HALF_W - sx / SCREEN_W * 2 * HALF_W

            def vz(sy):
                return HALF_H - sy * 2 * HALF_H
            yl, yr, zt, zb = vy(sx0), vy(sx1), vz(sy0), vz(sy1)
            # the tight card a hair in front of the wide one, so they never z-fight
            x = VIEW_X - 0.01 * (1 - k)
            card = [(x, yl, zb), (x, yl, zt), (x, yr, zt), (x, yr, zb)]
            st = [(0.0, 1.0), (0.0, 0.0), (1.0, 0.0), (1.0, 1.0)]
            surfs.append(dict(name=("card_t", "card_w")[k], shader="progs/jbm_vmclear", tris=[(0, 1, 2), (0, 2, 3)],
                              st=st, frames=[(card, [(-1.0, 0.0, 0.0)] * 4)]))
        md3lib.write(os.path.join(progs, "v_johnbomb_%s.md3" % sl), dict(name="v_johnbomb_%s" % sl, surfaces=surfs,
                                                                         nframes=1))
        ntight = sum(1 for x in assign if x == 0)
        vram = sum(tex_sizes[x][0] * tex_sizes[x][1] * 4 for x in assign) / 1e6
        print("set %s: tight card %dx%d for %d frames, wide card %dx%d for %d frames, ~%.0f MB of textures" %
              (sid, tex_sizes[0][0], tex_sizes[0][1], ntight, tex_sizes[1][0], tex_sizes[1][1], len(assign) - ntight,
               vram))
        m["cards"] = dict(rects=rects, tex=tex_sizes, assign=assign, vram_mb=vram)
        c = {x["kind"]: x for x in m["clips"]}
        tricks = [x for x in m["clips"] if x["kind"] == "trick"]
        body = ['\t\tjbv_model = "progs/v_johnbomb_%s.md3";\t// %s' % (sl, m["title"]),
                "\t\tjbv_raise_skin = %d; jbv_raise_count = %d; jbv_raise_fps = %g;" % (c["raise"]["first"], c["raise"]["count"], c["raise"]["fps"]),
                "\t\tjbv_rest_skin = %d; jbv_rest_count = %d; jbv_rest_fps = %g;" % (c["rest"]["first"], c["rest"]["count"], c["rest"]["fps"]),
                "\t\tjbv_ign_skin = %d; jbv_ign_count = %d; jbv_ign_fps = %g; jbv_ign_lit = %d;" % (c["ignite"]["first"], c["ignite"]["count"], c["ignite"]["fps"], c["ignite"]["lit"]),
                "\t\tjbv_hold_skin = %d; jbv_hold_count = %d; jbv_hold_fps = %g;" % (c["hold"]["first"], c["hold"]["count"], c["hold"]["fps"]),
                "\t\tjbv_throw_skin = %d; jbv_throw_count = %d; jbv_throw_fps = %g; jbv_throw_rel = %d;" % (c["throw"]["first"], c["throw"]["count"], c["throw"]["fps"], c["throw"]["release"]),
                "\t\tjbv_tricks = %d;" % len(tricks)]
        for k in range(3):
            t = tricks[k] if k < len(tricks) else tricks[-1]
            body.append("\t\tjbv_t%d_skin = %d; jbv_t%d_count = %d; jbv_t%d_fps = %g; jbv_t%d_pp = %d; jbv_t%d_back = %g;\t// %s"
                        % (k, t["first"], k, t["count"], k, t["fps"], k, 1 if t["play"] == "pingpong" else 0, k,
                           t.get("back", 1.0), t["name"]))
        setnum = "ABC".index(sid) + 1
        if n == len(present) - 1:
            lines.append("\telse" if n else "\t")
        else:
            lines.append(("\telse if (s == %d)" if n else "\tif (s == %d)") % setnum)
        lines += ["\t{"] + body + ["\t}"]
    lines += ["};"]
    with open(qc_out, "w", newline="\n") as f:
        f.write("#ifndef COMBATPLUS\n#define COMBATPLUS\n#endif\n" + "\n".join(lines) + "\n")
    print("game files for sets %s -> %s, %s" % (",".join(present), game, qc_out))


if __name__ == "__main__":
    main()
