"""Deterministically build the high-detail 3D Will Dozer MD3 model, textures, skins, and shader.

Loads the articulated base bulldozer geometry from ref/bulldozer_base.glb, segments it
into multi-material mechanical groups (Caterpillar ochre body, front radiator grille,
halogen headlights, ROPS cab frame, transparent safety glass, dark manganese tracks &
grouser cleats, lug-bolted sprocket wheels, hydraulic barrels + chrome piston rods,
rear multi-shank ripper, bare scratched steel dozer blade + bolted cutting edge), adds
dual industrial front blade electromagnet coils, a complete 3D seated Will inside the cab,
and an animated WILL DOZER canvas banner flag.

Each opaque vehicle surface receives a non-overlapping, seam-padded metric UV unwrap and
1024x1024 texture baked with vectorized 3D raycasted Ambient Occlusion, edge wear, mud
weathering, louvers, rivets, and Zircon 2x-overbright-calibrated industrial PBR shading.

Outputs under <out_assets_dir> (default: source/mm_tools/will_dozer/assets/):
  - progs/will_dozer.md3         (40 frames: 0..7 idle, 8..19 drive, 20..29 suck, 30..35 launch, 36..39 wreck)
  - progs/will_dozer.md3_0.skin  (weathered Caterpillar industrial finish)
  - progs/will_dozer.md3_1.skin  (charred/scorched wreck skin)
  - progs/wd_*.png               (1024x1024 AO-baked textures + cab glass/Will/flag/magnet FX)
  - scripts/will_dozer.shader    (Zircon / DarkPlaces shaders)

Coordinate system (Quake / DarkPlaces MD3):
  +X = forward, +Y = left, +Z = up, ground contact at Z = 0.
"""
from __future__ import annotations

import json
import math
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
MM_TOOLS = HERE.parent
if str(MM_TOOLS) not in sys.path:
    sys.path.insert(0, str(MM_TOOLS))

import md3lib  # noqa: E402
from mmw_geometry import MeshPart, rot_y, vadd  # noqa: E402

REF_DIR = HERE / "ref"
ASSETS_DIR = HERE / "assets"
GLB_PATH = REF_DIR / "bulldozer_base.glb"

N_FRAMES = 40
TEX_SIZE = 1024
AO_DIV = 4  # Bake raytraced 3D AO at 256x256 and smoothly upsample to 1024x1024

# GLB -> Quake transform: Quake = ((gx + 40)*S, -gz*S, (gy + 76.54)*S)
GLB_SCALE = 0.72
GLB_X_SHIFT = 40.0
GLB_Y_SHIFT = 76.54

# Wheel centers in Quake coordinates (used for animated wheel spin)
WHEEL_AXLES = {
    "Wheel_a": ((0.0 + GLB_X_SHIFT) * GLB_SCALE, (-45.0 + GLB_Y_SHIFT) * GLB_SCALE),
    "Wheel_b": ((-100.0 + GLB_X_SHIFT) * GLB_SCALE, (-45.0 + GLB_Y_SHIFT) * GLB_SCALE),
    "Wheel_c": ((0.0 + GLB_X_SHIFT) * GLB_SCALE, (-45.0 + GLB_Y_SHIFT) * GLB_SCALE),
    "Wheel_d": ((-100.0 + GLB_X_SHIFT) * GLB_SCALE, (-45.0 + GLB_Y_SHIFT) * GLB_SCALE),
}


def _glb_to_quake(pt: np.ndarray | tuple[float, float, float]) -> tuple[float, float, float]:
    gx, gy, gz = float(pt[0]), float(pt[1]), float(pt[2])
    return (
        (gx + GLB_X_SHIFT) * GLB_SCALE,
        -gz * GLB_SCALE,
        (gy + GLB_Y_SHIFT) * GLB_SCALE,
    )


def _load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for cand in (
        r"C:\Windows\Fonts\impact.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        str(MM_TOOLS / "menufont" / "assets" / "DroidSans-Bold.ttf"),
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ):
        if Path(cand).is_file():
            return ImageFont.truetype(cand, size)
    return ImageFont.load_default()


# ---------------------------------------------------------------- GLB Extraction & Part Tagging

def _read_glb_nodes(glb_path: Path) -> dict[str, tuple[np.ndarray, np.ndarray]]:
    """Return {node_name: (verts (N,3) float64 GLB coords, tris (M,3) int32)}."""
    data = glb_path.read_bytes()
    jlen = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20 : 20 + jlen])
    blob = data[20 + jlen + 8 :]

    def acc(idx: int) -> np.ndarray:
        a = gltf["accessors"][idx]
        bv = gltf["bufferViews"][a["bufferView"]]
        ofs = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        cnt = a["count"]
        dt = {
            5120: np.int8,
            5121: np.uint8,
            5122: np.int16,
            5123: np.uint16,
            5125: np.uint32,
            5126: np.float32,
        }[a["componentType"]]
        cols = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        stride = bv.get("byteStride", 0)
        elem_sz = cols * np.dtype(dt).itemsize
        if stride and stride != elem_sz:
            rows = [np.frombuffer(blob[ofs + i * stride : ofs + i * stride + elem_sz], dtype=dt) for i in range(cnt)]
            return np.array(rows, dtype=np.float64 if dt == np.float32 else dt)
        arr = np.frombuffer(blob[ofs : ofs + cnt * elem_sz], dtype=dt)
        if cols > 1:
            arr = arr.reshape((cnt, cols))
        return arr

    out: dict[str, tuple[np.ndarray, np.ndarray]] = {}
    for node in gltf["nodes"]:
        if "mesh" not in node:
            continue
        mesh = gltf["meshes"][node["mesh"]]
        pr = mesh["primitives"][0]
        pos = acc(pr["attributes"]["POSITION"]).astype(np.float64)
        idx = acc(pr["indices"]).astype(np.int32).reshape(-1, 3)
        out[node["name"]] = (pos, idx)
    return out


def _split_poly_y_plane(tri_pts: np.ndarray, y_cut: float) -> tuple[list[np.ndarray], list[np.ndarray]]:
    """Split a single 3D GLB triangle horizontally along Y = y_cut into below & above tris."""
    below_pts: list[np.ndarray] = []
    above_pts: list[np.ndarray] = []
    n = 3
    for i in range(n):
        a = tri_pts[i]
        b = tri_pts[(i + 1) % n]
        da = a[1] - y_cut
        db = b[1] - y_cut
        if da <= 0.0:
            below_pts.append(a)
        if da >= 0.0:
            above_pts.append(a)
        if (da < -1e-5 and db > 1e-5) or (da > 1e-5 and db < -1e-5):
            t = (y_cut - a[1]) / (b[1] - a[1])
            p = a + t * (b - a)
            below_pts.append(p)
            above_pts.append(p)

    def fan(pts: list[np.ndarray]) -> list[np.ndarray]:
        if len(pts) < 3:
            return []
        res = []
        for k in range(1, len(pts) - 1):
            tri = np.stack([pts[0], pts[k], pts[k + 1]], axis=0)
            if np.linalg.norm(np.cross(tri[1] - tri[0], tri[2] - tri[0])) > 1e-4:
                res.append(tri)
        return res

    return fan(below_pts), fan(above_pts)


def _meshpart_to_qtris(mp: MeshPart, tag: str) -> list[tuple[np.ndarray, str, str]]:
    out = []
    for a, b, c in mp.tris:
        pts = np.array([mp.verts[a], mp.verts[b], mp.verts[c]], dtype=np.float64)
        out.append((pts, tag, "extra"))
    return out


