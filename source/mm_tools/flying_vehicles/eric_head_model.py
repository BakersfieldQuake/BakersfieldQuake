"""Eric's Head (3x Giant Ears) + Watermelon Four Loko Can MD3 builder.

Replaces the distorted isotropic 3x ear scaling and misaligned |y|=10.8 surface
split with:
  - Exact curved anatomical ear-root segmentation (zero temple/hair bat-horns,
    zero inner-lobe notches, connected-component cleanup).
  - Position-welded Taubin smoothing on skull/neck/back (preserving sharp
    original facial features: nose, eyes, philtrum, lips, chin) + skull ridge
    and dangling-neck removal.
  - Non-bloated 3.0x ear scaling (3.0x span & height from geodesic seam
    distance with crisp ~4.2u root ramp and lobe-aware pivot so the front
    ear-cheek junction never stretches, preserving ~1.25x thin anatomical
    cross-section, ~16 deg backward sweep, and ~7 deg backward pitch).
  - Minimal surgical texture repair on `bigears.png` (preserving 100% of original
    sharp face/nose/freckle/philtrum/eye/cheek photography while removing UV
    black gutters, crown hair skin blotches, and medial ear-back hair bleed).
  - Watertight 180-frame clip deformation across all 12 `common.CLIPS` states.

Runs strictly on Python 3.12 + numpy + Pillow (CI-safe).
"""
from __future__ import annotations

import heapq
import io
import math
import os
import sys
import tempfile
import zipfile
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageEnhance

HERE = Path(__file__).resolve().parent
MM_TOOLS_DIR = HERE.parent

for _p in (str(HERE), str(MM_TOOLS_DIR)):
    if _p not in sys.path:
        sys.path.insert(0, _p)

import common as C  # noqa: E402
import md3lib  # noqa: E402


_BASE_SCALE = 2.35


def _ear_root_y_unscaled(z: np.ndarray) -> np.ndarray:
    """Curved anatomical |Y| boundary between cheek/jaw and ear in unscaled bigears.md3."""
    return np.interp(
        z,
        [-8.0, -6.0, -4.5, -2.5, 0.0, 2.5, 5.6],
        [4.75, 4.85, 5.15, 5.75, 6.52, 7.22, 7.35],
    )


def _compute_welded_normals(verts: np.ndarray, tris: np.ndarray) -> np.ndarray:
    """Compute smooth vertex normals averaged across duplicated UV-seam positions."""
    pos_r = np.round(verts, 3)
    _, inv = np.unique(pos_r, axis=0, return_inverse=True)
    v0, v1, v2 = verts[tris[:, 0]], verts[tris[:, 1]], verts[tris[:, 2]]
    fn = np.cross(v1 - v0, v2 - v0)
    wn = np.zeros((int(inv.max()) + 1, 3), dtype=np.float32)
    np.add.at(wn, inv[tris[:, 0]], fn)
    np.add.at(wn, inv[tris[:, 1]], fn)
    np.add.at(wn, inv[tris[:, 2]], fn)
    wn /= np.maximum(np.linalg.norm(wn, axis=1, keepdims=True), 1e-8)
    return wn[inv]


def _finalize_welded_surface(
    name: str,
    shader: str,
    uv: np.ndarray,
    tris: np.ndarray,
    frame_verts: list[np.ndarray],
) -> dict[str, Any]:
    """Pack an MD3 surface using seam-welded smooth vertex normals."""
    assert len(uv) <= C.HARD_MD3_VERTS, f"{name}: {len(uv)} verts exceeds {C.HARD_MD3_VERTS}"
    assert len(tris) <= C.HARD_MD3_TRIS, f"{name}: {len(tris)} tris exceeds {C.HARD_MD3_TRIS}"
    t_list = [tuple(map(int, row)) for row in tris]
    st_list = [(float(u), float(v)) for u, v in uv]
    frames = []
    for v_arr in frame_verts:
        n_arr = _compute_welded_normals(v_arr, tris)
        frames.append((
            [(float(p[0]), float(p[1]), float(p[2])) for p in v_arr],
            [(float(n[0]), float(n[1]), float(n[2])) for n in n_arr],
        ))
    return dict(name=name, shader=shader, tris=t_list, st=st_list, frames=frames)


