# John Bomb: handoff to the next agent (written 2026-11-30)

You are taking over a feature in **BakersfieldQuake**, a DarkPlaces Quake mod (QuakeC), repo
`github.com/BakersfieldQuake/BakersfieldQuake`. Read the repo's `AGENTS.md` / `CLAUDE.md` first. This file says what
the feature is, where it stands, how to build and test it, and what bit me. `README.md` beside it has the detailed
gameplay sequence and asset list.

## What it is

The **John Bomb**: a map powerup. John's head with a pink and a yellow hairspray can strapped to it. You pick it up
(random funny noise), hold fire to light the wick with a first-person sprite animation, let go to bowl it, and a
deliberately ridiculous show about 30 s long follows: cans, hairspray fog, six men on bicycles, a floating spinning
head, a water tornado, the bike men flying round it Wizard-of-Oz style, the head swelling enormous, and an explosion
of money that floats down while the bike men chase people.

The owner calls the bike men "the Johns on bicycles" / "bike guys"; the sprite is named "Paycheck Rider".

## Where it stands

**Update, later on 2026-11-30:** the branch is merged into `main` and the pk3 is packaged for release (pinned fetch
step in `build-zip.yml`, see `README.md`, "Shipping"). The branch, conflict and packaging notes below are history.
The online game server still has to be updated by hand after a release.

- **Branch `feat/john-bomb`**, one commit on top of `origin/main` 4d4cdaf. **Not pushed to GitHub, not released, the
  online game server is not updated.** Ask the owner before doing any of those.
- `origin/main` has moved on (7 commits when written). A merge has **one** conflict, in
  `source/qc_combat_decomp/bm_match.qc` (`BM_StartFrame`): keep both `JBM_MapSpawn ();` and `GK_MapSpawn ();`.
- The owner has played every round on a local test build and said the last-but-one state was "pretty good". The
  final round (longer show, giant head, floating money, knock-back bikes, hairspray fog, burning wick, fire and
  grenade bounce sounds) was verified headless; **I have not had the owner's verdict on it.**

### What the owner asked for, in order (newest wins)

1. The original brief: pickup, sprite viewmodel (Milky Gun quality, hands anchored to the screen edge, never
   floating above the HUD), hold-to-light, throw, bounce/roll, rise + spin + "Superwave", fiery blast with the head
   left on the ground, hairspray cans ricocheting exactly like the CCC gun (4 bounces, damage + slow), bike riders
   orbiting that suck you in, John voice lines, water tornado that spins everyone, money finale; three full
   variations; a subagent to audit the frames.
