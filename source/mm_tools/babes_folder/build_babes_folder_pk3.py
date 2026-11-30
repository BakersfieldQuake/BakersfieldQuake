#!/usr/bin/env python3
"""Build reproducible BakersfieldQuake overlay package: zz_babesfolder.pk3.

Generates three Windows 98-style 3D "BABES FOLDER" MD3 models (each with 2 frames:
0 = closed, 1 = open with tilted front flap and peeking documents/BMP/floppy):
  - progs/babes_folder.md3        (Version 1: Classic Win98 Manila)
  - progs/babes_folder_voxel.md3  (Version 2: Chunky Voxel 98)
  - progs/babes_folder_plus.md3   (Version 3: Win98 Plus! Chrome & Pink Deluxe)
  - progs/babes_folder_atlas.png  (1024x1024 dimmed procedural texture atlas)
  - scripts/babes_folder.shader   (cull none, rgbGen lightingDiffuse)

Never modifies bakersfield.pk3 or q15.pk3; text/source only in git.

Usage:
  python -I source/mm_tools/babes_folder/build_babes_folder_pk3.py <out_pk3> [--verify-repro]
"""
from __future__ import annotations

import argparse
import hashlib
import io
import math
import os
import sys
import tempfile
import zipfile
from pathlib import Path

from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
MM_TOOLS = HERE.parent
sys.path.insert(0, str(MM_TOOLS))
import md3lib  # noqa: E402

FIXED_DATE = (1980, 1, 1, 0, 0, 0)
FILE_ATTR = 0o100644 << 16
STORE_EXTS = {".png", ".jpg", ".jpeg", ".ogg"}

ATLAS_SIZE = 1024
# DarkPlaces overbright lighting renders rgbGen lightingDiffuse ~1.8-2.4x bright
DIM = 0.62

