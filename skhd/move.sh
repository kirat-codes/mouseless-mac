#!/usr/bin/env bash
# Move the focused window to another display.
# Usage: move.sh <where> [--stay] [--dry]
#   where:  west|east|north|south  the screen on that side (by real position)
#           next|prev              cycle through screens
#           1|2|3                  a screen by number
#   --stay  keep focus on the screen you are on (default: focus follows the window)
# Tiled windows join the tiles there; floating windows land centred, same size.
# Native fullscreen windows leave fullscreen first (unfs.sh).
. "$(dirname "$0")/lib.sh"
window_lock "$@"
set -o pipefail

to="$1"; stay=false; dry=false
for a in "$@"; do
  [ "$a" = "--stay" ] && stay=true
  [ "$a" = "--dry" ] && dry=true
done

# a native fullscreen window first comes back to a normal desktop
$dry || "$here/unfs.sh"
win=$(yabai -m query --windows --window 2>/dev/null) || exit 0
id=$(jq -r '.id' <<<"$win")
from=$(jq -r '.display' <<<"$win")

count=$(yabai -m query --displays | jq length)
case "$to" in
  next) to=$(( from % count + 1 )) ;;
  prev) to=$(( (from + count - 2) % count + 1 )) ;;
  west|east|north|south) to=$("$here/display_toward.sh" "$to") ;;
  [0-9]) [ "$to" -gt "$count" ] && to=$count ;;   # a screen was unplugged
esac
[ -n "$to" ] && [ "$to" != "$from" ] && [ "$to" -le "$count" ] 2>/dev/null || exit 0

if $dry; then echo "window $id: display $from -> $to (stay=$stay)"; exit 0; fi

# Nothing can join a green-button fullscreen app, so say so instead of failing silently.
if yabai -m query --spaces --display "$to" | jq -e 'any(.[]; ."is-visible" and ."is-native-fullscreen")' >/dev/null; then
  osascript -e 'display notification "That screen is showing a fullscreen app" with title "Window not moved"'
  exit 0
fi

# A filled (zoomed) window un-fills first, so it tiles normally over there.
[ "$(jq -r '."has-fullscreen-zoom"' <<<"$win")" = "true" ] && yabai -m window "$id" --toggle zoom-fullscreen

if [ "$(jq -r '."is-floating"' <<<"$win")" = "true" ]; then
  # yabai will not send a floating window, so place it centred on the target.
  target=$(yabai -m query --displays --display "$to") || exit 0
  read -r x y w h < <(jq -r --argjson f "$(jq '.frame' <<<"$win")" '
    .frame as $d
    | ([$f.w, $d.w - 40] | min) as $w | ([$f.h, $d.h - 80] | min) as $h
    | "\($d.x + ($d.w - $w) / 2 | floor) \($d.y + ($d.h - $h) / 2 | floor) \($w | floor) \($h | floor)"' <<<"$target")
  yabai -m window "$id" --resize abs:"$w":"$h"
  yabai -m window "$id" --move abs:"$x":"$y"
else
  yabai -m window "$id" --display "$to" 2>/dev/null || exit 0
fi

# Focus: follow the window, or stay on the screen we left. The screen's own
# refocus signal can race us, so check once and retry.
if $stay; then
  yabai -m display --focus "$from" 2>/dev/null
else
  yabai -m window --focus "$id"
  sleep 0.15
  [ "$(yabai -m query --windows --window | jq -r '.id')" = "$id" ] || yabai -m window --focus "$id"
fi
exit 0
