# BAKOQUAKE - find Quake's pak0.pak/pak1.pak and copy them into <package>\id1\ (Windows).
# Called by the Windows launcher:  powershell -NoProfile -ExecutionPolicy Bypass -File tools\find-quake-paks.ps1 -Root <package>
#
# Looks in Steam (registry + library folders), GOG (registry), the usual install folders on every drive, then
# %USERPROFILE%\Downloads. Wants an id1 folder holding BOTH pak0 and pak1: the 2021 rerelease ships only a
# different pak0.pak, so rerelease / "Quake Enhanced" folders are skipped. Exit code 0 = paks are in place.
#
# With the paks in place it also puts Quake's original first-person lightning gun back (Restore-StockLightningGun), so
# Play.cmd and Start Server.cmd call it again whenever BakersfieldQuake\zzzz_stock_lg.pk3 is missing.
param([Parameter(Mandatory = $true)][string]$Root)

$ErrorActionPreference = 'SilentlyContinue'
$Pak0Md5 = '5906E5998FC3D896DDAF5E6A62E03ABB'   # Quake 1.06 pak0.pak
$Pak1Md5 = 'D76B3E5678F0B64AC74CE5E340E6A685'   # Quake pak1.pak (registered)
$Root = (Resolve-Path $Root).Path.TrimEnd('\')

# A whole-looking Quake model: "IDPO", version 6, at least 20000 bytes (id's lightning gun is 56204). Not pinned to one
# hash, so any genuine pak edition is accepted, and a larger model the player put there on purpose is left alone.
function Test-Mdl ([string]$path) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $false }
    $s = [IO.File]::OpenRead($path)
    try {
        $h = New-Object byte[] 8
        return $s.Length -ge 20000 -and $s.Read($h, 0, 8) -eq 8 -and
            [BitConverter]::ToString($h) -eq '49-44-50-4F-06-00-00-00'
    } finally { $s.Close() }
}

# A whole-looking pk3 holding the model: zip signature, at least 20000 bytes.
function Test-LgPk3 ([string]$path) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $false }
    $s = [IO.File]::OpenRead($path)
    try {
        $h = New-Object byte[] 4
        return $s.Length -ge 20000 -and $s.Read($h, 0, 4) -eq 4 -and [BitConverter]::ToString($h) -eq '50-4B-03-04'
    } finally { $s.Close() }
}