def _build_segmented_geometry() -> tuple[
    dict[str, list[tuple[np.ndarray, str, str]]],
    list[tuple[np.ndarray, str, str]],
]:
    """Build surface buckets {surface_name: [(tri_q_3x3, tag, anim_group), ...]}."""
    nodes = _read_glb_nodes(GLB_PATH)

    # Track indices inside Bulldozer_1 (comp 1 & 2 from connectivity)
    b_pos, b_idx = nodes["Bulldozer"]
    from collections import deque
    vmap: dict[tuple[float, float, float], list[int]] = {}
    tkeys = []
    for ti, (a, b, c) in enumerate(b_idx):
        ks = []
        for vi in (a, b, c):
            k = tuple(np.round(b_pos[vi], 2))
            ks.append(k)
            vmap.setdefault(k, []).append(ti)
        tkeys.append(ks)
    seen = [False] * len(b_idx)
    b_comp = [-1] * len(b_idx)
    comps = []
    for ti in range(len(b_idx)):
        if seen[ti]:
            continue
        q = deque([ti])
        seen[ti] = True
        ct = []
        while q:
            u = q.popleft()
            ct.append(u)
            for k in tkeys[u]:
                for v in vmap[k]:
                    if not seen[v]:
                        seen[v] = True
                        q.append(v)
        comps.append(ct)
    comps.sort(key=len, reverse=True)
    for ci, ct in enumerate(comps):
        for ti in ct:
            b_comp[ti] = ci

    hull_tris: list[tuple[np.ndarray, str, str]] = []
    tracks_tris: list[tuple[np.ndarray, str, str]] = []
    blade_tris: list[tuple[np.ndarray, str, str]] = []
    glass_tris: list[tuple[np.ndarray, str, str]] = []

    cab_window_y_split = {420, 421, 422, 423, 426, 427, 430, 431, 436, 437}
    cab_window_pure = {414, 415}

    for ti, tri_v in enumerate(b_idx):
        pts_glb = b_pos[tri_v]
        cen = pts_glb.mean(axis=0)
        n = np.cross(pts_glb[1] - pts_glb[0], pts_glb[2] - pts_glb[0])
        nl = np.linalg.norm(n)
        n = n / nl if nl > 1e-6 else np.array([0.0, 1.0, 0.0])

        # Left/Right continuous track belts (components 1 & 2)
        if b_comp[ti] in (1, 2):
            qpts = np.array([_glb_to_quake(p) for p in pts_glb], dtype=np.float64)
            tracks_tris.append((qpts, "track_belt", "tracks"))
            continue

        # Cab window triangles
        if ti in cab_window_pure:
            qpts = np.array([_glb_to_quake(p) for p in pts_glb], dtype=np.float64)
            glass_tris.append((qpts, "cab_glass", "hull"))
            continue

        if ti in cab_window_y_split:
            below, above = _split_poly_y_plane(pts_glb, 48.0)
            for bt in below:
                qpts = np.array([_glb_to_quake(p) for p in bt], dtype=np.float64)
                hull_tris.append((qpts, "cab_door", "hull"))
            for at in above:
                qpts = np.array([_glb_to_quake(p) for p in at], dtype=np.float64)
                glass_tris.append((qpts, "cab_glass", "hull"))
            continue

        # Lower undercarriage track roller beams & side guards (|z| > 37, y < 22)
        if abs(cen[2]) > 37.0 and cen[1] < 24.0:
            qpts = np.array([_glb_to_quake(p) for p in pts_glb], dtype=np.float64)
            tracks_tris.append((qpts, "bogie_frame", "tracks"))
            continue

        # Identify detailed sub-regions inside Bulldozer hull
        if cen[0] > 49.0 and -45.0 < cen[1] < 50.0 and n[0] > 0.7:
            tag = "grille"
        elif 34.0 <= cen[0] <= 47.0 and 50.0 <= cen[1] <= 62.0 and 18.0 <= abs(cen[2]) <= 32.0:
            if cen[0] > 45.2 and n[0] > 0.7:
                tag = "headlight_lens"
            else:
                tag = "headlight_pod"
        elif -32.0 <= cen[0] <= -21.0 and 50.0 <= cen[1] and 21.0 <= cen[2] <= 29.0:
            tag = "exhaust"
        elif -118.0 <= cen[0] <= -46.0 and cen[1] >= 28.0:
            # Cab structure & roof (ROPS dark pillars, ochre roof top)
            if cen[1] >= 94.0 and n[1] > 0.7:
                tag = "cab_roof"
            else:
                tag = "cab_rops"
        elif cen[0] < -136.0 and n[0] < -0.7:
            tag = "rear_bumper"
        else:
            tag = "hood_ochre"

        qpts = np.array([_glb_to_quake(p) for p in pts_glb], dtype=np.float64)
        hull_tris.append((qpts, tag, "hull"))

    # Wheels (sprockets & idlers)
    for wname in ("Wheel_a", "Wheel_b", "Wheel_c", "Wheel_d"):
        wpos, widx = nodes[wname]
        for a, b, c in widx:
            qpts = np.array([_glb_to_quake(wpos[i]) for i in (a, b, c)], dtype=np.float64)
            tracks_tris.append((qpts, "wheel", wname))

    # Rear ripper (`Plug`)
    ppos, pidx = nodes["Plug"]
    for a, b, c in pidx:
        pts_glb = ppos[[a, b, c]]
        tag = "ripper_tooth" if pts_glb[:, 1].mean() < -45.0 else "ripper_frame"
        qpts = np.array([_glb_to_quake(p) for p in pts_glb], dtype=np.float64)
        tracks_tris.append((qpts, tag, "hull"))

    # Blade (`Ladle`) & Push Arms & Hydraulics (`Ladle_element_*`)
    lpos, lidx = nodes["Ladle"]
    for a, b, c in lidx:
        pts_glb = lpos[[a, b, c]]
        cen = pts_glb.mean(axis=0)
        n = np.cross(pts_glb[1] - pts_glb[0], pts_glb[2] - pts_glb[0])
        nl = np.linalg.norm(n)
        n = n / nl if nl > 1e-6 else np.array([1.0, 0.0, 0.0])
        if cen[1] < -55.0 and n[0] > 0.25:
            tag = "blade_lip"
        elif n[0] > 0.28 and abs(cen[2]) < 87.5:
            tag = "blade_front_steel"
        elif abs(cen[2]) >= 87.5:
            tag = "blade_ochre"
        else:
            tag = "blade_ochre"
        qpts = np.array([_glb_to_quake(p) for p in pts_glb], dtype=np.float64)
        blade_tris.append((qpts, tag, "blade"))

    for ename in (
        "Ladle_element_a", "Ladle_element_b", "Ladle_element__c",
        "Ladle_element_d", "Ladle_element_e", "Ladle_element_f",
        "Ladle_element_g", "Ladle_element_h",
    ):
        epos, eidx = nodes[ename]
        is_chrome = ename in ("Ladle_element_a", "Ladle_element__c")
        is_barrel = ename in ("Ladle_element_b", "Ladle_element_h")
        is_brace = ename in ("Ladle_element_e", "Ladle_element_f")
        for a, b, c in eidx:
            qpts = np.array([_glb_to_quake(epos[i]) for i in (a, b, c)], dtype=np.float64)
            if is_chrome:
                tag = "hyd_chrome"
            elif is_barrel:
                tag = "hyd_barrel"
            elif is_brace:
                tag = "push_brace"
            else:
                tag = "push_arm"
            blade_tris.append((qpts, tag, "blade" if (is_chrome or not is_barrel) else "hull"))

    # Add extra mechanical details cleanly modeled in Quake space
    # 1. Cab interior console, operator seat & joysticks (inside hull_body)
    cab_in = MeshPart("cab_in")
    cab_in.add_chamfer_box(-48, -9, -20, 20, 61.5, 65.5, ch=0.6)   # cab floor
    cab_in.add_chamfer_box(-40, -23, -12, 12, 65.5, 76.5, ch=1.5)  # seat base/cushion
    cab_in.add_chamfer_box(-41, -34, -11, 11, 76.5, 102.0, ch=1.5) # seat backrest
    cab_in.add_chamfer_box(-17, -9, -15, 15, 65.5, 86.0, ch=1.4)   # front dash console
    for sy in (-7.5, 7.5):
        cab_in.add_tube([(-14, sy, 81), (-17, sy, 93)], [1.1, 1.4], segs=8)  # steering/blade levers
    hull_tris.extend((pts, "cab_interior", "hull") for pts, _, _ in _meshpart_to_qtris(cab_in, "cab_interior"))

    # 2. Roof Amber Strobe Beacon + Flagpole collar + Chrome flagpole
    bcn = MeshPart("bcn")
    bcn.add_lathe((-21, 0, 123.5), (0, 0, 1), [(0, 4.2), (2.2, 4.2), (2.5, 3.6)], segs=12)
    hull_tris.extend((pts, "cab_rops", "hull") for pts, _, _ in _meshpart_to_qtris(bcn, "cab_rops"))
    dome = MeshPart("dome")
    dome.add_lathe((-21, 0, 125.8), (0, 0, 1), [(0, 3.4), (5.0, 3.0), (7.0, 1.5), (7.5, 0.0)], segs=12)
    hull_tris.extend((pts, "beacon_amber", "hull") for pts, _, _ in _meshpart_to_qtris(dome, "beacon_amber"))

    pole = MeshPart("pole")
    for sy in (-46.0, 46.0):
        pole.add_chamfer_box(-36.5, -31.5, sy - 2.6, sy + 2.6, 122.0, 126.5, ch=0.7)
    hull_tris.extend((pts, "cab_rops", "hull") for pts, _, _ in _meshpart_to_qtris(pole, "cab_rops"))
    mast = MeshPart("mast")
    for sy in (-46.0, 46.0):
        mast.add_tube([(-34.0, sy, 125.0), (-34.0, sy, 152.5)], [1.9, 1.6], segs=10)
        mast.add_lathe((-34.0, sy, 152.5), (0, 0, 1), [(0, 1.8), (2.0, 2.5), (3.5, 0.0)], segs=10)
    mast.add_tube([(-34.0, -47.5, 150.5), (-34.0, 47.5, 150.5)], [1.5, 1.5], segs=8)
    mast.add_tube([(-34.0, 0.0, 149.0), (-34.0, 0.0, 153.0)], [2.2, 1.9], segs=10)
    blade_tris.extend((pts, "hyd_chrome", "hull") for pts, _, _ in _meshpart_to_qtris(mast, "hyd_chrome"))

    # 3. Dual Front Blade Industrial Electromagnet Coils (bolted onto blade face at Y=+-30, Z=19..47)
    mag_yoke = MeshPart("mag_yoke")
    mag_coil = MeshPart("mag_coil")
    mag_pole = MeshPart("mag_pole")
    for ey in (-30.0, 30.0):
        # Heavy steel mounting flange + cast-iron U-yoke
        mag_yoke.add_chamfer_box(91, 99, ey - 12, ey + 12, 19, 46, ch=1.5)
        for pz in (23.5, 41.5):
            mag_coil.add_tube([(98, ey, pz), (109, ey, pz)], [5.2, 4.9], segs=12)
            mag_pole.add_chamfer_box(108, 115, ey - 5.2, ey + 5.2, pz - 4.4, pz + 4.4, ch=0.9)
    blade_tris.extend((pts, "ripper_frame", "blade") for pts, _, _ in _meshpart_to_qtris(mag_yoke, "ripper_frame"))
    blade_tris.extend((pts, "magnet_copper", "blade") for pts, _, _ in _meshpart_to_qtris(mag_coil, "magnet_copper"))
    blade_tris.extend((pts, "hyd_chrome", "blade") for pts, _, _ in _meshpart_to_qtris(mag_pole, "hyd_chrome"))

    return (
        {
            "hull_body": hull_tris,
            "tracks_gear": tracks_tris,
            "blade_steel": blade_tris,
        },
        glass_tris,
    )


# ---------------------------------------------------------------- Metric UV Unwrapper & AO Baker

