# BAKOQUAKE - find Quake's pak0.pak/pak1.pak and copy them into <package>/id1/ (Linux + macOS).
# Sourced by Play.sh and Start-Server.sh:  . tools/find-quake-paks.sh && bq_install_paks "$ROOT"
# (and by those plus the macOS app, on every launch, for bq_restore_stock_lg below).
#
# Looks in the usual Steam / GOG / other-engine install folders first, then ~/Downloads. Wants an id1 folder
# holding BOTH pak0 and pak1 (any case): the 2021 rerelease ships only a different pak0.pak, so it is skipped.

BQ_PAK0_MD5=5906e5998fc3d896ddaf5e6a62e03abb   # Quake 1.06 pak0.pak
BQ_PAK1_MD5=d76b3e5678f0b64ac74ce5e340e6a685   # Quake pak1.pak (registered)

_bq_md5() {
    if command -v md5sum >/dev/null 2>&1; then md5sum "$1" | cut -d' ' -f1; else md5 -q "$1"; fi
}

# Print candidate Quake install folders, most likely first.
_bq_candidate_dirs() {
    local h="$HOME" s
    local steams=(
        "$h/.steam/steam"
        "$h/.local/share/Steam"
        "$h/.var/app/com.valvesoftware.Steam/.local/share/Steam"
        "$h/Library/Application Support/Steam"
    )
    for s in "${steams[@]}"; do
        echo "$s/steamapps/common/Quake"
        # Extra Steam library folders (other disks).
        if [ -f "$s/steamapps/libraryfolders.vdf" ]; then
            sed -n 's/^[[:space:]]*"path"[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "$s/steamapps/libraryfolders.vdf" |
                while IFS= read -r lib; do echo "$lib/steamapps/common/Quake"; done
        fi
    done
    echo "$h/GOG Games/Quake"
    echo "$h/Games/Heroic/Quake"
    echo "$h/Games/quake"
    echo "$h/Games/Quake"
    echo "/usr/share/games/quake"
    echo "/usr/local/share/games/quake"
    # Other engines' own data folders.
    echo "$h/.darkplaces"
    echo "$h/.quakespasm"
    echo "$h/.vkquake"
    echo "$h/.ironwail"
    echo "$h/.quake"
    echo "/Applications/Quake"
}

# Given a folder, print the id1 directory under it that holds pak0+pak1 (any case), if any.
_bq_id1_with_paks() {
    local d="$1" id1
    [ -d "$d" ] || return 1
    for id1 in "$d" "$d"/[iI][dD]1; do
        [ -d "$id1" ] || continue
        case "$id1" in *[Rr]erelease*|*"Quake Enhanced"*) continue ;; esac
        if ls "$id1" 2>/dev/null | grep -qix 'pak0.pak' && ls "$id1" 2>/dev/null | grep -qix 'pak1.pak'; then
            echo "$id1"; return 0
        fi
    done
    return 1
}

_bq_pick() {   # case-insensitive file lookup inside a dir
    local f; f="$(ls "$1" 2>/dev/null | grep -ix "$2" | head -1)"; [ -n "$f" ] && echo "$1/$f"
}

