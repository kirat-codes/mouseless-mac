#!/usr/bin/env bash
# The one-line window keys (resize, fill, balance, rotate, tiled/free, focus a
# screen), so they get the same lock, time limit and rescue as the big scripts.
# Usage: run.sh narrower|wider|shorter|taller|fill|balance|rotate|layout
#        run.sh screen N   focus screen N, or the last one if there are fewer now
. "$(dirname "$0")/lib.sh"
window_lock "$@"

if [ "$1" = screen ]; then
  yabai -m display --focus "$2" 2>/dev/null || yabai -m display --focus last 2>/dev/null
  exit 0
fi

was_full=$(yabai -m query --windows --window 2>/dev/null | jq -r '."is-native-fullscreen"')
"$here/unfs.sh"
# move the divider: the window's right/bottom edge, else its left/top edge
resize() { yabai -m window --resize "$1" 2>/dev/null || yabai -m window --resize "$2" 2>/dev/null; }
case "$1" in
  narrower) resize right:-60:0  left:-60:0 ;;
  wider)    resize right:60:0   left:60:0 ;;
  shorter)  resize bottom:0:-60 top:0:-60 ;;
  taller)   resize bottom:0:60  top:0:60 ;;
  fill)     [ "$was_full" = true ] || yabai -m window --toggle zoom-fullscreen ;;
  balance)  yabai -m space --balance ;;
  rotate)   yabai -m space --rotate 90 ;;
  layout)   if [ "$(yabai -m query --spaces --space | jq -r .type)" = bsp ]
            then yabai -m space --layout float; else yabai -m space --layout bsp; fi ;;
esac
exit 0