def _orthonormal_basis(n: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Build deterministic world-aligned 2D tangent frame (tu, tv) perpendicular to normal n."""
    up = np.array([0.0, 0.0, 1.0]) if abs(n[2]) < 0.85 else np.array([1.0, 0.0, 0.0])
    tu = np.cross(up, n)
    tl = np.linalg.norm(tu)
    tu = tu / tl if tl > 1e-6 else np.array([1.0, 0.0, 0.0])
    tv = np.cross(n, tu)
    tv /= (np.linalg.norm(tv) or 1.0)
    # Orient tv upward whenever possible so vertical textures/mud stay right-side up
    if tv[2] < 0 and abs(n[2]) < 0.85:
        tv = -tv
        tu = -tu
    return tu, tv


def _unwrap_surface(tri_items: list[tuple[np.ndarray, str, str]]) -> dict:
    """Cluster triangles into smooth metric charts, weld vertices per chart, and shelf-pack into [0,1]^2."""
    n_tris = len(tri_items)
    tris_pts = np.array([it[0] for it in tri_items], dtype=np.float64)  # (M,3,3)
    tags = [it[1] for it in tri_items]
    anim_groups = [it[2] for it in tri_items]

    # Triangle normals & areas
    e1 = tris_pts[:, 1] - tris_pts[:, 0]
    e2 = tris_pts[:, 2] - tris_pts[:, 0]
    raw_n = np.cross(e1, e2)
    areas = np.linalg.norm(raw_n, axis=1)
    norms = raw_n / np.maximum(areas[:, None], 1e-8)

    # Adjacency by shared edge (matching rounded coords + same tag + same anim_group)
    edge_map: dict[tuple, list[int]] = {}
    for ti in range(n_tris):
        pts = np.round(tris_pts[ti], 2)
        for a, b in ((0, 1), (1, 2), (2, 0)):
            ka = tuple(pts[a])
            kb = tuple(pts[b])
            ek = (ka, kb) if ka <= kb else (kb, ka)
            edge_map.setdefault(ek, []).append(ti)

    adj: list[list[int]] = [[] for _ in range(n_tris)]
    for tlist in edge_map.values():
        if len(tlist) >= 2:
            for i in range(len(tlist)):
                for j in range(i + 1, len(tlist)):
                    u, v = tlist[i], tlist[j]
                    adj[u].append(v)
                    adj[v].append(u)

    # Flood-fill charts: require same tag, anim_group, and dot with seed normal > 0.50 (avoid foldover)
    chart_of = [-1] * n_tris
    charts: list[list[int]] = []
    for start in range(n_tris):
        if chart_of[start] != -1:
            continue
        seed_n = norms[start]
        cid = len(charts)
        chart_of[start] = cid
        stack = [start]
        members = []
        while stack:
            u = stack.pop()
            members.append(u)
            for v in adj[u]:
                if chart_of[v] == -1 and tags[v] == tags[start] and anim_groups[v] == anim_groups[start]:
                    if float(np.dot(norms[v], seed_n)) > 0.52 and float(np.dot(norms[v], norms[u])) > 0.65:
                        chart_of[v] = cid
                        stack.append(v)
        charts.append(members)

    # Compute local 2D coordinates (u, v) in Quake units for every chart
    chart_data = []
    for cid, ctris in enumerate(charts):
        avg_n = np.sum(norms[ctris] * np.maximum(areas[ctris], 1e-3)[:, None], axis=0)
        nl = np.linalg.norm(avg_n)
        avg_n = avg_n / nl if nl > 1e-6 else norms[ctris[0]]
        tu, tv = _orthonormal_basis(avg_n)

        all_pts = tris_pts[ctris].reshape(-1, 3)
        u_vals = all_pts @ tu
        v_vals = all_pts @ tv
        u0, u1 = float(u_vals.min()), float(u_vals.max())
        v0, v1 = float(v_vals.min()), float(v_vals.max())
        du = max(u1 - u0, 1.0)
        dv = max(v1 - v0, 1.0)
        chart_data.append({
            "cid": cid,
            "tris": ctris,
            "tag": tags[ctris[0]],
            "anim": anim_groups[ctris[0]],
            "tu": tu,
            "tv": tv,
            "u0": u0,
            "v0": v0,
            "w_u": du,
            "h_u": dv,
        })

    # Binary-search optimal global pixels-per-Quake-unit scale that packs cleanly into TEX_SIZE x TEX_SIZE
    pad = 4
    margin = 4

    def try_pack(scale: float) -> list[tuple[int, int, int, int]] | None:
        # Sort tallest first for compact shelf packing
        indexed = []
        for ch in chart_data:
            pw = max(14, int(math.ceil(ch["w_u"] * scale)))
            ph = max(14, int(math.ceil(ch["h_u"] * scale)))
            indexed.append((ph, pw, ch["cid"]))
        indexed.sort(reverse=True)

        placements = {}
        x, y, row_h = margin, margin, 0
        limit = TEX_SIZE - margin
        for ph, pw, cid in indexed:
            if pw + margin * 2 > TEX_SIZE:
                return None
            if x + pw > limit:
                x = margin
                y += row_h + pad
                row_h = 0
            if y + ph > limit:
                return None
            placements[cid] = (x, y, pw, ph)
            x += pw + pad
            if ph > row_h:
                row_h = ph
        return [placements[i] for i in range(len(chart_data))]

    lo, hi = 0.5, 14.0
    best_boxes = try_pack(lo)
    for _ in range(18):
        mid = 0.5 * (lo + hi)
        res = try_pack(mid)
        if res is not None:
            best_boxes = res
            lo = mid
        else:
            hi = mid
    assert best_boxes is not None

    # Weld vertices within each chart to reduce MD3 vertex count & smooth curved normals
    verts_q: list[tuple[float, float, float]] = []
    st_list: list[tuple[float, float]] = []
    v_norms: list[np.ndarray] = []
    v_anim: list[str] = []
    out_tris: list[tuple[int, int, int]] = []
    tri_meta: list[dict] = []

    for ch in chart_data:
        px, py, pw, ph = best_boxes[ch["cid"]]
        vweld: dict[tuple[float, float, float], int] = {}
        cverts: list[int] = []
        tu, tv = ch["tu"], ch["tv"]
        u0, v0 = ch["u0"], ch["v0"]
        du, dv = ch["w_u"], ch["h_u"]

        for ti in ch["tris"]:
            t_idx = []
            for k in range(3):
                p = tris_pts[ti, k]
                pk = (round(float(p[0]), 2), round(float(p[1]), 2), round(float(p[2]), 2))
                if pk not in vweld:
                    vi = len(verts_q)
                    vweld[pk] = vi
                    cverts.append(vi)
                    verts_q.append((float(p[0]), float(p[1]), float(p[2])))
                    v_norms.append(np.zeros(3, dtype=np.float64))
                    v_anim.append(ch["anim"])

                    uu = (float(np.dot(p, tu)) - u0) / du
                    vv = (float(np.dot(p, tv)) - v0) / dv
                    # Map local (0..1) inside padded interior pixel rectangle
                    su = (px + 0.5 + uu * max(1.0, pw - 1.0)) / float(TEX_SIZE)
                    sv = (py + 0.5 + (1.0 - vv) * max(1.0, ph - 1.0)) / float(TEX_SIZE)
                    st_list.append((su, sv))
                else:
                    vi = vweld[pk]
                t_idx.append(vi)
                v_norms[vi] += norms[ti] * max(areas[ti], 1e-4)

            out_tris.append((t_idx[0], t_idx[1], t_idx[2]))
            tri_meta.append({
                "tag": ch["tag"],
                "norm": norms[ti],
                "pts": tris_pts[ti],
                "st": [st_list[t_idx[0]], st_list[t_idx[1]], st_list[t_idx[2]]],
            })

    norm_list = []
    for n in v_norms:
        nl = np.linalg.norm(n)
        u = n / nl if nl > 1e-6 else np.array([0.0, 0.0, 1.0])
        norm_list.append((float(u[0]), float(u[1]), float(u[2])))

    return {
        "verts": verts_q,
        "norms": norm_list,
        "st": st_list,
        "tris": out_tris,
        "anim": v_anim,
        "tri_meta": tri_meta,
    }


# ---------------------------------------------------------------- Vectorized 3D Raycast AO Baker

def _rasterize_surface_buffers(surf_data: dict) -> dict[str, np.ndarray]:
    """Rasterize world pos, normal, chart tag_id, edge distance onto TEX_SIZE x TEX_SIZE map."""
    pos_buf = np.zeros((TEX_SIZE, TEX_SIZE, 3), dtype=np.float32)
    nrm_buf = np.zeros((TEX_SIZE, TEX_SIZE, 3), dtype=np.float32)
    tag_buf = np.full((TEX_SIZE, TEX_SIZE), -1, dtype=np.int32)
    edge_buf = np.ones((TEX_SIZE, TEX_SIZE), dtype=np.float32)  # min dist in px to triangle/chart boundary

    tag_names = sorted({m["tag"] for m in surf_data["tri_meta"]})
    tag_to_id = {t: i for i, t in enumerate(tag_names)}

    for m in surf_data["tri_meta"]:
        st = m["st"]
        xs = np.array([s * TEX_SIZE for s, _ in st], dtype=np.float64)
        ys = np.array([t * TEX_SIZE for _, t in st], dtype=np.float64)
        x0 = max(0, int(math.floor(xs.min())) - 1)
        x1 = min(TEX_SIZE - 1, int(math.ceil(xs.max())) + 1)
        y0 = max(0, int(math.floor(ys.min())) - 1)
        y1 = min(TEX_SIZE - 1, int(math.ceil(ys.max())) + 1)
        if x1 < x0 or y1 < y0:
            continue

        denom = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
        if abs(denom) < 1e-6:
            continue

        gy, gx = np.mgrid[y0 : y1 + 1, x0 : x1 + 1]
        px = gx + 0.5
        py = gy + 0.5
        l0 = ((ys[1] - ys[2]) * (px - xs[2]) + (xs[2] - xs[1]) * (py - ys[2])) / denom
        l1 = ((ys[2] - ys[0]) * (px - xs[2]) + (xs[0] - xs[2]) * (py - ys[2])) / denom
        l2 = 1.0 - l0 - l1

        mask = (l0 >= -0.025) & (l1 >= -0.025) & (l2 >= -0.025)
        if not np.any(mask):
            continue

        pts = m["pts"]
        nrm = m["norm"].astype(np.float32)
        tid = tag_to_id[m["tag"]]

        wpos = (l0[mask, None] * pts[0] + l1[mask, None] * pts[1] + l2[mask, None] * pts[2]).astype(np.float32)
        # Pixel distance to chart outer perimeter
        lmin = np.minimum(np.minimum(l0[mask], l1[mask]), l2[mask])
        edist = np.clip(lmin * math.sqrt(abs(denom)) * 0.65, 0.0, 1.0).astype(np.float32)

        sub_pos = pos_buf[y0 : y1 + 1, x0 : x1 + 1]
        sub_nrm = nrm_buf[y0 : y1 + 1, x0 : x1 + 1]
        sub_tag = tag_buf[y0 : y1 + 1, x0 : x1 + 1]
        sub_edg = edge_buf[y0 : y1 + 1, x0 : x1 + 1]

        sub_pos[mask] = wpos
        sub_nrm[mask] = nrm
        sub_tag[mask] = tid
        sub_edg[mask] = np.minimum(sub_edg[mask], edist)

    return {
        "pos": pos_buf,
        "nrm": nrm_buf,
        "tag": tag_buf,
        "edge": edge_buf,
        "tag_names": tag_names,
    }


def _bake_3d_ao(bufs: dict, occl_tris: np.ndarray) -> np.ndarray:
    """Compute soft 3D raytraced Ambient Occlusion on a TEX_SIZE//AO_DIV grid & upsample."""
    ds = TEX_SIZE // AO_DIV
    pos_s = bufs["pos"][::AO_DIV, ::AO_DIV]
    nrm_s = bufs["nrm"][::AO_DIV, ::AO_DIV]
    tag_s = bufs["tag"][::AO_DIV, ::AO_DIV]
    valid = tag_s >= 0

    ao_small = np.ones((ds, ds), dtype=np.float32)
    vy, vx = np.where(valid)
    n_pts = len(vy)
    if n_pts == 0:
        return np.ones((TEX_SIZE, TEX_SIZE), dtype=np.float32)

    pts = pos_s[vy, vx]  # (P, 3)
    nrms = nrm_s[vy, vx]
    # Normalize just in case
    nl = np.linalg.norm(nrms, axis=1, keepdims=True)
    nrms = nrms / np.maximum(nl, 1e-6)

    # 14 stratified cosine-weighted hemisphere directions in local Z-up tangent space
    n_rays = 14
    golden = (1.0 + math.sqrt(5.0)) * 0.5
    dirs_local = []
    for k in range(n_rays):
        z = math.sqrt(1.0 - (k + 0.5) / n_rays)
        r = math.sqrt(max(0.0, 1.0 - z * z))
        phi = 2.0 * math.pi * k / golden
        dirs_local.append((r * math.cos(phi), r * math.sin(phi), z))
    dirs_local_arr = np.array(dirs_local, dtype=np.float32)  # (R, 3)

    # Precompute triangle AABBs and edges for Moller-Trumbore
    v0 = occl_tris[:, 0].astype(np.float32)
    e1 = (occl_tris[:, 1] - occl_tris[:, 0]).astype(np.float32)
    e2 = (occl_tris[:, 2] - occl_tris[:, 0]).astype(np.float32)
    tri_min = occl_tris.min(axis=1).astype(np.float32)
    tri_max = occl_tris.max(axis=1).astype(np.float32)

    # Bucket points strictly per 28u spatial voxel so every batch broadphase AABB is tight
    vox = np.floor(pts / 28.0).astype(np.int32)
    keys = vox[:, 0] * 10000 + vox[:, 1] * 100 + vox[:, 2]
    order = np.argsort(keys)
    sorted_keys = keys[order]
    _, uniq_starts, uniq_counts = np.unique(sorted_keys, return_index=True, return_counts=True)
    ao_vals = np.ones(n_pts, dtype=np.float32)

    max_dist = 44.0
    batch_list = []
    for vs, vc in zip(uniq_starts, uniq_counts):
        for sub in range(0, int(vc), 192):
            batch_list.append(order[int(vs) + sub : int(vs) + min(int(vc), sub + 192)])

    for b_idx in batch_list:
        bp = pts[b_idx]  # (B, 3)
        bn = nrms[b_idx]
        # Tangents per point
        ref_up = np.where((np.abs(bn[:, 2:3]) < 0.85), np.array([[0.0, 0.0, 1.0]], np.float32), np.array([[1.0, 0.0, 0.0]], np.float32))
        tu = np.cross(ref_up, bn)
        tu /= np.maximum(np.linalg.norm(tu, axis=1, keepdims=True), 1e-6)
        tv = np.cross(bn, tu)

        # Ray directions (B, R, 3)
        rdirs = (
            tu[:, None, :] * dirs_local_arr[None, :, 0:1]
            + tv[:, None, :] * dirs_local_arr[None, :, 1:2]
            + bn[:, None, :] * dirs_local_arr[None, :, 2:3]
        )
        orig = bp + bn * 0.45  # (B, 3)

        # Broadphase cull tris intersecting batch bbox expanded by max_dist
        bmin = orig.min(axis=0) - max_dist
        bmax = orig.max(axis=0) + max_dist
        near = np.all((tri_max >= bmin) & (tri_min <= bmax), axis=1)
        if not np.any(near):
            # Still compute ground plane occlusion Z = 0
            hit_g = (rdirs[:, :, 2] < -0.02) & (orig[:, None, 2] < max_dist)
            tg = np.where(hit_g, -orig[:, None, 2] / np.minimum(rdirs[:, :, 2], -1e-4), max_dist)
            occ_g = np.where((tg > 0.2) & (tg < max_dist), (1.0 - tg / max_dist) ** 1.35, 0.0)
            ao_vals[b_idx] = 1.0 - 0.55 * occ_g.mean(axis=1)
            continue

        nv0 = v0[near]  # (T, 3)
        ne1 = e1[near]
        ne2 = e2[near]

        # Vectorized ray-tri intersection over (B, R, T) chunked across T
        min_t = np.full((len(b_idx), n_rays), max_dist, dtype=np.float32)
        t_chunk = 96
        for ts in range(0, len(nv0), t_chunk):
            cv0 = nv0[ts : ts + t_chunk]
            ce1 = ne1[ts : ts + t_chunk]
            ce2 = ne2[ts : ts + t_chunk]
            # pvec = cross(rdirs, ce2): (B, R, Tc, 3)
            pvec = np.cross(rdirs[:, :, None, :], ce2[None, None, :, :])
            det = np.einsum("brtk,tk->brt", pvec, ce1)
            good = np.abs(det) > 1e-5
            inv_det = np.where(good, 1.0 / np.where(good, det, 1.0), 0.0)
            tvec = orig[:, None, None, :] - cv0[None, None, :, :]
            u = np.einsum("brtk,brtk->brt", tvec, pvec) * inv_det
            good &= (u >= 0.0) & (u <= 1.0)
            qvec = np.cross(tvec, ce1[None, None, :, :])
            v = np.einsum("brk,brtk->brt", rdirs, qvec) * inv_det
            good &= (v >= 0.0) & (u + v <= 1.0)
            t_hit = np.einsum("tk,brtk->brt", ce2, qvec) * inv_det
            good &= (t_hit > 0.35) & (t_hit < max_dist)
            t_cand = np.where(good, t_hit, max_dist)
            min_t = np.minimum(min_t, t_cand.min(axis=2))

        # Ground plane Z = 0 soft contact shadow
        hit_g = (rdirs[:, :, 2] < -0.02) & (orig[:, None, 2] < max_dist)
        tg = np.where(hit_g, -orig[:, None, 2] / np.minimum(rdirs[:, :, 2], -1e-4), max_dist)
        tg = np.where((tg > 0.2) & (tg < max_dist), tg, max_dist)
        min_t = np.minimum(min_t, tg)

        occ = np.where(min_t < max_dist, (1.0 - min_t / max_dist) ** 1.35, 0.0)
        ao_vals[b_idx] = 1.0 - 0.72 * occ.mean(axis=1)

    ao_small[vy, vx] = np.clip(ao_vals, 0.16, 1.0)

    # Pad invalid pixels next to valid pixels before bilinear upsampling to stop dark bleed
    for _ in range(2):
        mask = valid
        pad_acc = np.zeros_like(ao_small)
        cnt = np.zeros_like(ao_small)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sy0 = max(0, -dy); sy1 = ds - max(0, dy)
            sx0 = max(0, -dx); sx1 = ds - max(0, dx)
            ty0 = max(0, dy);  ty1 = ds - max(0, -dy)
            tx0 = max(0, dx);  tx1 = ds - max(0, -dx)
            m = mask[sy0:sy1, sx0:sx1]
            pad_acc[ty0:ty1, tx0:tx1] += np.where(m, ao_small[sy0:sy1, sx0:sx1], 0.0)
            cnt[ty0:ty1, tx0:tx1] += m.astype(np.float32)
        fill = (~mask) & (cnt > 0)
        ao_small[fill] = pad_acc[fill] / cnt[fill]
        valid = valid | fill

    ao_img = Image.fromarray(np.clip(ao_small * 255.0, 0, 255).astype(np.uint8), mode="L")
    ao_full = ao_img.resize((TEX_SIZE, TEX_SIZE), Image.Resampling.BICUBIC)
    return np.array(ao_full, dtype=np.float32) / 255.0


# ---------------------------------------------------------------- Industrial Texture Synthesizer

def _triplanar_noise(pos: np.ndarray, scale: float, seed: int) -> np.ndarray:
    """Deterministic smooth 3D trigonometric-hash noise in [0, 1]."""
    p = pos * scale + seed * 0.37
    n = (
        np.sin(p[:, 0] * 1.7 + np.cos(p[:, 1] * 1.3 + p[:, 2] * 0.9))
        + 0.55 * np.sin(p[:, 1] * 3.1 - np.cos(p[:, 2] * 2.7 + p[:, 0] * 1.4))
        + 0.32 * np.cos(p[:, 2] * 5.3 + np.sin(p[:, 0] * 4.1 - p[:, 1] * 2.2))
    )
    return np.clip(n * 0.28 + 0.5, 0.0, 1.0)


def _paint_surface_texture(bufs: dict, ao_map: np.ndarray, out_png: Path, burn_png: Path | None = None) -> None:
    """Synthesize realistic Caterpillar industrial textures with 3D details, AO, and edge bleed."""
    pos = bufs["pos"]
    nrm = bufs["nrm"]
    tag = bufs["tag"]
    tag_names = bufs["tag_names"]
    valid = tag >= 0

    rgb = np.zeros((TEX_SIZE, TEX_SIZE, 3), dtype=np.float32)
    vy, vx = np.where(valid)
    p = pos[vy, vx]
    n = nrm[vy, vx]
    t_id = tag[vy, vx]

    px_x, px_y, px_z = p[:, 0], p[:, 1], p[:, 2]
    nx, ny, nz = n[:, 0], n[:, 1], n[:, 2]

    # Recover GLB coords for exact alignment to original feature bounds
    gx = px_x / GLB_SCALE - GLB_X_SHIFT
    gy = px_z / GLB_SCALE - GLB_Y_SHIFT
    gz = -px_y / GLB_SCALE

    # Multi-scale 3D noise for grit, brushed steel, mud spatter
    n_coarse = _triplanar_noise(p, 0.08, 11)
    n_med = _triplanar_noise(p, 0.26, 23)
    n_fine = _triplanar_noise(p, 0.85, 47)
    n_streak = _triplanar_noise(np.stack([px_x * 0.12, px_y * 1.4, px_z * 1.2], axis=1), 0.75, 91)

    c = np.zeros((len(vy), 3), dtype=np.float32)

    # Calibrated base palettes (for Zircon ~2x lightingDiffuse overbright!)
    OCHRE = np.array([122.0, 82.0, 15.0], np.float32)
    OCHRE_DARK = np.array([96.0, 62.0, 11.0], np.float32)
    ROPS_DARK = np.array([24.0, 26.0, 29.0], np.float32)
    CHARCOAL = np.array([34.0, 36.0, 40.0], np.float32)
    STEEL = np.array([76.0, 80.0, 86.0], np.float32)
    CHROME = np.array([146.0, 152.0, 160.0], np.float32)
    COPPER = np.array([118.0, 52.0, 24.0], np.float32)
    MUD = np.array([62.0, 49.0, 33.0], np.float32)

    for tid, tname in enumerate(tag_names):
        m = t_id == tid
        if not np.any(m):
            continue

        mgx, mgy, mgz = gx[m], gy[m], gz[m]
        mpx, mpy, mpz = px_x[m], px_y[m], px_z[m]
        mnx, mny, mnz = nx[m], ny[m], nz[m]
        mc, mm, mf, ms = n_coarse[m], n_med[m], n_fine[m], n_streak[m]

        if tname in ("hood_ochre", "cab_roof", "headlight_pod", "blade_ochre", "push_arm"):
            base = np.broadcast_to(OCHRE, (int(m.sum()), 3)).copy()
            # Subtle weathered paint tone variation
            base += (mc[:, None] - 0.5) * 14.0 + (mf[:, None] - 0.5) * 7.0

            # Hood side louvered engine vents + access doors on Bulldozer hood (X_glb in [-45, 45], Y_glb in [8, 48])
            if tname == "hood_ochre":
                side_hood = (np.abs(mny) > 0.7) & (mgx > -42.0) & (mgx < 44.0) & (mgy > 4.0) & (mgy < 48.0)
                # Access door recessed vertical panel seams
                seam = side_hood & (
                    (np.abs((mgx + 40.0) % 28.0 - 1.0) < 0.75)
                    | (np.abs(mgy - 46.5) < 0.75)
                    | (np.abs(mgy - 7.0) < 0.75)
                )
                base[seam] = np.array([42.0, 30.0, 9.0], np.float32)
                # Horizontal stamped louver vents (mid-upper hood)
                louver_box = side_hood & (mgx > -10.0) & (mgx < 34.0) & (mgy > 22.0) & (mgy < 43.0)
                louver_slot = louver_box & (np.abs((mgy - 22.0) % 4.2 - 1.5) < 0.9) & (np.abs((mgx + 10.0) % 14.0 - 7.0) < 5.0)
                base[louver_slot] = np.array([22.0, 20.0, 16.0], np.float32)
                # Row of small steel bolts near door edge
                bolts = side_hood & (mgy > 42.5) & (mgy < 45.2) & ((np.abs((mgx + 36.0) % 10.0) < 0.9))
                base[bolts] = np.array([62.0, 64.0, 68.0], np.float32)
                # Subtle dark bevel line cleanly below hood top edge (avoiding UV edge stairstep)
                trim = (np.abs(mny) > 0.7) & (mgx > -46.0) & (mgx < 46.0) & (mgy >= 47.6) & (mgy <= 49.4)
                base[trim] = OCHRE_DARK * 0.75
                # Hood top inspection hatches
                hood_top = (mnz > 0.8) & (mgx > -46.0) & (mgx < 48.0) & (np.abs(mgz) < 34.0)
                top_seam = hood_top & (
                    (np.abs((mgx + 38.0) % 24.0) < 0.8) | (np.abs(np.abs(mgz) - 22.0) < 0.8)
                )
                base[top_seam] = np.array([48.0, 34.0, 10.0], np.float32)

            if tname == "push_arm":
                # Dark grease collars & pivot pins near blade & rear trunnion
                pin = (mgx > 73.0) | (mgx < -46.0)
                base[pin] = CHARCOAL + (mf[pin, None] - 0.5) * 10.0

            c[m] = base

        elif tname == "grille":
            # Front radiator grille: bolted gunmetal frame + recessed honeycomb louvered radiator core
            base = np.full((int(m.sum()), 3), 26.0, np.float32)
            outer_frame = (np.abs(mgz) > 29.0) | (mgy > 42.0) | (mgy < -41.0)
            core = ~outer_frame
            # Outer ochre-to-charcoal bolted trim ring
            base[outer_frame] = CHARCOAL + (mf[outer_frame, None] - 0.5) * 10.0
            bolt = outer_frame & ((np.abs(mgz % 12.0 - 6.0) < 1.2) & (np.abs(mgy % 14.0 - 7.0) < 1.2))
            base[bolt] = STEEL
            # Recessed grille slats + tie bars
            slat_h = core & (np.abs((mgy + 50.0) % 4.5 - 2.2) < 1.1)
            slat_v = core & (np.abs((mgz + 36.0) % 8.0 - 4.0) < 1.0)
            base[core] = np.array([10.0, 11.0, 12.0], np.float32)
            base[slat_h | slat_v] = np.array([34.0, 36.0, 40.0], np.float32)
            c[m] = base

        elif tname == "headlight_pod":
            base = np.broadcast_to(CHARCOAL, (int(m.sum()), 3)).copy() + (mf[:, None] - 0.5) * 8.0
            c[m] = base

        elif tname == "headlight_lens":
            # Centered circular headlamp glass inside rectangular pod face
            cz = np.where(mgz > 0, 25.0, -25.0)
            cy = 55.5
            r = np.hypot(mgz - cz, mgy - cy)
            base = np.broadcast_to(CHARCOAL, (int(m.sum()), 3)).copy()
            bezel = (r >= 4.2) & (r < 5.3)
            glass_lens = r < 4.2
            base[bezel] = CHROME * 0.78
            # Textured glass flutes + warm halogen bulb reflection
            flute = 0.88 + 0.12 * np.sin((mgz[glass_lens] - cz[glass_lens]) * 3.4)
            glow = np.exp(-((r[glass_lens] / 3.2) ** 2))
            lens_col = (
                np.array([115.0, 118.0, 122.0], np.float32) * flute[:, None]
                + glow[:, None] * np.array([75.0, 62.0, 32.0], np.float32)
            )
            base[glass_lens] = lens_col
            c[m] = base

        elif tname == "exhaust":
            # Dark heat-blued cast iron exhaust pipe with soot lip at mouth
            base = np.full((int(m.sum()), 3), 24.0, np.float32)
            base += np.array([8.0, 4.0, 2.0], np.float32) * (1.0 - np.clip((mgy - 52.0) / 45.0, 0.0, 1.0))[:, None]
            soot = mgy > 91.0
            base[soot] = np.array([10.0, 10.0, 11.0], np.float32)
            c[m] = base + (mf[:, None] - 0.5) * 8.0

        elif tname in ("cab_rops", "cab_interior", "cab_door"):
            if tname == "cab_door":
                base = np.broadcast_to(OCHRE_DARK, (int(m.sum()), 3)).copy() + (mc[:, None] - 0.5) * 10.0
                # Door recessed handle & perimeter charcoal seal
                rim = (mgy > 44.5) | (mgy < 13.5) | (mgx < -108.0)
                base[rim] = ROPS_DARK
                handle = (mgx > -84.0) & (mgx < -76.0) & (mgy > 34.0) & (mgy < 38.0)
                base[handle] = CHARCOAL
            elif tname == "cab_interior":
                base = np.broadcast_to(CHARCOAL * 0.78, (int(m.sum()), 3)).copy() + (mf[:, None] - 0.5) * 6.0
                # Subtle gauge cluster accents on front dash top/back
                gauges = (mpx > -18.5) & (mpz > 74.0) & (mpz < 84.0) & (np.abs(mpy) < 10.0) & (np.abs((mpy + 8.0) % 5.0 - 2.5) < 1.3)
                base[gauges] = np.array([48.0, 72.0, 56.0], np.float32)
            else:
                base = np.broadcast_to(ROPS_DARK, (int(m.sum()), 3)).copy() + (mf[:, None] - 0.5) * 7.0
            c[m] = base

        elif tname == "rear_bumper":
            base = np.broadcast_to(OCHRE_DARK, (int(m.sum()), 3)).copy()
            # Industrial diagonal hazard chevron stripes across rear deck edge
            haz_band = (mgy > -12.0) & (mgy < 10.0) & (np.abs(mgz) < 38.0)
            stripe = ((mgz[haz_band] + mgy[haz_band] * 0.9) % 14.0) < 7.0
            hb_col = np.where(stripe[:, None], np.array([18.0, 18.0, 20.0], np.float32), np.array([124.0, 84.0, 12.0], np.float32))
            base[haz_band] = hb_col
            # Dual ruby taillights
            tl = (mgy >= 10.0) & (mgy <= 18.0) & ((np.abs(mgz) >= 24.0) & (np.abs(mgz) <= 33.0))
            base[tl] = np.array([96.0, 14.0, 12.0], np.float32)
            c[m] = base

        elif tname == "beacon_amber":
            rib = 0.85 + 0.15 * np.sin(mpz * 2.8)
            c[m] = np.array([165.0, 86.0, 10.0], np.float32) * rib[:, None]

        elif tname == "track_belt":
            # Grouser track shoes spaced regularly around perimeter using world X / Z phase
            # Outer/top/bottom shoes have bright steel wear crests; recessed valleys carry dark earth/mud
            phase = np.where(
                np.abs(mnx) > 0.7,
                mpz,   # vertical sprocket ends step by Z
                mpx,   # horizontal top/bottom runs step by X
            )
            in_cleat = (np.abs(phase % 7.5 - 3.75) < 1.55)
            side_plate = np.abs(mny) > 0.6
            base = np.full((int(m.sum()), 3), 26.0, np.float32)
            base[in_cleat] = np.array([58.0, 61.0, 66.0], np.float32)
            base[side_plate] = np.array([32.0, 33.0, 36.0], np.float32)
            # Center guide link recess
            guide = (~side_plate) & (np.abs(np.abs(mpy) - 34.5) < 2.2)
            base[guide] = np.array([18.0, 18.0, 20.0], np.float32)
            c[m] = base + (mf[:, None] - 0.5) * 9.0

        elif tname == "bogie_frame":
            base = np.broadcast_to(CHARCOAL, (int(m.sum()), 3)).copy() + (mc[:, None] - 0.5) * 10.0
            bolts = (np.abs(mny) > 0.7) & (np.abs((mpx + 40.0) % 18.0 - 9.0) < 1.3) & (np.abs(mpz - 22.0) < 1.6)
            base[bolts] = STEEL
            c[m] = base

        elif tname == "wheel":
            # Distance from local axle in Quake XZ plane
            cx = np.where(mpx > -20.0, WHEEL_AXLES["Wheel_a"][0], WHEEL_AXLES["Wheel_b"][0])
            cz = WHEEL_AXLES["Wheel_a"][1]
            dx = mpx - cx
            dz = mpz - cz
            r = np.hypot(dx, dz)
            ang = np.arctan2(dz, dx)
            is_side = np.abs(mny) > 0.65
            base = np.broadcast_to(OCHRE_DARK, (int(m.sum()), 3)).copy()
            # Outer track sprocket rim
            outer_rim = (~is_side) | (r > 13.8)
            base[outer_rim] = CHARCOAL + (mf[outer_rim, None] - 0.5) * 10.0
            # Center planetary hub cap
            hub = is_side & (r < 6.4)
            base[hub] = np.array([28.0, 30.0, 34.0], np.float32)
            # 8 radial lug bolts around hub
            bolt_ang = (ang + math.pi) * (8.0 / (2.0 * math.pi))
            lug = is_side & (r > 4.3) & (r < 6.0) & (np.abs(bolt_ang - np.round(bolt_ang)) < 0.22)
            base[lug] = CHROME * 0.72
            c[m] = base

        elif tname in ("ripper_frame", "ripper_tooth", "push_brace"):
            base = np.broadcast_to(CHARCOAL if tname != "ripper_tooth" else STEEL, (int(m.sum()), 3)).copy()
            if tname == "ripper_tooth":
                # Shiny worn bright tips at bottom of ripper shanks
                tip = mpz < 12.0
                base[tip] = CHROME * 0.78
            c[m] = base + (ms[:, None] - 0.5) * 16.0

        elif tname == "blade_front_steel":
            # Bare cold-rolled scratched carbon steel (NOT solid yellow!)
            base = np.broadcast_to(STEEL, (int(m.sum()), 3)).copy()
            # Vertical & diagonal rock-scrape scratches across moldboard
            scratches = (ms - 0.5) * 34.0 + (mf - 0.5) * 14.0
            base += scratches[:, None]
            # Top spill lip retains chipped faded ochre paint
            top_lip = mpz > 52.0
            chipped = top_lip & (mm > 0.36)
            base[chipped] = OCHRE * 0.88 + (mf[chipped, None] - 0.5) * 12.0
            c[m] = np.clip(base, 18.0, 145.0)

        elif tname == "blade_lip":
            # Heavy dark hardened steel replaceable cutting lip with bolted hex flange heads
            base = np.full((int(m.sum()), 3), 34.0, np.float32)
            bolts = (mpz > 8.5) & (mpz < 13.5) & (np.abs((mpy + 64.0) % 14.0 - 7.0) < 1.5)
            base[bolts] = STEEL * 1.15
            edge_wear = mpz < 4.2
            base[edge_wear] = STEEL * 1.1
            c[m] = base + (mf[:, None] - 0.5) * 10.0

        elif tname == "hyd_barrel":
            base = np.broadcast_to(OCHRE_DARK, (int(m.sum()), 3)).copy()
            # Black hydraulic wiper collar seal near rod exit
            seal = (mpz < 52.0) & (mpz > 44.0)
            base[seal] = np.array([18.0, 19.0, 21.0], np.float32)
            c[m] = base + (mf[:, None] - 0.5) * 8.0

        elif tname == "hyd_chrome":
            # Anisotropic brushed chrome sheen
            sheen = 0.88 + 0.16 * np.sin((mpx + mpz) * 0.6 + mnz * 2.2)
            c[m] = np.clip(CHROME * sheen[:, None] + (mf[:, None] - 0.5) * 10.0, 40.0, 185.0)

        elif tname == "magnet_copper":
            # Wound dark copper coil bands + oxidized varnish ribs
            rib = 0.80 + 0.25 * np.sin(mpx * 4.2)
            base = COPPER * rib[:, None]
            rim = (mpx < 99.6) | (mpx > 107.4)
            base[rim] = np.array([92.0, 22.0, 18.0], np.float32)
            c[m] = base

        else:
            c[m] = CHARCOAL

    # Universal Lower Undercarriage Earth / Dirt Spatter (Z_q < 28u) + Crevice Grime
    mud_amt = np.clip((26.0 - px_z) / 26.0, 0.0, 1.0) * (0.25 + 0.65 * n_coarse)
    # Extra mud near bottom of steel blade
    blade_mask = np.isin(t_id, [tag_names.index(x) for x in ("blade_front_steel", "blade_lip") if x in tag_names])
    mud_amt = np.where(blade_mask & (px_z < 22.0), np.maximum(mud_amt, 0.45 * np.clip((22.0 - px_z) / 16.0, 0.0, 1.0)), mud_amt)
    mud_amt = np.clip(mud_amt * 0.55, 0.0, 0.62)
    c = c * (1.0 - mud_amt[:, None]) + MUD * mud_amt[:, None]

    # Multiply by Baked 3D Ambient Occlusion + Gentle Top Sky Bounce
    ao = ao_map[vy, vx]
    sky_lift = 0.90 + 0.16 * np.clip(nz, -0.4, 1.0)
    lit = (0.28 + 0.72 * ao) * sky_lift
    c = c * lit[:, None]

    rgb[vy, vx] = np.clip(c, 4.0, 230.0)

    # Edge bleed dilation (3 passes) so bilinear filtering at chart borders never shows black seams
    mask = valid.copy()
    for _ in range(3):
        acc = np.zeros_like(rgb)
        cnt = np.zeros((TEX_SIZE, TEX_SIZE), dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)):
            sy0 = max(0, -dy); sy1 = TEX_SIZE - max(0, dy)
            sx0 = max(0, -dx); sx1 = TEX_SIZE - max(0, dx)
            ty0 = max(0, dy);  ty1 = TEX_SIZE - max(0, -dy)
            tx0 = max(0, dx);  tx1 = TEX_SIZE - max(0, -dx)
            m = mask[sy0:sy1, sx0:sx1]
            acc[ty0:ty1, tx0:tx1] += np.where(m[:, :, None], rgb[sy0:sy1, sx0:sx1], 0.0)
            cnt[ty0:ty1, tx0:tx1] += m.astype(np.float32)
        fill = (~mask) & (cnt > 0)
        rgb[fill] = acc[fill] / cnt[fill, None]
        mask |= fill

    out_png.parent.mkdir(parents=True, exist_ok=True)
    img_u8 = np.clip(rgb, 0, 255).astype(np.uint8)
    Image.fromarray(img_u8, mode="RGB").save(out_png, optimize=True)

    if burn_png is not None:
        # Charred / fire-damaged wreck variant: heavy soot + rusty darkened paint
        soot = (0.22 + 0.25 * ao_map)[:, :, None]
        burn_arr = np.clip(rgb * soot * np.array([1.05, 0.88, 0.76], np.float32), 0, 255).astype(np.uint8)
        Image.fromarray(burn_arr, mode="RGB").save(burn_png, optimize=True)


