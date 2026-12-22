#!/usr/bin/env bash
# Send the focused window to another desktop (Space) on the same display.
# yabai cannot do this without its scripting addition (SIP stays on), so we do
# what a person would, with bin/spacedrag doing the mouse and keys:
#   drag  hold the window by its title bar, press ctrl+<number> ("Switch to
#         Desktop N"), let go. Fast. Works for native windows (cmux, Terminal).
#   mc    open Mission Control and drag the window's thumbnail onto the
#         desktop in the Spaces Bar. Slower, but works for Chromium/Electron
#         windows, which macOS does not carry along in a title-bar drag.
# A failed "drag" falls back to "mc" by itself.
# Usage: sendspace.sh <where> [--stay] [--dry]
#   where:  1-9        the Nth desktop of this display (counted left to right,
#                      full-screen apps skipped)
#           next|prev  the desktop to the right / left on this display (no wrap)
#   --stay  come back to the desktop you were on (default: follow the window)
#   --dry   only print the plan (target desktop, method, grab point)
# Needs: "Switch to Desktop 1-9" shortcuts on (ctrl+1..9) and Accessibility for
# whatever runs it (skhd).
# Native full-screen windows leave fullscreen first. The cursor is put back after.
. "$(dirname "$0")/lib.sh"
window_lock "$@"
set -o pipefail
drag="$here/bin/spacedrag"

to="$1"; stay=false; dry=false
for a in "$@"; do
  [ "$a" = "--stay" ] && stay=true
  [ "$a" = "--dry" ] && dry=true
done

# a native fullscreen window first comes back to a normal desktop
$dry || "$here/unfs.sh"
win=$(yabai -m query --windows --window 2>/dev/null) || exit 0
read -r id pid space display app < <(jq -r '"\(.id) \(.pid) \(.space) \(.display) \(.app)"' <<<"$win")
title=$(jq -r '.title' <<<"$win")

# macOS numbers desktops across all displays (Desktop 1, 2, 3 ...), in yabai's
# space order with full-screen spaces left out. ctrl+N only works when Desktop
# N is on the display that has focus, so we stay within this display.
read -r from_num target_space target_num < <(jq -r \
    --argjson space "$space" --argjson display "$display" --arg to "$to" '
  [ map(select(."is-native-fullscreen" | not)) | sort_by(.index)
    | to_entries[] | {space: .value.index, display: .value.display, num: (.key + 1)} ] as $all
  | ($all | map(select(.display == $display))) as $here
  | ($here | map(.space) | index($space)) as $cur
  | if $cur == null then empty else
      (if $to == "next" then $cur + 1
       elif $to == "prev" then $cur - 1
       elif ($to | test("^[1-9]$")) then ($to | tonumber) - 1
       else -1 end) as $t
      | if $t < 0 or $t >= ($here | length) then empty
        else "\($here[$cur].num) \($here[$t].space) \($here[$t].num)" end
    end' < <(yabai -m query --spaces))
[ -n "$target_num" ] && [ "$target_space" != "$space" ] && [ "$target_num" -le 9 ] || exit 0

# Method and title-bar grab points per app. Offsets are from the window's
# top-left; W means "window width minus". Each point is checked with the
# accessibility API and used only if it lands on this app's own bare window
# or toolbar (never a button, tab, text field, or another app's window on top).
case "$app" in
  # Chromium/Electron apps: grabbed fine, but macOS leaves them behind.
  # Finder: carried once in testing, then left behind every time.
  "Brave Browser"|"Google Chrome"|Arc|Chromium|"Microsoft Edge"|Claude|Slack|Discord|"Visual Studio Code"|Cursor|Notion|Finder)
                                 method=mc ;;
  cmux|Ghostty|Terminal|iTerm2)  method=drag; cands="100,4 200,4 100,12" ;;     # y+4 is bare window; below is cmux's own header
  *)                             method=drag; cands="100,12 W100,10 120,6 100,4" ;;
esac