def _taubin_smooth_welded(
    verts: np.ndarray,
    tris: np.ndarray,
    weights: np.ndarray,
    iters: int = 8,
    lam: float = 0.50,
    mu: float = -0.51,
) -> np.ndarray:
    """Position-welded Taubin smoothing so UV seams never split apart."""
    pos_round = np.round(verts, 4)
    _, inv, counts = np.unique(pos_round, axis=0, return_inverse=True, return_counts=True)
    n_u = int(inv.max()) + 1
    u_pos = np.zeros((n_u, 3), dtype=np.float32)
    np.add.at(u_pos, inv, verts)
    u_pos /= counts[:, None]

    u_w = np.zeros(n_u, dtype=np.float32)
    np.add.at(u_w, inv, weights)
    u_w /= counts

    utr = inv[tris]
    nbrs: list[set[int]] = [set() for _ in range(n_u)]
    for a, b, c in utr:
        ia, ib, ic = int(a), int(b), int(c)
        nbrs[ia].update((ib, ic))
        nbrs[ib].update((ia, ic))
        nbrs[ic].update((ia, ib))
    for i in range(n_u):
        nbrs[i].discard(i)

    deg = np.array([max(1, len(s)) for s in nbrs], dtype=np.float32)
    edges_u: list[int] = []
    edges_v: list[int] = []
    for i, s in enumerate(nbrs):
        for j in s:
            edges_u.append(i)
            edges_v.append(j)
    eu = np.array(edges_u, dtype=np.int32)
    ev = np.array(edges_v, dtype=np.int32)

    p = u_pos.copy()
    for _ in range(iters):
        for factor in (lam, mu):
            avg = np.zeros_like(p)
            np.add.at(avg, eu, p[ev])
            avg /= deg[:, None]
            p = p + (factor * u_w)[:, None] * (avg - p)
    return p[inv]


