#!/usr/bin/env bash
# Print the index of the display that lies in a direction from the focused
# display, judged by where the screens' centres are (works for any arrangement,
# e.g. a monitor above-left of the laptop and an iPad beside it).
# Usage: display_toward.sh west|east|north|south   (prints nothing if none)
export PATH=/opt/homebrew/bin:/usr/bin:/bin:$PATH

dir="$1"
cur=$(yabai -m query --displays --display 2>/dev/null | jq -r '.index') || exit 1

yabai -m query --displays | jq -r --arg dir "$dir" --argjson cur "$cur" '
  def abs: if . < 0 then -. else . end;
  def center: {x: (.frame.x + .frame.w / 2), y: (.frame.y + .frame.h / 2)};
  (map(select(.index == $cur)) | first | center) as $c
  | map(select(.index != $cur) | . + {dx: (center.x - $c.x), dy: (center.y - $c.y)})
  # must lie mostly that way: the main offset is at least half the sideways one
  | map(select(($dir == "east"  and .dx > 0 and (.dx | abs) * 2 >= (.dy | abs))
            or ($dir == "west"  and .dx < 0 and (.dx | abs) * 2 >= (.dy | abs))
            or ($dir == "south" and .dy > 0 and (.dy | abs) * 2 >= (.dx | abs))
            or ($dir == "north" and .dy < 0 and (.dy | abs) * 2 >= (.dx | abs))))
  | map(. + {score: (if $dir == "east" or $dir == "west"
                     then (.dx | abs) + 2 * (.dy | abs)
                     else (.dy | abs) + 2 * (.dx | abs) end)})
  | sort_by(.score) | first | .index // empty'
