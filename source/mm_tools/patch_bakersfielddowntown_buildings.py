#!/usr/bin/env python3
"""Idempotently carve ground-floor procedural interiors & destructible walls
(`func_bako_wall` bays + `func_wall` hollow interiors) into all solid
city blocks of `maps/bakersfielddowntown.bsp`.

Features:
  - Preserves LUMP_LIGHTING & original LUMP_FACES indices 0..N-1 (safe for .lit)
  - Carves exact AABB interiors & wall bays in hull0 (NODES/LEAFS), hull1 & hull2 (CLIPNODES)
  - Extends LUMP_VISIBILITY (PVS) with the new room clusters so breached interiors
    and streets render seamlessly from both inside and outside without PVS pop-out
  - Clips original worldspawn ground-floor facade faces into modular `func_bako_wall`
    brush entities so unbreached buildings keep 100% original textures & trims
  - Idempotent: re-running on an already-patched BSP exits byte-identically

Usage:
  python -I source/mm_tools/patch_bakersfielddowntown_buildings.py [path/to/bakersfielddowntown.bsp] [--check-idempotent]
"""
from __future__ import annotations

import argparse
import hashlib
import math
import os
import re
import struct
import time
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
MOD = HERE.parent.parent
DEFAULT_BSP = MOD / "maps" / "bakersfielddowntown.bsp"

WALL_T = 44.0
CORNER_PIER = 72.0
FLOOR_H = 156.0
MAX_BLOCKS = 24

# Skip scripted landmark destruction zones so Fox/Padre/etc. stay pristine
EXCLUDE_ZONES = (
    (-11200.0, -1850.0, -9000.0, -250.0),   # Fox Theater
    (-10550.0, -6100.0, -9000.0, -4500.0),  # Padre Hotel
    (-12400.0, -3000.0, -9800.0, -2400.0),  # Jerry's strip
    (-6200.0, 2200.0, -4900.0, 3000.0),     # Dagny's
)


# ---------------------------------------------------------------------------
# BSP2 Struct & Geometry Helpers
# ---------------------------------------------------------------------------

def _fmt_ent(kv: dict[str, str]) -> str:
    return "{\n" + "".join(f'"{k}" "{v}"\n' for k, v in kv.items()) + "}"


def _parse_miptex_map(lump2: bytes) -> dict[str, int]:
    n = struct.unpack_from("<i", lump2, 0)[0]
    offs = struct.unpack_from(f"<{n}i", lump2, 4)
    out: dict[str, int] = {}
    for i, o in enumerate(offs):
        if o >= 0:
            name = lump2[o : o + 16].split(b"\x00", 1)[0].decode("latin1")
            if name not in out:
                out[name] = i
    return out


def _pick_interior_tex(mip_map: dict[str, int], kind: str) -> str:
    kws = {
        "floor": ("dg_conc_flr", "nl_woodflr", "gt_checkflr", "fx_tile", "conc", "flr", "floor", "wood"),
        "ceil": ("dd_ceil_tl", "fx_lobceil", "sn_ceil_dk", "ceil", "plaster", "stuc"),
        "wall": ("jr_redbrick", "sd_brick_int", "dd_brick_s", "brick", "stuc", "wall", "conc"),
    }[kind]
    for kw in kws:
        for name in mip_map:
            if kw in name.lower() and not name.startswith("{") and not name.startswith("sky"):
                return name
    for name in mip_map:
        if not name.startswith("{") and not name.startswith("sky") and "trigger" not in name.lower():
            return name
    return next(iter(mip_map))


def _load_lit_bytes(bsp_path: Path) -> bytes | None:
    lit_file = bsp_path.with_suffix(".lit")
    if lit_file.is_file():
        return lit_file.read_bytes()
    pk3 = bsp_path.parent.parent / "bakersfield.pk3"
    if pk3.is_file():
        with zipfile.ZipFile(pk3, "r") as zf:
            for nm in ("maps/bakersfielddowntown.lit", f"maps/{bsp_path.stem}.lit"):
                if nm in zf.namelist():
                    return zf.read(nm)
    return None


def _find_neutral_lightofs(lump8: bytes, lit_bytes: bytes | None = None) -> int:
    if len(lump8) < 324:
        return -1
    if lit_bytes is not None and len(lit_bytes) >= 8 + 324 * 3:
        lit_body = lit_bytes[8:]
        max_ofs = min(len(lump8) - 324, len(lit_body) // 3 - 324)
        for max_var, lo, hi in ((8, 100, 155), (18, 85, 170), (32, 65, 185)):
            for ofs in range(0, max_ofs, 16):
                w24 = lit_body[ofs * 3 : (ofs + 324) * 3]
                if max(w24) - min(w24) <= max_var:
                    avg = sum(w24) / len(w24)
                    if lo <= avg <= hi:
                        return ofs
    for lo, hi in ((85, 135), (65, 155), (40, 180)):
        for ofs in range(0, len(lump8) - 324, 32):
            win = lump8[ofs : ofs + 324]
            if min(win) >= lo and max(win) <= hi:
                return ofs
    return 0


def _clip_poly_halfspace(verts: list[tuple[float, float, float]], axis: int, val: float, keep_ge: bool) -> list[tuple[float, float, float]]:
    """Sutherland-Hodgman clip convex 3D polygon against axis >= val or axis <= val."""
    if len(verts) < 3:
        return []
    eps = 0.05

    def inside(p: tuple[float, float, float]) -> bool:
        return (p[axis] >= val - eps) if keep_ge else (p[axis] <= val + eps)

    out: list[tuple[float, float, float]] = []
    n = len(verts)
    for i in range(n):
        a = verts[i]
        b = verts[(i + 1) % n]
        ia = inside(a)
        ib = inside(b)
        if ia:
            out.append(a)
            if not ib:
                da = a[axis] - val
                db = b[axis] - val
                t = da / (da - db) if abs(da - db) > 1e-9 else 0.5
                t = max(0.0, min(1.0, t))
                out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t))
        elif ib:
            da = a[axis] - val
            db = b[axis] - val
            t = da / (da - db) if abs(da - db) > 1e-9 else 0.5
            t = max(0.0, min(1.0, t))
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t))

    # Deduplicate tiny edges
    clean: list[tuple[float, float, float]] = []
    for p in out:
        if not clean or max(abs(p[0] - clean[-1][0]), abs(p[1] - clean[-1][1]), abs(p[2] - clean[-1][2])) > 0.15:
            clean.append(p)
    if len(clean) >= 2 and max(abs(clean[0][0] - clean[-1][0]), abs(clean[0][1] - clean[-1][1]), abs(clean[0][2] - clean[-1][2])) <= 0.15:
        clean.pop()
    return clean if len(clean) >= 3 else []


def _clip_poly_box(verts: list[tuple[float, float, float]], box: tuple[float, float, float, float, float, float]) -> list[tuple[float, float, float]]:
    x0, y0, z0, x1, y1, z1 = box
    res = list(verts)
    for ax, v, kge in ((0, x0, True), (0, x1, False), (1, y0, True), (1, y1, False), (2, z0, True), (2, z1, False)):
        res = _clip_poly_halfspace(res, ax, v, kge)
        if not res:
            return []
    return res


def _subtract_box_from_poly(verts: list[tuple[float, float, float]], box: tuple[float, float, float, float, float, float]) -> list[list[tuple[float, float, float]]]:
    """Return convex pieces of `verts` strictly outside `box`."""
    x0, y0, z0, x1, y1, z1 = box
    rem = list(verts)
    pieces: list[list[tuple[float, float, float]]] = []
    for ax, v, outside_ge, inside_ge in (
        (0, x0, False, True),
        (0, x1, True, False),
        (1, y0, False, True),
        (1, y1, True, False),
        (2, z0, False, True),
        (2, z1, True, False),
    ):
        out_p = _clip_poly_halfspace(rem, ax, v, outside_ge)
        if out_p:
            pieces.append(out_p)
        rem = _clip_poly_halfspace(rem, ax, v, inside_ge)
        if not rem:
            break
    return pieces


