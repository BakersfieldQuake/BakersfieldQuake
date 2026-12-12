#!/usr/bin/env python3
"""Idempotently restore the 173 breakable glass windows (`func_breakable`, style 3)
into Bakersfield Downtown (`maps/bakersfielddowntown.bsp`) without changing
LUMP_VISIBILITY, LUMP_LIGHTING, or `.lit`.

If the target BSP already has `func_breakable` entities (e.g. >= 173), it is
left untouched (byte-identical) unless `--force` is passed.

Usage:
  python -I source/mm_tools/patch_bakersfielddowntown_glass.py [path/to/bakersfielddowntown.bsp] [--check-idempotent]
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import json
import os
import re
import struct
from pathlib import Path

HERE = Path(__file__).resolve().parent
MOD = HERE.parent.parent
DEFAULT_BSP = MOD / "maps" / "bakersfielddowntown.bsp"
DATA_PATH = HERE / "bakersfielddowntown_glass_data.json.gz"


def _fmt_ent(kv: dict[str, str]) -> str:
    return "{\n" + "".join(f'"{k}" "{v}"\n' for k, v in kv.items()) + "}"


def _parse_miptex_map(lump2: bytes) -> dict[str, int]:
    n = struct.unpack_from("<i", lump2, 0)[0]
    offs = struct.unpack_from(f"<{n}i", lump2, 4)
    out: dict[str, int] = {}
    for i, o in enumerate(offs):
        if o >= 0:
            name = lump2[o : o + 16].split(b"\x00", 1)[0].decode("latin1")
            if name not in out:
                out[name] = i
    return out


def _find_neutral_lightofs(lump8: bytes) -> int:
    if len(lump8) < 256:
        return -1
    step = 64
    for ofs in range(0, len(lump8) - 256, step):
        win = lump8[ofs : ofs + 256]
        if min(win) >= 95 and max(win) <= 165:
            return ofs
    for ofs in range(0, len(lump8) - 256, step):
        win = lump8[ofs : ofs + 256]
        if min(win) >= 60 and max(win) <= 200:
            return ofs
    return 0


def patch_bsp(bsp_path: Path) -> tuple[str, int]:
    raw = bsp_path.read_bytes()
    magic = raw[:4]
    if magic != b"BSP2":
        raise ValueError(f"Expected BSP2 header in {bsp_path}, got {magic!r}")

    lumps = [struct.unpack("<2i", raw[4 + 8 * i : 12 + 8 * i]) for i in range(15)]
    lump_blobs = [raw[o : o + n] for (o, n) in lumps]

    ent_txt = lump_blobs[0].rstrip(b"\x00").decode("latin1")
    existing_fb = ent_txt.count('"classname" "func_breakable"')
    if existing_fb >= 173:
        sha = hashlib.sha256(raw).hexdigest()
        print(f"Unchanged {bsp_path}: already has {existing_fb} func_breakable entities (sha256={sha})")
        return sha, 0

    glass_items = json.loads(gzip.decompress(DATA_PATH.read_bytes()).decode("utf-8"))
    mip_map = _parse_miptex_map(lump_blobs[2])
    lightofs = _find_neutral_lightofs(lump_blobs[8])

    # Existing counts in BSP2
    n_planes = len(lump_blobs[1]) // 20
    n_verts = len(lump_blobs[3]) // 12
    n_nodes = len(lump_blobs[5]) // 44
    n_texinfo = len(lump_blobs[6]) // 40
    n_faces = len(lump_blobs[7]) // 28
    n_clips = len(lump_blobs[9]) // 12
    n_leafs = len(lump_blobs[10]) // 44
    n_ms = len(lump_blobs[11]) // 4
    n_edges = len(lump_blobs[12]) // 8
    n_se = len(lump_blobs[13]) // 4
    n_models = len(lump_blobs[14]) // 64

    add_planes = bytearray()
    add_verts = bytearray()
    add_nodes = bytearray()
    add_texinfo = bytearray()
    add_faces = bytearray()
    add_clips = bytearray()
    add_leafs = bytearray()
    add_ms = bytearray()
    add_edges = bytearray()
    add_se = bytearray()
    add_models = bytearray()

    plane_cache: dict[tuple[float, float, float, float, int], int] = {}
    tex_cache: dict[tuple[tuple[float, ...], int, int], int] = {}

    def emit_plane(p: list) -> int:
        key = (float(p[0]), float(p[1]), float(p[2]), float(p[3]), int(p[4]))
        idx = plane_cache.get(key)
        if idx is None:
            idx = n_planes + (len(add_planes) // 20)
            plane_cache[key] = idx
            add_planes.extend(struct.pack("<4fi", *key))
        return idx

    def emit_texinfo(vecs: list[float], texname: str, flags: int) -> int:
        if texname not in mip_map:
            raise KeyError(f"Texture {texname!r} missing from {bsp_path}")
        mi = mip_map[texname]
        vkey = tuple(float(x) for x in vecs)
        key = (vkey, mi, int(flags))
        idx = tex_cache.get(key)
        if idx is None:
            idx = n_texinfo + (len(add_texinfo) // 40)
            tex_cache[key] = idx
            add_texinfo.extend(struct.pack("<8f2i", *vkey, mi, int(flags)))
        return idx

    new_ents: list[str] = []
    for item in glass_items:
        base_face = n_faces + (len(add_faces) // 28)
        base_node = n_nodes + (len(add_nodes) // 44)
        base_leaf = n_leafs + (len(add_leafs) // 44)
        base_clip = n_clips + (len(add_clips) // 12)
        model_idx = n_models + (len(add_models) // 64)

        for fc in item["faces"]:
            pl_idx = emit_plane(fc["plane"])
            ti_idx = emit_texinfo(fc["texvecs"], fc["texname"], fc["texflags"])
            pverts = fc["verts"]
            v_indices: list[int] = []
            for pv in pverts:
                vi = n_verts + (len(add_verts) // 12)
                v_indices.append(vi)
                add_verts.extend(struct.pack("<3f", float(pv[0]), float(pv[1]), float(pv[2])))
            fe_idx = n_se + (len(add_se) // 4)
            nv = len(v_indices)
            for i in range(nv):
                ei = n_edges + (len(add_edges) // 8)
                add_edges.extend(struct.pack("<2i", v_indices[i], v_indices[(i + 1) % nv]))
                add_se.extend(struct.pack("<i", ei))
            s0, s1, s2, s3 = [int(x) for x in fc["styles"]]
            add_faces.extend(
                struct.pack(
                    "<5i4Bi",
                    pl_idx,
                    int(fc["side"]),
                    fe_idx,
                    nv,
                    ti_idx,
                    s0,
                    s1,
                    s2,
                    s3,
                    lightofs,
                )
            )

        def map_node_ref(ref: list) -> int:
            kind, idx = ref[0], int(ref[1])
            if kind == "N":
                return base_node + idx
            if kind == "S":
                return -1
            return -(base_leaf + idx + 1)

        for nd in item["nodes"]:
            pl_idx = emit_plane(nd["plane"])
            c0 = map_node_ref(nd["ch"][0])
            c1 = map_node_ref(nd["ch"][1])
            ff = (base_face + int(nd["ff"])) if int(nd["nf"]) > 0 else 0
            add_nodes.extend(
                struct.pack(
                    "<3i6f2i",
                    pl_idx,
                    c0,
                    c1,
                    *[float(x) for x in nd["mins"]],
                    *[float(x) for x in nd["maxs"]],
                    ff,
                    int(nd["nf"]),
                )
            )

        for lf in item["leafs"]:
            fms = n_ms + (len(add_ms) // 4)
            ms_list = lf["ms"]
            for rel_fi in ms_list:
                add_ms.extend(struct.pack("<i", base_face + int(rel_fi)))
            amb = [int(x) for x in lf["amb"]]
            add_leafs.extend(
                struct.pack(
                    "<2i6f2i4B",
                    int(lf["contents"]),
                    -1,
                    *[float(x) for x in lf["mins"]],
                    *[float(x) for x in lf["maxs"]],
                    fms,
                    len(ms_list),
                    amb[0],
                    amb[1],
                    amb[2],
                    amb[3],
                )
            )

        for cn in item["clips"]:
            pl_idx = emit_plane(cn["plane"])
            c0, c1 = [int(c) + base_clip if int(c) >= 0 else int(c) for c in cn["ch"]]
            add_clips.extend(struct.pack("<3i", pl_idx, c0, c1))

        h0 = map_node_ref(item["head"][0])
        h1 = int(item["head"][1]) + base_clip if int(item["head"][1]) >= 0 else int(item["head"][1])
        h2 = int(item["head"][2]) + base_clip if int(item["head"][2]) >= 0 else int(item["head"][2])
        h3 = int(item["head"][3])
        add_models.extend(
            struct.pack(
                "<9f7i",
                *[float(x) for x in item["origin"]],
                *[float(x) for x in item["mins"]],
                *[float(x) for x in item["maxs"]],
                h0,
                h1,
                h2,
                h3,
                int(item["visleafs"]),
                base_face,
                len(item["faces"]),
            )
        )

        kv = dict(item["kv"])
        kv["model"] = f"*{model_idx}"
        new_ents.append(_fmt_ent(kv))

    kept = [m.group(0) for m in re.finditer(r"\{([^}]*)\}", ent_txt)]
    kept.extend(new_ents)
    lump_blobs[0] = ("\n".join(kept) + "\n\x00").encode("latin1")
    lump_blobs[1] += bytes(add_planes)
    lump_blobs[3] += bytes(add_verts)
    lump_blobs[5] += bytes(add_nodes)
    lump_blobs[6] += bytes(add_texinfo)
    lump_blobs[7] += bytes(add_faces)
    lump_blobs[9] += bytes(add_clips)
    lump_blobs[10] += bytes(add_leafs)
    lump_blobs[11] += bytes(add_ms)
    lump_blobs[12] += bytes(add_edges)
    lump_blobs[13] += bytes(add_se)
    lump_blobs[14] += bytes(add_models)

    order = sorted(range(15), key=lambda i: lumps[i][0])
    out = bytearray(4 + 15 * 8)
    out[:4] = magic
    new_dir = [(0, 0)] * 15
    for idx in order:
        while len(out) & 3:
            out.append(0)
        ofs = len(out)
        blob = lump_blobs[idx]
        out.extend(blob)
        new_dir[idx] = (ofs, len(blob))
    for i, (ofs, length) in enumerate(new_dir):
        struct.pack_into("<2i", out, 4 + 8 * i, ofs, length)

    out_bytes = bytes(out)
    tmp_path = bsp_path.with_suffix(bsp_path.suffix + ".tmp")
    tmp_path.write_bytes(out_bytes)
    os.replace(tmp_path, bsp_path)

    sha = hashlib.sha256(out_bytes).hexdigest()
    print(f"Patched {bsp_path}: added {len(new_ents)} func_breakable glass windows ({len(out_bytes):,} B, sha256={sha})")
    return sha, len(new_ents)


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Restore 173 func_breakable glass windows into bakersfielddowntown.bsp")
    ap.add_argument("bsp_path", nargs="?", type=Path, default=DEFAULT_BSP, help="Target BSP path")
    ap.add_argument("--check-idempotent", action="store_true", help="Run a second pass and assert identical SHA-256.")
    args = ap.parse_args(argv)

    bsp_path = args.bsp_path.resolve()
    if not bsp_path.is_file():
        raise FileNotFoundError(f"BSP not found: {bsp_path}")

    sha1, _ = patch_bsp(bsp_path)
    if args.check_idempotent:
        sha2, add2 = patch_bsp(bsp_path)
        if sha1 != sha2 or add2 != 0:
            raise RuntimeError(f"Idempotency check FAILED: sha1={sha1} != sha2={sha2}, add2={add2}")
        print(f"Idempotency PASSED: byte-identical sha256={sha2}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
