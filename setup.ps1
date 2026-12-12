#Requires -Version 7.0
<#
.SYNOPSIS
    Windows development environment bootstrap — mirrors init.sh for Linux.
.DESCRIPTION
    Installs Scoop, all development tools, fonts, Catppuccin theme, and
    points the local configs at this repo. Idempotent: safe to run multiple times.
.PARAMETER DryRun
    Print what would be done without making any changes.
.NOTES
    Run as a regular user (Scoop does not require admin).
#>
param(
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = $PSScriptRoot

# ─── Helpers ───────────────────────────────────────────────────────────────────
function Step  { param($m) Write-Host "`n==> $m" -ForegroundColor Cyan }
function Done  { param($m) Write-Host "    $m"   -ForegroundColor Green }
function Skip  { param($m) Write-Host "    (skip) $m"     -ForegroundColor DarkGray }
function Warn  { param($m) Write-Host "    (warn) $m"     -ForegroundColor Yellow }
function Would { param($m) Write-Host "    (dry-run) $m"  -ForegroundColor Magenta }

if ($DryRun) {
    Write-Host "`n[DRY RUN] No changes will be made.`n" -ForegroundColor Magenta
}

# ─── Scoop ─────────────────────────────────────────────────────────────────────
Step "Scoop"
if (Get-Command scoop -ErrorAction SilentlyContinue) {
    Skip "Already installed"
} elseif ($DryRun) {
    Would "Install Scoop (Invoke-RestMethod https://get.scoop.sh | Invoke-Expression)"
} else {
    $ErrorActionPreference = 'Continue'
    Invoke-RestMethod -Uri 'https://get.scoop.sh' | Invoke-Expression
    $ErrorActionPreference = 'Stop'
    Done "Installed"
}

# ─── Scoop buckets ─────────────────────────────────────────────────────────────
Step "Scoop buckets"
foreach ($bucket in @('main', 'extras', 'nerd-fonts')) {
    if ($DryRun) {
        Would "scoop bucket add $bucket"
    } else {
        $out = scoop bucket add $bucket 2>&1
        if ($out -match 'already') { Skip $bucket } else { Done "Added: $bucket" }
    }
}

# ─── Scoop packages ────────────────────────────────────────────────────────────
# Map scoop package name -> binary to check with Get-Command.
# Empty string = no binary check (e.g. fonts); fall through to scoop's own idempotency.
Step "Scoop packages"

$packages = [ordered]@{
    # Shell / prompt
    'starship'         = 'starship'
    'zoxide'           = 'zoxide'
    # Modern replacements (also covered by aliases in profile.ps1)
    'eza'              = 'eza'
    'bat'              = 'bat'
    'fd'               = 'fd'
    'ripgrep'          = 'rg'
    'fzf'              = 'fzf'
    # Unix coreutils gap-filler (ln, touch, wc, head, tail, xargs, etc.)
    'uutils-coreutils' = 'touch'
    # Editors / multiplexers
    'neovim'           = 'nvim'
    'zellij'           = 'zellij'
    # System monitoring
    'bottom'           = 'btm'
    # Tree-sitter CLI + zig (needed for nvim treesitter parser compilation)
    'tree-sitter'      = 'tree-sitter'
    'zig'              = 'zig'
    # Nerd Font — no binary, scoop handles idempotency
    'JetBrainsMono-NF' = ''
}

foreach ($pkg in $packages.Keys) {
    $bin = $packages[$pkg]
    if ($bin -and (Get-Command $bin -ErrorAction SilentlyContinue)) {
        Skip "$pkg ($bin already on PATH)"
    } elseif ($DryRun) {
        Would "scoop install $pkg"
    } else {
        $out = scoop install $pkg 2>&1 | Out-String
        if ($out -match 'ERROR') {
            Warn "Failed to install $pkg — check output above"
        } else {
            Done "Installed: $pkg"
        }
    }
}

# ─── winget fallback ───────────────────────────────────────────────────────────
# For packages not available in Scoop, add them here.
Step "winget (fallback packages)"
if (Get-Command winget -ErrorAction SilentlyContinue) {
    $wingetPackages = @(
        # 'Publisher.PackageId'  # comment explaining why not in Scoop
    )
    if ($wingetPackages.Count -eq 0) {
        Skip "No winget-only packages configured"
    } else {
        foreach ($id in $wingetPackages) {
            if ($DryRun) {
                Would "winget install --id $id"
            } else {
                winget install --id $id --silent --accept-source-agreements --accept-package-agreements
                Done "Installed via winget: $id"
            }
        }
    }
} else {
    Skip "winget not available"
}

# ─── PSFzf module ──────────────────────────────────────────────────────────────
Step "PSFzf (PowerShell fzf integration)"
if (Get-Module -ListAvailable -Name PSFzf) {
    Skip "Already installed"
} elseif ($DryRun) {
    Would "Install-Module -Name PSFzf -Force -Scope CurrentUser"
} else {
    Install-Module -Name PSFzf -Force -Scope CurrentUser
    Done "Installed"
}

# ─── Catppuccin for Windows Terminal ───────────────────────────────────────────
# Uses the Fragment API (Windows Terminal 1.11+): drop JSON into the Fragments
# directory and Windows Terminal auto-discovers it — no settings.json editing.
# The repo ships bare JSON objects (not pre-wrapped), so we download mocha.json
# (color scheme) and mochaTheme.json (tab/window chrome) and compose them here.
Step "Catppuccin theme (Windows Terminal)"
$fragmentDir  = "$env:LOCALAPPDATA\Microsoft\Windows Terminal\Fragments\Catppuccin"
$fragmentFile = "$fragmentDir\catppuccin-mocha.json"
if (Test-Path $fragmentFile) {
    Skip "Already installed"
} elseif ($DryRun) {
    Would "Fetch mocha.json + mochaTheme.json, compose fragment -> $fragmentFile"
} else {
    New-Item -ItemType Directory -Path $fragmentDir -Force | Out-Null
    $base = 'https://raw.githubusercontent.com/catppuccin/windows-terminal/main'
    $scheme = (Invoke-WebRequest -Uri "$base/mocha.json"      -UseBasicParsing).Content | ConvertFrom-Json
    $theme  = (Invoke-WebRequest -Uri "$base/mochaTheme.json" -UseBasicParsing).Content | ConvertFrom-Json
    @{ schemes = @($scheme); themes = @($theme) } | ConvertTo-Json -Depth 10 | Set-Content $fragmentFile
    Done "Installed — restart Windows Terminal, then set Catppuccin Mocha as your color scheme"
}

# ─── Config wiring ─────────────────────────────────────────────────────────────
Step "Config wiring (PowerShell, Neovim, git)"
& "$RepoRoot\link.ps1" -DryRun:$DryRun

# ─── Neovim plugins + treesitter parsers ──────────────────────────────────────
# Headless nvim run: lazy.nvim installs plugins, nvim-treesitter `build` hook
# compiles parsers (needs tree-sitter CLI + zig — installed above).
Step "Neovim plugins + treesitter parsers"
if (-not (Get-Command nvim -ErrorAction SilentlyContinue)) {
    Skip "nvim not on PATH"
} elseif ($DryRun) {
    Would "nvim --headless '+Lazy! sync' '+qa'"
} else {
    & nvim --headless '+Lazy! sync' '+qa' 2>&1 | Out-Host
    Done "Plugins synced and parsers compiled"
}

# ─── Done ──────────────────────────────────────────────────────────────────────
if ($DryRun) {
    Write-Host "`n[DRY RUN] Complete. No changes were made.`n" -ForegroundColor Magenta
} else {
    Write-Host "`nDone! Open a new PowerShell 7 terminal to load the profile.`n" -ForegroundColor Green
}
