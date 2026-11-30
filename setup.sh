#!/bin/bash
set -eo pipefail

# ==========================================================
# My setup code for a new machine (MacOS)
#
# Required steps:
#   - Ensure that SSH keys are downloaded into local machine,
#     and added to ssh agent.
# ===========================================================

# -- Install the Xcode Command Line Tools --
if ! xcode-select -p >/dev/null 2>&1; then
  xcode-select --install
  printf 'Finish the installation in the macOS dialog. Setup will continue automatically (Ctrl-C to stop).\n'
  until xcode-select -p >/dev/null 2>&1 && xcrun --find clang >/dev/null 2>&1; do
    sleep 5
  done
fi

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

# -- Build Sioyek from https://github.com/ahrm/sioyek/discussions/1602 --
install_sioyek() (
  apps_dir="$1"
  app="$apps_dir/sioyek.app"
  mupdf_version=1.28.7
  mupdf_sha256=4052527c5064dc15033f8c2d842665afd409be520c9f52945ef703e5dec9d3ea

  check_existing_app() {
    if [[ -L "$app" || ! -x "$app/Contents/MacOS/sioyek" ||
          "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist" 2>/dev/null)" != info.sioyek.sioyek ]]; then
      printf 'Cannot install Sioyek. Check the existing bundle at %s.\n' "$app" >&2
      return 1
    fi
  }

  if [[ -e "$app" || -L "$app" ]]; then
    check_existing_app || return 1
    if [[ "$(plutil -extract SioyekMuPDFVersion raw "$app/Contents/Info.plist" 2>/dev/null)" == "$mupdf_version" ]] &&
       codesign --verify --deep --strict "$app"; then
      printf 'Reusing %s\n' "$app"
      return 0
    fi
  fi

  build_dir=$(mktemp -d "${TMPDIR:-/tmp}/sioyek.XXXXXXXX")
  trap 'rm -rf "$build_dir"' EXIT
  cd "$build_dir"
  git clone --branch development --depth 1 --recurse-submodules=zlib --shallow-submodules \
    https://github.com/ahrm/sioyek source

  # The release archive includes MuPDF's patched OpenJPEG.
  curl -fLsS --retry 3 "https://mupdf.com/downloads/archive/mupdf-${mupdf_version}-source.tar.gz" -o mupdf.tar.gz
  printf '%s  mupdf.tar.gz\n' "$mupdf_sha256" | shasum -a 256 -c -
  mkdir -p source/mupdf
  tar -xzf mupdf.tar.gz --strip-components 1 -C source/mupdf

  qt_bin="$(brew --prefix qt)/bin"
  qt_version=$("$qt_bin/qmake" -query QT_VERSION)

  cd source
  printf 'Building Sioyek with MuPDF %s and Qt %s.\n' "$mupdf_version" "$qt_version"
  jobs=$(getconf _NPROCESSORS_ONLN)
  macos_version=$(sw_vers -productVersion)
  export MACOSX_DEPLOYMENT_TARGET="${macos_version%%.*}"
  make -C mupdf -j"$jobs" HAVE_GLUT=no
  "$qt_bin/qmake" pdf_viewer_build_config.pro 'CONFIG+=non_portable' \
    'QMAKE_CXXFLAGS+=-Wno-implicit-function-declaration' \
    -after "QMAKE_MACOSX_DEPLOYMENT_TARGET=$MACOSX_DEPLOYMENT_TARGET" "QMAKE_APPLE_DEVICE_ARCHS=$(uname -m)"
  make -j"$jobs"

  resources=sioyek.app/Contents/Resources
  cp -R pdf_viewer/shaders "$resources/"
  cp pdf_viewer/{prefs,prefs_user,keys,keys_user}.config tutorial.pdf "$resources/"
  /usr/libexec/PlistBuddy -c "Add :LSEnvironment:PATH string $PATH" sioyek.app/Contents/Info.plist
  plutil -insert SioyekMuPDFVersion -string "$mupdf_version" sioyek.app/Contents/Info.plist
  "$qt_bin/macdeployqt" sioyek.app -qmldir=pdf_viewer/touchui
  codesign --force --deep --sign - sioyek.app

  # Stage on the destination volume so macOS can replace the entire signed bundle safely.
  stage_dir=$(mktemp -d "$apps_dir/.sioyek-install.XXXXXXXX")
  trap 'rm -rf "$stage_dir" "$build_dir"' EXIT
  mv sioyek.app "$stage_dir/"
  codesign --verify --deep --strict "$stage_dir/sioyek.app"
  if [[ -e "$app" || -L "$app" ]]; then
    check_existing_app || return 1
    /usr/bin/swift - "$app" "$stage_dir/sioyek.app" <<'SWIFT'
import Foundation
let installed = URL(fileURLWithPath: CommandLine.arguments[1])
let replacement = URL(fileURLWithPath: CommandLine.arguments[2])
_ = try FileManager.default.replaceItemAt(installed, withItemAt: replacement, options: .usingNewMetadataOnly)
SWIFT
  else
    mv -n "$stage_dir/sioyek.app" "$apps_dir/"
    if [[ -e "$stage_dir/sioyek.app" ]]; then
      printf 'Another install created %s. Rerun setup to check it.\n' "$app" >&2
      return 1
    fi
  fi
)

printf "%s%b%-8s%b%s %s\n" "[  " "${BLUE}" "WORKING" "${NC}" " ]" "Installing Sioyek"
install_sioyek /Applications
printf "%s%b%-8s%b%s %s\n" "[  " "${GREEN}" "  DONE" "${NC}" " ]" "Installing Sioyek"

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
keymap_dir="$XDG_CONFIG_HOME/qmk/keymaps/my_lily58"
if [[ ! -f "$keymap_dir/keymap.c" ]]; then
  printf 'Missing Lily58 keymap at %s/keymap.c\n' "$keymap_dir" >&2
  exit 1
fi

# Follow the macOS instructions at https://docs.qmk.fm/newbs_getting_started
export PATH="${UV_TOOL_BIN_DIR:-$HOME/.local/bin}:$PATH"
if ! command -v qmk >/dev/null; then
  curl -fsSL https://install.qmk.fm | sh
fi

qmk setup
qmk_home=$(qmk env QMK_HOME)
ensure_symlink "$keymap_dir" "$qmk_home/keyboards/lily58/keymaps/my_lily58"
printf "%s%b%-8s%b%s %s\n" "[  " "${GREEN}" "  DONE" "${NC}" " ]" "Setting up Lily58 keymap"
