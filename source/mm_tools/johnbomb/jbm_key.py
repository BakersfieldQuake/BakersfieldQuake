"""John Bomb: the user's source videos and the keyed-frame cache shared by the John Bomb build scripts.

The ten AI videos (two Gemini, eight Grok renders; 24 fps) live outside git, like THE DISK's. Every frame used is
keyed once (disk_keyer: smooth-backdrop estimate + un-mixed matte) and cached as RGBA PNG in <work>/key/. Videos
narrower than 1280 px are upscaled to 1280 wide before keying, so the keyer's pixel constants mean the same thing.

python3 jbm_key.py [--videos DIR] [--work DIR]      keys every frame the view/world builders ask for
"""
import argparse
import functools
import os
import sys
from multiprocessing import Pool

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
MM = os.path.abspath(os.path.join(HERE, ".."))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, MM)
import disk_keyer as dk  # noqa: E402

# The source media are not in git. JBM_ASSETS points at the unpacked asset bundle (docs/johnbomb/HANDOFF.md); without
# it the original author's folders are used.
ASSETS = os.environ.get("JBM_ASSETS")
VIDEO_DIR = os.path.join(ASSETS, "videos") if ASSETS else os.path.expanduser("~/Downloads/johnbomb")
SOUND_ROOT = os.path.join(ASSETS, "sounds") if ASSETS else os.path.expanduser("~/Downloads/Telegram Desktop")
GAME_DIR = os.environ.get("BQ_GAMEDIR", os.path.expanduser("~/BAKOQUAKE/BakersfieldQuake"))   # installed game's pk3s
VIDEOS = {
    # Gemini: a bomb-shell head in the right hand on a grey cyclorama. All three start on the same still.
    "g1": "gemini_generated_video_1d451d3a.mp4",       # idle: eye darts, tiny breathing
    "g2": "gemini_generated_video_5f4ecd36.mp4",       # idle; eyes roll up; the left hand reaches in and waves
    "g3": "gemini_generated_video_e4b33db0.mp4",       # spray can, hair whips up, lighter, wick lit, pushed forward
    # Grok: right hand holds the bare head, left hand a silver hairspray can. k0..k4 share one still.
    "k0": "grok-video-e20fd35c-6ca9-44cb-a9b9-d7ed283824f7.mp4",       # spray, lighter, a two-handed throw
    "k1": "grok-video-e20fd35c-6ca9-44cb-a9b9-d7ed283824f7 (1).mp4",   # the can balanced on the head, mad faces
    "k2": "grok-video-e20fd35c-6ca9-44cb-a9b9-d7ed283824f7 (2).mp4",   # 736x400: can shaken, sprayed, hair up
    "k3": "grok-video-e20fd35c-6ca9-44cb-a9b9-d7ed283824f7 (3).mp4",   # 736x400: spray, the head turns bomb, zippo
    "k4": "grok-video-e20fd35c-6ca9-44cb-a9b9-d7ed283824f7 (4).mp4",   # 736x400: spray, can tossed, red lighter, throw
    "crowd": "grok-video-019f9dd2-e59f-73d0-a362-d675879534fc.mp4",      # lit bomb-head held up over a tiny crowd
    "turn": "grok-video-019f9dd2-e59f-73d0-a362-d675879534fc (1).mp4",   # 360 turntable: head, two cans, lit wick
}


def key_path(work, v, i):
    return os.path.join(work, "key", "%s_%03d.png" % (v, i))


def _upscale(rgb):
    h, w = rgb.shape[:2]
    if w >= 1200:
        return rgb
    return cv2.resize(rgb, (1280, int(round(h * 1280.0 / w))), interpolation=cv2.INTER_CUBIC)


def crowd_clean(rgba):
    """The crowd clip: drop the tiny people, the ladder and the floor shadow under the arm. Below the top half only
    blobs that survive a wide opening are kept (fingers, the arm and the head do; ladder rails and stick-men don't),
    then anything not joined to a big blob goes."""
    h, w = rgba.shape[:2]
    a = rgba[..., 3]
    solid = (a > 100).astype(np.uint8)
    low = solid.copy()
    low[: int(h * 0.45)] = 0
    opened = cv2.morphologyEx(low, cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (31, 31)))
    keep = solid.copy()
    keep[int(h * 0.45):] = opened[int(h * 0.45):]
    n, lbl, stats, _ = cv2.connectedComponentsWithStats(keep, 8)
    big = np.zeros(n, bool)
    big[1:] = stats[1:, cv2.CC_STAT_AREA] >= 6000
    mask = big[lbl].astype(np.uint8)
    mask = cv2.dilate(mask, np.ones((9, 9), np.uint8))
    m = cv2.GaussianBlur(mask.astype(np.float32), (7, 7), 1.5)
    out = rgba.copy()
    out[..., 3] = np.round(a.astype(np.float32) * m).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


