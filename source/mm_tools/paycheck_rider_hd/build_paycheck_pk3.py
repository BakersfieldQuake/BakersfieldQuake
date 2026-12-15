"""Compile John's directional artwork into Zircon external sprite textures.

The original IDSP supplies the animation table and world-space rectangles.
Zircon looks up <model>_<frame>.png before uploading the embedded pixels.
"""
import argparse
from functools import cache
from io import BytesIO
import math
from pathlib import Path
import struct
from zipfile import ZIP_STORED, ZipFile, ZipInfo

import numpy as np
from PIL import Image, ImageDraw

ART = Path(__file__).with_name("art")
MODEL = "progs/paycheck_rider_hd.spr32"
# External frames are SCALE times the embedded IDSP frame on each axis. The John Bomb precaches the rider on every
# map, so all 384 frames stay resident: 4 cost ~354 MB of textures, 2 costs ~90 MB and is still twice the old art.
SCALE = 2
CLIPS = (("ride", 20), ("wave", 12), ("hit", 6), ("crash", 10))
# Sheet, safe cell bounds, elbow, raised hand, near and far shoes, wheel hubs.
# Coordinates are in source pixels. The cut between rows is below the midpoint.
VIEWS = [
    ("front", (627, 634, 1254, 1254), (1073, 789), (1087, 731), (986, 1148), (882, 1093), ()),
    ("john", (0, 0, 1024, 1536), (897, 415), (938, 249), (646, 1305), (476, 1133), ((234, 1245, 176, 237), (820, 1185, 119, 219))),
    ("front", (627, 0, 1254, 634), (924, 158), (844, 103), (905, 534), (941, 442), ((754, 495, 94, 101), (1075, 507, 98, 100))),
    ("rear", (0, 0, 627, 634), (161, 159), (134, 111), (253, 530), (350, 446), ((211, 477, 38, 89), (365, 509, 50, 106))),
    ("rear", (627, 0, 1254, 634), (781, 162), (760, 114), (873, 531), (967, 469), ()),
    ("rear", (0, 634, 627, 1254), (168, 780), (178, 733), (341, 1083), (268, 1150), ((217, 1135, 72, 101), (437, 1107, 57, 92))),
    ("rear", (627, 634, 1254, 1254), (952, 775), (977, 742), (938, 1094), (965, 1154), ((785, 1123, 103, 101), (1136, 1124, 101, 100))),
    ("front", (0, 634, 627, 1254), (367, 786), (424, 729), (282, 1078), (349, 1141), ((203, 1107, 69, 94), (465, 1126, 88, 108))),
]


@cache
def artwork(direction):
    name, cell, *_ = VIEWS[direction]
    with Image.open(ART / (name + ".png")) as source:
        tile = source.crop(cell)
    x, y, r, b = tile.getchannel("A").point(lambda a: 255 if a > 24 else 0).getbbox()
    return tile.crop((x, y, r, b)), (cell[0] + x, cell[1] + y)


def read_frames(package):
    with ZipFile(package) as archive:
        data = BytesIO(archive.read(MODEL))
    header = struct.unpack("<4siifiiifi", data.read(36))
    if header[:3] != (b"IDSP", 32, 0) or header[6] != 384:
        raise ValueError("Unexpected Paycheck Rider sprite format")
    frames = []
    for _ in range(384):
        group, x, y, w, h = struct.unpack("<5i", data.read(20))
        if group or not 0 < w <= 256 or not 0 < h <= 256:
            raise ValueError("Unexpected Paycheck Rider frame layout")
        frames.append((x, y, Image.frombytes("RGBA", (w, h), data.read(w*h*4))))
    return frames


