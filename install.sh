#!/usr/bin/env bash
# installs the tools, links the configs into ~/.config, builds the two tiny helpers.
# existing configs get moved to *.bak first, nothing is deleted.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"

brew install koekeishiya/formulae/yabai koekeishiya/formulae/skhd FelixKratz/formulae/borders jq
brew install --cask y3owk1n/tap/neru

link() { # link <repo path> <target>
  mkdir -p "$(dirname "$2")"
  if [ -e "$2" ] && [ ! -L "$2" ]; then mv "$2" "$2.bak"; echo "backed up $2 -> $2.bak"; fi
  ln -sfn "$1" "$2"
}

link "$here/yabai/yabairc"      ~/.config/yabai/yabairc
link "$here/borders/bordersrc"  ~/.config/borders/bordersrc
link "$here/neru/config.toml"   ~/.config/neru/config.toml
mkdir -p ~/.config/skhd/bin
for f in "$here"/skhd/skhdrc "$here"/skhd/*.sh; do link "$f" ~/.config/skhd/"$(basename "$f")"; done
chmod +x "$here"/skhd/*.sh

for src in "$here"/skhd/bin-src/*.swift; do
  swiftc -O "$src" -o ~/.config/skhd/bin/"$(basename "$src" .swift)"
done

yabai --start-service || yabai --restart-service
skhd --start-service || skhd --restart-service
brew services start borders || true
open -a Neru || true

cat <<'EOF'

done. now the annoying part (macos won't let a script do this):
  System Settings > Privacy & Security > Accessibility: turn on yabai, skhd, Neru
  System Settings > Privacy & Security > Screen & System Audio Recording: turn on skhd (for the screenshot keys)
then run: yabai --restart-service && skhd --restart-service
EOF
