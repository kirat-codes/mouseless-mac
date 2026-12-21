#!/usr/bin/env bash
# one window command at a time: fast key presses queue up instead of racing
[ -z "$SKHD_WINLOCK" ] && SKHD_WINLOCK=1 exec /usr/bin/lockf -k -t 15 /tmp/skhd-window.lock "$0" "$@"
# Add a new desktop (Space) to the display that has focus, then come back.
# yabai cannot create spaces without its scripting addition (SIP stays on), so
# this opens Mission Control and presses that display's "add desktop" button
# through the accessibility API (bin/spacedrag --mcaction).
# Usage: newdesktop.sh          add one desktop on the focused display
#        newdesktop.sh --dry    only print which display would get it
# Needs: Accessibility for whatever runs it (skhd).
export PATH=/opt/homebrew/bin:/usr/bin:/bin:$PATH
set -o pipefail
drag="$(cd "$(dirname "$0")" && pwd)/bin/spacedrag"

disp=$(yabai -m query --displays --display 2>/dev/null) || exit 0
read -r dx dy idx < <(jq -r '"\(.frame.x | floor) \(.frame.y | floor) \(.index)"' <<<"$disp")
origwin=$(yabai -m query --windows --window 2>/dev/null | jq -r '.id // empty')
before=$(yabai -m query --spaces | jq length)

if [ "$1" = "--dry" ]; then echo "add desktop on display $idx (origin $dx,$dy)"; exit 0; fi

open -a "Mission Control"
# In Mission Control each display has its own Spaces Bar at its top-left
# corner, which is how the helper picks the right one. Wait up to ~2 s.
result=""
for _ in $(seq 1 20); do
  result=$("$drag" --mcaction "$dx" "$dy" "add desktop" AXPress)
  [ "$result" = "ok" ] && break
  sleep 0.1
done

# Wait for the new space to register before closing Mission Control.
if [ "$result" = "ok" ]; then
  for _ in $(seq 1 20); do
    [ "$(yabai -m query --spaces | jq length)" -gt "$before" ] && break
    sleep 0.1
  done
fi
sleep 0.2
"$drag" --esc; sleep 0.4                       # Escape closes Mission Control

# Escape lands on the desktop we came from; put focus back where it was
# (Mission Control can leave focus on the display under the cursor).
if [ -n "$origwin" ]; then
  yabai -m window --focus "$origwin" 2>/dev/null
else
  yabai -m display --focus "$idx" 2>/dev/null
fi

[ "$result" = "ok" ] || echo "newdesktop: ${result:-no answer}" >&2
exit 0
