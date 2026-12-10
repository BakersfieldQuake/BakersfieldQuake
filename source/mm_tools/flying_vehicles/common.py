"""Shared geometry, Ranger rig, animation schedule, and texture calibration
for the 3 BakersfieldQuake Flying Vehicles:
  1. Janky Propeller Plane (`progs/fv_jankyplane.md3` + `progs/fv_janky_bolt.md3`)
  2. Eric's Head           (`progs/fv_erichead.md3`   + `progs/fv_fourloko.md3`)
  3. Will Riding Mega Man  (`progs/fv_willmegaman.md3` + `progs/fv_minibar.md3`)

Runs strictly on Python 3.12 + numpy + Pillow (no scipy/cv2) for 100% CI reproducibility.

Coordinate system (Quake / Zircon MD3 standard):
  +X = forward (nose)
  +Y = left / port (-Y = right / starboard)
  +Z = up (idle_ground grounded near Z = 0, flying centered around Z ~ 22..64)
"""
from __future__ import annotations

import math
import os
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageEnhance

HERE = Path(__file__).resolve().parent
MM_TOOLS_DIR = HERE.parent
REPO_ROOT = MM_TOOLS_DIR.parent.parent

if str(MM_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(MM_TOOLS_DIR))

import md3lib  # noqa: E402

# Hard Quake / Zircon MD3 caps per surface: 4096 verts / 8192 tris
HARD_MD3_VERTS = 4096
HARD_MD3_TRIS = 8192

# Exact 12-clip, 180-frame schedule matching John Bird (0..163) + crash_spin (164..179)
CLIPS: list[dict[str, Any]] = [
    {"id": "fly_cruise",    "label": "Cruise Flight",    "start": 0,   "count": 16, "fps": 14, "loop": True,  "jb_ref": "fly_breezy (0..15)"},
    {"id": "windy_soar",    "label": "Windy Soar",       "start": 16,  "count": 16, "fps": 12, "loop": True,  "jb_ref": "windy_soar (16..31)"},
    {"id": "hover_flutter", "label": "Hover / Climb",    "start": 32,  "count": 16, "fps": 18, "loop": True,  "jb_ref": "hover_flutter (32..47)"},
    {"id": "swoop_dive",    "label": "Swoop Dive",       "start": 48,  "count": 12, "fps": 16, "loop": True,  "jb_ref": "swoop_dive (48..59)"},
    {"id": "idle_ground",   "label": "Idle Ground",      "start": 60,  "count": 12, "fps": 8,  "loop": True,  "jb_ref": "perch_breeze (60..71)"},
    {"id": "combat_fly",    "label": "Combat Fire",      "start": 72,  "count": 16, "fps": 20, "loop": True,  "jb_ref": "combat_fly (72..87)"},
    {"id": "combat_whip",   "label": "Fire Burst / Recoil", "start": 88, "count": 12, "fps": 24, "loop": True, "jb_ref": "combat_whip (88..99)"},
    {"id": "fast_fly",      "label": "Fast Boost",       "start": 100, "count": 16, "fps": 24, "loop": True,  "jb_ref": "fast_fly (100..115)"},
    {"id": "hit_flail",     "label": "Hit / Pain Flail", "start": 116, "count": 16, "fps": 28, "loop": True,  "jb_ref": "hit_flail (116..131)"},
    {"id": "skypad_hyper",  "label": "SkyPad Hyper",     "start": 132, "count": 16, "fps": 32, "loop": True,  "jb_ref": "skypad_hyper (132..147)"},
    {"id": "crazy_flip",    "label": "Crazy Flip (R)",   "start": 148, "count": 16, "fps": 30, "loop": True,  "jb_ref": "crazy_flip (148..163)"},
    {"id": "crash_spin",    "label": "Crash Spin",       "start": 164, "count": 16, "fps": 24, "loop": True,  "jb_ref": "crash_spin (164..179)"},
]
TOTAL_FRAMES = 180


def rot_x(deg: float) -> np.ndarray:
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return np.array([[1.0, 0.0, 0.0], [0.0, c, -s], [0.0, s, c]], dtype=np.float32)


