#!/usr/bin/env bash
# Rectangle-style window placement on top of yabai.
# Usage: place.sh <position> [--dry]
#   positions: left right top bottom max center restore
#              top-left top-right bottom-left bottom-right
#              first-third center-third last-third first-two-thirds last-two-thirds
#
# Tiled screen:
#   arrows   swap with the neighbour on that side. A floating or zoomed window
#            first goes back into the tiles. At the edge nothing moves.
#   max      fill the screen (zoom); press again to go back.
#   others   lift only this window out of the tiles and place it like Rectangle.
#   restore  un-zoom, or put a lifted window back into the tiles.
# Free screen, or picture-in-picture / always-on-top windows: Rectangle grid.
export PATH=/opt/homebrew/bin:/usr/bin:/bin:$PATH
set -o pipefail

pos="$1"
dry="$2"
run() { if [ "$dry" = "--dry" ]; then echo "$*"; else "$@"; fi; }

# grid = rows:cols:x:y:width:height
dir=""
case "$pos" in
  left)              grid=1:2:0:0:1:1; dir=west  ;;
  right)             grid=1:2:1:0:1:1; dir=east  ;;
  top)               grid=2:1:0:0:1:1; dir=north ;;
  bottom)            grid=2:1:0:1:1:1; dir=south ;;
  max)               grid=1:1:0:0:1:1 ;;
  center)            grid=6:6:1:1:4:4 ;;
  top-left)          grid=2:2:0:0:1:1 ;;
  top-right)         grid=2:2:1:0:1:1 ;;
  bottom-left)       grid=2:2:0:1:1:1 ;;
  bottom-right)      grid=2:2:1:1:1:1 ;;
  first-third)       grid=1:3:0:0:1:1 ;;
  center-third)      grid=1:3:1:0:1:1 ;;
  last-third)        grid=1:3:2:0:1:1 ;;
  first-two-thirds)  grid=1:3:0:0:2:1 ;;
  last-two-thirds)   grid=1:3:1:0:2:1 ;;
  restore)           grid="" ;;
  *) echo "unknown position: $pos" >&2; exit 1 ;;
esac

# Read the focused window once. No focused window: nothing to do.
win=$(yabai -m query --windows --window 2>/dev/null) || exit 0
layout=${TEST_LAYOUT:-$(yabai -m query --spaces --space | jq -r '.type')}
floating=$(jq -r '."is-floating"' <<<"$win")
zoomed=$(jq -r '."has-fullscreen-zoom" or ."has-parent-zoom"' <<<"$win")
special=$(jq -r '(.layer != "normal") or ."is-sticky"' <<<"$win")   # PiP, pinned

# Picture-in-picture, pinned windows and free screens: plain Rectangle grid.
if [ "$special" = "true" ] || [ "$layout" != "bsp" ]; then
  [ -n "$grid" ] && run yabai -m window --grid "$grid"
  exit 0
fi

# From here on the screen is tiled.
case "$pos" in
  restore)
    if [ "$zoomed" = "true" ]; then run yabai -m window --toggle zoom-fullscreen
    elif [ "$floating" = "true" ]; then run yabai -m window --toggle float
    fi
    ;;
  left|right|top|bottom)
    [ "$zoomed" = "true" ] && run yabai -m window --toggle zoom-fullscreen
    [ "$floating" = "true" ] && run yabai -m window --toggle float
    run yabai -m window --swap "$dir" 2>/dev/null
    ;;
  max)
    [ "$floating" = "true" ] && run yabai -m window --toggle float
    run yabai -m window --toggle zoom-fullscreen
    ;;
  *)
    [ "$zoomed" = "true" ] && run yabai -m window --toggle zoom-fullscreen
    [ "$floating" != "true" ] && run yabai -m window --toggle float
    run yabai -m window --grid "$grid"
    ;;
esac
exit 0
