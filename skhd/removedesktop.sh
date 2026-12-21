#!/usr/bin/env bash
# one window command at a time: fast key presses queue up instead of racing
[ -z "$SKHD_WINLOCK" ] && SKHD_WINLOCK=1 exec /usr/bin/lockf -k -t 15 /tmp/skhd-window.lock "$0" "$@"
# Remove the focused desktop (Space). Its windows move to another desktop on
# the same display, as when you click the x in Mission Control. Refuses to
# remove the last normal desktop of a display, and full-screen app spaces.
# yabai cannot destroy spaces without its scripting addition (SIP stays on),
# so this runs Mission Control's "remove desktop" action through the
# accessibility API (bin/spacedrag --mcaction).
# Usage: removedesktop.sh          remove the focused desktop
#        removedesktop.sh --dry    only print which desktop would go
# Needs: Accessibility for whatever runs it (skhd).
export PATH=/opt/homebrew/bin:/usr/bin:/bin:$PATH
set -o pipefail
drag="$(cd "$(dirname "$0")" && pwd)/bin/spacedrag"

cur=$(yabai -m query --spaces --space 2>/dev/null) || exit 0
[ "$(jq -r '."is-native-fullscreen"' <<<"$cur")" = "true" ] && exit 0
read -r space display < <(jq -r '"\(.index) \(.display)"' <<<"$cur")

# Mission Control names desktops "Desktop N", counting across all displays
# with full-screen spaces left out.
read -r num count < <(yabai -m query --spaces | jq -r --argjson s "$space" --argjson d "$display" '
  [ map(select(."is-native-fullscreen" | not)) | sort_by(.index) | to_entries[]
    | {space: .value.index, display: .value.display, num: (.key + 1)} ] as $all
  | "\($all | map(select(.space == $s)) | first | .num) \($all | map(select(.display == $d)) | length)"')
[ "$count" -gt 1 ] 2>/dev/null || { echo "removedesktop: last desktop on this display" >&2; exit 0; }

if [ "$1" = "--dry" ]; then echo "remove Desktop $num (space $space, display $display)"; exit 0; fi

read -r dx dy < <(yabai -m query --displays --display "$display" | jq -r '"\(.frame.x | floor) \(.frame.y | floor)"')
sleep 0.3                     # let any desktop switch finish first
open -a "Mission Control"
sleep 0.8                     # remove is ignored while Mission Control is still opening
# Each display has its own Spaces Bar at its top-left corner. Wait up to ~2 s.
result=""
for _ in $(seq 1 20); do
  result=$("$drag" --mcaction "$dx" "$dy" "Desktop $num" AXRemoveDesktop)
  [ "$result" = "ok" ] && break
  sleep 0.1
done
sleep 1.5                     # let the removal finish before closing Mission Control
"$drag" --esc
sleep 0.4
yabai -m display --focus "$display" 2>/dev/null
sleep 0.3
yabai -m query --windows --window >/dev/null 2>&1 || yabai -m window --focus first 2>/dev/null   # land with a window focused
[ "$result" = "ok" ] || echo "removedesktop: ${result:-no answer}" >&2
exit 0