FONT_5X7: dict[str, tuple[str, ...]] = {
    "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
    "B": ("11110", "10001", "10001", "11110", "10001", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "10000", "10000", "01111"),
    "D": ("11110", "10001", "10001", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
    "F": ("11111", "10000", "10000", "11110", "10000", "10000", "10000"),
    "G": ("01111", "10000", "10000", "10111", "10001", "10001", "01110"),
    "H": ("10001", "10001", "10001", "11111", "10001", "10001", "10001"),
    "I": ("01110", "00100", "00100", "00100", "00100", "00100", "01110"),
    "L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10101", "10001", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001", "10001", "10001"),
    "O": ("01110", "10001", "10001", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
    "R": ("11110", "10001", "10001", "11110", "10100", "10010", "10001"),
    "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10001", "10101", "10101", "11011", "10001"),
    "X": ("10001", "10001", "01010", "00100", "01010", "10001", "10001"),
    "Y": ("10001", "10001", "01010", "00100", "00100", "00100", "00100"),
    "Z": ("11111", "00001", "00010", "00100", "01000", "10000", "11111"),
    "0": ("01110", "10011", "10101", "10101", "11001", "10001", "01110"),
    "1": ("00100", "01100", "00100", "00100", "00100", "00100", "01110"),
    "2": ("01110", "10001", "00001", "00110", "01000", "10000", "11111"),
    "3": ("11110", "00001", "00001", "01110", "00001", "00001", "11110"),
    "4": ("00010", "00110", "01010", "10010", "11111", "00010", "00010"),
    "8": ("01110", "10001", "10001", "01110", "10001", "10001", "01110"),
    "9": ("01110", "10001", "10001", "01111", "00001", "00001", "01110"),
    ".": ("00000", "00000", "00000", "00000", "00000", "01100", "01100"),
    "!": ("00100", "00100", "00100", "00100", "00100", "00000", "00100"),
    ":": ("00000", "01100", "01100", "00000", "01100", "01100", "00000"),
    "\\": ("10000", "01000", "01000", "00100", "00010", "00010", "00001"),
    " ": ("00000", "00000", "00000", "00000", "00000", "00000", "00000"),
}

SWATCH_COLORS: dict[str, tuple[int, int, int]] = {
    "gold": (255, 223, 79),
    "gold_hi": (255, 245, 162),
    "gold_front": (245, 200, 52),
    "gold_dark": (164, 118, 18),
    "outline": (78, 54, 4),
    "paper": (250, 250, 252),
    "paper_shadow": (206, 218, 232),
    "hot_pink": (236, 72, 153),
    "soft_pink": (255, 165, 215),
    "champagne": (252, 208, 108),
    "chrome": (214, 224, 236),
    "chrome_hi": (242, 246, 252),
    "navy": (16, 44, 128),
    "red_sticker": (225, 55, 95),
    "floppy_blue": (27, 79, 156),
    "voxel_shade": (224, 166, 20),
}


def _dim(rgb: tuple[int, int, int]) -> tuple[int, int, int]:
    return tuple(max(0, min(255, int(round(c * DIM)))) for c in rgb)


def _draw_pixel_text(
    draw: ImageDraw.ImageDraw,
    text: str,
    x: int,
    y: int,
    scale: int,
    color: tuple[int, int, int],
    shadow: tuple[int, int, int] | None = None,
) -> None:
    cx = x
    for ch in text.upper():
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for r in range(7):
            row = glyph[r]
            for c in range(5):
                if row[c] == "1":
                    px = cx + c * scale
                    py = y + r * scale
                    if shadow is not None:
                        draw.rectangle((px + scale, py + scale, px + 2 * scale - 1, py + 2 * scale - 1), fill=shadow)
                    draw.rectangle((px, py, px + scale - 1, py + scale - 1), fill=color)
        cx += 6 * scale


def _draw_pixel_heart(
    draw: ImageDraw.ImageDraw,
    x: int,
    y: int,
    scale: int,
    fill: tuple[int, int, int],
    outline: tuple[int, int, int],
) -> None:
    pattern = (
        " 11 11 ",
        "1221221",
        "1222221",
        " 12221 ",
        "  121  ",
        "   1   ",
    )
    for r, row in enumerate(pattern):
        for c, val in enumerate(row):
            if val in ("1", "2"):
                col = outline if val == "1" else fill
                px = x + c * scale
                py = y + r * scale
                draw.rectangle((px, py, px + scale - 1, py + scale - 1), fill=col)


def build_atlas_png() -> tuple[bytes, dict[str, tuple[float, float, float, float]], dict[str, tuple[float, float]]]:
    """Render the 1024x1024 texture atlas and return (png_bytes, uv_rects, swatch_uvs)."""
    im = Image.new("RGB", (ATLAS_SIZE, ATLAS_SIZE), SWATCH_COLORS["gold"])
    draw = ImageDraw.Draw(im)

    # Region 0 (0, 0, 512, 256): V1 Classic White Paper Label
    draw.rectangle((0, 0, 511, 255), fill=(252, 250, 240))
    draw.rectangle((6, 6, 505, 249), outline=(59, 45, 8), width=8)
    draw.rectangle((18, 18, 493, 237), outline=(212, 184, 106), width=3)
    draw.rectangle((28, 66, 483, 69), fill=(217, 72, 72))
    for ly in range(112, 213, 32):
        draw.rectangle((28, ly, 483, ly + 1), fill=(184, 204, 228))
    draw.rectangle((36, 32, 47, 43), fill=(255, 51, 51))
    draw.rectangle((50, 32, 61, 43), fill=(51, 170, 51))
    draw.rectangle((36, 46, 47, 57), fill=(51, 102, 255))
    draw.rectangle((50, 46, 61, 57), fill=(255, 204, 0))
    _draw_pixel_text(draw, "WINDOWS 98 DIR", 78, 36, 3, (0, 0, 128))
    _draw_pixel_text(draw, "BABES", 52, 86, 8, (17, 17, 17), (216, 208, 184))
    _draw_pixel_text(draw, "FOLDER", 52, 160, 8, (179, 27, 90), (234, 216, 192))
    _draw_pixel_heart(draw, 412, 104, 8, (255, 77, 136), (74, 0, 30))

    # Region 1 (512, 0, 512, 256): V2 Voxel Pixel-Art Plaque
    draw.rectangle((512, 0, 1023, 255), fill=(32, 40, 56))
    draw.rectangle((512, 0, 1023, 11), fill=(255, 245, 157))
    draw.rectangle((512, 0, 523, 255), fill=(255, 245, 157))
    draw.rectangle((512, 244, 1023, 255), fill=(140, 98, 0))
    draw.rectangle((1012, 0, 1023, 255), fill=(140, 98, 0))
    for gx in range(528, 1004, 16):
        for gy in range(20, 236, 16):
            draw.rectangle((gx, gy, gx + 7, gy + 7), fill=(42, 54, 76))
    _draw_pixel_text(draw, "BABES", 548, 42, 10, (255, 232, 85), (92, 60, 0))
    _draw_pixel_text(draw, "FOLDER", 548, 134, 9, (255, 119, 187), (85, 0, 51))
    _draw_pixel_heart(draw, 926, 46, 8, (255, 68, 136), (255, 255, 255))

    # Region 2 (0, 256, 512, 256): V3 Win98 Plus! Deluxe Titlebar Badge
    for x in range(512):
        t = x / 511.0
        if t < 0.65:
            u = t / 0.65
            col = (int(16 * u), int(132 * u), int(128 + 80 * u))
        else:
            u = (t - 0.65) / 0.35
            col = (int(16 + 198 * u), int(132 - 81 * u), int(208 - 76 * u))
        draw.line((x, 256, x, 511), fill=col)
    draw.rectangle((4, 260, 507, 507), outline=(255, 255, 255), width=8)
    draw.rectangle((15, 271, 496, 496), outline=(192, 192, 192), width=6)
    draw.rectangle((24, 280, 487, 313), fill=(192, 192, 192))
    _draw_pixel_text(draw, "PLUS! 98 EDITION", 36, 287, 3, (0, 0, 128))
    _draw_pixel_text(draw, "BABES", 44, 332, 9, (255, 255, 255), (0, 0, 68))
    _draw_pixel_text(draw, "FOLDER", 44, 412, 8, (255, 230, 109), (68, 0, 51))
    _draw_pixel_heart(draw, 410, 348, 9, (255, 112, 184), (255, 255, 255))

    # Region 3 (512, 256, 256, 256): Peeking Retro Polaroid / BMP Sheet
    draw.rectangle((512, 256, 767, 511), fill=(255, 255, 255))
    draw.rectangle((517, 261, 762, 506), outline=(176, 184, 200), width=6)
    for y in range(280, 430):
        t = (y - 280) / 149.0
        if t < 0.55:
            u = t / 0.55
            col = (255, int(110 + 99 * u), int(199 - 97 * u))
        else:
            u = (t - 0.55) / 0.45
            col = (int(255 * (1 - u)), int(209 - 29 * u), int(102 + 114 * u))
        draw.line((536, y, 743, y), fill=col)
    _draw_pixel_heart(draw, 610, 326, 8, (255, 255, 255), (122, 0, 60))
    _draw_pixel_text(draw, "BABE01.BMP", 548, 452, 3, (34, 34, 34))

    # Region 4 (768, 256, 256, 256): 3.5" Floppy Disk Insert
    draw.rectangle((768, 256, 1023, 511), fill=(27, 79, 156))
    draw.rectangle((824, 256, 967, 341), fill=(216, 222, 233))
    draw.rectangle((916, 268, 945, 329), fill=(27, 79, 156))
    draw.rectangle((796, 360, 995, 499), fill=(255, 253, 247))
    draw.rectangle((796, 360, 995, 375), fill=(255, 68, 136))
    _draw_pixel_text(draw, "BABES.ZIP", 810, 392, 3, (17, 17, 17))
    _draw_pixel_text(draw, "1.44 MB", 810, 432, 3, (102, 102, 102))

    # Region 5 (0, 512, 512, 256): Top Folder Tab Label
    draw.rectangle((0, 512, 511, 767), fill=(255, 232, 117))
    draw.rectangle((28, 540, 483, 735), fill=(255, 255, 255), outline=(160, 120, 16), width=6)
    _draw_pixel_text(draw, "BABES", 72, 594, 10, (17, 17, 17))

    # Region 6 (512, 512, 512, 512): Swatches (8x8 grid of 64x64 tiles)
    swatch_uvs: dict[str, tuple[float, float]] = {}
    for idx, (name, col) in enumerate(SWATCH_COLORS.items()):
        gx = (idx % 8) * 64 + 512
        gy = (idx // 8) * 64 + 512
        draw.rectangle((gx, gy, gx + 63, gy + 63), fill=col)
        swatch_uvs[name] = ((gx + 32.0) / ATLAS_SIZE, (gy + 32.0) / ATLAS_SIZE)

    # Apply DarkPlaces diffuse brightness compensation across the whole atlas
    px = im.load()
    for y in range(ATLAS_SIZE):
        for x in range(ATLAS_SIZE):
            px[x, y] = _dim(px[x, y])

    buf = io.BytesIO()
    im.save(buf, format="PNG", optimize=True)

    def uv_rect(x0: int, y0: int, w: int, h: int) -> tuple[float, float, float, float]:
        pad = 4.0
        return (
            (x0 + pad) / ATLAS_SIZE,
            (y0 + pad) / ATLAS_SIZE,
            (x0 + w - pad) / ATLAS_SIZE,
            (y0 + h - pad) / ATLAS_SIZE,
        )

    uv_rects = {
        "v1_label": uv_rect(0, 0, 512, 256),
        "v2_plaque": uv_rect(512, 0, 512, 256),
        "v3_badge": uv_rect(0, 256, 512, 256),
        "photo": uv_rect(512, 256, 256, 256),
        "floppy": uv_rect(768, 256, 256, 256),
        "tab": uv_rect(0, 512, 512, 256),
    }
    return buf.getvalue(), uv_rects, swatch_uvs


def _vsub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _vcross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _vdot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _vnorm(v):
    l = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]) or 1.0
    return (v[0] / l, v[1] / l, v[2] / l)


