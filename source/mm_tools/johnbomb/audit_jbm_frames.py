"""Audit material for the John Bomb held-model frames (build_jbm_view.py output): per-clip contact sheets and per-frame
metrics, so a reviewer can catch bad crops, cut-off limbs, pops and broken frames.

For every set and clip it writes build/johnbomb/audit/<set>_<nn>_<clip>.jpg: every frame of the clip, in order,
composited on a checkerboard at its true place on a 16:9 screen (the visible screen is the inner rectangle; the card's
own rectangle is outlined), each tile numbered with its skin index. And build/johnbomb/audit/metrics.json + .txt with,
per frame: alpha area, bbox, centroid, how many opaque pixels sit on each edge of the card (a limb cut by the card edge
shows as edge pixels that are ON screen), the jump in centroid / area from the previous frame of the same clip, and
the mean absolute pixel difference from the previous frame (0 = a duplicated frame, very large = a pop).

python3 audit_jbm_frames.py [--sets A,B,C]
"""
import argparse
import json
import os
import sys
from multiprocessing import Pool

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build_jbm_view as bv  # noqa: E402

WORK = bv.WORK
OUT = os.path.join(WORK, "audit")
SW, SH = 640, 360          # the screen in a tile
PAD = 40                   # off-screen margin shown round it


def load_full(sid, i):
    return cv2.cvtColor(cv2.imread(os.path.join(WORK, "full", sid, "%03d.png" % i), cv2.IMREAD_UNCHANGED),
                        cv2.COLOR_BGRA2RGBA)


def frame_metrics(args):
    sid, i, fam = args
    fr = load_full(sid, i)
    a = fr[..., 3]
    h, w = a.shape
    s, ox, oy = bv.place_of(fam)
    ys, xs = np.nonzero(a > 40)
    m = dict(i=i, area=int(len(xs)))
    if len(xs):
        m["bbox"] = [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())]
        m["cx"], m["cy"] = float(xs.mean()), float(ys.mean())
        # opaque pixels on each canvas edge, and how many of those are inside the visible screen
        vis = []
        for name, sel in (("top", (0, slice(None))), ("bottom", (h - 1, slice(None))), ("left", (slice(None), 0)),
                          ("right", (slice(None), w - 1))):
            line = a[sel] > 100
            idx = np.nonzero(line)[0]
            if name in ("top", "bottom"):
                px = (ox + idx * s) * SH
                py = np.full(len(idx), (oy + (0 if name == "top" else h - 1) * s) * SH)
            else:
                px = np.full(len(idx), (ox + (0 if name == "left" else w - 1) * s) * SH)
                py = (oy + idx * s) * SH
            on = int(((px >= 0) & (px < SH * bv.SCREEN_W) & (py >= 0) & (py < SH)).sum())
            m["edge_" + name] = int(line.sum())
            m["edge_" + name + "_onscreen"] = on
    return m