def _keep_main_tri_component(tris: np.ndarray, v: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Split triangle list into (largest_connected_component, stray_tris) using 3D-welded adjacency."""
    if len(tris) == 0:
        return tris, tris[:0]
    pos_r = np.round(v, 4)
    _, inv = np.unique(pos_r, axis=0, return_inverse=True)
    utr = inv[tris]
    vert_to_tris: dict[int, list[int]] = {}
    for ti, (a, b, c) in enumerate(utr):
        vert_to_tris.setdefault(int(a), []).append(ti)
        vert_to_tris.setdefault(int(b), []).append(ti)
        vert_to_tris.setdefault(int(c), []).append(ti)

    vis = np.zeros(len(tris), dtype=bool)
    comps: list[list[int]] = []
    for start in range(len(tris)):
        if vis[start]:
            continue
        stack = [start]
        vis[start] = True
        comp: list[int] = []
        while stack:
            ti = stack.pop()
            comp.append(ti)
            for vi in utr[ti]:
                for nt in vert_to_tris[int(vi)]:
                    if not vis[nt]:
                        vis[nt] = True
                        stack.append(nt)
        comps.append(comp)
    comps.sort(key=len, reverse=True)
    main_idx = np.array(comps[0], dtype=np.int32)
    mask = np.zeros(len(tris), dtype=bool)
    mask[main_idx] = True
    return tris[mask], tris[~mask]


def _dilate_black_gutters(tex: Image.Image, iters: int = 10) -> Image.Image:
    """Flood-fill dark UV island gutters outward with nearest valid island color."""
    arr = np.asarray(tex.convert("RGB"), dtype=np.float32)
    valid = np.max(arr, axis=2) > 22.0
    out = arr.copy()
    for _ in range(iters):
        if valid.all():
            break
        acc = np.zeros_like(out)
        cnt = np.zeros(valid.shape, dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
            sy = np.roll(out, dy, axis=0)
            sv = np.roll(valid, dy, axis=0)
            sx = np.roll(sy, dx, axis=1)
            svx = np.roll(sv, dx, axis=1)
            acc += sx * svx[..., None]
            cnt += svx.astype(np.float32)
        fill = (~valid) & (cnt > 0)
        out[fill] = acc[fill] / cnt[fill, None]
        valid = valid | fill
    return Image.fromarray(np.clip(np.rint(out), 0, 255).astype(np.uint8), "RGB")


def _repair_bigears_texture(tex_raw: Image.Image) -> Image.Image:
    """Minimal targeted cleanup of UV gutters and hair/ear-fringe spots while keeping
    100% of original sharp facial skin, freckles, nose bridge, philtrum, and eyes intact."""
    tex = tex_raw.resize((1024, 1024), Image.Resampling.LANCZOS)
    arr = np.asarray(tex, dtype=np.float32)

    # 1) Remove pink skin strip along very top edge of bangs (x=610..810, y=0..22)
    bang_hair = np.median(arr[28:55, 650:770], axis=(0, 1))
    top_bangs = arr[0:22, 610:810]
    pink_top = ((top_bangs[..., 0] - top_bangs[..., 2]) > 14.0) & (top_bangs.mean(axis=2) > 65.0)
    top_bangs[pink_top] = bang_hair

    # 2) Clear ONLY the dark brown hair strip BELOW Top-right face island (y=218..296)
    #    so short gutter dilation fills the black gap with cheek skin instead of brown hair
    sub_below = arr[218:296, 605:825]
    sub_below[sub_below.mean(axis=2) < 120.0] = 0.0

    # 3) Clean pink ear-skin smudge inside left temple hair in Top-center (x=390..468, y=25..165)
    hair_sample = np.median(arr[360:460, 530:650], axis=(0, 1))
    tc_hair = arr[25:165, 390:468]
    tc_hair[(tc_hair[..., 0] - tc_hair[..., 2]) > 18.0] = hair_sample

    # 4) Clean dark hair fringe along medial edges of both ear-back islands
    for x0, x1, rx0, rx1 in ((310, 392, 398, 445), (838, 922, 760, 815)):
        ear_ref = np.median(arr[400:520, rx0:rx1], axis=(0, 1))
        eb = arr[375:635, x0:x1]
        dark_fringe = (eb.mean(axis=2) > 18.0) & (eb.mean(axis=2) < 142.0)
        eb[dark_fringe] = 0.15 * eb[dark_fringe] + 0.85 * ear_ref

    # 5) Short 10px gutter dilation (avoids smearing far across islands) + crispness lift
    cleaned = _dilate_black_gutters(Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)), iters=10)
    return ImageEnhance.Sharpness(cleaned).enhance(1.18)


def _apply_per_tri_uv_remaps(
    hv: np.ndarray,
    hst: np.ndarray,
    htr: np.ndarray,
    tri_mask: np.ndarray,
    new_tri_uvs: np.ndarray,
) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Assign new (nt, 3, 2) UVs only to triangles where tri_mask is True without stretching neighbors."""
    verts = list(hv)
    uvs = list(hst)
    tris = htr.copy()

    cache: dict[tuple[int, int, int], int] = {}
    for ti in np.nonzero(tri_mask)[0]:
        for c in range(3):
            vi = int(tris[ti, c])
            nu, nv = float(new_tri_uvs[ti, c, 0]), float(new_tri_uvs[ti, c, 1])
            key = (vi, int(round(nu * 2048)), int(round(nv * 2048)))
            if key not in cache:
                idx = len(verts)
                verts.append(hv[vi])
                uvs.append(np.array([nu, nv], dtype=np.float32))
                cache[key] = idx
            tris[ti, c] = cache[key]

    v_arr = np.asarray(verts, dtype=np.float32)
    uv_arr = np.asarray(uvs, dtype=np.float32)
    used, inv = np.unique(tris.reshape(-1), return_inverse=True)
    return v_arr[used], uv_arr[used], inv.reshape(-1, 3).astype(np.int32)


def _split_and_clean_bigears(bakersfield_pk3: Path):
    """Load bigears.md3 + bigears.png, clean skull/neck while preserving sharp face UVs, and split surfaces."""
    with zipfile.ZipFile(bakersfield_pk3) as z:
        d = z.read("progs/bigears.md3")
        tex_raw = Image.open(io.BytesIO(z.read("progs/bigears.png"))).convert("RGB")
    tmp = tempfile.mktemp(".md3")
    try:
        with open(tmp, "wb") as f:
            f.write(d)
        m = md3lib.read(tmp)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)

    s0 = m["surfaces"][0]
    v = np.array(s0["frames"][0][0], dtype=np.float32)
    st = np.array(s0["st"], dtype=np.float32)
    tr = np.array(s0["tris"], dtype=np.int32)

    # 1) Pull dangling neck stalactite behind chin (x < 3.8, z < jaw_floor) smoothly up to clean jaw-to-nape contour
    t_x = np.clip((v[:, 0] - (-5.0)) / 9.0, 0.0, 1.0)
    jaw_floor = -6.0 - 2.9 * t_x - 0.5 * (1.0 - np.clip(np.abs(v[:, 1]) / 5.0, 0.0, 1.0))
    excess = np.maximum(0.0, jaw_floor - v[:, 2])
    v[:, 2] += excess * C.smoothstep01((3.8 - v[:, 0]) / 2.2)

    # 2) Suppress vertical skull fin ridge around x ~ -0.8, z > 8.0
    ridge_w = (
        C.smoothstep01((v[:, 2] - 8.0) / 2.0)
        * np.exp(-0.5 * ((v[:, 0] + 0.8) / 1.1) ** 2)
        * np.exp(-0.5 * (v[:, 1] / 5.0) ** 2)
    )
    v[:, 2] -= 0.65 * ridge_w

    # 3) Selective smoothing: smooth skull/back/neck (0.88) and lateral cheek horizontal shelf (0.48),
    #    while keeping nose, eyes, philtrum, lips, and chin crisp (0.14)
    y_bnd = _ear_root_y_unscaled(v[:, 2])
    is_ear_v = (np.abs(v[:, 1]) > y_bnd) & (v[:, 0] >= -3.5) & (v[:, 0] <= 1.0) & (v[:, 2] <= 5.6)
    is_front_face = (v[:, 0] > 2.5) & (v[:, 2] > -8.0) & (v[:, 2] < 5.8)
    is_lateral_cheek_shelf = (
        (v[:, 0] > 4.5)
        & (np.abs(v[:, 1]) > 1.5)
        & (v[:, 2] > -4.6)
        & (v[:, 2] < -2.8)
    )
    sm_w = np.where(
        is_ear_v,
        0.12,
        np.where(is_lateral_cheek_shelf, 0.48, np.where(is_front_face, 0.14, 0.88)),
    ).astype(np.float32)
    v = _taubin_smooth_welded(v, tr, sm_w, iters=8, lam=0.50, mu=-0.51)

    v_sc = v * _BASE_SCALE

    # 4) Curved anatomical ear split (keeps full round upper helix <= 5.6) + exclude temple-hair border tris
    tex_clean = _repair_bigears_texture(tex_raw)
    t_arr = np.asarray(tex_clean, dtype=np.float32)
    th, tw, _ = t_arr.shape

    tc = v[tr].mean(axis=1)
    tc_ybnd = _ear_root_y_unscaled(tc[:, 2])
    uv_tc = st[tr].mean(axis=1)
    px_tc = np.clip((uv_tc[:, 0] * (tw - 1)).astype(int), 0, tw - 1)
    py_tc = np.clip((uv_tc[:, 1] * (th - 1)).astype(int), 0, th - 1)
    rgb_tc = t_arr[py_tc, px_tc]
    is_temple_border = (np.abs(tc[:, 1]) < 7.60) & (tc[:, 2] > 2.0) & (
        (uv_tc[:, 0] < 0.28) | ((rgb_tc.mean(axis=1) < 135.0) & (uv_tc[:, 1] < 0.35))
    )
    in_ear_box = (tc[:, 0] >= -3.5) & (tc[:, 0] <= 1.0) & (tc[:, 2] <= 5.6) & (~is_temple_border)
    is_l = in_ear_box & (tc[:, 1] > tc_ybnd)
    is_r = in_ear_box & (tc[:, 1] < -tc_ybnd)

    l_main, l_stray = _keep_main_tri_component(tr[is_l], v_sc)
    r_main, r_stray = _keep_main_tri_component(tr[is_r], v_sc)
    h_tris = np.concatenate([tr[~(is_l | is_r)], l_stray, r_stray], axis=0)

    parts: dict[str, tuple[np.ndarray, np.ndarray, np.ndarray]] = {}
    for gname, gtris in (("head", h_tris), ("ear_left", l_main), ("ear_right", r_main)):
        uniq, inv = np.unique(gtris.reshape(-1), return_inverse=True)
        parts[gname] = (v_sc[uniq].copy(), st[uniq].copy(), inv.reshape(-1, 3).astype(np.int32))

    # 5) Safe per-triangle UV cleanup ONLY for crown hair skin blotches & far-lateral right cheek/jaw behind face
    hv, hst, htr = parts["head"]
    hv_un = hv / _BASE_SCALE
    tc_h = hv_un[htr].mean(axis=1)
    uv_c = hst[htr].mean(axis=1)
    px = np.clip((uv_c[:, 0] * (tw - 1)).astype(int), 0, tw - 1)
    py = np.clip((uv_c[:, 1] * (th - 1)).astype(int), 0, th - 1)
    sampled_c = t_arr[py, px]

    new_uvs = hst[htr].copy()
    remap = np.zeros(len(htr), dtype=bool)

    is_hair_tri = ((tc_h[:, 2] > 4.5) | (tc_h[:, 0] < -2.2)) & ~((tc_h[:, 0] > 4.5) & (tc_h[:, 2] < 7.0))
    bad_hair_uv = (
        ((sampled_c[:, 0] - sampled_c[:, 2]) > 14.0)
        | (sampled_c.mean(axis=1) > 88.0)
        | (uv_c[:, 0] < 0.48)
        | (uv_c[:, 0] > 0.72)
        | (uv_c[:, 1] < 0.30)
        | (uv_c[:, 1] > 0.56)
    )
    m_hair = is_hair_tri & bad_hair_uv
    if m_hair.any():
        pts = hv_un[htr[m_hair]]
        new_uvs[m_hair, :, 0] = 0.595 + np.clip(pts[..., 1] / 8.0, -1.0, 1.0) * 0.065
        new_uvs[m_hair, :, 1] = 0.435 - np.clip((pts[..., 2] - 2.0) / 8.5, -1.0, 1.0) * 0.075
        remap |= m_hair

    # Strictly far-lateral right cheek/jawline behind eye/front-face (tc_x < 5.0, tc_y < -4.2)
    m_rcheek_lat = (
        (tc_h[:, 1] < -4.2)
        & (tc_h[:, 0] >= -2.5)
        & (tc_h[:, 0] < 5.0)
        & (tc_h[:, 2] >= -8.8)
        & (tc_h[:, 2] <= 4.0)
        & (uv_c[:, 0] < 0.35)
    )
    if m_rcheek_lat.any():
        pts = hv_un[htr[m_rcheek_lat]]
        tx = np.clip((pts[..., 0] - (-2.0)) / 7.5, 0.0, 1.0)
        tz = np.clip((4.0 - pts[..., 2]) / 12.8, 0.0, 1.0)
        new_uvs[m_rcheek_lat, :, 0] = 0.495 + 0.062 * tx
        new_uvs[m_rcheek_lat, :, 1] = 0.110 + 0.165 * tz
        remap |= m_rcheek_lat

    hv, hst, htr = _apply_per_tri_uv_remaps(hv, hst, htr, remap, new_uvs)
    parts["head"] = (hv, hst, htr)

    # 6) Clean medial ear-back hair bleed ONLY on back-facing triangles near root that hit non-ear islands
    for ename, u_box in (("ear_left", (0.390, 0.425, 0.415, 0.505)), ("ear_right", (0.785, 0.820, 0.415, 0.505))):
        ev, est, etr = parts[ename]
        ev_un = ev / _BASE_SCALE
        v0, v1, v2 = ev_un[etr[:, 0]], ev_un[etr[:, 1]], ev_un[etr[:, 2]]
        fn = np.cross(v1 - v0, v2 - v0)
        fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-8)
        tc_e = ev_un[etr].mean(axis=1)
        uv_ce = est[etr].mean(axis=1)
        bad_ear = (fn[:, 0] < -0.25) & (np.abs(tc_e[:, 1]) < 8.5) & ((uv_ce[:, 0] < 0.30) | (uv_ce[:, 1] < 0.28))
        if bad_ear.any():
            e_new = est[etr].copy()
            pts = ev_un[etr[bad_ear]]
            u0, u1, vv0, vv1 = u_box
            ty_e = np.clip((np.abs(pts[..., 1]) - 6.0) / 8.0, 0.0, 1.0)
            tz_e = np.clip((5.0 - pts[..., 2]) / 12.5, 0.0, 1.0)
            e_new[bad_ear, :, 0] = u0 + (u1 - u0) * ty_e
            e_new[bad_ear, :, 1] = vv0 + (vv1 - vv0) * tz_e
            ev, est, etr = _apply_per_tri_uv_remaps(ev, est, etr, bad_ear, e_new)
            parts[ename] = (ev, est, etr)

    tex_norm = C.calibrate_darkplaces_tex(tex_clean, gain=0.68, contrast=1.10)
    tex_hurt = C.build_hurt_tint_tex(tex_norm, seed=303, scorch_rgb=(235, 42, 28), strength=0.50)
    return parts, tex_norm, tex_hurt