def _box_overlap(a: tuple[float, float, float, float, float, float], b: tuple[float, float, float, float, float, float], eps: float = 0.01) -> bool:
    return (
        a[3] > b[0] + eps and a[0] < b[3] - eps
        and a[4] > b[1] + eps and a[1] < b[4] - eps
        and a[5] > b[2] + eps and a[2] < b[5] - eps
    )


def _box_inside(a: tuple[float, float, float, float, float, float], b: tuple[float, float, float, float, float, float], eps: float = 0.01) -> bool:
    return (
        a[0] >= b[0] - eps and a[3] <= b[3] + eps
        and a[1] >= b[1] - eps and a[4] <= b[4] + eps
        and a[2] >= b[2] - eps and a[5] <= b[5] + eps
    )


def _clip_aabb_by_plane(aabb: tuple[float, float, float, float, float, float], plane: tuple[float, float, float, float, int]):
    """Clip axis-aligned box by Quake plane for front (>=0) and back (<0) sub-AABBs cleanly."""
    nx, ny, nz, d, ptype = plane
    x0, y0, z0, x1, y1, z1 = aabb
    if ptype == 0:
        if x1 <= d:
            return None, aabb
        if x0 >= d:
            return aabb, None
        return (d, y0, z0, x1, y1, z1), (x0, y0, z0, d, y1, z1)
    if ptype == 1:
        if y1 <= d:
            return None, aabb
        if y0 >= d:
            return aabb, None
        return (x0, d, z0, x1, y1, z1), (x0, y0, z0, x1, d, z1)
    if ptype == 2:
        if z1 <= d:
            return None, aabb
        if z0 >= d:
            return aabb, None
        return (x0, y0, d, x1, y1, z1), (x0, y0, z0, x1, y1, d)

    # Arbitrary plane: test 8 AABB corners
    min_dot = (
        (nx * x0 if nx > 0 else nx * x1)
        + (ny * y0 if ny > 0 else ny * y1)
        + (nz * z0 if nz > 0 else nz * z1)
        - d
    )
    max_dot = (
        (nx * x1 if nx > 0 else nx * x0)
        + (ny * y1 if ny > 0 else ny * y0)
        + (nz * z1 if nz > 0 else nz * z0)
        - d
    )
    if min_dot >= -0.05:
        return aabb, None
    if max_dot <= 0.05:
        return None, aabb
    return aabb, aabb


# ---------------------------------------------------------------------------
# PVS RLE Helpers
# ---------------------------------------------------------------------------

def _decompress_vis(vis_lump: bytes, ofs: int, row_bytes: int) -> bytearray:
    out = bytearray(row_bytes)
    if ofs < 0 or ofs >= len(vis_lump):
        return bytearray([0xFF] * row_bytes)
    c = 0
    pos = ofs
    n = len(vis_lump)
    while c < row_bytes and pos < n:
        v = vis_lump[pos]
        pos += 1
        if v:
            out[c] = v
            c += 1
        else:
            cnt = vis_lump[pos] if pos < n else 0
            pos += 1
            c += cnt
    return out


def _compress_vis(row: bytes | bytearray) -> bytes:
    out = bytearray()
    i = 0
    n = len(row)
    while i < n:
        v = row[i]
        if v:
            out.append(v)
            i += 1
        else:
            run = 1
            while i + run < n and row[i + run] == 0 and run < 255:
                run += 1
            out.append(0)
            out.append(run)
            i += run
    return bytes(out)


# ---------------------------------------------------------------------------
# Submodel Brush Builder (simple solid AABB or face soup)
# ---------------------------------------------------------------------------

def _orient_pts(pts: list[tuple[float, float, float]], normal: tuple[float, float, float]) -> list[tuple[float, float, float]]:
    """Ensure Quake BSP clockwise winding (cross(p1-p0, p2-p0) . normal < 0) for side=0."""
    if len(pts) < 3:
        return pts
    ax, ay, az = pts[1][0] - pts[0][0], pts[1][1] - pts[0][1], pts[1][2] - pts[0][2]
    bx, by, bz = pts[2][0] - pts[0][0], pts[2][1] - pts[0][1], pts[2][2] - pts[0][2]
    cx, cy, cz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
    if cx * normal[0] + cy * normal[1] + cz * normal[2] > 0.0:
        return [pts[0]] + list(reversed(pts[1:]))
    return pts


def _box_faces_spec(
    box: tuple[float, float, float, float, float, float],
    tex_side: str,
    tex_cap: str,
    override_faces: list[tuple[list[tuple[float, float, float]], tuple[float, ...], list[float], str, int, int, tuple[int, int, int, int], int]] | None = None,
    skip_dirs: set[str] | None = None,
):
    """Build faces + 6-plane BSP tree + clipnodes for an axis-aligned solid box bmodel."""
    x0, y0, z0, x1, y1, z1 = box
    faces = []
    if override_faces:
        faces.extend(override_faces)

    def quad_face(pts, pl, tname):
        if abs(pl[2]) > 0.5:
            tvecs = [0.5, 0.0, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0]
        elif abs(pl[0]) > 0.5:
            tvecs = [0.0, 0.5, 0.0, 0.0, 0.0, 0.0, -0.5, 0.0]
        else:
            tvecs = [0.5, 0.0, 0.0, 0.0, 0.0, 0.0, -0.5, 0.0]
        faces.append((_orient_pts(pts, pl[:3]), pl, tvecs, tname, 0, 0, (0, 255, 255, 255), -999))

    sk = skip_dirs or set()
    if "-X" not in sk:
        quad_face([(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)], (-1.0, 0.0, 0.0, -x0, 0), tex_side)
    if "+X" not in sk:
        quad_face([(x1, y1, z0), (x1, y1, z1), (x1, y0, z1), (x1, y0, z0)], (1.0, 0.0, 0.0, x1, 0), tex_side)
    if "-Y" not in sk:
        quad_face([(x1, y0, z0), (x1, y0, z1), (x0, y0, z1), (x0, y0, z0)], (0.0, -1.0, 0.0, -y0, 1), tex_side)
    if "+Y" not in sk:
        quad_face([(x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0)], (0.0, 1.0, 0.0, y1, 1), tex_side)
    if "-Z" not in sk:
        quad_face([(x0, y0, z0), (x0, y1, z0), (x1, y1, z0), (x1, y0, z0)], (0.0, 0.0, -1.0, -z0, 2), tex_cap)
    if "+Z" not in sk:
        quad_face([(x0, y1, z1), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1)], (0.0, 0.0, 1.0, z1, 2), tex_cap)
    return faces


# ---------------------------------------------------------------------------
# Main BSP Patcher
# ---------------------------------------------------------------------------