def tile(sid, i, fam, label):
    fr = load_full(sid, i)
    s, ox, oy = bv.place_of(fam)
    W, H = int(SH * bv.SCREEN_W), SH
    m = np.float32([[s * SH, 0, ox * SH + PAD], [0, s * SH, oy * SH + PAD]])
    out = bv.warp_rgba(fr, m, (W + 2 * PAD, H + 2 * PAD))
    yy, xx = np.mgrid[0:H + 2 * PAD, 0:W + 2 * PAD]
    chk = ((yy // 12 + xx // 12) % 2).astype(np.float32)
    bg = np.dstack([90 + 40 * chk, 90 + 40 * chk, 100 + 40 * chk])
    bg[:PAD], bg[-PAD:], bg[:, :PAD], bg[:, -PAD:] = 40, 40, 40, 40     # off screen: dark
    al = out[..., 3:4].astype(np.float32) / 255.0
    comp = (out[..., :3] * al + bg * (1 - al)).astype(np.uint8)
    cv2.rectangle(comp, (PAD, PAD), (PAD + W - 1, PAD + H - 1), (255, 255, 0), 1)
    # the canvas rectangle
    cw, ch = bv.CANVAS[fam]
    x0, y0 = int(ox * SH + PAD), int(oy * SH + PAD)
    x1, y1 = int((ox + cw * s) * SH + PAD), int((oy + ch * s) * SH + PAD)
    cv2.rectangle(comp, (x0, y0), (x1, y1), (255, 0, 255), 1)
    cv2.putText(comp, label, (PAD + 6, PAD + 22), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (255, 255, 255), 2)
    return comp


def sheet_job(args):
    sid, fam, c, n_clip, path = args
    tiles = []
    for k in range(c["first"], c["first"] + c["count"]):
        tiles.append(cv2.resize(tile(sid, k, fam, "%s #%d (%d)" % (sid, k, k - c["first"])), None, fx=0.5, fy=0.5))
    cols = 6
    while len(tiles) % cols:
        tiles.append(np.zeros_like(tiles[0]))
    rows = [np.hstack(tiles[r * cols:(r + 1) * cols]) for r in range(len(tiles) // cols)]
    cv2.imwrite(path, cv2.cvtColor(np.vstack(rows), cv2.COLOR_RGB2BGR), [cv2.IMWRITE_JPEG_QUALITY, 82])
    return path


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sets", default="A,B,C")
    args = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(WORK, "manifest.json")) as f:
        manifest = json.load(f)
    report = {}
    lines = []
    jobs = []
    for sid in [s.strip() for s in args.sets.split(",") if s.strip()]:
        m = manifest["sets"][sid]
        fam = m["fam"]
        with Pool(12) as pool:
            mets = pool.map(frame_metrics, [(sid, i, fam) for i in range(m["frames"])])
        for n_clip, c in enumerate(m["clips"]):
            prev = None
            for i in range(c["first"], c["first"] + c["count"]):
                cur = mets[i]
                cur["clip"] = c["name"]
                if prev is not None and "cx" in cur and "cx" in prev:
                    cur["d_centroid"] = float(np.hypot(cur["cx"] - prev["cx"], cur["cy"] - prev["cy"]))
                    cur["d_area"] = float(cur["area"] / max(1, prev["area"]) - 1)
                    a = load_full(sid, i).astype(np.float32)
                    b = load_full(sid, i - 1).astype(np.float32)
                    cur["mad"] = float(np.abs(a - b).mean())
                prev = cur
            path = os.path.join(OUT, "%s_%02d_%s.jpg" % (sid, n_clip, c["name"].replace(" ", "_")))
            jobs.append((sid, fam, c, n_clip, path))
        report[sid] = dict(title=m["title"], clips=m["clips"], frames=mets, cards=m.get("cards"))
        lines.append("== set %s %s (%d frames)" % (sid, m["title"], m["frames"]))
        for c in m["clips"]:
            lines.append("-- clip %s: skins %d..%d, %d frames at %g fps (%s)%s" % (
                c["name"], c["first"], c["first"] + c["count"] - 1, c["count"], c["fps"], c["play"],
                "".join(" %s=%s" % (k, c[k]) for k in ("lit", "release") if k in c)))
            for i in range(c["first"], c["first"] + c["count"]):
                x = mets[i]
                flags = []
                for e in ("top", "bottom", "left", "right"):
                    if x.get("edge_%s_onscreen" % e, 0) > 3:
                        flags.append("ON-SCREEN %s EDGE CUT (%d px)" % (e, x["edge_%s_onscreen" % e]))
                if x["area"] < 2000:
                    flags.append("NEARLY EMPTY")
                if x.get("mad", 1) < 0.05:
                    flags.append("DUPLICATE OF PREVIOUS")
                if x.get("d_centroid", 0) > 40:
                    flags.append("CENTROID JUMP %.0f px" % x["d_centroid"])
                if abs(x.get("d_area", 0)) > 0.25:
                    flags.append("AREA JUMP %+.0f%%" % (100 * x["d_area"]))
                lines.append("  #%03d area %7d  dC %6.1f  dA %+6.1f%%  mad %5.2f  edges t%d/b%d/l%d/r%d (on-screen t%d/b%d/l%d/r%d)  %s" % (
                    i, x["area"], x.get("d_centroid", 0), 100 * x.get("d_area", 0), x.get("mad", 0),
                    x.get("edge_top", 0), x.get("edge_bottom", 0), x.get("edge_left", 0), x.get("edge_right", 0),
                    x.get("edge_top_onscreen", 0), x.get("edge_bottom_onscreen", 0), x.get("edge_left_onscreen", 0),
                    x.get("edge_right_onscreen", 0), "; ".join(flags)))
    with Pool(8) as pool:
        for p in pool.imap_unordered(sheet_job, jobs):
            print("  sheet", os.path.basename(p), flush=True)
    with open(os.path.join(OUT, "metrics.json"), "w") as f:
        json.dump(report, f, indent=1)
    with open(os.path.join(OUT, "metrics.txt"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print("audit material in", OUT)


if __name__ == "__main__":
    main()