# ---------------------------------------------------------------- Extra Auxiliary Surfaces & Assets

def _build_auxiliary_parts() -> dict[str, tuple[str, MeshPart]]:
    """Build cab glass, 3D seated Will, and top pink finial topper."""
    UV_Q1 = (0.04, 0.04, 0.46, 0.46)
    UV_Q2 = (0.54, 0.04, 0.96, 0.46)
    UV_Q3 = (0.04, 0.54, 0.46, 0.96)
    UV_Q4 = (0.54, 0.54, 0.96, 0.96)

    # 3D Seated Will inside cab (X=-37..-17, Y=-14..14, Z=73..119)
    SHIRT_CLEAN = (0.10, 0.62, 0.40, 0.94)
    driver = MeshPart("driver_will")
    # Jeans/pants waist & thighs
    driver.add_chamfer_box(-36, -18, -12, 12, 70, 79, ch=2.0, uv_rect=(0.15, 0.90, 0.35, 0.98))
    # Plaid shirt torso (front, sides & back cleanly inside shirt fabric swatch)
    driver.add_chamfer_box(-35, -18, -13.5, 13.5, 77, 102, ch=3.2, uv_rect=SHIRT_CLEAN, side_uv=SHIRT_CLEAN, top_uv=SHIRT_CLEAN)
    # Crisp chest portrait projection on front of shirt
    driver.add_quad((-17.7, 11.5, 78), (-17.7, -11.5, 78), (-18.6, -10.5, 101), (-18.6, 10.5, 101), (0.10, 0.95), (0.40, 0.95), (0.40, 0.62), (0.10, 0.62))
    # Neck cylinder connecting collar to chin
    driver.add_tube([(-26.5, 0, 100), (-26.0, 0, 104.5)], [4.5, 4.2], segs=8, uv_rect=UV_Q4)
    # Arms reaching forward onto steering levers
    for sy in (-1, 1):
        driver.add_tube([(-27, sy * 14, 96), (-20, sy * 10, 88)], [4.2, 3.7], segs=8, uv_rect=SHIRT_CLEAN)
        driver.add_tube([(-20, sy * 10, 88), (-15, sy * 7.5, 89)], [3.3, 2.8], segs=8, uv_rect=UV_Q4)
    # Head (back/sides mapped to dark hair & collar Q2, front smiling face Q1!)
    hx0, hx1, hy, hz0, hz1 = -33, -19, 8.2, 102.5, 118.5
    driver.add_chamfer_box(hx0, hx1 - 1.2, -hy, hy, hz0, hz1, ch=1.5, uv_rect=(0.62, 0.08, 0.88, 0.36), side_uv=(0.64, 0.08, 0.86, 0.32), top_uv=(0.68, 0.05, 0.82, 0.16))
    driver.add_quad((-19.9, hy, hz0), (-19.9, -hy, hz0), (-19.9, -hy, hz1), (-19.9, hy, hz1), (0.06, 0.45), (0.44, 0.45), (0.44, 0.04), (0.06, 0.04))

    # Bright Pink Sculpted Finial Topper mounted right atop center flag crossbar (X=-34, Y=0, Z=150..171.5)
    topper = MeshPart("flag_topper")
    for sy in (-4.0, 4.0):
        topper.add_lathe((-34.0, sy, 150.2), (0, 0, 1), [(0.0, 0.1), (1.1, 3.4), (3.1, 4.2), (5.2, 3.3), (6.4, 0.1)], segs=12, uv_rect=(0.15, 0.25, 0.45, 0.75))
    topper.add_lathe(
        (-34.0, 0.0, 151.5),
        (0, 0, 1),
        [
            (0.0, 3.8),
            (2.2, 2.9),
            (6.4, 3.2),
            (10.5, 3.4),
            (13.2, 3.0),
            (14.1, 4.2),
            (16.4, 3.8),
            (18.6, 2.1),
            (20.0, 0.0),
        ],
        segs=14,
        uv_rect=(0.10, 0.08, 0.90, 0.92),
    )

    return {"driver_will": ("progs/wd_will", driver), "flag_topper": ("progs/wd_topper", topper)}


