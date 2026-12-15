"""Builds zz_vmhalf.pk3: the per-frame gun view-model skins at half resolution on each axis.

    python -I source/mm_tools/build_vmhalf_pk3.py <bakersfield.pk3> <zz_cyrax.pk3> <zz_johnbomb.pk3> <zz_kyle.pk3> \
        <zz_netsend_disk.pk3> <output pk3>

Why: nine fun-gun view models animate by swapping skins, one full-size PNG per animation frame (John Bomb 256,
Milky 248, NetSend 239, Rob drone 224, Kyle 150, Pickle 120, Dookie 114, Green Jar 112, Cyrax 68). Every player
gets every fun gun on every map, so all of them are precached by every map load: about 1 GB of textures on
practice (docs/loadtime-regression-2026-12-15.md). Half resolution on each axis keeps every frame (the animations stay
as smooth) and cuts that to a quarter. The MD3 texture coordinates are normalized, so the models need no change.

What it does: for each skin family below, takes the file from the highest-priority input pack (inputs are ranked
like the engine ranks pk3s in one gamedir: sorted by file name, later wins), shrinks it with Lanczos on
premultiplied alpha (so transparent edges get no dark fringe) and stores it under the same name. zz_vmhalf sorts
after every input pack, so its copies win. The builder stops if a family's frame count changes, so a changed
source pack cannot silently ship a partial set.

Reproducible: entries are sorted, dated 1980-01-01, with fixed attributes and stored (PNGs are already
compressed); PNGs are written with a fixed compress level and no metadata. Pin Pillow (the workflow does).
"""
import argparse
import io
import re
import sys
import zipfile
from pathlib import Path

from PIL import Image

# skin-name prefix in progs/ -> expected number of frames
FAMILIES = {
    "jbvm_c_": 270,         # John Bomb (zz_johnbomb.pk3, pinned)
    "mvm_a_": 96,           # Milky (bakersfield.pk3)
    "mvm_b_": 96,
    "mvm_f_": 56,
    "ndvm_": 239,           # NetSend (zz_netsend_disk.pk3, pinned)
    "rh_drone_vm_": 112,    # Rob drone (bakersfield.pk3)
    "rh_drone_head_": 112,
    "kvm_": 150,            # Kyle (zz_kyle.pk3)
    "pvm_": 120,            # Pickle (bakersfield.pk3)
    "dvm_": 114,            # Dookie (bakersfield.pk3)
    "gjvm_": 112,           # Green Jar (bakersfield.pk3)
    "cyrax_vm_": 68,        # Cyrax (zz_cyrax.pk3)
}
NAME = re.compile(r"^progs/(" + "|".join(sorted(FAMILIES, key=len, reverse=True)) + r")\d+\.png$")
FIXED_DATE = (1980, 1, 1, 0, 0, 0)
FILE_ATTR = 0o100644 << 16


def half(data):
    with Image.open(io.BytesIO(data)) as im:
        im = im.convert("RGBA")
        size = (max(1, (im.width + 1) // 2), max(1, (im.height + 1) // 2))
        # resize on premultiplied alpha, so fully transparent texels do not bleed their colour into the edges
        small = im.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA")
    out = io.BytesIO()
    small.save(out, "PNG", compress_level=9)
    return out.getvalue()


def build(inputs, output):
    winners = {}
    for pack in sorted(inputs, key=lambda p: p.name.lower()):
        with zipfile.ZipFile(pack) as z:
            for name in z.namelist():
                if NAME.match(name):
                    winners[name] = pack
    counts = {f: 0 for f in FAMILIES}
    for name in winners:
        counts[NAME.match(name).group(1)] += 1
    bad = {f: (counts[f], n) for f, n in FAMILIES.items() if counts[f] != n}
    if bad:
        sys.exit("frame counts changed (found, expected): %s; update FAMILIES after checking the source packs" % bad)

    opened = {}
    entries = []
    for name in sorted(winners):
        pack = winners[name]
        if pack not in opened:
            opened[pack] = zipfile.ZipFile(pack)
        entries.append((name, half(opened[pack].read(name))))
    for z in opened.values():
        z.close()

    with zipfile.ZipFile(output, "w") as archive:
        for name, data in entries:
            info = zipfile.ZipInfo(name, date_time=FIXED_DATE)
            info.create_system = 3
            info.external_attr = FILE_ATTR
            info.compress_type = zipfile.ZIP_STORED
            archive.writestr(info, data)
    print(f"{output}: {len(entries)} half-resolution view-model skins")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("packs", type=Path, nargs="+", help="source pk3s, then the output pk3")
    options = parser.parse_args()
    if len(options.packs) < 2:
        parser.error("need at least one source pk3 and the output pk3")
    build(options.packs[:-1], options.packs[-1])
