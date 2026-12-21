#!/usr/bin/env bash
# Keyboard screenshots that follow yabai's focus, on any display.
# Usage: shot.sh window|display [clip|file]
#   window  = the focused window (falls back to its display if nothing is focused)
#   display = the whole screen that has focus
#   clip    = copy to clipboard (default), ready to paste with cmd+v
#   file    = save to the macOS screenshot folder
export PATH=/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:$PATH
set -o pipefail

what="${1:-window}"
dest="${2:-clip}"

if [ "$what" = "window" ]; then
  id=$(yabai -m query --windows --window 2>/dev/null | jq -r '.id')
  [ -n "$id" ] && [ "$id" != "null" ] || what=display
fi

case "$what" in
  window)  target=(-o -l "$id") ;;          # -o: no drop shadow
  display)
    rect=$(yabai -m query --displays --display \
      | jq -r '.frame | "\(.x|floor),\(.y|floor),\(.w|floor),\(.h|floor)"') || exit 1
    target=(-R "$rect") ;;
  *) echo "usage: shot.sh window|display [clip|file]" >&2; exit 1 ;;
esac

if [ "$dest" = "file" ]; then
  dir=$(defaults read com.apple.screencapture location 2>/dev/null || echo "$HOME/Desktop")
  dir="${dir/#\~/$HOME}"
  mkdir -p "$dir"
  base="$dir/Screenshot $(date '+%Y-%m-%d at %H.%M.%S')"
  out="$base.png"; n=2
  while [ -e "$out" ]; do out="$base ($n).png"; n=$((n + 1)); done
  screencapture "${target[@]}" "$out" && echo "$out"
else
  screencapture -c "${target[@]}"
fi