def make_flag_mesh(phase: float, wind_amp: float, droop: float = 0.0) -> MeshPart:
    """Create a long, wavier double-sided WILL DOZER banner above cab showing full text + zero clipping.

    Spans across Y = [-46..+46] (92u wide!) at Z = 123.5..150.5 so full WILL DOZER reads boldly from chase cam
    & front while staying cleanly under 162u interior ceilings (with pink topper at Z = 150..165 above).
    """
    p = MeshPart("flag_banner")
    ny, nz = 20, 6
    y_min, y_max = -46.0, 46.0
    z_bot, z_top = 123.5 - droop * 0.4, 150.5 - droop * 0.4
    x_bar = -34.0

    for side in (-1, 1):
        grid = []
        for iy in range(ny + 1):
            t_y = iy / float(ny)
            y = y_min + t_y * (y_max - y_min)
            col = []
            for iz in range(nz + 1):
                t_z = iz / float(nz)
                free = 1.0 - t_z
                w1 = math.sin(phase - t_y * 7.2 + free * 2.1)
                w2 = 0.45 * math.sin(phase * 1.5 + t_y * 11.5 - free * 1.4)
                x_wave = x_bar - 6.0 * free - wind_amp * 0.95 * free * (w1 + w2)
                z_cur = z_bot + t_z * (z_top - z_bot) - 2.2 * free * math.cos(phase - t_y * 5.0)
                col.append((x_wave + side * 0.3, y, z_cur))
            grid.append(col)

        for iy in range(ny):
            t0, t1 = iy / float(ny), (iy + 1) / float(ny)
            for iz in range(nz):
                v0 = 1.0 - iz / float(nz)
                v1 = 1.0 - (iz + 1) / float(nz)
                p00, p10 = grid[iy][iz], grid[iy + 1][iz]
                p11, p01 = grid[iy + 1][iz + 1], grid[iy][iz + 1]
                if side < 0:
                    u0, u1 = 1.0 - t0, 1.0 - t1
                    p.add_quad(p00, p10, p11, p01, (u0, v0), (u1, v0), (u1, v1), (u0, v1))
                else:
                    u0, u1 = t0, t1
                    p.add_quad(p10, p00, p01, p11, (u1, v0), (u0, v0), (u0, v1), (u1, v1))
    return p


