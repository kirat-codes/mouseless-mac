#!/usr/bin/env bash
# installs the tools, builds the two swift programs, links the configs into ~/.config, starts everything.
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
need neru    --cask y3owk1n/tap/neru

mkdir -p ~/.config/skhd
for p in wm panes labels; do
  swiftc -O "$here/skhd/$p.swift" -o ~/.config/skhd/$p.new && mv ~/.config/skhd/$p.new ~/.config/skhd/$p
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
link "$here/skhd/skhdrc"        ~/.config/skhd/skhdrc
chmod +x "$here/yabai/yabairc" "$here/borders/bordersrc"

# restart so a second run picks up config changes. restart fails if the service isn't there yet, so start it then.
yabai --restart-service 2>/dev/null || yabai --start-service
# skhd runs each key through $SHELL. dash starts faster than zsh plus whatever is in your .zshenv.
skhd --start-service 2>/dev/null || true
for p in ~/Library/LaunchAgents/com.*.skhd.plist; do
  [ -e "$p" ] || continue
  /usr/libexec/PlistBuddy -c 'Set :EnvironmentVariables:SHELL /bin/dash' "$p" 2>/dev/null ||
    /usr/libexec/PlistBuddy -c 'Add :EnvironmentVariables:SHELL string /bin/dash' "$p"
  launchctl bootout "gui/$UID/$(basename "$p" .plist)" 2>/dev/null || true
done
sleep 1
skhd --start-service
brew services restart borders || true
# as a service, neru comes back after a reboot
neru services install 2>/dev/null || neru services start 2>/dev/null || open -a Neru || true
neru config reload >/dev/null 2>&1 || true

cat <<'EOF'

done. now the part macos won't let a script do, in System Settings:
  Privacy & Security > Accessibility: turn on yabai, skhd, Neru
  Privacy & Security > Screen & System Audio Recording: turn on skhd (screenshot keys) and Neru (pixel mode)
  Desktop & Dock > Mission Control: "Displays have separate Spaces" on, "Automatically rearrange Spaces" off
then run: yabai --restart-service; skhd --restart-service; neru services restart
EOF
