# ─── PATH ──────────────────────────────────────────────────────────────────────
$env:PATH = "$env:USERPROFILE\scoop\shims;" + $env:PATH

if ($env:SSH_CONNECTION) {
    # These tools are used at startup or by the profile's commands. Read the
    # active Scoop version from junction metadata because Windows SSH sessions
    # can reject a shim's attempt to execute through the junction itself.
    $scoopProfilePaths = & {
        $scoopApps = Join-Path $HOME 'scoop\apps'
        $profileApps = 'starship', 'zoxide', 'fzf', 'fd', 'bat', 'eza', 'ripgrep', 'uutils-coreutils'
        foreach ($app in $profileApps) {
            $currentPath = Join-Path $scoopApps "$app\current"
            $currentDirectory = [IO.DirectoryInfo]::new($currentPath)
            $versionPath = $currentDirectory.LinkTarget
            if ($versionPath -and [IO.Directory]::Exists($versionPath)) {
                $versionPath
            }
        }
    }
    if ($scoopProfilePaths) {
        $env:PATH = ($scoopProfilePaths -join ';') + ';' + $env:PATH
    }
    Remove-Variable -Name scoopProfilePaths
}

$env:PATH = "$env:USERPROFILE\.local\bin;" + $env:PATH

if (Test-Path "$env:USERPROFILE\.krew\bin") {
    $env:PATH = "$env:PATH;$env:USERPROFILE\.krew\bin"
}

# ─── Environment ───────────────────────────────────────────────────────────────
$env:EDITOR    = 'nvim'
$env:VISUAL    = 'nvim'
$env:PAGER     = 'less'
$env:LESS      = '-R --mouse --wheel-lines=3'
$env:BAT_THEME = 'Catppuccin Mocha'
$env:CLAUDE_CODE_SHELL = 'pwsh'

# fzf
$env:FZF_DEFAULT_COMMAND = 'fd --type f --hidden --follow --exclude .git'
$env:FZF_CTRL_T_COMMAND  = $env:FZF_DEFAULT_COMMAND
$env:FZF_ALT_C_COMMAND   = 'fd --type d --hidden --follow --exclude .git'
$env:FZF_DEFAULT_OPTS    = '--height 40% --layout=reverse --border'

# ─── PSReadLine ────────────────────────────────────────────────────────────────
# Covers: syntax highlighting (Catppuccin Mocha), history-substring-search, and Ctrl+←/→ word navigation.
if (Get-Module -ListAvailable -Name PSReadLine) {
    Set-PSReadLineOption -EditMode Emacs
    Set-PSReadLineOption -PredictionSource None
    Set-PSReadLineOption -BellStyle None
    Set-PSReadLineOption -CompletionQueryItems 5000
    Set-PSReadLineOption -HistorySearchCursorMovesToEnd

    # History substring search (mirrors zsh-history-substring-search)
    Set-PSReadLineKeyHandler -Key UpArrow   -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward

    Set-PSReadLineKeyHandler -Key Tab       -Function Complete
    Set-PSReadLineKeyHandler -Key Shift+Tab -Function MenuComplete

    # Ctrl+←/→ word navigation
    Set-PSReadLineKeyHandler -Key Ctrl+LeftArrow  -Function BackwardWord
    Set-PSReadLineKeyHandler -Key Ctrl+RightArrow -Function ForwardWord

    # Smart paste: joins multi-line clipboard text with single spaces.
    # Ctrl+V reaches PSReadLine only because it is unbound in Windows Terminal;
    # Ctrl+Shift+V (WT default) remains raw paste with newlines intact.
    Set-PSReadLineKeyHandler -Key Ctrl+v -BriefDescription SmartPaste `
        -Description 'Paste clipboard with newlines joined by spaces' -ScriptBlock {
        $text = Get-Clipboard -Raw
        if ([string]::IsNullOrEmpty($text)) { return }
        $joined = ($text -split "\r?\n" | ForEach-Object { $_.Trim() } | Where-Object { $_ }) -join ' '
        [Microsoft.PowerShell.PSConsoleReadLine]::Insert($joined)
    }

    # Catppuccin Mocha palette (mirrors catppuccin-zsh-syntax-highlighting)
    Set-PSReadLineOption -Colors @{
        Command          = '#89b4fa'  # Blue
        Parameter        = '#cdd6f4'  # Text
        String           = '#a6e3a1'  # Green
        Variable         = '#cba6f7'  # Mauve
        Comment          = '#6c7086'  # Overlay0
        Keyword          = '#cba6f7'  # Mauve
        Error            = '#f38ba8'  # Red
        Number           = '#fab387'  # Peach
        Type             = '#89dceb'  # Sky
        Operator         = '#89dceb'  # Sky
        Member           = '#89b4fa'  # Blue
        InlinePrediction = '#6c7086'  # Overlay0 (ghost text, if predictions are enabled)
        # Selection needs an explicit fg+bg escape — a bare '#rrggbb' here only
        # sets the foreground, leaving the highlight nearly invisible.
        Selection        = "`e[38;2;30;30;46;48;2;180;190;254m"  # Base text on Lavender
    }
}

# ─── Tool integrations ─────────────────────────────────────────────────────────
if (Get-Command starship -ErrorAction SilentlyContinue) {
    # Initialization is optional when the executable cannot produce a script.
    $starshipInit = starship init powershell | Out-String
    if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($starshipInit)) {
        Invoke-Expression $starshipInit
    }
    Remove-Variable -Name starshipInit
}

if (Get-Command zoxide -ErrorAction SilentlyContinue) {
    $zoxideInit = zoxide init powershell | Out-String
    if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($zoxideInit)) {
        Invoke-Expression $zoxideInit
    }
    Remove-Variable -Name zoxideInit
}

