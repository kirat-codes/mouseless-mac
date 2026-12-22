#!/usr/bin/env bash
# Get yabai working again, and do nothing when it is fine. Two things go wrong:
#   frozen  yabai stops answering, so every key hangs
#   lost    an app restarted and yabai has no handle on its new window. It is on
#           screen but no key can reach it.
# Only a yabai restart fixes either one.
# Usage: heal.sh            fix both
#        heal.sh --frozen   only check for a freeze (fast, used before every command)
#        heal.sh --check    only print the ids of lost windows
. "$(dirname "$0")/lib.sh"
ignore=/tmp/skhd-heal-ignore.$UID    # windows a restart did not bring back, for 1 minute
y() { perl -e 'alarm 2; exec @ARGV' /opt/homebrew/bin/yabai -m "$@" 2>/dev/null; }

answers() { { y query --displays >/dev/null; } 2>/dev/null; }

lost() {
  local shown id pid
  [ -n "$(find "$ignore" -mmin +1 2>/dev/null)" ] && rm -f "$ignore"
  shown=$("$here/bin/onscreen" | jq -sc .)
  y query --windows | jq -r --argjson shown "${shown:-[]}" '
    .[] | select(."has-ax-reference" == false and (.id | IN($shown[]))) | "\(.id) \(.pid)"' |
    while read -r id pid; do
      grep -qx "$id" "$ignore" 2>/dev/null && continue
      # a frozen app would not come back either, so leave it until it answers
      "$here/bin/onscreen" --answers "$pid" && echo "$id"
    done
}

restart() {   # restart yabai and wait (up to 4 s) until it answers
  echo "$(date '+%F %T') restarting yabai: $1" >> /tmp/skhd-heal.log
  pkill -f '^(/opt/homebrew/bin/)?yabai -m ' 2>/dev/null
  /opt/homebrew/bin/yabai --restart-service
  SECONDS=0
  while [ $SECONDS -lt 4 ]; do sleep 0.1; answers && return; done
}

[ "$1" = --check ] && { lost; exit 0; }

if ! answers; then
  # one rescue at a time; whoever waited checks again. A yabai that is just
  # starting gets a moment first.
  [ -z "$HEAL_LOCK" ] && HEAL_LOCK=1 exec /usr/bin/lockf -k -t 8 /tmp/skhd-heal.lock "$0" "$@"
  sleep 0.5
  answers || restart "not answering"
fi
[ "$1" = --frozen ] && exit 0
remember() { y query --windows | jq -r '.[] | select(."has-ax-reference" == false) | .id' > /tmp/skhd-heal-hidden.$UID; }
[ -n "$(lost)" ] || { remember; exit 0; }

# never restart yabai in the middle of another script's move
[ -z "$SKHD_WINLOCK" ] && SKHD_WINLOCK=1 exec /usr/bin/lockf -k -t 15 /tmp/skhd-window.lock "$0" "$@"
floating=$(y query --windows | jq -r '.[] | select(."is-floating") | .id')
restart "lost $(lost | tr '\n' ' ')"
SECONDS=0
while [ $SECONDS -lt 2 ] && [ -n "$(lost)" ]; do sleep 0.1; done
# a restart forgets which windows you had floated by hand
for id in $floating; do
  y query --windows --window "$id" | jq -e '."is-floating" == false' >/dev/null && y window "$id" --toggle float
done
lost >> "$ignore"
remember
exit 0
