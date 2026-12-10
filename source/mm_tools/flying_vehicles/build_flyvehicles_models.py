"""Build all 3 Flying Vehicle MD3s + 3 Projectile MD3s + calibrated textures + .skin + .shader:
  1. progs/fv_jankyplane.md3  (180 frames, 3 surfaces: plane_wood, plane_fx, ranger_pilot)
     + progs/fv_janky_bolt.md3
  2. progs/fv_erichead.md3    (180 frames, 3 surfaces: head, ear_left, ear_right)
     + progs/fv_fourloko.md3
  3. progs/fv_willmegaman.md3 (180 frames, 5 surfaces: mm_bar, mm_wheel_l, mm_wheel_r, will_body, spark_fx)
     + progs/fv_minibar.md3

Runs strictly on Python 3.12 + numpy + Pillow (CI-safe).
"""
from __future__ import annotations

import math
import os
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
MM_TOOLS_DIR = HERE.parent
REPO_ROOT = MM_TOOLS_DIR.parent.parent

for _p in (str(HERE), str(MM_TOOLS_DIR)):
    if _p not in sys.path:
        sys.path.insert(0, _p)

import common as C  # noqa: E402
import eric_head_model  # noqa: E402
import gokart_driver as GD  # noqa: E402
import md3lib  # noqa: E402
import will_megaman_model  # noqa: E402


# ==============================================================================
# TEXTURE BUILDERS
# ==============================================================================

