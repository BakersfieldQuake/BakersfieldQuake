"""Vehicle 3: Will Riding Mega Man (`fv_willmegaman.md3`) + Mini Mega Man Bar (`fv_minibar.md3`).

Rebuilt to match the 360-degree turnaround video (`media_1796883414690_afca6fa4.mp4`):
  - Sculpted bearded smiling Will with 360-deg cylindrical face/hair & shirt UVs
    from `will_atlas.png`, natural squatting silhouette straddling the bar,
    continuous bent legs (no boxy knee seams), sculpted brown shoes, and hands
    gripping the horizontal handlebar grips.
  - Clean brushed-chrome Mega Man spear (tucked cleanly under Will's seat so
    nothing protrudes through his back), machined Y-collar, cross-axle, handle
    clamps & risers, tapered welding-spark FX cone, and chunky off-road tires
    with deep-dish silver steel rims and 5-lug hubs.

Runs strictly on Python 3.12 + numpy + Pillow (CI-safe & 100% deterministic).
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
MM_TOOLS_DIR = HERE.parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))
if str(MM_TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(MM_TOOLS_DIR))

import common as C  # noqa: E402

WHEEL_Y = 23.5
WHEEL_Z = 14.8
WHEEL_R = 14.8
SPEAR_PITCH_DEG = 17.5


def build_bar_and_spark_textures(fly_dir: Path) -> tuple[Image.Image, Image.Image, Image.Image, Image.Image]:
    """Generate deterministic `fv_megaman.png`, `fv_will.png`, `fv_will_hurt.png`, `fv_will_fx.png`."""
    # 1. 512x512 Mega Man Bar / Tire / Deep-Dish 5-Lug Rim Atlas
    S = 512
    H = S // 2
    rng = np.random.default_rng(31337)
    yy, xx = np.meshgrid(np.linspace(0.0, 1.0, H), np.linspace(0.0, 1.0, H), indexing="ij")

    # Q1 (TL): Brushed stainless chrome with crisp studio reflection bands
    streak = rng.uniform(-1.0, 1.0, (H, 1)).astype(np.float32) * 3.5 + rng.uniform(-1.0, 1.0, (H, H)).astype(np.float32) * 2.5
    ang_c = xx * 2.0 * math.pi
    # Real cylindrical stainless steel has bright specular highlights + sharp dark horizon bands
    env = (
        152.0
        + 76.0 * np.cos(2.0 * ang_c - 0.8)
        + 46.0 * np.cos(ang_c + 0.5)
        - 45.0 * np.exp(-(((np.sin(ang_c) + 0.35) / 0.22) ** 2))
        + 38.0 * np.exp(-(((np.sin(ang_c) - 0.55) / 0.16) ** 2))
    )
    chrome_l = np.clip(env + streak, 46.0, 252.0)
    # Subtle machined seam near collar & nose junction
    seam = np.exp(-((yy - 0.06) / 0.014) ** 2) + np.exp(-((yy - 0.74) / 0.012) ** 2) + np.exp(-((yy - 0.94) / 0.014) ** 2)
    chrome_l = chrome_l * (1.0 - 0.45 * seam)
    q1 = np.stack([chrome_l * 1.02, chrome_l * 1.00, chrome_l * 0.97], axis=-1)

    # Q2 (TR): Deep-dish silver steel rim + 5-lug hub & dark center bore
    dx = (xx - 0.5) * 2.0
    dy = (yy - 0.5) * 2.0
    rr = np.sqrt(dx * dx + dy * dy) / 0.92
    phi = np.arctan2(dy, dx)
    rim_l = np.full((H, H), 192.0, dtype=np.float32)
    # Rolled outer lip (0.84..1.0)
    lip = (rr >= 0.84) & (rr <= 1.02)
    rim_l[lip] = 208.0 + 18.0 * np.cos(phi[lip] - 0.8)
    # Deep concave dish shadow gradient (0.36..0.84)
    dish = (rr >= 0.36) & (rr < 0.84)
    t_dish = (rr[dish] - 0.36) / 0.48
    rim_l[dish] = 152.0 + 44.0 * t_dish + 12.0 * np.cos(phi[dish] + 0.5) * (1.0 - 0.5 * t_dish)
    # Hub plateau (0.16..0.36)
    hub = (rr >= 0.16) & (rr < 0.36)
    rim_l[hub] = 186.0 + 10.0 * np.cos(phi[hub] - 0.6)
    # Dark center bore (rr < 0.16)
    bore = rr < 0.16
    rim_l[bore] = 34.0 + 16.0 * (rr[bore] / 0.16)
    rim_l[(rr >= 0.14) & (rr < 0.175)] = 115.0
    q2_arr = np.stack([rim_l * 0.99, rim_l * 1.00, rim_l * 1.02], axis=-1)
    q2_im = Image.fromarray(np.clip(q2_arr, 0, 255).astype(np.uint8))
    d2 = ImageDraw.Draw(q2_im)
    # Draw 5 machined lug nuts + tiny valve stem
    for k in range(5):
        a = k * (2.0 * math.pi / 5.0) - 0.25
        lx = int(H * 0.5 + 0.26 * 0.92 * (H * 0.5) * math.cos(a))
        ly = int(H * 0.5 + 0.26 * 0.92 * (H * 0.5) * math.sin(a))
        d2.ellipse((lx - 8, ly - 8, lx + 8, ly + 8), fill=(115, 118, 122), outline=(65, 68, 72))
        d2.ellipse((lx - 5, ly - 5, lx + 5, ly + 5), fill=(215, 218, 222))
    # Valve stem dot near 8 o'clock
    vx = int(H * 0.5 + 0.72 * 0.92 * (H * 0.5) * math.cos(2.45))
    vy = int(H * 0.5 + 0.72 * 0.92 * (H * 0.5) * math.sin(2.45))
    d2.ellipse((vx - 4, vy - 4, vx + 4, vy + 4), fill=(52, 54, 58))

    # Q3 (BL): Off-road tire tread with longitudinal ribs + shoulder lugs
    noise_t = rng.uniform(-2.5, 2.5, (H, H)).astype(np.float32)
    rib_pos = np.abs(xx - 0.5) * 2.0  # 0 at center tread -> 1 at bead
    # 5 main longitudinal channels in central tread (rib_pos < 0.55)
    grooves = np.zeros((H, H), dtype=np.float32)
    for g in (0.09, 0.21, 0.34, 0.47):
        grooves += np.exp(-((rib_pos - g) / 0.022) ** 2)
    # Subtle transverse shoulder blocks at 0.52..0.75
    sh_lug = ((rib_pos > 0.52) & (rib_pos < 0.76)) * (np.sin(yy * 2.0 * math.pi * 24.0) > 0.35)
    tire_l = 48.0 - 24.0 * np.clip(grooves, 0.0, 1.0) + 6.0 * sh_lug + noise_t
    # Sidewall molding rings at rib_pos ~ 0.80, 0.88
    ring_m = np.exp(-((rib_pos - 0.82) / 0.015) ** 2) + np.exp(-((rib_pos - 0.90) / 0.015) ** 2)
    tire_l = tire_l - 8.0 * ring_m
    q3 = np.stack([tire_l * 1.0, tire_l * 1.01, tire_l * 1.04], axis=-1)

    # Q4 (BR): Tire sidewall polar ring
    sw_l = 44.0 + 4.0 * np.sin(rr * 32.0) + noise_t
    sw_l[(rr > 0.62) & (rr < 0.66)] = 56.0
    sw_l[(rr > 0.86) & (rr < 0.90)] = 30.0
    q4 = np.stack([sw_l, sw_l * 1.01, sw_l * 1.04], axis=-1)

    bar_atlas = Image.new("RGB", (S, S))
    bar_atlas.paste(Image.fromarray(np.clip(q1, 0, 255).astype(np.uint8)), (0, 0))
    bar_atlas.paste(q2_im, (H, 0))
    bar_atlas.paste(Image.fromarray(np.clip(q3, 0, 255).astype(np.uint8)), (0, H))
    bar_atlas.paste(Image.fromarray(np.clip(q4, 0, 255).astype(np.uint8)), (H, H))
    bar_tex = C.calibrate_darkplaces_tex(bar_atlas, gain=0.68, contrast=1.06)

    # 2. Will atlas (`will_atlas.png` -> `fv_will.png` + `fv_will_hurt.png`)
    will_src = Image.open(fly_dir / "will_atlas.png").convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
    will_tex = C.calibrate_darkplaces_tex(will_src, gain=0.60, contrast=1.06)
    will_hurt = C.build_hurt_tint_tex(will_tex, seed=204, scorch_rgb=(215, 58, 36), strength=0.44)

    # 3. Spark FX texture (256x256 additive orange-gold welding sparks)
    fx_s = 256
    fyy, fxx = np.meshgrid(np.linspace(0, 1, fx_s), np.linspace(0, 1, fx_s), indexing="ij")
    sparks = np.zeros((fx_s, fx_s, 3), dtype=np.float32)
    core = np.exp(-(((fxx - 0.5) * 3.0) ** 2)) * (np.clip(1.0 - fyy, 0.0, 1.0) ** 0.8)
    streak = 0.45 + 0.55 * (np.sin(fxx * 54.0 + rng.uniform(0, 6.28, (1, fx_s))) ** 2)
    sparks[..., 0] = 255 * np.clip(core * 1.25 * streak, 0, 1)
    sparks[..., 1] = 195 * np.clip((core ** 1.15) * streak, 0, 1)
    sparks[..., 2] = 85 * np.clip(core ** 2.1, 0, 1)
    for _ in range(110):
        sx = int(rng.uniform(0.12, 0.88) * fx_s)
        sy = int(rng.uniform(0.04, 0.90) * fx_s)
        r_dot = int(rng.uniform(1, 3))
        sparks[max(0, sy - r_dot):min(fx_s, sy + r_dot), max(0, sx - r_dot):min(fx_s, sx + r_dot)] = [255, 232, 130]
    fx_tex = Image.fromarray(np.clip(sparks, 0, 255).astype(np.uint8))

    return bar_tex, will_tex, will_hurt, fx_tex


def _add_bent_tube(
    mesh: C.SurfMesh,
    spine: list[tuple[tuple[float, float, float], float, float]],
    n_ring: int = 12,
    uv_rect: tuple[float, float, float, float] = (0.26, 0.76, 0.49, 0.99),
    cap_start: bool = True,
    cap_end: bool = True,
    tag: str = "body",
) -> list[int]:
    """Loft a smooth elliptical tube along an arbitrary 3D polyline spine without kinks."""
    u0, v0, u1, v1 = uv_rect
    pts = [np.array(s[0], dtype=np.float32) for s in spine]
    ns = len(spine)
    rings = []
    added = []
    prev_n = None

    for si in range(ns):
        if si == 0:
            t = pts[1] - pts[0]
        elif si == ns - 1:
            t = pts[-1] - pts[-2]
        else:
            t = pts[si + 1] - pts[si - 1]
        t_len = float(np.linalg.norm(t))
        t = t / max(t_len, 1e-6)

        if prev_n is None:
            ref = np.array([0.0, 1.0, 0.0], dtype=np.float32)
            if abs(float(np.dot(t, ref))) > 0.9:
                ref = np.array([1.0, 0.0, 0.0], dtype=np.float32)
            n = np.cross(t, ref)
            n /= max(float(np.linalg.norm(n)), 1e-6)
        else:
            # Parallel transport to avoid twist
            n = prev_n - float(np.dot(prev_n, t)) * t
            nl = float(np.linalg.norm(n))
            if nl < 1e-5:
                n = np.cross(t, np.array([1.0, 0.0, 0.0], dtype=np.float32))
                nl = float(np.linalg.norm(n))
            n /= nl
        b = np.cross(t, n)
        prev_n = n

        cen, ra, rb = spine[si]
        t_v = v0 + (v1 - v0) * (si / max(ns - 1, 1))
        ring = []
        for k in range(n_ring + 1):
            frac = k / float(n_ring)
            ang = 2.0 * math.pi * frac
            p = pts[si] + ra * math.cos(ang) * n + rb * math.sin(ang) * b
            idx = mesh.add_vert((float(p[0]), float(p[1]), float(p[2])), (u0 + (u1 - u0) * frac, t_v), tag)
            ring.append(idx)
            added.append(idx)
        rings.append(ring)

    for si in range(ns - 1):
        r0, r1 = rings[si], rings[si + 1]
        for k in range(n_ring):
            mesh.add_quad(r0[k], r0[k + 1], r1[k + 1], r1[k])

    if cap_start:
        ci0 = mesh.add_vert(tuple(pts[0]), (0.5 * (u0 + u1), v0), tag)
        added.append(ci0)
        for k in range(n_ring):
            mesh.add_tri(ci0, rings[0][k + 1], rings[0][k])
    if cap_end:
        ci1 = mesh.add_vert(tuple(pts[-1]), (0.5 * (u0 + u1), v1), tag)
        added.append(ci1)
        for k in range(n_ring):
            mesh.add_tri(ci1, rings[-1][k], rings[-1][k + 1])
    return added


def _build_megaman_bar_mesh() -> tuple[C.SurfMesh, tuple[float, float, float]]:
    """Build brushed-chrome spear + central Y-collar + cross-axle + clamps/risers/grips."""
    bar = C.SurfMesh("mm_bar", "progs/fv_megaman")
    UV_CHROME = (0.02, 0.03, 0.46, 0.47)
    UV_COLLAR = (0.04, 0.01, 0.44, 0.12)

    # 1. Central Chrome Spear tilted down -16.5 deg through axle (0, 0, WHEEL_Z)
    R_spear = C.rot_y(-SPEAR_PITCH_DEG)
    piv = np.array([0.0, 0.0, WHEEL_Z], dtype=np.float32)

    def spear_pt(s: float) -> tuple[float, float, float]:
        p = piv + R_spear @ np.array([s, 0.0, 0.0], dtype=np.float32)
        return (float(p[0]), float(p[1]), float(p[2]))

    # Rear ends at s=-9.2 (under Will's hips, NEVER through his back); tip at s=+28.2
    spear_stations = [
        (-9.2, 0.15), (-8.7, 1.55), (-7.8, 2.00), (-3.0, 2.15),
        (+2.8, 2.15), (+19.4, 2.12), (+20.0, 2.28), (+20.6, 2.16),
        (+23.8, 1.65), (+26.4, 0.85), (+28.2, 0.06),
    ]
    n_sp = 20
    rings = []
    for si, (s_val, rad) in enumerate(spear_stations):
        tv = 0.04 + 0.42 * (si / float(len(spear_stations) - 1))
        ring = []
        for k in range(n_sp + 1):
            frac = k / float(n_sp)
            ang = 2.0 * math.pi * frac
            lp = np.array([s_val, rad * math.cos(ang), rad * math.sin(ang)], dtype=np.float32)
            wp = piv + R_spear @ lp
            ring.append(bar.add_vert((float(wp[0]), float(wp[1]), float(wp[2])), (0.02 + 0.44 * frac, tv), tag="spear"))
        rings.append(ring)
    for si in range(len(rings) - 1):
        for k in range(n_sp):
            bar.add_quad(rings[si][k], rings[si][k + 1], rings[si + 1][k + 1], rings[si + 1][k])
    # Cap spear ends
    c_back = bar.add_vert(spear_pt(-9.3), (0.24, 0.04), tag="spear")
    for k in range(n_sp):
        bar.add_tri(c_back, rings[0][k + 1], rings[0][k])
    tip_pos = spear_pt(28.3)
    c_front = bar.add_vert(tip_pos, (0.24, 0.46), tag="spear")
    for k in range(n_sp):
        bar.add_tri(c_front, rings[-1][k], rings[-1][k + 1])

    # 2. Central Y-collar sleeve around spear & axle intersection (0, 0, WHEEL_Z)
    col_stations = [(-2.9, 2.22), (-2.3, 2.95), (+2.3, 2.95), (+2.9, 2.22)]
    c_rings = []
    for si, (s_val, rad) in enumerate(col_stations):
        tv = 0.02 + 0.14 * (si / 3.0)
        ring = []
        for k in range(16 + 1):
            frac = k / 16.0
            ang = 2.0 * math.pi * frac
            lp = np.array([s_val, rad * math.cos(ang), rad * math.sin(ang)], dtype=np.float32)
            wp = piv + R_spear @ lp
            ring.append(bar.add_vert((float(wp[0]), float(wp[1]), float(wp[2])), (0.04 + 0.40 * frac, tv), tag="collar"))
        c_rings.append(ring)
    for si in range(3):
        for k in range(16):
            bar.add_quad(c_rings[si][k], c_rings[si][k + 1], c_rings[si + 1][k + 1], c_rings[si + 1][k])

    # Side socket bosses & full transverse cross-axle (y = -21.0 .. +21.0)
    bar.add_tube(
        [((0.0, -21.0, WHEEL_Z), 0.92, 0.92), ((0.0, +21.0, WHEEL_Z), 0.92, 0.92)],
        n_ring=14, uv_rect=UV_CHROME, cap_start=True, cap_end=True, tag="axle", axis="y"
    )
    for side in (-1.0, +1.0):
        # Socket collar out of central joint
        bar.add_tube(
            [
                ((0.0, side * 2.4, WHEEL_Z), 1.65, 1.65),
                ((0.0, side * 3.6, WHEEL_Z), 1.40, 1.40),
                ((0.0, side * 4.2, WHEEL_Z), 1.05, 1.05),
            ],
            n_ring=12, uv_rect=UV_COLLAR, tag="axle", axis="y"
        )
        # Hub bearing flange at wheel inner side (y = +-19.6..21.2)
        bar.add_tube(
            [
                ((0.0, side * 19.4, WHEEL_Z), 1.05, 1.05),
                ((0.0, side * 20.2, WHEEL_Z), 1.50, 1.50),
                ((0.0, side * 21.4, WHEEL_Z), 1.50, 1.50),
            ],
            n_ring=12, uv_rect=UV_COLLAR, tag="axle", axis="y"
        )
        # Handlebar clamp collar at y = side * 13.6
        gy = side * 13.6
        bar.add_tube(
            [
                ((0.0, gy - 1.0, WHEEL_Z), 1.38, 1.38),
                ((0.0, gy + 1.0, WHEEL_Z), 1.38, 1.38),
            ],
            n_ring=12, uv_rect=UV_COLLAR, tag="handle", axis="y"
        )
        # Slanted chrome riser bracket up to handle grip
        _add_bent_tube(
            bar,
            [
                ((0.0, gy, WHEEL_Z + 0.6), 0.72, 0.72),
                ((0.1, gy - side * 0.05, WHEEL_Z + 3.2), 0.58, 0.58),
                ((0.2, gy - side * 0.10, WHEEL_Z + 5.7), 0.68, 0.68),
            ],
            n_ring=10, uv_rect=UV_CHROME, tag="handle"
        )
        # Horizontal chrome handle grip (x = -2.6 .. +3.2) with machined end caps
        gx_y = gy - side * 0.10
        gz = WHEEL_Z + 5.8
        bar.add_tube(
            [
                ((-2.7, gx_y, gz), 0.96, 0.96),
                ((-2.3, gx_y, gz), 0.84, 0.84),
                ((+2.8, gx_y, gz), 0.84, 0.84),
                ((+3.2, gx_y, gz), 0.96, 0.96),
            ],
            n_ring=12, uv_rect=UV_CHROME, cap_start=True, cap_end=True, tag="handle", axis="x"
        )

    return bar, tip_pos


def _build_wheel_mesh(name: str, side: float) -> C.SurfMesh:
    """Build chunky off-road treaded tire + deep-dish silver steel rim + 5-lug hub."""
    whl = C.SurfMesh(name, "progs/fv_megaman")
    cy = side * WHEEL_Y
    cz = WHEEL_Z
    n_ring = 32

    # 1. Tire cross-section revolved around Y axis at (0, cy, cz)
    # Profile (local_y, radius, u_coord_in_tread_quad)
    # Q3 BL tread quad: u in [0.02..0.48], v in [0.52..0.98]
    tire_prof = [
        (-side * 2.75, 7.25, 0.03),
        (-side * 3.72, 10.2, 0.08),
        (-side * 3.85, 12.6, 0.13),
        (-side * 3.15, 14.25, 0.17),
        (-side * 2.15, 14.72, 0.21),
        (-side * 0.90, 14.80, 0.235),
        (+side * 0.00, 14.82, 0.25),
        (+side * 0.90, 14.80, 0.265),
        (+side * 2.15, 14.72, 0.29),
        (+side * 3.15, 14.25, 0.33),
        (+side * 3.85, 12.6, 0.37),
        (+side * 3.72, 10.2, 0.42),
        (+side * 2.75, 7.25, 0.47),
    ]
    t_rings = []
    for ly, rad, uu in tire_prof:
        ring = []
        for k in range(n_ring + 1):
            frac = k / float(n_ring)
            ang = 2.0 * math.pi * frac
            px = rad * math.cos(ang)
            pz = cz + rad * math.sin(ang)
            vv = 0.52 + 0.46 * frac
            ring.append(whl.add_vert((px, cy + ly, pz), (uu, vv), tag="tire"))
        t_rings.append(ring)
    for si in range(len(t_rings) - 1):
        for k in range(n_ring):
            if side > 0:
                whl.add_quad(t_rings[si][k], t_rings[si + 1][k], t_rings[si + 1][k + 1], t_rings[si][k + 1])
            else:
                whl.add_quad(t_rings[si][k], t_rings[si][k + 1], t_rings[si + 1][k + 1], t_rings[si + 1][k])

    # 2. Deep-dish steel rim (outer face + inner face) mapped polar to Q2 TR (0.75, 0.25)
    def rim_uv(px: float, pz: float) -> tuple[float, float]:
        dx = px / 7.6
        dz = (pz - cz) / 7.6
        return (0.75 + 0.23 * dx, 0.25 - 0.23 * dz)

    # Outer concave dish profile (ly, rad)
    outer_rim = [
        (+side * 2.85, 7.50),
        (+side * 2.95, 7.15),
        (+side * 1.15, 5.95),
        (+side * 0.35, 3.05),
        (+side * 0.90, 2.65),
        (+side * 0.90, 1.15),
        (+side * 0.15, 1.05),
        (+side * 0.15, 0.00),
    ]
    or_rings = []
    for ly, rad in outer_rim:
        ring = []
        for k in range(n_ring + 1):
            ang = 2.0 * math.pi * (k / float(n_ring))
            px = rad * math.cos(ang)
            pz = cz + rad * math.sin(ang)
            ring.append(whl.add_vert((px, cy + ly, pz), rim_uv(px, pz), tag="rim"))
        or_rings.append(ring)
    for si in range(len(or_rings) - 1):
        for k in range(n_ring):
            if side > 0:
                whl.add_quad(or_rings[si][k], or_rings[si + 1][k], or_rings[si + 1][k + 1], or_rings[si][k + 1])
            else:
                whl.add_quad(or_rings[si][k], or_rings[si][k + 1], or_rings[si + 1][k + 1], or_rings[si + 1][k])

    # Inner rim closure so backside of wheel looks solid
    inner_rim = [
        (-side * 2.85, 7.50),
        (-side * 2.55, 6.95),
        (-side * 1.25, 4.20),
        (-side * 1.45, 1.50),
        (-side * 2.25, 1.15),
        (-side * 2.25, 0.00),
    ]
    ir_rings = []
    for ly, rad in inner_rim:
        ring = []
        for k in range(n_ring + 1):
            ang = 2.0 * math.pi * (k / float(n_ring))
            px = rad * math.cos(ang)
            pz = cz + rad * math.sin(ang)
            ring.append(whl.add_vert((px, cy + ly, pz), rim_uv(px, pz), tag="rim"))
        ir_rings.append(ring)
    for si in range(len(ir_rings) - 1):
        for k in range(n_ring):
            if side > 0:
                whl.add_quad(ir_rings[si][k], ir_rings[si][k + 1], ir_rings[si + 1][k + 1], ir_rings[si + 1][k])
            else:
                whl.add_quad(ir_rings[si][k], ir_rings[si + 1][k], ir_rings[si + 1][k + 1], ir_rings[si][k + 1])

    # 3. 5 physical 3D lug nuts protruding on the outer hub plateau
    for lk in range(5):
        la = lk * (2.0 * math.pi / 5.0) - 0.25
        lx = 1.90 * math.cos(la)
        lz = cz + 1.90 * math.sin(la)
        whl.add_tube(
            [
                ((lx, cy + side * 0.85, lz), 0.34, 0.34),
                ((lx, cy + side * 1.38, lz), 0.28, 0.28),
            ],
            n_ring=6, uv_rect=(0.12, 0.12, 0.36, 0.36), cap_start=False, cap_end=True, tag="lug", axis="y"
        )
    return whl


def _build_will_mesh() -> C.SurfMesh:
    """Build articulated, smoothly textured Will rider straddling the Mega Man bar."""
    will = C.SurfMesh("will_body", "progs/fv_will")

    # Atlas UV regions matching our 1024x1024 will_atlas.png:
    #   Head 360 pano:  u in [0..1],    v in [0.000..0.375]
    #   Shirt 360 pano: u in [0..1],    v in [0.375..0.750]
    #   Plaid tile:     u in [0..0.25], v in [0.750..1.000]
    #   Pants tile:     u in [0.25..0.50], v in [0.750..1.000]
    #   Skin tile:      u in [0.50..0.75], v in [0.750..0.875]
    #   Hair tile:      u in [0.75..1.00], v in [0.750..0.875]
    #   Shoe upper:     u in [0.50..0.75], v in [0.875..1.000]
    #   Shoe sole:      u in [0.75..1.00], v in [0.875..1.000]
    UV_PLAID = (0.03, 0.77, 0.22, 0.97)
    UV_PANTS = (0.28, 0.77, 0.47, 0.97)
    UV_SKIN  = (0.53, 0.77, 0.72, 0.855)
    UV_SHOE  = (0.53, 0.895, 0.72, 0.985)
    UV_SOLE  = (0.78, 0.895, 0.97, 0.985)

    # 1. Sculpted Head (360-deg cylindrical UV pano, proud vertical face/jaw profile + ears)
    hx, hy, hz = 0.2, 0.0, 48.5
    rx, ry, rz = 5.3, 5.2, 6.0
    n_lon, n_lat = 28, 18
    hgrid = []
    for j in range(n_lat + 1):
        phi = math.pi * (j / float(n_lat))  # 0=crown, pi=chin
        sp, cp = math.sin(phi), math.cos(phi)
        v_h = 0.008 + 0.358 * (0.5 * (1.0 - cp))
        row = []
        for i in range(n_lon + 1):
            theta = -math.pi + 2.0 * math.pi * (i / float(n_lon))
            u_h = 0.003 + 0.994 * (i / float(n_lon))

            # Front-hemisphere vertical face profile so lips & bearded chin stay proud beneath forehead/nose
            front_w = max(0.0, math.cos(theta)) ** 1.1
            jaw_t = 0.0
            if 1.45 <= phi <= 2.42:
                jaw_t = 1.0
            elif 2.42 < phi < 2.75:
                u_j = (2.75 - phi) / 0.33
                jaw_t = u_j * u_j * (3.0 - 2.0 * u_j)
            sp_x = sp + (max(sp, 0.94) - sp) * front_w * jaw_t

            dr = 0.0
            dr += 0.22 * math.exp(-((theta / 0.65) ** 2)) * math.exp(-(((phi - 1.15) / 0.25) ** 2))  # brow
            dr += 0.62 * math.exp(-((theta / 0.25) ** 2)) * math.exp(-(((phi - 1.62) / 0.18) ** 2))  # nose
            dr += 0.22 * math.exp(-((theta / 0.38) ** 2)) * math.exp(-(((phi - 1.98) / 0.22) ** 2))  # lips
            dr += 0.26 * math.exp(-((theta / 0.48) ** 2)) * math.exp(-(((phi - 2.34) / 0.24) ** 2))  # bearded chin
            dr += 0.30 * math.exp(-(((abs(theta) - 0.65) / 0.48) ** 2)) * math.exp(-(((phi - 1.82) / 0.38) ** 2))  # cheeks
            # Fuller curly hair crown & squared temples
            if phi < 1.25 or abs(theta) > 1.85:
                dr += 0.38 * math.sin(min(phi, 1.35) * 1.15)
            dr += 0.42 * math.exp(-(((phi - 0.72) / 0.32) ** 2)) * math.exp(-(((abs(theta) - 0.85) / 0.65) ** 2))

            lx = (rx + dr) * sp_x * math.cos(theta)
            ly = (ry + dr * 0.75) * sp * math.sin(theta)
            lz = (rz + dr * 0.35) * cp
            row.append(will.add_vert((hx + lx, hy + ly, hz + lz), (u_h, v_h), tag="head"))
        hgrid.append(row)
    for j in range(n_lat):
        for i in range(n_lon):
            will.add_quad(hgrid[j][i], hgrid[j + 1][i], hgrid[j + 1][i + 1], hgrid[j][i + 1])

    # Left & Right Ears mapped directly to ear patch in head panorama
    for side in (+1.0, -1.0):
        u_ear = 0.74 if side > 0 else 0.26
        will.add_ellipsoid(
            (-0.4, side * 5.05, 48.2), (0.95, 0.52, 1.35),
            n_lon=10, n_lat=6,
            uv_rect=(u_ear - 0.03, 0.15, u_ear + 0.03, 0.24),
            R=C.rot_z(side * -14.0), tag="head"
        )

    # 2. Full seamless neck closing the throat gap completely while tapering cleanly inside V-neck chest
    will.add_tube(
        [
            ((-0.9, 0.0, 45.6), 3.7, 4.1),
            ((-1.7, 0.0, 42.8), 3.7, 4.3),
            ((-2.6, 0.0, 40.0), 3.2, 4.2),
        ],
        n_ring=14, uv_rect=UV_SKIN, cap_start=True, cap_end=True, tag="head", axis="z"
    )

    # 3. Torso (hunched natural back curve, 360-deg shirt panorama UVs with V-neck & back pleat!)
    torso_stations = [
        ((-8.8, 0.0, 19.6), 9.0, 12.2),  # shirt hem / hips covering bar rear
        ((-9.5, 0.0, 23.0), 9.8, 13.0),  # lower back / belly
        ((-8.8, 0.0, 28.5), 9.5, 13.3),  # mid back / chest
        ((-6.8, 0.0, 34.8), 7.8, 12.9),  # upper chest / shoulder blades
        ((-4.2, 0.0, 39.2), 5.6, 11.8),  # smooth broad shoulders
        ((-2.2, 0.0, 41.8), 4.5, 5.8),   # collar opening meeting neck cleanly
    ]
    n_t = 24
    ns_t = len(torso_stations)
    t_rings = []
    for si, (cen, ra, rb) in enumerate(torso_stations):
        frac_z = 1.0 - (si / float(ns_t - 1))
        tv = 0.384 + (0.742 - 0.384) * frac_z
        ring = []
        for k in range(n_t + 1):
            theta = -math.pi + 2.0 * math.pi * (k / float(n_t))
            tu = 0.003 + 0.994 * (k / float(n_t))
            px = cen[0] + ra * math.cos(theta)
            py = cen[1] + rb * math.sin(theta)
            ring.append(will.add_vert((px, py, cen[2]), (tu, tv), tag="torso"))
        t_rings.append(ring)
    for si in range(ns_t - 1):
        for k in range(n_t):
            will.add_quad(t_rings[si][k], t_rings[si][k + 1], t_rings[si + 1][k + 1], t_rings[si + 1][k])
    c_hem = will.add_vert((-8.8, 0.0, 19.8), (0.12, 0.87), tag="torso")
    for k in range(n_t):
        will.add_tri(c_hem, t_rings[0][k + 1], t_rings[0][k])
    c_top = will.add_vert((-2.2, 0.0, 41.6), (0.62, 0.81), tag="torso")
    for k in range(n_t):
        will.add_tri(c_top, t_rings[-1][k], t_rings[-1][k + 1])

    # Flush Horseshoe Shirt Collar hugging neck and sloping cleanly down onto V-neck chest (no floating wings!)
    n_col = 16
    col_r0, col_r1 = [], []
    for k in range(n_col + 1):
        # Wrap from front-left lapel (+34 deg) around back (+180) to front-right lapel (+326 deg)
        th = math.radians(34.0 + 292.0 * (k / float(n_col)))
        u_c = 0.04 + 0.17 * (k / float(n_col))
        # Slope collar down in front (+X) so it sits flush on upper chest
        ct = math.cos(th)
        p0 = (-2.2 + 4.7 * ct, 5.2 * math.sin(th), 41.4 - 0.9 * ct)
        p1 = (-2.4 + 4.2 * ct, 4.7 * math.sin(th), 43.2 - 1.4 * ct)
        col_r0.append(will.add_vert(p0, (u_c, 0.94), tag="torso"))
        col_r1.append(will.add_vert(p1, (u_c, 0.80), tag="torso"))
    for k in range(n_col):
        will.add_quad(col_r0[k], col_r0[k + 1], col_r1[k + 1], col_r1[k])

    # 4. Short Sleeves + Forearms + Gripping Hands (smooth shoulder slope, zero pointy pads!)
    for side, tag_a, tag_h in ((+1.0, "arm_l", "hand_l"), (-1.0, "arm_r", "hand_r")):
        # Short sleeve embedded deeply inside sloping shoulder (no step above shoulder!)
        _add_bent_tube(
            will,
            [
                ((-4.5, side * 7.8, 36.8), 3.6, 3.5),
                ((-3.5, side * 12.0, 35.2), 3.9, 3.8),
                ((-2.7, side * 14.3, 32.0), 3.9, 3.7),
                ((-2.2, side * 14.9, 29.4), 3.8, 3.6),
            ],
            n_ring=12, uv_rect=UV_PLAID, cap_start=False, cap_end=True, tag=tag_a
        )
        # Forearm emerging inside sleeve cuff down to wrist above handle grip
        _add_bent_tube(
            will,
            [
                ((-2.4, side * 14.4, 31.4), 2.9, 2.8),
                ((-1.2, side * 14.1, 26.2), 2.6, 2.5),
                ((+0.1, side * 13.6, 22.0), 2.0, 1.9),
            ],
            n_ring=10, uv_rect=UV_SKIN, cap_start=True, cap_end=True, tag=tag_h
        )
        # Hand / Fist wrapping around horizontal chrome grip at (x=0.3, y=side*13.5, z=20.6)
        gy = side * 13.5
        gz = WHEEL_Z + 5.8
        will.add_ellipsoid(
            (+0.3, gy, gz + 0.3), (1.85, 1.65, 1.55),
            n_lon=10, n_lat=6, uv_rect=UV_SKIN, tag=tag_h
        )
        # Curled fingers wrapping around outside/underneath of grip
        will.add_ellipsoid(
            (+0.3, gy + side * 0.5, gz - 0.5), (1.7, 1.15, 0.95),
            n_lon=8, n_lat=5, uv_rect=UV_SKIN, tag=tag_h
        )

    # 5. Continuous Squatting Legs (Olive Cargo Pants) + Sculpted Brown Shoes
    for side, tag_l, tag_b in ((+1.0, "leg_l", "boot_l"), (-1.0, "leg_r", "boot_r")):
        # Single continuous bent-tube leg from hip inside shirt -> knee -> shin behind axle -> ankle cuff
        _add_bent_tube(
            will,
            [
                ((-8.2, side * 6.4, 19.6), 4.8, 4.6),
                ((-2.2, side * 8.4, 21.0), 4.6, 4.4),
                ((+3.8, side * 8.9, 21.3), 4.1, 4.0),  # rounded knee
                ((+2.2, side * 8.3, 18.2), 3.7, 3.6),  # upper calf bend
                ((-1.2, side * 7.5, 14.2), 3.4, 3.4),  # shin tucked behind axle
                ((-2.9, side * 6.9, 10.2), 3.1, 3.1),
                ((-3.4, side * 6.7, 7.6), 2.8, 2.8),   # pant cuff
            ],
            n_ring=14, uv_rect=UV_PANTS, cap_start=True, cap_end=True, tag=tag_l
        )

        # Sculpted Brown Leather Shoe (angled outward ~14 deg, hanging cleanly off ground at z ~ 4.4..7.6)
        R_shoe = C.rot_z(side * 14.0) @ C.rot_y(8.0)
        sc = np.array([-2.2, side * 6.9, 5.7], dtype=np.float32)

        def shoe_pt(lx: float, ly: float, lz: float) -> tuple[float, float, float]:
            p = sc + R_shoe @ np.array([lx, ly, lz], dtype=np.float32)
            return (float(p[0]), float(p[1]), float(p[2]))

        # Main leather upper (rounded heel -> instep -> rounded toe box)
        _add_bent_tube(
            will,
            [
                (shoe_pt(-2.8, 0.0, 0.2), 1.35, 1.85),
                (shoe_pt(-1.0, 0.0, 0.6), 1.55, 2.05),
                (shoe_pt(+1.3, 0.0, 0.0), 1.15, 1.95),
                (shoe_pt(+3.0, 0.0, -0.35), 0.72, 1.45),
            ],
            n_ring=12, uv_rect=UV_SHOE, cap_start=True, cap_end=True, tag=tag_b
        )
        # Dark rubber sole underneath shoe
        _add_bent_tube(
            will,
            [
                (shoe_pt(-2.7, 0.0, -1.15), 0.42, 1.75),
                (shoe_pt(+0.0, 0.0, -1.20), 0.42, 1.90),
                (shoe_pt(+2.8, 0.0, -1.15), 0.36, 1.50),
            ],
            n_ring=10, uv_rect=UV_SOLE, cap_start=True, cap_end=True, tag=tag_b
        )

    return will


def _build_spark_fx_mesh(tip_pos: tuple[float, float, float]) -> C.SurfMesh:
    """Build tight welding-spark spray radiating from the spear tip."""
    tx, ty, tz = tip_pos
    spark = C.SurfMesh("spark_fx", "progs/fv_will_fx")
    R_sp = C.rot_y(-SPEAR_PITCH_DEG)
    piv = np.array([tx, ty, tz], dtype=np.float32)

    def pt(s: float) -> tuple[float, float, float]:
        p = piv + R_sp @ np.array([s, 0.0, 0.0], dtype=np.float32)
        return (float(p[0]), float(p[1]), float(p[2]))

    spark.add_tube(
        [(pt(-0.4), 0.45, 0.45), (pt(+3.2), 2.1, 2.1), (pt(+6.8), 0.25, 0.25)],
        n_ring=10, uv_rect=(0.05, 0.05, 0.95, 0.95), cap_start=False, cap_end=False, tag="cone", axis="x"
    )
    spark.add_tube(
        [(pt(+0.2), 1.5, 1.5), (pt(+4.8), 3.4, 3.4)],
        n_ring=10, uv_rect=(0.05, 0.05, 0.95, 0.95), cap_start=False, cap_end=False, tag="halo", axis="x"
    )
    return spark


def build_will_megaman_md3(fly_dir: Path):
    """Build 180-frame `fv_willmegaman.md3` + 1-frame `fv_minibar.md3` + calibrated textures.

    Returns:
        (will_md3, minibar_md3, bar_tex, will_tex, will_hurt, fx_tex)
    """
    bar_tex, will_tex, will_hurt, fx_tex = build_bar_and_spark_textures(fly_dir)

    bar_mesh, tip_pos = _build_megaman_bar_mesh()
    wL_mesh = _build_wheel_mesh("mm_wheel_l", +1.0)
    wR_mesh = _build_wheel_mesh("mm_wheel_r", -1.0)
    will_mesh = _build_will_mesh()
    spark_mesh = _build_spark_fx_mesh(tip_pos)

    bd_v0, bd_uv, bd_tr = bar_mesh.to_arrays()
    wL_v0, wL_uv, wL_tr = wL_mesh.to_arrays()
    wR_v0, wR_uv, wR_tr = wR_mesh.to_arrays()
    wv0, wuv, wtr = will_mesh.to_arrays()
    sv0, suv, stris = spark_mesh.to_arrays()

    wL_ctr = np.array([0.0, +WHEEL_Y, WHEEL_Z], dtype=np.float32)
    wR_ctr = np.array([0.0, -WHEEL_Y, WHEEL_Z], dtype=np.float32)
    seat_piv = np.array([-6.0, 0.0, 21.0], dtype=np.float32)
    veh_ctr = np.array([0.0, 0.0, 20.0], dtype=np.float32)
    tip_pt = np.array(tip_pos, dtype=np.float32)

    idx_head = np.array(will_mesh.parts["head"], dtype=np.int32)
    idx_leg_l = np.array(will_mesh.parts["leg_l"] + will_mesh.parts["boot_l"], dtype=np.int32)
    idx_leg_r = np.array(will_mesh.parts["leg_r"] + will_mesh.parts["boot_r"], dtype=np.int32)
    idx_upper = np.array(
        will_mesh.parts["head"]
        + will_mesh.parts["torso"]
        + will_mesh.parts["arm_l"]
        + will_mesh.parts["arm_r"]
        + will_mesh.parts["hand_l"]
        + will_mesh.parts["hand_r"],
        dtype=np.int32,
    )
    # Soft-weight lower shirt hem near seat_piv so leaning never opens a gap at the waist
    upper_z = wv0[idx_upper, 2]
    upper_w = np.clip((upper_z - 20.0) / 8.0, 0.25, 1.0).astype(np.float32)[:, None]

    bd_frames, wL_frames, wR_frames, will_frames, spk_frames = [], [], [], [], []

    for fi in range(C.TOTAL_FRAMES):
        cid, k, cnt, ph = C.clip_phase(fi)
        wheel_spin = (k / float(cnt)) * 360.0
        wheel_wobble = 5.0 * math.sin(ph)
        bar_pitch = 3.0 * math.sin(ph)
        will_lean = 3.0 + 3.0 * math.sin(ph)
        will_bob = 1.4 * math.sin(ph * 2.0)
        leg_kick = 6.0 * math.sin(ph * 2.0)
        spark_sc = 0.65 + 0.35 * math.sin(ph * 4.0)
        z_lift = 10.0
        whole_R = None

        if cid == "fly_cruise":
            wheel_spin = (k / float(cnt)) * 720.0
        elif cid == "windy_soar":
            wheel_spin = (k / float(cnt)) * 360.0
            will_lean = -3.0 + 2.5 * math.sin(ph)
            spark_sc = 0.45
        elif cid == "hover_flutter":
            wheel_wobble = 11.0 * math.sin(ph * 2.0)
            will_bob = 2.6 * math.sin(ph * 2.0)
            leg_kick = 16.0 * math.sin(ph * 2.0)
            bar_pitch = 8.0 + 3.5 * math.sin(ph)
            spark_sc = 0.95
        elif cid == "swoop_dive":
            bar_pitch = -14.0
            will_lean = 12.0
            wheel_spin = (k / float(cnt)) * 1080.0
            spark_sc = 1.45
        elif cid == "idle_ground":
            z_lift = 0.0
            wheel_spin = 0.0
            wheel_wobble = 0.0
            bar_pitch = 0.0
            will_lean = 1.2 * math.sin(ph)
            will_bob = 0.5 * math.sin(ph)
            leg_kick = 1.5 * math.sin(ph)
            spark_sc = 0.30 + 0.15 * math.sin(ph * 3.0)
        elif cid in ("combat_fly", "combat_whip"):
            bar_pitch = -5.5 * math.sin(ph * 3.0)
            will_lean = -6.0 * abs(math.sin(ph * 2.0))
            spark_sc = 1.65
            will_bob = 1.8 * math.cos(ph * 3.0)
        elif cid in ("fast_fly", "skypad_hyper"):
            mul = 1.4 if cid == "skypad_hyper" else 1.15
            wheel_spin = (k / float(cnt)) * 1440.0
            wheel_wobble = 10.0 * mul * math.sin(ph * 2.0)
            will_lean = 12.0
            spark_sc = 1.75 * mul
        elif cid == "hit_flail":
            wheel_wobble = 22.0 * math.sin(ph * 2.0)
            bar_pitch = 16.0 * math.sin(ph * 2.0)
            will_lean = -14.0 * math.cos(ph * 2.0)
            will_bob = 3.5 * math.sin(ph * 3.0)
            leg_kick = 26.0 * math.sin(ph * 2.0)
            spark_sc = 0.3 + 1.3 * (k % 2 == 0)
        elif cid == "crazy_flip":
            flip_deg = (k / float(cnt)) * 360.0
            whole_R = C.rot_y(-flip_deg) @ C.rot_x(flip_deg * 0.25)
            wheel_spin = (k / float(cnt)) * 1080.0
            spark_sc = 1.4
        elif cid == "crash_spin":
            spin_deg = (k / float(cnt)) * 360.0
            whole_R = C.rot_x(spin_deg) @ C.rot_z(spin_deg * 0.5) @ C.rot_y(-24.0)
            wheel_wobble = 24.0 * math.sin(ph * 3.0)
            will_lean = -16.0 + 10.0 * math.sin(ph * 2.0)
            leg_kick = 28.0 * math.cos(ph * 3.0)
            spark_sc = 1.8

        bv = bd_v0.copy()
        lv = wL_v0.copy()
        rv = wR_v0.copy()
        wv = wv0.copy()
        sv = sv0.copy()

        # Spin & wobble wheels around their exact axle centers
        R_wl = C.rot_z(wheel_wobble) @ C.rot_y(-wheel_spin)
        R_wr = C.rot_z(-wheel_wobble) @ C.rot_y(-wheel_spin)
        lv = (lv - wL_ctr) @ R_wl.T + wL_ctr
        rv = (rv - wR_ctr) @ R_wr.T + wR_ctr

        # Will upper-body lean & bounce + leg kick
        R_lean = C.rot_y(-will_lean)
        leaned = (wv[idx_upper] - seat_piv) @ R_lean.T + seat_piv
        wv[idx_upper] = wv[idx_upper] * (1.0 - upper_w) + leaned * upper_w
        wv[idx_head, 1] += 0.8 * math.sin(ph)
        wv[:, 2] += will_bob

        hip_piv = np.array([-6.0, 0.0, 20.0], dtype=np.float32)
        wv[idx_leg_l] = (wv[idx_leg_l] - hip_piv) @ C.rot_y(-leg_kick).T + hip_piv
        wv[idx_leg_r] = (wv[idx_leg_r] - hip_piv) @ C.rot_y(+leg_kick).T + hip_piv

        sv = tip_pt + (sv - tip_pt) * spark_sc

        R_veh = C.rot_y(bar_pitch)
        if whole_R is not None:
            R_veh = whole_R @ R_veh
        for arr in (bv, lv, rv, wv, sv):
            arr[:] = (arr - veh_ctr) @ R_veh.T + veh_ctr
            arr[:, 2] += z_lift

        if cid == "idle_ground":
            zmin = float(min(lv[:, 2].min(), rv[:, 2].min()))
            for arr in (bv, lv, rv, wv, sv):
                arr[:, 2] -= zmin

        bd_frames.append(bv)
        wL_frames.append(lv)
        wR_frames.append(rv)
        will_frames.append(wv)
        spk_frames.append(sv)

    will_md3 = dict(
        name="fv_willmegaman",
        frame_names=C.clip_frame_names(),
        surfaces=[
            C.finalize_md3_surface("mm_bar", "progs/fv_megaman", bd_uv, bd_tr, bd_frames),
            C.finalize_md3_surface("mm_wheel_l", "progs/fv_megaman", wL_uv, wL_tr, wL_frames),
            C.finalize_md3_surface("mm_wheel_r", "progs/fv_megaman", wR_uv, wR_tr, wR_frames),
            C.finalize_md3_surface("will_body", "progs/fv_will", wuv, wtr, will_frames),
            C.finalize_md3_surface("spark_fx", "progs/fv_will_fx", suv, stris, spk_frames),
        ],
    )

    # Projectile: Mini Mega Man Bar (0.42x centered at origin)
    MINI_SC = 0.42
    mb_v = bd_v0 * MINI_SC
    mb_c = mb_v.mean(axis=0)
    mb_v = mb_v - mb_c

    mw_v = np.concatenate([wL_v0, wR_v0], axis=0) * MINI_SC - mb_c
    mw_uv = np.concatenate([wL_uv, wR_uv], axis=0)
    mw_tr = np.concatenate([wL_tr, wR_tr + len(wL_v0)], axis=0)

    ms_v = sv0 * MINI_SC - mb_c

    minibar_md3 = dict(
        name="fv_minibar",
        frame_names=["bar_00"],
        surfaces=[
            C.finalize_md3_surface("minibar", "progs/fv_megaman", bd_uv, bd_tr, [mb_v]),
            C.finalize_md3_surface("miniwheels", "progs/fv_megaman", mw_uv, mw_tr, [mw_v]),
            C.finalize_md3_surface("minispark", "progs/fv_will_fx", suv, stris, [ms_v]),
        ],
    )

    return will_md3, minibar_md3, bar_tex, will_tex, will_hurt, fx_tex


if __name__ == "__main__":
    w_md3, m_md3, b_tex, w_tex, wh_tex, fx_tex = build_will_megaman_md3(HERE)
    for label, mod in (("fv_willmegaman", w_md3), ("fv_minibar", m_md3)):
        print(f"MODEL {label}: frames={len(mod['frame_names'])} surfs={len(mod['surfaces'])}")
        for s in mod["surfaces"]:
            print(f"  {s['name']}: verts={len(s['st'])} tris={len(s['tris'])}")
    print("TEX sizes:", b_tex.size, w_tex.size, wh_tex.size, fx_tex.size)
