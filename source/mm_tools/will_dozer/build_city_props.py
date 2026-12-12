"""Build Will Powerup glow aura MD3 and lightweight destructible interior prop MD3s."""
from __future__ import annotations

import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
MM_TOOLS = HERE.parent
if str(MM_TOOLS) not in sys.path:
    sys.path.insert(0, str(MM_TOOLS))

import md3lib  # noqa: E402
from mmw_geometry import MeshPart  # noqa: E402


def _make_textures_and_shaders(progs_dir: Path, shader_path: Path) -> None:
    # 1. Golden rotating powerup glow aura texture (additive)
    y_i, x_i = np.mgrid[0:256, 0:256].astype(np.float32)
    u = x_i / 255.0
    v = y_i / 255.0
    band = np.exp(-((v - 0.5) / 0.19) ** 2)
    rays = 0.65 + 0.35 * np.cos(u * 12.0 * math.pi)
    flare = np.clip(band * rays, 0.0, 1.0)
    aura = np.zeros((256, 256, 3), dtype=np.uint8)
    aura[:, :, 0] = np.clip(flare * 255.0, 0, 255).astype(np.uint8)
    aura[:, :, 1] = np.clip(flare * 212.0, 0, 255).astype(np.uint8)
    aura[:, :, 2] = np.clip(flare * 68.0, 0, 255).astype(np.uint8)
    Image.fromarray(aura).save(progs_dir / "wd_aura.png", optimize=True)

    # 2. Shared crisp interior prop material atlas (wood desk, crate timber, red/blue barrel, chair cloth, vending)
    atlas = Image.new("RGB", (512, 512), (96, 82, 68))
    dr = ImageDraw.Draw(atlas)
    # Quadrants (u0,v0,u1,v1) in 0..512:
    # Q0 (0..256, 0..256): Warm oak desk walnut + dark metal trim
    dr.rectangle([0, 0, 255, 255], fill=(118, 78, 42))
    for y in range(0, 256, 12):
        dr.line([(0, y), (255, y)], fill=(96, 60, 30), width=2)
    dr.rectangle([0, 210, 255, 255], fill=(42, 46, 54))  # steel leg trim

    # Q1 (256..512, 0..256): Pine supply crate with diagonal braces
    dr.rectangle([256, 0, 511, 255], fill=(138, 106, 62))
    dr.rectangle([256, 0, 511, 255], outline=(82, 58, 30), width=18)
    dr.line([(268, 12), (498, 242)], fill=(96, 68, 36), width=16)
    dr.line([(268, 242), (498, 12)], fill=(96, 68, 36), width=16)
    for px in range(280, 496, 36):
        dr.line([(px, 16), (px, 240)], fill=(112, 82, 46), width=2)

    # Q2 (0..256, 256..512): Painted industrial red/teal steel drum & office chair fabric
    dr.rectangle([0, 256, 127, 511], fill=(148, 36, 30))
    dr.rectangle([0, 344, 127, 420], fill=(176, 140, 36))
    dr.rectangle([128, 256, 255, 511], fill=(46, 72, 108))

    # Q3 (256..512, 256..512): Glowing snack/soda vending machine front & dark body
    dr.rectangle([256, 256, 511, 511], fill=(32, 36, 46))
    dr.rectangle([280, 276, 444, 446], fill=(168, 210, 228))
    for r, col in enumerate(((190, 46, 42), (48, 152, 84), (218, 164, 34), (56, 118, 206))):
        yy = 290 + r * 36
        dr.rectangle([292, yy, 432, yy + 22], fill=col)
    dr.rectangle([456, 326, 494, 404], fill=(120, 126, 134))
    atlas.save(progs_dir / "wd_props.png", optimize=True)

    # Append shaders if missing
    extra = (
        "\nprogs/wd_aura\n{\n\tcull none\n\t{\n\t\tmap progs/wd_aura\n\t\tblendfunc add\n\t\trgbGen const ( 0.22 0.18 0.05 )\n\t}\n}\n"
        "\nprogs/wd_props\n{\n\tcull none\n\t{\n\t\tmap progs/wd_props\n\t\trgbGen lightingDiffuse\n\t}\n}\n"
    )
    if shader_path.is_file():
        cur = shader_path.read_text(encoding="ascii")
        if "progs/wd_aura" not in cur:
            shader_path.write_text(cur + extra, encoding="ascii")
    else:
        shader_path.parent.mkdir(parents=True, exist_ok=True)
        shader_path.write_text(extra.lstrip(), encoding="ascii")


def _export_single_md3(out_path: Path, name: str, surf_name: str, shader: str, part: MeshPart) -> None:
    md3lib.write(
        str(out_path),
        {
            "name": name,
            "frame_names": ["idle"],
            "surfaces": [
                {
                    "name": surf_name,
                    "shader": shader,
                    "tris": list(part.tris),
                    "st": list(part.st),
                    "frames": [(list(part.verts), list(part.norms))],
                }
            ],
        },
    )