def rot_y(deg: float) -> np.ndarray:
    """Positive deg pitches +X nose UP toward +Z (matches Quake entity angles_x)."""
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return np.array([[c, 0.0, -s], [0.0, 1.0, 0.0], [s, 0.0, c]], dtype=np.float32)


def rot_z(deg: float) -> np.ndarray:
    """Positive deg yaws +X toward +Y (left)."""
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return np.array([[c, -s, 0.0], [s, c, 0.0], [0.0, 0.0, 1.0]], dtype=np.float32)


def euler_mat(roll_deg: float = 0.0, pitch_deg: float = 0.0, yaw_deg: float = 0.0) -> np.ndarray:
    return rot_z(yaw_deg) @ rot_y(pitch_deg) @ rot_x(roll_deg)


def smoothstep01(x: np.ndarray | float) -> np.ndarray:
    t = np.clip(x, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def compute_vertex_normals(verts: np.ndarray, tris: np.ndarray) -> np.ndarray:
    v = np.asarray(verts, dtype=np.float32)
    t = np.asarray(tris, dtype=np.int32)
    v0, v1, v2 = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
    fn = np.cross(v1 - v0, v2 - v0)
    vn = np.zeros_like(v)
    np.add.at(vn, t[:, 0], fn)
    np.add.at(vn, t[:, 1], fn)
    np.add.at(vn, t[:, 2], fn)
    ln = np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-8)
    return vn / ln