def make_magnet_fx_mesh(scale: float, x_off: float, spin_deg: float) -> MeshPart:
    """Create a wide Kirby-style swirling airflow suction funnel + wind rings across blade front."""
    p = MeshPart("magnet_fx")
    is_active = scale > 0.85
    funnel_scale = max(0.02, (scale - 0.72) / 0.85) if is_active else 0.015

    n_seg = 22
    n_rings = 6
    for cone_idx, (r_near, r_far, len_cone, twist_dir) in enumerate((
        (38.0, 162.0, 235.0, 1.0),
        (24.0, 112.0, 190.0, -1.3),
    )):
        if not is_active:
            r_near, r_far, len_cone = 1.5, 2.5, 2.0
        ring_verts = []
        for ir in range(n_rings):
            u = ir / float(n_rings - 1)
            x = 114.0 + x_off * 0.4 + (u ** 1.08) * len_cone * (funnel_scale if is_active else 1.0)
            r = (r_near + (r_far - r_near) * (u ** 0.82)) * (1.0 if not is_active else (0.78 + 0.36 * scale * 0.6))
            pulse = 1.0 + (0.10 * math.sin(math.radians(spin_deg * 1.5) - u * 5.0) if is_active else 0.0)
            r *= pulse
            row = []
            for iseg in range(n_seg):
                ang = 2.0 * math.pi * (iseg / float(n_seg)) + math.radians(spin_deg * twist_dir) + u * 2.4 * twist_dir
                y = math.cos(ang) * r
                z = 54.0 + math.sin(ang) * r * 0.86
                row.append((x, y, z))
            ring_verts.append(row)
        for ir in range(n_rings - 1):
            u0 = ir / float(n_rings - 1)
            u1 = (ir + 1) / float(n_rings - 1)
            for iseg in range(n_seg):
                jn = (iseg + 1) % n_seg
                v0 = iseg / float(n_seg)
                v1 = (iseg + 1) / float(n_seg)
                p.add_quad(
                    ring_verts[ir][iseg],
                    ring_verts[ir + 1][iseg],
                    ring_verts[ir + 1][jn],
                    ring_verts[ir][jn],
                    (u0, v0), (u1, v0), (u1, v1), (u0, v1),
                    two_sided=True,
                )

    for iring in range(2):
        phase = ((spin_deg / 360.0) + iring * 0.5) % 1.0
        x_ring = (295.0 - 178.0 * phase) if is_active else 114.0
        r_ring = (132.0 - 94.0 * phase) if is_active else 1.5
        ca = math.cos(math.radians(spin_deg * 0.8 + iring * 45.0))
        sa = math.sin(math.radians(spin_deg * 0.8 + iring * 45.0))
        pts = []
        for dy, dz in [(-r_ring, -r_ring), (r_ring, -r_ring), (r_ring, r_ring), (-r_ring, r_ring)]:
            pts.append((x_ring, dy * ca - dz * sa, 54.0 + (dy * sa + dz * ca) * 0.86))
        p.add_quad(pts[0], pts[1], pts[2], pts[3], (0, 0), (0.45, 0), (0.45, 0.45), (0, 0.45), two_sided=True)
    return p


