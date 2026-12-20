<#
.SYNOPSIS
  Copies the dotfiles in this repo to where Windows programs read them.
  Use -Collect to go the other way: copy the live files back into the repo.
#>
param([switch]$Collect)

# $PSScriptRoot is windows/; shared/ lives next to it
$root = Split-Path $PSScriptRoot -Parent

# Dev folder layout: one folder per kind of project. config\ holds this repo and ash.
if (-not $Collect) {
    foreach ($d in 'config', 'code') {
        New-Item -ItemType Directory -Force "C:\dev\$d" | Out-Null
    }
}

$wtDir = Get-ChildItem "$env:LOCALAPPDATA\Packages" -Directory -Filter "Microsoft.WindowsTerminal_*" |
    Select-Object -First 1 -ExpandProperty FullName

# repo path (relative to the repo root) -> live path
$map = [ordered]@{
    'windows\config\fastfetch'                   = "$HOME\.config\fastfetch"
    'windows\config\git\config'                 = "$HOME\.config\git\config"
    'shared\git\allowed_signers'                 = "$HOME\.config\git\allowed_signers"
    'shared\git\ignore'                          = "$HOME\.config\git\ignore"
    'hooks'                                      = "$HOME\.config\git\hooks"
    'windows\config\mise'                          = "$HOME\.config\mise"
    'windows\config\powershell'                  = "$HOME\.config\powershell"
    'shared\starship.toml'                        = "$HOME\.config\starship\starship.toml"
    'windows\config\zed\settings.json'           = "$env:APPDATA\Zed\settings.json"
    'windows\config\zed\keymap.json'             = "$env:APPDATA\Zed\keymap.json"
    'windows\powershell\profile-stub.ps1'        = "$HOME\Documents\PowerShell\Microsoft.PowerShell_profile.ps1"
}
if ($wtDir) { $map['windows\windows-terminal\settings.json'] = "$wtDir\LocalState\settings.json" }

foreach ($rel in $map.Keys) {
    $repo = Join-Path $root $rel
    $live = $map[$rel]
    if ($Collect) { $from, $to = $live, $repo } else { $from, $to = $repo, $live }

    if (-not (Test-Path $from)) { Write-Warning "missing: $from"; continue }
    New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
    if ((Get-Item $from).PSIsContainer) {
        Copy-Item $from (Split-Path $to) -Recurse -Force
    } else {
        Copy-Item $from $to -Force   # file: exact target name (the profile stub gets renamed)
    }
    Write-Host "$from -> $to"
}

# mise: put its shims folder on the user PATH, so every program (not only this shell) finds the
# node, python, java... you install by hand with `mise use -g`. The folder comes from
# LOCALAPPDATA (or MISE_DATA_DIR), so it works for any username.
if (-not $Collect) {
    if (Get-Command mise -ErrorAction SilentlyContinue) {
        $data  = if ($env:MISE_DATA_DIR) { $env:MISE_DATA_DIR } else { Join-Path $env:LOCALAPPDATA 'mise' }
        $shims = Join-Path $data 'shims'
        $userPath = @([Environment]::GetEnvironmentVariable('Path', 'User') -split ';' | Where-Object { $_ })
        if ($userPath -notcontains $shims) {
            # first, so mise's python wins over the Microsoft Store python stub in WindowsApps
            [Environment]::SetEnvironmentVariable('Path', (@($shims) + $userPath) -join ';', 'User')
            Write-Host "Added to the user PATH: $shims"
        }
        if (($env:Path -split ';') -notcontains $shims) { $env:Path = "$shims;$env:Path" }
    } else {
        Write-Warning 'mise not found: open a new terminal after install-packages.ps1 and run this again.'
    }
}

# Ash theme for Zed: its own public repo, cloned next to this one and kept up to date
if (-not $Collect) {
    $ash = Join-Path (Split-Path $root -Parent) 'ash'
    # same owner as this repo's origin, so a renamed GitHub account needs no edit here
    $ashUrl = (git -C $root remote get-url origin) -replace '[^/:]+$', 'ash.git'
    if (Test-Path "$ash\.git") { git -C $ash pull --ff-only -q } else { git clone -q $ashUrl $ash }
    if (Test-Path "$ash\zed\ash.json") {
        New-Item -ItemType Directory -Force "$env:APPDATA\Zed\themes" | Out-Null
        Copy-Item "$ash\zed\ash.json" "$env:APPDATA\Zed\themes\ash.json" -Force
        # rustyfiles theme: then pick it in Settings > Appearance (Theme folder: Ash, Theme: Black)
        if (Test-Path "$ash\rustyfiles\Ash") {
            New-Item -ItemType Directory -Force "$env:APPDATA\rustyfiles\themes" | Out-Null
            Copy-Item "$ash\rustyfiles\Ash" "$env:APPDATA\rustyfiles\themes" -Recurse -Force
        }
        # Limusic: Ash colors; turn on Settings > Appearance > "Wallpaper palette" once
        if (Test-Path "$ash\limusic\matugen.css") {
            New-Item -ItemType Directory -Force "$env:APPDATA\limusic" | Out-Null
            Copy-Item "$ash\limusic\matugen.css" "$env:APPDATA\limusic\matugen.css" -Force
        }
        # my rustyfiles settings (sidebar, Home, pins, theme folder); skipped while rustyfiles runs
        & "$PSScriptRoot\config\rustyfiles\apply-settings.ps1"
    } else { Write-Warning "Ash theme not available: $ash" }
}

# Docker Desktop: never start with Windows. Its installer adds a Run entry, and the app re-adds it
# on launch unless its own AutoStart setting is off, so turn both off. Safe to re-run.
if (-not $Collect -and (Test-Path "$env:ProgramFiles\Docker\Docker\Docker Desktop.exe")) {
    $dockerSettings = "$env:APPDATA\Docker\settings-store.json"
    $s = if (Test-Path $dockerSettings) { Get-Content $dockerSettings -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
    $s | Add-Member -NotePropertyName AutoStart -NotePropertyValue $false -Force
    New-Item -ItemType Directory -Force (Split-Path $dockerSettings) | Out-Null
    $s | ConvertTo-Json -Depth 10 | Set-Content $dockerSettings -Encoding utf8NoBOM
    Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'Docker Desktop' -ErrorAction SilentlyContinue
    Write-Host 'Docker Desktop: autostart off'
}

# PowerShell: no update check and no telemetry. Both are read at startup, before the profile runs,
# so they must be user environment variables.
if (-not $Collect) {
    [Environment]::SetEnvironmentVariable('POWERSHELL_UPDATECHECK', 'Off', 'User')
    [Environment]::SetEnvironmentVariable('POWERSHELL_TELEMETRY_OPTOUT', '1', 'User')
    # Starship reads its config from its own folder inside .config
    [Environment]::SetEnvironmentVariable('STARSHIP_CONFIG', "$HOME\.config\starship\starship.toml", 'User')
}