class SurfMesh:
    """Lightweight procedural triangle mesh accumulator for one MD3 surface."""

    def __init__(self, name: str, shader: str):
        self.name = name
        self.shader = shader
        self.verts: list[tuple[float, float, float]] = []
        self.uvs: list[tuple[float, float]] = []
        self.tris: list[tuple[int, int, int]] = []
        self.parts: dict[str, list[int]] = {}

    def add_vert(self, p, uv, tag: str = "body") -> int:
        idx = len(self.verts)
        self.verts.append((float(p[0]), float(p[1]), float(p[2])))
        self.uvs.append((float(uv[0]), float(uv[1])))
        self.parts.setdefault(tag, []).append(idx)
        return idx

    def add_tri(self, a: int, b: int, c: int) -> None:
        self.tris.append((int(a), int(b), int(c)))

    def add_quad(self, a: int, b: int, c: int, d: int) -> None:
        self.tris.append((int(a), int(b), int(c)))
        self.tris.append((int(a), int(c), int(d)))

    def add_box(
        self,
        center: tuple[float, float, float],
        half_ext: tuple[float, float, float],
        uv_rect: tuple[float, float, float, float] = (0.02, 0.02, 0.98, 0.98),
        R: np.ndarray | None = None,
        tag: str = "body",
        taper_x: tuple[float, float] = (1.0, 1.0),
    ) -> list[int]:
        """Add an oriented, optionally tapered box with clean per-face UVs."""
        cx, cy, cz = center
        hx, hy, hz = half_ext
        u0, v0, u1, v1 = uv_rect
        sx0, sx1 = taper_x

        def pt(lx, ly, lz):
            sc = sx1 if lx > 0 else sx0
            v = np.array([lx, ly * sc, lz * sc], dtype=np.float32)
            if R is not None:
                v = R @ v
            return (float(v[0] + cx), float(v[1] + cy), float(v[2] + cz))

        faces = [
            (pt(+hx, -hy, -hz), pt(+hx, +hy, -hz), pt(+hx, +hy, +hz), pt(+hx, -hy, +hz)),  # +X
            (pt(-hx, +hy, -hz), pt(-hx, -hy, -hz), pt(-hx, -hy, +hz), pt(-hx, +hy, +hz)),  # -X
            (pt(-hx, +hy, -hz), pt(+hx, +hy, -hz), pt(+hx, +hy, +hz), pt(-hx, +hy, +hz)),  # +Y
            (pt(+hx, -hy, -hz), pt(-hx, -hy, -hz), pt(-hx, -hy, +hz), pt(+hx, -hy, +hz)),  # -Y
            (pt(-hx, -hy, +hz), pt(+hx, -hy, +hz), pt(+hx, +hy, +hz), pt(-hx, +hy, +hz)),  # +Z
            (pt(-hx, +hy, -hz), pt(+hx, +hy, -hz), pt(+hx, -hy, -hz), pt(-hx, -hy, -hz)),  # -Z
        ]
        added = []
        for p0, p1, p2, p3 in faces:
            i0 = self.add_vert(p0, (u0, v1), tag)
            i1 = self.add_vert(p1, (u1, v1), tag)
            i2 = self.add_vert(p2, (u1, v0), tag)
            i3 = self.add_vert(p3, (u0, v0), tag)
            self.add_quad(i0, i1, i2, i3)
            added.extend([i0, i1, i2, i3])
        return added

    def add_tube(
        self,
        stations: list[tuple[tuple[float, float, float], float, float]],
        n_ring: int = 12,
        uv_rect: tuple[float, float, float, float] = (0.02, 0.02, 0.98, 0.98),
        cap_start: bool = True,
        cap_end: bool = True,
        tag: str = "body",
        axis: str = "z",
    ) -> list[int]:
        """Build a clean closed or open lofted elliptical tube through stations [(center, rx, ry), ...]."""
        u0, v0, u1, v1 = uv_rect
        rings = []
        ns = len(stations)
        added = []
        for si, (cen, ra, rb) in enumerate(stations):
            t_v = v0 + (v1 - v0) * (si / max(ns - 1, 1))
            ring = []
            for k in range(n_ring + 1):
                frac = k / float(n_ring)
                ang = 2.0 * math.pi * frac
                ca, sa = math.cos(ang), math.sin(ang)
                if axis == "z":
                    p = (cen[0] + ra * ca, cen[1] + rb * sa, cen[2])
                elif axis == "x":
                    p = (cen[0], cen[1] + ra * ca, cen[2] + rb * sa)
                else:
                    p = (cen[0] + ra * ca, cen[1], cen[2] + rb * sa)
                idx = self.add_vert(p, (u0 + (u1 - u0) * frac, t_v), tag)
                ring.append(idx)
                added.append(idx)
            rings.append(ring)

        for si in range(ns - 1):
            r0, r1 = rings[si], rings[si + 1]
            for k in range(n_ring):
                self.add_quad(r0[k], r0[k + 1], r1[k + 1], r1[k])

        if cap_start:
            c0 = stations[0][0]
            ci0 = self.add_vert(c0, (0.5 * (u0 + u1), v0), tag)
            added.append(ci0)
            r0 = rings[0]
            for k in range(n_ring):
                self.add_tri(ci0, r0[k + 1], r0[k])

        if cap_end:
            c1 = stations[-1][0]
            ci1 = self.add_vert(c1, (0.5 * (u0 + u1), v1), tag)
            added.append(ci1)
            r1 = rings[-1]
            for k in range(n_ring):
                self.add_tri(ci1, r1[k], r1[k + 1])

        return added

    def add_ellipsoid(
        self,
        center: tuple[float, float, float],
        radii: tuple[float, float, float],
        n_lon: int = 16,
        n_lat: int = 10,
        uv_rect: tuple[float, float, float, float] = (0.02, 0.02, 0.98, 0.98),
        tag: str = "body",
        R: np.ndarray | None = None,
    ) -> list[int]:
        u0, v0, u1, v1 = uv_rect
        cx, cy, cz = center
        rx, ry, rz = radii
        grid = []
        added = []
        for j in range(n_lat + 1):
            phi = math.pi * (j / float(n_lat))
            sp, cp = math.sin(phi), math.cos(phi)
            t_v = v0 + (v1 - v0) * (j / float(n_lat))
            row = []
            for i in range(n_lon + 1):
                theta = 2.0 * math.pi * (i / float(n_lon))
                # theta=0 -> +X front, theta=pi/2 -> +Y left, theta=pi -> -X back
                lx = rx * sp * math.cos(theta)
                ly = ry * sp * math.sin(theta)
                lz = rz * cp
                p = np.array([lx, ly, lz], dtype=np.float32)
                if R is not None:
                    p = R @ p
                idx = self.add_vert((p[0] + cx, p[1] + cy, p[2] + cz), (u0 + (u1 - u0) * (i / float(n_lon)), t_v), tag)
                row.append(idx)
                added.append(idx)
            grid.append(row)
        for j in range(n_lat):
            for i in range(n_lon):
                self.add_quad(grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1])
        return added

    def to_arrays(self) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
        v = np.array(self.verts, dtype=np.float32)
        uv = np.array(self.uvs, dtype=np.float32)
        t = np.array(self.tris, dtype=np.int32)
        return v, uv, t