2. Decisions: map pickup gives 1 bomb; fuse starts when the wick is lit (cooking possible); vote on sets A/B/C.
   **Set C "Full Take" won.** Later: "skip audit loops" (don't spend rounds on audit agents unless asked).
3. Riders replaced by the Paycheck Rider sprite; their own sound remixes; lighter click + match strike; free aim
   and shooting inside the tornado; vibrating head; many more cans, some spiralling.
4. Clunk on bounce, mini earthquake, bikes hurt more, spin/explosion sounds louder.
5. Six riders; mid-show the head floats, says "floating", spins; riders stay through the wave and fly with it;
   crazy sounds; two "clone army" clips in the water; wind-down clips on trigger press.
6. Latest: head stays up into the wave and explodes only at the very end after swelling huge (wave grows too, riders
   go super fast, sounds slow down); 3-4x more money, floating down; riders keep riding and hitting people, with
   bounce-back; hairspray must affect you; pickup plays a random sound (no "this is John"); longer; fire sound and
   a flame burning down the wick when thrown; the grenade's bounce sound.

### Not done / known weak spots

- **Other players don't see the head in your hand** (no third-person model). The owner's config is third person
  (`chase_active 1`), so they don't see the hand animation either unless they switch.
- **Multiplayer is untested** (two humans, online prediction, bandwidth of 120 moving money entities plus 48 cans).
- Nobody but the owner has *heard* it: I only checked that sounds load and, by measuring, that they are loud.
- Particle effects were judged with a software renderer (particles draw as squares there).
- Viewmodel rough edges: pale fringes, a mushy hair whip, extruded forearms that look like smooth tubes when they
  come fully on screen. The cans' see-through highlights were fixed (`jbm_key.fill_can_holes`, `BAD_FRAMES`).
- Not packaged for release: no CI step, no pinned pk3, no `build-zip.yml` change. `bm_binds`/config untouched.
- Texture memory: held model about 275 MB, plus the lit head (28 MB) and the rider sprite (18 MB).
- Bots throw almost at once (`JBM_BOT_HOLD`); bot behaviour is barely tested.
- `docs/johnbomb` vote page builder still works but the vote is over.

## Get it onto another computer

You need: the repo, the asset bundle, and an installed copy of the released game (for its pk3s and engine).

```sh
git clone https://github.com/BakersfieldQuake/BakersfieldQuake.git && cd BakersfieldQuake
git fetch /path/to/john-bomb.bundle feat/john-bomb:feat/john-bomb && git switch feat/john-bomb
unzip /path/to/johnbomb_assets.zip -d ~/johnbomb_assets      # videos/ and sounds/
export JBM_ASSETS=~/johnbomb_assets
export BQ_INSTALL=~/BAKOQUAKE                                # the installed game
export BQ_GAMEDIR=$BQ_INSTALL/BakersfieldQuake
```

- **Just play it (Linux):** copy `zz_johnbomb.pk3` to `build/johnbomb/`, then
  `source/mm_tools/johnbomb/test/make_testbase.sh` and run the command it prints. It needs `fteqcc` built from the
  CI-pinned `FTEQW_REF` (see `.github/workflows/build-zip.yml`), at `build/fteqcc.bin` or in `$QCC`.
- **Without a compiler:** `johnbomb_playkit.zip` holds the built `progs.dat`, `csprogs.dat`, `effectinfo.txt` and
  `zz_johnbomb.pk3`. Copy them into a **copy** of the game folder and start with the updater off (`BQ_NO_UPDATE=1`),
  or the updater restores the release files.

## Rebuild the assets

Python 3 with `source/mm_tools/johnbomb/requirements.txt`, and ffmpeg with the `rubberband` filter.

```sh
cd source/mm_tools/johnbomb
python3 jbm_key.py --all            # keys every video frame into build/johnbomb/key (~4 min, 10 cores)
python3 build_jbm_view.py           # held model set C + qc_combat_decomp/johnbomb_vm.qc (--sets A,B,C for all)
python3 build_jbm_world.py          # world sprites/models; downloads the sha-pinned Paycheck Rider sprite
python3 build_jbm_sounds.py         # all sounds
python3 build_jbm_pk3.py --effects  # zz_johnbomb.pk3 (reproducible) and the effectinfo.txt block
```

The QC compiles without any assets (`johnbomb_vm.qc` is committed).

## Test

`test/run_ingame.sh <tag> [cfg]` runs `test/long.cfg` (the whole show) headless under `xvfb-run` and collects
screenshots and the log. The log prints `jbm: thrown / rising / BOOM / floating / tornado / crescendo / money`.

Cheats (sv_cheats or single player): `impulse 161` = a bomb in hand, `impulse 162` = a pickup in front of you,
`set jbm_spawn 0` = no map pickups.

Tricks that saved time:
- To watch the finale from a fixed spot, set `JBM_TOR_R` to 1 in a test-only build so the wave can't drag you in.
- The earthquake reaches 620 units; a thrown bomb lands about 700 away if released as soon as it lights.
- `cl_capturevideo 1` records video **and audio** (.ogv).

## Code map (`source/qc_combat_decomp/`)

| Where | What |
|---|---|
| `johnbomb_defs.qc` | every tuning constant and entity field (`JBM_*`, `jbm_*`) |
| `johnbomb.qc` | all behaviour: pickup, throw, `JBM_SeqThink` (the show), riders (`JBM_Cycle*`, `JBM_RiderHit`), cans, `JBM_Spray`, `JBM_Knock`, `JBM_Quake`, head (`JBM_FloatThink`), money, `JBM_PlayerFrame`, `JBM_ViewFrame` |
| `johnbomb_vm.qc` | generated frame table of the held model |
| `funguns.qc` | slot 9 / impulse 69 wiring (the removed Garand's slot) |
| `weapons.qc`, `bm_match.qc`, `triple_wheeled.qc`, `bm_killcam.qc`, `csqc/hud_common.qc`, `pickle.qc`, `bm_reload.qc`, `john_bird.qc` | small hooks |

`bm_reload.qc` and `pickle.qc` are in `build_combat.py`'s COPY list: I added the same lines to `source/mm_tools/`.
Those two mm_tools files had **already drifted** from `qc_combat_decomp` before this work, so don't copy over blindly.

## Traps I hit

- `customizeentityforclient = SUB_Null` hides the entity from everyone: a void function returns 0. Use a function
  that returns TRUE.
- The thrown head's physics entity is hidden with `model = ""` (it keeps its box) and a jittering double
  (`jbm_vis`) is what you see.
- The held model is a flat card in front of the camera, one skin per frame, laid out for fov 111.
- `KY_SpawnCashBurst` has a global cap of 24 pieces, so the finale has its own money (`JBM_MoneyBurst`).
- A mod cvar set on the test command line needs `set name value`; a bare `name value` is an unknown command.
- Headless: the first load is slow; defers earlier than ~8 s fire before the player is in the game.
- Check `pgrep -x darkplaces-sdl` before starting a test, and swap pk3s into a running install by rename, not
  overwrite.
- The silver spray can keys see-through against a white backdrop; see `jbm_key.fill_can_holes`.

## Releasing (only when the owner says so)

Follow how `zz_netsend_disk.pk3` ships: build the set C pk3, host it under a sha-named file that is never
overwritten, add a fetch-and-verify step and the file names to `.github/workflows/build-zip.yml`, and commit the
effectinfo block. The online game server's `progs.dat` is updated by hand, not by CI.

## Working with the owner

They playtest immediately and send the next round of notes quickly, often while you are still building; they like
loud, silly, over-the-top results. They name sound files from their own remix folders: only the ones this feature
uses are in the asset bundle, so ask them for new ones.
