# Shared helpers for Windows PowerShell 5.1 and PowerShell 7.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-CinematicsFolder([string]$Path) {
    if (-not $Path) {
        $Path = Read-Host 'Enter the Iron Harvest Cinematics folder path (not a file)'
    }
    $Path = $Path.Trim().Trim('"')
    if (-not $Path) { throw 'No folder specified.' }
    $folder = Get-Item -LiteralPath $Path
    if (-not $folder.PSIsContainer) { throw 'Select a folder, not a file.' }
    $marker = Join-Path $folder.FullName 'c01pol.mp4'
    $backupMarker = Join-Path $folder.FullName 'Backups\c01pol.mp4'
    if (-not ((Test-Path -LiteralPath $marker -PathType Leaf) -or
              (Test-Path -LiteralPath $backupMarker -PathType Leaf))) {
        throw 'Cannot identify the Iron Harvest Cinematics folder (c01pol.mp4 missing).'
    }
    return $folder.FullName
}

function Get-CampaignVideos([string]$Folder) {
    Get-ChildItem -LiteralPath $Folder -File -Filter '*.mp4' |
        Where-Object { $_.Name -match '^c\d+[a-z]+\.mp4$' } |
        Sort-Object Name
}

function Assert-GameClosed {
    if (Get-Process -Name 'IronHarvest' -ErrorAction SilentlyContinue) {
        throw 'Close Iron Harvest before changing the game files.'
    }
}

function Get-MediaInfo([string]$File) {
    $json = & $script:ProbePath -v error -show_streams -show_format -of json $File
    if ($LASTEXITCODE -ne 0) { throw "FFprobe failed: $File" }
    return (($json -join [Environment]::NewLine) | ConvertFrom-Json)
}

function Get-VideoStream($Info) {
    $streams = @($Info.streams | Where-Object { $_.codec_type -eq 'video' })
    if ($streams.Count -ne 1) { throw 'Expected exactly one video stream.' }
    return $streams[0]
}

function Get-OptionalProperty($Object, [string]$Name) {
    $property = $Object.PSObject.Properties[$Name]
    if ($null -ne $property) { return $property.Value }
    return $null
}

function Assert-Output($Before, $After, [int]$Width, [int]$Height) {
    $v1 = Get-VideoStream $Before
    $v2 = Get-VideoStream $After
    if ($v2.width -ne $Width -or $v2.height -ne $Height -or $v2.codec_name -ne 'h264') {
        throw 'Unexpected output resolution or codec.'
    }
    $sar = Get-OptionalProperty $v2 'sample_aspect_ratio'
    if ($sar -ne '1:1') { throw 'Unexpected output pixel aspect ratio.' }
    if ($Before.streams.Count -ne $After.streams.Count) { throw 'Stream count changed.' }
    for ($i = 0; $i -lt $Before.streams.Count; $i++) {
        $a = $Before.streams[$i]
        $b = $After.streams[$i]
        if ($a.codec_type -ne $b.codec_type) { throw "Stream type changed at index $i." }
        if ($a.codec_type -ne 'video' -and $a.codec_name -ne $b.codec_name) {
            throw "Non-video codec changed at index $i."
        }
    }
    $frames1 = Get-OptionalProperty $v1 'nb_frames'
    $frames2 = Get-OptionalProperty $v2 'nb_frames'
    if ($frames1 -match '^\d+$' -and $frames2 -match '^\d+$' -and $frames1 -ne $frames2) {
        throw 'Video frame count changed.'
    }
    $d1 = Get-OptionalProperty $Before.format 'duration'
    $d2 = Get-OptionalProperty $After.format 'duration'
    if ($d1 -and $d2 -and [math]::Abs([double]$d1 - [double]$d2) -gt 0.15) {
        throw 'Duration changed by more than 0.15 seconds.'
    }
}
