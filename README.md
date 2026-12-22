# mouseless-mac

My macOS setup for never touching the trackpad. yabai tiles the windows, skhd does the hotkeys, Neru puts little letter labels on anything clickable, and JankyBorders draws a white border so I can see where focus is.

The side effect I didn't plan for: the same setup makes AI agents (Claude Code in my case) way cheaper at driving my Mac. Instead of screenshotting the screen and guessing where to click, the agent asks yabai and Neru for text. More on that below, with numbers.

Works across multiple displays. I run a laptop, a monitor above it and an iPad on Sidecar, and every key knows which screen is actually where.

## Install

```bash
git clone https://github.com/kirat-codes/mouseless-mac.git
cd mouseless-mac
./install.sh
```

You need macOS 14 or newer, [Homebrew](https://brew.sh) and the Xcode command line tools (`xcode-select --install`).

The script brew-installs whatever you're missing out of yabai, skhd, borders and Neru, builds the one Swift program behind the keys, symlinks the configs into `~/.config` (your old ones get renamed to `.bak`) and starts everything.

Then the part macOS won't let a script do, all in System Settings:

- Privacy & Security > Accessibility: turn on yabai, skhd and Neru.
- Privacy & Security > Screen & System Audio Recording: turn on skhd for the screenshot keys and Neru for pixel mode.
- Desktop & Dock > Mission Control: "Displays have separate Spaces" on, "Automatically rearrange Spaces based on most recent use" off.

Restart the three so they pick it up:

```bash
yabai --restart-service; skhd --restart-service; neru services restart
```

The configs are symlinks, so keep the cloned folder where it is and edit the files there. To update, `git pull` and run `./install.sh` again.

Edited one of the `.swift` files? Run `./install.sh` again to rebuild.

SIP stays on. yabai's scripting addition isn't needed.

## The keys

Everything uses `h j k l` for directions. The modifier tells you what kind of thing you're doing:

| Modifier | What it does |
|---|---|
| `⌥` | focus windows, arrange tiles |
| `⌃⌥` | Rectangle-style placement (halves, thirds, corners) |
| `⌃⌥⌘` | throw windows between screens and desktops |
| `⌥⇧` | inside apps, via Neru: `Space` click, `J` scroll, `;` point anywhere, `N` notifications |

A few I use all day:

- `⌥h/j/k/l` focus the window in that direction. If there's nothing there it hops to the next screen.
- `⌃⌥h/l` swap with the neighbour (tiled) or snap to a half (floating).
- `⌃⌥⌘k` send the window to the screen above, focus follows.
- `⌥⇧Space` labels on every button, link, file and chat row. Type the letters to click. Finish a label with `⌘` held for cmd-click, `⌃` for right-click. Press `⌥⇧Space` again for pixel mode, which finds stuff apps hide (Notion's checkboxes, for example).
- `⌥⇧J` scroll mode. Hold `j`/`k` for a smooth scroll, `Tab` goes to the next pane, `1`-`9` jumps to one. Every pane that scrolls gets a number.
- `⌥S` screenshot of the focused window straight to the clipboard.

Full list in [CHEATSHEET.md](CHEATSHEET.md).

## Why it's good for AI agents

Screenshot-based computer use is expensive. Every look at the screen is an image, and the agent usually needs one to find the target and another to check it worked. With this setup the agent reads state as text and acts with one command:

```bash
yabai -m query --windows --window | jq -c '{id,app,display}'   # ~34 tokens
neru query hints --json --role button --text Send             # ~85 tokens
yabai -m window --focus east                                   # prints nothing
```

I measured it on my own machine (3 displays, 10 windows open). Screenshot side is one image before and one after each action:

| Task | Screenshots (standard) | Screenshots (high-res models) | Text | Roughly |
|---|---|---|---|---|
| focus the window to the right | 3,120 | ~9,500 | ~70 | 45x / 135x fewer |
| which screen is Brave on | 4,674 | 14,006 | ~40 | 115x / 350x |
| move a window to the monitor | 6,234 | 18,790 | ~400 | 16x / 47x |
| click Send in WhatsApp | 3,128 | 9,048 | ~230 | 14x / 39x |
| a 10-step workflow | ~31,200 | ~90,000 | ~1,340 | 23x / 70x |

Text queries came back in 12-108 ms. Just capturing one screen took 240-450 ms.

Image tokens use Anthropic's current `ceil(w/28) × ceil(h/28)` rule (about 1,550 per screen on older models, up to ~4,800 on the newer high-res ones). Text tokens are characters / 3.5, so treat these as estimates, not a bill. Also:

- An unfiltered `neru query hints --json` on a busy app (WhatsApp, ~8,800 tokens) can cost more than a screenshot. Filter with `--role`/`--text` or jq.
- Screenshots are still the right call when the question is how something *looks*, or when an app exposes junk accessibility info. A cropped one is cheap (400x300 ≈ 165 tokens).

### Where it sits next to browser agents

Browser harnesses (Playwright, Claude in Chrome, the built-in browser panes) already do this trick for web pages: they read the DOM instead of pixels. Desktop apps had nothing like that, so agents fell back to screenshots. This fills the gap for the rest of the Mac. Rough rule I use:

- web page → browser tool, read the DOM
- desktop window, layout, screens → yabai queries + skhd keys
- buttons inside a native app → `neru query hints`
- "does this look right?" → one screenshot, cropped if possible

There's a ready-made Claude Code skill for this in [`agent-skill/`](agent-skill/mac-keyboard-control/SKILL.md). To install it:

```bash
mkdir -p ~/.claude/skills && cp -R agent-skill/mac-keyboard-control ~/.claude/skills/
```

## What's in here

```
yabai/yabairc        tiling, float rules, keeps focus sane when windows close
skhd/skhdrc          every hotkey
skhd/wm.swift        what the hotkeys do, all of it
skhd/panes.swift     finds the scrollable panes for scroll mode
skhd/labels.swift    adds labels Neru misses (icons in Electron apps, notification banners)
neru/config.toml     labels, smooth scroll, per-app fixes (WhatsApp, Finder)
borders/bordersrc    the focus border
agent-skill/         Claude Code skill for driving all of this cheaply
```

## Stuff that bit me

- yabai's own `--focus east` only sees tiled windows. `wm focus` does it by geometry so floating windows and picture-in-picture don't break it.
- yabai's `--display west` guessed wrong for my layout. `wm` picks the screen by where it physically sits.
- Neru only labels the screen the pointer is on, so every Neru hotkey moves the pointer to the focused window first.
- Neru scrolls whatever is under the pointer and has no idea what a pane is, so `panes.swift` finds them. Native apps have real scroll areas, web apps only give it away in their css classes (or by having children sticking out the bottom), and WhatsApp only through its "scroll by page" actions.
- WhatsApp (Catalyst) reports its tabs and chat rows as plain text, and Finder's icon view files are images. Both need `additional_clickable_roles`, see the config.
- Notion pages are one giant text area as far as accessibility goes, so normal hints stop at the edge. That's what the second `⌥⇧Space` press is for.
- Finder list view gets a label on every cell, which is a lot. I use icon or column view, or just type the start of a file name.
- Without SIP off, yabai can't move windows between desktops. `wm send` drags the window's thumbnail in Mission Control for you, which works but takes about 3 s. Good enough for me.
- After `brew upgrade` you sometimes have to re-tick Accessibility for Neru.
- yabai forgets a window after you green-button fullscreen it and come back. It just sits there unmanaged on top of the tiles. `wm` takes it out of fullscreen and puts it back in the layout before it arranges, moves or sends it. Costs ~2 s of macOS animation, nothing I can do about that.
- Mashing keys fast used to start a few commands at once and they'd fight over the same window. Now they take a lock and queue up in order.
- yabai can lose an app that just restarted (or updated itself). The window is right there, but yabai has no handle on it, so `⌥HJKL` skips it like it doesn't exist. Only restarting yabai fixes that, so `wm heal` spots it and does the restart for you, on app launch, on wake and after a focus key. A frozen yabai gets restarted too.
- Close the last window on a screen and nothing has focus, so "focus left" had no left to start from. It starts from the screen itself now.
- Some apps (Claude does it) put their own window on the always-on-top layer for a while. I was skipping that layer because of picture-in-picture, so the app just vanished from `⌥HJKL`.
- Unplug a screen and yabai renumbers the rest. `⌥3` now goes to the last screen you have instead of doing nothing.
- Right after a desktop or fullscreen switch yabai says nothing is focused for a moment. I took that as "nothing to do" and quit, so keys felt random. Now it waits a bit, then uses the top window on that desktop.
- Playwright's Chrome for Testing windows resize themselves and wreck the tiles, so yabai floats them.
- `⌥⇧N` used to label the banners plus everything in the app behind them, so good luck finding the right one. `labels.swift` only hands Neru the banners.
- Electron apps forget to tell macOS about small stuff, like the cross on a tab in Claude. `labels.swift` runs Neru's `contour` scan next to the normal one and keeps the icons that have no label yet.
- Right-click was `⌥` + label for a while and did nothing half the time. skhd grabs `⌥HJKL`, `⌥F` and `⌥S` before Neru gets to see them. It's `⌃` now.
- Don't use yabai's `--toggle native-fullscreen`. It froze yabai for me mid animation, which left a frozen picture of the window on screen and every key queued behind it. `wm` flips AXFullScreen itself, with a timeout.
- This used to be 13 shell scripts and 4 Swift helpers. Every key press started bash, perl and jq a few times over. One program talking to yabai's socket is about a third of the code, and focus went from 129 ms to 78 ms, most of which is macOS.
- skhd runs every command through your login shell, so a slow `.zshenv` slows down every key. install.sh points skhd at `/bin/dash` instead.
- Mission Control ignores a drag for the first bit of its opening animation, even though accessibility already reports the thumbnails in place. Hence the 0.3 s wait.

## Credits

[yabai](https://github.com/asmvik/yabai) and [skhd](https://github.com/asmvik/skhd) by asmvik, [Neru](https://github.com/y3owk1n/neru) by y3owk1n, [JankyBorders](https://github.com/FelixKratz/JankyBorders) by FelixKratz. I just glued them together.

MIT.
