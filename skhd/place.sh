#!/usr/bin/env bash
# one window command at a time: fast key presses queue up instead of racing
[ -z "$SKHD_WINLOCK" ] && SKHD_WINLOCK=1 exec /usr/bin/lockf -k -t 15 /tmp/skhd-window.lock "$0" "$@"
# Rectangle-style window placement on top of yabai.
# Usage: place.sh <position> [--dry]
#   positions: left right top bottom max center restore
#              top-left top-right bottom-left bottom-right
#              first-third center-third last-third first-two-thirds last-two-thirds
#
# Tiled screen:
#   arrows   swap with the neighbour on that side. A floating or zoomed window
#            first goes back into the tiles. At the edge nothing moves.
#            Alone on the desktop: take that half of the screen, like Rectangle.
# Native fullscreen windows are taken out of fullscreen first (unfs.sh).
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

# Native fullscreen (green button) windows first come back to a normal desktop.
here="$(cd "$(dirname "$0")" && pwd)"
"$here/unfs.sh" $dry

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
    # other tiled windows on this desktop
    id=$(jq -r '.id' <<<"$win")
    others=$(yabai -m query --windows --space | jq --argjson id "$id" \
      '[.[] | select(.id != $id and ."is-visible" and (."is-floating"|not) and (."is-minimized"|not))] | length')
    if [ "${TEST_OTHERS:-$others}" = "0" ]; then
      # alone on this desktop: nothing to swap with, so act like Rectangle (half screen)
      [ "$floating" != "true" ] && run yabai -m window --toggle float
      run yabai -m window --grid "$grid"
    else
      [ "$floating" = "true" ] && run yabai -m window --toggle float
      run yabai -m window --swap "$dir" 2>/dev/null && exit 0
      # yabai's layout can go stale (e.g. after apps that size themselves);
      # then swap with the nearest tiled window on that side, found by position
      me=$(yabai -m query --windows --window)
      target=$(yabai -m query --windows --space | jq -r --argjson me "$me" --arg dir "$dir" '
        def c: {x: (.frame.x + .frame.w/2), y: (.frame.y + .frame.h/2)};
        ($me|c) as $m
        | [ .[] | select(.id != $me.id and ."is-visible" and (."is-floating"|not))
            | (c) as $o | {id, dx: ($o.x - $m.x), dy: ($o.y - $m.y)}
            | select( ($dir=="west" and .dx < -20) or ($dir=="east" and .dx > 20)
                   or ($dir=="north" and .dy < -20) or ($dir=="south" and .dy > 20) )
            | .d = (if ($dir=="west" or $dir=="east") then (.dx|fabs) + 2*(.dy|fabs)
                    else (.dy|fabs) + 2*(.dx|fabs) end) ]
        | sort_by(.d) | first | .id // empty')
      [ -n "$target" ] && run yabai -m window --swap "$target"
    fi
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