def build_janky_wood_texture() -> tuple[Image.Image, Image.Image]:
    """512x512 deterministic atlas for the Janky Propeller Plane (wood/canvas/metal/fx)."""
    S = 512
    H = S // 2
    im = Image.new("RGB", (S, S), (90, 62, 38))
    rng = np.random.default_rng(1337)

    # Q1 (TL 0..256, 0..256): Weathered plywood planks + grain + nail heads + crooked hazard stripes
    yy, xx = np.meshgrid(np.linspace(0, 1, H), np.linspace(0, 1, H), indexing="ij")
    grain = np.sin(yy * 78.0 + 3.5 * np.sin(xx * 9.0)) * 0.5 + 0.5
    noise = rng.uniform(-1.0, 1.0, (H, H)).astype(np.float32) * 0.08
    plank_seam = ((np.abs((yy * 6.0) % 1.0 - 0.5) > 0.47)).astype(np.float32)
    wood = np.zeros((H, H, 3), dtype=np.float32)
    wood[..., 0] = 162 + 38 * grain + 26 * noise - 55 * plank_seam
    wood[..., 1] = 112 + 28 * grain + 20 * noise - 42 * plank_seam
    wood[..., 2] = 66 + 18 * grain + 14 * noise - 28 * plank_seam
    # Red-yellow crooked fuselage stripe along bottom of Q1
    stripe = (yy > 0.72) & (yy < 0.90)
    diag = (((xx * 6.0 + yy * 2.0) % 1.0) > 0.5)
    wood[stripe & diag] = [205, 48, 32]
    wood[stripe & (~diag)] = [225, 182, 42]
    q1 = Image.fromarray(np.clip(wood, 0, 255).astype(np.uint8))
    d1 = ImageDraw.Draw(q1)
    for px in range(18, H, 38):
        for py in range(14, H - 60, 42):
            d1.ellipse((px - 2, py - 2, px + 2, py + 2), fill=(48, 44, 42))

    # Q2 (TR 256..512, 0..256): Patched wing canvas + duct tape strips + hand-painted red star/text
    canv = np.zeros((H, H, 3), dtype=np.float32)
    weave = 0.5 * np.sin(xx * 140.0) + 0.5 * np.sin(yy * 140.0)
    canv[..., 0] = 198 + 14 * weave + 18 * noise
    canv[..., 1] = 182 + 13 * weave + 16 * noise
    canv[..., 2] = 144 + 10 * weave + 14 * noise
    # Sewn darker patch + silver duct tape
    patch = (xx > 0.14) & (xx < 0.44) & (yy > 0.18) & (yy < 0.50)
    canv[patch] = [142, 168, 128]
    tape = (xx > 0.58) & (xx < 0.76) & (yy > 0.08) & (yy < 0.92)
    canv[tape] = 165 + 14 * np.sin(yy[tape] * 80.0)[..., None]
    q2 = Image.fromarray(np.clip(canv, 0, 255).astype(np.uint8))
    d2 = ImageDraw.Draw(q2)
    d2.ellipse((24, 150, 94, 220), fill=(195, 42, 34), outline=(235, 220, 175), width=4)
    d2.line((150, 20, 150, 236), fill=(110, 114, 118), width=2)
    d2.line((192, 20, 192, 236), fill=(110, 114, 118), width=2)

    # Q3 (BL 0..256, 256..512): Top = Rusty Metal/Duct Tape, Bottom = Dark Tire Rubber & Grey Hub
    met = np.zeros((H, H, 3), dtype=np.float32)
    met[..., 0] = 118 + 32 * noise + 18 * np.sin(xx * 32.0)
    met[..., 1] = 114 + 28 * noise + 15 * np.sin(xx * 32.0)
    met[..., 2] = 112 + 24 * noise + 12 * np.sin(xx * 32.0)
    rust = (noise > 0.025) & (yy < 0.5)
    met[rust] = [145, 76, 38]
    tire = yy >= 0.52
    tread = ((np.sin(xx * 110.0) > 0.2) & (yy < 0.78))
    met[tire] = [34, 34, 36]
    met[tire & tread] = [52, 52, 55]
    rim = yy >= 0.80
    met[rim] = [168, 172, 176]
    q3 = Image.fromarray(np.clip(met, 0, 255).astype(np.uint8))

    # Q4 (BR 256..512, 256..512): Exhaust flame / spark glow + prop blur disc
    fx = np.zeros((H, H, 3), dtype=np.float32)
    # Left half: flame plume along yy
    fl_mask = xx < 0.5
    u_fl = xx / 0.5
    core = np.exp(-(((u_fl - 0.5) * 3.0) ** 2)) * np.clip(1.0 - yy, 0.0, 1.0) ** 0.7
    fx[..., 0] = np.where(fl_mask, 255 * core, 0)
    fx[..., 1] = np.where(fl_mask, 165 * (core ** 1.2), 0)
    fx[..., 2] = np.where(fl_mask, 48 * (core ** 2.0), 0)
    # Right half: radial prop-blur streaks
    dx = (xx - 0.75) * 4.0
    dy = (yy - 0.50) * 2.0
    rr = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    ring = np.exp(-(((rr - 0.68) / 0.22) ** 2)) * (0.45 + 0.55 * np.sin(ang * 2.0) ** 2)
    fx[..., 0] += np.where(~fl_mask, 210 * ring, 0)
    fx[..., 1] += np.where(~fl_mask, 185 * ring, 0)
    fx[..., 2] += np.where(~fl_mask, 140 * ring, 0)
    q4 = Image.fromarray(np.clip(fx, 0, 255).astype(np.uint8))

    im.paste(q1, (0, 0))
    im.paste(q2, (H, 0))
    im.paste(q3, (0, H))
    im.paste(q4, (H, H))
    norm = C.calibrate_darkplaces_tex(im, gain=0.62, contrast=1.08)
    hurt = C.build_hurt_tint_tex(norm, seed=91, scorch_rgb=(55, 22, 14), strength=0.65)
    return norm, hurt


# ==============================================================================
# VEHICLE 1: JANKY PROPELLER PLANE + QUAKE RANGER PILOT + BOLT PROJECTILE
# ==============================================================================

