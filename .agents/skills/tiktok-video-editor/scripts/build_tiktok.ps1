param(
    [Parameter(Mandatory = $true)][string]$ClipA,
    [Parameter(Mandatory = $true)][string]$ClipB,
    [Parameter(Mandatory = $true)][string]$ClipC,
    [Parameter(Mandatory = $true)][string]$ClipD1,
    [string]$ClipD2 = "",
    [Parameter(Mandatory = $true)][string]$OutputPath,
    [bool]$UseBgm = $true,
    [double]$BgmVolume = 0.07,
    [string]$Preset = "superfast",
    [string]$OverlayPng = "",
    [double]$IntroHookCut = 2.25,
    [double]$IntroBroll1Start = 0.00,
    [double]$IntroBroll1End = 2.00,
    [double]$IntroBroll2Start = 2.00,
    [double]$IntroBroll2End = 3.75,
    [double]$DetailStartCut = 1.75,
    [double]$DetailEndCut = 7.50,
    [double]$DetailBrollStart = 3.75
)

$ErrorActionPreference = "Stop"
$inv = [System.Globalization.CultureInfo]::InvariantCulture

function Find-Tool($name) {
    $cmd = Get-Command $name -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $wingetMatch = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter "$name.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
    if ($wingetMatch) { return $wingetMatch }
    throw "Could not find $name.exe in PATH or WinGet Packages."
}

$ffmpeg = Find-Tool "ffmpeg"
$ffprobe = Find-Tool "ffprobe"

if ([string]::IsNullOrWhiteSpace($ClipD2)) { $ClipD2 = $ClipD1 }

function Get-Duration([string]$path) {
    $raw = & $ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 $path
    return [double]::Parse($raw.Trim(), $inv)
}

function Fmt([double]$val) {
    return $val.ToString("0.###", $inv)
}

$durA = Get-Duration $ClipA
$durB = Get-Duration $ClipB
$durC = Get-Duration $ClipC
$durD2 = Get-Duration $ClipD2

$dV1a = $IntroBroll1End - $IntroBroll1Start
$dV1b = $IntroBroll2End - $IntroBroll2Start
$mcResumeA = $IntroHookCut + $dV1a + $dV1b - 0.75

if ($mcResumeA -ge ($durA - 0.5)) {
    throw "Intro B-roll too long for ClipA ($durA s). mcResumeA=$mcResumeA"
}

$o1 = $IntroHookCut - 0.25
$o2 = $o1 + $dV1a - 0.25
$o3 = $o2 + $dV1b - 0.25
$o4 = $durA - 0.15
$o5 = $durA + $durB - 0.30
$o6 = $o5 + $DetailStartCut - 0.25

$dV5Needed = $DetailEndCut - $DetailStartCut + 0.50
$detailBrollEnd = $DetailBrollStart + $dV5Needed
if ($detailBrollEnd -gt $durD2) {
    $detailBrollEnd = $durD2
    $DetailBrollStart = [Math]::Max(0.0, $durD2 - $dV5Needed)
}
$o7 = $o5 + $DetailEndCut

