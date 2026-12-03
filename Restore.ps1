[CmdletBinding()]
param([string]$CinematicsPath)

. "$PSScriptRoot\Common.ps1"
Assert-GameClosed
$folder = Get-CinematicsFolder $CinematicsPath
$backupDir = Join-Path $folder 'Backups'
if (-not (Test-Path -LiteralPath $backupDir -PathType Container)) { throw 'Backups folder not found.' }
$backups = @(Get-CampaignVideos $backupDir)
if ($backups.Count -eq 0) { throw 'No original campaign videos found in Backups.' }
Write-Warning 'Restoring overwrites current cinematics with backed-up versions. If the game has updated, verify the backups are still appropriate.'
if ((Read-Host "Restore $($backups.Count) original video(s)? [y/N]") -ne 'y') { return }

$restored = 0; $failed = 0; $skipped = 0
foreach ($backup in $backups) {
    $destination = Join-Path $folder $backup.Name
    $temp = Join-Path $backupDir ("restore-" + [guid]::NewGuid().ToString() + '.mp4')
    $displaced = Join-Path $backupDir ("replaced-" + [guid]::NewGuid().ToString() + '.mp4')
    try {
        Assert-GameClosed
        $originalHash = (Get-FileHash -LiteralPath $backup.FullName).Hash
        if ((Test-Path -LiteralPath $destination -PathType Leaf) -and
            (Get-FileHash -LiteralPath $destination).Hash -eq $originalHash) {
            $skipped++; continue
        }
        Copy-Item -LiteralPath $backup.FullName -Destination $temp
        if ((Get-FileHash -LiteralPath $temp).Hash -ne $originalHash) { throw 'Backup copy failed verification.' }
        if (Test-Path -LiteralPath $destination) {
            [System.IO.File]::Replace($temp, $destination, $displaced)
            Remove-Item -LiteralPath $displaced
        } else {
            Move-Item -LiteralPath $temp -Destination $destination
        }
        $restored++
        Write-Host "Restored $($backup.Name)" -ForegroundColor Green
    } catch {
        $failed++
        Write-Warning "$($backup.Name): $($_.Exception.Message)"
    } finally {
        if ((Test-Path -LiteralPath $destination) -and (Test-Path -LiteralPath $temp)) {
            Remove-Item -LiteralPath $temp -ErrorAction SilentlyContinue
        }
    }
}
Write-Host "Restored: $restored | Already original: $skipped | Failed: $failed"
Write-Host 'Backups retained.'
if ($failed -gt 0) { exit 1 }
