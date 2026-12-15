#!/usr/bin/env python3
"""Build zz_vehfeel.pk3: the vehicles' own sounds (assets/*.ogg -> sound/vehsnd/) and the go-kart rocket launcher.

    python -I source/mm_tools/vehicle_feel/build_vehfeel_pk3.py <out.pk3>

Standard library only, and byte-identical output for the same inputs (fixed dates, sorted entries, stored oggs).

progs/gokart_rack.md3 is in kart space (+x ahead, origin on the ground under the kart), so the QC only copies the kart's
origin and angles. Frames 0..3: how many rockets are loaded (first the middle tube, then the right, then the left;
they leave in the opposite order, see GK_RocketMuzzle).
"""
import math, os, struct, sys, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
TILT = math.radians(5)
TUBES = (0.0, -9.0, 9.0)          # y of the middle, right and left tube
CX, CZ = -31.0, 43.0                # middle of the tubes
HALF, RAD = 12.5, 3.7

# 8 colour cells across a 64x8 texture
COL = {"steel": (96, 102, 110), "dark": (28, 30, 34), "yellow": (232, 176, 24), "red": (206, 30, 22),
       "white": (222, 222, 214), "black": (14, 14, 16), "olive": (74, 86, 52), "orange": (240, 112, 20)}
CELL = list(COL)


def tga():
    w, h = 64, 8
    px = bytearray()
    for y in range(h):
        for x in range(w):
            r, g, b = COL[CELL[x // 8]]
            k = 1.0 + (0.10 if (x * 7 + y * 13) % 11 < 3 else 0) - (0.12 if y in (0, 7) else 0)     # a little wear
            px += bytes(max(0, min(255, int(c * k))) for c in (b, g, r))
    return struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 24, 0x20) + bytes(px)


class Mesh:
    def __init__(self): self.v, self.n, self.uv, self.t, self.rocket = [], [], [], [], []

    def face(self, pts, col, rocket=-1):
        a, b, c = pts[0], pts[1], pts[2]
        u = [b[i] - a[i] for i in range(3)]; w = [c[i] - a[i] for i in range(3)]
        n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]]
        l = math.sqrt(sum(x * x for x in n)) or 1; n = [x / l for x in n]
        i0 = len(self.v)
        for p in pts:
            self.v.append(p); self.n.append(n); self.uv.append(((CELL.index(col) + 0.5) / 8, 0.5)); self.rocket.append(rocket)
        for i in range(1, len(pts) - 1): self.t.append((i0, i0 + i + 1, i0 + i))       # md3: clockwise is the front

    def box(self, lo, hi, col):
        x0, y0, z0 = lo; x1, y1, z1 = hi
        for q in (((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)), ((x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)),
                  ((x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1)), ((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)),
                  ((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)), ((x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0))):
            self.face(q, col)

    def ring(self, y, x0, r0, x1, r1, col, rocket=-1, inside=False, seg=10):
        """a band of a cone along the tilted tube axis"""
        for k in range(seg):
            a0, a1 = 2 * math.pi * k / seg, 2 * math.pi * (k + 1) / seg
            q = [axis(y, x0, r0, a0), axis(y, x1, r1, a0), axis(y, x1, r1, a1), axis(y, x0, r0, a1)]
            if not inside: q = q[::-1]
            if r0 == 0: q = [q[0], q[1], q[2]] if not inside else q[:3]
            self.face(q, col, rocket)

    def disc(self, y, x, r, col, rocket=-1, ahead=True, seg=10):
        p = [axis(y, x, r, 2 * math.pi * k / seg) for k in range(seg)]
        self.face(p if ahead else p[::-1], col, rocket)


def axis(y, along, r, a):
    """point at distance `along` ahead of the tube's middle, r off its axis"""
    ly, lz = r * math.cos(a), r * math.sin(a)
    return (CX + along * math.cos(TILT) - lz * math.sin(TILT), y + ly, CZ + along * math.sin(TILT) + lz * math.cos(TILT))