$outDir = Split-Path -Parent $OutputPath
if ($outDir -and -not (Test-Path -LiteralPath $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}

$inputs = @("-y", "-i", $ClipA, "-i", $ClipB, "-i", $ClipC, "-i", $ClipD1)
$d2Index = 3
if ($ClipD2 -ne $ClipD1) {
    $inputs += @("-i", $ClipD2)
    $d2Index = 4
}
$pngIndex = -1
if (-not [string]::IsNullOrWhiteSpace($OverlayPng)) {
    $inputs += @("-loop", "1", "-t", (Fmt $dV5Needed), "-i", $OverlayPng)
    $pngIndex = $d2Index + 1
}

$scaleNorm = "scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,fps=24,settb=AVTB"

$v5Chain = "[$d2Index`:v]trim=$(Fmt $DetailBrollStart):$(Fmt $detailBrollEnd),setpts=PTS-STARTPTS,$scaleNorm"
if ($pngIndex -ge 0) {
    $v5Chain += "[v5_raw];[v5_raw][$pngIndex`:v]overlay=0:0:shortest=1,fps=24,settb=AVTB[v5]"
} else {
    $v5Chain += "[v5]"
}

$filterParts = @(
    "[0:v]trim=0:$(Fmt $IntroHookCut),setpts=PTS-STARTPTS,$scaleNorm[v0]",
    "[3:v]trim=$(Fmt $IntroBroll1Start):$(Fmt $IntroBroll1End),setpts=PTS-STARTPTS,$scaleNorm[v1a]",
    "[3:v]trim=$(Fmt $IntroBroll2Start):$(Fmt $IntroBroll2End),setpts=PTS-STARTPTS,$scaleNorm[v1b]",
    "[0:v]trim=$(Fmt $mcResumeA):$(Fmt $durA),setpts=PTS-STARTPTS,$scaleNorm[v2]",
    "[1:v]setpts=PTS-STARTPTS,$scaleNorm[v3]",
    "[2:v]trim=0:$(Fmt $DetailStartCut),setpts=PTS-STARTPTS,$scaleNorm[v4]",
    $v5Chain,
    "[2:v]trim=$(Fmt $DetailEndCut):$(Fmt $durC),setpts=PTS-STARTPTS,$scaleNorm[v6]",
    "[v0][v1a]xfade=transition=fade:duration=0.25:offset=$(Fmt $o1)[x1]",
    "[x1][v1b]xfade=transition=smoothleft:duration=0.25:offset=$(Fmt $o2)[x2]",
    "[x2][v2]xfade=transition=fade:duration=0.25:offset=$(Fmt $o3)[x3]",
    "[x3][v3]xfade=transition=smoothleft:duration=0.15:offset=$(Fmt $o4)[x4]",
    "[x4][v4]xfade=transition=smoothleft:duration=0.15:offset=$(Fmt $o5)[x5]",
    "[x5][v5]xfade=transition=fade:duration=0.25:offset=$(Fmt $o6)[x6]",
    "[x6][v6]xfade=transition=fade:duration=0.25:offset=$(Fmt $o7),format=yuv420p[vout]",
    "[0:a]aresample=48000[a0]",
    "[1:a]aresample=48000[a1]",
    "[2:a]aresample=48000[a2]",
    "[a0][a1]acrossfade=d=0.15:c1=tri:c2=tri[a01]"
)

if ($UseBgm) {
    $bgm1FadeStart = [Math]::Max(0.0, $o4 - 0.55)
    $bgm2FadeOutStart = [Math]::Max(0.0, $durC - 1.50)
    $o5Ms = [Math]::Round($o5 * 1000)
    $filterParts += @(
        "[a01][a2]acrossfade=d=0.15:c1=tri:c2=tri[voice]",
        "[3:a]aresample=48000,aloop=loop=-1:size=2000000,atrim=0:$(Fmt $o4),asetpts=PTS-STARTPTS,volume=$(Fmt $BgmVolume),afade=t=out:st=$(Fmt $bgm1FadeStart):d=0.55[bgm1]",
        "[$d2Index`:a]aresample=48000,aloop=loop=-1:size=2000000,atrim=0:$(Fmt $durC),asetpts=PTS-STARTPTS,volume=$(Fmt $BgmVolume),afade=t=in:st=0:d=0.40,afade=t=out:st=$(Fmt $bgm2FadeOutStart):d=1.50,adelay=${o5Ms}|${o5Ms}[bgm2]",
        "[voice][bgm1][bgm2]amix=inputs=3:duration=first:normalize=0[aout]"
    )
} else {
    $filterParts += "[a01][a2]acrossfade=d=0.15:c1=tri:c2=tri[aout]"
}

$filterComplex = $filterParts -join ";"

$ffArgs = $inputs + @(
    "-filter_complex", $filterComplex,
    "-map", "[vout]",
    "-map", "[aout]",
    "-c:v", "libx264",
    "-profile:v", "high",
    "-pix_fmt", "yuv420p",
    "-preset", $Preset,
    "-crf", "18",
    "-r", "24",
    "-c:a", "aac",
    "-b:a", "192k",
    "-movflags", "+faststart",
    $OutputPath
)

& $ffmpeg @ffArgs
if ($LASTEXITCODE -ne 0) {
    throw "ffmpeg failed with exit code $LASTEXITCODE"
}

$outDur = Get-Duration $OutputPath
Write-Output "DONE: $OutputPath (duration: $(Fmt $outDur)s)"
