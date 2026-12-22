---
name: mac-keyboard-control
description: Drive a Mac that runs the mouseless-mac setup (yabai, skhd, Neru) through text instead of screenshots. Use for moving, focusing or arranging windows, clicking things inside apps, taking screenshots of a screen, or debugging the hotkeys.
---

# Driving the Mac through text

Read state as text, act with one command, check with a query. Take a screenshot only when how something *looks* is the question.

Cheapest first: `yabai -m query` + jq, then a script with `--dry` (`focus`, `place`, `move`, `sendspace`, `newdesktop` and `removedesktop` have it), then a real key press with `osascript`, then `neru query hints --json`, and only then a screenshot.

## Read
```bash
yabai -m query --windows --window | jq -c '{id,app,display,"is-floating",frame}'      # focused window
yabai -m query --windows | jq -r '.[] | select(."is-visible" and .subrole=="AXStandardWindow") | "\(.id) \(.app) d\(.display)"'
yabai -m query --displays | jq -c '.[] | {index,frame}'
neru action move_mouse --window && neru query hints --json                             # what can be clicked in the focused app
```

## Act
```bash
yabai -m window --focus <id>                 # or: ~/.config/skhd/focus.sh west|east|north|south
~/.config/skhd/move.sh north                 # window to the screen above
~/.config/skhd/place.sh left                 # rectangle-style half
~/.config/skhd/shot.sh window clip           # screenshot of the focused window to the clipboard
osascript -e 'tell application "System Events" to key code 37 using {control down, option down}'   # press a real hotkey
```
Key codes: h 4, j 38, k 40, l 37, n 45, p 35, s 1, tab 48, space 49, return 36, esc 53.

## Gotchas
- Neru only labels the screen the pointer is on. Run `neru action move_mouse --window` first.
- `neru query hints` reads the focused window, so focus the app you want first or you get the terminal.
- `yabai -m query --windows --window east` only sees tiled windows. `~/.config/skhd/focus.sh east --dry` prints what's really there, floating windows included.
- With SIP on, yabai can't create desktops or send windows to them. `sendspace.sh`, `newdesktop.sh` and `removedesktop.sh` work around it.
- Don't use yabai's `--toggle native-fullscreen`, it can freeze yabai. `~/.config/skhd/unfs.sh` takes the focused window out of fullscreen.
- Don't run `neru docs`, it opens a browser tab.
- After changing a key, press it for real with osascript. Calling the script directly skips skhd and hides bugs.
