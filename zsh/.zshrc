# Good to knows
# - Suffix aliases
# - Global aliases
# - zmv batch move/rename
# - named directory
# - creating widgets
# - hotkey insertion

# -- Custom env vars --
# Home config dir
export XDG_CONFIG_HOME="$HOME/.config"

# Man Page
export MANWIDTH=100 # Set man page width
export MANPAGER='nvim +Man!'

# Default editor
export EDITOR='nvim'
export VISUAL='nvim'

# -- Custom commands --
function cfg() {
  cd "${XDG_CONFIG_HOME}"
}

togglescroll() {
    if [[ $(defaults read -g com.apple.swipescrolldirection) == 1 ]]; then
        defaults write -g com.apple.swipescrolldirection -bool false
        echo "Natural scrolling: OFF"
    else
        defaults write -g com.apple.swipescrolldirection -bool true
        echo "Natural scrolling: ON"
    fi

    /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
}

# Bitwarden CLI
bwp() {
    local id
    id=$(tv bitwarden) || return
    [[ -n "$id" && "$id" != *$'\n'* ]] || return
    bw get password "$id" --raw | pbcopy
}

# -- Custom aliases --
alias ls="eza --color=always --icons=always"
alias bb="brew bundle --verbose --no-upgrade"
alias bu="brew upgrade --verbose --dry-run"
alias tw="typst watch --open sioyek"
alias -s pdf=sioyek
alias qleft="qmk flash -kb lily58/rev1 -km my_lily58 -e CONVERT_TO=rp2040_ce -bl uf2-split-left"
alias qright="qmk flash -kb lily58/rev1 -km my_lily58 -e CONVERT_TO=rp2040_ce -bl uf2-split-right"

# Bitwarden CLI
alias bwunlock='export BW_SESSION="$(bw unlock --raw)"'
alias bwlock='bw lock && unset BW_SESSION'

# git
alias gss="git status"
alias gap="git add --patch"
alias gc="git commit"
alias gd="git diff"
alias gds="git diff --staged"

# -- zsh keybinds --
bindkey -e # use emacs keybind so i can CTRL-A/CTRL-E
bindkey '^\' redo # redo
bindkey " " magic-space; # expand history with space; especially for !
bindkey '^j' backward-word
bindkey '^k' forward-word

# -- chpwd hooks -- 
chpwd() {
  ls
}

# -- Shell Prompt --
if [ "$TERM_PROGRAM" != "Apple_Terminal" ]; then
  eval "$(oh-my-posh init zsh --config ~/.config/omp/config.omp.toml)"
fi

# -- Init Homebrew env vars --
eval "$(/opt/homebrew/bin/brew shellenv)"
export HOMEBREW_BUNDLE_FILE="${XDG_CONFIG_HOME}/Brewfile"
export PATH="${UV_TOOL_BIN_DIR:-$HOME/.local/bin}:$PATH" # QMK and other uv tools

# -- Init autocomplete --
autoload -Uz compinit
compinit

# -- Allow editing of command line in editor
autoload -Uz edit-command-line
zle -N edit-command-line
bindkey '^x^e' edit-command-line

# -- Make zsh understand text in terminal
autoload -Uz select-word-style
select-word-style bash

# -- Yazi; y to enter Yazi, q to quit at cwd, Q to quit at previous dir --
function y() {
  local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
  command yazi "$@" --cwd-file="$tmp"
  IFS= read -r -d '' cwd < "$tmp"
  [ -n "$cwd" ] && [ "$cwd" != "$PWD" ] && builtin cd -- "$cwd"
  rm -f -- "$tmp"
}

# -- television shell integration --
# https://alexpasmantier.github.io/television/docs/Users/shell-integration
eval "$(tv init zsh)"

# -- Postgresql --
export PATH="/opt/homebrew/opt/postgresql@18/bin:$PATH"

# -- Sioyek Build --
alias sioyek="/Applications/sioyek.app/Contents/MacOS/sioyek"

# Haskell
export PATH="$HOME/.ghcup/bin:$HOME/.cabal/bin:$PATH"

# -- Competitive programming --
co() { g++-16 -std=c++17 -O2 -o "${1%.*}" "$1" -Wall -Wextra -Wconversion -Wshadow -Wfloat-equal -Wduplicated-cond -Wlogical-op -Wno-sign-conversion -Wno-sign-compare; }
cod() { g++-16 -std=c++17 -O1 -g -o "${1%.*}" "$1" -Wall -Wextra -Wconversion -Wshadow -Wfloat-equal -Wduplicated-cond -Wlogical-op -fsanitize=undefined,address -fno-sanitize-recover=all -Wno-sign-conversion -Wno-sign-compare; }
run() { co "$1" && eval "./${(q)1%.*} & fg"; }
rund() { cod "$1" && eval "./${(q)1%.*} & fg"; }