def build_all(out_assets_dir: Path) -> None:
    progs_dir = out_assets_dir / "progs"
    progs_dir.mkdir(parents=True, exist_ok=True)
    shader_path = out_assets_dir / "scripts" / "will_dozer.shader"
    _make_textures_and_shaders(progs_dir, shader_path)

    # 1. Powerup glowing golden double-ribbon beacon (will_aura.md3)
    aura = MeshPart("aura")
    n_seg = 16
    for z0, z1, r0, r1 in ((1.0, 14.0, 28.0, 48.0), (4.0, 26.0, 36.0, 52.0), (14.0, 86.0, 48.0, 54.0)):
        ring0, ring1 = [], []
        for i in range(n_seg):
            a = 2.0 * math.pi * (i / float(n_seg))
            ring0.append((math.cos(a) * r0, math.sin(a) * r0, z0))
            ring1.append((math.cos(a) * r1, math.sin(a) * r1, z1))
        for i in range(n_seg):
            j = (i + 1) % n_seg
            u0, u1 = i / float(n_seg), (i + 1) / float(n_seg)
            aura.add_quad(ring0[i], ring0[j], ring1[j], ring1[i], (u0, 0.05), (u1, 0.05), (u1, 0.95), (u0, 0.95), two_sided=True)
    _export_single_md3(progs_dir / "will_aura.md3", "will_aura", "aura", "progs/wd_aura", aura)

    #UV rects in 512x512 wd_props:
    uv_wood = (0.04, 0.04, 0.46, 0.36)
    uv_metal = (0.04, 0.42, 0.46, 0.48)
    uv_crate = (0.52, 0.02, 0.98, 0.48)
    uv_drum = (0.02, 0.52, 0.23, 0.98)
    uv_chair = (0.27, 0.52, 0.48, 0.98)
    uv_vend_front = (0.55, 0.53, 0.97, 0.90)
    uv_vend_body = (0.52, 0.90, 0.98, 0.98)

    # 2. Crate (wd_prop_crate.md3): 36x36x36 grounded at Z=0
    crate = MeshPart("crate")
    crate.add_chamfer_box(-18, 18, -18, 18, 0, 36, ch=1.5, uv_rect=uv_crate, side_uv=uv_crate, top_uv=uv_crate)
    _export_single_md3(progs_dir / "wd_prop_crate.md3", "wd_prop_crate", "prop", "progs/wd_props", crate)

    # 3. Office Desk (wd_prop_desk.md3): 40x72x30 grounded at Z=0
    desk = MeshPart("desk")
    desk.add_chamfer_box(-20, 20, -36, 36, 26, 31, ch=0.8, uv_rect=uv_wood, side_uv=uv_wood, top_uv=uv_wood)
    for sx in (-17, 17):
        for sy in (-32, 32):
            desk.add_chamfer_box(sx - 2, sx + 2, sy - 2, sy + 2, 0, 26, ch=0.4, uv_rect=uv_metal, side_uv=uv_metal, top_uv=uv_metal)
    desk.add_chamfer_box(-18, 18, 10, 34, 6, 26, ch=0.6, uv_rect=uv_wood, side_uv=uv_wood, top_uv=uv_wood)
    _export_single_md3(progs_dir / "wd_prop_desk.md3", "wd_prop_desk", "prop", "progs/wd_props", desk)

    # 4. Drum Barrel (wd_prop_barrel.md3): r=15, h=40 grounded at Z=0
    barrel = MeshPart("barrel")
    barrel.add_lathe(
        (0, 0, 0), (0, 0, 1),
        [(0, 0), (0, 14.5), (1.5, 15.5), (19.0, 15.5), (20.5, 16.5), (22.0, 15.5), (38.5, 15.5), (40.0, 14.5), (40.0, 0.0)],
        segs=14, uv_rect=uv_drum,
    )
    _export_single_md3(progs_dir / "wd_prop_barrel.md3", "wd_prop_barrel", "prop", "progs/wd_props", barrel)

    # 5. Chair (wd_prop_chair.md3): 24x24x38 grounded at Z=0
    chair = MeshPart("chair")
    chair.add_chamfer_box(-11, 11, -11, 11, 16, 20, ch=1.0, uv_rect=uv_chair, side_uv=uv_chair, top_uv=uv_chair)
    chair.add_chamfer_box(-11, -7, -10, 10, 20, 38, ch=1.0, uv_rect=uv_chair, side_uv=uv_chair, top_uv=uv_chair)
    for sx in (-9, 9):
        for sy in (-9, 9):
            chair.add_chamfer_box(sx - 1.5, sx + 1.5, sy - 1.5, sy + 1.5, 0, 16, ch=0.3, uv_rect=uv_metal, side_uv=uv_metal, top_uv=uv_metal)
    _export_single_md3(progs_dir / "wd_prop_chair.md3", "wd_prop_chair", "prop", "progs/wd_props", chair)

    # 6. Vending Machine (wd_prop_vending.md3): 30x42x74 grounded at Z=0
    vend = MeshPart("vending")
    vend.add_chamfer_box(-15, 13, -21, 21, 0, 74, ch=1.2, uv_rect=uv_vend_body, side_uv=uv_vend_body, top_uv=uv_vend_body)
    vend.add_quad((13.2, -18, 12), (13.2, 18, 12), (13.2, 18, 66), (13.2, -18, 66),
                  (uv_vend_front[0], uv_vend_front[3]), (uv_vend_front[2], uv_vend_front[3]),
                  (uv_vend_front[2], uv_vend_front[1]), (uv_vend_front[0], uv_vend_front[1]))
    _export_single_md3(progs_dir / "wd_prop_vending.md3", "wd_prop_vending", "prop", "progs/wd_props", vend)
