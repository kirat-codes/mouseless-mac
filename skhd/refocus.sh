#!/usr/bin/env bash
# If nothing has focus, focus the top window on this desktop. Run by yabai's signals.
. "$(dirname "$0")/lib.sh"
yabai -m query --windows --window >/dev/null 2>&1 && exit 0
id=$(yabai -m query --windows --space 2>/dev/null | jq -r 'map(select(."is-visible" and .subrole == "AXStandardWindow" and .layer == "normal")) | first | .id // empty')
[ -n "$id" ] && yabai -m window --focus "$id" 2>/dev/null
exit 0