def _build_janky_plane_base() -> tuple[C.SurfMesh, C.SurfMesh, C.SurfMesh, dict[str, list[int]], np.ndarray, np.ndarray, np.ndarray]:
    """Builds the janky wooden plane + prop FX + seated Quake Ranger pilot."""
    wood = C.SurfMesh("plane_wood", "progs/fv_janky_wood")
    fx = C.SurfMesh("plane_fx", "progs/fv_janky_fx")

    UV_WOOD = (0.03, 0.03, 0.47, 0.34)
    UV_STRIPE = (0.03, 0.36, 0.47, 0.47)
    UV_CANVAS = (0.53, 0.03, 0.97, 0.47)
    UV_METAL = (0.03, 0.53, 0.47, 0.74)
    UV_TIRE = (0.03, 0.76, 0.47, 0.89)
    UV_RIM = (0.03, 0.91, 0.47, 0.98)
    UV_FLAME = (0.53, 0.53, 0.74, 0.97)
    UV_PROP_BLUR = (0.76, 0.53, 0.97, 0.97)

    # 1. Fuselage wooden crate (cockpit open top, nose at +28, tail at -34)
    # Lower hull floor & sides
    wood.add_box((-2.0, 0.0, 15.0), (26.0, 9.5, 4.0), UV_WOOD, tag="fuse", taper_x=(0.55, 0.88))
    # Nose engine cowling box (crooked slight yaw/roll!)
    wood.add_box((22.0, 0.0, 21.0), (8.0, 8.2, 7.2), UV_METAL, R=C.rot_x(4.0), tag="fuse")
    # Left & Right cockpit plank walls
    wood.add_box((-2.0, +9.2, 22.5), (17.0, 1.4, 5.5), UV_STRIPE, R=C.rot_x(6.0), tag="fuse")
    wood.add_box((-2.0, -9.2, 22.5), (17.0, 1.4, 5.5), UV_STRIPE, R=C.rot_x(-6.0), tag="fuse")
    # Rear fuselage taper boom
    wood.add_box((-23.0, 0.0, 21.0), (14.0, 5.5, 5.0), UV_WOOD, tag="tail", taper_x=(0.45, 1.0))
    # Duct tape band around mid fuselage
    wood.add_box((11.0, 0.0, 20.5), (2.4, 9.8, 7.6), UV_METAL, tag="fuse")
    # Crooked windshield frame
    wood.add_box((11.5, 0.0, 30.0), (0.8, 7.2, 4.0), UV_METAL, R=C.rot_y(-28.0), tag="fuse")
    # Tin-can exhaust pipe sticking out starboard
    wood.add_box((16.0, -10.5, 22.0), (5.5, 1.6, 1.6), UV_METAL, R=C.rot_z(-18.0) @ C.rot_y(14.0), tag="exhaust")
    # Broomstick joystick inside cockpit
    wood.add_box((8.0, 0.0, 24.0), (1.0, 1.0, 6.5), UV_WOOD, R=C.rot_y(16.0), tag="stick")

    # 2. Crooked Tail Fin + Wobbling Horizontal Stabilizer
    wood.add_box((-34.5, 0.0, 29.0), (5.5, 1.1, 7.5), UV_CANVAS, R=C.rot_y(-12.0) @ C.rot_x(5.0), tag="tail")
    wood.add_box((-34.0, 0.0, 22.5), (4.5, 15.0, 1.0), UV_CANVAS, R=C.rot_x(-3.0), tag="tail")

    # 3.Segmented Deformable Janky Wings!
    # Left wing (y = +8 .. +50) and Right wing (y = -8 .. -50), 10 spanwise ribs each so they flex like wet noodles!
    for side, tag in ((+1.0, "wing_l"), (-1.0, "wing_r")):
        n_span = 10
        stations = []
        for s_i in range(n_span + 1):
            frac = s_i / float(n_span)
            yy = side * (7.5 + frac * 42.5)
            # Janky wing chord & camber tapering outward with slight crooked sweep
            cx = 6.5 - frac * 2.5 + (0.9 * math.sin(frac * 5.0))
            cz = 25.0 + frac * 2.2
            chord = 9.0 - frac * 2.4
            thick = 1.35 - frac * 0.45
            stations.append(((cx, yy, cz), chord, thick))
        wood.add_tube(stations, n_ring=8, uv_rect=UV_CANVAS, cap_start=True, cap_end=True, tag=tag, axis="y")
        # Duct-tape splint near wing root + crooked wooden strut
        wood.add_box((6.5, side * 14.0, 25.5), (9.2, 2.2, 1.7), UV_METAL, tag=tag)
        wood.add_box((6.0, side * 15.5, 19.5), (1.1, 1.1, 6.8), UV_WOOD, R=C.rot_x(side * -34.0), tag=tag)

    # 4. Bouncy Wireframe Landing Gear + Twin Bicycle Wheels (grounded at Z = 0 when parked!)
    for side in (+1.0, -1.0):
        # Strut from fuselage (z=13) down to wheel hub (z=6.2)
        wood.add_box((10.0, side * 11.5, 9.8), (1.1, 1.1, 5.2), UV_METAL, R=C.rot_x(side * 24.0), tag="gear")
        # Tire (radius 6.2 -> bottom sits at z=0.0!)
        w_st = [
            ((10.0, side * 14.5 - 1.6, 6.2), 6.2, 6.2),
            ((10.0, side * 14.5, 6.2), 6.5, 6.5),
            ((10.0, side * 14.5 + 1.6, 6.2), 6.2, 6.2),
        ]
        wood.add_tube(w_st, n_ring=14, uv_rect=UV_TIRE, tag="gear", axis="y")
        h_st = [
            ((10.0, side * 14.5 - 1.7, 6.2), 3.4, 3.4),
            ((10.0, side * 14.5 + 1.7, 6.2), 3.4, 3.4),
        ]
        wood.add_tube(h_st, n_ring=10, uv_rect=UV_RIM, tag="gear", axis="y")

    # 5. Crooked 2-Blade Wooden Propeller at nose (x = +31.5, y = 0, z = 21.0)
    wood.add_box((31.5, 0.0, 21.0), (2.2, 2.2, 2.2), UV_METAL, tag="prop")
    wood.add_box((32.5, 0.0, 21.0 + 7.5), (0.65, 2.1, 7.8), UV_WOOD, R=C.rot_z(24.0), tag="prop")
    wood.add_box((32.5, 0.0, 21.0 - 7.5), (0.65, 2.1, 7.8), UV_WOOD, R=C.rot_z(-24.0), tag="prop")

    # 6. FX Surface: exhaust flame cone (at x=11, y=-12, z=22) + subtle prop blur ring (at x=33, z=21)
    fx.add_tube(
        [((11.0, -12.0, 22.0), 1.8, 1.8), ((1.0, -15.5, 23.0), 3.2, 3.2), ((-8.0, -17.5, 24.0), 0.3, 0.3)],
        n_ring=8, uv_rect=UV_FLAME, cap_start=False, cap_end=False, tag="exhaust_fx", axis="x"
    )
    fx.add_tube(
        [((32.8, 0.0, 21.0), 14.0, 14.0), ((33.2, 0.0, 21.0), 14.0, 14.0)],
        n_ring=16, uv_rect=UV_PROP_BLUR, cap_start=True, cap_end=True, tag="prop_blur", axis="x"
    )

    # 7. Visible Seated Quake 1 Ranger Pilot inside cockpit!
    ranger_mesh = GD.build_seated_driver(
        seat_pos={"x": -2.5, "y": 0.0, "z": 18.5},
        steer_pos={"x": 8.0, "y": 0.0, "z": 28.5},
        foot_pos=(13.5, 5.2, 16.0),
        grip_half_y=3.2,
    )
    r_verts0 = np.array(ranger_mesh.verts, dtype=np.float32)
    r_uv = np.array(ranger_mesh.st, dtype=np.float32)
    r_tris = np.array(ranger_mesh.tris, dtype=np.int32)

    return wood, fx, ranger_mesh, wood.parts, r_verts0, r_uv, r_tris


