"""THE JOHN BOMB: world assets.

  progs/jbm_bomb.spr32    32 upright views of John's head with the pink ULTRA HOLD and the yellow MAXIMUM POWER cans
                          and a burning wick, keyed from the user's 360 turntable video (one turn = 128 frames). The
                          game picks the view per viewer (customizeentityforclient), so it turns as it rolls / spins.
                          Used for the pickup and the thrown bomb.
  progs/jbm_head.spr32    John's head on its own (the user's head still), clean (0) and sooty (1): what stays on the
                          ground after the cans have blown off.
  progs/jbm_can.md3       the Winged John hairspray-can mesh (jb_hairspray_can.md3) with two new label skins cut from
                          the turntable's own cans: 0 pink ULTRA HOLD, 1 yellow MAXIMUM POWER.
  progs/jbm_tornado.md3   a procedural water tornado: a twisted, flaring, wavy funnel, 16 frames of the wave rolling up,
                          scrolling water shaders; skins 0 blue (set A), 1 magenta foam (B), 2 deep blue (C).

python3 build_jbm_world.py [--work DIR] [--game DIR] [--pk3dir DIR (to read jb_hairspray_can.md3 from zz_johnbird.pk3)]
"""
import argparse
import hashlib
import io
import shutil
import urllib.request
import math
import os
import struct
import sys
import zipfile

import cv2
import numpy as np
from PIL import Image, ImageEnhance

HERE = os.path.dirname(os.path.abspath(__file__))
MM = os.path.abspath(os.path.join(HERE, ".."))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
sys.path.insert(0, MM)
sys.path.insert(0, HERE)
import disk_keyer as dk  # noqa: E402
import jbm_key as jk  # noqa: E402
import md3lib  # noqa: E402

WORK = os.path.join(REPO, "build", "johnbomb")
HEAD_STILL = os.path.join(jk.VIDEO_DIR, "grok-image-3565ccd9-f844-4d37-a171-76a98e036de0.jpg")
TURN_FRAMES = 128          # one full turn of the turntable clip
VIEWS = 32


def premul_resize(rgba, tw, th):
    f = rgba.astype(np.float32)
    a = f[..., 3:4] / 255.0
    pm = np.dstack([f[..., :3] * a, f[..., 3:4]])
    r = cv2.resize(pm, (tw, th), interpolation=cv2.INTER_AREA)
    al = np.clip(r[..., 3], 0, 255)
    rgb = np.clip(r[..., :3] / np.maximum(al[..., None] / 255.0, 1e-4), 0, 255)
    a8 = np.where(al < 8, 0, np.round(al)).astype(np.uint8)
    c8 = np.round(rgb).astype(np.uint8)
    c8[a8 == 0] = 0
    return np.dstack([c8, a8])


def pretone(frames, target=66.0):
    """Sprites are drawn fullbright under the mod's HDR (r_hdr_scenebrightness 2.5): bake them down like
    fr_rob.spr32 (mean ~60-65), with a touch of contrast so faces read."""
    lums, boosted = [], []
    for fr in frames:
        im = ImageEnhance.Contrast(Image.fromarray(fr[..., :3], "RGB")).enhance(1.12)
        im = ImageEnhance.Color(im).enhance(1.08)
        rgb = np.asarray(im, np.float32)
        m = fr[..., 3] > 128
        if m.any():
            lums.append(float((rgb @ np.float32([0.299, 0.587, 0.114]))[m].mean()))
        boosted.append(np.dstack([np.clip(np.round(rgb), 0, 255).astype(np.uint8), fr[..., 3]]))
    gain = float(np.clip(target / max(1.0, np.mean(lums)), 0.38, 0.95))
    out = []
    for fr in boosted:
        t = fr.copy()
        t[..., :3] = np.clip(np.round(t[..., :3].astype(np.float32) * gain), 0, 255).astype(np.uint8)
        t[t[..., 3] == 0, :3] = 0
        out.append(t)
    return out


