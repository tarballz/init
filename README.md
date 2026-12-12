# init

Bootstrap for a fully configured dev environment. Supports Linux and macOS (via `init.sh`) and Windows (via `setup.ps1`).

---

## Linux / macOS

```bash
git clone git@github.com:tarballz/init.git ~/code/infra/init
bash ~/code/infra/init/init.sh
```

On **Linux** this requires `sudo` for package installation. On **macOS** it uses [Homebrew](https://brew.sh) (no `sudo`); install Homebrew first if you don't have it. After it finishes, log out and back in (or run `exec zsh`) to activate zsh as your shell — on macOS zsh is already the default, so this is usually a no-op.

Pass `--dry-run` to preview all changes without making them:

```bash
bash ~/code/infra/init/init.sh --dry-run
```

### What it installs

| Tool | How |
|------|-----|
| zsh | system package manager, set as default shell |
| uv | official installer |
| ruff | `uv tool install` |
| pyright | `uv tool install` |
| starship | official installer |
| Claude Code | official installer |
| Neovim | latest release tarball under `~/.local/opt` on Linux when Neovim 0.12+ is missing |
| Zellij | latest release binary |
| bottom (`btm`) | latest release binary |
| bat | system package manager (symlinked to `bat` if distro ships `batcat`) |
| zoxide | official installer |
| fzf | git clone + `install` script (key-bindings + completion) |
| eza | latest release binary |
| fd | system package manager |
| ripgrep | system package manager |
| zsh-syntax-highlighting | git clone to `~/.zsh/` |
| zsh-autosuggestions | git clone to `~/.zsh/` |
| FiraCode Nerd Font Mono | nerd-fonts release zip |
| tree-sitter CLI | latest release binary |
| gcc, make, git, curl, unzip | system package manager |

Supports apt (Debian/Ubuntu), dnf (Fedora), pacman (Arch), and Homebrew (macOS). Supports x86\_64 and arm64.

On **macOS** every tool is installed through Homebrew (the Linux release-tarball binaries are Linux-only). The FiraCode Nerd Font is installed via the `font-fira-code-nerd-font` cask, and base build tools (git, curl, clang, make) come from the Xcode Command Line Tools, which the script installs if missing.

### macOS-only setup (`macos.sh`)

On macOS, `init.sh` also sources `macos.sh` (run it standalone with `bash macos.sh [--dry-run]`):

- **System `defaults`** — opinionated but reversible: Finder shows extensions / path bar / status
  bar / list view / POSIX path; `ApplePressAndHoldEnabled=false` (key-repeat works in vim); smart
  quotes/dashes/autocorrect off; screenshots saved to `~/Screenshots`; save panels expanded.
- **SSH key → Keychain** — `ssh-add --apple-use-keychain ~/.ssh/id_ed25519`.
- **GitHub CLI** — warns if `gh` isn't logged in; once authenticated, registers the key as a
  **signing** key (`gh ssh-key add --type signing`).
- **OrbStack** — first-launches it so the `docker`/`orb` CLI shims land on PATH.

**Two interactive steps the script can't do headless:**

1. `gh auth login` — then re-run `macos.sh` to register the SSH signing key.
2. Launch **OrbStack** once and accept its CLI-install prompt, then verify: `docker run --rm hello-world`.

### What it configures

The installer links these dotfiles to the repo:

- `~/.zshrc` → `<repo>/zshrc`
- `~/.config/nvim/init.lua` → `<repo>/init.lua`
- `~/.gitconfig` → `<repo>/gitconfig`
- `~/.config/git/ignore` → `<repo>/gitignore` (global gitignore)

Any pre-existing non-symlink file is backed up to `<path>.backup.<timestamp>` before being replaced.

For per-machine overrides, drop a `~/.zshrc.local` — `zshrc` sources it at the end if it exists.

**Git (`gitconfig`)**

Behavioral config only — `main` default branch, `push.autoSetupRemote`, `fetch.prune`, histogram
diff, `zdiff3` conflicts, rerere, untracked cache (fsmonitor deliberately off: a stalled daemon
hangs `git status` and stalls shell prompts), and SSH commit signing with `~/.ssh/id_ed25519.pub`.
Identity is **not** committed: the config `[include]`s `~/.gitconfig.local`, which `init.sh` seeds
from your existing global `user.name`/`user.email` before swapping the symlink in. Edit that file
for per-machine identity.

**SSH (`ssh_config`)**

If `~/.ssh/config` already exists as a regular file, the installer backs it up and appends
an `Include` for the repo defaults. This preserves existing host entries. On a fresh install,
`~/.ssh/config` is a symlink to `<repo>/ssh_config`. The active config is set to mode `600`.

`AddKeysToAgent` + `UseKeychain` so the key passphrase is cached in the macOS Keychain (no more
retyping). `IgnoreUnknown UseKeychain` keeps the file portable to Linux.

**Shell (`zshrc`)**

- `~/.local/bin` on PATH
- history: 50k entries, dedup, shared across sessions
- case-insensitive menu completion with Ctrl+←/→ word navigation
- starship prompt, zoxide (`z`, `zi`), fzf (Ctrl-R / Ctrl-T / Alt-C)
- zsh-autosuggestions + zsh-syntax-highlighting (Catppuccin Mocha)
- aliases: `vim=nvim`, `zj=zellij`, `cat=bat`, `find=fd`, `ls/ll/la/lt` via eza (all guarded)
- `agy` runs with `--dangerously-skip-permissions`, so it never asks before acting. To opt one machine out, add `unalias agy` to its `~/.zshrc.local`
- `claude` runs with `--allow-dangerously-skip-permissions`: it still asks, and you can switch bypass mode on yourself (on Windows it is on from the start)
- Bare `git pull` runs `git fetch` first and stops if the fetch fails. Git commands with extra arguments keep their usual behavior. Use `command git pull` to bypass the wrapper.

**Catppuccin Mocha theme**

- Starship — palette injected into `~/.config/starship.toml`
- Zellij — `theme "catppuccin-mocha"` in `~/.config/zellij/config.kdl`
- Bottom — theme appended to `~/.config/bottom/bottom.toml`
- bat — theme file installed and `bat cache --build` run; `BAT_THEME` exported in `zshrc`
- zsh-syntax-highlighting — theme sourced in `zshrc`
- Neovim — handled by `init.lua` via lazy.nvim

**Terminal compatibility check**

`init.sh` checks whether this machine has a terminfo entry for your `$TERM` (SSH forwards it
from the client). Fresh boxes often lack entries for newer terminals (Ghostty, Kitty, ...) —
without one, zsh's line editor loses track of the cursor: typed characters land in the wrong
place, backspace looks broken. If missing, the script prints the fix to run **from your local
machine** (the one that already has the entry):

```bash
infocmp -x $TERM | ssh user@host -- tic -x -
```

---

## Windows (PowerShell 7)

```powershell
git clone git@github.com:tarballz/init.git ~/code/infra/init
~/code/infra/init/setup.ps1
```

No admin required. Run in PowerShell 7 (not Windows PowerShell 5). To rewire the configs without installing anything, run `~/code/infra/init/link.ps1`.

Pass `-DryRun` to preview all changes without making them:

```powershell
~/code/infra/init/setup.ps1 -DryRun
```

### What it installs

All tools via [Scoop](https://scoop.sh) (no admin), with winget as a fallback slot for anything Scoop doesn't cover.

| Tool | Purpose |
|------|---------|
| starship | prompt |
| zoxide | smart `cd` |
| eza | modern `ls` |
| bat | modern `cat` |
| fd | modern `find` |
| ripgrep | fast grep |
| fzf | fuzzy finder |
| uutils-coreutils | Unix commands missing from PS (`ln`, `touch`, `wc`, `head`, `tail`, `xargs`, …) |
| neovim | editor |
| zellij | terminal multiplexer |
| bottom (`btm`) | system monitor |
| JetBrainsMono-NF | Nerd Font |
| PSFzf | PowerShell fzf module (Ctrl-T / Ctrl-R) |

### What it configures

**Config wiring (`link.ps1`)** writes a small loader into each file instead of symlinking it, because Windows SSH sessions can refuse to follow links:

- `$PROFILE` loads `<repo>/profile.ps1`
- `$LOCALAPPDATA\nvim\init.lua` loads `<repo>/init.lua`
- `~/.gitconfig` includes `<repo>/gitconfig` (with `<repo>/gitignore` as the global ignore). Settings already in the local file still win.

Anything replaced is backed up to `<path>.backup.<timestamp>` first. `~/.ssh/config` is left alone on Windows: OpenSSH rejects an `Include` of a file with the repo's permissions.

The shared profile is meant to be the whole setup. `~/profile.local.ps1` is still sourced at the end if it exists, for things that only make sense on one machine.

**Shell (`profile.ps1`)**

- PSReadLine configured with predictions off, no bell, Catppuccin Mocha syntax highlighting, history-substring-search (Up/Down arrows), and Ctrl+←/→ word navigation
- starship prompt, zoxide, PSFzf (Ctrl-T / Ctrl-R)
- Aliases: `vim=nvim`, `zj=zellij`, `cat=bat`, `find=fd`, `lt` via eza, `ll`/`la` via `Get-ChildItem`, `grep` via `Select-String`
- `claude` and `agy` run with `--dangerously-skip-permissions`
- Unix tools (`ls`, `rm`, `cp`, `mv`, `diff`, …) replace the PowerShell built-ins via uutils; `sort`/`tee` stay PowerShell cmdlets
- All aliases guarded — silently skipped if the tool isn't installed

**Catppuccin Mocha theme**

- Windows Terminal — installed via the [Fragment API](https://learn.microsoft.com/en-us/windows/terminal/fragments) (non-destructive, no `settings.json` editing). After running, set *Catppuccin Mocha* as your color scheme in Windows Terminal settings.
- PSReadLine — colors set directly in `profile.ps1`
- bat — `BAT_THEME=Catppuccin Mocha` exported in `profile.ps1`
- Neovim — handled by `init.lua` via lazy.nvim

---

## Idempotent

Both scripts are safe to re-run. Each step checks whether the tool or config is already present before doing anything.

## Resilient

On `init.sh`, one step failing (network blip, rate-limited GitHub API, a package temporarily
unavailable) doesn't kill the whole run. Each step is caught individually — a failure prints a
warning and the script moves on to the rest of the bootstrap. Failed steps are listed in a summary
at the end (and the script exits non-zero) so you know what to look at; re-running `init.sh`
retries only what didn't succeed, since already-installed tools/config are no-ops.