# The mod's base pk3s replace progs/v_light.mdl. id's original is copied out of the player's own id1\pak0.pak into
# BakersfieldQuake\zzzz_stock_lg.pk3, which sorts after every zz_ overlay and so beats them all (id Software data:
# never committed or packaged). It used to be a loose BakersfieldQuake\progs\v_light.mdl, but any loose progs\ folder
# makes the engine look on disk for about 40 optional files per model texture (fs_dircache only skips first-level
# folders that do not exist): about 10 s per map load. So a loose copy (from an older launcher, or put there by the
# player) is packed into the pk3 and removed, and the empty folders left behind are deleted. Never throws: the game
# just keeps the mod's model.
function Restore-StockLightningGun {
    $gd = "$Root\BakersfieldQuake"
    $out = "$gd\zzzz_stock_lg.pk3"
    $loose = "$gd\progs\v_light.mdl"
    $tmp = "$gd\stock_lg.$PID.tmp"
    try {
        $data = $null
        if (Test-Mdl $loose) {
            $data = [IO.File]::ReadAllBytes($loose)
        } elseif (-not (Test-LgPk3 $out)) {
            # Pak header: "PACK", dir offset, dir length. Each 64-byte entry: name[56], offset, length.
            $pak = [IO.File]::OpenRead("$Root\id1\pak0.pak")
            try {
                $r = New-Object IO.BinaryReader $pak
                if ([Text.Encoding]::ASCII.GetString($r.ReadBytes(4)) -ne 'PACK') { throw 'pak0.pak is not a pak file' }
                $dirOfs = [long]$r.ReadUInt32()
                $dirLen = [long]$r.ReadUInt32()
                if ($dirLen % 64 -or $dirLen -gt 4MB -or $dirOfs + $dirLen -gt $pak.Length) { throw 'pak0.pak is damaged' }
                $pak.Position = $dirOfs
                $dir = $r.ReadBytes([int]$dirLen)
                for ($i = 0; $i -lt $dir.Length; $i += 64) {
                    if ([Text.Encoding]::ASCII.GetString($dir, $i, 56).Split([char]0)[0] -ne 'progs/v_light.mdl') { continue }
                    $ofs = [long][BitConverter]::ToUInt32($dir, $i + 56)
                    $len = [long][BitConverter]::ToUInt32($dir, $i + 60)
                    if ($len -gt 1MB -or $ofs + $len -gt $pak.Length) { throw 'pak0.pak is damaged' }
                    $pak.Position = $ofs
                    $data = $r.ReadBytes([int]$len)
                    break
                }
            } finally { $pak.Close() }
            if (-not $data) { throw 'pak0.pak has no progs/v_light.mdl' }
            [IO.File]::WriteAllBytes($tmp, $data)
            $ok = Test-Mdl $tmp
            Remove-Item -LiteralPath $tmp -Force
            if (-not $ok) { throw 'progs/v_light.mdl in pak0.pak is not a Quake model' }
        }
        if ($data) {
            Add-Type -AssemblyName System.IO.Compression
            [void][IO.Directory]::CreateDirectory($gd)
            $fs = [IO.File]::Open($tmp, [IO.FileMode]::Create)
            try {
                $zip = New-Object IO.Compression.ZipArchive($fs, [IO.Compression.ZipArchiveMode]::Create)
                $e = $zip.CreateEntry('progs/v_light.mdl', [IO.Compression.CompressionLevel]::NoCompression)
                $w = $e.Open(); $w.Write($data, 0, $data.Length); $w.Close()
                $zip.Dispose()
            } finally { $fs.Close() }
            if (-not (Test-LgPk3 $tmp)) { throw 'the pk3 came out damaged' }
            Move-Item -LiteralPath $tmp -Destination $out -Force -ErrorAction Stop
            if (-not (Test-Path -LiteralPath $loose)) { Write-Host "Restored Quake's original lightning gun model from your pak0.pak." }
        }
    } catch {
        Write-Host "  warning: could not restore the original lightning gun model: $_"
        Remove-Item -LiteralPath $tmp -Force
    }
    if (Test-LgPk3 $out) { Remove-Item -LiteralPath $loose -Force }
    # Packages up to v1.172 shipped quake15\progs\: copies of q15.pk3 entries, plus a few unused "- Copy" models. The
    # updater deletes the files it still tracks, never the folders. Only these names go, then the folders if empty.
    foreach ($f in @('gib_sBoss.mdl', 'QC\g_shot.mdl', 'QC\p_ssg.log', 'QC\p_ssg.md3', 'QC\v_shot2.mdl', 'centered\QC\v_shot2.mdl', 'centered\v_laserg.mdl', 'centered\v_light.mdl', 'centered\v_nail.mdl', 'centered\v_nail2 - Copy.mdl', 'centered\v_nail2.mdl', 'centered\v_nail2_barrel.mdl', 'centered\v_nail2_barrel.mdl_0.png', 'centered\v_nail2_barrel.mdl_0_glow.png', 'centered\v_rock.mdl', 'centered\v_rock2 - Copy.mdl', 'centered\v_rock2.mdl', 'centered\v_shot - Copy.mdl', 'centered\v_shot.mdl', 'centered\v_shot2 - Copy (2).mdl', 'centered\v_shot2 - Copy.mdl', 'centered\v_shot2.mdl', 'centered\v_shot_doom.mdl')) {
        Remove-Item -LiteralPath "$Root\quake15\progs\$f" -Force
    }
    foreach ($d in @("$gd\progs", "$Root\quake15\progs\centered\QC", "$Root\quake15\progs\centered", "$Root\quake15\progs\QC", "$Root\quake15\progs")) {
        try { [IO.Directory]::Delete($d) } catch { }   # not recursive: only an empty folder goes
    }
}

if ((Test-Path "$Root\id1\pak0.pak") -and (Test-Path "$Root\id1\pak1.pak")) {
    Restore-StockLightningGun
    exit 0
}