def _ear_geodesic_seam_distance(v_ear: np.ndarray, tr_ear: np.ndarray, v_head: np.ndarray) -> np.ndarray:
    """Compute shortest-path mesh distance on an ear from exact head-shared seam vertices."""
    h_set = set(map(tuple, np.round(v_head, 2)))
    pos_r = np.round(v_ear, 4)
    uniq_p, inv = np.unique(pos_r, axis=0, return_inverse=True)
    n_u = len(uniq_p)

    nbrs: list[list[tuple[int, float]]] = [[] for _ in range(n_u)]
    for a, b, c in inv[tr_ear]:
        for u, w_i in ((a, b), (b, c), (c, a)):
            d = float(np.linalg.norm(uniq_p[u] - uniq_p[w_i]))
            nbrs[u].append((w_i, d))
            nbrs[w_i].append((u, d))

    dist = np.full(n_u, 1e9, dtype=np.float32)
    pq: list[tuple[float, int]] = []
    for ui, p in enumerate(uniq_p):
        if tuple(np.round(p, 2)) in h_set:
            dist[ui] = 0.0
            heapq.heappush(pq, (0.0, ui))
    while pq:
        d, u = heapq.heappop(pq)
        if d > dist[u]:
            continue
        for nb, elen in nbrs[u]:
            nd = d + elen
            if nd < dist[nb]:
                dist[nb] = nd
                heapq.heappush(pq, (nd, nb))
    return dist[inv]