def fill_can_holes(rgba, rgb):
    """The silver hairspray can's bright highlights are as white as the backdrop, so the keyer cuts holes through it
    (and through the can lying on John's head). The highlight stripes run along the can and split its metal into
    pieces. Group nearby metal pieces, turn each group so the can's long axis is upright, and fill every row between
    its outermost metal pixels (inside the group's hull) with the video's own pixels: a stripe has metal on both
    sides, a gap beside the can only on one, so finger gaps stay open."""
    h, w = rgba.shape[:2]
    a = rgba[..., 3]
    hsv = cv2.cvtColor(rgb, cv2.COLOR_RGB2HSV)
    metal = ((hsv[..., 1] < 42) & (hsv[..., 2] > 70) & (hsv[..., 2] < 250) & (a > 200)).astype(np.uint8)
    metal = cv2.morphologyEx(metal, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    groups = cv2.dilate(metal, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (41, 41)))       # the thumb splits the can
    n, lbl, stats, _ = cv2.connectedComponentsWithStats(groups, 8)
    out = rgba.copy()
    cans = np.zeros((h, w), np.uint8)          # the union of the cans' outlines
    for g in range(1, n):
        x, y, bw, bh = stats[g, :4]
        pad = 30
        x0, y0, x1, y1 = max(0, x - pad), max(0, y - pad), min(w, x + bw + pad), min(h, y + bh + pad)
        mg = ((lbl[y0:y1, x0:x1] == g) & (metal[y0:y1, x0:x1] > 0)).astype(np.uint8)
        # stray greys (sheen on hair, a glove strap) must not stretch the can's outline: only sizeable pieces count
        nc, cl_, st_, _ = cv2.connectedComponentsWithStats(mg, 8)
        if nc > 1:
            big = np.zeros(nc, bool)
            big[1:] = st_[1:, cv2.CC_STAT_AREA] >= 0.08 * mg.sum()
            mg = big[cl_].astype(np.uint8)
        area = int(mg.sum())
        if area < 2500 or bw * bh > 0.2 * w * h:          # a can held close is ~11% of the frame
            continue
        pts = np.column_stack(np.nonzero(mg))[:, ::-1].astype(np.float32)
        (cx, cy), (rw, rh), ang = cv2.minAreaRect(pts)
        if max(rw, rh) < 1.4 * max(1.0, min(rw, rh)):
            continue
        # rotate so the long axis is vertical
        rot = ang if rw < rh else ang + 90.0
        H, W = y1 - y0, x1 - x0
        M = cv2.getRotationMatrix2D((cx, cy), rot, 1.0)
        size = (int(W * 1.5) + 40, int(H * 1.5) + 40)
        M[0, 2] += (size[0] - W) / 2.0
        M[1, 2] += (size[1] - H) / 2.0
        mr = cv2.warpAffine(mg * 255, M, size, flags=cv2.INTER_NEAREST) > 127
        fr = np.zeros(mr.shape, np.uint8)
        rows = np.nonzero(mr.any(axis=1))[0]
        for r in rows:
            xs = np.nonzero(mr[r])[0]
            if len(xs) >= 2:
                fr[r, xs.min():xs.max() + 1] = 255
        back = cv2.warpAffine(fr, cv2.invertAffineTransform(M), (W, H), flags=cv2.INTER_NEAREST) > 127
        hull = np.zeros((H, W), np.uint8)
        cv2.fillConvexPoly(hull, cv2.convexHull(pts.astype(np.int32)), 1)
        cans[y0:y1, x0:x1] |= hull
        fill = back & (hull > 0) & (out[y0:y1, x0:x1, 3] < 250)
        if fill.sum() > 0.6 * area:
            continue          # that much new can would be a mistake, not a highlight
        sub = out[y0:y1, x0:x1]
        sub[fill, :3] = rgb[y0:y1, x0:x1][fill]
        sub[fill, 3] = 255
    return fill_enclosed(out, rgb, (hsv[..., 1] < 55) & (hsv[..., 2] > 50) & (a > 200), cans > 0)