grab_point() {
  local fx fy fw c dx dy x y hit role
  read -r fx fy fw < <(jq -r '"\(.frame.x | floor) \(.frame.y | floor) \(.frame.w | floor)"' <<<"$win")
  for c in $cands; do
    dx=${c%,*}; dy=${c#*,}
    [ "${dx#W}" != "$dx" ] && dx=$(( fw - ${dx#W} ))
    x=$(( fx + dx )); y=$(( fy + dy ))
    hit=$("$drag" --probe "$x" "$y" 2>/dev/null)
    role=$(cut -d'|' -f2 <<<"$hit")
    if [ "${hit%%|*}" = "$pid" ] && { [ "$role" = "AXWindow" ] || [ "$role" = "AXToolbar" ]; }; then
      echo "$x $y"; return 0
    fi
  done
  return 1
}

moved() {   # wait up to 1 s for yabai to see the window on the target desktop
  for _ in $(seq 1 10); do
    [ "$(yabai -m query --windows --window "$id" | jq -r '.space')" = "$target_space" ] && return 0
    sleep 0.1
  done
  return 1
}

# Mission Control route. Each display has its own part of Mission Control;
# its Spaces Bar sits at the display's top-left corner, which is how
# "spacedrag --mc" picks it. It prints "wx wy tx ty": the centre of this
# window's thumbnail and of the "Desktop N" button ("-" if not found).
mc() { "$drag" --mc "$dx0" "$dy0" "$title" "Desktop $target_num" 2>/dev/null; }

send_mc() {
  local wx wy tx ty ox oy hold same
  # Mission Control only knows titles, so two windows with the same one can't be told apart
  same=$(yabai -m query --windows --space "$space" | jq --arg t "$title" '[.[] | select(."is-visible" and .title == $t)] | length')
  if [ -z "$title" ] || [ "$same" != 1 ]; then
    osascript -e 'display notification "Two windows here have the same title" with title "Window not moved"'
    return 1
  fi
  read -r dx0 dy0 < <(yabai -m query --displays --display "$display" \
      | jq -r '"\(.frame.x | floor) \(.frame.y | floor)"')
  hold=$(( dy0 + 4 ))                    # just inside the display's top edge
  open -a "Mission Control"
  for _ in $(seq 1 20); do               # wait up to ~2 s for it to open
    read -r wx wy tx ty < <(mc)
    [ -n "$wx" ] && [ "$wx" != "-" ] && break
    sleep 0.1
  done
  if [ -z "$wx" ] || [ "$wx" = "-" ]; then
    "$drag" --esc
    echo "sendspace: $app window not found in Mission Control" >&2; return 1
  fi
  sleep 0.25                             # let the thumbnails settle
  read -r wx wy tx ty < <(mc)
  # Pick the thumbnail up and hold it at the top edge so the Spaces Bar opens
  # (collapsed, its buttons sit above the screen), then drop it on the desktop.
  trap '"$drag" --up "$wx" "$wy"' EXIT     # never leave the mouse button held down
  "$drag" --down "$wx" "$wy"; sleep 0.1
  "$drag" --glide "$wx" "$wy" "$wx" "$hold" 0.25
  for i in $(seq 1 15); do
    sleep 0.1
    read -r _ _ tx ty < <(mc)
    [ "$ty" != "-" ] && [ -n "$ty" ] && [ "$ty" -gt "$dy0" ] && break
    "$drag" --drag $(( wx + i % 2 )) "$hold"    # keep moving so it notices
    ty=""
  done
  if [ -z "$ty" ]; then
    "$drag" --glide "$wx" "$hold" "$wx" "$wy" 0.2; "$drag" --up "$wx" "$wy"; trap - EXIT
    "$drag" --esc
    echo "sendspace: Desktop $target_num not found in Mission Control" >&2; return 1
  fi
  sleep 0.15                             # the bar finishes growing
  ox=$tx; oy=$ty
  read -r _ _ tx ty < <(mc)
  if [ -z "$ty" ] || [ "$ty" = "-" ]; then tx=$ox; ty=$oy; fi
  "$drag" --glide "$wx" "$hold" "$tx" "$ty" 0.2; sleep 0.15
  "$drag" --up "$tx" "$ty"; trap - EXIT; sleep 0.3
  "$drag" --esc; sleep 0.4                                # close Mission Control
  $stay || { "$drag" --key "$target_num"; sleep 0.4; }   # follow the window
  return 0
}

if $dry; then
  gp=""; [ "$method" = drag ] && gp=$(grab_point)
  echo "window $id ($app): desktop $from_num -> $target_num (space $space -> $target_space), method $method${gp:+, grab $gp} stay=$stay"
  exit 0
fi

cursor=$("$drag" --where)
ok=false
if [ "$method" = drag ] && gp=$(grab_point); then
  read -r gx gy <<<"$gp"
  "$drag" "$gx" "$gy" "$target_num" 0.4
  if moved; then
    ok=true
    $stay && { "$drag" --key "$from_num"; sleep 0.45; }
  else
    "$drag" --key "$from_num"; sleep 0.45      # undo the desktop switch, then try mc
  fi
fi
if ! $ok; then
  send_mc && moved && ok=true
fi
read -r cx cy <<<"$cursor"; "$drag" --warp "$cx" "$cy"
$ok || { echo "sendspace: window $id did not move" >&2; exit 0; }

# yabai does not see the move happen, so its tiling tree can keep a stale
# slot. Taking a tiled window out of the tree and back in fixes that.
if [ "$(jq -r '."is-floating"' <<<"$win")" = "false" ]; then
  yabai -m window "$id" --toggle float && yabai -m window "$id" --toggle float
fi

if $stay; then
  # focus the top window left on the desktop we came back to
  back=$(yabai -m query --windows --space "$space" 2>/dev/null | jq -r '
    map(select(."is-visible" and .subrole == "AXStandardWindow" and .layer == "normal"
               and (."is-minimized" | not))) | first | .id // empty')
  [ -n "$back" ] && yabai -m window --focus "$back"
else
  yabai -m window --focus "$id"
fi
exit 0
