[CmdletBinding()]
param(
    [string]$CinematicsPath,
    [ValidateSet('32:9','3440:1440','2560:1080')]
    [string]$AspectRatio,
    [string]$FileName,
    [switch]$All
)

. "$PSScriptRoot\Common.ps1"
Assert-GameClosed
$folder = Get-CinematicsFolder $CinematicsPath
if ($All -and $FileName) { throw 'Choose -All or -FileName, not both.' }

if (-not $AspectRatio) {
    Write-Host '1. 32:9 (tested padding method)'
    Write-Host '2. 3440x1440 (experimental)'
    Write-Host '3. 2560x1080 (experimental)'
    switch (Read-Host 'Select display [1/2/3]') {
        '1' { $AspectRatio = '32:9' }
        '2' { $AspectRatio = '3440:1440' }
        '3' { $AspectRatio = '2560:1080' }
        default { throw 'Invalid selection.' }
    }
}
$ratio = $AspectRatio.Split(':')
$numerator = [int]$ratio[0]
$denominator = [int]$ratio[1]

$videos = @(Get-CampaignVideos $folder)
if (-not $All -and -not $FileName) {
    $choice = Read-Host 'Patch a single test cinematic (T, default) or all cinematics (A)?'
    if ($choice -eq 'A') { $All = $true }
    elseif ($choice -eq 'T' -or -not $choice) { $FileName = 'c01pol.mp4' }
    else { throw 'Invalid selection.' }
}
if (-not $All) { $videos = @($videos | Where-Object { $_.Name -eq $FileName }) }
if ($videos.Count -eq 0) { throw 'No matching campaign cinematics found.' }

$ffmpeg = Get-Command ffmpeg.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
$ffprobe = Get-Command ffprobe.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $ffmpeg -or -not $ffprobe) {
    if ((Read-Host 'FFmpeg/FFprobe missing. Install Gyan.FFmpeg using WinGet? [y/N]') -ne 'y') {
        throw 'Install FFmpeg and FFprobe or add them to PATH, then retry.'
    }
    if (-not (Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue)) {
        throw 'WinGet unavailable. Install FFmpeg manually from ffmpeg.org.'
    }
    & winget.exe install --id Gyan.FFmpeg -e
    if ($LASTEXITCODE -ne 0) { throw 'WinGet installation did not succeed.' }
    $env:Path += ';' + [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
    $ffmpeg = Get-Command ffmpeg.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $ffprobe = Get-Command ffprobe.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $ffmpeg -or -not $ffprobe) { throw 'Open a new PowerShell window and retry.' }
}
$script:ProbePath = $ffprobe.Source

$backupDir = Join-Path $folder 'Backups'
if ((Read-Host "Process $($videos.Count) video(s) in '$folder' at $AspectRatio? [y/N]") -ne 'y') { return }
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null
$done = 0; $skipped = 0; $failed = 0; $index = 0
foreach ($file in $videos) {
    $index++
    Write-Progress -Activity 'Iron Harvest cinematic patch' -Status "$index/$($videos.Count): $($file.Name)" -PercentComplete (100 * ($index - 1) / $videos.Count)
    $source = $file.FullName
    $backup = Join-Path $backupDir $file.Name
    $temp = Join-Path $backupDir ("work-" + [guid]::NewGuid().ToString() + '.mp4')
    $displaced = $null
    try {
        Assert-GameClosed
        $before = Get-MediaInfo $source
        $video = Get-VideoStream $before
        $sar = Get-OptionalProperty $video 'sample_aspect_ratio'
        if ($sar -and $sar -ne '1:1' -and $sar -ne 'N/A') { throw 'Non-square source pixels; refusing to alter framing.' }
        $height = [int]$video.height
        $width = [int](2 * [math]::Round(($height * $numerator / $denominator) / 2))
        if ($height % 2 -ne 0 -or $video.width % 2 -ne 0) { throw 'Odd source dimensions are not supported.' }
        if ($video.width -eq $width) {
            Write-Host "Skipping $($file.Name): already matches target width."
            $skipped++; continue
        }
        if ($video.width -gt $width) { throw 'Source wider than target; cropping is not permitted.' }
        if ((Test-Path -LiteralPath ($source + '.bak')) -and -not (Test-Path -LiteralPath $backup)) {
            throw 'Manual .mp4.bak found. Move it into Backups under the original name first.'
        }
        $hasBackup = Test-Path -LiteralPath $backup -PathType Leaf
        if ($hasBackup) {
            if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $backup).Hash) {
                Write-Warning "Skipping $($file.Name): existing backup differs. Restore or review the backup first."
                $skipped++; continue
            }
        }
        # Center on an even chroma boundary for yuv420p.
        $x = [int](2 * [math]::Floor(($width - $video.width) / 4))
        $filter = "pad=$($width):$($height):$($x):0:black,setsar=1"
        Write-Host "Converting $($file.Name): $($video.width)x$height -> $($width)x$height"
        & $ffmpeg.Source -hide_banner -nostdin -n -i $source -map 0 -c copy -c:v libx264 -vf $filter -preset fast -crf 18 -pix_fmt yuv420p -movflags +faststart $temp
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $temp)) { throw 'FFmpeg conversion failed.' }
        $after = Get-MediaInfo $temp
        Assert-Output $before $after $width $height
        Assert-GameClosed
        if ($hasBackup) {
            # Preserve the existing, verified identical original.
            $displaced = Join-Path $backupDir ("replaced-" + [guid]::NewGuid().ToString() + '.mp4')
            [System.IO.File]::Replace($temp, $source, $displaced)
            Remove-Item -LiteralPath $displaced
        } else {
            # Replace only after successful validation; keep the old file as backup.
            [System.IO.File]::Replace($temp, $source, $backup)
        }
        $done++
        Write-Host "Patched $($file.Name)" -ForegroundColor Green
    } catch {
        $failed++
        Write-Warning "$($file.Name): $($_.Exception.Message)"
        if (-not (Test-Path -LiteralPath $source)) {
            Write-Warning "Source missing; inspect Backups and temporary files before retrying. Stopping."
            break
        }
    } finally {
        if ((Test-Path -LiteralPath $source) -and (Test-Path -LiteralPath $temp)) {
            Remove-Item -LiteralPath $temp -ErrorAction SilentlyContinue
        }
    }
}
Write-Progress -Activity 'Iron Harvest cinematic patch' -Completed
Write-Host "Patched: $done | Skipped: $skipped | Failed: $failed"
Write-Host "Originals: $backupDir"
if ($failed -gt 0) { exit 1 }
