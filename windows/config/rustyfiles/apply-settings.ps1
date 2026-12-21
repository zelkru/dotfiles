<#
.SYNOPSIS
  Merges settings-overlay.toml into the rustyfiles settings, keeping every other key.
  rustyfiles rewrites its settings when it exits, so it must not be running (also not in the tray).
  The file only exists after rustyfiles has been started once: open it, close it, then run this.
#>
param([string]$SettingsPath = "$env:APPDATA\rustyfiles\settings.toml")

if (-not (Test-Path $SettingsPath)) {
    Write-Warning 'rustyfiles settings not found: start rustyfiles once, close it, and run this again.'
    return
}
if ($SettingsPath -like "$env:APPDATA*" -and (Get-Process rustyfiles -ErrorAction SilentlyContinue)) {
    Write-Warning 'rustyfiles is running: exit it from the tray icon ("Exit"), then run this again.'
    return
}

$overlay = (Get-Content (Join-Path $PSScriptRoot 'settings-overlay.toml') -Raw).Replace('%USERPROFILE%', $env:USERPROFILE).Replace("`r`n", "`n")
$text = (Get-Content $SettingsPath -Raw).Replace("`r`n", "`n")

# Drop the old definition of every key in the overlay (single-line values and arrays, even multi-line)
foreach ($m in [regex]::Matches($overlay, '(?m)^([a-z_0-9]+)[ \t]*=')) {
    $text = [regex]::Replace($text, "(?m)^$($m.Groups[1].Value)[ \t]*=[ \t]*(?:\[[^\]]*\]|[^\n]*)\n", '')
}

# Top-level keys must come before the first [table]
$kept = ($overlay -split "`n" | Where-Object { $_ -notmatch '^\s*#' -and $_.Trim() }) -join "`n"
$firstTable = [regex]::Match($text, '(?m)^\[')
$text = if ($firstTable.Success) { $text.Insert($firstTable.Index, $kept + "`n`n") } else { $text.TrimEnd() + "`n" + $kept + "`n" }

Copy-Item $SettingsPath "$SettingsPath.bak" -Force
[IO.File]::WriteAllText($SettingsPath, $text, [Text.UTF8Encoding]::new($false))
Write-Host "rustyfiles settings updated (backup: $SettingsPath.bak)"

# My bookmarks bar entries: bookmarks.json sits next to settings.toml. %USERPROFILE% becomes the real
# profile folder, with its backslashes doubled because the file is JSON.
$bookmarks = Join-Path $PSScriptRoot 'bookmarks.json'
if (Test-Path $bookmarks) {
    $json = (Get-Content $bookmarks -Raw).Replace('%USERPROFILE%', $env:USERPROFILE.Replace('\', '\\'))
    $target = Join-Path (Split-Path $SettingsPath) 'bookmarks.json'
    [IO.File]::WriteAllText($target, $json, [Text.UTF8Encoding]::new($false))
    Write-Host "rustyfiles bookmarks written: $target"
}
