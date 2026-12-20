# Runs the installers I keep on the backup drive for the programs winget does not have
# (LiMusic, rustyfiles, YapFast). Put each installer in <backup drive>\setup\installers\ first.
# They are not code-signed, so SmartScreen may ask "More info" > "Run anyway"; rustyfiles is also
# flagged by Defender as a false positive (see the rustyfiles README), so check the hash first.
$backup = Get-Volume | Where-Object FileSystemLabel -eq 'Backup' | Select-Object -First 1
if (-not $backup) { Write-Warning 'Backup drive (label "Backup") not found, skipping.'; return }

$dir = "$($backup.DriveLetter):\setup\installers"
if (-not (Test-Path $dir)) { Write-Warning "No installers folder: $dir"; return }

$files = Get-ChildItem $dir -File -Include *.exe, *.msi -Recurse
if (-not $files) { Write-Warning "No installers found in $dir"; return }

foreach ($f in $files) {
    $answer = Read-Host "Install $($f.Name)? [Y/n]"
    if ($answer -match '^(n|no)$') { continue }
    Write-Host "Starting $($f.Name)"
    Start-Process $f.FullName -Wait
}
