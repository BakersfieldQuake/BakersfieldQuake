# Bakersfield Downtown (`bakersfielddowntown`) Entity & Item Placement Audit

Date: 2026-11-29

## Findings (Before)

1. **Vehicles inside buildings, sideways across streets, or in intersections:**
   - `misc_vehicle_coupe` at `(-6390 -4710 2)` was wedged inside the Padre Parking Garage north wall (`hull1=-2`, inside building).
   - `misc_vehicle_gtcar` at `(-5200 2350 29)` was spawned inside Dagny's Coffee Shop (`hull1=-2`, inside building).
   - `misc_vehicle_van` at `(-8950 -5330 4)` was parked sideways (`yaw=0`) nose-first into the Padre Hotel curb on H St (`blk=4/9`).
   - Three cars (`misc_vehicle_sedan` at `(-9438 1956 2)` & `(-10086 1956 2)`, `misc_vehicle_coupe` at `(-9774 1956 2)`) were angled diagonally (`yaw=220`) across 20th St in front of Fox Theater.
   - `misc_vehicle_schoolbus` at `(-820 1950 4)` was parked sideways (`yaw=90`) blocking 20th St near Chester Ave.
   - `misc_vehicle_van` at `(-8850 1960 4)` sat inside the H St & 20th St intersection, `misc_gokart_6` at `(-6480 5724 2)` sat inside the Dagny's Alley & 21st St intersection, and `MMT_PlaceMapTank` #2 in `mm_tank.qc` at `(-4464 -300 2)` sat in the Eye St & Service St intersection.
2. **Streets & intersections cluttered with items:**
   - 38 `item_*` entities (13 `item_armor2` + auto-spawned `item_jetpack`, 2 standalone `item_jetpack`, 10 `item_health`, 5 `item_rockets`, 4 `item_shells`, 2 `item_cells`, 2 `item_spikes`, 1 `item_armor1`, 1 `item_powerup_foreloco`) and 14 `weapon_*` entities sat directly on street lanes/intersections or embedded in solids.
   - 7 of 30 `item_powerup_triple_wheeled` spawns in `triple_wheeled.qc` sat on outer street lanes/intersections while 8 were clumped in Sandrini's.
   - 0 classic Quake powerups (`Quad Damage`, `Pentagram`, `Time Dilation Rune`) existed anywhere on the map.
3. **Eric Cannons in central streets/plazas:**
   - 5 of 6 `misc_eric_cannon` entities sat on central streets/sidewalks (20th St in front of Fox, Padre H St entrance, Eye St x2, Chester & Wall St). Only 1 sat at the SW corner.

## Changes Applied

- **`source/mm_tools/patch_bakersfielddowntown_audit.py`** (idempotent Lump 0 BSP patcher, wired into `.github/workflows/build-zip.yml` and `source/mm_tools/assemble_local_package.sh`):
  - Strips removed `item_powerup_foreloco` entities (`3 -> 0`).
  - Replaces all 6 street/plaza `misc_eric_cannon`s with **8 perimeter edge-of-map cannons** (`W-NW`, `N`, `NE`, `E-N`, `E-S`, `SE`, `S`, `SW`), each verified for clear sky overhead, 64u+ walk-around clearance, flat floor, and inward aim.
  - Relocates all 18 ground vehicles (`misc_vehicle_*`, `misc_gokart_1..6`):
    - Parks vehicles cleanly inside **Padre Parking Garage Levels 1, 2, 3** (`sedan`, `coupe`, `van`), the open **SW Post Office lot** (`schoolbus`), and parallel along wide curb bays (`blk=0/9`, facing with traffic, clear of intersections and kart boost pads).
  - Relocates all **52** on-road/embedded `item_*` and `weapon_*` entities off roadways (`38 -> 0` `item_*` on roads), keeping a `>= 6 ft` road margin for `item_armor2` so its paired `item_jetpack` stays off the street.
  - Places **16 deep-indoor powerups, Red Armors, and Megahealths** inside verified two-way walkable building interiors:
    - **Quad Damage (`item_artifact_super_damage`)**: Fox Theater Deep Stage, Nile Theater Deep Auditorium, Padre Hotel Floor 6 Penthouse, Sandrini's Deep Basement Back Room.
    - **Pentagram (`item_artifact_invulnerability`)**: Padre Hotel Ground Lobby, Guthrie's Alley Cat Deep Basement West.
    - **Time Dilation Rune (`item_artifact_timerune`)**: Dagny's Floor 2 LAN Loft, Padre Hotel Floor 4 Suite, Jerry's Pizza Deep Interior.
    - **Red Armor (`item_armorInv`)**: Padre Floor 2 Lounge, Padre Garage Level 4 Indoor Deck, Dagny's Room 13 VIP Office (in addition to Fox Mezzanine).
    - **Megahealth (`item_health` `spawnflags=2`)**: Fox Orchestra Pit, Nile Balcony, Padre Garage Level 5 Indoor Deck, Sandrini's Deep Basement Pool Room (in addition to Fox Belfry/Roof).
- **`source/qc_combat_decomp/triple_wheeled.qc`**: Rebalanced `TW_MapSpawn` for `bakersfielddowntown` to 22 spawns inside buildings, Padre Garage decks L2–L4, and Padre Roof (0 on streets).
- **`source/qc_combat_decomp/mm_tank.qc`**: Moved both downtown Mega Man Tanks out of mid-20th St and the Eye/Service intersection onto clean parallel curb bays (`-11460 1716 2` yaw `0`, `108 3300 2` yaw `90`).
- **`source/qc_combat_decomp/bm_bots.qc`**: Added indoor waypoint links for Jerry's Pizza / Guthrie's Basement and added `BM_AddClassWaypoints` for `item_artifact_super_damage`, `item_artifact_invulnerability`, `item_artifact_timerune`, and `item_powerup_triple_wheeled`.

## Verification

- `python -I source/mm_tools/patch_bakersfielddowntown_audit.py maps/bakersfielddowntown.bsp --check-idempotent`: passed (byte-identical SHA-256 on re-run).
- `python -I source/mm_tools/patch_dagnys_lan_bsp.py maps/bakersfielddowntown.bsp --check-idempotent`: passed.
- Static BSP hull-0/hull-1 & road-rect audit: `0` items on roads, `0` vehicles inside walls or sideways across streets, `8/8` edge Eric Cannons verified clear.
- Compiled `source/qc_combat_decomp/progs.dat` with `fteqcc64.exe` (`0` errors) and launched `zircon_beta_gcc.exe` on `bakersfielddowntown` (`+maxplayers 4 +deathmatch 1`): `mmtank: 2 tanks parked on Downtown`, all 17 `item_jetpack`s placed off-road, `downtown bot graph built: 349 waypoints`, clean exit (`code=0`).
