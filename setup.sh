#!/bin/bash
set -e

# ==========================================================
# My setup code for a new machine (MacOS)
#
# Required steps:
#   - Ensure that SSH keys are downloaded into local machine,
#     and added to ssh agent.
# ===========================================================

# -- Authenticate once --
sudo -v

# -- Setup colors --
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No color

# -- Init variables --
XDG_CONFIG_HOME="$HOME/.config"

# -- Install Homebrew --
printf "%s%b%-8s%b%s %s\n" "[  " "${BLUE}" "WORKING" "${NC}" " ]" "Installing Homebrew" 
if ! command -v brew &> /dev/null; then
  brew_installer=$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)
  /bin/bash -c "$brew_installer"
  brew_shellenv=$(/opt/homebrew/bin/brew shellenv)
  eval "$brew_shellenv"
fi
printf "%s%b%-8s%b%s %s\n" "[  " "${GREEN}" "  DONE" "${NC}" " ]" "Installing Homebrew" 

# -- Install Git --
printf "%s%b%-8s%b%s %s\n" "[  " "${BLUE}" "WORKING" "${NC}" " ]" "Installing Git" 
if ! command -v git &> /dev/null; then
  brew install git
fi
printf "%s%b%-8s%b%s %s\n" "[  " "${GREEN}" "  DONE" "${NC}" " ]" "Installing Git" 

# -- Git clone dotfiles --
printf "%s%b%-8s%b%s %s\n" "[  " "${BLUE}" "WORKING" "${NC}" " ]" "Git Clone dotfiles" 
dotfiles_repo="xavierchen0/dotfiles"
if checkout_root=$(git -C "$XDG_CONFIG_HOME" rev-parse --show-toplevel 2>/dev/null) &&
   [[ "$checkout_root" -ef "$XDG_CONFIG_HOME" ]]; then
  origin=$(git -C "$XDG_CONFIG_HOME" config --local --get remote.origin.url) || origin=""
  origin=${origin%/}
  case "${origin%.git}" in
    "git@github.com:$dotfiles_repo"|"ssh://git@github.com/$dotfiles_repo"|"https://github.com/$dotfiles_repo")
      printf 'Reusing dotfiles checkout at %s\n' "$XDG_CONFIG_HOME" ;;
    *)
      printf 'Cannot use %s: expected a checkout of github.com/%s.\n' "$XDG_CONFIG_HOME" "$dotfiles_repo" >&2
      exit 1 ;;
  esac
else
  # Git accepts a missing or empty destination and refuses to overwrite existing files.
  git clone "git@github.com:${dotfiles_repo}.git" "$XDG_CONFIG_HOME"
fi
if [[ ! -f "$XDG_CONFIG_HOME/Brewfile" ]]; then
  printf 'Missing Brewfile in %s. Check the dotfiles checkout before running setup.\n' "$XDG_CONFIG_HOME" >&2
  exit 1
fi
printf "%s%b%-8s%b%s %s\n" "[  " "${GREEN}" "  DONE" "${NC}" " ]" "Git Clone dotfiles" 

# -- Install software and packages via Brew bundle --
printf "%s%b%-8s%b%s %s\n" "[  " "${BLUE}" "WORKING" "${NC}" " ]" "Installing via Brewfile" 
export XDG_CONFIG_HOME
brew bundle install --file="${XDG_CONFIG_HOME}/Brewfile" --verbose --no-upgrade
brew bundle cleanup --file="${XDG_CONFIG_HOME}/Brewfile"
printf "%s%b%-8s%b%s %s\n" "[  " "${GREEN}" "  DONE" "${NC}" " ]" "Installing via Brewfile" 

# -- helper function to verify correctness of symlink --
# --   if destination missing, create the link
# --   if already links to the intended file or directory, skip
# --   if something else occupies the destination, print the conflict and stop
ensure_symlink() {
  local source="$1" destination="$2"

  if [[ -L "$destination" ]]; then
    if [[ "$destination" -ef "$source" || "$(readlink "$destination")" == "$source" ]]; then
      return 0
    fi
  fi

  if [[ -e "$destination" || -L "$destination" ]]; then
    printf 'Cannot create link at %s: destination already exists.\n' "$destination" >&2
    return 1
  fi

  ln -sh "$source" "$destination"
}

printf "%s%b%-8s%b%s %s\n" "[  " "${BLUE}" "WORKING" "${NC}" " ]" "Creating symlinks" 
ensure_symlink "${XDG_CONFIG_HOME}/zsh/.zshrc" "${HOME}/.zshrc" || exit 1
ensure_symlink "${XDG_CONFIG_HOME}/git/.gitconfig" "${HOME}/.gitconfig" || exit 1
ensure_symlink "${HOME}/Library/Mobile Documents/com~apple~CloudDocs" "${HOME}/iCloud" || exit 1
printf "%s%b%-8s%b%s %s\n" "[  " "${GREEN}" "  DONE" "${NC}" " ]" "Creating symlinks" 

# -- Set up QMK and link the Lily58 keymap --
printf "%s%b%-8s%b%s %s\n" "[  " "${BLUE}" "WORKING" "${NC}" " ]" "Setting up Lily58 keymap"
qmk_home="$HOME/qmk_firmware"
keymap_dir="$XDG_CONFIG_HOME/qmk/keymaps/my_lily58"
if [[ ! -f "$keymap_dir/keymap.c" ]]; then
  printf 'Missing Lily58 keymap at %s/keymap.c\n' "$keymap_dir" >&2
  exit 1
fi

# QMK's installer uses uv, which the Brewfile already provides.
uv_bin_dir=$(uv tool dir --bin)
export PATH="$uv_bin_dir:$PATH"
qmk_distrib="${QMK_DISTRIB_DIR:-$HOME/Library/Application Support/qmk}"
if ! command -v qmk >/dev/null ||
   { ! command -v arm-none-eabi-gcc >/dev/null && [[ ! -x "$qmk_distrib/bin/arm-none-eabi-gcc" ]]; }; then
  qmk_installer=$(curl -fsSL https://install.qmk.fm)
  /bin/sh -c "$qmk_installer" sh --confirm --skip-uv
fi

if [[ ! -e "$qmk_home/.git" ]]; then
  git clone https://github.com/qmk/qmk_firmware.git "$qmk_home"
fi
cd "$qmk_home"
ensure_symlink "$keymap_dir" "$qmk_home/keyboards/lily58/keymaps/my_lily58"
git submodule update --init --recursive
printf "%s%b%-8s%b%s %s\n" "[  " "${GREEN}" "  DONE" "${NC}" " ]" "Setting up Lily58 keymap"