def _scale_eric_ear(
    v_ear: np.ndarray,
    d_seam: np.ndarray,
    sgn: float,
    ear_scale: float = 3.0,
) -> np.ndarray:
    """Scale Eric's ear 3.0x in Y/Z with tight 4.2u root ramp (zero blurry cheek pad),
    thin ~1.25x X-thickness, ~16 deg backward cant, and ~7 deg backward pitch."""
    v = v_ear.copy()
    w = C.smoothstep01(d_seam / 4.2)

    # Blend pivot Y from 15.6 at cheek/concha (keeps front ear-cheek fold crisp) to 11.2 on free earlobe
    t_lobe = C.smoothstep01((-8.0 - v[:, 2]) / 4.5)
    piv_y = sgn * (15.6 * (1.0 - t_lobe) + 11.2 * t_lobe)
    piv_x = -2.6
    piv_z = -2.2

    dx = v[:, 0] - piv_x
    dy = v[:, 1] - piv_y
    dz = v[:, 2] - piv_z

    s_yz = 1.0 + (ear_scale - 1.0) * w
    s_x = 1.0 + (1.25 - 1.0) * w

    dx1 = dx * s_x
    dy1 = dy * s_yz
    dz1 = dz * s_yz

    tilt_r = np.radians(-7.0) * w
    ct, st_t = np.cos(tilt_r), np.sin(tilt_r)
    dx2 = dx1 * ct - dz1 * st_t
    dz2 = dx1 * st_t + dz1 * ct

    cant_r = np.radians(16.0) * w * sgn
    cc, sc = np.cos(cant_r), np.sin(cant_r)
    dx3 = dx2 * cc - dy1 * sc
    dy3 = dx2 * sc + dy1 * cc

    v[:, 0] = piv_x + dx3
    v[:, 1] = piv_y + dy3
    v[:, 2] = piv_z + dz2 + 2.5 * w
    return v