def build_janky_plane_md3(out_md3_path: Path | None = None) -> tuple[dict, dict, Image.Image, Image.Image, Image.Image]:
    """Builds 180-frame Janky Propeller Plane MD3 + 1-frame Rusty Bolt projectile MD3."""
    wood_tex, wood_hurt = build_janky_wood_texture()
    ranger_png_tmp = Path(tempfile.mktemp(".png"))
    GD.ensure_driver_texture(out_path=str(ranger_png_tmp))
    ranger_tex = Image.open(ranger_png_tmp).convert("RGB")
    os.unlink(ranger_png_tmp)

    wood, fx, _rmesh, parts, r_v0, r_uv, r_tris = _build_janky_plane_base()
    w_v0, w_uv, w_tris = wood.to_arrays()
    fx_v0, fx_uv, fx_tris = fx.to_arrays()

    idx_wing_l = np.array(parts["wing_l"], dtype=np.int32)
    idx_wing_r = np.array(parts["wing_r"], dtype=np.int32)
    idx_prop = np.array(parts["prop"], dtype=np.int32)
    idx_tail = np.array(parts["tail"], dtype=np.int32)
    idx_gear = np.array(parts["gear"], dtype=np.int32)
    idx_exhaust = np.array(parts["exhaust"], dtype=np.int32)
    idx_exh_fx = np.array(fx.parts["exhaust_fx"], dtype=np.int32)
    idx_blur_fx = np.array(fx.parts["prop_blur"], dtype=np.int32)

    # Rider head mask (z > 44 on r_v0) for nervous head whip
    r_head_mask = r_v0[:, 2] > 43.0
    r_upper_mask = r_v0[:, 2] > 27.0

    w_frames = []
    fx_frames = []
    r_frames = []

    prop_hub = np.array([32.0, 0.0, 21.0], dtype=np.float32)
    tail_piv = np.array([-20.0, 0.0, 21.0], dtype=np.float32)
    plane_ctr = np.array([0.0, 0.0, 24.0], dtype=np.float32)

    for fi in range(C.TOTAL_FRAMES):
        cid, k, cnt, ph = C.clip_phase(fi)
        wv = w_v0.copy()
        fv = fx_v0.copy()
        rv = r_v0.copy()

        # Defaults
        wing_flap_l = 12.0 * math.sin(ph)
        wing_flap_r = 12.0 * math.sin(ph + 1.1)  # intentionally asymmetric jank!
        wing_twist = 8.0 * math.cos(ph)
        prop_deg = (k / float(cnt)) * 720.0 + 28.0 * math.sin(ph * 3.0)  # sputtering uneven prop!
        tail_wag = 7.0 * math.sin(ph * 2.0)
        body_roll = 4.5 * math.sin(ph)
        body_pitch = 2.5 * math.cos(ph * 2.0)
        body_bob = 2.2 * math.sin(ph * 2.0)
        exh_scale = 0.65 + 0.35 * math.sin(ph * 4.0)
        blur_scale = 0.72
        z_lift = 14.0
        whole_R = None

        if cid == "fly_cruise":
            wing_flap_l = 14.0 * math.sin(ph)
            wing_flap_r = 15.0 * math.sin(ph + 0.9)
            body_bob = 2.4 * math.sin(ph * 2.0)
        elif cid == "windy_soar":
            wing_flap_l = 11.0 + 4.0 * math.sin(ph)
            wing_flap_r = 10.0 + 4.5 * math.sin(ph + 0.4)
            prop_deg = (k / float(cnt)) * 360.0
            blur_scale = 0.25
        elif cid == "hover_flutter":
            wing_flap_l = 22.0 * math.sin(ph * 2.0)
            wing_flap_r = 22.0 * math.sin(ph * 2.0 + 0.5)
            body_pitch = 10.0 + 4.0 * math.sin(ph)
            body_bob = 3.8 * math.sin(ph * 2.0)
            exh_scale = 1.05
        elif cid == "swoop_dive":
            wing_flap_l = -14.0 + 7.0 * math.sin(ph * 3.0)
            wing_flap_r = -14.0 + 7.0 * math.cos(ph * 3.0)
            body_pitch = -18.0
            prop_deg = (k / float(cnt)) * 1080.0
            exh_scale = 1.35
            blur_scale = 1.0
        elif cid == "idle_ground":
            # Sits crooked on wheels at Z=0, wings drooping saggy!
            z_lift = 0.0
            wing_flap_l = -14.0 + 1.8 * math.sin(ph)
            wing_flap_r = -17.0 + 1.8 * math.cos(ph)
            prop_deg = (k / float(cnt)) * 360.0 + 40.0 * math.sin(ph * 2.0)
            body_roll = 1.4 * math.sin(ph * 3.0)
            body_pitch = 0.8 * math.cos(ph * 2.0)
            body_bob = 0.4 * math.sin(ph * 4.0)
            tail_wag = 2.0 * math.sin(ph * 2.0)
            exh_scale = 0.25
            blur_scale = 0.05
        elif cid in ("combat_fly", "combat_whip"):
            recoil = 3.5 * math.sin(ph * 3.0)
            wv[:, 0] -= abs(recoil)
            rv[:, 0] -= abs(recoil) * 1.2
            wing_flap_l = 16.0 * math.sin(ph * 2.0)
            wing_flap_r = 16.0 * math.cos(ph * 2.0)
            exh_scale = 1.45
        elif cid in ("fast_fly", "skypad_hyper"):
            mul = 1.45 if cid == "skypad_hyper" else 1.15
            wing_flap_l = -10.0 + 18.0 * mul * math.sin(ph * 2.0)
            wing_flap_r = -10.0 + 18.0 * mul * math.sin(ph * 2.0 + 0.7)
            wing_twist = 14.0 * mul * math.sin(ph * 3.0)
            prop_deg = (k / float(cnt)) * 1440.0
            body_roll = 7.0 * math.sin(ph * 2.0)
            exh_scale = 1.7 * mul
            blur_scale = 1.05
        elif cid == "hit_flail":
            # Hysterical wing buckle & pilot panic!
            wing_flap_l = 32.0 * math.sin(ph * 2.0)
            wing_flap_r = -32.0 * math.sin(ph * 2.0 + 0.4)
            tail_wag = 24.0 * math.sin(ph * 3.0)
            body_roll = 26.0 * math.sin(ph * 2.0)
            body_pitch = 16.0 * math.cos(ph * 2.0)
            prop_deg = 25.0 * math.sin(ph * 5.0)  # prop stalling & rattling!
            exh_scale = 0.4 + 1.2 * (k % 3 == 0)
            blur_scale = 0.15
            # Ranger throws torso & head back
            rv[r_upper_mask, 0] -= 3.0 + 2.5 * math.sin(ph * 2.0)
            rv[r_upper_mask, 2] += 2.5 * abs(math.cos(ph * 2.0))
        elif cid == "crazy_flip":
            # Full 360 diagonal barrel-roll somersault!
            flip_deg = (k / float(cnt)) * 360.0
            whole_R = C.rot_y(-flip_deg) @ C.rot_x(flip_deg * 0.5)
            wing_flap_l = 24.0 * math.sin(ph * 2.0)
            wing_flap_r = -24.0 * math.sin(ph * 2.0)
            exh_scale = 1.5
        elif cid == "crash_spin":
            # Out-of-control spiraling death corkscrew!
            spin_deg = (k / float(cnt)) * 360.0
            whole_R = C.rot_x(spin_deg) @ C.rot_y(-28.0 + 10.0 * math.sin(ph))
            wing_flap_l = -28.0 + 20.0 * math.sin(ph * 3.0)
            wing_flap_r = 28.0 + 20.0 * math.cos(ph * 3.0)
            prop_deg = 45.0 * math.sin(ph * 4.0)
            exh_scale = 1.9
            blur_scale = 0.1
            rv[r_upper_mask, 2] += 3.5 * math.sin(ph * 2.0)

        # 1) Deform flexing wings smoothly from wing root (|y|=7.5) to tip (|y|=50)
        for idx_w, ang_flap, sgn in ((idx_wing_l, wing_flap_l, 1.0), (idx_wing_r, wing_flap_r, -1.0)):
            lat = np.clip((np.abs(wv[idx_w, 1]) - 7.5) / 42.5, 0.0, 1.0)
            w_f = C.smoothstep01(lat) * (0.3 + 0.7 * lat)
            dy = wv[idx_w, 1] - sgn * 7.5
            dz = wv[idx_w, 2] - 25.0
            dx = wv[idx_w, 0] - 5.5
            fl_r = np.radians(ang_flap) * w_f * sgn
            cf, sf = np.cos(fl_r), np.sin(fl_r)
            dy1 = dy * cf - dz * sf
            dz1 = dy * sf + dz * cf
            tw_r = np.radians(wing_twist) * (lat ** 1.2)
            ct, st = np.cos(tw_r), np.sin(tw_r)
            dx2 = dx * ct - dz1 * st
            dz2 = dx * st + dz1 * ct
            wv[idx_w, 0] = 5.5 + dx2
            wv[idx_w, 1] = sgn * 7.5 + dy1
            wv[idx_w, 2] = 25.0 + dz2

        # 2) Wag crooked tail
        R_tail = C.rot_z(tail_wag)
        wv[idx_tail] = (wv[idx_tail] - tail_piv) @ R_tail.T + tail_piv

        # 3) Spin sputtering propeller (with wobble!)
        R_prop = C.rot_y(4.0 * math.sin(ph * 3.0)) @ C.rot_x(prop_deg)
        wv[idx_prop] = (wv[idx_prop] - prop_hub) @ R_prop.T + prop_hub

        # 4) Bounce dangling landing gear in flight
        if cid != "idle_ground":
            wv[idx_gear, 2] += 1.5 * math.sin(ph * 2.0)

        # 5) Scale exhaust FX & prop blur
        exh_root = np.array([11.0, -12.0, 22.0], dtype=np.float32)
        fv[idx_exh_fx] = exh_root + (fv[idx_exh_fx] - exh_root) * exh_scale
        fv[idx_blur_fx] = prop_hub + (fv[idx_blur_fx] - prop_hub) * blur_scale

        # 6) Nervous Ranger pilot head/torso motion
        rv[r_head_mask, 1] += 1.4 * math.sin(ph)
        rv[r_upper_mask, 2] += 0.8 * math.sin(ph * 2.0)

        # 7) Apply whole-airframe janky putter & stunt rotation + z_lift
        R_air = C.euler_mat(roll_deg=body_roll, pitch_deg=body_pitch, yaw_deg=0.0)
        if whole_R is not None:
            R_air = whole_R @ R_air
        wv = (wv - plane_ctr) @ R_air.T + plane_ctr + np.array([0.0, 0.0, body_bob + z_lift], dtype=np.float32)
        fv = (fv - plane_ctr) @ R_air.T + plane_ctr + np.array([0.0, 0.0, body_bob + z_lift], dtype=np.float32)
        rv = (rv - plane_ctr) @ R_air.T + plane_ctr + np.array([0.0, 0.0, body_bob + z_lift], dtype=np.float32)

        # Keep idle_ground flush at Z >= 0.0
        if cid == "idle_ground":
            zmin = float(wv[:, 2].min())
            if zmin != 0.0:
                wv[:, 2] -= zmin
                fv[:, 2] -= zmin
                rv[:, 2] -= zmin

        w_frames.append(wv)
        fx_frames.append(fv)
        r_frames.append(rv)

    plane_md3 = dict(
        name="fv_jankyplane",
        frame_names=C.clip_frame_names(),
        surfaces=[
            C.finalize_md3_surface("plane_wood", "progs/fv_janky_wood", w_uv, w_tris, w_frames),
            C.finalize_md3_surface("plane_fx", "progs/fv_janky_fx", fx_uv, fx_tris, fx_frames),
            C.finalize_md3_surface("ranger_pilot", "progs/fv_ranger", r_uv, r_tris, r_frames),
        ],
    )

    # Projectile: Rusty Hex-Bolt + Duct-Taped Splinter Fin
    bolt = C.SurfMesh("bolt", "progs/fv_janky_wood")
    bolt.add_tube(
        [((-5.5, 0.0, 0.0), 1.4, 1.4), ((+4.5, 0.0, 0.0), 1.4, 1.4)],
        n_ring=8, uv_rect=(0.04, 0.54, 0.46, 0.72), axis="x"
    )
    bolt.add_tube(
        [((+4.5, 0.0, 0.0), 2.5, 2.5), ((+7.2, 0.0, 0.0), 2.5, 2.5)],
        n_ring=6, uv_rect=(0.04, 0.54, 0.46, 0.72), axis="x"
    )
    bolt.add_box((-4.5, 0.0, 0.0), (2.2, 0.4, 3.2), (0.04, 0.04, 0.46, 0.34), tag="fin")
    bolt.add_box((-4.5, 0.0, 0.0), (2.2, 3.2, 0.4), (0.04, 0.04, 0.46, 0.34), tag="fin")
    bv, buv, btris = bolt.to_arrays()
    bolt_md3 = dict(
        name="fv_janky_bolt",
        frame_names=["bolt_00"],
        surfaces=[C.finalize_md3_surface("bolt", "progs/fv_janky_wood", buv, btris, [bv])],
    )

    if out_md3_path is not None:
        md3lib.write(str(out_md3_path), plane_md3)
    return plane_md3, bolt_md3, wood_tex, wood_hurt, ranger_tex


