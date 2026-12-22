# Keyboard window setup: cheat sheet

`⌥` = Option, `⌃` = Control, `⌘` = Command, `⇧` = Shift. A white border shows which window has focus.

**The pattern:** `H J K L` = left, down, up, right everywhere. Arrow keys still work as backups.

| Modifier | Family |
|---|---|
| `⌥` | Focus and arrange |
| `⌃⌥` | Rectangle-style placement |
| `⌃⌥⌘` | Move windows between screens |
| `⌥⇧` + `Space` `J` `;` `N` | Inside apps (Neru): click, scroll, point, notifications |
| add `⇧` | The "stronger" version (move divider, send but stay) |

## Focus
| Keys | Does |
|---|---|
| `⌥H` `⌥J` `⌥K` `⌥L` | Focus the window left / down / up / right (tiled or floating); at the edge, the screen on that side |
| `⌥Tab` | Back to the last window |
| `⌥1` `⌥2` `⌥3` | Focus screen 1 / 2 / 3 |

## Arrange tiles
| Keys | Does |
|---|---|
| `⌃⌥H J K L` | Swap with the neighbour (on a tiled screen); alone on the desktop, take that half |
| `⌃⌥⇧H J K L` | Move the divider |
| `⌥F` | Fill the screen / go back; on a green-button fullscreen window, just leave fullscreen |
| `⌥B` | Make all splits equal |
| `⌥R` | Rotate: side by side <-> stacked |
| `⌥T` | This screen: tiled <-> free |

Any key that arranges, moves or sends a green-button fullscreen window takes it out of fullscreen first (~2 s animation, a macOS limitation).

## Rectangle keys
| Keys | Tiled screen | Free screen |
|---|---|---|
| `⌃⌥H` `J` `K` `L` (or arrows) | Swap into that side (nothing at the edge); alone on the desktop, that half (`⌃⌥⌫` puts it back in the tiles) | Left / bottom / top / right half |
| `⌃⌥↩` | Fill the screen | Maximise |
| `⌃⌥⌫` | Restore: un-fill, or put a lifted window back | |
| `⌃⌥U` `I` / `N` `M` | Lift the window into a corner: top-left, top-right / bottom-left, bottom-right | Corner |
| `⌃⌥D` `F` `G` | Lift the window into a third | Third |
| `⌃⌥E` `T` | Lift the window into two-thirds | Two-thirds |
| `⌃⌥C` | Lift the window and centre it | Centre |

## Move windows between screens
| Keys | Does |
|---|---|
| `⌃⌥⌘H` `J` `K` `L` (or arrows) | Move the window to the screen on that side; focus follows |
| `⌃⌥⌘N` / `⌃⌥⌘P` | Move it to the next / previous screen (cycles) |
| `⌥⇧1` `⌥⇧2` `⌥⇧3` | Move it to screen 1 / 2 / 3 |
| `⌃⌥⌘⇧H J K L N P` | Same moves, but you stay on the current screen |

"That side" means where the screens really sit. On my desk (monitor above, iPad on the left): from the laptop, `K` = monitor and `H` = iPad; from the monitor, `L` = laptop and `J` = iPad; from the iPad, `K` = monitor and `L` = laptop.

Tiled windows join the tiles over there; floating windows land centred at the same size.
Green-button fullscreen windows get taken out of fullscreen first, then moved (~2 s, the macOS animation can't be skipped).
Dragging with the mouse also works: drop on empty space to move, or on a window to swap.

## Desktops (Mission Control)
| Keys | Does |
|---|---|
| `⌃1` … `⌃9` | Switch to desktop N (macOS; numbered across all screens, fullscreen apps skipped; only reaches desktops on the screen you're on) |
| `⌃←` / `⌃→` | Previous / next desktop (macOS) |
| `⌃⌥⌘1` … `⌃⌥⌘9` | Send the window to desktop N **of its screen** (counted left to right); you follow it |
| `⌃⌥⌘[` / `⌃⌥⌘]` | Send it to the previous / next desktop; you follow it |
| `⌃⌥⌘⇧` + any of those | Send it, but stay where you are |
| `⌃⌥⌘=` | New desktop on this screen (~2 s) |
| `⌃⌥⌘-` | Remove this desktop (~3 s; refuses the last one on a screen) |

Sending takes ~3 s for terminal-type apps and ~4–6 s for Brave, Claude and Finder, because it goes through Mission Control (you'll see it flash). The cursor is put back where it was. Green-button fullscreen windows leave fullscreen first (~2 s extra).
Apps no longer receive `⌃1`–`⌃9` (macOS uses them for desktops).

## Screenshots (follow focus)
| Keys | Captures | Goes to |
|---|---|---|
| `⌥S` | Focused window | Clipboard |
| `⌥⇧S` | Focused window | File |
| `⌃⌥S` | Focused screen | Clipboard |
| `⌃⌥⇧S` | Focused screen | File |

## Inside apps
| Keys | Does |
|---|---|
| `⌥⇧Space` | Labels on every button, link, file and chat row in the focused window; type a label to click (Neru). WhatsApp takes ~0.6–1 s |
| `⌥⇧Space` again | Pixel mode: labels on things apps hide, like Notion's checkboxes and toggles |
| Label + hold `⌘` | Cmd-click it (e.g. open a link in a new tab) |
| Label + hold `⌥` | Right-click it (context menu) |
| Label on a file, then `⌘O` | Open it (Finder). In list view, just type the file's first letters instead |
| `⌥⇧J` | Scroll mode: hold `j` `k` to glide down/up (smooth, Homerow speed), `⇧J` `⇧K` faster, `d` `u` half page, `gg` `G` top/bottom, `h` `l` sideways, `Tab` pick which pane to scroll (type any label in it, e.g. a WhatsApp chat row), `Esc` to leave (also stops a scroll that keeps going) |
| `⌥⇧;` | Grid: point anywhere, even where no labels appear |
| `⌥⇧N` | Labels on notification banners, like a WhatsApp call's Accept / Decline (they show on the laptop screen) |
| `Esc` | Leave any Neru mode |

Neru config: `~/.config/neru/config.toml` (apply changes with `neru config reload`).
After `brew upgrade`, macOS may ask you to allow Neru under Accessibility again.

## Files
- `~/.config/yabai/yabairc`: layout, float rules, focus signals
- `~/.config/skhd/skhdrc`: every key above
- `~/.config/skhd/*.sh`: the logic behind the keys (`focus`, `place`, `move`, `run`, `display_toward`, `shot`, `sendspace`, `unfs`, `newdesktop`, `removedesktop`), plus `heal` (repairs yabai by itself, log in `/tmp/skhd-heal.log`), `refocus` and the shared `lib`
- `~/.config/skhd/bin/`: small Swift helpers (`spacedrag`, `pointer`, `unfullscreen`, `onscreen`)
- `~/.config/neru/config.toml`: in-app labels and scroll
- `~/.config/borders/bordersrc`: the focus border