def fill_enclosed(rgba, rgb, metal, cans):
    """What is left: small see-through spots shut in by the can on one side and a thumb or the rim on the other. Fill
    any enclosed spot (not reaching the outside) that lies inside a can's own outline and whose edge is partly can
    metal; gaps between fingers, and the gap between a can and the hair under it, are outside the outline."""
    h, w = metal.shape
    clear = (rgba[..., 3] < 235).astype(np.uint8)
    n, lbl, stats, _ = cv2.connectedComponentsWithStats(clear, 4)
    outside = np.zeros(n, bool)
    outside[np.unique(np.concatenate([lbl[0, :], lbl[-1, :], lbl[:, 0], lbl[:, -1]]))] = True
    out = rgba.copy()
    for k in range(1, n):
        x, y, bw, bh, area = stats[k]
        if outside[k] or area > 14000:
            continue
        x0, y0, x1, y1 = max(0, x - 5), max(0, y - 5), min(w, x + bw + 5), min(h, y + bh + 5)
        hole = (lbl[y0:y1, x0:x1] == k).astype(np.uint8)
        if cans[y0:y1, x0:x1][hole > 0].mean() < 0.9:
            continue
        ring = (cv2.dilate(hole, np.ones((9, 9), np.uint8)) & (1 - hole)) > 0
        if not ring.any() or metal[y0:y1, x0:x1][ring].mean() < 0.22:
            continue
        m = cv2.dilate(hole, np.ones((3, 3), np.uint8)) > 0
        sub = out[y0:y1, x0:x1]
        sub[m, :3] = rgb[y0:y1, x0:x1][m]
        sub[m, 3] = 255
    # narrow slots that still reach the outside (a highlight running off the can's shoulder): close them, again only
    # inside the cans' own outlines
    solid = (out[..., 3] >= 235).astype(np.uint8)
    closed = cv2.morphologyEx(solid, cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (41, 41)))
    slot = (closed > 0) & (solid == 0) & cans
    out[slot, :3] = rgb[slot]
    out[slot, 3] = 255
    return out


def tidy_fringe(rgba):
    """Soft edge pixels (smoke, hair wisps) can come out of the backdrop un-mix tinted green or pink: pull their colour
    toward grey the lower their alpha."""
    f = rgba[..., :3].astype(np.float32)
    a = rgba[..., 3].astype(np.float32) / 255.0
    lum = (f * np.array([0.299, 0.587, 0.114], np.float32)).sum(axis=2, keepdims=True)
    k = np.clip((a - 0.25) / 0.55, 0.0, 1.0)[..., None]
    sat = np.abs(f - lum).max(axis=2, keepdims=True)
    # only near-grey sources: hair and skin keep their colour, smoke stops shimmering
    greyish = np.clip(1.0 - (sat - 18.0) / 40.0, 0.0, 1.0)
    w = (1.0 - k) * greyish
    out = rgba.copy()
    out[..., :3] = np.clip(np.round(f * (1 - w) + lum * w), 0, 255).astype(np.uint8)
    return out


def _key_video(args):
    work, video_dir, v, wanted = args
    todo = sorted(i for i in wanted if not os.path.exists(key_path(work, v, i)))
    if not todo:
        return v, 0
    need = set(todo)
    cap = cv2.VideoCapture(os.path.join(video_dir, VIDEOS[v]))
    i, last = 0, max(todo)
    while i <= last:
        ok, bgr = cap.read()
        if not ok:
            break
        if i in need:
            rgb = _upscale(cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB))
            rgba = dk.key_frame(rgb, "all")
            if v == "crowd":
                rgba = crowd_clean(rgba)
            if v.startswith("k"):
                rgba = fill_can_holes(rgba, rgb)
            rgba = tidy_fringe(rgba)
            cv2.imwrite(key_path(work, v, i), cv2.cvtColor(rgba, cv2.COLOR_RGBA2BGRA), [cv2.IMWRITE_PNG_COMPRESSION, 1])
        i += 1
    cap.release()
    return v, len(todo)


def key_all(work, wanted, video_dir=VIDEO_DIR, procs=10):
    """wanted: {video: set(frame indices)}. Splits each video into chunks so all cores work."""
    os.makedirs(os.path.join(work, "key"), exist_ok=True)
    jobs = []
    for v, frames in sorted(wanted.items()):
        fr = sorted(frames)
        # chunks of ~24 frames, each worker decodes from 0 (cheap next to keying)
        for k in range(0, len(fr), 24):
            jobs.append((work, video_dir, v, set(fr[k:k + 24])))
    total = 0
    with Pool(procs) as pool:
        for v, n in pool.imap_unordered(_key_video, jobs):
            total += n
    print("  keyed %d new frames" % total, flush=True)


@functools.lru_cache(maxsize=96)
def keyed(work, v, i):
    bgra = cv2.imread(key_path(work, v, i), cv2.IMREAD_UNCHANGED)
    if bgra is None:
        raise FileNotFoundError(key_path(work, v, i))
    return cv2.cvtColor(bgra, cv2.COLOR_BGRA2RGBA)


def frame_count(video_dir, v):
    cap = cv2.VideoCapture(os.path.join(video_dir, VIDEOS[v]))
    n = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
    cap.release()
    return n


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--videos", default=VIDEO_DIR)
    ap.add_argument("--work", default=os.path.join(REPO, "build", "johnbomb"))
    ap.add_argument("--all", action="store_true", help="key every frame of every video")
    args = ap.parse_args()
    if args.all:
        wanted = {v: set(range(frame_count(args.videos, v))) for v in VIDEOS}
        key_all(args.work, wanted, args.videos)
