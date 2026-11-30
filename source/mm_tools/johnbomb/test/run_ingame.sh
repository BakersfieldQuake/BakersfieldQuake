#!/bin/bash
# Headless in-game run of the testbase (Linux: xvfb-run). Runs a scripted cfg on map start, collects the screenshots,
# any cl_capturevideo .ogv and the console log into build/johnbomb/ingame/<tag>/.
#   usage: run_ingame.sh <tag> [cfg-file, default long.cfg beside this script]
# Do not run it while another darkplaces is running. In the cfg use "set <cvar> <value>" for mod cvars, and start
# the defers at 8 s or later: the first load is slow. console.log shows "jbm:" lines for each stage (developer 1).
set -e
HERE=$(cd "$(dirname "$0")" && pwd -P)
REPO=$(cd "$HERE/../../../.." && pwd -P)
J=$REPO/build/johnbomb
TB=$J/testbase
TAG=${1:-run}
CFG=${2:-$HERE/long.cfg}
UD=$J/userdir_$TAG
OUT=$J/ingame/$TAG
if pgrep -x darkplaces-sdl >/dev/null; then echo "darkplaces-sdl already running"; exit 1; fi
rm -rf "$UD" "$OUT"; mkdir -p "$UD/BakersfieldQuake" "$OUT"
{ printf '%s\n' "deathmatch 0" "coop 0" "skill 1" "developer 1" "fov 111" "sv_cheats 1" "scr_screenshot_jpeg 0" \
    "scr_screenshot_png 1" "cl_capturevideo_fps 30" "cl_capturevideo_width 1280" "cl_capturevideo_height 720" "showfps 0"
  cat "$CFG"; } > "$UD/BakersfieldQuake/jbmtest.cfg"
cd "$TB"
timeout 220 xvfb-run -a -s "-screen 0 1280x720x24" ./darkplaces-sdl -basedir "$TB" -userdir "$UD" -game quake15 -game BakersfieldQuake \
  -window -width 1280 -height 720 +vid_fullscreen 0 +exec jbmtest.cfg +map start > "$OUT/console.log" 2>&1 || true
find "$UD" \( -name "*.png" -o -name "*.ogv" -o -name "*.avi" \) -exec cp {} "$OUT/" \;
ls "$OUT"
grep -E "jbm:" "$OUT/console.log" || echo "no jbm: lines (did the map finish loading before the first defer?)"
