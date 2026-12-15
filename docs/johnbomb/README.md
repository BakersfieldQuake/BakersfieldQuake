# THE JOHN BOMB (powerup, 2026-11-30)

A map pickup: John's head with a pink ULTRA HOLD and a yellow MAXIMUM POWER can of hairspray strapped to it and a
wick on top. Grabbing it puts it in your hand (fun-gun slot 9, impulse 69, the old Garand slot).

- **Hold fire:** the left hand lights the wick. The fuse (`JBM_FUSE` 4.2 s) starts when the wick catches.
- **Let go:** you throw it.
- **Hold it too long:** it drops at your feet.

**The vote (2026-11-30): set C "Full Take" won.** Only set C ships; the builders can still make A and B.

## The sequence (johnbomb.qc)

Pickup is silent.

1. **Lighting.** Fire pressed: left hand sweeps in with the hairspray can. Lighter click, match strike, and fuse
   hiss (`fuse.wav`). Fuse `JBM_FUSE` 5.4 s.
2. **Thrown.** Crisp grenade-style throw arc (`JBM_SPEED` 720, `JBM_UP` 200, `bouncefactor` 0.58) with smooth empty-hand
   follow-through; throw voice (`throw1..3`), `activate.wav`, roaring (`fire.wav`), and flame eating down the wick
   (`jbm_lit.spr32`) all track the thrown projectile. Every bounce plays `weapons/bounce.wav`; hard ones add
   `clunk.wav` and a jolt. `swell.wav` before the blast; last 0.95 s it rises and spins.
3. **Blast + phase 1 (`JBM_P1` 6 s).** One of four blast sounds. 48 cans (CCC ricochet code, every third spirals),
   4 floating Win98 BABES FOLDERs (`zz_babesfolder.pk3`) snapping open/closed, a hairspray cloud (`JBM_CLOUD_R`),
   six Paycheck Riders on two circles, mini earthquake, John's voice lines. At `JBM_FLOAT_AT` 3.6 s the head lifts
   off, says "floating" and **stays up**.
4. **Wave (`JBM_P2` 12 s).** The water tornado grabs people (aim and fire stay yours, 1 damage per 0.5 s). Riders
   fly round it and swoop at whoever is caught, Babe folders swirl through the vortex, and 5 floating 3D John head
   grenades (`progs/johnhead3d.md3`, `progs/grenade.mdl`) orbit and splash on touch/shot/finale. Barrage of 14 wild
   clips plus the two clone-army clips.
5. **Crescendo (last `JBM_CRESC` 4.5 s).** The head and the wave swell enormous, the riders go flat out, the
   sounds slow down.
6. **Finale.** The head explodes (`JBM_FINALE_DMG` 110), `JBM_MONEY_N` 120 bills and coins burst out and float
   down (`JBM_BillThink`), everyone is flung. For `JBM_AFTER` 8 s the riders land and chase people
   (`JBM_CycleChase`) as shootable/killable targets (`60` HP, `SOLID_BBOX`, crash animation + cash burst on death),
   then wipe out.

**Bikes** (`JBM_RiderHit`): at most one hit per `JBM_BIKE_COOL` 1.2 s: 30 damage (8 if you are in the wave), thrown
back (`JBM_Knock`), and in phase 1 then dragged toward the head.

**Hairspray** (`JBM_Spray`: cans and the cloud, the thrower included though cans never damage them after a
bounce): `JBM_SPRAY_TIME` 3 s of white fog (`v_cshift`), swimming view, mist, coughing and the sticky slow.

## The held model

The held model is a skin-animated card, like THE DISK and the Milky Gun: `progs/v_johnbomb_c.md3`, frame table
in the generated `johnbomb_vm.qc`.

- **Cards:** two per set. A tight card covers the rest, hold and raise poses (most frames, sharper). A wide card
  covers frames that reach across the screen. The skin enables one card and gives the other the clear shader.
- **Field of view:** cards are laid out for fov 111 (the same view space as THE DISK). They carry on 0.12 screen
  heights below and 0.06 to the right of the screen, so the arms still run off the screen up to about fov 123.
- **Grok forearms:** the Grok clips stop at the wrists, so their forearms are extruded along their own slope past
  the bottom and left of the video.
- **Clips per set:** raise, rest, 2 tricks, ignite (with the frame where the wick catches), hold, and throw (with
  the frame where the head leaves the hand; the game spawns the real one there).

## Assets and builders (source/mm_tools/johnbomb/)

The source videos (2 Gemini, 8 Grok, plus images) are in `~/Downloads/johnbomb`, outside git like THE DISK's. A
Python with OpenCV is needed (`build/venv-jbm`).

```sh
python3 jbm_key.py --all            # key every frame of every video into build/johnbomb/key (~4 min)
python3 build_jbm_view.py           # set C's held model, previews, game files, johnbomb_vm.qc (--sets A,B,C for all)
python3 build_jbm_world.py          # bomb/head sprites, can, tornado; fetches the pinned Paycheck Rider sprite
python3 build_jbm_sounds.py         # the four remixes (~/Downloads/Telegram Desktop/funny remixes) + effects
python3 build_jbm_pk3.py --effects  # build/johnbomb/zz_johnbomb.pk3 (reproducible) + the effectinfo.txt block
python3 audit_jbm_frames.py         # contact sheets + per-frame metrics for review
python3 build_jbm_vote_html.py      # the vote page
```

`build_jbm_view.py --skip-build` rewrites only the game files.

## Shipping

The release workflow and `assemble_local_package.sh` fetch the set C pk3 from the VPS
(`/var/www/megaman/pk3/zz_johnbomb-6f55d554.pk3`), pinned by sha256, the same way as `zz_netsend_disk`. For a new
build: run `build_jbm_pk3.py --effects`, upload it under a new sha-named file (never overwrite one), update the pin in
both places, and commit the effectinfo block and `johnbomb_vm.qc` with it.

## Testing

### Paycheck Rider artwork

The eight views in `source/mm_tools/paycheck_rider_hd/art/` supply the rider's new textures. The release workflow and local package script build `zz_paycheck.pk3` after fetching `zz_johnbomb.pk3`. Zircon loads the external `progs/paycheck_rider_hd.spr32_<index>.png` for each rider frame at twice the embedded dimensions on both axes (`SCALE` in the builder). The John Bomb precaches the rider on every map, so all 384 textures stay resident: four times cost about 354 MB, twice costs about 90 MB. The original sprite still supplies all pivots, frame numbers, final crash debris and the empty end frames.

To rebuild from the mod directory with the workflow's pinned NumPy and Pillow versions, run

```sh
python source/mm_tools/paycheck_rider_hd/build_paycheck_pk3.py zz_johnbomb.pk3 zz_paycheck.pk3
python source/mm_tools/paycheck_rider_hd/build_john_html.py zz_johnbomb.pk3 zz_paycheck.pk3 docs/johnbomb/John-Paycheck-Rider-HD.html
```

The offline viewer exports the transparent source art. Its animation previews use the game textures with brightness adjusted for a browser. The 45° view uses the 1024 × 1536 portrait. The other seven views come from two turnaround sheets. The [art prompts](../prompts/paycheck-rider-hd.md) record the video frame choices.

To check loading in the Zircon console, run `modelprecache progs/paycheck_rider_hd.spr32` followed by `r_texturestats`. Frame 20 should use a 196 × 272 RGBA texture, about 208 KiB before mipmaps.

### Gameplay

Test cheats, available with sv_cheats or in single player:

- `impulse 161`: a John Bomb in your hand.
- `impulse 162`: a pickup in front of you.
- `jbm_spawn 0`: turns the map pickups off.