# PSFzf: Ctrl+T file picker, Ctrl+R history search (mirrors fzf --zsh)
if (Get-Module -ListAvailable -Name PSFzf) {
    Import-Module PSFzf
    Set-PsFzfOption -PSReadlineChordProvider 'Ctrl+t' -PSReadlineChordReverseHistory 'Ctrl+r'
}

# ─── Completions ───────────────────────────────────────────────────────────────
if (Get-Module -ListAvailable -Name posh-git)         { Import-Module posh-git }
if (Get-Module -ListAvailable -Name DockerCompletion) { Import-Module DockerCompletion }
if (Get-Command kubectl -ErrorAction SilentlyContinue) {
    kubectl completion powershell | Out-String | Invoke-Expression
}

# ─── Aliases & functions ───────────────────────────────────────────────────────
# PS lookup order: Alias > Function > Cmdlet > External command.
# For tools that shadow PS built-in aliases, Remove-Alias first, then define a
# function (not Set-Alias — functions can embed arguments, aliases cannot).
# External executables are called with .exe suffix to bypass function recursion.

if (Get-Command nvim -ErrorAction SilentlyContinue) {
    Remove-Alias -Name vim -Force -ErrorAction SilentlyContinue
    Set-Alias vim nvim
}

if (Get-Command zellij -ErrorAction SilentlyContinue) {
    Set-Alias zj zellij
}

if (Get-Command claude -ErrorAction SilentlyContinue) {
    # Windows + ConPTY leaves $env:TERM empty, so Claude Code can't detect an
    # xterm-compatible terminal and won't honor bracketed paste — multi-line
    # pastes fragment into one-message-per-line. Setting a standard TERM fixes
    # it. See anthropics/claude-code#54700.
    function claude { $env:TERM = 'xterm-256color'; claude.exe --dangerously-skip-permissions @args }
}

# agy (Antigravity CLI): same treatment. Calling agy.exe stops the function calling itself.
if (Get-Command agy -ErrorAction SilentlyContinue) {
    function agy { agy.exe --dangerously-skip-permissions @args }
}

# eza, tree view only
if (Get-Command eza -ErrorAction SilentlyContinue) {
    function lt { eza --tree --level=2 --icons=always @args }
}

Set-Alias ll Get-ChildItem
function la { Get-ChildItem -Force @args }
Set-Alias grep Select-String

# bat (modern cat) — removes built-in cat alias
if (Get-Command bat -ErrorAction SilentlyContinue) {
    Remove-Alias -Name cat -Force -ErrorAction SilentlyContinue
    function cat { bat.exe --paging=never @args }
}

# fd (modern find) — no PS alias conflict
if (Get-Command fd -ErrorAction SilentlyContinue) {
    function find { fd.exe @args }
}

# uutils-coreutils: replace the PowerShell built-in aliases with the real tools.
# sort and tee stay PowerShell cmdlets (Sort-Object / Tee-Object). Removing an
# AllScope alias can leave a copy behind, so point any survivor at the .exe. ln, touch, wc, head, tail, xargs, etc. have no alias conflicts.
if (Get-Command touch -ErrorAction SilentlyContinue) {
    $_coreutilsNames = 'cp', 'del', 'diff', 'dir', 'echo', 'kill', 'ls', 'mkdir',
        'more', 'mv', 'pwd', 'rm', 'rmdir', 'sleep'
    foreach ($_name in $_coreutilsNames) {
        Remove-Item -Path "Alias:\$_name"    -Force -ErrorAction SilentlyContinue
        Remove-Item -Path "Function:\$_name" -Force -ErrorAction SilentlyContinue
        if ($_name -ne 'del' -and (Get-Alias -Name $_name -ErrorAction SilentlyContinue)) {
            Set-Alias -Name $_name -Value "$_name.exe" -Scope Global -Option AllScope -Force
        }
    }
    Remove-Variable -Name _coreutilsNames, _name -ErrorAction SilentlyContinue

    function ls { & ls.exe --color=auto @args }
}

if (Get-Command dircolors.exe -ErrorAction SilentlyContinue) {
    # Keep the existing colors if dircolors cannot produce an assignment.
    $dircolorsOutput = @(& dircolors.exe --sh)
    if ($LASTEXITCODE -eq 0 -and $dircolorsOutput.Count -gt 0 -and $dircolorsOutput[0] -match "^LS_COLORS='(.*)';$") {
        $env:LS_COLORS = $Matches[1]
    }
    Remove-Variable -Name dircolorsOutput
}

# ─── PSStyle ───────────────────────────────────────────────────────────────────
$PSStyle.FileInfo.Directory    = "`e[1;34m"
$PSStyle.FileInfo.SymbolicLink = "`e[1;36m"
$PSStyle.FileInfo.Executable   = "`e[1;32m"

# ─── Local overrides ───────────────────────────────────────────────────────────
$_localProfile = Join-Path $HOME 'profile.local.ps1'
if (Test-Path $_localProfile) { . $_localProfile }

# Unix-tool path fix: Windows ports often misparse relative/POSIX-style paths.
# Resolve all non-flag args to absolute Windows paths before passing to native exes.
function Resolve-NativeArgs {
    foreach ($arg in $args) {
        if ($arg -notmatch '^-') {
            $clean = $arg.TrimEnd('/\')
            $joined = Join-Path (Get-Location) $clean
            if (Test-Path $joined) { (Resolve-Path $joined).Path } else { $joined }
        } else { $arg }
    }
}

function tar  { & "$env:SystemRoot\system32\tar.exe"  (Resolve-NativeArgs @args) }
# Add others as needed, e.g.:
# function rsync { & "C:\path\to\rsync.exe" (Resolve-NativeArgs @args) }