def build_all_models(bakersfield_pk3: Path) -> tuple[dict[str, dict], dict[str, Image.Image]]:
    """Build all 6 MD3 dicts and all texture Images in memory."""
    plane_md3, bolt_md3, wood_tex, wood_hurt, ranger_tex = build_janky_plane_md3()
    eric_md3, loko_md3, eric_tex, eric_hurt, loko_lbl, loko_met = eric_head_model.build_eric_head_md3(bakersfield_pk3)
    will_md3, minibar_md3, mm_tex, will_tex, will_hurt, spark_fx = will_megaman_model.build_will_megaman_md3(HERE)
    mm_hurt = C.build_hurt_tint_tex(mm_tex, seed=108, scorch_rgb=(175, 48, 22), strength=0.45)

    models = {
        "progs/fv_jankyplane.md3": plane_md3,
        "progs/fv_janky_bolt.md3": bolt_md3,
        "progs/fv_erichead.md3": eric_md3,
        "progs/fv_fourloko.md3": loko_md3,
        "progs/fv_willmegaman.md3": will_md3,
        "progs/fv_minibar.md3": minibar_md3,
    }
    textures = {
        "progs/fv_janky_wood.png": wood_tex,
        "progs/fv_janky_wood_hurt.png": wood_hurt,
        "progs/fv_ranger.png": ranger_tex,
        "progs/fv_erichead.png": eric_tex,
        "progs/fv_erichead_hurt.png": eric_hurt,
        "progs/fv_fourloko_label.png": loko_lbl,
        "progs/fv_fourloko_metal.png": loko_met,
        "progs/fv_megaman.png": mm_tex,
        "progs/fv_megaman_hurt.png": mm_hurt,
        "progs/fv_will.png": will_tex,
        "progs/fv_will_hurt.png": will_hurt,
        "progs/fv_will_fx.png": spark_fx,
    }
    return models, textures


if __name__ == "__main__":
    models, textures = build_all_models(REPO_ROOT / "bakersfield.pk3")
    for k, m in models.items():
        nv = sum(len(s["st"]) for s in m["surfaces"])
        nt = sum(len(s["tris"]) for s in m["surfaces"])
        nf = len(m["surfaces"][0]["frames"])
        print(f"MODEL {k}: frames={nf} surfs={len(m['surfaces'])} verts={nv} tris={nt}")
    for k, im in textures.items():
        print(f"TEX   {k}: {im.size}")