def _write_auxiliary_textures_and_shaders(progs_dir: Path, shader_path: Path) -> None:
    # 1. Cab laminated safety glass (subtle cyan slate tint + dark perimeter gasket)
    gls = Image.new("RGBA", (256, 256), (95, 130, 150, 74))
    dgl = ImageDraw.Draw(gls)
    dgl.rectangle([0, 0, 255, 255], outline=(24, 26, 30, 220), width=10)
    dgl.line([(24, 232), (138, 22)], fill=(210, 235, 248, 125), width=14)
    dgl.line([(68, 232), (170, 42)], fill=(210, 235, 248, 85), width=8)
    gls.save(progs_dir / "wd_glass.png", optimize=True)

    # 2. Kirby-style crisp translucent wind-stream & suction vortex streaks (additive, soft white-sky-cyan)
    y_i, x_i = np.mgrid[0:256, 0:256].astype(np.float32)
    u_n = x_i / 255.0
    v_n = y_i / 255.0
    # Crisp helical wind ribbons along U (funnel axis) & V (circumference)
    ribs = np.exp(-((np.sin((v_n * 6.0 + u_n * 1.5) * math.pi)) ** 2) / 0.10)
    taper = np.maximum(0.0, np.sin(np.clip(u_n, 0.0, 1.0) * math.pi)) ** 0.75
    streak = ribs * taper * (0.55 + 0.45 * np.cos(u_n * 6.0 * math.pi))
    # Subtle soft wind-ring in top-left quadrant for ring quads
    dist = np.sqrt((x_i - 58.0) ** 2 + (y_i - 58.0) ** 2) / 54.0
    ring = np.exp(-((dist - 0.76) / 0.14) ** 2) * 0.85
    mask_ring = ((x_i < 118) & (y_i < 118)).astype(np.float32)
    glow = np.clip(streak * (1.0 - mask_ring * 0.4) + ring * mask_ring, 0.0, 1.0)
    fx = np.zeros((256, 256, 3), dtype=np.uint8)
    fx[:, :, 0] = np.clip(glow * 215, 0, 255).astype(np.uint8)
    fx[:, :, 1] = np.clip(glow * 240, 0, 255).astype(np.uint8)
    fx[:, :, 2] = np.clip(glow * 255, 0, 255).astype(np.uint8)
    Image.fromarray(fx).save(progs_dir / "wd_magnet_fx.png", optimize=True)

    # 3. 3D Seated Will texture (overbright-balanced)
    will_atlas = Image.open(REF_DIR / "will_cab_atlas.png").convert("RGB")
    arr_w = np.clip(np.array(will_atlas, dtype=np.float32) * 0.72, 0, 255).astype(np.uint8)
    Image.fromarray(arr_w).save(progs_dir / "wd_will.png", optimize=True)

    # 4. Rugged weathered WILL DOZER banner (1024x512, full word padding, calibrated for Zircon 2x overbright)
    flag = Image.new("RGB", (1024, 512), (132, 92, 16))
    dfl = ImageDraw.Draw(flag)
    dfl.rectangle([0, 0, 1023, 511], outline=(18, 18, 20), width=26)
    dfl.rectangle([32, 32, 991, 479], outline=(128, 24, 18), width=14)
    for x in range(46, 978, 64):
        dfl.polygon([(x, 46), (x + 32, 46), (x + 16, 76), (x - 16, 76)], fill=(20, 20, 22))
        dfl.polygon([(x, 465), (x + 32, 465), (x + 16, 435), (x - 16, 435)], fill=(20, 20, 22))
    f_sz = 196
    while f_sz > 80:
        font_big = _load_font(f_sz)
        bbox = dfl.textbbox((0, 0), "WILL DOZER", font=font_big)
        if (bbox[2] - bbox[0]) <= 860:
            break
        f_sz -= 10
    txt = "WILL DOZER"
    bbox = dfl.textbbox((0, 0), txt, font=font_big)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (1024 - tw) // 2 - bbox[0]
    ty = (512 - th) // 2 - bbox[1]
    dfl.text((tx + 8, ty + 8), txt, font=font_big, fill=(128, 24, 18))
    dfl.text((tx, ty), txt, font=font_big, fill=(14, 14, 16))
    # Subtle woven canvas texture + cloth fold shade
    rng = np.random.default_rng(7711)
    farr = np.array(flag, dtype=np.float32)
    yy, xx = np.mgrid[0:512, 0:1024]
    weave = 0.94 + 0.06 * np.sin(xx * 0.45) * np.cos(yy * 0.45)
    grit = 1.0 + rng.normal(0.0, 0.03, size=(512, 1024, 1))
    farr = np.clip(farr * weave[:, :, None] * grit, 0, 255).astype(np.uint8)
    Image.fromarray(farr).save(progs_dir / "wd_flag.png", optimize=True)

    # 4b. Bright glossy pink finial topper texture (calibrated for Zircon 2x overbright)
    ty_i, tx_i = np.mgrid[0:128, 0:128].astype(np.float32)
    tu_n = tx_i / 127.0
    tv_n = ty_i / 127.0
    gloss = np.exp(-(((tu_n - 0.35) / 0.14) ** 2)) * 46.0
    rib_p = 0.92 + 0.08 * np.sin(tv_n * 24.0 * math.pi)
    ptex = np.zeros((128, 128, 3), dtype=np.uint8)
    ptex[:, :, 0] = np.clip((165.0 * rib_p) + gloss, 0, 225).astype(np.uint8)
    ptex[:, :, 1] = np.clip((58.0 * rib_p) + gloss * 0.75, 0, 210).astype(np.uint8)
    ptex[:, :, 2] = np.clip((108.0 * rib_p) + gloss * 0.90, 0, 225).astype(np.uint8)
    Image.fromarray(ptex).save(progs_dir / "wd_topper.png", optimize=True)

    # 5. Skins & Shaders
    clean_map = {
        "hull_body": "progs/wd_body",
        "tracks_gear": "progs/wd_tracks",
        "blade_steel": "progs/wd_blade",
        "cab_glass": "progs/wd_glass",
        "driver_will": "progs/wd_will",
        "flag_banner": "progs/wd_flag",
        "flag_topper": "progs/wd_topper",
        "magnet_fx": "progs/wd_magnet_fx",
    }
    (progs_dir / "will_dozer.md3_0.skin").write_text(
        "\n".join(f"{k},{v}" for k, v in clean_map.items()) + "\n", encoding="ascii"
    )
    burn_map = dict(clean_map)
    burn_map["hull_body"] = "progs/wd_body_burn"
    burn_map["tracks_gear"] = "progs/wd_tracks_burn"
    burn_map["blade_steel"] = "progs/wd_blade_burn"
    (progs_dir / "will_dozer.md3_1.skin").write_text(
        "\n".join(f"{k},{v}" for k, v in burn_map.items()) + "\n", encoding="ascii"
    )

    shader_path.parent.mkdir(parents=True, exist_ok=True)
    opaque = ("wd_body", "wd_body_burn", "wd_tracks", "wd_tracks_burn", "wd_blade", "wd_blade_burn", "wd_will", "wd_flag", "wd_topper")
    lines = ["// generated by source/mm_tools/will_dozer/build_will_dozer_md3.py\n"]
    for sh in opaque:
        lines.append(f"progs/{sh}\n{{\n\tcull none\n\t{{\n\t\tmap progs/{sh}\n\t\trgbGen lightingDiffuse\n\t}}\n}}\n")
    lines.append(
        "progs/wd_glass\n{\n\tcull none\n\t{\n\t\tmap progs/wd_glass\n\t\tblendfunc blend\n\t\talphaGen const 0.25\n\t}\n}\n"
    )
    lines.append(
        "progs/wd_magnet_fx\n{\n\tcull none\n\t{\n\t\tmap progs/wd_magnet_fx\n\t\tblendfunc add\n\t\ttcMod scroll -1.8 0.2\n\t\trgbGen const ( 0.72 0.88 1.00 )\n\t}\n}\n"
    )
    shader_path.write_text("\n".join(lines), encoding="ascii")