def finalize_md3_surface(name: str, shader: str, uv: np.ndarray, tris: np.ndarray, frame_verts: list[np.ndarray]) -> dict[str, Any]:
    assert len(uv) <= HARD_MD3_VERTS, f"{name}: {len(uv)} verts exceeds {HARD_MD3_VERTS}"
    assert len(tris) <= HARD_MD3_TRIS, f"{name}: {len(tris)} tris exceeds {HARD_MD3_TRIS}"
    t_list = [tuple(map(int, row)) for row in tris]
    st_list = [(float(u), float(v)) for u, v in uv]
    frames = []
    for v_arr in frame_verts:
        n_arr = compute_vertex_normals(v_arr, tris)
        frames.append((
            [(float(p[0]), float(p[1]), float(p[2])) for p in v_arr],
            [(float(n[0]), float(n[1]), float(n[2])) for n in n_arr],
        ))
    return dict(name=name, shader=shader, tris=t_list, st=st_list, frames=frames)


def calibrate_darkplaces_tex(im: Image.Image, gain: float = 0.62, contrast: float = 1.08) -> Image.Image:
    """Match Zircon/DarkPlaces 2x overbright model lighting while keeping crisp saturation."""
    rgb = im.convert("RGB")
    if contrast != 1.0:
        rgb = ImageEnhance.Contrast(rgb).enhance(contrast)
    if gain != 1.0:
        rgb = ImageEnhance.Brightness(rgb).enhance(gain)
    return rgb


def build_hurt_tint_tex(im: Image.Image, seed: int = 42, scorch_rgb=(210, 48, 28), strength: float = 0.52) -> Image.Image:
    """Create a deterministic scorched / comic-flustered skin-1 texture for hurt & low-HP state."""
    arr = np.asarray(im.convert("RGB"), dtype=np.float32)
    h, w, _ = arr.shape
    rng = np.random.default_rng(seed)
    coarse = rng.uniform(0.0, 1.0, (24, 24)).astype(np.float32)
    noise = np.asarray(
        Image.fromarray((coarse * 255).astype(np.uint8)).resize((w, h), Image.Resampling.BILINEAR),
        dtype=np.float32,
    ) / 255.0
    yy, xx = np.meshgrid(np.linspace(0.0, 1.0, h), np.linspace(0.0, 1.0, w), indexing="ij")
    blotch = np.clip(0.35 + 0.65 * noise + 0.20 * np.sin(xx * 24.0 + yy * 18.0), 0.0, 1.0)
    sc = np.array(scorch_rgb, dtype=np.float32)[None, None, :]
    out = arr * (1.0 - strength * blotch[..., None]) + sc * (strength * blotch[..., None])
    return Image.fromarray(np.clip(np.rint(out), 0, 255).astype(np.uint8), "RGB")


def clip_frame_names() -> list[str]:
    names = []
    for c in CLIPS:
        for k in range(c["count"]):
            names.append(f"{c['id']}_{k:02d}")
    assert len(names) == TOTAL_FRAMES
    return names


def clip_phase(frame_idx: int) -> tuple[str, int, int, float]:
    """Return (clip_id, local_k, count, phase_rad) for a global frame 0..179."""
    for c in CLIPS:
        s, n = c["start"], c["count"]
        if s <= frame_idx < s + n:
            k = frame_idx - s
            return c["id"], k, n, 2.0 * math.pi * (k / float(n))
    raise IndexError(frame_idx)
