"""Assemble the offline review page, including the PNG masters and game preview."""
import argparse
from base64 import b64encode
from io import BytesIO
import json
from pathlib import Path
from zipfile import ZipFile

from PIL import Image

from build_paycheck_pk3 import ART, CLIPS, MODEL, SCALE, artwork, read_frames


def uri(data, fmt="png"):
    return f"data:image/{fmt};base64," + b64encode(data).decode("ascii")


def encode(image, fmt, **kwargs):
    buf = BytesIO()
    image.save(buf, fmt, **kwargs)
    return uri(buf.getvalue(), fmt)


def preview(image, x, y, scale):
    # Align every game frame to the same origin, undo in-game exposure for sRGB.
    corrected = image.point([min(255, (v*100+27)//55) for v in range(256)]*3 + list(range(256)))
    size = 160*scale
    canvas = Image.new("RGBA", (size, size))
    canvas.paste(corrected, ((80+x)*scale, (147-y)*scale))
    canvas.thumbnail((480,480), Image.Resampling.LANCZOS)
    return encode(canvas, "webp", quality=88, method=4)


def build(package, overlay, output):
    frames = read_frames(package)
    masters = []
    for d in range(8):
        tile, _ = artwork(d)
        if d == 1:
            masters.append(uri((ART / "john.png").read_bytes()))
        else:
            masters.append(encode(tile, "png"))
    data = {"masters": masters, "old": [], "game": []}
    with ZipFile(overlay) as archive:
        for index,(x,y,old) in enumerate(frames):
            if index < 160 and index % 20 == 0:
                data["old"].append(preview(old, x, y, 1))
            if index >= 304 and (index-304) % 10 >= 6:
                data["game"].append(preview(old, x, y, 1))
            else:
                image = Image.open(BytesIO(archive.read(f"{MODEL}_{index}.png"))).convert("RGBA")
                assert image.size == (old.width*SCALE, old.height*SCALE)
                data["game"].append(preview(image, x, y, SCALE))
    assert len(data["game"]) == sum(length * 8 for _, length in CLIPS)
    template = Path(__file__).with_name("john.html.in").read_text(encoding="utf8")
    html = template.replace("@SCENE@", uri((ART/"valley.png").read_bytes()))
    # Show the master even in document viewers that disable JavaScript.
    html = html.replace("@HERO@", masters[1])
    data["masters"][1] = ""
    html = html.replace("@DATA@", json.dumps(data, separators=(",", ":")))
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(html, encoding="utf8", newline="\n")
    print(output, output.stat().st_size)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("johnbomb", type=Path)
    parser.add_argument("overlay", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(args.johnbomb, args.overlay, args.output)
