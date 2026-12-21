#!/usr/bin/env bash
# Focus the nearest window in a direction: west, east, north or south.
# Works for tiled and floating windows on every display. If there is no window
# that way (or nothing is focused), focus moves to the display that way.
# Usage: focus.sh east         focus it
#        focus.sh east --dry   only print which window would get focus
export PATH=/opt/homebrew/bin:/usr/bin:/bin:$PATH
set -o pipefail

dir="$1"
windows=$(yabai -m query --windows) || exit 1

target=$(jq -r --arg dir "$dir" --arg from "${FROM:-}" '
  def abs: if . < 0 then -. else . end;
  def center: {x: (.frame.x + .frame.w / 2), y: (.frame.y + .frame.h / 2)};
  # true when this window completely covers window $o
  def contains($o): .frame.x <= $o.frame.x and .frame.y <= $o.frame.y
      and .frame.x + .frame.w >= $o.frame.x + $o.frame.w
      and .frame.y + .frame.h >= $o.frame.y + $o.frame.h;

  # yabai lists windows front to back, so a lower z means "on top".
  [ to_entries[] | .value + {z: .key} ]
  | map(select(."is-visible" and (."is-minimized" | not) and (."is-hidden" | not)
               and .subrole == "AXStandardWindow")) as $all
  | ($all | map(select(if $from != "" then (.id | tostring) == $from
                       else ."has-focus" end)) | first) as $cur
  | if $cur == null then empty else
      ($cur | center) as $c
      | $all
      | map(select(.id != $cur.id))
      # skip picture-in-picture and other always-on-top windows
      | map(select(.layer == "normal" or .layer == null))
      # skip windows fully hidden behind another window (the focused one excepted)
      | map(. as $w | select(all($all[]; .id == $cur.id or .id == $w.id
                                         or .z >= $w.z or (contains($w) | not))))
      | map(. + {c: center})
      | map(. + {dx: (.c.x - $c.x), dy: (.c.y - $c.y)})
      | map(select(($dir == "east"  and .dx > 0) or ($dir == "west"  and .dx < 0)
                or ($dir == "south" and .dy > 0) or ($dir == "north" and .dy < 0)))
      # closest in that direction; sideways drift counts double;
      # a window on the same display wins over one on another display
      | map(. + {score: ((if $dir == "east" or $dir == "west"
                          then (.dx | abs) + 2 * (.dy | abs)
                          else (.dy | abs) + 2 * (.dx | abs) end)
                         + (if .display == $cur.display then 0 else 100000 end))})
      | sort_by(.score) | first // empty
      | "\(.id) \(.app)"
    end' <<<"$windows")

if [ "$2" = "--dry" ]; then echo "${target:-display $dir}"; exit 0; fi
if [ -n "$target" ]; then
  yabai -m window --focus "${target%% *}"
else
  # No window that way: go to the screen on that side (by real position).
  to=$("$(cd "$(dirname "$0")" && pwd)/display_toward.sh" "$dir")
  [ -n "$to" ] && yabai -m display --focus "$to" 2>/dev/null
fi
exit 0