bq_install_paks() {
    local root="$1" found="" d id1
    [ -f "$root/id1/pak0.pak" ] && [ -f "$root/id1/pak1.pak" ] && return 0

    echo "Looking for your Quake pak0.pak / pak1.pak..."
    while IFS= read -r d; do
        [ "$d" = "$root" ] && continue
        if id1="$(_bq_id1_with_paks "$d")"; then found="$id1"; break; fi
    done < <(_bq_candidate_dirs)

    if [ -z "$found" ] && [ -d "$HOME/Downloads" ]; then
        echo "  not in the usual install folders; checking ~/Downloads..."
        while IFS= read -r p; do
            d="$(dirname "$p")"
            case "$d" in "$root"|"$root"/*) continue ;; esac
            if id1="$(_bq_id1_with_paks "$d")"; then found="$id1"; break; fi
        done < <(find "$HOME/Downloads" -maxdepth 5 -iname 'pak0.pak' 2>/dev/null)
    fi

    if [ -z "$found" ]; then
        echo "  no Quake install found." >&2
        return 1
    fi

    local p0 p1
    p0="$(_bq_pick "$found" pak0.pak)"; p1="$(_bq_pick "$found" pak1.pak)"
    echo "  found: $found"
    [ "$(_bq_md5 "$p0")" = "$BQ_PAK0_MD5" ] || echo "  warning: pak0.pak is not the Quake 1.06 version; trying it anyway."
    [ "$(_bq_md5 "$p1")" = "$BQ_PAK1_MD5" ] || echo "  warning: pak1.pak does not match the known registered pak1; trying it anyway."
    mkdir -p "$root/id1" &&
        cp "$p0" "$root/id1/pak0.pak" &&
        cp "$p1" "$root/id1/pak1.pak" &&
        echo "  copied pak0.pak + pak1.pak into $root/id1/"
}

# The mod's base pk3s replace progs/v_light.mdl (the first-person lightning gun). id's original is copied out of the
# player's own id1/pak0.pak into BakersfieldQuake/zzzz_stock_lg.pk3, which sorts after every zz_ overlay and so beats
# them all. It is id Software data: made on the player's PC only, never committed or packaged. It used to be a loose
# BakersfieldQuake/progs/v_light.mdl, but any loose progs/ folder makes the engine look on disk for about 40 optional
# files per model texture (fs_dircache only skips first-level folders that do not exist): about 10 s per map load.

# A whole-looking Quake model: "IDPO", version 6, at least 20000 bytes (id's lightning gun is 56204). Not pinned to one
# hash, so any genuine pak edition is accepted, and a larger model the player put there on purpose is left alone.
_bq_is_mdl() {
    [ -f "$1" ] && [ $(($(wc -c <"$1"))) -ge 20000 ] &&
        [ "$(head -c 8 "$1" | od -An -tx1 | tr -d ' \n')" = 4944504f06000000 ]
}

# Print "offset length" of progs/v_light.mdl from a pak's directory (nothing if the pak is damaged or lacks it).
# Header: "PACK", dir offset, dir length. Each 64-byte entry: name[56], offset, length. All little-endian.
_bq_pak_lg_entry() {
    local pak="$1" ofs len
    set -- $(head -c 12 "$pak" 2>/dev/null | od -An -tu1)   # 12 byte values
    [ "$#" = 12 ] && [ "$1 $2 $3 $4" = "80 65 67 75" ] || return 1
    ofs=$(($5 + $6 * 256 + $7 * 65536 + ${8} * 16777216))
    len=$((${9} + ${10} * 256 + ${11} * 65536 + ${12} * 16777216))
    [ "$len" -gt 0 ] && [ "$len" -le 4194304 ] && [ $((len % 64)) = 0 ] || return 1
    tail -c +$((ofs + 1)) "$pak" 2>/dev/null | head -c "$len" 2>/dev/null | od -An -v -tu1 2>/dev/null | LC_ALL=C awk '
        function le(i) { return b[i] + 256 * (b[i+1] + 256 * (b[i+2] + 256 * b[i+3])) }
        { for (f = 1; f <= NF; f++) {
              b[n++] = $f + 0
              if (n < 64) continue
              n = 0
              name = ""
              for (i = 0; i < 56 && b[i]; i++) name = name sprintf("%c", b[i])
              if (!found && tolower(name) == "progs/v_light.mdl") { printf "%.0f %.0f\n", le(56), le(60); found = 1 }
        } }'
}

# A whole-looking pk3 holding the model: zip signature, at least 20000 bytes.
_bq_is_lg_pk3() {
    [ -f "$1" ] && [ $(($(wc -c <"$1"))) -ge 20000 ] && [ "$(head -c 4 "$1" | od -An -tx1 | tr -d ' \n')" = 504b0304 ]
}

_bq_le() {   # _bq_le <value> <bytes>: the value as raw little-endian bytes
    local v=$1 n=$2 s=""
    while [ "$n" -gt 0 ]; do s="$s\\$(printf %03o $((v & 255)))"; v=$((v >> 8)); n=$((n - 1)); done
    printf "$s"
}

# _bq_write_pk3 <file> <name inside> <out>: a one-entry, uncompressed zip. The CRC-32 is the one gzip writes in its
# trailer (same polynomial as zip), so nothing beyond gzip, od and the shell is needed.
_bq_write_pk3() {
    local src="$1" name="$2" out="$3" size nl crc
    size=$(($(wc -c <"$src"))); nl=${#name}
    set -- $(gzip -c -n <"$src" 2>/dev/null | tail -c 8 | head -c 4 | od -An -tu1)
    [ "$#" = 4 ] || return 1
    crc=$(($1 + $2 * 256 + $3 * 65536 + $4 * 16777216))
    {
        printf 'PK\003\004'; _bq_le 20 2; _bq_le 0 6; _bq_le 33 2; _bq_le "$crc" 4; _bq_le "$size" 4; _bq_le "$size" 4
        _bq_le "$nl" 2; _bq_le 0 2; printf %s "$name"; cat "$src"
        printf 'PK\001\002'; _bq_le 20 2; _bq_le 20 2; _bq_le 0 6; _bq_le 33 2; _bq_le "$crc" 4; _bq_le "$size" 4
        _bq_le "$size" 4; _bq_le "$nl" 2; _bq_le 0 16; printf %s "$name"
        printf 'PK\005\006'; _bq_le 0 4; _bq_le 1 2; _bq_le 1 2; _bq_le $((46 + nl)) 4; _bq_le $((30 + nl + size)) 4; _bq_le 0 2
    } >"$out" 2>/dev/null && [ $(($(wc -c <"$out"))) = $((98 + 2 * nl + size)) ]
}

# bq_restore_stock_lg <root>: <root>/id1/pak0.pak -> <root>/BakersfieldQuake/zzzz_stock_lg.pk3. Run on every launch:
# does nothing when the pk3 is already there, and never fails (the game just keeps the mod's model). A loose
# progs/v_light.mdl (from an older launcher, or put there by the player) is packed into the pk3 and removed, and the
# empty folders left behind are deleted.
bq_restore_stock_lg() {
    local gd="$1/BakersfieldQuake" pk3 loose mdl tmp pak ofs len d
    pk3="$gd/zzzz_stock_lg.pk3" loose="$gd/progs/v_light.mdl" mdl="" tmp="$gd/stock_lg.$$.tmp"
    if _bq_is_mdl "$loose"; then
        mdl="$loose"
    elif ! _bq_is_lg_pk3 "$pk3" && pak="$(_bq_pick "$1/id1" pak0.pak)"; then
        read -r ofs len <<<"$(_bq_pak_lg_entry "$pak")"
        case "$ofs/$len" in /*|*/|*[!0-9/]*) len="" ;; esac
        # the copy must have the exact length the pak lists (a cut-off pak gives fewer bytes)
        if [ -n "$len" ] && [ "$len" -le 1048576 ] && mkdir -p "$gd" 2>/dev/null &&
                tail -c +$((ofs + 1)) "$pak" 2>/dev/null | head -c "$len" 2>/dev/null >"$tmp.mdl" &&
                [ $(($(wc -c <"$tmp.mdl"))) = "$len" ] && _bq_is_mdl "$tmp.mdl"; then
            mdl="$tmp.mdl"
        else
            echo "  warning: could not copy the original lightning gun model out of $pak; keeping the mod's." >&2
        fi
    fi
    if [ -n "$mdl" ]; then
        if _bq_write_pk3 "$mdl" progs/v_light.mdl "$tmp" && _bq_is_lg_pk3 "$tmp" && mv -f "$tmp" "$pk3" 2>/dev/null; then
            [ "$mdl" = "$loose" ] || echo "Restored Quake's original lightning gun model from your pak0.pak."
        else
            echo "  warning: could not write $pk3; keeping the mod's lightning gun." >&2
        fi
    fi
    rm -f "$tmp" "$tmp.mdl" 2>/dev/null
    _bq_is_lg_pk3 "$pk3" && rm -f "$loose" 2>/dev/null
    # Packages up to v1.172 shipped quake15/progs/: copies of q15.pk3 entries, plus a few unused "- Copy" models. The
    # updater deletes the files it still tracks, never the folders. Only these names go, then the folders if empty.
    for d in "gib_sBoss.mdl" "QC/g_shot.mdl" "QC/p_ssg.log" "QC/p_ssg.md3" "QC/v_shot2.mdl" "centered/QC/v_shot2.mdl" "centered/v_laserg.mdl" "centered/v_light.mdl" "centered/v_nail.mdl" "centered/v_nail2 - Copy.mdl" "centered/v_nail2.mdl" "centered/v_nail2_barrel.mdl" "centered/v_nail2_barrel.mdl_0.png" "centered/v_nail2_barrel.mdl_0_glow.png" "centered/v_rock.mdl" "centered/v_rock2 - Copy.mdl" "centered/v_rock2.mdl" "centered/v_shot - Copy.mdl" "centered/v_shot.mdl" "centered/v_shot2 - Copy (2).mdl" "centered/v_shot2 - Copy.mdl" "centered/v_shot2.mdl" "centered/v_shot_doom.mdl"; do
        rm -f "$1/quake15/progs/$d" 2>/dev/null
    done
    for d in "$gd/progs" "$1/quake15/progs/centered/QC" "$1/quake15/progs/centered" "$1/quake15/progs/QC" "$1/quake15/progs"; do
        rmdir "$d" 2>/dev/null
    done
    return 0
}