def write_spr32(path, frames, ox, oy, kind=0):
    """IDSP v32; kind 0 = SPR_VP_PARALLEL_UPRIGHT (turns about z only)."""
    maxw = max(f.shape[1] for f in frames)
    maxh = max(f.shape[0] for f in frames)
    rad = math.sqrt((maxw / 2.0) ** 2 + float(maxh) ** 2)
    buf = bytearray(b"IDSP")
    buf += struct.pack("<iifiiifi", 32, kind, rad, maxw, maxh, len(frames), 0.0, 0)
    for fr in frames:
        h, w = fr.shape[:2]
        buf += struct.pack("<i", 0)
        buf += struct.pack("<iiii", ox, oy, w, h)
        buf += np.ascontiguousarray(fr).tobytes()
    with open(path, "wb") as f:
        f.write(bytes(buf))


def defringe_sprite(rgba):
    a = rgba[..., 3].astype(np.float32)
    er = cv2.erode(a, np.ones((3, 3), np.uint8)).astype(np.float32)
    a2 = a * (0.45 + 0.55 * er / 255.0)
    edge = np.clip((235.0 - a) / 200.0, 0, 1)[..., None]
    rgb = rgba[..., :3].astype(np.float32)
    lum = rgb.mean(axis=2, keepdims=True)
    pale = np.clip((lum - 115.0) / 100.0, 0, 1)
    rgb = rgb * (1.0 - 0.50 * edge * pale)
    out = rgba.copy()
    out[..., :3] = np.clip(np.round(rgb), 0, 255).astype(np.uint8)
    out[..., 3] = np.clip(np.round(a2), 0, 255).astype(np.uint8)
    out[out[..., 3] == 0, :3] = 0
    return out


