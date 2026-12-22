# Keyboard window setup: cheat sheet

`⌥` = Option, `⌃` = Control, `⌘` = Command, `⇧` = Shift. A white border shows which window has focus.

**The pattern:** `H J K L` = left, down, up, right everywhere.

| Modifier | Family |
|---|---|
| `⌥` | Focus and arrange |
| `⌃⌥` | Rectangle-style placement |
| `⌃⌥⌘` | Send windows to another screen or desktop |
| `⌃⌥⇧` | Resize |
| `⌥⇧` + `Space` `J` `;` `N` | Inside apps (Neru): click, scroll, point, notifications |

## Focus
| Keys | Does |
|---|---|
| `⌥H` `⌥J` `⌥K` `⌥L` | Focus the window left / down / up / right (tiled or floating); at the edge, the screen on that side. Also works right after you close the last window on a screen |
| `⌥Tab` | Back to the last window |
| `⌥1` `⌥2` `⌥3` | Focus screen 1 / 2 / 3 (needs a window open there) |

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
| `⌃⌥H` `J` `K` `L` | Swap into that side (nothing at the edge); alone on the desktop, that half (`⌃⌥⌫` puts it back in the tiles) | Left / bottom / top / right half |
| `⌃⌥↩` | Fill the screen | Maximise |
| `⌃⌥⌫` | Restore: un-fill, or put a lifted window back | |
| `⌃⌥U` `I` / `N` `M` | Lift the window into a corner: top-left, top-right / bottom-left, bottom-right | Corner |
| `⌃⌥D` `F` `G` | Lift the window into a third | Third |
| `⌃⌥E` `T` | Lift the window into two-thirds | Two-thirds |
| `⌃⌥C` | Lift the window and centre it | Centre |

## Move windows between screens
| Keys | Does |
|---|---|
| `⌃⌥⌘H` `J` `K` `L` | Move the window to the screen on that side; focus follows |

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
| `⌃⌥⌘=` | New desktop on this screen (~1 s) |
| `⌃⌥⌘-` | Remove this desktop (~3 s; refuses the last one on a screen) |

Sending takes ~3 s, because it goes through Mission Control (you'll see it flash). The cursor is put back where it was. Green-button fullscreen windows leave fullscreen first (~2 s extra).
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
| Label + hold `⌃` | Right-click it (context menu). Hold it for the last letter |
| Label on a file, then `⌘O` | Open it (Finder). In list view, just type the file's first letters instead |
| `⌥⇧J` | Scroll mode: hold `j` `k` to glide down/up (smooth, Homerow speed), `⇧J` `⇧K` faster, `d` `u` half page, `gg` `G` top/bottom, `h` `l` sideways, `Esc` to leave (also stops a scroll that keeps going) |
| `Tab` / `⇧Tab` in scroll mode | Next / previous pane. Each pane that scrolls shows a small number, the active one gets an orange outline |
| `1`-`9` in scroll mode | Jump straight to that pane |
| `f` in scroll mode | Click something by label, like Vimium. Leaves scroll mode |
| `⇧F` in scroll mode | Only point at a spot by label and scroll there, if a pane has no number |
| `⌥⇧;` | Grid: point anywhere, even where no labels appear |
| `⌥⇧N` | Labels on notification banners only, like a WhatsApp call's Accept / Decline. No banner showing? It opens Notification Center |
| `Esc` | Leave any Neru mode |

Neru config: `~/.config/neru/config.toml` (apply changes with `neru config reload`).
After `brew upgrade`, macOS may ask you to allow Neru under Accessibility again.

## Files
- `~/.config/yabai/yabairc`: layout, float rules, focus signals
- `~/.config/skhd/skhdrc`: every key above
- `~/.config/skhd/wm.swift`: the logic behind every key, one program. After editing it: `cd ~/.config/skhd && swiftc -O wm.swift -o wm`
- `/tmp/wm.log`: when it had to restart a stuck yabai
- `skhd/panes.swift` in the repo: finds the panes for scroll mode. `./install.sh` rebuilds both programs
- `~/.config/neru/config.toml`: in-app labels and scroll
- `~/.config/borders/bordersrc`: the focus border
