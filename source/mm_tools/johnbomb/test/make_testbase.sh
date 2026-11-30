#!/bin/bash
# An isolated John Bomb test install: build/johnbomb/testbase = symlinks into an installed BAKOQUAKE plus this
# branch's progs.dat, csprogs.dat, effectinfo.txt and zz_johnbomb.pk3. The real install is never touched.
#   BQ_INSTALL  the installed game (default ~/BAKOQUAKE)
#   QCC         fteqcc built from the CI-pinned FTEQW_REF (default <repo>/build/fteqcc.bin, else fteqcc on PATH)
#   JBM_PK3     the pk3 to install (default build/johnbomb/zz_johnbomb.pk3)
set -e
REPO=$(cd "$(dirname "$0")/../../../.." && pwd -P)
INST=${BQ_INSTALL:-$HOME/BAKOQUAKE}
J=$REPO/build/johnbomb
QCC=${QCC:-$REPO/build/fteqcc.bin}
PK3=${JBM_PK3:-$J/zz_johnbomb.pk3}
[ -x "$QCC" ] || QCC=$(command -v fteqcc || command -v fteqcc.bin || true)
[ -n "$QCC" ] || { echo "no fteqcc: set QCC to one built from the CI-pinned FTEQW_REF"; exit 1; }
[ -f "$INST/quake15/csprogs.dat" ] || { echo "no installed game at $INST: set BQ_INSTALL"; exit 1; }
[ -f "$PK3" ] || { echo "no $PK3: build it (build_jbm_pk3.py) or copy zz_johnbomb.pk3 there"; exit 1; }
TB=$J/testbase
Q=$J/qc_build
mkdir -p "$J"
rm -rf "$Q" && mkdir -p "$Q" && cp -R "$REPO/source/qc_combat_decomp" "$Q/"
(cd "$Q/qc_combat_decomp" && "$QCC" -srcfile progs.src > ../progs.log 2>&1) || { grep -i error "$Q/progs.log" | head; exit 1; }
(cd "$Q/qc_combat_decomp/csqc" && "$QCC" -srcfile progs.src > ../../csqc.log 2>&1) || { grep -i error "$Q/csqc.log" | head; exit 1; }
# the client progs must carry the header CRC the engine expects (as build-zip.yml does)
python3 -I - "$INST/quake15/csprogs.dat" "$Q/qc_combat_decomp/csqc/progs.dat" <<'PY'
import struct, sys
crc = struct.unpack_from("<i", open(sys.argv[1], "rb").read(), 4)[0]
d = bytearray(open(sys.argv[2], "rb").read())
struct.pack_into("<i", d, 4, crc)
open(sys.argv[2], "wb").write(d)
PY
mkdir -p "$TB/BakersfieldQuake"
for f in "$INST"/*; do b=$(basename "$f"); [ "$b" = BakersfieldQuake ] && continue; ln -sfn "$f" "$TB/$b"; done
for f in "$INST"/BakersfieldQuake/*; do
  b=$(basename "$f")
  case "$b" in progs.dat|csprogs.dat|effectinfo.txt|zz_johnbomb.pk3|config.cfg*|data|screenshots) continue;; esac
  ln -sfn "$f" "$TB/BakersfieldQuake/$b"
done
# swap each file in whole (copy aside, then rename): a game already running keeps reading the old one
put() { cp "$1" "$2.new" && mv -f "$2.new" "$2"; }
put "$Q/qc_combat_decomp/progs.dat" "$TB/BakersfieldQuake/progs.dat"
put "$Q/qc_combat_decomp/csqc/progs.dat" "$TB/BakersfieldQuake/csprogs.dat"
put "$REPO/effectinfo.txt" "$TB/BakersfieldQuake/effectinfo.txt"
put "$PK3" "$TB/BakersfieldQuake/zz_johnbomb.pk3"
echo "testbase ready: $TB"
echo "play it:  cd $TB && ./darkplaces-sdl -basedir $TB -userdir $TB -game quake15 -game BakersfieldQuake"