def _deform_eric_ear(
    v_base: np.ndarray,
    d_seam: np.ndarray,
    sgn: float,
    flap_deg: float,
    twist_deg: float,
    sweep_deg: float,
    flutter: float = 0.0,
) -> np.ndarray:
    """Flap, twist, and sweep Eric's 3x ear smoothly from exact head-seam distance (zero seam cracks)."""
    v = v_base.copy()
    lat = np.clip(d_seam / 24.0, 0.0, 1.0)
    w_flap = C.smoothstep01(lat / 0.24) * (0.45 + 0.55 * (lat ** 0.8))
    w_tw = C.smoothstep01(lat / 0.30) * (lat ** 1.05)

    piv_x = -2.6
    piv_y = sgn * 15.6
    piv_z = -2.0
    dx = v[:, 0] - piv_x
    dy = v[:, 1] - piv_y
    dz = v[:, 2] - piv_z

    fl_eff = flap_deg + flutter * (lat ** 1.5)

    tw_r = np.radians(twist_deg) * w_tw
    ct, st_t = np.cos(tw_r), np.sin(tw_r)
    dx1 = dx * ct - dz * st_t
    dz1 = dx * st_t + dz * ct

    sw_r = np.radians(sweep_deg) * w_flap * sgn
    cs, ss = np.cos(sw_r), np.sin(sw_r)
    dx2 = dx1 * cs - dy * ss
    dy2 = dx1 * ss + dy * cs

    fl_r = np.radians(fl_eff) * w_flap * sgn
    cf, sf = np.cos(fl_r), np.sin(fl_r)
    dy3 = dy2 * cf - dz1 * sf
    dz3 = dy2 * sf + dz1 * cf

    v[:, 0] = piv_x + dx2
    v[:, 1] = piv_y + dy3
    v[:, 2] = piv_z + dz3
    return v


