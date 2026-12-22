#!/usr/bin/env bash
# installs the tools, builds the swift helpers, links the configs into ~/.config, starts everything.
# existing configs get moved to *.bak first, nothing is deleted. safe to run again.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"

command -v brew >/dev/null || { echo "install homebrew first: https://brew.sh" >&2; exit 1; }
xcrun --find swiftc >/dev/null 2>&1 || { echo "install the command line tools first: xcode-select --install" >&2; exit 1; }

need() { # need <command> <brew install args>: skips anything you already have
  local cmd="$1"; shift
  command -v "$cmd" >/dev/null || brew install "$@"
}
need yabai   asmvik/formulae/yabai
need skhd    asmvik/formulae/skhd
need borders FelixKratz/formulae/borders
need jq      jq
need neru    --cask y3owk1n/tap/neru

# the scripts and neru look for these in ~/.config/skhd/bin
mkdir -p ~/.config/skhd/bin
for src in "$here"/skhd/bin-src/*.swift; do
  swiftc -O "$src" -o ~/.config/skhd/bin/"$(basename "$src" .swift)"
done

link() { # link <repo path> <target>
  local bak="$2.bak"
  if [ "$1" -ef "$2" ]; then return; fi          # already linked
  mkdir -p "$(dirname "$2")"
  if [ -e "$2" ] || [ -L "$2" ]; then
    if [ -e "$bak" ] || [ -L "$bak" ]; then bak="$2.$(date +%Y%m%d-%H%M%S).bak"; fi   # keep older backups
    mv "$2" "$bak"; echo "backed up $2 -> $bak"
  fi
  ln -s "$1" "$2"
}
link "$here/yabai/yabairc"      ~/.config/yabai/yabairc
link "$here/borders/bordersrc"  ~/.config/borders/bordersrc
link "$here/neru/config.toml"   ~/.config/neru/config.toml
for f in "$here"/skhd/skhdrc "$here"/skhd/*.sh; do link "$f" ~/.config/skhd/"$(basename "$f")"; done
chmod +x "$here"/skhd/*.sh "$here/yabai/yabairc" "$here/borders/bordersrc"

# restart so a second run picks up config changes. restart fails if the service isn't there yet, so start it then.
yabai --restart-service 2>/dev/null || yabai --start-service
skhd --restart-service 2>/dev/null || skhd --start-service
brew services restart borders || true
# as a service, neru comes back after a reboot
neru services install 2>/dev/null || neru services start 2>/dev/null || open -a Neru || true
neru config reload >/dev/null 2>&1 || true

cat <<'EOF'

done. now the part macos won't let a script do, in System Settings:
  Privacy & Security > Accessibility: turn on yabai, skhd, Neru
  Privacy & Security > Screen & System Audio Recording: turn on skhd (screenshot keys) and Neru (pixel mode)
  Keyboard > Keyboard Shortcuts > Mission Control: turn on "Switch to Desktop 1", 2, 3... (desktop keys)
  Desktop & Dock > Mission Control: "Displays have separate Spaces" on, "Automatically rearrange Spaces" off
then run: yabai --restart-service; skhd --restart-service; neru services restart
EOF
