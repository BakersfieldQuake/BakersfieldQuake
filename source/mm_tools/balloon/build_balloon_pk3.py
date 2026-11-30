#!/usr/bin/env python3
"""Build the reproducible BakersfieldQuake overlay package: zz_balloon.pk3.

Never touches bakersfield.pk3 or quake15/q15.pk3!
Generates:
  - progs/firstplace_balloon.md3   (giant 3D teardrop parade balloon with hanging crown)
  - progs/firstplace_balloon.png   (512x512 bright gold/crimson striped texture + bold "FIRST PLACE" band)
  - progs/firstplace_tether.md3    (vertical ribbon tether segment)
  - progs/firstplace_tether.png    (64x128 bright gold/red striped tether texture)
  - scripts/balloon.shader         (fullbright nomipmaps shader)

Usage:
  python -I source/mm_tools/balloon/build_balloon_pk3.py [out_pk3] [--verify-repro]
"""
from __future__ import annotations

import argparse
import hashlib
import math
import sys
import tempfile
import zipfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
MM_TOOLS = HERE.parent
REPO_ROOT = MM_TOOLS.parent.parent

if str(MM_TOOLS) not in sys.path:
    sys.path.insert(0, str(MM_TOOLS))

import md3lib  # noqa: E402

FIXED_DATE = (1980, 1, 1, 0, 0, 0)
FILE_ATTR = 0o100644 << 16
STORE_EXTS = {".png", ".jpg", ".jpeg", ".ogg"}


def _load_bold_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        MM_TOOLS / "menufont" / "assets" / "DroidSans-Bold.ttf",
        Path("C:/Windows/Fonts/arialbd.ttf"),
        Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"),
        Path("/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"),
    ]
    for c in candidates:
        if c.is_file():
            return ImageFont.truetype(str(c), size)
    return ImageFont.load_default()


def build_balloon_texture() -> bytes:
    w, h = 512, 512
    img = Image.new("RGBA", (w, h), (255, 205, 25, 255))
    draw = ImageDraw.Draw(img)

    # 12 alternating bright gold & crimson vertical parade gores across U (0..512)
    n_stripes = 12
    sw = w / n_stripes
    for i in range(n_stripes):
        x0 = int(round(i * sw))
        x1 = int(round((i + 1) * sw))
        col = (255, 212, 32, 255) if (i % 2 == 0) else (228, 34, 28, 255)
        draw.rectangle([x0, 0, x1, h], fill=col)

    # Subtle vertical gore seam lines
    for i in range(n_stripes):
        x = int(round(i * sw))
        draw.line([(x, 0), (x, h)], fill=(60, 18, 8, 255), width=2)

    # Top crown & bottom cone accents
    draw.rectangle([0, 0, w, 58], fill=(255, 240, 120, 255))
    draw.rectangle([0, h - 78, w, h], fill=(175, 26, 22, 255))

    # Crisp white equatorial banner band with dark borders for "FIRST PLACE"
    band_y0, band_y1 = 178, 304
    draw.rectangle([0, band_y0 - 8, w, band_y1 + 8], fill=(24, 14, 10, 255))
    draw.rectangle([0, band_y0, w, band_y1], fill=(252, 250, 240, 255))
    draw.rectangle([0, band_y0 + 6, w, band_y0 + 12], fill=(235, 168, 18, 255))
    draw.rectangle([0, band_y1 - 12, w, band_y1 - 6], fill=(235, 168, 18, 255))

    # Draw "FIRST PLACE" twice around the 360-degree equator (each half = 256px)
    font = _load_bold_font(38)
    label = "FIRST PLACE"
    bbox = draw.textbbox((0, 0), label, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    ty = (band_y0 + band_y1) // 2 - th // 2 - bbox[1]

    for half_x in (128, 384):
        tx = half_x - tw // 2
        for ox, oy in ((-2, -2), (2, -2), (-2, 2), (2, 2), (0, 3)):
            draw.text((tx + ox, ty + oy), label, font=font, fill=(255, 195, 25, 255))
        draw.text((tx, ty), label, font=font, fill=(18, 14, 18, 255))

    import io
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def build_tether_texture() -> bytes:
    w, h = 64, 128
    img = Image.new("RGBA", (w, h), (255, 220, 60, 255))
    draw = ImageDraw.Draw(img)
    for y in range(0, h, 32):
        draw.rectangle([0, y, w, y + 16], fill=(255, 232, 95, 255))
        draw.rectangle([0, y + 16, w, y + 32], fill=(230, 48, 32, 255))
    draw.rectangle([0, 0, 8, h], fill=(40, 18, 10, 255))
    draw.rectangle([w - 8, 0, w, h], fill=(40, 18, 10, 255))
    import io
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True)
    return buf.getvalue()