# ---------------------------------------------------------------- the bomb (turntable)
def bomb_sprite(progs, preview):
    idx = [int(round(k * TURN_FRAMES / float(VIEWS))) for k in range(VIEWS)]
    frames = [defringe_sprite(jk.keyed(WORK, "turn", i)) for i in idx]
    # one crop for every view: the union bbox, with the head's middle as the sprite origin
    box = [1 << 20, 1 << 20, 0, 0]
    for f in frames:
        ys, xs = np.nonzero(f[..., 3] > 20)
        box = [min(box[0], xs.min()), min(box[1], ys.min()), max(box[2], xs.max() + 1), max(box[3], ys.max() + 1)]
    f0 = frames[0]
    # the head: skin/hair between the two cans in the front view = the middle third of the union bbox
    cx = (box[0] + box[2]) / 2.0
    ys, xs = np.nonzero(f0[..., 3] > 128)
    head_cy = float(np.percentile(ys, 62))
    side = max(box[2] - box[0], box[3] - box[1]) + 8
    x0 = int(round(cx - side / 2.0))
    y0 = int(round(min(box[1] - 4, head_cy - side / 2.0)))
    out, sz = [], 256
    for f in frames:
        pad = np.zeros((side, side, 4), np.uint8)
        sx0, sy0 = max(0, x0), max(0, y0)
        sx1, sy1 = min(f.shape[1], x0 + side), min(f.shape[0], y0 + side)
        pad[sy0 - y0:sy1 - y0, sx0 - x0:sx1 - x0] = f[sy0:sy1, sx0:sx1]
        out.append(premul_resize(pad, sz, sz))
    out = pretone(out, 70.0)
    oy = int(round((head_cy - y0) * sz / float(side)))          # the origin is at the head's middle
    write_spr32(os.path.join(progs, "jbm_bomb.spr32"), out, -sz // 2, oy, kind=0)
    sheet = np.zeros((sz * 4, sz * 8, 4), np.uint8)
    for k, f in enumerate(out):
        sheet[(k // 8) * sz:(k // 8 + 1) * sz, (k % 8) * sz:(k % 8 + 1) * sz] = f
    Image.fromarray(sheet, "RGBA").save(os.path.join(preview, "jbm_bomb_views.png"))
    print("jbm_bomb.spr32: %d views %dx%d, origin %d px down" % (len(out), sz, sz, oy))
    return out


# ---------------------------------------------------------------- the burning wick
STAGES, LIT_SZ = 6, 192


def burn_view(f, stage):
    """One turntable view with the fire `stage`/STAGES of the way down its painted wick: find the flame at the wick's
    tip and the hair under it, cut the wick (and smoke) off above the burn point and move the flame down to it."""
    h, w = f.shape[:2]
    hsv = cv2.cvtColor(f[..., :3], cv2.COLOR_RGB2HSV)
    a = f[..., 3]
    hot = ((hsv[..., 0] >= 4) & (hsv[..., 0] <= 36) & (hsv[..., 1] > 120) & (hsv[..., 2] > 95) & (a > 150)).astype(np.uint8)
    hot[48:] = 0
    n, lbl, st, cen = cv2.connectedComponentsWithStats(hot, 8)
    if n <= 1 or stage <= 0:
        return f
    b = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
    fx, fy = cen[b]
    fx, fy = int(round(fx)), int(round(fy))
    # the rope runs from the flame down to the hair: the first row where the shape near it gets wide is the hair
    by, bx = min(h - 1, fy + 55), fx
    for y in range(fy + 8, min(h - 1, fy + 90)):
        x0, x1 = max(0, fx - 46), min(w, fx + 46)
        xs = np.nonzero(a[y, x0:x1] > 128)[0]
        if len(xs) > 38:
            by = y
            row = np.nonzero(a[max(0, y - 4), x0:x1] > 128)[0]
            bx = x0 + int(row.mean()) if len(row) else fx
            break
    t = min(0.92, stage / float(STAGES))
    px, py = fx + (bx - fx) * t, fy + (by - fy) * t
    x0, x1 = max(0, min(fx, bx) - 26), min(w, max(fx, bx) + 30)
    out = f.copy()
    cut = int(py) + 3
    region = out[:cut, x0:x1]
    reg_hsv = hsv[:cut, x0:x1]
    # above the cans' tops everything in the corridor goes; lower down only rope-coloured pixels (a can may be there)
    gone = np.zeros(region.shape[:2], bool)
    gone[:min(cut, 50)] = True
    ropey = (reg_hsv[..., 0] <= 40) & (reg_hsv[..., 1] > 60)
    gone |= ropey
    region[gone] = 0
    # the flame itself, carried down
    fx0, fx1, fy0, fy1 = max(0, fx - 24), min(w, fx + 25), 0, min(h, fy + 13)
    flame = f[fy0:fy1, fx0:fx1].copy()
    dx, dy = int(round(px - fx)), int(round(py - fy))
    M = np.float32([[1, 0, fx0 + dx], [0, 1, fy0 + dy]])
    layer = cv2.warpAffine(flame, M, (w, h), flags=cv2.INTER_LINEAR)
    al = layer[..., 3:4].astype(np.float32) / 255.0
    out[..., :3] = np.clip(layer[..., :3] * al + out[..., :3] * (1 - al), 0, 255).astype(np.uint8)
    out[..., 3] = np.maximum(out[..., 3], layer[..., 3])
    return out


def lit_sprite(progs, preview, views):
    """progs/jbm_lit.spr32: the thrown head, frame = stage * 32 + view."""
    frames = []
    for stage in range(STAGES):
        for v in views:
            frames.append(premul_resize(burn_view(v, stage), LIT_SZ, LIT_SZ))
    oy = int(round(160 * LIT_SZ / 256.0))
    write_spr32(os.path.join(progs, "jbm_lit.spr32"), frames, -LIT_SZ // 2, oy, kind=0)
    sheet = np.vstack([np.hstack([frames[s * 32 + k] for k in (0, 6, 12, 18, 24)]) for s in range(STAGES)])
    Image.fromarray(sheet, "RGBA").save(os.path.join(preview, "jbm_lit.png"))
    print("jbm_lit.spr32: %d frames %dx%d" % (len(frames), LIT_SZ, LIT_SZ))


# ---------------------------------------------------------------- the head left on the ground
def head_sprite(progs, preview):
    rgb = cv2.cvtColor(cv2.imread(HEAD_STILL), cv2.COLOR_BGR2RGB)
    rgba = dk.key_frame(rgb, "all")
    rgba = jk.tidy_fringe(rgba)
    ys, xs = np.nonzero(rgba[..., 3] > 20)
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    side = max(x1 - x0, y1 - y0) + 10
    cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0
    pad = np.zeros((side, side, 4), np.uint8)
    ax, ay = int(round(cx - side / 2)), int(round(cy - side / 2))
    sx0, sy0, sx1, sy1 = max(0, ax), max(0, ay), min(rgba.shape[1], ax + side), min(rgba.shape[0], ay + side)
    pad[sy0 - ay:sy1 - ay, sx0 - ax:sx1 - ax] = rgba[sy0:sy1, sx0:sx1]
    sz = 192
    clean = premul_resize(pad, sz, sz)
    # sooty: darker, warmer, blotched, singed hair tips
    rng = np.random.default_rng(7)
    noise = cv2.GaussianBlur(rng.random((sz, sz)).astype(np.float32), (0, 0), 6)
    noise = (noise - noise.min()) / (noise.max() - noise.min() + 1e-6)
    soot = clean.astype(np.float32)
    k = (0.45 + 0.4 * noise)[..., None]
    soot[..., :3] = soot[..., :3] * (1 - k * 0.65)
    soot[..., 0] *= 1.08
    yy = np.linspace(0, 1, sz)[:, None]
    soot[..., :3] *= (0.75 + 0.25 * yy)[..., None]
    soot = np.clip(np.round(soot), 0, 255).astype(np.uint8)
    soot[..., 3] = clean[..., 3]
    out = pretone([clean, soot], 66.0)
    write_spr32(os.path.join(progs, "jbm_head.spr32"), out, -sz // 2, sz // 2, kind=0)
    Image.fromarray(np.hstack(out), "RGBA").save(os.path.join(preview, "jbm_head.png"))
    print("jbm_head.spr32: 2 frames %dx%d" % (sz, sz))


# ---------------------------------------------------------------- the hairspray cans
def can_label(frame, raw, hue_lo, hue_hi):
    """The can of the given hue in a turntable front view: its body, from the shoulder to the base."""
    hsv = cv2.cvtColor(frame[..., :3], cv2.COLOR_RGB2HSV)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    m = ((h >= hue_lo) & (h <= hue_hi) & (s > 90) & (v > 80) & (frame[..., 3] > 200)).astype(np.uint8)
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    n, lbl, st, _ = cv2.connectedComponentsWithStats(m, 8)
    b = 1 + int(np.argmax(st[1:, cv2.CC_STAT_AREA]))
    x, y, w, hh = st[b, :4]
    # trim the rounded edges (the label wraps away there) and keep the body
    x0, x1 = int(x + w * 0.08), int(x + w * 0.92)
    # the biggest coloured blob starts under the white lettering: climb up the can while the middle columns are
    # still solid can (label or letters), stopping at the silver shoulder (grey, unsaturated, at the band's edges too)
    # white lettering can be keyed thin: judge "solid can" on the alpha with its holes closed, and cut the colours
    # from the un-keyed video frame
    closed = cv2.morphologyEx((frame[..., 3] > 128).astype(np.uint8), cv2.MORPH_CLOSE,
                              cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (31, 31)))
    band = np.dstack([frame[:, x0:x1, :3], closed[:, x0:x1] * 255])
    top = y
    while top > 0:
        row = band[top - 1]
        hsv_r = cv2.cvtColor(np.ascontiguousarray(row[None, :, :3]), cv2.COLOR_RGB2HSV)[0]
        solid = (row[:, 3] > 200).mean()
        grey_metal = ((hsv_r[:, 1] < 40) & (hsv_r[:, 2] > 90) & (hsv_r[:, 2] < 215)).mean()
        if solid < 0.97 or grey_metal > 0.88:
            break
        top -= 1
    return raw[top:y + hh, x0:x1].copy()


def can_model(progs, preview, pk3dir):
    with zipfile.ZipFile(os.path.join(pk3dir, "zz_johnbird.pk3")) as z:
        mdl = z.read("progs/jb_hairspray_can.md3")
        base = np.asarray(Image.open(io.BytesIO(z.read("progs/jb_aquanet_white.png"))).convert("RGB")).copy()
    tmp = os.path.join(WORK, "tmp_can.md3")
    with open(tmp, "wb") as f:
        f.write(mdl)
    m = md3lib.read(tmp)
    front = jk.keyed(WORK, "turn", 0)
    cap = cv2.VideoCapture(os.path.join(jk.VIDEO_DIR, jk.VIDEOS["turn"]))
    ok, bgr = cap.read()
    cap.release()
    raw = cv2.cvtColor(bgr, cv2.COLOR_BGR2RGB)
    labels = [can_label(front, raw, 140, 175), can_label(front, raw, 20, 38)]     # pink, yellow (OpenCV hue 0-180)
    names = ["jbm_can_pink", "jbm_can_yellow"]
    th, tw = base.shape[:2]
    band = int(th * 0.56)
    for name, lab in zip(names, labels):
        tex = base.copy()
        half = cv2.resize(lab, (tw // 2, band), interpolation=cv2.INTER_CUBIC)
        tex[:band, :tw // 2] = half
        tex[:band, tw // 2:] = half[:, ::-1]      # the back of the can: the front mirrored
        # shade the seam where the two halves meet so it reads as the can turning away
        Image.fromarray(tex).save(os.path.join(progs, name + ".png"))
    m["name"] = "jbm_can"
    m["surfaces"][0]["shader"] = "progs/jbm_can_pink"
    md3lib.write(os.path.join(progs, "jbm_can.md3"), m)
    for k, name in enumerate(names):
        with open(os.path.join(progs, "jbm_can.md3_%d.skin" % k), "w", newline="\n") as f:
            f.write("can,progs/%s\n" % name)
    Image.fromarray(np.hstack([cv2.resize(l, (160, 300)) for l in labels])).save(os.path.join(preview, "jbm_can_labels.png"))
    print("jbm_can.md3: 2 skins")


# ---------------------------------------------------------------- the water tornado
TOR_H = 380.0
RINGS, SEGS, TFRAMES = 26, 40, 16


def tornado_model(progs, scripts, preview):
    rng = np.random.default_rng(3)
    frames = []
    for f in range(TFRAMES):
        ph = 2 * math.pi * f / TFRAMES
        verts, norms = [], []
        for r_i in range(RINGS + 1):
            z = TOR_H * r_i / RINGS
            u = z / TOR_H
            rad = 84 + 150 * u ** 1.5
            # the funnel's spine sways round
            cx = 22 * u * math.sin(ph + u * 4.5)
            cy = 22 * u * math.cos(ph * 1.0 + u * 3.7)
            for s_i in range(SEGS + 1):
                th = 2 * math.pi * s_i / SEGS
                wave = 1 + 0.10 * math.sin(3 * th - 6 * math.pi * u + ph) + 0.05 * math.sin(7 * th + 4 * math.pi * u - 2 * ph)
                twist = th + 1.6 * u + 0.4 * math.sin(ph + u * 3)
                r = rad * wave
                x, y = cx + r * math.cos(twist), cy + r * math.sin(twist)
                verts.append((x, y, z))
                norms.append((math.cos(twist), math.sin(twist), -0.35))
        frames.append((verts, norms))
    tris, st = [], []
    for r_i in range(RINGS + 1):
        for s_i in range(SEGS + 1):
            st.append((3.0 * s_i / SEGS, 1.6 * r_i / RINGS))
    for r_i in range(RINGS):
        for s_i in range(SEGS):
            a = r_i * (SEGS + 1) + s_i
            b = a + 1
            c = a + SEGS + 1
            d = c + 1
            tris += [(a, c, b), (b, c, d)]
    surf = dict(name="tornado", shader="progs/jbm_tornado_a", tris=tris, st=st, frames=frames)
    md3lib.write(os.path.join(progs, "jbm_tornado.md3"), dict(name="jbm_tornado", surfaces=[surf], nframes=TFRAMES))

    # textures: streaky water with foam crests (tileable), one per style
    sz = 256
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32) / sz
    n1 = np.zeros((sz, sz), np.float32)
    for k in range(1, 6):
        n1 += np.sin(2 * math.pi * (k * xx * 3 + 2 * yy * k + rng.random())) / k
    tiled = np.tile(rng.random((sz, sz)).astype(np.float32), (3, 3))        # wrap-around blur: tile, blur, cut out
    streak = cv2.GaussianBlur(tiled, (0, 0), sigmaX=1.0, sigmaY=9.0)[sz:2 * sz, sz:2 * sz]
    streak = (streak - streak.min()) / (streak.max() - streak.min())
    crest = np.clip((np.sin(2 * math.pi * (yy * 4 + 0.6 * n1 * 0.15)) - 0.55) / 0.45, 0, 1)
    base_a = np.clip(0.35 + 0.45 * streak + 0.5 * crest, 0, 1)
    styles = {"a": ((20, 110, 235), (190, 240, 255)), "b": ((40, 170, 190), (255, 140, 230)),
              "c": ((8, 40, 150), (120, 200, 255))}
    with open(os.path.join(scripts, "johnbomb_world.shader"), "w", newline="\n") as sh:
        sh.write("// written by mm_tools/johnbomb/build_jbm_world.py: the John Bomb's water tornado\n")
        for key, (deep, foam) in styles.items():
            t = (streak * 0.6 + crest * 0.8)[..., None]
            col = np.array(deep, np.float32) * (1 - np.clip(t, 0, 1)) + np.array(foam, np.float32) * np.clip(t, 0, 1)
            img = np.dstack([np.clip(col, 0, 255).astype(np.uint8), np.round(base_a * 255).astype(np.uint8)])
            Image.fromarray(img, "RGBA").save(os.path.join(progs, "jbm_tornado_%s.png" % key))
            name = "progs/jbm_tornado_%s" % key
            sh.write("%s\n{\n\tcull none\n\tdeformVertexes wave 60 sin 0 3 0 0.7\n\t{\n\t\tmap %s\n\t\tblendfunc blend\n"
                     "\t\ttcMod scroll 0.35 -1.1\n\t\trgbGen identity\n\t}\n\t{\n\t\tmap %s\n\t\tblendfunc add\n"
                     "\t\ttcMod scroll -0.2 -1.7\n\t\ttcMod scale 1.7 1.3\n\t\trgbGen wave sin 0.35 0.15 0 1.3\n\t}\n}\n"
                     % (name, name, name))
    for k, key in enumerate("abc"):
        with open(os.path.join(progs, "jbm_tornado.md3_%d.skin" % k), "w", newline="\n") as f:
            f.write("tornado,progs/jbm_tornado_%s\n" % key)
    print("jbm_tornado.md3: %d frames, %d tris, 3 skins" % (TFRAMES, len(tris)))


# ---------------------------------------------------------------- the riders
# The user's "Paycheck Rider" HD sprite (8 directions x 48 frames: ride 20, wave 12, hit 6, crash 10), built from their
# own turnaround video and hosted on the BAKOQUAKE VPS; it is not in git. Pinned by sha256.
RIDER_URL = "https://bakersfield.larrywew.fun/paycheck_rider/paycheck_rider_hd.spr32"
RIDER_SHA = "88ad8e6153c6d69831306e7ee31fe80b5f77caafc8354aa812e3c723ba620a2c"


def rider_sprite(progs):
    cache = os.path.join(WORK, "ext", "paycheck_rider_hd.spr32")
    if not os.path.exists(cache):
        os.makedirs(os.path.dirname(cache), exist_ok=True)
        urllib.request.urlretrieve(RIDER_URL, cache + ".tmp")
        os.replace(cache + ".tmp", cache)
    with open(cache, "rb") as f:
        got = hashlib.sha256(f.read()).hexdigest()
    if got != RIDER_SHA:
        sys.exit("paycheck_rider_hd.spr32: sha256 %s, expected %s (%s)" % (got, RIDER_SHA, cache))
    shutil.copyfile(cache, os.path.join(progs, "paycheck_rider_hd.spr32"))
    print("paycheck_rider_hd.spr32 copied (sha256 ok)")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--game", default=os.path.join(WORK, "game"))
    ap.add_argument("--pk3dir", default=jk.GAME_DIR)
    args = ap.parse_args()
    progs = os.path.join(args.game, "progs")
    scripts = os.path.join(args.game, "scripts")
    preview = os.path.join(WORK, "preview_world")
    for d in (progs, scripts, preview):
        os.makedirs(d, exist_ok=True)
    lit_sprite(progs, preview, bomb_sprite(progs, preview))
    head_sprite(progs, preview)
    can_model(progs, preview, args.pk3dir)
    tornado_model(progs, scripts, preview)
    rider_sprite(progs)


if __name__ == "__main__":
    main()