def build_eric_head_md3(
    bakersfield_pk3: Path,
) -> tuple[dict, dict, Image.Image, Image.Image, Image.Image, Image.Image]:
    """Build 180-frame Eric's Head MD3 + Watermelon Four Loko can projectile MD3."""
    parts, tex_norm, tex_hurt = _split_and_clean_bigears(bakersfield_pk3)
    hv0, hst, htr = parts["head"]
    lv_raw, lst, ltr = parts["ear_left"]
    rv_raw, rst, rtr = parts["ear_right"]

    d_seam_l = _ear_geodesic_seam_distance(lv_raw, ltr, hv0)
    d_seam_r = _ear_geodesic_seam_distance(rv_raw, rtr, hv0)
    lv0 = _scale_eric_ear(lv_raw, d_seam_l, +1.0, ear_scale=3.0)
    rv0 = _scale_eric_ear(rv_raw, d_seam_r, -1.0, ear_scale=3.0)

    z_min_base = float(min(hv0[:, 2].min(), lv0[:, 2].min(), rv0[:, 2].min()))
    FLY_Z = 52.0
    IDLE_Z = -z_min_base

    h_frames, l_frames, r_frames = [], [], []

    for fi in range(C.TOTAL_FRAMES):
        cid, k, cnt, ph = C.clip_phase(fi)
        fl_l = 40.0 * math.sin(ph)
        fl_r = 40.0 * math.sin(ph)
        tw_l = 18.0 * math.cos(ph)
        tw_r = 18.0 * math.cos(ph)
        sw_l = -4.0 + 8.0 * math.cos(ph)
        sw_r = -4.0 + 8.0 * math.cos(ph)
        flutter = 0.0
        jaw_open = 0.4 + 0.4 * math.sin(ph)
        bob_z = 3.2 * math.cos(ph)
        pitch = 4.0 * math.sin(ph)
        roll = 0.0
        yaw = 0.0
        z_ofs = FLY_Z
        whole_R = None

        if cid == "fly_cruise":
            fl_l = fl_r = 40.0 * math.sin(ph)
            tw_l = tw_r = 18.0 * math.cos(ph)
        elif cid == "windy_soar":
            fl_l = fl_r = 14.0 + 7.0 * math.sin(ph)
            tw_l = tw_r = 8.0 * math.sin(ph)
            bob_z = 2.0 * math.sin(ph)
            jaw_open = 0.0
        elif cid == "hover_flutter":
            fl_l = fl_r = 46.0 * math.sin(ph * 2.0)
            tw_l = tw_r = 24.0 * math.cos(ph * 2.0)
            jaw_open = 1.4 + 0.8 * math.sin(ph * 2.0)
            bob_z = 4.2 * math.sin(ph * 2.0)
        elif cid == "swoop_dive":
            fl_l = fl_r = -10.0 + 6.0 * math.sin(ph * 2.0)
            sw_l = sw_r = 26.0
            pitch = -18.0
            jaw_open = 1.4 + 0.4 * math.sin(ph * 2.0)
        elif cid == "idle_ground":
            z_ofs = IDLE_Z
            fl_l = 8.0 + 5.0 * math.sin(ph)
            fl_r = 8.0 + 5.0 * math.cos(ph + 1.2)
            tw_l = 6.0 * math.sin(ph)
            tw_r = 6.0 * math.cos(ph)
            sw_l = sw_r = 0.0
            bob_z = 0.6 * math.sin(ph)
            jaw_open = 0.0
            pitch = -1.5
        elif cid in ("combat_fly", "combat_whip"):
            jaw_open = 1.6 + 0.5 * math.sin(ph * 3.0)
            fl_l = fl_r = 34.0 * math.sin(ph * 2.0)
            sw_l = sw_r = -16.0 * math.cos(ph * 2.0)
            pitch = -10.0 * math.sin(ph * 2.0)
        elif cid in ("fast_fly", "skypad_hyper"):
            mul = 1.35 if cid == "skypad_hyper" else 1.15
            fl_l = fl_r = 50.0 * math.sin(ph * 2.0)
            tw_l = tw_r = 26.0 * math.cos(ph * 2.0)
            sw_l = sw_r = 16.0
            flutter = 18.0 * mul * math.sin(ph * 4.0)
            jaw_open = 1.3 * mul
            bob_z = 3.8 * math.sin(ph * 2.0)
        elif cid == "hit_flail":
            fl_l = 52.0 * math.sin(ph * 2.0)
            fl_r = -52.0 * math.sin(ph * 2.0)
            tw_l = 32.0 * math.cos(ph * 2.0)
            tw_r = -32.0 * math.cos(ph * 2.0)
            roll = 24.0 * math.sin(ph * 2.0)
            yaw = 18.0 * math.cos(ph * 2.0)
            jaw_open = 1.8
            bob_z = 4.0 * math.sin(ph * 3.0)
        elif cid == "crazy_flip":
            flip_deg = (k / float(cnt)) * 360.0
            whole_R = C.rot_y(-flip_deg) @ C.rot_x(flip_deg * 0.5)
            fl_l = 48.0 * math.sin(ph * 2.0)
            fl_r = -48.0 * math.sin(ph * 2.0)
            jaw_open = 1.5
        elif cid == "crash_spin":
            spin_deg = (k / float(cnt)) * 360.0
            whole_R = C.rot_z(spin_deg) @ C.rot_x(spin_deg * 0.5) @ C.rot_y(-22.0)
            fl_l = 45.0 * math.sin(ph * 3.0)
            fl_r = -45.0 * math.sin(ph * 3.0)
            jaw_open = 1.8

        hv = hv0.copy()
        if jaw_open > 0.05:
            jw = (
                C.smoothstep01((hv[:, 0] - 5.5) / 10.0)
                * C.smoothstep01((-15.0 - hv[:, 2]) / 6.5)
                * (1.0 - C.smoothstep01((np.abs(hv[:, 1]) - 3.5) / 5.5))
            )
            hv[:, 2] -= jaw_open * jw
            hv[:, 0] -= jaw_open * 0.20 * jw

        lv = _deform_eric_ear(lv0, d_seam_l, +1.0, fl_l, tw_l, sw_l, flutter=flutter)
        rv = _deform_eric_ear(rv0, d_seam_r, -1.0, fl_r, tw_r, sw_r, flutter=flutter)

        R_head = C.euler_mat(roll_deg=roll, pitch_deg=pitch, yaw_deg=yaw)
        if whole_R is not None:
            R_head = whole_R @ R_head

        hv = hv @ R_head.T
        lv = lv @ R_head.T
        rv = rv @ R_head.T

        if cid == "idle_ground":
            z_floor = float(min(hv[:, 2].min(), lv[:, 2].min(), rv[:, 2].min()))
            shift_z = -z_floor + bob_z
        else:
            shift_z = z_ofs + bob_z
        hv[:, 2] += shift_z
        lv[:, 2] += shift_z
        rv[:, 2] += shift_z

        if cid == "idle_ground":
            zmin = float(min(hv[:, 2].min(), lv[:, 2].min(), rv[:, 2].min()))
            hv[:, 2] -= zmin
            lv[:, 2] -= zmin
            rv[:, 2] -= zmin

        h_frames.append(hv)
        l_frames.append(lv)
        r_frames.append(rv)

    eric_md3 = dict(
        name="fv_erichead",
        frame_names=C.clip_frame_names(),
        surfaces=[
            _finalize_welded_surface("head", "progs/fv_erichead", hst, htr, h_frames),
            _finalize_welded_surface("ear_left", "progs/fv_erichead", lst, ltr, l_frames),
            _finalize_welded_surface("ear_right", "progs/fv_erichead", rst, rtr, r_frames),
        ],
    )

    lbl_src = Image.open(HERE / "fourloko_label.png").convert("RGB")
    met_src = Image.open(HERE / "fourloko_metal.png").convert("RGB")
    loko_label = C.calibrate_darkplaces_tex(lbl_src, gain=0.68, contrast=1.10)
    loko_metal = C.calibrate_darkplaces_tex(met_src, gain=0.68, contrast=1.06)

    can_lbl = C.SurfMesh("can_label", "progs/fv_fourloko_label")
    can_met = C.SurfMesh("can_metal", "progs/fv_fourloko_metal")
    can_lbl.add_tube(
        [((-5.2, 0.0, 0.0), 3.1, 3.1), ((+5.0, 0.0, 0.0), 3.1, 3.1)],
        n_ring=16, uv_rect=(0.01, 0.02, 0.99, 0.98), cap_start=False, cap_end=False, axis="x",
    )
    can_met.add_tube(
        [((+5.0, 0.0, 0.0), 3.1, 3.1), ((+6.2, 0.0, 0.0), 2.5, 2.5), ((+6.6, 0.0, 0.0), 2.6, 2.6)],
        n_ring=16, uv_rect=(0.04, 0.04, 0.96, 0.96), cap_start=False, cap_end=True, axis="x",
    )
    can_met.add_tube(
        [((-6.4, 0.0, 0.0), 2.5, 2.5), ((-5.2, 0.0, 0.0), 3.1, 3.1)],
        n_ring=16, uv_rect=(0.04, 0.04, 0.96, 0.96), cap_start=True, cap_end=False, axis="x",
    )
    clv, cluv, cltr = can_lbl.to_arrays()
    cmv, cmuv, cmtr = can_met.to_arrays()
    loko_md3 = dict(
        name="fv_fourloko",
        frame_names=["loko_00"],
        surfaces=[
            C.finalize_md3_surface("can_label", "progs/fv_fourloko_label", cluv, cltr, [clv]),
            C.finalize_md3_surface("can_metal", "progs/fv_fourloko_metal", cmuv, cmtr, [cmv]),
        ],
    )
    return eric_md3, loko_md3, tex_norm, tex_hurt, loko_label, loko_metal


if __name__ == "__main__":
    pk3 = C.REPO_ROOT / "bakersfield.pk3"
    eric_md3, loko_md3, tex_norm, tex_hurt, loko_lbl, loko_met = build_eric_head_md3(pk3)
    for m in (eric_md3, loko_md3):
        nf = len(m["surfaces"][0]["frames"])
        print(f"MODEL {m['name']}: frames={nf} surfs={len(m['surfaces'])}")
        for s in m["surfaces"]:
            v0 = np.asarray(s["frames"][0][0], dtype=np.float32)
            print(f"  surf {s['name']:10s}: verts={len(s['st']):4d} tris={len(s['tris']):4d} min={np.round(v0.min(0),1)} max={np.round(v0.max(0),1)}")
    print("TEX:", tex_norm.size, tex_hurt.size, loko_lbl.size, loko_met.size)
