#Requires -Version 7.0
<#
.SYNOPSIS
    Point this machine's PowerShell, Neovim and git configs at this repo.
.DESCRIPTION
    Writes a small loader into each config file instead of symlinking it:
    Windows SSH sessions can refuse to follow links, and `git config --global`
    then writes to the local file rather than into the repo. Existing settings
    are kept (or backed up), and re-running changes nothing.

    ~/.ssh/config is deliberately left alone: Windows OpenSSH rejects an
    Include of a file with the repo's permissions, which breaks every ssh call.
.PARAMETER DryRun
    Print what would be done without making any changes.
#>
param(
    [string]$RepoRoot    = $PSScriptRoot,
    [string]$ProfilePath = $PROFILE,
    [string]$NvimInit    = "$env:LOCALAPPDATA\nvim\init.lua",
    [string]$GitConfig   = (Join-Path $HOME '.gitconfig'),
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$repo = $RepoRoot -replace '\\', '/'

# Writes $Content to $Path unless the file already matches $Wired.
# -KeepExisting puts $Content above what is there; otherwise it replaces it.
function Set-Loader {
    param([string]$Path, [string]$Content, [string]$Wired, [switch]$KeepExisting)

    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    $isLink = $item -and $item.LinkType -eq 'SymbolicLink'
    $old = if ($item -and -not $isLink) { Get-Content -LiteralPath $Path -Raw } else { '' }

    if ($old -and $old -match $Wired) { Write-Host "    (skip) Already wired: $Path"; return }
    if ($DryRun) { Write-Host "    (dry-run) Point $Path at the repo"; return }

    if ($isLink) {
        # Writing through an old symlink would overwrite the file in the repo.
        $item.Delete()
    } elseif ($item) {
        $backup = "$Path.backup.$(Get-Date -Format 'yyyyMMdd-HHmmss')"
        Copy-Item -LiteralPath $Path -Destination $backup
        Write-Host "    Backed up: $backup"
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $Path -Parent) | Out-Null
    if ($KeepExisting -and $old) { $Content = "$Content`n$old" }
    Set-Content -LiteralPath $Path -Value $Content.TrimEnd()
    Write-Host "    Wired: $Path"
}

# Matches this repo however the path was written (absolute or $HOME-relative).
$leaf = [regex]::Escape((Split-Path $RepoRoot -Leaf))

Set-Loader -Path $ProfilePath -KeepExisting `
    -Wired "(?m)^\s*\.\s.*$leaf[\\/]profile\.ps1" `
    -Content ". '$($RepoRoot -replace "'", "''")\profile.ps1'"

Set-Loader -Path $NvimInit `
    -Wired "dofile\(.*$leaf/init\.lua" `
    -Content "-- Loads the shared config from the init repo. Edit it there.`ndofile([[$repo/init.lua]])"

# Included first, so anything set later in the local file still wins.
Set-Loader -Path $GitConfig -KeepExisting `
    -Wired "$leaf/gitconfig" `
    -Content "[include]`n`tpath = $repo/gitconfig`n[core]`n`texcludesfile = $repo/gitignore"