def build():
    m = Mesh()
    m.box((-36, -2.0, 20), (-31, 2.0, 38.5), "steel")                # post
    m.box((-40, -13, 19), (-24, -10, 22), "dark"); m.box((-40, 10, 19), (-24, 13, 22), "dark")
    m.box((-35, -13, 20), (-30, 13, 22.5), "steel")
    m.box((-39, -13.2, 37), (-36, 13.2, 39.3), "yellow"); m.box((-26, -13.2, 38), (-23, 13.2, 40.3), "yellow")
    for i, y in enumerate(TUBES):
        m.ring(y, -HALF, RAD, HALF - 2.5, RAD, "olive")
        m.ring(y, HALF - 2.5, RAD + 0.5, HALF, RAD + 0.5, "yellow")
        m.ring(y, -HALF, RAD + 0.5, -HALF + 2, RAD + 0.5, "dark")
        m.ring(y, HALF, RAD + 0.5, HALF, RAD - 0.9, "yellow")
        m.ring(y, HALF, RAD - 0.9, HALF - 9, RAD - 0.9, "black", inside=True)
        m.disc(y, HALF - 9, RAD - 0.9, "black")
        m.disc(y, -HALF, RAD + 0.5, "black", ahead=False)
        r = 2.7                                                     # the rocket
        m.disc(y, -HALF - 0.6, r, "red", i, ahead=False)            # its motor, seen from the chase camera
        m.disc(y, -HALF - 0.9, r * 0.5, "yellow", i, ahead=False)
        m.ring(y, HALF - 8, r, HALF + 1.5, r, "white", i)
        m.ring(y, HALF + 1.5, r, HALF + 3, r, "orange", i)
        m.ring(y, HALF + 3, r, HALF + 6.5, r * 0.62, "red", i)
        m.ring(y, HALF + 6.5, r * 0.62, HALF + 8.5, 0.05, "red", i)
    return m


def enc_normal(n):
    if abs(n[0]) < 1e-6 and abs(n[1]) < 1e-6: return 0 if n[2] > 0 else 32768
    lng = int(round(math.atan2(n[1], n[0]) * 255 / (2 * math.pi))) & 255
    lat = int(round(math.acos(max(-1, min(1, n[2]))) * 255 / (2 * math.pi))) & 255
    return (lat << 8) | lng


def md3(m, frames=4, shader="progs/gokart_rack"):
    def s(t, n): return t.encode()[:n - 1].ljust(n, b"\0")
    nv = len(m.v); fr, xyz = [], []
    for f in range(frames):
        pts = []
        for p, rk in zip(m.v, m.rocket):
            if rk >= f: p = axis(TUBES[rk], -2, 0, 0)               # not loaded: folded away inside the tube
            pts.append(p)
        lo = [min(p[i] for p in pts) for i in range(3)]; hi = [max(p[i] for p in pts) for i in range(3)]
        rad = max(math.sqrt(sum(c * c for c in p)) for p in pts)
        fr.append(struct.pack("<10f16s", *lo, *hi, 0, 0, 0, rad, s("f%d" % f, 16)))
        xyz.append(b"".join(struct.pack("<3hH", *(int(round(c * 64)) for c in p), enc_normal(n)) for p, n in zip(pts, m.n)))
    tris = b"".join(struct.pack("<3i", *t) for t in m.t); st = b"".join(struct.pack("<2f", *u) for u in m.uv)
    sh = struct.pack("<64si", s(shader, 64), 0); x = b"".join(xyz)
    o_sh = 108; o_t = o_sh + len(sh); o_st = o_t + len(tris); o_x = o_st + len(st); end = o_x + len(x)
    surf = struct.pack("<4s64s10i", b"IDP3", s("rack", 64), 0, frames, 1, nv, len(m.t), o_t, o_sh, o_st, o_x, end) + sh + tris + st + x
    o_s = 108 + 56 * frames
    return struct.pack("<4si64s9i", b"IDP3", 15, s("progs/gokart_rack.md3", 64), 0, frames, 0, 1, 0, 108, o_s, o_s, o_s + len(surf)) + b"".join(fr) + surf


SHADER = """// written by source/mm_tools/vehicle_feel/build_vehfeel_pk3.py
progs/gokart_rack
{
	cull none
	{
		map progs/gokart_rack
		rgbGen lightingDiffuse
	}
}
"""


def main():
    out = sys.argv[1]
    ent = {"progs/gokart_rack.md3": md3(build()), "progs/gokart_rack.tga": tga(), "scripts/gokart_rack.shader": SHADER.encode()}
    a = os.path.join(HERE, "assets")
    for f in sorted(os.listdir(a)):
        if f.endswith(".ogg"): ent["sound/vehsnd/" + f] = open(os.path.join(a, f), "rb").read()
    assert len(ent) > 100, "sounds missing"
    with zipfile.ZipFile(out, "w") as z:
        for n in sorted(ent):
            i = zipfile.ZipInfo(n, date_time=(1980, 1, 1, 0, 0, 0)); i.external_attr = 0o644 << 16; i.create_system = 3
            i.compress_type = zipfile.ZIP_STORED
            z.writestr(i, ent[n])
    print(out, len(ent), "files", os.path.getsize(out), "bytes")


if __name__ == "__main__":
    main()
