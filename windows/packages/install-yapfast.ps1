# Downloads the latest YapFast release (unofficial Rust Discord client) and starts its installer.
# There is no winget package, so the installer comes from github.com/yapfast/yapfast. The installer
# is per-user (no admin) and not code-signed yet: SmartScreen asks "More info" > "Run anyway".
# In the installer, untick "start with Windows" if you do not want it at login.
if (Test-Path "$env:LOCALAPPDATA\Programs\Yapfast") { Write-Host 'YapFast already installed, skipping.'; return }

$release = Invoke-RestMethod 'https://api.github.com/repos/yapfast/yapfast/releases/latest' -Headers @{ 'User-Agent' = 'dotfiles' }
$asset = $release.assets | Where-Object name -like 'Yapfast-*-windows-x64-setup.exe' | Select-Object -First 1
if (-not $asset) { Write-Warning 'YapFast installer not found in the latest release.'; return }

$file = Join-Path $env:TEMP $asset.name
Invoke-WebRequest $asset.browser_download_url -OutFile $file
Write-Host "Starting $($asset.name) ($($release.tag_name))"
Start-Process $file -Wait
Remove-Item $file -ErrorAction SilentlyContinue