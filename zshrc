# ─── PATH ──────────────────────────────────────────────────────────────────────
export PATH="$HOME/.local/bin:$PATH"

# ─── Builtins ──────────────────────────────────────────────────────────────────
# Disable the log builtin, so we don't conflict with /usr/bin/log.
# /etc/zshrc does this too, but only for interactive shells, so non-interactive
# ones (scripts, Claude Code's shell) still hit the builtin and fail with
# "log: too many arguments".
disable log 2>/dev/null

# ─── Environment ───────────────────────────────────────────────────────────────
export EDITOR=nvim
export VISUAL=nvim
export PAGER=less
export LESS='-R --mouse --wheel-lines=3'
export CLICOLOR=1
export BAT_THEME="Catppuccin Mocha"

# ─── Java ──────────────────────────────────────────────────────────────────────
# Homebrew's openjdk@25 is keg-only, so nothing outside Homebrew can find it.
# Point JAVA_HOME at it for Ghidra's headless analyzer and other JDK tooling;
# the PATH entry makes a bare `java` work in every new terminal.
# Guarded because this file is shared: on Linux, or a Mac without the keg, the
# directory is missing and a bad JAVA_HOME would break other JDK tooling.
if [[ -d "/opt/homebrew/opt/openjdk@25/libexec/openjdk.jdk/Contents/Home" ]]; then
  export JAVA_HOME="/opt/homebrew/opt/openjdk@25/libexec/openjdk.jdk/Contents/Home"
  export PATH="$JAVA_HOME/bin:$PATH"
fi

# ─── History ───────────────────────────────────────────────────────────────────
HISTFILE="$HOME/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000
setopt SHARE_HISTORY INC_APPEND_HISTORY APPEND_HISTORY
setopt HIST_IGNORE_DUPS HIST_IGNORE_ALL_DUPS HIST_FIND_NO_DUPS
setopt HIST_IGNORE_SPACE HIST_REDUCE_BLANKS HIST_VERIFY

# ─── Completion ────────────────────────────────────────────────────────────────
autoload -Uz compinit && compinit
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu select
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{yellow}-- %d --%f'

# ─── Key bindings ──────────────────────────────────────────────────────────────

# Use emacs keymap. Without this, EDITOR=nvim makes zsh default to vi mode,
# where ^A/^E (Ghostty's Cmd+Left/Right) do nothing.
bindkey -e

# Word-wise navigation with Ctrl+Arrow (xterm/modern terminals)
bindkey '^[[1;5C' forward-word                # Ctrl+Right
bindkey '^[[1;5D' backward-word               # Ctrl+Left
bindkey '^[[1;3C' forward-word                # Alt+Right
bindkey '^[[1;3D' backward-word               # Alt+Left

# Word-wise delete
bindkey '^H'      backward-kill-word          # Ctrl+Backspace (some terms)
bindkey '^[[3;5~' kill-word                   # Ctrl+Delete

# Ctrl+←/→ word navigation (covers common terminal escape sequences)
bindkey '\e[1;5C' forward-word
bindkey '\e[1;5D' backward-word
bindkey '\e[5C'   forward-word
bindkey '\e[5D'   backward-word
autoload -Uz select-word-style && select-word-style bash

# ─── Tool integrations ─────────────────────────────────────────────────────────
command -v starship >/dev/null && eval "$(starship init zsh)"
command -v zoxide   >/dev/null && eval "$(zoxide init zsh)"
command -v mise     >/dev/null && eval "$(mise activate zsh)"                 # runtime version manager (go, node, ruby)
command -v direnv   >/dev/null && eval "$(direnv hook zsh)"                   # per-directory env via .envrc
command -v uv       >/dev/null && eval "$(uv generate-shell-completion zsh)"  # uv shell completions

# fzf (installer writes ~/.fzf.zsh with key-bindings + completion)
if [[ -x "$HOME/.fzf/bin/fzf" ]]; then
  path=("$HOME/.fzf/bin" "${(@)path:#"$HOME/.fzf/bin"}")
fi
[ -f "$HOME/.fzf.zsh" ] && source "$HOME/.fzf.zsh"

