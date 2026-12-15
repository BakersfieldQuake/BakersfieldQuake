#!/usr/bin/env python3
"""Build zz_vehstatic.pk3: one-frame copies of the detailed vehicle models (progs/st_<name>.md3), for parked and far away ones.

    python -I source/mm_tools/vehicle_feel/build_vehstatic_pk3.py <pk3> [<pk3> ...] <out.pk3>

The engine works out every vertex of a model with more than one frame again on every screen frame, on the processor, whether
it moves or not. A go-kart has 11,000 to 21,000 triangles and downtown has 39 of them parked. A model with a single frame goes
to the graphics card once. The copy is frame 0 of the original, which is the pose a parked one stands in, so it looks the same.
vehicles.qc (Veh_Customize) and jess_jet.qc choose which of the two a player is sent.

Pk3s are searched in the engine's order (a later name wins). Standard library only, byte-identical output for the same inputs.
"""
import os, struct, sys, zipfile

MODELS = ["gokart_%d" % i for i in range(1, 7)] + ["jess_jet"] + \
         ["veh_" + k for k in ("van", "sedan", "coupe", "truck", "gtcar", "schoolbus", "hdtruck", "tuktuk")]


def one_frame(d, name):
    """the md3 with frame 0 only"""
    magic, ver, _, flags, frames, tags, surfs, skins, o_fr, o_tag, o_surf, _ = struct.unpack_from("<4si64s9i", d, 0)
    assert magic == b"IDP3" and ver == 15, name
    out, o = b"", o_surf
    for _ in range(surfs):
        ident, sname, sfl, snf, nsh, nv, nt, o_t, o_sh, o_st, o_x, end = struct.unpack_from("<4s64s10i", d, o)
        sh, tri = d[o + o_sh:o + o_sh + 68 * nsh], d[o + o_t:o + o_t + 12 * nt]
        st, xyz = d[o + o_st:o + o_st + 8 * nv], d[o + o_x:o + o_x + 8 * nv]
        a = 108; b = a + len(sh); c = b + len(tri); e = c + len(st); f = e + len(xyz)
        out += struct.pack("<4s64s10i", ident, sname, sfl, 1, nsh, nv, nt, b, a, c, e, f) + sh + tri + st + xyz
        o += end
    tag = d[o_tag:o_tag + 112 * tags]
    head = 108; t = head + 56; s = t + len(tag)
    return struct.pack("<4si64s9i", b"IDP3", 15, name.encode()[:63].ljust(64, b"\0"), flags, 1, tags, surfs, skins,
                       head, t, s, s + len(out)) + d[o_fr:o_fr + 56] + tag + out


def main():
    out, paths = sys.argv[-1], sorted(sys.argv[1:-1], key=lambda p: os.path.basename(p).lower())
    src = {}
    for p in paths:
        z = zipfile.ZipFile(p)
        for n in z.namelist(): src[n] = z
    ent = {}
    for m in MODELS:
        n = "progs/%s.md3" % m; t = "progs/st_%s.md3" % m
        ent[t] = one_frame(src[n].read(n), t)
        for k in range(4):
            if "%s_%d.skin" % (n, k) in src: ent["%s_%d.skin" % (t, k)] = src["%s_%d.skin" % (n, k)].read("%s_%d.skin" % (n, k))
    with zipfile.ZipFile(out, "w") as z:
        for n in sorted(ent):
            i = zipfile.ZipInfo(n, date_time=(1980, 1, 1, 0, 0, 0)); i.external_attr = 0o644 << 16; i.create_system = 3
            i.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(i, ent[n], compresslevel=9)
    print(out, len(ent), "files", os.path.getsize(out), "bytes")


if __name__ == "__main__":
    main()