# ---------------------------------------------------------------- Frame Animation & MD3 Export

def _rot_about_y_center(pt: tuple[float, float, float], cx: float, cz: float, deg: float) -> tuple[float, float, float]:
    r = math.radians(deg)
    ca, sa = math.cos(r), math.sin(r)
    dx = pt[0] - cx
    dz = pt[2] - cz
    return (cx + dx * ca + dz * sa, pt[1], cz - dx * sa + dz * ca)


def build_md3(out_assets_dir: Path = ASSETS_DIR) -> Path:
    progs_dir = out_assets_dir / "progs"
    shader_path = out_assets_dir / "scripts" / "will_dozer.shader"
    progs_dir.mkdir(parents=True, exist_ok=True)

    opaque_buckets, glass_tris = _build_segmented_geometry()
    aux = _build_auxiliary_parts()

    # Complete collider soup (excluding glass & FX) for true 3D self-occlusion AO
    occl_list = []
    for tlist in opaque_buckets.values():
        for pts, _, _ in tlist:
            occl_list.append(pts)
    occl_tris = np.array(occl_list, dtype=np.float64)

    tex_specs = {
        "hull_body": ("progs/wd_body", progs_dir / "wd_body.png", progs_dir / "wd_body_burn.png"),
        "tracks_gear": ("progs/wd_tracks", progs_dir / "wd_tracks.png", progs_dir / "wd_tracks_burn.png"),
        "blade_steel": ("progs/wd_blade", progs_dir / "wd_blade.png", progs_dir / "wd_blade_burn.png"),
    }

    unwrapped: dict[str, dict] = {}
    for sname, tris_bucket in opaque_buckets.items():
        u_data = _unwrap_surface(tris_bucket)
        bufs = _rasterize_surface_buffers(u_data)
        ao = _bake_3d_ao(bufs, occl_tris)
        _, tex_png, burn_png = tex_specs[sname]
        _paint_surface_texture(bufs, ao, tex_png, burn_png)
        unwrapped[sname] = u_data

    # Package cab_glass into a clean MeshPart preserving outward winding
    glass_mp = MeshPart("cab_glass")
    for pts, _, _ in glass_tris:
        # Compute local glass ST
        n = np.cross(pts[1] - pts[0], pts[2] - pts[0])
        nl = np.linalg.norm(n)
        n = n / nl if nl > 1e-6 else np.array([1.0, 0.0, 0.0])
        tu, tv = _orthonormal_basis(n)
        uvs = []
        for k in range(3):
            u = 0.08 + 0.84 * (((pts[k] @ tu) + 25.0) / 50.0)
            v = 0.08 + 0.84 * (1.0 - np.clip((pts[k][2] - 88.0) / 34.0, 0.0, 1.0))
            uvs.append((float(np.clip(u, 0.02, 0.98)), float(np.clip(v, 0.02, 0.98))))
        base_idx = len(glass_mp.verts)
        for k in range(3):
            glass_mp.verts.append(tuple(pts[k]))
            glass_mp.norms.append(tuple(n))
            glass_mp.st.append(uvs[k])
        glass_mp.tris.append((base_idx, base_idx + 1, base_idx + 2))

    _write_auxiliary_textures_and_shaders(progs_dir, shader_path)

    # Animate all surfaces across N_FRAMES (40)
    surf_order = ["hull_body", "tracks_gear", "blade_steel", "cab_glass", "driver_will", "flag_banner", "flag_topper", "magnet_fx"]
    frames_per_surf: dict[str, list[tuple[list, list]]] = {n: [] for n in surf_order}
    frame_names: list[str] = []

    for fi in range(N_FRAMES):
        if fi < 8:
            t = fi / 8.0
            bob_z = 0.7 * math.sin(2 * math.pi * t)
            pitch = 0.35 * math.cos(2 * math.pi * t)
            blade_dx, blade_dz = 0.0, 0.0
            wheel_deg = 0.0
            will_bob = 1.2 * math.sin(2 * math.pi * t)
            will_pitch = 1.5 * math.sin(2 * math.pi * t)
            flag_phase, wind, droop = 2 * math.pi * t, 4.5, 0.0
            fx_scale, fx_x, fx_spin = 0.04, 0.0, t * 180.0
            frame_names.append(f"idle_{fi}")
        elif fi < 20:
            t = (fi - 8) / 12.0
            bob_z = 1.6 * abs(math.sin(4 * math.pi * t))
            pitch = 0.95 * math.sin(4 * math.pi * t)
            blade_dx, blade_dz = 0.5 * math.sin(4 * math.pi * t), 0.4 * math.cos(4 * math.pi * t)
            wheel_deg = t * 360.0
            will_bob = 2.0 * math.sin(4 * math.pi * t)
            will_pitch = 2.5 * math.sin(2 * math.pi * t)
            flag_phase, wind, droop = 2 * math.pi * t * 2.0, 8.5, 0.0
            fx_scale, fx_x, fx_spin = 0.05, 0.0, t * 360.0
            frame_names.append(f"drive_{fi - 8}")
        elif fi < 30:
            t = (fi - 20) / 10.0
            bob_z = 1.1 * math.sin(6 * math.pi * t)
            pitch = -1.6 + 0.8 * math.sin(6 * math.pi * t)
            blade_dx, blade_dz = -2.5 + 1.2 * math.sin(6 * math.pi * t), 3.0
            wheel_deg = t * 360.0
            will_bob = 1.6 * math.sin(6 * math.pi * t)
            will_pitch = -5.5
            flag_phase, wind, droop = 2 * math.pi * t * 3.0, 10.5, 0.0
            fx_scale, fx_x, fx_spin = 1.45 + 0.25 * math.sin(4 * math.pi * t), 3.0 + 2.5 * math.sin(4 * math.pi * t), t * 720.0
            frame_names.append(f"suck_{fi - 20}")
        elif fi < 36:
            t = (fi - 30) / 6.0
            kick = math.sin(math.pi * t)
            bob_z = 2.6 * kick
            pitch = 3.0 * kick
            blade_dx, blade_dz = 13.0 * kick, 2.5 * kick
            wheel_deg = t * 180.0
            will_bob = 2.4 * kick
            will_pitch = 7.5 * kick
            flag_phase, wind, droop = 2 * math.pi * t * 2.0, 11.2, 0.0
            fx_scale, fx_x, fx_spin = 1.65 - 0.75 * t, 15.0 * kick, t * 540.0
            frame_names.append(f"launch_{fi - 30}")
        else:
            t = (fi - 36) / 4.0
            bob_z = -3.2
            pitch = 5.5
            blade_dx, blade_dz = -3.0, -3.5
            wheel_deg = 0.0
            will_bob = -4.0
            will_pitch = 10.0
            flag_phase, wind, droop = 0.4 * t, 1.5, 14.0
            fx_scale, fx_x, fx_spin = 0.02, -8.0, 0.0
            frame_names.append(f"wreck_{fi - 36}")

        # 1. Three baked GLB surfaces
        for sname in ("hull_body", "tracks_gear", "blade_steel"):
            ud = unwrapped[sname]
            vv, nn = [], []
            for p, n, ag in zip(ud["verts"], ud["norms"], ud["anim"]):
                if ag == "tracks":
                    vv.append(p)
                    nn.append(n)
                elif ag in WHEEL_AXLES:
                    cx, cz = WHEEL_AXLES[ag]
                    vv.append(_rot_about_y_center(p, cx, cz, wheel_deg))
                    nn.append(rot_y(n, wheel_deg) if wheel_deg != 0.0 else n)
                elif ag == "blade":
                    q = rot_y(p, pitch * 0.4) if pitch != 0.0 else p
                    qn = rot_y(n, pitch * 0.4) if pitch != 0.0 else n
                    vv.append(vadd(q, (blade_dx, 0.0, blade_dz)))
                    nn.append(qn)
                else:
                    # "hull"
                    q = rot_y(p, pitch) if pitch != 0.0 else p
                    qn = rot_y(n, pitch) if pitch != 0.0 else n
                    vv.append(vadd(q, (0.0, 0.0, bob_z)))
                    nn.append(qn)
            frames_per_surf[sname].append((vv, nn))

        # 2. Cab glass, 3D seated Will & pink finial topper
        for sname, mp in (("cab_glass", glass_mp), ("driver_will", aux["driver_will"][1]), ("flag_topper", aux["flag_topper"][1])):
            vv, nn = [], []
            ang = will_pitch if sname == "driver_will" else pitch
            dz = (bob_z + will_bob) if sname == "driver_will" else (bob_z - droop * 0.4 if sname == "flag_topper" else bob_z)
            for p, n in zip(mp.verts, mp.norms):
                q = rot_y(p, ang) if ang != 0.0 else p
                qn = rot_y(n, ang) if ang != 0.0 else n
                vv.append(vadd(q, (0.0, 0.0, dz)))
                nn.append(qn)
            frames_per_surf[sname].append((vv, nn))

        # 3. Waving flag + glowing magnet halo rings
        flg = make_flag_mesh(flag_phase, wind, droop=droop)
        frames_per_surf["flag_banner"].append((list(flg.verts), list(flg.norms)))
        mfx = make_magnet_fx_mesh(fx_scale, fx_x, fx_spin)
        frames_per_surf["magnet_fx"].append((list(mfx.verts), list(mfx.norms)))

    surfaces = []
    shaders_all = {
        "hull_body": "progs/wd_body",
        "tracks_gear": "progs/wd_tracks",
        "blade_steel": "progs/wd_blade",
        "cab_glass": "progs/wd_glass",
        "driver_will": "progs/wd_will",
        "flag_banner": "progs/wd_flag",
        "flag_topper": "progs/wd_topper",
        "magnet_fx": "progs/wd_magnet_fx",
    }
    ref_flag = make_flag_mesh(0.0, 3.0)
    ref_mfx = make_magnet_fx_mesh(0.5, 0.0, 0.0)

    for sname in surf_order:
        if sname in unwrapped:
            tris = unwrapped[sname]["tris"]
            st = unwrapped[sname]["st"]
        elif sname == "cab_glass":
            tris, st = glass_mp.tris, glass_mp.st
        elif sname in aux:
            tris, st = aux[sname][1].tris, aux[sname][1].st
        elif sname == "flag_banner":
            tris, st = ref_flag.tris, ref_flag.st
        else:
            tris, st = ref_mfx.tris, ref_mfx.st

        surfaces.append(
            {
                "name": sname,
                "shader": shaders_all[sname],
                "tris": list(tris),
                "st": list(st),
                "frames": frames_per_surf[sname],
            }
        )

    out_md3 = progs_dir / "will_dozer.md3"
    md3lib.write(str(out_md3), {"name": "will_dozer", "surfaces": surfaces, "frame_names": frame_names})
    print(f"Wrote {out_md3} ({N_FRAMES} frames, {len(surfaces)} surfaces, {out_md3.stat().st_size / 1024:.1f} KB)")
    return out_md3


if __name__ == "__main__":
    build_md3()
