#!/usr/bin/env python3
"""Idempotently apply the Bakersfield Downtown (`maps/bakersfielddowntown.bsp`)
entity placement audit to Lump 0 without touching brush geometry, PVS, or `.lit`.

Changes applied deterministically & idempotently:
  1. Strip removed `item_powerup_foreloco` entities.
  2. Relocate all 6 `misc_eric_cannon` placements from downtown streets/plazas
     to 8 verified perimeter edge-of-map positions facing inward with full sky
     clearance and 64u+ walk-around clearance.
  3. Fix all ground vehicles (`misc_vehicle_*`, `misc_gokart_*`):
     - Remove cars trapped inside buildings (`coupe` in Padre Garage north wall,
       `gtcar` inside Dagny's Coffee shop).
     - Remove sideways/diagonal cars & school bus blocking 20th St / H St and
       vehicles parked in intersections (`van` in H & 20th, `gokart_6` in
       Dagny's Alley & 21st).
     - Park cars neatly inside Padre Parking Garage decks (L1, L2, L3), the open
       SW Post Office lot, and parallel along wide curb bays clear of kart pads
       and intersections. (Preserves rooftop `misc_vehicle_johnbird` x2 and
       disabled `misc_traffic_car` x2.)
  4. Relocate all 37 on-road `item_*` entities (plus 14 on-road/embedded
     `weapon_*` entities) cleanly off street lanes and intersections onto
     verified flat sidewalks, plazas, and interiors (>= 6 ft road margin for
     `item_armor2` so its auto-spawned `item_jetpack` stays off the street).
  5. Place classic Quake powerups, Red Armor, and Megahealth deep inside
     verified, two-way walkable building interiors (Fox Stage/Pit/Mezzanine,
     Nile Auditorium/Balcony, Padre Lobby/Floor 2/4/6, Padre Garage L4/L5,
     Dagny's Floor 2 LAN Loft & Room 13, Sandrini's Basement, Jerry's Pizza,
     Guthrie's Ground & Basement).

Usage:
  python -I source/mm_tools/patch_bakersfielddowntown_audit.py [path/to/bakersfielddowntown.bsp] [--check-idempotent]
"""
from __future__ import annotations

import argparse
import hashlib
import os
import re
import struct
from pathlib import Path

HERE = Path(__file__).resolve().parent
MOD = HERE.parent.parent
DEFAULT_BSP = MOD / "maps" / "bakersfielddowntown.bsp"

AUDIT_TAG = "_bq_audit"

# 8 perimeter edge-of-map Eric Deason Cannons (all verified clear sky, 64u+ hull, inward aim)
EDGE_ERIC_CANNONS: list[tuple[int, int, int, int]] = [
    (-13884, 1572, 6, 346),    # W-NW edge (W of G & 20th, clear of NW Rocket Rider)
    (-8220, 6516, 6, 285),     # N edge (N of Fox / 21st)
    (348, 6564, 6, 225),       # NE corner (Chester & 21st)
    (1164, 2124, 6, 198),      # E edge N (E of Chester & 20th)
    (1164, -1956, 6, 168),     # E edge S (E of Chester & 19th)
    (276, -7200, 6, 134),      # SE corner (Chester & 18th)
    (-3900, -7164, 0, 110),    # S edge (18th between Eye & Chester)
    (-13920, -6048, 6, 37),    # SW corner (Post Office corner, G & 18th)
]