def _rot_y_around(p, pivot_x: float, pivot_z: float, rad: float):
    """Tilt around Y axis in Quake coordinates (+X forward, +Z up): positive rad tilts top (+Z) forward (+X)."""
    dx = p[0] - pivot_x
    dz = p[2] - pivot_z
    c, s = math.cos(rad), math.sin(rad)
    return (pivot_x + dx * c + dz * s, p[1], pivot_z - dx * s + dz * c)


def _rot_y_normal(n, rad: float):
    c, s = math.cos(rad), math.sin(rad)
    return _vnorm((n[0] * c + n[2] * s, n[1], -n[0] * s + n[2] * c))


class QuakeSurfaceBuilder:
    """Builds a Quake MD3 surface (+X forward, +Y left, +Z up) with exact outward normals."""

    def __init__(self, swatch_uvs: dict[str, tuple[float, float]]):
        self.swatch_uvs = swatch_uvs
        self.verts: list[tuple[float, float, float]] = []
        self.norms: list[tuple[float, float, float]] = []
        self.uvs: list[tuple[float, float]] = []
        self.tris: list[tuple[int, int, int]] = []
        self.part_tags: list[str] = []  # "back" | "papers" | "flap"

    def add_tri(self, p0, p1, p2, n_hint, uv0, uv1, uv2, part: str) -> None:
        g = _vcross(_vsub(p1, p0), _vsub(p2, p0))
        if math.sqrt(_vdot(g, g)) < 1e-9:
            return
        n = _vnorm(n_hint)
        if _vdot(g, n) < 0:
            p1, p2 = p2, p1
            uv1, uv2 = uv2, uv1
        base = len(self.verts)
        for p, uv in ((p0, uv0), (p1, uv1), (p2, uv2)):
            self.verts.append(p)
            self.norms.append(n)
            self.uvs.append(uv)
            self.part_tags.append(part)
        self.tris.append((base, base + 1, base + 2))

    def add_quad_uv(self, bl, br, tr, tl, n_hint, uv_rect: tuple[float, float, float, float], part: str) -> None:
        u0, v0, u1, v1 = uv_rect
        self.add_tri(bl, br, tr, n_hint, (u0, v1), (u1, v1), (u1, v0), part)
        self.add_tri(bl, tr, tl, n_hint, (u0, v1), (u1, v0), (u0, v0), part)

    def add_quad_swatch(self, p0, p1, p2, p3, n_hint, swatch: str, part: str) -> None:
        uv = self.swatch_uvs[swatch]
        self.add_tri(p0, p1, p2, n_hint, uv, uv, uv, part)
        self.add_tri(p0, p2, p3, n_hint, uv, uv, uv, part)

    def add_box(self, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, swatch: str, part: str) -> None:
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        x0, x1 = cx - hx, cx + hx
        y0, y1 = cy - hy, cy + hy
        z0, z1 = cz - hz, cz + hz
        # Front (+X), Back (-X), Left (+Y), Right (-Y), Top (+Z), Bottom (-Z)
        self.add_quad_swatch((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1), (1, 0, 0), swatch, part)
        self.add_quad_swatch((x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (-1, 0, 0), swatch, part)
        self.add_quad_swatch((x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (0, 1, 0), swatch, part)
        self.add_quad_swatch((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), (0, -1, 0), swatch, part)
        self.add_quad_swatch((x1, y0, z1), (x1, y1, z1), (x0, y1, z1), (x0, y0, z1), (0, 0, 1), swatch, part)
        self.add_quad_swatch((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (0, 0, -1), swatch, part)

    def add_extruded_yz(
        self,
        pts_yz: list[tuple[float, float]],
        x0: float,
        x1: float,
        face_swatch: str,
        side_swatch: str,
        part: str,
    ) -> None:
        """Extrude convex polygon in (Y, Z) along X from x0 to x1."""
        uv_f = self.swatch_uvs[face_swatch]
        n = len(pts_yz)
        for i in range(1, n - 1):
            self.add_tri(
                (x1, pts_yz[0][0], pts_yz[0][1]),
                (x1, pts_yz[i][0], pts_yz[i][1]),
                (x1, pts_yz[i + 1][0], pts_yz[i + 1][1]),
                (1, 0, 0),
                uv_f, uv_f, uv_f, part,
            )
            self.add_tri(
                (x0, pts_yz[0][0], pts_yz[0][1]),
                (x0, pts_yz[i + 1][0], pts_yz[i + 1][1]),
                (x0, pts_yz[i][0], pts_yz[i][1]),
                (-1, 0, 0),
                uv_f, uv_f, uv_f, part,
            )
        cy = sum(p[0] for p in pts_yz) / n
        cz = sum(p[1] for p in pts_yz) / n
        for i in range(n):
            a = pts_yz[i]
            b = pts_yz[(i + 1) % n]
            dy, dz = b[0] - a[0], b[1] - a[1]
            # Outward perpendicular in YZ plane relative to centroid
            my, mz = (a[0] + b[0]) * 0.5 - cy, (a[1] + b[1]) * 0.5 - cz
            ny, nz = -dz, dy
            if ny * my + nz * mz < 0:
                ny, nz = -ny, -nz
            self.add_quad_swatch(
                (x0, a[0], a[1]),
                (x0, b[0], b[1]),
                (x1, b[0], b[1]),
                (x1, a[0], a[1]),
                (0, ny, nz),
                side_swatch,
                part,
            )

    def add_front_plate(
        self,
        cy: float,
        cz: float,
        x0: float,
        x1: float,
        w_y: float,
        h_z: float,
        uv_rect: tuple[float, float, float, float],
        frame_swatch: str,
        part: str,
    ) -> None:
        """Add a 3D plate facing +X with textured front face (left=+Y, right=-Y)."""
        y_right = cy - w_y * 0.5
        y_left = cy + w_y * 0.5
        z_bot = cz - h_z * 0.5
        z_top = cz + h_z * 0.5
        # Front textured face (+X)
        self.add_quad_uv(
            (x1, y_left, z_bot),
            (x1, y_right, z_bot),
            (x1, y_right, z_top),
            (x1, y_left, z_top),
            (1, 0, 0),
            uv_rect,
            part,
        )
        # Back & rim sides
        self.add_quad_swatch((x0, y_right, z_bot), (x0, y_left, z_bot), (x0, y_left, z_top), (x0, y_right, z_top), (-1, 0, 0), frame_swatch, part)
        self.add_quad_swatch((x1, y_right, z_top), (x1, y_left, z_top), (x0, y_left, z_top), (x0, y_right, z_top), (0, 0, 1), frame_swatch, part)
        self.add_quad_swatch((x0, y_right, z_bot), (x0, y_left, z_bot), (x1, y_left, z_bot), (x1, y_right, z_bot), (0, 0, -1), frame_swatch, part)
        self.add_quad_swatch((x1, y_left, z_bot), (x0, y_left, z_bot), (x0, y_left, z_top), (x1, y_left, z_top), (0, 1, 0), frame_swatch, part)
        self.add_quad_swatch((x0, y_right, z_bot), (x1, y_right, z_bot), (x1, y_right, z_top), (x0, y_right, z_top), (0, -1, 0), frame_swatch, part)

    def to_md3(
        self,
        model_name: str,
        shader_name: str,
        hinge_x: float,
        hinge_z: float,
        open_deg: float = 24.0,
        paper_slide_z: float = 2.2,
    ) -> dict:
        open_rad = math.radians(open_deg)
        f0_verts = list(self.verts)
        f0_norms = list(self.norms)
        f1_verts = []
        f1_norms = []
        for p, n, tag in zip(self.verts, self.norms, self.part_tags):
            if tag == "flap":
                f1_verts.append(_rot_y_around(p, hinge_x, hinge_z, open_rad))
                f1_norms.append(_rot_y_normal(n, open_rad))
            elif tag == "papers":
                f1_verts.append((p[0], p[1], p[2] + paper_slide_z))
                f1_norms.append(n)
            else:
                f1_verts.append(p)
                f1_norms.append(n)

        # The shapes above are laid out with +Y as the viewer's left. Looking at the front (+X) face in game, +Y is on
        # the viewer's right, so mirror Y here (and reverse the winding) or the lettering reads backwards.
        def mirrored(vecs):
            return [(v[0], -v[1], v[2]) for v in vecs]

        return {
            "name": model_name,
            "frame_names": ["closed", "open"],
            "surfaces": [
                {
                    "name": "babes_folder",
                    "shader": shader_name,
                    "tris": [(a, c, b) for a, b, c in self.tris],
                    "st": self.uvs,
                    "frames": [
                        (mirrored(f0_verts), mirrored(f0_norms)),
                        (mirrored(f1_verts), mirrored(f1_norms)),
                    ],
                }
            ],
        }


# Scale: ~22u wide (-11..+11 in Y), ~18.5u tall (0..18.5 in Z), resting on Z=0
def build_v1_classic(uv_rects, swatch_uvs) -> dict:
    b = QuakeSurfaceBuilder(swatch_uvs)
    # Back plate: Y in [-11, +11], Z in [0, 15.2]
    b.add_extruded_yz(
        [(-10.7, 0.0), (10.7, 0.0), (11.0, 0.3), (11.0, 14.7), (10.5, 15.2), (-10.5, 15.2), (-11.0, 14.7), (-11.0, 0.3)],
        -1.25, -0.40, "gold", "gold_dark", "back"
    )
    # Angled top-left tab (+Y is left!)
    b.add_extruded_yz(
        [(1.4, 15.0), (11.0, 15.0), (10.2, 17.5), (2.4, 17.5)],
        -1.25, -0.40, "gold_hi", "outline", "back"
    )
    b.add_front_plate(6.2, 16.25, -0.40, -0.25, 5.8, 1.8, uv_rects["tab"], "outline", "back")
    # Spine base + top highlight rim
    b.add_box(0.0, 0.0, 0.28, 2.5, 21.8, 0.56, "gold_dark", "back")
    b.add_box(-0.82, -4.6, 15.1, 1.05, 12.2, 0.35, "gold_hi", "back")

    # Inner documents + BMP photo peeking on right (-Y)
    b.add_box(0.05, 2.4, 8.3, 0.30, 14.6, 13.0, "paper_shadow", "papers")
    b.add_box(0.40, -1.5, 8.9, 0.30, 13.2, 13.0, "paper", "papers")
    b.add_front_plate(-4.8, 11.6, 0.56, 0.78, 6.4, 6.4, uv_rects["photo"], "paper_shadow", "papers")

    # Front flap (hinged at x=+1.18, z=0.30)
    b.add_extruded_yz(
        [(-11.0, 0.30), (11.0, 0.30), (11.3, 13.5), (10.7, 14.1), (-10.7, 14.1), (-11.3, 13.5)],
        0.80, 1.56, "gold_front", "outline", "flap"
    )
    b.add_box(1.22, 0.0, 13.9, 0.90, 21.4, 0.45, "gold_hi", "flap")
    b.add_box(1.22, 0.0, 0.52, 22.0 * 0 + 0.90, 22.0, 0.48, "gold_dark", "flap")
    b.add_front_plate(0.0, 7.4, 1.56, 1.84, 16.2, 8.0, uv_rects["v1_label"], "outline", "flap")
    b.add_box(1.70, -8.5, 11.8, 0.28, 2.0, 1.4, "red_sticker", "flap")

    return b.to_md3("progs/babes_folder.md3", "progs/babes_folder_atlas", hinge_x=1.18, hinge_z=0.30)


def build_v2_voxel(uv_rects, swatch_uvs) -> dict:
    b = QuakeSurfaceBuilder(swatch_uvs)
    pal = {
        "o": "outline",
        "H": "gold_hi",
        "M": "gold",
        "S": "voxel_shade",
        "W": "paper",
        "P": "paper_shadow",
        "R": "hot_pink",
    }
    back_map = (
        "  ooooooo           ",
        " oHHHHHHHo          ",
        " oHMMMMMMoooooooooo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oHMMMMMMMMMMMMMMMo ",
        " oSSSSSSSSSSSSSSSSo ",
        "  oooooooooooooooo  ",
    )
    vs = 1.12
    cols = len(back_map[0])
    rows = len(back_map)
    for r, line in enumerate(back_map):
        for c, ch in enumerate(line):
            if ch == " ":
                continue
            # c=0 is left (+Y), c=cols-1 is right (-Y)
            y = (cols / 2.0 - c - 0.5) * vs
            z = (rows - r - 0.5) * vs
            b.add_box(-0.95, y, z, 1.10, vs * 0.99, vs * 0.99, pal[ch], "back")
    b.add_box(0.25, 0.0, vs * 0.5, 2.4, vs * 16, vs * 0.9, "outline", "back")

    paper_map = (
        " WWWWWWWWWWWW ",
        " WPPPPPPPPPPW ",
        " WWWWWWWWWWWW ",
        " WPPPPPPPPPPW ",
        " WWWWWWWWWWWW ",
        " WWWWWWWWWWWW ",
        " WWWWWWWWWWWW ",
    )
    pcols = len(paper_map[0])
    prows = len(paper_map)
    for r, line in enumerate(paper_map):
        for c, ch in enumerate(line):
            if ch == " ":
                continue
            y = 0.8 + (pcols / 2.0 - c - 0.5) * vs
            z = 8.4 + (prows - r - 0.5) * vs
            b.add_box(0.20, y, z, 0.45, vs * 0.98, vs * 0.98, pal[ch], "papers")

    heart_map = (
        " RR RR ",
        "RRRRRRR",
        "RRRRRRR",
        " RRRRR ",
        "  RRR  ",
        "   R   ",
    )
    for r, line in enumerate(heart_map):
        for c, ch in enumerate(line):
            if ch == "R":
                y = -4.8 + (3.0 - c) * 0.64
                z = 15.6 - r * 0.64
                b.add_box(0.45, y, z, 0.62, 0.62, 0.62, "hot_pink", "papers")

    flap_map = (
        " oooooooooooooooooo ",
        "oHHHHHHHHHHHHHHHHHHo",
        "oHMMMMMMMMMMMMMMMMSo",
        "oHMMMMMMMMMMMMMMMMSo",
        "oHMMMMMMMMMMMMMMMMSo",
        "oHMMMMMMMMMMMMMMMMSo",
        "oHMMMMMMMMMMMMMMMMSo",
        "oHMMMMMMMMMMMMMMMMSo",
        "oHMMMMMMMMMMMMMMMMSo",
        "oHMMMMMMMMMMMMMMMMSo",
        "oSSSSSSSSSSSSSSSSSSo",
        " oooooooooooooooooo ",
    )
    fcols = len(flap_map[0])
    frows = len(flap_map)
    for r, line in enumerate(flap_map):
        for c, ch in enumerate(line):
            if ch == " ":
                continue
            y = (fcols / 2.0 - c - 0.5) * vs
            z = 0.25 + (frows - r - 0.5) * vs
            b.add_box(1.20, y, z, 1.08, vs * 0.99, vs * 0.99, pal[ch], "flap")

    b.add_front_plate(0.0, 6.9, 1.74, 2.26, 17.0, 8.2, uv_rects["v2_plaque"], "outline", "flap")
    return b.to_md3("progs/babes_folder_voxel.md3", "progs/babes_folder_atlas", hinge_x=1.20, hinge_z=0.50)


def build_v3_plus(uv_rects, swatch_uvs) -> dict:
    b = QuakeSurfaceBuilder(swatch_uvs)
    b.add_extruded_yz(
        [(-10.8, 0.0), (10.8, 0.0), (11.1, 0.3), (11.1, 14.8), (10.6, 15.3), (-10.6, 15.3), (-11.1, 14.8), (-11.1, 0.3)],
        -1.30, -0.44, "champagne", "hot_pink", "back"
    )
    b.add_extruded_yz(
        [(0.6, 15.1), (11.1, 15.1), (10.3, 17.8), (1.6, 17.8)],
        -1.30, -0.36, "chrome", "navy", "back"
    )
    b.add_front_plate(5.9, 16.45, -0.36, -0.20, 6.0, 1.8, uv_rects["tab"], "navy", "back")
    b.add_box(0.0, 0.0, 0.30, 2.6, 22.0, 0.62, "hot_pink", "back")

    # Inner 3.5" Floppy Disk ("BABES.ZIP") + BMP Photo
    b.add_front_plate(3.3, 11.2, 0.05, 0.46, 8.8, 8.8, uv_rects["floppy"], "navy", "papers")
    b.add_front_plate(-4.4, 11.0, 0.52, 0.76, 7.2, 7.2, uv_rects["photo"], "chrome_hi", "papers")

    # Glossy hot-pink front flap with chrome trim & corner rivets
    b.add_extruded_yz(
        [(-11.1, 0.30), (11.1, 0.30), (11.4, 13.6), (10.8, 14.2), (-10.8, 14.2), (-11.4, 13.6)],
        0.82, 1.64, "hot_pink", "chrome", "flap"
    )
    b.add_box(1.28, 0.0, 13.95, 1.04, 21.6, 0.62, "chrome_hi", "flap")
    for ry in (-9.8, 9.8):
        for rz in (1.7, 12.4):
            b.add_box(1.72, ry, rz, 0.32, 0.90, 0.90, "chrome_hi", "flap")

    b.add_front_plate(0.0, 7.3, 1.64, 1.98, 17.0, 8.2, uv_rects["v3_badge"], "chrome", "flap")
    # 3D pink-chrome heart badge on bottom-right (-Y)
    b.add_box(1.96, -8.2, 2.8, 0.48, 2.2, 1.9, "soft_pink", "flap")
    b.add_box(2.14, -8.2, 2.8, 0.30, 1.2, 1.1, "chrome_hi", "flap")

    return b.to_md3("progs/babes_folder_plus.md3", "progs/babes_folder_atlas", hinge_x=1.22, hinge_z=0.30)


SHADER_TEXT = """// Quake / DarkPlaces shader for Windows 98 BABES FOLDER models
progs/babes_folder_atlas
{
\tcull none
\t{
\t\tmap progs/babes_folder_atlas.png
\t\trgbGen lightingDiffuse
\t}
}
"""


def _md3_bytes(model: dict) -> bytes:
    with tempfile.NamedTemporaryFile(suffix=".md3") as tmp:
        md3lib.write(tmp.name, model)
        return Path(tmp.name).read_bytes()


def build_entries() -> dict[str, bytes]:
    atlas_png, uv_rects, swatch_uvs = build_atlas_png()
    return {
        "progs/babes_folder.md3": _md3_bytes(build_v1_classic(uv_rects, swatch_uvs)),
        "progs/babes_folder_voxel.md3": _md3_bytes(build_v2_voxel(uv_rects, swatch_uvs)),
        "progs/babes_folder_plus.md3": _md3_bytes(build_v3_plus(uv_rects, swatch_uvs)),
        "progs/babes_folder_atlas.png": atlas_png,
        "scripts/babes_folder.shader": SHADER_TEXT.encode("ascii"),
    }


def write_reproducible_pk3(out_pk3: Path, entries: dict[str, bytes]) -> str:
    out_pk3.parent.mkdir(parents=True, exist_ok=True)
    tmp_pk3 = out_pk3.with_suffix(out_pk3.suffix + ".tmp")
    if tmp_pk3.exists():
        tmp_pk3.unlink()

    with zipfile.ZipFile(tmp_pk3, "w") as zf:
        for arcname in sorted(entries):
            data = entries[arcname]
            ext = Path(arcname).suffix.lower()
            zi = zipfile.ZipInfo(arcname, date_time=FIXED_DATE)
            zi.create_system = 3
            zi.external_attr = FILE_ATTR
            if ext in STORE_EXTS:
                zi.compress_type = zipfile.ZIP_STORED
                zf.writestr(zi, data, compress_type=zipfile.ZIP_STORED)
            else:
                zi.compress_type = zipfile.ZIP_DEFLATED
                zf.writestr(zi, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)

    os.replace(tmp_pk3, out_pk3)
    return hashlib.sha256(out_pk3.read_bytes()).hexdigest()


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Build reproducible zz_babesfolder.pk3.")
    ap.add_argument("out_pk3", type=Path, help="Output pk3 path (e.g. pk3cache/zz_babesfolder.pk3)")
    ap.add_argument("--verify-repro", action="store_true", help="Build twice and assert identical SHA-256.")
    args = ap.parse_args(argv)

    entries = build_entries()
    sha = write_reproducible_pk3(args.out_pk3, entries)
    if args.verify_repro:
        with tempfile.TemporaryDirectory() as td:
            p2 = Path(td) / "repro.pk3"
            sha2 = write_reproducible_pk3(p2, build_entries())
            if sha != sha2:
                raise SystemExit(f"Reproducibility check failed: {sha} != {sha2}")
    print(f"Built {args.out_pk3} ({len(entries)} entries, {args.out_pk3.stat().st_size:,} bytes, sha256={sha})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
