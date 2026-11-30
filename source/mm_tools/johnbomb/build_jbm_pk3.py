"""Pack zz_johnbomb.pk3 from build/johnbomb/game (what build_jbm_view.py, build_jbm_world.py and build_jbm_sounds.py
wrote): progs/, scripts/, sound/. Reproducible (AGENTS.md): fixed timestamps and attributes, sorted entries, png and
wav stored, the rest deflated at level 9. --sets keeps only those view sets (the vote winner ships alone).
--effects also (re)writes the John Bomb block of the repo's effectinfo.txt from johnbomb_effectinfo.txt.

python3 build_jbm_pk3.py [--game DIR] [--out FILE] [--sets A,B,C] [--effects]
"""
import argparse
import hashlib
import os
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
BEGIN = "// ---- John Bomb begin"
END = "// ---- John Bomb end"


def merge_effects(path):
    frag = open(os.path.join(HERE, "johnbomb_effectinfo.txt"), encoding="utf-8").read().strip("\n") + "\n"
    s = open(path, encoding="utf-8", errors="surrogateescape", newline="").read()
    nl = "\r\n" if "\r\n" in s else "\n"
    s = s.replace("\r\n", "\n")
    if BEGIN in s:
        a = s.index(BEGIN)
        b = s.index(END, a) + len(END)
        b = s.index("\n", b) + 1 if "\n" in s[b:] else len(s)
        s = s[:a] + frag + s[b:]
    else:
        s = s.rstrip("\n") + "\n\n" + frag
    open(path, "w", encoding="utf-8", errors="surrogateescape", newline="").write(s.replace("\n", nl))
    print("effects merged into", path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--game", default=os.path.join(REPO, "build", "johnbomb", "game"))
    ap.add_argument("--out", default=os.path.join(REPO, "build", "johnbomb", "zz_johnbomb.pk3"))
    ap.add_argument("--sets", default="C")
    ap.add_argument("--effects", action="store_true")
    args = ap.parse_args()
    if args.effects:
        merge_effects(os.path.join(REPO, "effectinfo.txt"))
    keep = [s.strip().lower() for s in args.sets.split(",") if s.strip()]
    names = []
    for root, _, files in os.walk(args.game):
        for f in files:
            rel = os.path.relpath(os.path.join(root, f), args.game).replace(os.sep, "/")
            if not rel.startswith(("progs/", "scripts/", "sound/")):
                continue
            base = rel.split("/")[-1]
            for tag in ("jbvm_", "v_johnbomb_", "johnbombvm_"):
                if base.startswith(tag) and base[len(tag)] not in keep:
                    break
            else:
                names.append(rel)
    names.sort()
    tmp = args.out + ".tmp"
    with zipfile.ZipFile(tmp, "w") as z:
        for n in names:
            zi = zipfile.ZipInfo(n, date_time=(1980, 1, 1, 0, 0, 0))
            zi.external_attr = 0o644 << 16
            zi.create_system = 3
            data = open(os.path.join(args.game, n), "rb").read()
            if n.endswith((".png", ".wav")):
                zi.compress_type = zipfile.ZIP_STORED
                z.writestr(zi, data)
            else:
                zi.compress_type = zipfile.ZIP_DEFLATED
                z.writestr(zi, data, compresslevel=9)
    os.replace(tmp, args.out)
    h = hashlib.sha256(open(args.out, "rb").read()).hexdigest()
    print("%s: %d files, %.1f MB, sha256 %s" % (args.out, len(names), os.path.getsize(args.out) / 1e6, h))


if __name__ == "__main__":
    main()
