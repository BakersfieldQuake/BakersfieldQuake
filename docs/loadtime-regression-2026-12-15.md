# Load-time and memory regression, 2026-12-15

Follow-up to `docs/lowspec_crash_fix_report_2026-11-22.md`. Players reported the game had become slow to open and to load
maps, with 60 s watchdog hangs and occasional crashes. On Nov 22 `practice` loaded in 8.2 s at about 1.1 GB commit.

## Method

- Build 171 (`b1f5853`), engine `zircon_beta_gcc.exe` sha256 `8b5664891bd1cdd5`.
- Test laptop: Intel i5-1335U, 16 GB, Iris Xe. Desktop numbers will be lower, but the ratios hold.
- `source/mm_tools/perf/loadtime.py` with release settings (no `--personal`), 1280x720, `--hold 3`. Texture totals come
  from `r_texturestats`.
- The fixes were tested by placing the changed files in the run's isolated userdir: the new `zz_paycheck.pk3` and
  `zz_vmhalf.pk3`, `quake.rc`, and a copy of `menu.dat` with its `loadfont` string patched.
- One run per configuration, so load times carry a few seconds of noise. The memory figures are stable.

## Where the memory went

On `practice` (build 171), textures took 3,365 MB of a 6,749 MB peak commit, and load time was 30.4 s. The biggest items:

| What | Textures | Why it loads on every map |
|---|---|---|
| Menu font atlases (`loadfont menu ... 24 32 48`) | 626 MB | Built twice (quake.rc and menu m_init). The 48 atlas alone is 144 MB at 720p. |
| Gun view-model skin flipbooks (9 guns, about 1,550 PNGs) | about 1,050 MB | `FunGun_Give` hands every player every fun gun on every map. |
| Paycheck Rider HD frames (`zz_paycheck.pk3`, 4x) | 354 MB | `JBM_Precache` runs from worldspawn; the pickups are placed on every map. |
| Roboto engine font | 129 MB | |
| Wheelman dance sprite | 52 MB | Loaded with the map when `bm_preload 1`, the default in quake.rc. |

None of John Bomb, NetSend or Jess Jet can be gated per map: all three are present on every normal map. John Bomb
pickups are placed by `JBM_MapSpawn`, Jess Jet by `JJ_MapSpawnScan`, and every player gets NetSend. A mid-game precache
would freeze every player on first use, which is why `bm_preload` exists.

## Fixes

1. `quake.rc` and `menu_entry.qc` load the menu font at sizes 10 12 14 16 18 20 only. The menu draws text at sizes
   6-18, and each draw uses the nearest loaded size, so rendering is unchanged.
2. `build_paycheck_pk3.py`: `SCALE` 4 -> 2. That still gives twice the embedded sprite's resolution.
3. New `zz_vmhalf.pk3` (`source/mm_tools/build_vmhalf_pk3.py`, built in CI from the base and the cyrax, johnbomb,
   kyle and netsend_disk packs): every gun view-model skin at half resolution on each axis, with every frame kept.

| Map | Configuration | In game after | Peak commit | Textures |
|---|---|---|---|---|
| practice | build 171 | 30.4 s | 6,749 MB | 3,365 MB |
| practice | fixes 1+2 | 28.3 s | 5,664 MB | 2,642 MB |
| practice | fixes 1+2+3 | 26.2 s | 4,437 MB | 1,838 MB |
| bakersfielddowntown | build 171 | 37.5 s | 7,842 MB | 4,027 MB |
| bakersfielddowntown | fixes 1+2+3 | 28.9 s | 5,577 MB | 2,500 MB |

## The "hang in Mem_Alloc"

A desktop report showed the main thread in `ntdll!ZwWaitForSingleObject <- kernelbase!WaitForSingleObjectEx <-
exe+0x3aaf00 [zone.c Mem_Alloc]`, alongside a worker thread that had used 82 s of CPU. That stack is probably not a
`mem_mutex` deadlock:

- `sampler.py` reports only the first exe return address it finds on the stack. It skips GL driver frames, and
  `Mem_Alloc` return addresses are common stale values on the stack.
- `mem_mutex` is an SDL mutex (SDL is linked statically). It locks with `RtlAcquireSRWLockExclusive`, which this
  thread dump caught inside `Mem_Alloc`. A contended SRW lock waits in `NtWaitForAlertByThreadId`, not in
  `WaitForSingleObjectEx`.
- The likelier explanation is the NVIDIA driver waiting on its own worker thread during a texture upload, while the
  machine was paging. That desktop had 89% of RAM in use, and the hung process had 4 GB committed but only 808 MB in
  its working set.

To confirm it, run an all-threads dump during the next hang. The script used here walks every thread and keeps
driver frames. It belongs under `source/mm_tools/perf/` if it is kept.

The 8 s stall on `progs/ds_classic_scr_active.png` did not reproduce here, with or without `pretty.cfg`. It is a
512x512 PNG that loads in 0 ms.

## Loose progs/ folders: about 8 s on every map

The runs above use an isolated user folder. With the layout `Play.cmd` uses (`-userdir` = `-basedir`, built as a
hard-linked copy of the install, `--quiet`), the sampler put 31% of a bakersfielddowntown load in `GetFileAttributesW`.
For every model texture the engine looks on disk for about 40 optional files (`_norm`, `_glow`, `_gloss`... as
`.tga/.png/.jpg`). The November `fs_dircache` patch skips that only for first-level folders that do not exist, and
every install had two `progs/` folders:

- `quake15/progs/`, shipped by every package since v1.0: byte-identical copies of `q15.pk3` entries, plus four unused
  `- Copy` models in the early ones.
- `BakersfieldQuake/progs/v_light.mdl`, written by the launchers on every launch so that id's lightning gun beats the
  mod's pk3s.

The fix:
- CI drops `quake15/progs/` after checking that each file matches its `q15.pk3` entry.
- The release check now fails on any loose `progs/` folder in a game folder.
- The launchers (`find-quake-paks.ps1/.sh`, run by Play and Start Server on Windows and Linux and by the macOS app)
  write the stock model into `BakersfieldQuake/zzzz_stock_lg.pk3`. That name sorts after every `zz_` overlay, and
  the updater's stray check only looks at `zz_` names. They then pack and remove an old loose copy, delete the old
  `quake15/progs` files by name, and remove the folders once they are empty. The engine confirms
  `progs/v_light.mdl is in package zzzz_stock_lg.pk3`.

| bakersfielddowntown, release layout, build 172 | Runs | In game after the map command |
|---|---|---|
| with the two loose `progs/` folders | 34.6 s, 29.0 s | 31.8 s on average |
| without them | 24.9 s, 24.8 s, 21.5 s | 23.7 s on average |

`GetFileAttributesW` drops out of the profile. What is left: zlib inflate (16%, PNGs stored deflated inside the
base pk3s), PNG decode and mipmaps in the engine (about 44%), and GPU allocations in the driver (about 12%).

## Still open

- The menu font is still built twice, by both `quake.rc` and `m_init`, which costs about 80 MB. The first set is never
  freed.
- Other large items loaded on every map: `pinklady.md3` skins (193 MB), the `pickle.md3` world skins (89 MB),
  `jess_jet.png` (4096x2048, 45 MB), the go-kart 1024 textures, and the Roboto font (129 MB).
- The main menu alone commits about 2 GB, mostly font atlases. This should be re-measured once fix 1 ships.