# Audited ground vehicles & go-karts (replaces all ground misc_vehicle_* & misc_gokart_*)
# Note: misc_vehicle_johnbird (rooftops) and misc_traffic_car (QC-disabled) are preserved.
AUDITED_VEHICLES: list[tuple[str, int, int, int, int]] = [
    # Inside Padre Parking Garage decks L1, L2, L3 (verified blk=0/9, clear exits)
    ("misc_vehicle_sedan", -7260, -5580, 8, 0),      # Padre Garage L1 bay
    ("misc_vehicle_coupe", -7020, -5580, 136, 0),    # Padre Garage L2 bay (was stuck in L1 wall)
    ("misc_vehicle_van", -7008, -5600, 265, 0),      # Padre Garage L3 bay (was blocking Eye St)
    # Open Post Office SW Lot (G & 18th)
    ("misc_vehicle_schoolbus", -13500, -5340, 8, 90),  # Was sideways blocking 20th St
    # Clean parallel curb parking (facing with traffic, blk=0/9, far from intersections/kart pads)
    ("misc_vehicle_sedan", -9540, 2028, 2, 180),     # 20th St N-curb W of H (was sideways yaw=220)
    ("misc_vehicle_coupe", -7020, 6156, 2, 180),     # 21st St N-curb H-Eye (was sideways on 20th)
    ("misc_vehicle_sedan", -11100, -2460, 2, 0),     # 19th St S-curb near Nile (was sideways on 20th)
    ("misc_vehicle_truck", -8484, 2940, 2, 90),      # H St E-curb N of 20th
    ("misc_vehicle_van", -2580, 2004, 2, 180),       # 20th St N-curb Eye-Chester (was in H&20th intersection)
    ("misc_vehicle_van", -468, 3300, 2, 270),        # Chester Ave W-curb N of 20th (was nose-into-curb on H)
    ("misc_vehicle_gtcar", -7140, -6660, 2, 0),      # 18th St S-curb E of H
    ("misc_vehicle_gtcar", 108, 900, 2, 90),         # Chester Ave E-curb S of 20th (was inside Dagny's)
    # Go-karts aligned cleanly along curbs, out of intersections
    ("misc_gokart_1", -9516, 1692, 2, 0),            # 20th St S-curb near Fox
    ("misc_gokart_2", -4320, -720, 2, 90),           # Eye St E-curb
    ("misc_gokart_3", 120, -1140, 2, 90),            # Chester Ave E-curb
    ("misc_gokart_4", -9360, -6660, 2, 0),           # 18th St S-curb
    ("misc_gokart_5", -11520, -2100, 2, 0),          # 19th St N-curb
    ("misc_gokart_6", -2580, 5796, 2, 0),            # 21st St S-curb Eye-Chester (was in Dagny's Alley&21st)
]

GROUND_VEHICLE_CLASSES = {
    "misc_vehicle_sedan",
    "misc_vehicle_van",
    "misc_vehicle_coupe",
    "misc_vehicle_gtcar",
    "misc_vehicle_truck",
    "misc_vehicle_schoolbus",
    "misc_vehicle_hdtruck",
    "misc_vehicle_golfcart",
    "misc_vehicle_tuktuk",
    "misc_gokart_1",
    "misc_gokart_2",
    "misc_gokart_3",
    "misc_gokart_4",
    "misc_gokart_5",
    "misc_gokart_6",
}

# Verified off-road relocations for all on-road / embedded BSP items & weapons
# Key: (classname, old_origin_str) -> new_origin_str
ITEM_RELOCATIONS: dict[tuple[str, str], str] = {
    ("weapon_lightning", "-9453 -5318 8"): "-9390 -5366 8",
    ("weapon_grenadelauncher", "-12714 4440 26"): "-12474 4440 8",
    ("item_armor2", "-8842 -6634 26"): "-9058 -7008 8",
    ("item_armor2", "-8664 1890 26"): "-9071 1483 8",
    ("item_armor2", "-4400 -2404 26"): "-4112 -2692 8",
    ("item_armor2", "-4400 5936 26"): "-3976 6360 8",
    ("item_armor2", "-444 -2430 26"): "-682 -2668 8",
    ("item_armor2", "84 5910 26"): "336 6346 8",
    ("item_health", "672 1968 2"): "756 2113 8",
    ("item_health", "-13260 5844 2"): "-13140 5636 8",
    ("item_health", "-13260 -6210 26"): "-13200 -6106 8",
    ("item_health", "-6384 -4488 2"): "-6334 -4673 8",
    ("item_health", "-10524 -246 2"): "-10371 -399 8",
    ("item_health", "-8304 6240 26"): "-8244 6344 8",
    ("item_health", "672 -6348 2"): "728 -6139 8",
    ("item_health", "-5424 -6714 26"): "-5484 -6818 8",
    ("item_health", "-2184 6216 26"): "-2124 6320 8",
    ("item_rockets", "-1704 1650 2"): "-1754 1465 8",
    ("item_rockets", "-11004 5886 2"): "-11060 5677 8",
    ("item_rockets", "-6384 5838 2"): "-6384 5622 8",
    ("item_rockets", "-1224 -6642 2"): "-1224 -6114 8",
    ("item_rockets", "-4092 4062 2"): "-4061 4178 8",
    ("item_shells", "-8418 -3600 26"): "-8298 -3600 8",
    ("item_shells", "-11484 -6690 26"): "-11544 -6794 8",
    ("item_shells", "-13260 -4422 2"): "-13320 -4526 8",
    ("item_cells", "672 -4536 2"): "728 -4327 8",
    ("item_cells", "-4632 -4080 2"): "-4817 -4030 8",
    ("item_spikes", "-3624 -6642 2"): "-3680 -6851 8",
    ("item_spikes", "-4944 -294 2"): "-4825 -413 8",
    ("weapon_supershotgun", "-2184 -318 2"): "-1963 -97 2",
    ("weapon_nailgun", "-4632 -5616 2"): "-4817 -5566 8",
    ("weapon_nailgun", "-6654 -1440 2"): "-6758 -1380 8",
    ("weapon_supernailgun", "-1704 -2676 8"): "-1692 -2630 8",
    ("item_armor1", "-12702 1068 2"): "-12510 1068 8",
    ("item_jetpack", "-8950 -5850 12"): "-8200 -5980 8",
    ("item_jetpack", "-4250 620 12"): "-4154 620 8",
    ("item_armor2", "-12740 5936 26"): "-12241 5648 8",
    ("item_armor2", "-12740 1924 26"): "-12401 2263 8",
    ("item_armor2", "-12740 -2404 26"): "-12485 -2659 8",
    ("item_armor2", "-12982 -6634 26"): "-12483 -6922 8",
    ("item_armor2", "-10524 -2400 2"): "-10656 -2629 8",
    ("item_armor2", "-150 1860 26"): "349 1572 8",
    ("item_armor2", "-180 -6264 26"): "340 -5964 8",
    ("weapon_supernailgun", "-12924 5796 2"): "-13020 5630 8",
    ("weapon_supershotgun", "-7716 5964 2"): "-7803 5639 8",
    ("weapon_nailgun", "-5280 5964 2"): "-5367 5639 8",
    ("weapon_supernailgun", "-3000 5964 2"): "-3000 6324 8",
    ("weapon_supershotgun", "-12924 -6156 2"): "-13295 -6057 8",
    ("weapon_supershotgun", "-4590 -2430 26"): "-4828 -2668 8",
    ("weapon_supershotgun", "240 -6876 2"): "310 -6857 8",
    ("weapon_supershotgun", "-8844 108 26"): "-9036 108 8",
    ("weapon_nailgun", "-12714 2676 26"): "-12474 2676 8",
}