def build_balloon_md3(out_path: Path) -> bytes:
    # Parametric teardrop parade balloon centered around z = 0 (-105..+105, radius ~76)
    rings = 16
    segs = 24
    verts = []
    norms = []
    st = []

    for r in range(rings + 1):
        v = r / rings  # 0 (top pole) .. 1 (bottom neck)
        phi = v * math.pi
        # Slight teardrop silhouette: full rounded bulb on top, gentle taper to basket neck at bottom
        taper = 1.0 - 0.28 * (v ** 2.2)
        rad = 76.0 * math.sin(phi) * taper
        z = 104.0 * math.cos(phi)
        if r == 0:
            rad = 0.0
            z = 104.0
        elif r == rings:
            rad = 14.0
            z = -104.0

        for s in range(segs + 1):
            u = s / segs
            theta = u * 2.0 * math.pi
            cx = math.cos(theta)
            sy = math.sin(theta)
            x = rad * cx
            y = rad * sy
            nx = cx * math.sin(phi)
            ny = sy * math.sin(phi)
            nz = math.cos(phi)
            l = math.sqrt(nx * nx + ny * ny + nz * nz) or 1.0
            verts.append((x, y, z))
            norms.append((nx / l, ny / l, nz / l))
            st.append((u, v))

    tris = []
    stride = segs + 1
    for r in range(rings):
        for s in range(segs):
            i0 = r * stride + s
            i1 = i0 + 1
            i2 = (r + 1) * stride + s
            i3 = i2 + 1
            tris.append((i0, i2, i1))
            tris.append((i1, i2, i3))

    model = {
        "name": "progs/firstplace_balloon.md3",
        "frame_names": ["idle"],
        "surfaces": [{
            "name": "balloon",
            "shader": "progs/firstplace_balloon",
            "tris": tris,
            "st": st,
            "frames": [(verts, norms)],
        }],
    }
    md3lib.write(str(out_path), model)
    return out_path.read_bytes()


def build_tether_md3(out_path: Path) -> bytes:
    # Crossed vertical ribbon planes (3.2u wide, 96u tall, centered on Z=0) visible from any angle
    hw = 2.6
    hh = 48.0
    verts = []
    norms = []
    st = []
    tris = []

    planes = [
        ((-hw, 0, -hh), (hw, 0, -hh), (hw, 0, hh), (-hw, 0, hh), (0, 1, 0)),
        ((0, -hw, -hh), (0, hw, -hh), (0, hw, hh), (0, -hw, hh), (1, 0, 0)),
    ]
    for p0, p1, p2, p3, n in planes:
        base = len(verts)
        verts.extend([p0, p1, p2, p3])
        norms.extend([n, n, n, n])
        st.extend([(0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)])
        tris.append((base, base + 1, base + 2))
        tris.append((base, base + 2, base + 3))

    model = {
        "name": "progs/firstplace_tether.md3",
        "frame_names": ["idle"],
        "surfaces": [{
            "name": "tether",
            "shader": "progs/firstplace_tether",
            "tris": tris,
            "st": st,
            "frames": [(verts, norms)],
        }],
    }
    md3lib.write(str(out_path), model)
    return out_path.read_bytes()


def build_shader_text() -> str:
    return (
        "// Generated by source/mm_tools/balloon/build_balloon_pk3.py\n"
        "progs/firstplace_balloon\n"
        "{\n"
        "\tcull none\n"
        "\tnomipmaps\n"
        "\t{\n"
        "\t\tmap progs/firstplace_balloon.png\n"
        "\t\trgbGen identity\n"
        "\t}\n"
        "}\n"
        "progs/firstplace_tether\n"
        "{\n"
        "\tcull none\n"
        "\tnomipmaps\n"
        "\t{\n"
        "\t\tmap progs/firstplace_tether.png\n"
        "\t\trgbGen identity\n"
        "\t}\n"
        "}\n"
    )


def build_pk3(out_path: Path) -> bytes:
    with tempfile.TemporaryDirectory() as td:
        tdir = Path(td)
        entries = {
            "progs/firstplace_balloon.md3": build_balloon_md3(tdir / "firstplace_balloon.md3"),
            "progs/firstplace_balloon.png": build_balloon_texture(),
            "progs/firstplace_tether.md3": build_tether_md3(tdir / "firstplace_tether.md3"),
            "progs/firstplace_tether.png": build_tether_texture(),
            "scripts/balloon.shader": build_shader_text().encode("utf-8"),
        }

    out_path.parent.mkdir(parents=True, exist_ok=True)
    tmp = out_path.with_suffix(".pk3.tmp")
    with zipfile.ZipFile(tmp, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for name in sorted(entries):
            ext = Path(name).suffix.lower()
            ctype = zipfile.ZIP_STORED if ext in STORE_EXTS else zipfile.ZIP_DEFLATED
            info = zipfile.ZipInfo(name, date_time=FIXED_DATE)
            info.external_attr = FILE_ATTR
            info.create_system = 3
            info.compress_type = ctype
            zf.writestr(info, entries[name])
    tmp.replace(out_path)
    return out_path.read_bytes()


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("out_pk3", type=Path, nargs="?", default=REPO_ROOT / "zz_balloon.pk3")
    ap.add_argument("--verify-repro", action="store_true", help="Build twice and assert identical SHA-256")
    args = ap.parse_args()

    b1 = build_pk3(args.out_pk3)
    h1 = hashlib.sha256(b1).hexdigest()
    if args.verify_repro:
        b2 = build_pk3(args.out_pk3)
        h2 = hashlib.sha256(b2).hexdigest()
        if h1 != h2:
            raise SystemExit(f"Reproducibility check failed: {h1} != {h2}")
    print(f"wrote {args.out_pk3} ({len(b1)} bytes, sha256={h1})")


if __name__ == "__main__":
    main()