def patch_bsp(bsp_path: Path) -> tuple[str, int]:
    t0 = time.perf_counter()
    raw = bsp_path.read_bytes()
    magic = raw[:4]
    if magic != b"BSP2":
        raise ValueError(f"Expected BSP2 header in {bsp_path}, got {magic!r}")

    lumps = [struct.unpack("<2i", raw[4 + 8 * i : 12 + 8 * i]) for i in range(15)]
    lump_blobs = [bytearray(raw[o : o + n]) for (o, n) in lumps]

    ent_txt = lump_blobs[0].rstrip(b"\x00").decode("latin1")
    existing_walls = ent_txt.count('"classname" "func_bako_wall"')
    if existing_walls > 0:
        sha = hashlib.sha256(raw).hexdigest()
        print(f"Unchanged {bsp_path}: already has {existing_walls} func_bako_wall entities (sha256={sha})")
        return sha, 0

    mip_map = _parse_miptex_map(bytes(lump_blobs[2]))
    neutral_light = _find_neutral_lightofs(bytes(lump_blobs[8]), _load_lit_bytes(bsp_path))
    tex_floor = _pick_interior_tex(mip_map, "floor")
    tex_ceil = _pick_interior_tex(mip_map, "ceil")
    tex_wall = _pick_interior_tex(mip_map, "wall")

    # Unpack existing lumps cleanly
    planes = [struct.unpack_from("<4fi", lump_blobs[1], i * 20) for i in range(len(lump_blobs[1]) // 20)]
    verts = [struct.unpack_from("<3f", lump_blobs[3], i * 12) for i in range(len(lump_blobs[3]) // 12)]
    nodes = [list(struct.unpack_from("<3i6f2i", lump_blobs[5], i * 44)) for i in range(len(lump_blobs[5]) // 44)]
    texinfos = [struct.unpack_from("<8f2i", lump_blobs[6], i * 40) for i in range(len(lump_blobs[6]) // 40)]
    faces = [list(struct.unpack_from("<5i4Bi", lump_blobs[7], i * 28)) for i in range(len(lump_blobs[7]) // 28)]
    clips = [list(struct.unpack_from("<3i", lump_blobs[9], i * 12)) for i in range(len(lump_blobs[9]) // 12)]
    leafs = [list(struct.unpack_from("<2i6f2i4B", lump_blobs[10], i * 44)) for i in range(len(lump_blobs[10]) // 44)]
    marksurfs = list(struct.unpack_from(f"<{len(lump_blobs[11]) // 4}i", lump_blobs[11], 0))
    edges = [struct.unpack_from("<2i", lump_blobs[12], i * 8) for i in range(len(lump_blobs[12]) // 8)]
    surfedges = list(struct.unpack_from(f"<{len(lump_blobs[13]) // 4}i", lump_blobs[13], 0))
    models = [list(struct.unpack_from("<9f7i", lump_blobs[14], i * 64)) for i in range(len(lump_blobs[14]) // 64)]

    orig_visleafs = models[0][13]
    w_h0, w_h1, w_h2 = models[0][9], models[0][10], models[0][11]
    w_ff, w_nf = models[0][14], models[0][15]

    mip_names_by_id = {v: k for k, v in mip_map.items()}
    plane_cache: dict[tuple[float, float, float, float, int], int] = {p: i for i, p in enumerate(planes)}
    tex_cache: dict[tuple[float, ...], int] = {t: i for i, t in enumerate(texinfos)}

    def get_plane(nx: float, ny: float, nz: float, d: float, ptype: int) -> int:
        key = (float(nx), float(ny), float(nz), float(d), int(ptype))
        idx = plane_cache.get(key)
        if idx is None:
            idx = len(planes)
            planes.append(key)
            plane_cache[key] = idx
        return idx

    def get_texinfo(vecs: list[float] | tuple[float, ...], mi: int, flags: int) -> int:
        key = (*[float(x) for x in vecs], int(mi), int(flags))
        idx = tex_cache.get(key)
        if idx is None:
            idx = len(texinfos)
            texinfos.append(key)
            tex_cache[key] = idx
        return idx

    def face_verts(fi: int) -> list[tuple[float, float, float]]:
        fe, nv = faces[fi][2], faces[fi][3]
        out = []
        for k in range(nv):
            se = surfedges[fe + k]
            vi = edges[se][0] if se >= 0 else edges[-se][1]
            out.append(verts[vi])
        return out

    def append_face_pts(pts: list[tuple[float, float, float]], pl_idx: int, side: int, ti_idx: int, styles: tuple[int, int, int, int], lightofs: int) -> int:
        v_ids = []
        for pv in pts:
            vi = len(verts)
            verts.append((float(pv[0]), float(pv[1]), float(pv[2])))
            v_ids.append(vi)
        fe = len(surfedges)
        nv = len(v_ids)
        for k in range(nv):
            ei = len(edges)
            edges.append((v_ids[k], v_ids[(k + 1) % nv]))
            surfedges.append(ei)
        fi = len(faces)
        faces.append([pl_idx, int(side), fe, nv, ti_idx, styles[0], styles[1], styles[2], styles[3], lightofs])
        return fi

    def pc_hull0(pt: tuple[float, float, float]) -> int:
        node = w_h0
        x, y, z = pt
        while node >= 0:
            pl, c0, c1 = nodes[node][:3]
            nx, ny, nz, d, _ = planes[pl]
            node = c0 if (nx * x + ny * y + nz * z - d) >= 0 else c1
        return leafs[-node - 1][0]

    # Gather existing entity boxes to avoid touching rooms with existing entities
    ent_boxes: list[tuple[float, float, float, float, float, float]] = []
    for m in re.finditer(r"\{([^}]*)\}", ent_txt):
        body = m.group(1)
        cm = re.search(r'"classname"\s+"([^"]+)"', body)
        if cm and cm.group(1) == "worldspawn":
            continue
        mm = re.search(r'"model"\s+"\*(\d+)"', body)
        om = re.search(r'"origin"\s+"([^"]+)"', body)
        if mm:
            mi = int(mm.group(1))
            if mi < len(models):
                md = models[mi]
                ent_boxes.append((md[0], md[1], md[2], md[3], md[4], md[5]))
        elif om:
            pts = [float(x) for x in om.group(1).split()]
            if len(pts) == 3:
                ent_boxes.append((pts[0] - 48, pts[1] - 48, pts[2] - 48, pts[0] + 48, pts[1] + 48, pts[2] + 48))

    # 1. Detect solid interior-less city blocks cleanly
    STEP = 64
    gxs = list(range(-12800, 900, STEP))
    gys = list(range(-6400, 5800, STEP))
    nx_g, ny_g = len(gxs), len(gys)
    solid_mat = [[(pc_hull0((x + 32.0, y + 32.0, 64.0)) == -2) for y in gys] for x in gxs]

    def max_rect(mat):
        heights = [0] * ny_g
        best = (0, 0, 0, 0, 0)
        for ix in range(nx_g):
            for iy in range(ny_g):
                heights[iy] = heights[iy] + 1 if mat[ix][iy] else 0
            stack = []
            for iy in range(ny_g + 1):
                h = heights[iy] if iy < ny_g else 0
                start = iy
                while stack and stack[-1][1] > h:
                    s_idx, s_h = stack.pop()
                    area = s_h * (iy - s_idx)
                    if area > best[0] and s_h >= 5 and (iy - s_idx) >= 5:
                        best = (area, ix - s_h + 1, s_idx, ix + 1, iy)
                    start = s_idx
                stack.append((start, h))
        return best

    blocks = []
    work = [row[:] for row in solid_mat]
    while len(blocks) < MAX_BLOCKS:
        area, ix0, iy0, ix1, iy1 = max_rect(work)
        if area == 0:
            break
        for px in range(max(0, ix0 - 1), min(nx_g, ix1 + 1)):
            for py in range(max(0, iy0 - 1), min(ny_g, iy1 + 1)):
                work[px][py] = False

        x0, x1 = float(gxs[ix0]), float(gxs[ix1 - 1] + STEP)
        y0, y1 = float(gys[iy0]), float(gys[iy1 - 1] + STEP)
        mx, my = 0.5 * (x0 + x1), 0.5 * (y0 + y1)

        def probe_out(val: float, step_dir: float, axis: int) -> float:
            cur = val
            for _ in range(16):
                test = cur + step_dir * 8.0
                pt = (test, my, 64.0) if axis == 0 else (mx, test, 64.0)
                if pc_hull0(pt) != -2:
                    lo, hi = cur, test
                    for _k in range(12):
                        mid = 0.5 * (lo + hi)
                        pm = (mid, my, 64.0) if axis == 0 else (mx, mid, 64.0)
                        if pc_hull0(pm) == -2:
                            lo = mid
                        else:
                            hi = mid
                    return round(lo)
                cur = test
            return round(cur)

        fx0 = probe_out(x0 + 32.0, -1.0, 0)
        fx1 = probe_out(x1 - 32.0, 1.0, 0)
        fy0 = probe_out(y0 + 32.0, -1.0, 1)
        fy1 = probe_out(y1 - 32.0, 1.0, 1)

        if fx1 - fx0 < 300 or fy1 - fy0 < 300:
            continue
        if any(fx1 > zx0 and fx0 < zx1 and fy1 > zy0 and fy0 < zy1 for zx0, zy0, zx1, zy1 in EXCLUDE_ZONES):
            continue

        # Verify completely solid block interior & roof height
        ok_solid = True
        min_ztop = 9999.0
        for ax in (0.2, 0.5, 0.8):
            for ay in (0.2, 0.5, 0.8):
                tx = fx0 + 52 + (fx1 - fx0 - 104) * ax
                ty = fy0 + 52 + (fy1 - fy0 - 104) * ay
                if pc_hull0((tx, ty, 32.0)) != -2 or pc_hull0((tx, ty, 128.0)) != -2:
                    ok_solid = False
                    break
                zt = 128.0
                while zt < 900.0 and pc_hull0((tx, ty, zt)) == -2:
                    zt += 16.0
                min_ztop = min(min_ztop, zt)
            if not ok_solid:
                break
        if not ok_solid or min_ztop < 176.0:
            continue

        open_sides = []
        for sname, spt in (
            ("W", (fx0 - 48, my, 64.0)),
            ("E", (fx1 + 48, my, 64.0)),
            ("S", (mx, fy0 - 48, 64.0)),
            ("N", (mx, fy1 + 48, 64.0)),
        ):
            if pc_hull0(spt) == -1:
                gz = 64.0
                while gz > -64.0 and pc_hull0((spt[0], spt[1], gz - 2.0)) == -1:
                    gz -= 2.0
                if -8.0 <= gz <= 36.0:
                    open_sides.append((sname, float(round(gz))))
        if not open_sides:
            continue

        floor_z = max(gz for _, gz in open_sides)
        ceil_z = min(min_ztop - 22.0, floor_z + FLOOR_H)
        if ceil_z - floor_z < 128.0:
            continue

        # Ensure zero existing entities inside building footprint
        if any(
            ex1 > fx0 + 16 and ex0 < fx1 - 16 and ey1 > fy0 + 16 and ey0 < fy1 - 16 and ez1 > floor_z and ez0 < ceil_z
            for ex0, ey0, ez0, ex1, ey1, ez1 in ent_boxes
        ):
            continue

        # Define room box + modular destructible ground-floor wall bays (~320-480u bays, <= 8 bays per building)
        ix0, ix1 = fx0 + WALL_T, fx1 - WALL_T
        iy0, iy1 = fy0 + WALL_T, fy1 - WALL_T
        room_box = (ix0, iy0, floor_z, ix1, iy1, ceil_z)
        bays = []  # (box, wall_side, plane_val, u0, u1)
        for sname, _ in open_sides:
            if sname in ("W", "E"):
                span = (iy1 - CORNER_PIER) - (iy0 + CORNER_PIER)
                if span < 180.0:
                    continue
                nb = max(1, min(3, int(round(span / 420.0))))
                step_u = span / nb
                for bi in range(nb):
                    u0 = (iy0 + CORNER_PIER) + bi * step_u + (6.0 if bi > 0 else 0.0)
                    u1 = (iy0 + CORNER_PIER) + (bi + 1) * step_u - (6.0 if bi < nb - 1 else 0.0)
                    if u1 - u0 < 160.0:
                        continue
                    bx = (fx0, fx0 + WALL_T) if sname == "W" else (fx1 - WALL_T, fx1)
                    bays.append(((bx[0], u0, floor_z, bx[1], u1, ceil_z), sname, fx0 if sname == "W" else fx1, u0, u1))
            else:
                span = (ix1 - CORNER_PIER) - (ix0 + CORNER_PIER)
                if span < 180.0:
                    continue
                nb = max(1, min(4, int(round(span / 460.0))))
                step_u = span / nb
                for bi in range(nb):
                    u0 = (ix0 + CORNER_PIER) + bi * step_u + (6.0 if bi > 0 else 0.0)
                    u1 = (ix0 + CORNER_PIER) + (bi + 1) * step_u - (6.0 if bi < nb - 1 else 0.0)
                    if u1 - u0 < 160.0:
                        continue
                    by = (fy0, fy0 + WALL_T) if sname == "S" else (fy1 - WALL_T, fy1)
                    bays.append(((u0, by[0], floor_z, u1, by[1], ceil_z), sname, fy0 if sname == "S" else fy1, u0, u1))

        if not bays:
            continue

        blocks.append({
            "id": len(blocks),
            "outer": (fx0, fy0, floor_z, fx1, fy1, ceil_z),
            "room": room_box,
            "bays": bays,
        })

    if not blocks:
        raise RuntimeError("No destructible blocks found!")

    print(f"Carving {len(blocks)} buildings ({sum(len(b['bays']) for b in blocks)} wall bays)...")

    # 2. Insert K new worldspawn room EMPTY leafs right at index `orig_visleafs + 1`
    K = len(blocks)
    insert_leaf_at = orig_visleafs + 1  # leafs[0] is global SOLID; [1..orig_visleafs] are orig clusters
    room_leaf_ids = [insert_leaf_at + i for i in range(K)]

    # Build blank room leafs first (visofs filled right after PVS update)
    new_room_leafs = []
    for b in blocks:
        rx0, ry0, rz0, rx1, ry1, rz1 = b["outer"]
        new_room_leafs.append([-1, -1, rx0 - 8.0, ry0 - 8.0, rz0 - 4.0, rx1 + 8.0, ry1 + 8.0, rz1 + 4.0, 0, 0, 0, 0, 0, 0])

    # Shift existing bmodel leafs (>= insert_leaf_at) in LUMP_LEAFS and all NODES children!
    leafs = leafs[:insert_leaf_at] + new_room_leafs + leafs[insert_leaf_at:]
    for nd in nodes:
        for ci in (1, 2):
            c = nd[ci]
            if c < 0:
                li = -c - 1
                if li >= insert_leaf_at:
                    nd[ci] = -(li + K + 1)

    models[0][13] = orig_visleafs + K

    # 3. Extend LUMP_VISIBILITY so street leaves near each building include that building's room cluster,
    #    and each room leaf includes nearby street leaves!
    old_vis_bytes = bytes(lump_blobs[4])
    old_row_bytes = (orig_visleafs + 7) // 8
    new_visleafs = orig_visleafs + K
    new_row_bytes = (new_visleafs + 7) // 8
    tail_pad = new_row_bytes - old_row_bytes  # 3 or 4 bytes

    # Find nearby street leaves per block (for PVS linking)
    street_near_blocks: dict[int, list[int]] = {}  # leaf_idx (1..orig_visleafs) -> list[block_id]
    block_street_leafs: list[list[int]] = [[] for _ in range(K)]
    for li in range(1, orig_visleafs + 1):
        lf = leafs[li]
        if lf[0] != -1:
            continue
        lx0, ly0, lz0, lx1, ly1, lz1 = lf[2:8]
        if lz0 > 450.0 or lz1 < -100.0:
            continue
        for bi, blk in enumerate(blocks):
            bx0, by0, _, bx1, by1, _ = blk["outer"]
            if lx1 >= bx0 - 1800 and lx0 <= bx1 + 1800 and ly1 >= by0 - 1800 and ly0 <= by1 + 1800:
                street_near_blocks.setdefault(li, []).append(bi)
                if len(block_street_leafs[bi]) < 18 and lx1 >= bx0 - 520 and lx0 <= bx1 + 520 and ly1 >= by0 - 520 and ly0 <= by1 + 520:
                    block_street_leafs[bi].append(li)

    # Rebuild LUMP_VISIBILITY deduplicating RLE rows by (orig_visofs, tuple(blocks_to_set))
    new_vis_out = bytearray()
    row_cache: dict[tuple[int, tuple[int, ...]], int] = {}

    for li in range(1, orig_visleafs + 1):
        vofs = leafs[li][1]
        if vofs < 0:
            continue
        b_list = tuple(street_near_blocks.get(li, ()))
        ckey = (vofs, b_list)
        cached = row_cache.get(ckey)
        if cached is None:
            dec = _decompress_vis(old_vis_bytes, vofs, new_row_bytes)
            for bi in b_list:
                cidx = orig_visleafs + bi
                dec[cidx >> 3] |= 1 << (cidx & 7)
            comp = _compress_vis(dec)
            cached = len(new_vis_out)
            new_vis_out.extend(comp)
            row_cache[ckey] = cached
        leafs[li][1] = cached

    # Set each new room leaf's PVS = OR union of adjacent street leaves + itself + sibling rooms nearby
    for bi, rli in enumerate(room_leaf_ids):
        dec = bytearray(new_row_bytes)
        dec[(orig_visleafs + bi) >> 3] |= 1 << ((orig_visleafs + bi) & 7)
        srcs = block_street_leafs[bi]
        if not srcs:
            leafs[rli][1] = -1
            continue
        for sli in srcs:
            vofs = leafs[sli][1]
            if vofs >= 0:
                # NOTE: sli already updated in new_vis_out
                sdec = _decompress_vis(bytes(new_vis_out), vofs, new_row_bytes)
                for j in range(new_row_bytes):
                    dec[j] |= sdec[j]
        comp = _compress_vis(dec)
        leafs[rli][1] = len(new_vis_out)
        new_vis_out.extend(comp)

    lump_blobs[4] = new_vis_out

    # 4. Carve buildings in hull0 (`LUMP_NODES`), hull1, hull2 (`LUMP_CLIPNODES`)
    # Gather per-block carve boxes (room + bays)
    def build_hull0_sub(aabb, carve_items):
        """Return node/leaf id splitting `aabb` against `carve_items = [(box, room_leaf_idx), ...]`."""
        for box, rli in carve_items:
            if _box_inside(aabb, box):
                return -(rli + 1)
        # Find separating plane from first overlapping box
        for box, rli in carve_items:
            if not _box_overlap(aabb, box):
                continue
            bx0, by0, bz0, bx1, by1, bz1 = box
            ax0, ay0, az0, ax1, ay1, az1 = aabb
            splits = (
                (0, bx0, 1.0, 0), (0, bx1, 1.0, 0),
                (1, by0, 1.0, 1), (1, by1, 1.0, 1),
                (2, bz0, 1.0, 2), (2, bz1, 1.0, 2),
            )
            for ax, pv, _, ptype in splits:
                a_min = ax0 if ax == 0 else (ay0 if ax == 1 else az0)
                a_max = ax1 if ax == 0 else (ay1 if ax == 1 else az1)
                if a_min + 0.05 < pv < a_max - 0.05:
                    nx, ny, nz = (1.0, 0.0, 0.0) if ax == 0 else ((0.0, 1.0, 0.0) if ax == 1 else (0.0, 0.0, 1.0))
                    pl = get_plane(nx, ny, nz, pv, ptype)
                    if ax == 0:
                        fbox = (pv, ay0, az0, ax1, ay1, az1)
                        bbox = (ax0, ay0, az0, pv, ay1, az1)
                    elif ax == 1:
                        fbox = (ax0, pv, az0, ax1, ay1, az1)
                        bbox = (ax0, ay0, az0, ax1, pv, az1)
                    else:
                        fbox = (ax0, ay0, pv, ax1, ay1, az1)
                        bbox = (ax0, ay0, az0, ax1, ay1, pv)
                    fc = [(b, r) for b, r in carve_items if _box_overlap(fbox, b)]
                    bc = [(b, r) for b, r in carve_items if _box_overlap(bbox, b)]
                    c0 = build_hull0_sub(fbox, fc) if fc else -1  # leaf 0 (SOLID)
                    c1 = build_hull0_sub(bbox, bc) if bc else -1
                    ni = len(nodes)
                    nodes.append([pl, c0, c1, ax0, ay0, az0, ax1, ay1, az1, 0, 0])
                    return ni
        return -1  # solid leaf 0

    hull0_carves = []
    for bi, blk in enumerate(blocks):
        rli = room_leaf_ids[bi]
        hull0_carves.append((blk["room"], rli))
        for bay_box, _, _, _, _ in blk["bays"]:
            hull0_carves.append((bay_box, rli))

    def carve_hull0_node(node_id: int, aabb: tuple[float, float, float, float, float, float], active: list) -> int:
        if not active:
            return node_id
        if node_id < 0:
            li = -node_id - 1
            if leafs[li][0] == -2:
                return build_hull0_sub(aabb, active)
            return node_id
        nd = nodes[node_id]
        # Intersect aabb tightly with node bounds
        nbox = (max(aabb[0], nd[3]), max(aabb[1], nd[4]), max(aabb[2], nd[5]),
                min(aabb[3], nd[6]), min(aabb[4], nd[7]), min(aabb[5], nd[8]))
        if nbox[0] >= nbox[3] or nbox[1] >= nbox[4] or nbox[2] >= nbox[5]:
            return node_id
        fbox, bbox = _clip_aabb_by_plane(nbox, planes[nd[0]])
        if fbox is not None:
            fa = [it for it in active if _box_overlap(fbox, it[0])]
            if fa:
                nd[1] = carve_hull0_node(nd[1], fbox, fa)
        if bbox is not None:
            ba = [it for it in active if _box_overlap(bbox, it[0])]
            if ba:
                nd[2] = carve_hull0_node(nd[2], bbox, ba)
        return node_id

    world_box = (models[0][0] - 64.0, models[0][1] - 64.0, models[0][2] - 64.0,
                 models[0][3] + 64.0, models[0][4] + 64.0, models[0][5] + 64.0)
    models[0][9] = carve_hull0_node(w_h0, world_box, hull0_carves)

    def build_clip_sub(aabb, boxes):
        for b in boxes:
            if _box_inside(aabb, b):
                return -1  # CONTENTS_EMPTY
        for b in boxes:
            if not _box_overlap(aabb, b):
                continue
            bx0, by0, bz0, bx1, by1, bz1 = b
            ax0, ay0, az0, ax1, ay1, az1 = aabb
            for ax, pv, ptype in ((0, bx0, 0), (0, bx1, 0), (1, by0, 1), (1, by1, 1), (2, bz0, 2), (2, bz1, 2)):
                a_min = ax0 if ax == 0 else (ay0 if ax == 1 else az0)
                a_max = ax1 if ax == 0 else (ay1 if ax == 1 else az1)
                if a_min + 0.05 < pv < a_max - 0.05:
                    nx, ny, nz = (1.0, 0.0, 0.0) if ax == 0 else ((0.0, 1.0, 0.0) if ax == 1 else (0.0, 0.0, 1.0))
                    pl = get_plane(nx, ny, nz, pv, ptype)
                    if ax == 0:
                        fbox = (pv, ay0, az0, ax1, ay1, az1)
                        bbox = (ax0, ay0, az0, pv, ay1, az1)
                    elif ax == 1:
                        fbox = (ax0, pv, az0, ax1, ay1, az1)
                        bbox = (ax0, ay0, az0, ax1, pv, az1)
                    else:
                        fbox = (ax0, ay0, pv, ax1, ay1, az1)
                        bbox = (ax0, ay0, az0, ax1, ay1, pv)
                    fb = [x for x in boxes if _box_overlap(fbox, x)]
                    bb = [x for x in boxes if _box_overlap(bbox, x)]
                    c0 = build_clip_sub(fbox, fb) if fb else -2
                    c1 = build_clip_sub(bbox, bb) if bb else -2
                    ci = len(clips)
                    clips.append([pl, c0, c1])
                    return ci
        return -2  # CONTENTS_SOLID

    def carve_clip_tree(clip_id: int, aabb: tuple[float, float, float, float, float, float], active: list) -> int:
        if not active:
            return clip_id
        if clip_id < 0:
            if clip_id == -2:
                return build_clip_sub(aabb, active)
            return clip_id
        cn = clips[clip_id]
        fbox, bbox = _clip_aabb_by_plane(aabb, planes[cn[0]])
        if fbox is not None:
            fa = [b for b in active if _box_overlap(fbox, b)]
            if fa:
                cn[1] = carve_clip_tree(cn[1], fbox, fa)
        if bbox is not None:
            ba = [b for b in active if _box_overlap(bbox, b)]
            if ba:
                cn[2] = carve_clip_tree(cn[2], bbox, ba)
        return clip_id

    for hull_idx, pad_xy, pad_z_lo, pad_z_hi in ((1, 16.0, 24.0, 32.0), (2, 32.0, 24.0, 64.0)):
        carve_boxes = []
        for blk in blocks:
            ix0, iy0, fz, ix1, iy1, cz = blk["room"]
            carve_boxes.append((ix0 + pad_xy, iy0 + pad_xy, fz + pad_z_lo, ix1 - pad_xy, iy1 - pad_xy, cz - pad_z_hi))
            for bay_box, sname, _, u0, u1 in blk["bays"]:
                bx0, by0, bfz, bx1, by1, bcz = bay_box
                if sname in ("W", "E"):
                    carve_boxes.append((bx0 - pad_xy - 4.0, u0 + pad_xy, bfz + pad_z_lo, bx1 + pad_xy + 4.0, u1 - pad_xy, bcz - pad_z_hi))
                else:
                    carve_boxes.append((u0 + pad_xy, by0 - pad_xy - 4.0, bfz + pad_z_lo, u1 - pad_xy, by1 + pad_xy + 4.0, bcz - pad_z_hi))
        root_cn = models[0][9 + hull_idx]
        models[0][9 + hull_idx] = carve_clip_tree(root_cn, world_box, carve_boxes)

    # 5. Extract/clip exterior ground-floor facade faces overlapping bays into func_bako_wall bmodels
    #    Keep faces[0..w_nf-1] indices untouched (rewrite remapped worldspawn faces cleanly in marksurfaces!).
    def _poly_bounds(pts: list[tuple[float, float, float]]) -> tuple[float, float, float, float, float, float]:
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        zs = [p[2] for p in pts]
        return (min(xs), min(ys), min(zs), max(xs), max(ys), max(zs))

    def _same_bounds(a: tuple[float, ...], b: tuple[float, ...], eps: float = 1.5) -> bool:
        return all(abs(x - y) <= eps for x, y in zip(a, b))

    def _is_good_wall_tex(tname: str, poly_pts: list[tuple[float, float, float]], floor_z: float) -> bool:
        tl = tname.lower()
        if not tl or tl.startswith("{") or tl.startswith("sky"):
            return False
        if any(bad in tl for bad in ("curb", "hedge", "sidewalk", "pave", "asphalt", "door", "glass", "win", "sign", "metal", "trim", "awning")):
            return False
        zs = [p[2] for p in poly_pts]
        if max(zs) <= floor_z + 16.0:
            return False
        return True

    bay_records = []  # flat list aligned with blocks
    for blk in blocks:
        fx0, fy0, fz, fx1, fy1, cz = blk["outer"]
        for bay_box, sname, pval, u0, u1 in blk["bays"]:
            # Catch facade faces strictly on the exterior plane [-16..+16] across [u0..u1] and [fz-1..cz+1]
            if sname in ("W", "E"):
                cbox = (pval - 16.0, u0, fz - 1.0, pval + 16.0, u1, cz + 1.0)
            else:
                cbox = (u0, pval - 16.0, fz - 1.0, u1, pval + 16.0, cz + 1.0)
            bay_records.append({
                "blk": blk,
                "box": bay_box,
                "cbox": cbox,
                "sname": sname,
                "captured": [],  # (pts, pl_idx, side, ti_idx, styles, lo)
                "tex_hint": tex_wall,
                "tex_score": -1.0,
            })

    # Track clipped remainders per building so they go into each building's permanent func_illusionary shell
    # (never adding worldspawn marksurfaces past orig w_nf!)
    removed_faces = set()
    blk_rem_faces: dict[int, list[tuple]] = {blk["id"]: [] for blk in blocks}
    for fi in range(w_ff, w_ff + w_nf):
        pl_idx, side, fe, nv, ti_idx, s0, s1, s2, s3, lo = faces[fi]
        fpts = face_verts(fi)
        xs = [p[0] for p in fpts]
        ys = [p[1] for p in fpts]
        zs = [p[2] for p in fpts]
        if max(zs) < -12.0 or min(zs) > 220.0:
            continue
        fbox = (min(xs), min(ys), min(zs), max(xs), max(ys), max(zs))

        # Quick reject outside any bay cbox
        hit_bays = [br for br in bay_records if _box_overlap(fbox, br["cbox"], eps=-0.5)]
        if not hit_bays:
            continue

        nx, ny, nz, _, _ = planes[pl_idx]
        if side:
            nx, ny, nz = -nx, -ny, -nz

        rem_polys = [fpts]
        touched = False
        owner_blk_id = hit_bays[0]["blk"]["id"]
        fz_owner = hit_bays[0]["blk"]["outer"][2]
        for br in hit_bays:
            sname = br["sname"]
            # Skip faces strictly perpendicular on the back side unless facing outward
            if sname == "W" and nx > 0.3:
                continue
            if sname == "E" and nx < -0.3:
                continue
            if sname == "S" and ny > 0.3:
                continue
            if sname == "N" and ny < -0.3:
                continue
            next_rem = []
            for rp in rem_polys:
                inside_p = _clip_poly_box(rp, br["cbox"])
                if inside_p:
                    touched = True
                    # Clipped sub-polygons cannot reuse unclipped lightofs without .lit/.bsp stride smearing!
                    clipped = not _same_bounds(_poly_bounds(inside_p), fbox)
                    use_lo = neutral_light if (clipped and lo >= 0) else lo
                    use_st = (0, 255, 255, 255) if (clipped and lo >= 0) else (s0, s1, s2, s3)
                    br["captured"].append((inside_p, pl_idx, side, ti_idx, use_st, use_lo))
                    mi = texinfos[ti_idx][8]
                    tname = mip_names_by_id.get(mi, "")
                    if _is_good_wall_tex(tname, inside_p, fz_owner):
                        ib = _poly_bounds(inside_p)
                        area = max(abs(ib[3] - ib[0]), abs(ib[4] - ib[1])) * max(1.0, ib[5] - ib[2])
                        if area > br["tex_score"]:
                            br["tex_score"] = area
                            br["tex_hint"] = tname
                    next_rem.extend(_subtract_box_from_poly(rp, br["cbox"]))
                else:
                    next_rem.append(rp)
            rem_polys = next_rem
            if not rem_polys:
                break

        if touched:
            removed_faces.add(fi)
            for rp in rem_polys:
                clipped_r = not _same_bounds(_poly_bounds(rp), fbox)
                use_lo_r = neutral_light if (clipped_r and lo >= 0) else lo
                use_st_r = (0, 255, 255, 255) if (clipped_r and lo >= 0) else (s0, s1, s2, s3)
                blk_rem_faces[owner_blk_id].append((rp, pl_idx, side, ti_idx, use_st_r, use_lo_r))

    # Strip touched worldspawn faces cleanly from worldspawn leaf marksurfaces
    if removed_faces:
        for li in range(1, orig_visleafs + 1):
            lf = leafs[li]
            fms, nms = lf[8], lf[9]
            if nms <= 0:
                continue
            slice_ms = marksurfs[fms : fms + nms]
            if not any(f in removed_faces for f in slice_ms):
                continue
            rebuilt = [f for f in slice_ms if f not in removed_faces]
            lf[8] = len(marksurfs)
            lf[9] = len(rebuilt)
            marksurfs.extend(rebuilt)

    # Helper to append a submodel box cleanly
    def emit_bmodel(box: tuple[float, float, float, float, float, float], face_specs: list) -> int:
        bx0, by0, bz0, bx1, by1, bz1 = box
        base_face = len(faces)
        for spec in face_specs:
            if len(spec) == 6:
                pts, pl_idx, side, ti_idx, styles, lo = spec
                append_face_pts(pts, pl_idx, side, ti_idx, styles, lo)
            else:
                pts, pl_tup, tvecs, tname, tflags, side, styles, _ = spec
                pl_idx = get_plane(*pl_tup)
                mi = mip_map[tname]
                ti_idx = get_texinfo(tvecs, mi, tflags)
                append_face_pts(pts, pl_idx, side, ti_idx, styles, neutral_light)
        n_new_faces = len(faces) - base_face

        base_ms = len(marksurfs)
        for fi in range(base_face, len(faces)):
            marksurfs.append(fi)
        leaf_empty = len(leafs)
        leafs.append([-1, -1, bx0 - 1.0, by0 - 1.0, bz0 - 1.0, bx1 + 1.0, by1 + 1.0, bz1 + 1.0, base_ms, n_new_faces, 0, 0, 0, 0])

        # Build clean 6-plane BSP + clipnode solid box around [bx0..bx1, by0..by1, bz0..bz1]
        box_planes = (
            get_plane(1.0, 0.0, 0.0, bx1, 0),
            get_plane(-1.0, 0.0, 0.0, -bx0, 0),
            get_plane(0.0, 1.0, 0.0, by1, 1),
            get_plane(0.0, -1.0, 0.0, -by0, 1),
            get_plane(0.0, 0.0, 1.0, bz1, 2),
            get_plane(0.0, 0.0, -1.0, -bz0, 2),
        )
        # hull0 node chain
        h0_child = -1  # leaf 0 SOLID
        for idx_p, pl in enumerate(reversed(box_planes)):
            ni = len(nodes)
            ff = base_face if idx_p == len(box_planes) - 1 else 0
            nf = n_new_faces if idx_p == len(box_planes) - 1 else 0
            nodes.append([pl, -(leaf_empty + 1), h0_child, bx0 - 1.0, by0 - 1.0, bz0 - 1.0, bx1 + 1.0, by1 + 1.0, bz1 + 1.0, ff, nf])
            h0_child = ni
        # Build clean 6-plane hull1 (-16..+16, -32..+24) and hull2 (-32..+32, -64..+24) clipnodes
        def make_hull_clip(px: float, py: float, pz_bot: float, pz_top: float) -> int:
            h_planes = (
                get_plane(1.0, 0.0, 0.0, bx1 + px, 0),
                get_plane(-1.0, 0.0, 0.0, -(bx0 - px), 0),
                get_plane(0.0, 1.0, 0.0, by1 + py, 1),
                get_plane(0.0, -1.0, 0.0, -(by0 - py), 1),
                get_plane(0.0, 0.0, 1.0, bz1 + pz_top, 2),
                get_plane(0.0, 0.0, -1.0, -(bz0 - pz_bot), 2),
            )
            ch = -2  # CONTENTS_SOLID
            for pl in reversed(h_planes):
                ci = len(clips)
                clips.append([pl, -1, ch])
                ch = ci
            return ch

        c_h1 = make_hull_clip(16.0, 16.0, 32.0, 24.0)
        c_h2 = make_hull_clip(32.0, 32.0, 64.0, 24.0)

        mid = len(models)
        models.append([bx0, by0, bz0, bx1, by1, bz1, 0.0, 0.0, 0.0, h0_child, c_h1, c_h2, 0, 1, base_face, n_new_faces])
        return mid

    new_ents: list[str] = []

    # 6. Emit 1 `func_illusionary` shell per building containing:
    #    - properly oriented interior floor, ceiling, inner walls & doorway threshold/lintels
    #    - clipped upper-story & corner-pier remainders of touched worldspawn exterior faces
    for blk in blocks:
        ix0, iy0, fz, ix1, iy1, cz = blk["room"]
        fx0, fy0, _, fx1, fy1, _ = blk["outer"]
        in_faces = []
        # Subdivided floor +Z facing up & ceiling -Z facing down (keeps extents <= 192 texels < 256 Quake limit!)
        TILE_MAX = 360.0
        n_tx = max(1, math.ceil((fx1 - fx0) / TILE_MAX))
        n_ty = max(1, math.ceil((fy1 - fy0) / TILE_MAX))
        for tx_i in range(n_tx):
            x_a = fx0 + (fx1 - fx0) * tx_i / n_tx
            x_b = fx0 + (fx1 - fx0) * (tx_i + 1) / n_tx
            for ty_i in range(n_ty):
                y_a = fy0 + (fy1 - fy0) * ty_i / n_ty
                y_b = fy0 + (fy1 - fy0) * (ty_i + 1) / n_ty
                in_faces.append(([(x_a, y_a, fz), (x_a, y_b, fz), (x_b, y_b, fz), (x_b, y_a, fz)],
                                 (0.0, 0.0, 1.0, fz, 2), [0.5, 0.0, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], tex_floor, 0, 0, (0, 255, 255, 255), neutral_light))
                in_faces.append(([(x_a, y_a, cz), (x_b, y_a, cz), (x_b, y_b, cz), (x_a, y_b, cz)],
                                 (0.0, 0.0, -1.0, -cz, 2), [0.5, 0.0, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], tex_ceil, 0, 0, (0, 255, 255, 255), neutral_light))
        n_hc = len(in_faces)
        # Inner walls facing INTO room (clockwise viewed from room center), subdivided along X/Y <= 360u
        for wx_i in range(n_tx):
            wx0 = ix0 + (ix1 - ix0) * wx_i / n_tx
            wx1 = ix0 + (ix1 - ix0) * (wx_i + 1) / n_tx
            in_faces.append(([(wx1, iy0, fz), (wx0, iy0, fz), (wx0, iy0, cz), (wx1, iy0, cz)],
                             (0.0, 1.0, 0.0, iy0, 1), [0.5, 0.0, 0.0, 0.0, 0.0, 0.0, -0.5, 0.0], tex_wall, 0, 0, (0, 255, 255, 255), neutral_light))
            in_faces.append(([(wx0, iy1, fz), (wx1, iy1, fz), (wx1, iy1, cz), (wx0, iy1, cz)],
                             (0.0, -1.0, 0.0, -iy1, 1), [0.5, 0.0, 0.0, 0.0, 0.0, 0.0, -0.5, 0.0], tex_wall, 0, 0, (0, 255, 255, 255), neutral_light))
        for wy_i in range(n_ty):
            wy0 = iy0 + (iy1 - iy0) * wy_i / n_ty
            wy1 = iy0 + (iy1 - iy0) * (wy_i + 1) / n_ty
            in_faces.append(([(ix0, wy0, fz), (ix0, wy1, fz), (ix0, wy1, cz), (ix0, wy0, cz)],
                             (1.0, 0.0, 0.0, ix0, 0), [0.0, 0.5, 0.0, 0.0, 0.0, 0.0, -0.5, 0.0], tex_wall, 0, 0, (0, 255, 255, 255), neutral_light))
            in_faces.append(([(ix1, wy1, fz), (ix1, wy0, fz), (ix1, wy0, cz), (ix1, wy1, cz)],
                             (-1.0, 0.0, 0.0, -ix1, 0), [0.0, 0.5, 0.0, 0.0, 0.0, 0.0, -0.5, 0.0], tex_wall, 0, 0, (0, 255, 255, 255), neutral_light))

        final_in = []
        bay_boxes = [b[0] for b in blk["bays"]]
        for idx_f, (fpts, pl_tup, tvecs, tname, tflags, side, styles, _) in enumerate(in_faces):
            fpts_o = _orient_pts(fpts, pl_tup[:3])
            if idx_f < n_hc:
                # Never punch doorways out of floor or ceiling!
                final_in.append((fpts_o, pl_tup, tvecs, tname, tflags, side, styles, neutral_light))
                continue
            rem = [fpts_o]
            for bx in bay_boxes:
                ebx = (bx[0] - 4.0, bx[1] - 4.0, bx[2] - 2.0, bx[3] + 4.0, bx[4] + 4.0, bx[5] + 2.0)
                nxt = []
                for rp in rem:
                    nxt.extend(_subtract_box_from_poly(rp, ebx))
                rem = nxt
            for rp in rem:
                final_in.append((_orient_pts(rp, pl_tup[:3]), pl_tup, tvecs, tname, tflags, side, styles, neutral_light))

        # Add side jambs inside each carved bay doorway so breached wall thickness has clean brick jambs
        for bx, sname, _, u0, u1 in blk["bays"]:
            x0b, y0b, z0b, x1b, y1b, z1b = bx
            if sname in ("W", "E"):
                for jpl, jpts in (
                    ((0.0, 1.0, 0.0, u0, 1), [(x0b, u0, z0b), (x1b, u0, z0b), (x1b, u0, z1b), (x0b, u0, z1b)]),
                    ((0.0, -1.0, 0.0, -u1, 1), [(x0b, u1, z0b), (x1b, u1, z0b), (x1b, u1, z1b), (x0b, u1, z1b)]),
                ):
                    final_in.append((_orient_pts(jpts, jpl[:3]), jpl, [0.5, 0.0, 0.0, 0.0, 0.0, 0.0, -0.5, 0.0], tex_wall, 0, 0, (0, 255, 255, 255), neutral_light))
            else:
                for jpl, jpts in (
                    ((1.0, 0.0, 0.0, u0, 0), [(u0, y0b, z0b), (u0, y1b, z0b), (u0, y1b, z1b), (u0, y0b, z1b)]),
                    ((-1.0, 0.0, 0.0, -u1, 0), [(u1, y0b, z0b), (u1, y1b, z0b), (u1, y1b, z1b), (u1, y0b, z1b)]),
                ):
                    final_in.append((_orient_pts(jpts, jpl[:3]), jpl, [0.0, 0.5, 0.0, 0.0, 0.0, 0.0, -0.5, 0.0], tex_wall, 0, 0, (0, 255, 255, 255), neutral_light))

        base_f = len(faces)
        for pts, pl_tup, tvecs, tname, tflags, side, styles, _ in final_in:
            pl_idx = get_plane(*pl_tup)
            mi = mip_map[tname]
            ti_idx = get_texinfo(tvecs, mi, tflags)
            append_face_pts(pts, pl_idx, side, ti_idx, styles, neutral_light)
        for rpts, rpl, rside, rti, rstyles, rlo in blk_rem_faces[blk["id"]]:
            append_face_pts(rpts, rpl, rside, rti, rstyles, rlo)
        nf_in = len(faces) - base_f
        bm_in = len(marksurfs)
        for fi in range(base_f, len(faces)):
            marksurfs.append(fi)
        lf_in = len(leafs)
        sh_min = (fx0 - 30.0, fy0 - 30.0, fz - 6.0)
        sh_max = (fx1 + 30.0, fy1 + 30.0, 236.0)
        leafs.append([-1, -1, *sh_min, *sh_max, bm_in, nf_in, 0, 0, 0, 0])
        pl_in = get_plane(0.0, 0.0, 1.0, cz, 2)
        nd_in = len(nodes)
        nodes.append([pl_in, -(lf_in + 1), -(lf_in + 1), *sh_min, *sh_max, base_f, nf_in])
        mid_in = len(models)
        models.append([*sh_min, *sh_max, 0.0, 0.0, 0.0, nd_in, -1, -1, 0, 1, base_f, nf_in])
        new_ents.append(_fmt_ent({
            "classname": "func_illusionary",
            "model": f"*{mid_in}",
        }))

    # 7. Emit destructible `func_bako_wall` bays carrying captured original facade faces + solid masonry caps
    for br in bay_records:
        blk = br["blk"]
        bx0, by0, bz0, bx1, by1, bz1 = br["box"]
        # Skip the outer wall side if we captured real facade faces on that side (avoid z-fighting)
        out_dir_tag = {"W": "-X", "E": "+X", "S": "-Y", "N": "+Y"}[br["sname"]]
        skip = {out_dir_tag} if br["captured"] else set()
        fspecs = _box_faces_spec(br["box"], br["tex_hint"], tex_wall, override_faces=br["captured"], skip_dirs=skip)
        mid = emit_bmodel(br["box"], fspecs)
        ix0, iy0, fz, ix1, iy1, cz = blk["room"]
        new_ents.append(_fmt_ent({
            "classname": "func_bako_wall",
            "model": f"*{mid}",
            "bako_city_id": str(blk["id"] + 1),
            "bako_bldg_min": f"{ix0:.0f} {iy0:.0f} {fz:.0f}",
            "bako_bldg_max": f"{ix1:.0f} {iy1:.0f} {cz:.0f}",
            "health": "160",
        }))

    # 8. Pack updated BSP2 lumps safely preserving original lump ordering
    kept = [m.group(0) for m in re.finditer(r"\{([^}]*)\}", ent_txt)]
    kept.extend(new_ents)
    lump_blobs[0] = bytearray(("\n".join(kept) + "\n\x00").encode("latin1"))
    lump_blobs[1] = bytearray(b"".join(struct.pack("<4fi", *p) for p in planes))
    lump_blobs[3] = bytearray(b"".join(struct.pack("<3f", *v) for v in verts))
    lump_blobs[5] = bytearray(b"".join(struct.pack("<3i6f2i", *n) for n in nodes))
    lump_blobs[6] = bytearray(b"".join(struct.pack("<8f2i", *t) for t in texinfos))
    lump_blobs[7] = bytearray(b"".join(struct.pack("<5i4Bi", *f) for f in faces))
    lump_blobs[9] = bytearray(b"".join(struct.pack("<3i", *c) for c in clips))
    lump_blobs[10] = bytearray(b"".join(struct.pack("<2i6f2i4B", *l) for l in leafs))
    lump_blobs[11] = bytearray(struct.pack(f"<{len(marksurfs)}i", *marksurfs))
    lump_blobs[12] = bytearray(b"".join(struct.pack("<2i", *e) for e in edges))
    lump_blobs[13] = bytearray(struct.pack(f"<{len(surfedges)}i", *surfedges))
    lump_blobs[14] = bytearray(b"".join(struct.pack("<9f7i", *m) for m in models))

    order = sorted(range(15), key=lambda i: lumps[i][0])
    out = bytearray(4 + 15 * 8)
    out[:4] = magic
    new_dir = [(0, 0)] * 15
    for idx in order:
        while len(out) & 3:
            out.append(0)
        ofs = len(out)
        blob = lump_blobs[idx]
        out.extend(blob)
        new_dir[idx] = (ofs, len(blob))
    for i, (ofs, length) in enumerate(new_dir):
        struct.pack_into("<2i", out, 4 + 8 * i, ofs, length)

    out_bytes = bytes(out)
    tmp_path = bsp_path.with_suffix(bsp_path.suffix + ".tmp")
    tmp_path.write_bytes(out_bytes)
    os.replace(tmp_path, bsp_path)

    sha = hashlib.sha256(out_bytes).hexdigest()
    dt = time.perf_counter() - t0
    print(
        f"Patched {bsp_path}: +{len(blocks)} interiors, +{len(bay_records)} func_bako_wall bays "
        f"(total models={len(models)}, visleafs={models[0][13]}, {len(out_bytes):,} B, {dt:.2f}s, sha256={sha})"
    )
    return sha, len(bay_records)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Carve procedural interiors & destructible walls into bakersfielddowntown.bsp")
    ap.add_argument("bsp_path", nargs="?", type=Path, default=DEFAULT_BSP, help="Target BSP path")
    ap.add_argument("--check-idempotent", action="store_true", help="Run a second pass and assert identical SHA-256.")
    args = ap.parse_args(argv)

    bsp_path = args.bsp_path.resolve()
    if not bsp_path.is_file():
        raise FileNotFoundError(f"BSP not found: {bsp_path}")

    sha1, _ = patch_bsp(bsp_path)
    if args.check_idempotent:
        sha2, add2 = patch_bsp(bsp_path)
        if sha1 != sha2 or add2 != 0:
            raise RuntimeError(f"Idempotency check FAILED: sha1={sha1} != sha2={sha2}, add2={add2}")
        print(f"Idempotency PASSED: byte-identical sha256={sha2}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