function Get-CandidateDirs {
    # Steam: install path from the registry, plus every library folder in libraryfolders.vdf.
    $steams = @(
        (Get-ItemProperty 'HKCU:\Software\Valve\Steam').SteamPath,
        (Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam').InstallPath,
        (Get-ItemProperty 'HKLM:\SOFTWARE\Valve\Steam').InstallPath
    ) | Where-Object { $_ } | ForEach-Object { $_ -replace '/', '\' } | Select-Object -Unique
    foreach ($s in $steams) {
        "$s\steamapps\common\Quake"
        $vdf = "$s\steamapps\libraryfolders.vdf"
        if (Test-Path $vdf) {
            Select-String -Path $vdf -Pattern '^\s*"path"\s*"(.+)"\s*$' | ForEach-Object {
                ($_.Matches[0].Groups[1].Value -replace '\\\\', '\') + '\steamapps\common\Quake'
            }
        }
    }
    # GOG: each installed game has a key with gameName + path.
    foreach ($k in 'HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games', 'HKLM:\SOFTWARE\GOG.com\Games') {
        Get-ChildItem $k | ForEach-Object {
            $g = Get-ItemProperty $_.PSPath
            if ($g.gameName -like 'Quake*' -and $g.gameName -notlike '*Enhanced*' -and $g.path) { $g.path }
        }
    }
    # Usual folders on every drive (same list Quakestarter checks, original-game entries only).
    $tops = @('Program Files (x86)', 'Program Files', 'Games', '')
    $subs = @('Quake', 'Steam\steamapps\common\Quake', 'GOG Games\Quake', 'GOG Galaxy\Games\Quake')
    foreach ($drive in (Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Root -match '^[A-Z]:\\$' })) {
        foreach ($t in $tops) { foreach ($s in $subs) { Join-Path (Join-Path $drive.Root $t) $s } }
    }
}

# Given a folder, return the id1 folder under it (or the folder itself) that holds pak0 + pak1.
function Find-Id1 ([string]$dir) {
    foreach ($d in @($dir, (Join-Path $dir 'id1'))) {
        if ($d -match 'rerelease|Quake Enhanced') { continue }
        if ((Test-Path -LiteralPath "$d\pak0.pak") -and (Test-Path -LiteralPath "$d\pak1.pak")) { return $d }
    }
    return $null
}

Write-Host 'Looking for your Quake pak0.pak / pak1.pak...'
$found = $null
foreach ($c in (Get-CandidateDirs | Select-Object -Unique)) {
    if ($c.TrimEnd('\') -eq $Root) { continue }
    $found = Find-Id1 $c
    if ($found) { break }
}

if (-not $found) {
    $dl = Join-Path $env:USERPROFILE 'Downloads'
    if (Test-Path $dl) {
        Write-Host '  not in the usual install folders; checking Downloads...'
        foreach ($p in (Get-ChildItem -LiteralPath $dl -Recurse -Depth 5 -Filter 'pak0.pak' -File)) {
            if ($p.DirectoryName -like "$Root*") { continue }
            $found = Find-Id1 $p.DirectoryName
            if ($found) { break }
        }
    }
}

if (-not $found) {
    Write-Host '  no Quake install found.'
    # The launcher console may be hidden (PLAY BAKERSFIELDQUAKE.exe), so also say it in a dialog.
    try {
        Add-Type -AssemblyName System.Windows.Forms
        [System.Windows.Forms.MessageBox]::Show(
            "Couldn't find Quake's pak0.pak and pak1.pak (looked in Steam, GOG and Downloads).`n`n" +
            "Copy them from your own Quake install into:`n$Root\id1\", 'BAKOQUAKE') | Out-Null
    } catch {}
    exit 1
}

Write-Host "  found: $found"
if ((Get-FileHash -LiteralPath "$found\pak0.pak" -Algorithm MD5).Hash -ne $Pak0Md5) {
    Write-Host '  warning: pak0.pak is not the Quake 1.06 version; trying it anyway.'
}
if ((Get-FileHash -LiteralPath "$found\pak1.pak" -Algorithm MD5).Hash -ne $Pak1Md5) {
    Write-Host '  warning: pak1.pak does not match the known registered pak1; trying it anyway.'
}
New-Item -ItemType Directory -Force -Path "$Root\id1" | Out-Null
Copy-Item -LiteralPath "$found\pak0.pak" "$Root\id1\pak0.pak" -ErrorAction Stop
Copy-Item -LiteralPath "$found\pak1.pak" "$Root\id1\pak1.pak" -ErrorAction Stop
Write-Host "  copied pak0.pak + pak1.pak into $Root\id1\"
Restore-StockLightningGun
exit 0