# ─── Plugins ───────────────────────────────────────────────────────────────────
# autosuggestions must come before syntax-highlighting;
# syntax-highlighting theme must come before the plugin itself.
[ -f "$HOME/.zsh/zsh-autosuggestions/zsh-autosuggestions.zsh" ] \
  && source "$HOME/.zsh/zsh-autosuggestions/zsh-autosuggestions.zsh"

[ -f "$HOME/.zsh/catppuccin-zsh-syntax-highlighting/catppuccin_mocha-zsh-syntax-highlighting.zsh" ] \
  && source "$HOME/.zsh/catppuccin-zsh-syntax-highlighting/catppuccin_mocha-zsh-syntax-highlighting.zsh"
[ -f "$HOME/.zsh/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ] \
  && source "$HOME/.zsh/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"

# history-substring-search must be sourced AFTER syntax-highlighting
[ -f "$HOME/.zsh/zsh-history-substring-search/zsh-history-substring-search.zsh" ] \
  && source "$HOME/.zsh/zsh-history-substring-search/zsh-history-substring-search.zsh" \
  && bindkey '^[[A' history-substring-search-up \
  && bindkey '^[[B' history-substring-search-down

# ─── Aliases ───────────────────────────────────────────────────────────────────
command -v nvim    >/dev/null && alias vim="nvim"
command -v zellij  >/dev/null && alias zj="zellij"
command -v claude  >/dev/null && alias claude="claude --allow-dangerously-skip-permissions"
command -v agy     >/dev/null && alias agy="agy --dangerously-skip-permissions"

# eza (modern ls)
if command -v eza >/dev/null; then
  alias ls="eza --icons=always --group-directories-first"
  alias ll="eza -l --icons=always --git --group-directories-first"
  alias la="eza -la --icons=always --git --group-directories-first"
  alias lt="eza --tree --level=2 --icons=always"
fi

# bat (modern cat)
command -v bat >/dev/null && alias cat="bat --paging=never"

# fd (modern find)
command -v fd  >/dev/null && alias find="fd"

# marimapper (editable — runs from source)
alias marimapper='uv run --project ~/code/pixelblaze/marimapper marimapper'
alias marimapper_check_camera='uv run --project ~/code/pixelblaze/marimapper marimapper_check_camera'
alias marimapper_check_backend='uv run --project ~/code/pixelblaze/marimapper marimapper_check_backend'
alias marimapper_upload_mapping_to_pixelblaze='uv run --project ~/code/pixelblaze/marimapper marimapper_upload_mapping_to_pixelblaze'
alias marimapper_export_2d_map='uv run --project ~/code/pixelblaze/marimapper marimapper_export_2d_map'

# misc color
alias grep="grep --color=auto"
alias diff="diff --color=auto"
command -v ip >/dev/null && alias ip="ip --color=auto"  # Linux only; macOS has no ip(8)

# ─── Functions ─────────────────────────────────────────────────────────────────
function git {
  if (( $# == 1 )) && [[ $1 == pull ]]; then
    command git fetch || return
  fi
  command git "$@"
}

# aerospace (macOS tiling WM) helpers — defined only when aerospace is installed
if command -v aerospace >/dev/null; then
  # Display aerospace keybinds
  aerokeys() {
    echo "── main mode ──"
    awk '/\[mode\.main\.binding\]/{f=1;next} /^\[/{f=0} f && /=/ && !/^#/ {print}' ~/.aerospace.toml | column -t -s'='
    echo "── service mode ──"
    awk '/\[mode\.service\.binding\]/{f=1;next} /^\[/{f=0} f && /=/ && !/^#/ {print}' ~/.aerospace.toml | column -t -s'='
  }

  # Query current workspace layout
  aerolayout() {
    aerospace list-windows --focused --format '%{window-parent-container-layout}'
  }
fi

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

[ -f "$HOME/.cargo/env" ] && \. "$HOME/.cargo/env"

# ─── Local overrides ───────────────────────────────────────────────────────────
[ -f "$HOME/.zshrc.local" ] && source "$HOME/.zshrc.local"
