#!/bin/bash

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
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  eval "$(/opt/homebrew/bin/brew shellenv)"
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
if [[ ! -d ${XDG_CONFIG_HOME} ]]; then
  git clone git@github.com:xavierchen0/dotfiles.git ${XDG_CONFIG_HOME}
fi
printf "%s%b%-8s%b%s %s\n" "[  " "${GREEN}" "  DONE" "${NC}" " ]" "Git Clone dotfiles" 

# -- Install software and packages via Brew bundle --
printf "%s%b%-8s%b%s %s\n" "[  " "${BLUE}" "WORKING" "${NC}" " ]" "Installing via Brewfile" 
if ! brew bundle check --file="${XDG_CONFIG_HOME}/Brewfile"; then
  brew bundle cleanup --file="${XDG_CONFIG_HOME}/Brewfile"
  brew bundle --file="${XDG_CONFIG_HOME}/Brewfile" --verbose --no-upgrade
fi
printf "%s%b%-8s%b%s %s\n" "[  " "${GREEN}" "  DONE" "${NC}" " ]" "Installing via Brewfile" 

# -- Install debugpy for debugging Python
uv venv ~/.virtualenvs/debugpy
uv pip install --python ~/.virtualenvs/debugpy debugpy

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
