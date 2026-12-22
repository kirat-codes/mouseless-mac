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