# Deep-indoor powerups, Red Armors, and Megahealths (all verified hull1=-1, >= 6/8 clear, 2-way reachable)
# Format: (classname, x, y, z, extra_kv)
INDOOR_POWERUPS: list[tuple[str, int, int, int, dict[str, str]]] = [
    # Quad Damage (4 deep landmark rooms)
    ("item_artifact_super_damage", -10296, 4188, 48, {}),   # Fox Theater Deep Stage
    ("item_artifact_super_damage", -11050, -3384, 8, {}),   # Nile Theater Deep Auditorium
    ("item_artifact_super_damage", -9648, -5304, 800, {}),  # Padre Hotel Floor 6 Penthouse
    ("item_artifact_super_damage", -3096, 540, -129, {}),   # Sandrini's Deep Basement Back Room
    # Pentagram of Protection (2 deep rooms)
    ("item_artifact_invulnerability", -9588, -5424, 8, {}),    # Padre Hotel Deep Ground Lobby
    ("item_artifact_invulnerability", -1692, -4092, -142, {}), # Guthrie's Alley Cat Deep Basement
    # Time Dilation Rune (3 deep rooms)
    ("item_artifact_timerune", -5797, 2751, 176, {}),       # Dagny's Floor 2 Mesh Cowork LAN Loft
    ("item_artifact_timerune", -9984, -5496, 512, {}),      # Padre Hotel Floor 4 Suite
    ("item_artifact_timerune", -1236, -6024, 8, {}),        # Jerry's Pizza Deep Interior
    # Red Armor (3 additional deep indoor spots; Fox Mezzanine already has 1)
    ("item_armorInv", -9264, -5832, 200, {}),               # Padre Hotel Floor 2 Lounge
    ("item_armorInv", -7092, -5472, 393, {}),               # Padre Garage Level 4 Indoor Deck
    ("item_armorInv", -6050, 2760, 176, {}),                # Dagny's Room 13 VIP Admin Office
    # Megahealth (4 additional deep indoor spots; Fox Belfry/Roof already has 1)
    ("item_health", -10068, 3804, -40, {"spawnflags": "2"}),  # Fox Orchestra Pit
    ("item_health", -10680, -3012, 170, {"spawnflags": "2"}), # Nile Theater Balcony
    ("item_health", -7008, -5600, 522, {"spawnflags": "2"}),  # Padre Garage Level 5 Indoor Deck
    ("item_health", -3525, 308, -130, {"spawnflags": "2"}),   # Sandrini's Deep Basement Pool Room
]


def _fmt_ent(kv: dict[str, str]) -> str:
    return "{\n" + "".join(f'"{k}" "{v}"\n' for k, v in kv.items()) + "}"


def _replace_kv_line(block: str, key: str, val: str) -> str:
    pat = re.compile(rf'("{re.escape(key)}"\s+")[^"]*(")')
    if pat.search(block):
        return pat.sub(rf"\g<1>{val}\g<2>", block, count=1)
    return block[:-1] + f'"{key}" "{val}"\n}}'


