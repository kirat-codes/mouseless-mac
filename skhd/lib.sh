# Shared by every script here: source it, then call window_lock if the script
# moves windows.
export PATH=/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:$PATH
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# yabai can freeze on a slow app. No call may wait longer than 3 s.
yabai() { perl -e 'alarm 3; exec @ARGV' /opt/homebrew/bin/yabai "$@"; }

# One window command at a time: fast key presses queue up instead of racing.
# A frozen yabai is fixed first, or the key would wait behind it.
window_lock() {
  [ -n "$SKHD_WINLOCK" ] && return
  "$here/heal.sh" --frozen
  SKHD_WINLOCK=1 exec /usr/bin/lockf -k -t 15 /tmp/skhd-window.lock "$0" "$@"
}

# Print the focused window as JSON. Just after a desktop or fullscreen switch
# yabai briefly has none, so wait a moment, then take (and focus) the top window
# on this desktop. Fails only on an empty desktop.
focused_window() {
  local i id
  for i in 1 2 3 4; do
    yabai -m query --windows --window 2>/dev/null && return 0
    sleep 0.08
  done
  id=$(yabai -m query --windows --space 2>/dev/null | jq -r 'map(select(."is-visible" and .subrole == "AXStandardWindow" and .layer == "normal")) | first | .id // empty')
  [ -n "$id" ] || return 1
  yabai -m window --focus "$id" 2>/dev/null
  yabai -m query --windows --window "$id" 2>/dev/null
}