def posed_sprite(direction, clip, index, count, size):
    source, (x0, y0) = artwork(direction)
    _, _, elbow, hand, foot, far, wheels = VIEWS[direction]
    w, h = size
    sx, sy = w / source.width, h / source.height
    def local(p):
        return (p[0] - x0) * sx, (p[1] - y0) * sy

    # Articulate around the elbow and crank, keeping the hubs and contact
    # points fixed. Project the crank orbit into each of the eight views.
    phase = math.tau * index / count
    side = math.sin(direction * math.pi / 4)
    pad = SCALE * 5
    buf = Image.new("RGBA", (w + 2*pad, h + 2*pad))
    buf.paste(source.resize(size, Image.Resampling.LANCZOS), (pad, pad))
    if clip == "crash":
        return buf.rotate((1 if side >= 0 else -1) * index**2 * 3.6,
                          Image.Resampling.BICUBIC, expand=True)
    # PIL's piecewise quadrilateral mesh interpolates between joint anchors.
    xs = np.linspace(0, buf.width, 31).round().astype(int)
    ys = np.linspace(0, buf.height, 41).round().astype(int)
    x, y = np.meshgrid(xs - pad, ys - pad)
    upper = np.clip((.53*h - y)/(.30*h), 0, 1)
    if clip == "hit":
        kick = (0, .85, 1, .51, .13, 0)[index]
        dx = upper * kick * (side or .5) * 3*SCALE
        dy = upper * kick * -1.8*SCALE
    else:
        dx = upper * 1.35*SCALE * math.sin(phase)
        dy = upper * -.75*SCALE * (1 - math.cos(2*phase))
        ex, ey = local(elbow)
        hx, hy = local(hand)
        reach = math.hypot(hx-ex, hy-ey)
        # Keep the check rigid and blend into the upper sleeve at the joint.
        hand_dist = np.hypot(x-hx, y-hy)
        weight = np.clip((reach + .075*h - hand_dist)/(.104*h), 0, 1)
        swing = .08 if direction in (0, 4) else .18
        angle = (swing if clip == "wave" else .035) * math.sin(phase)
        dx += weight * ((x-ex)*(1-math.cos(angle)) - (y-ey)*math.sin(angle))
        dy += weight * ((y-ey)*(1-math.cos(angle)) + (x-ex)*math.sin(angle))
        for joint, sign in ((foot, 1), (far, -1)):
            fx, fy = local(joint)
            influence = np.maximum(0, 1 - ((x-fx)/(.115*h))**2 - ((y-fy+.05*h)/(.214*h))**2)
            radius = sign * (2.35 if clip == "ride" else 1.2) * SCALE
            dx += influence * radius * side * math.sin(phase)
            dy += influence * radius * math.cos(phase)
    points = np.stack((x + pad - dx, y + pad - dy), axis=-1)
    mesh = [((int(l), int(t), int(xs[i+1]), int(ys[j+1])),
             tuple(points[[j,j+1,j+1,j], [i,i,i+1,i+1]].ravel()))
            for j,t in enumerate(ys[:-1]) for i,l in enumerate(xs[:-1])]
    posed = buf.transform(buf.size, Image.Transform.MESH, mesh, Image.Resampling.BILINEAR)
    if clip in ("ride", "wave"):
        # Moving glints on the projected rims, clipped to the actual metal.
        glints = Image.new("RGBA", buf.size)
        pen = ImageDraw.Draw(glints)
        for cx, cy, rx, ry in wheels:
            a, b = local((cx, cy))
            for n in range(2):
                phi = 180*n - 360*index/count * (1 if side > 0 else -1)
                pen.arc((pad+a-rx*sx, pad+b-ry*sy, pad+a+rx*sx, pad+b+ry*sy),
                        phi, phi+15, (255, 230, 160, 165), max(1, round(.75*SCALE)))
        lit = Image.alpha_composite(posed, glints)
        lit.putalpha(posed.getchannel("A"))
        return lit
    if clip == "hit" and 0 < index < 5:
        flash = Image.new("RGBA", posed.size, (255, 49, 18))
        flash.putalpha(posed.getchannel("A"))
        return Image.blend(posed, flash, (.35, .25, .16, .07)[index-1])
    return posed


def render(frames):
    offset = 0
    for clip, count in CLIPS:
        for d in range(8):
            base = offset + d * count
            tile, _ = artwork(d)
            poses = frames[base:base+count]
            # Common extents per direction prevent angle and clip changes
            # from shifting the wheels around the world-space origin.
            bounds = [frames[start+d*n+k] for start,n in ((0,20),(160,12),(256,6)) for k in range(n)]
            left = max(x for x,y,im in bounds)
            right = min(x+im.width for x,y,im in bounds)
            if d == 0:
                right -= 3
            if d == 4:
                left += 2
            top = min(y for x,y,im in bounds)
            height = (top-3) * SCALE
            width = min((right-left-2)*SCALE, round(height*tile.width/tile.height))
            for k, (ox,oy,old) in enumerate(poses):
                # Preserve the original debris-only frames and blank terminator.
                if clip == "crash" and k >= 6:
                    continue
                pose = posed_sprite(d, clip, k, count, (width,height))
                frame = Image.new("RGBA", (old.width*SCALE, old.height*SCALE))
                if clip == "crash":
                    pose = pose.crop(pose.getbbox())
                    pose.thumbnail(frame.size, Image.Resampling.LANCZOS)
                    frame.paste(pose, ((frame.width-pose.width)//2, frame.height-pose.height))
                    if k >= 3:
                        # Blend into the original wheel, checks and particle burst.
                        burst = old.resize(frame.size, Image.Resampling.BICUBIC)
                        frame = Image.blend(frame.convert("RGBa"), burst.convert("RGBa"),
                                            (k-2)/4).convert("RGBA")
                else:
                    px = (left+right-2*ox)*SCALE//2 - pose.width//2
                    frame.paste(pose, (px, oy*SCALE-height-5*SCALE))
                yield base+k, frame
        offset += 8 * count


def compile_texture(frame):
    # Fullbright sprites need the same HDR exposure as the original rider.
    rgb = np.array(frame)
    rgb[rgb[:, :, 3] < 8] = 0
    rgb[rgb[:, :, 3] >= 244, 3] = 255
    image = Image.fromarray(rgb).quantize(colors=256, method=Image.Quantize.FASTOCTREE)
    palette = np.array(image.getpalette("RGBA"), dtype=np.uint16).reshape(-1, 4)
    palette[:, :3] = (palette[:, :3]*55 + 50)//100
    image.putpalette(palette.astype(np.uint8).tobytes(), rawmode="RGBA")
    output = BytesIO()
    image.save(output, "PNG", compress_level=9)
    return output.getvalue()


def build(package, output):
    frames = read_frames(package)
    textures = {f"{MODEL}_{i}.png": compile_texture(im) for i, im in render(frames)}
    with ZipFile(output, "w") as archive:
        for name in sorted(textures):
            info = ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            info.compress_type = ZIP_STORED
            archive.writestr(info, textures[name])
    print(f"{output}: {len(textures)} external rider frames")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("johnbomb", type=Path)
    parser.add_argument("output", type=Path)
    options = parser.parse_args()
    build(options.johnbomb, options.output)
