#!/usr/bin/env bash
# one window command at a time: fast key presses queue up instead of racing
[ -z "$SKHD_WINLOCK" ] && SKHD_WINLOCK=1 exec /usr/bin/lockf -k -t 15 /tmp/skhd-window.lock "$0" "$@"
# Take the focused window out of native fullscreen (the green button) and wait
# until macOS has put it back on a normal desktop, so yabai can tile/move it.
# Does nothing for normal windows. Usage: unfs.sh [--dry]
export PATH=/opt/homebrew/bin:/usr/bin:/bin:$PATH

# yabai can freeze (it hangs on some accessibility calls). If it doesn't answer
# within 2 s, restart it instead of letting every key hang behind it.
perl -e 'alarm 2; exec @ARGV' yabai -m query --displays >/dev/null 2>&1
if [ $? -ge 128 ]; then
  pkill -f 'yabai -m ' ; yabai --restart-service; sleep 1.5
fi

win=$(yabai -m query --windows --window 2>/dev/null) || exit 0
[ "$(jq -r '."is-native-fullscreen"' <<<"$win")" = "true" ] || exit 0
[ "$1" = "--dry" ] && { echo "yabai -m window --toggle native-fullscreen"; exit 0; }

id=$(jq -r '.id' <<<"$win")
# leave fullscreen through accessibility, in a separate process with a 3 s limit.
# (yabai's own --toggle native-fullscreen can freeze yabai mid-animation.)
here="$(cd "$(dirname "$0")" && pwd)"
perl -e 'alarm 3; exec @ARGV' "$here/bin/unfullscreen" "$(jq -r .pid <<<"$win")" || exit 0
# wait for the animation (up to ~3 s): done once the window sits on a normal desktop
for _ in $(seq 1 60); do
  sleep 0.05
  s=$(yabai -m query --windows --window "$id" 2>/dev/null | jq -r '."is-native-fullscreen"')
  [ "$s" = "false" ] && break
done
# yabai does not put a window back into its layout after native fullscreen
# (it keeps its old size but is unmanaged). Float + unfloat re-inserts it,
# once macOS has finished switching desktops.
tr() { [ -n "$UNFS_TRACE" ] || [ -f /tmp/unfs.debug ] || return 0; echo "$*" >> /tmp/unfs.trace; }
managed() { # back on screen, and either alone on its desktop or part of a split
  local w sid n
  w=$(yabai -m query --windows --window "$id") || return 1
  [ "$(jq -r '."is-visible"' <<<"$w")" = "true" ] || return 1
  sid=$(jq -r .space <<<"$w")
  n=$(yabai -m query --windows --space "$sid" | jq --argjson id "$id" \
      '[.[] | select(.id != $id and (."is-floating"|not) and (."is-minimized"|not) and (."is-hidden"|not))] | length')
  [ "$n" -eq 0 ] || [ "$(jq -r '."split-type"' <<<"$w")" != "none" ]
}
# wait (up to ~2 s) until yabai shows the window back on a normal desktop
for _ in $(seq 1 40); do
  [ "$(yabai -m query --spaces --window "$id" 2>/dev/null | jq -r 'if type=="array" then .[0] else . end | ."is-native-fullscreen"')" = "false" ] && break
  sleep 0.05
done
tr "back on normal desktop"
if [ "$(yabai -m query --windows --window "$id" | jq -r '."is-floating"')" = "false" ] && \
   [ "$(yabai -m query --spaces --window "$id" | jq -r 'if type=="array" then .[0].type else .type end')" = "bsp" ]; then
  for _ in $(seq 1 30); do        # wait (up to ~1.5 s) until it is visible again
    sleep 0.05
    [ "$(yabai -m query --windows --window "$id" | jq -r '."is-visible"')" = "true" ] && break
  done
  for attempt in 1 2 3; do
    sleep 0.25
    tr "attempt $attempt"
    managed && { tr managed; break; }
    yabai -m window "$id" --toggle float
    yabai -m window "$id" --toggle float
    tr "after reinsert"
  done
fi
sleep 0.1
yabai -m window --focus "$id" 2>/dev/null
exit 0