def patch_bsp(bsp_path: Path) -> tuple[str, dict[str, int]]:
    raw = bsp_path.read_bytes()
    magic = raw[:4]
    if magic not in (b"BSP2", b"2PSB") and struct.unpack("<i", magic)[0] != 29:
        raise ValueError(f"Unexpected BSP header in {bsp_path}: {magic!r}")

    lumps = [struct.unpack("<2i", raw[4 + 8 * i : 12 + 8 * i]) for i in range(15)]
    lump_blobs = [raw[o : o + n] for (o, n) in lumps]

    ent_txt = lump_blobs[0].rstrip(b"\x00").decode("latin1")
    kv_pat = re.compile(r'"([^"]+)"\s+"([^"]*)"')

    kept: list[str] = []
    stats = {
        "stripped_foreloco": 0,
        "removed_cannons": 0,
        "removed_vehicles": 0,
        "removed_audit_pu": 0,
        "relocated_items": 0,
        "added_cannons": 0,
        "added_vehicles": 0,
        "added_powerups": 0,
    }

    for m in re.finditer(r"\{([^}]*)\}", ent_txt):
        block = m.group(0)
        kv = dict(kv_pat.findall(m.group(1)))
        cn = kv.get("classname", "")

        if cn == "item_powerup_foreloco":
            stats["stripped_foreloco"] += 1
            continue
        if cn == "misc_eric_cannon":
            stats["removed_cannons"] += 1
            continue
        if cn in GROUND_VEHICLE_CLASSES:
            stats["removed_vehicles"] += 1
            continue
        if kv.get(AUDIT_TAG) == "1":
            stats["removed_audit_pu"] += 1
            continue

        orig = kv.get("origin", "")
        if (cn, orig) in ITEM_RELOCATIONS:
            block = _replace_kv_line(block, "origin", ITEM_RELOCATIONS[(cn, orig)])
            stats["relocated_items"] += 1

        kept.append(block)

    for ox, oy, oz, yaw in EDGE_ERIC_CANNONS:
        kept.append(_fmt_ent({
            "classname": "misc_eric_cannon",
            "origin": f"{ox} {oy} {oz}",
            "angle": str(yaw),
        }))
        stats["added_cannons"] += 1

    for cn, ox, oy, oz, yaw in AUDITED_VEHICLES:
        kept.append(_fmt_ent({
            "classname": cn,
            "origin": f"{ox} {oy} {oz}",
            "angles": f"0 {yaw} 0",
        }))
        stats["added_vehicles"] += 1

    for cn, ox, oy, oz, extra in INDOOR_POWERUPS:
        ent = {
            "classname": cn,
            "origin": f"{ox} {oy} {oz}",
            AUDIT_TAG: "1",
        }
        ent.update(extra)
        kept.append(_fmt_ent(ent))
        stats["added_powerups"] += 1

    lump_blobs[0] = ("\n".join(kept) + "\n\x00").encode("latin1")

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
    for idx, (ofs, length) in enumerate(new_dir):
        struct.pack_into("<2i", out, 4 + 8 * idx, ofs, length)

    out_bytes = bytes(out)
    tmp_path = bsp_path.with_suffix(bsp_path.suffix + ".tmp")
    tmp_path.write_bytes(out_bytes)
    os.replace(tmp_path, bsp_path)

    sha = hashlib.sha256(out_bytes).hexdigest()
    print(
        f"Audited {bsp_path.name}: "
        f"-{stats['stripped_foreloco']} foreloco, "
        f"cannons {stats['removed_cannons']}->{stats['added_cannons']}, "
        f"vehicles {stats['removed_vehicles']}->{stats['added_vehicles']}, "
        f"relocated {stats['relocated_items']} items, "
        f"+{stats['added_powerups']} deep indoor powerups "
        f"({len(out_bytes):,} B, sha256={sha})"
    )
    return sha, stats


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Apply bakersfielddowntown.bsp item/vehicle/cannon audit")
    ap.add_argument("bsp_path", nargs="?", type=Path, default=DEFAULT_BSP, help="Target BSP path")
    ap.add_argument(
        "--check-idempotent",
        action="store_true",
        help="Run patch a second time and assert identical SHA-256.",
    )
    args = ap.parse_args(argv)

    bsp_path = args.bsp_path.resolve()
    if not bsp_path.is_file():
        raise FileNotFoundError(f"BSP not found: {bsp_path}")

    sha1, _ = patch_bsp(bsp_path)
    if args.check_idempotent:
        sha2, s2 = patch_bsp(bsp_path)
        if sha1 != sha2:
            raise RuntimeError(f"Idempotency check FAILED: {sha1} != {sha2} ({s2})")
        print(f"Idempotency PASSED: byte-identical sha256={sha2}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
