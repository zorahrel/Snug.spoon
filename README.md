<p align="center">
  <img src="docs/icon.svg" width="128" height="128" alt="Snug icon">
</p>

<h1 align="center">Snug</h1>

<p align="center">
  <b>One hotkey that tidies the windows you already have.</b><br>
  Keeps your layout, snaps it to halves and thirds, leaves no gaps and no hidden windows.
</p>

<p align="center">
  <a href="https://github.com/zorahrel/Snug.spoon/actions/workflows/test.yml"><img src="https://img.shields.io/github/actions/workflow/status/zorahrel/Snug.spoon/test.yml?style=flat-square&label=tests&labelColor=1b1c38&color=ff8a3d" alt="tests"></a>
  <a href="https://www.hammerspoon.org"><img src="https://img.shields.io/badge/Hammerspoon-Spoon-ff8a3d?style=flat-square&labelColor=1b1c38" alt="Hammerspoon Spoon"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-ff8a3d?style=flat-square&labelColor=1b1c38" alt="MIT license"></a>
</p>

<p align="center">
  <a href="#install">Install</a> &nbsp;·&nbsp; <a href="#what-one-press-does">What it does</a> &nbsp;·&nbsp; <a href="#options">Options</a> &nbsp;·&nbsp; <a href="#how-it-works">How it works</a>
</p>

<p align="center">
  <img src="docs/demo.gif" width="900" alt="Messy windows become a clean layout after one press of Control Option Command Space">
</p>

Drag windows roughly where you want them. Press <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>Space</kbd>.
Snug reads the layout you made by hand and makes it clean. It never imposes a grid, and nothing
moves until you press the key.

## What one press does

**Keeps your layout.** Two columns stay two columns, a stack stays a stack.

**Snaps to clean fractions.** Edges land on halves, thirds and quarters, and on each other.

**No gaps, no overlaps.** Every window grows until it touches a neighbour or the screen edge.
Nothing stays hidden under another window, nothing hangs off the screen.

**Follows your nudge.** Two full screen windows on top of each other: nudge one sideways and they
go side by side, nudge it down and they stack.

**Brings everything to the front,** then gives focus back to the window you were using.

**Safe to press twice.** A tidy layout stays exactly as it is.

**Respects stubborn apps.** If an app refuses a size (a minimum height, the Terminal character
grid), Snug leaves that window as it is and fits the others around it.

## Why another window tool

|                                | Moves windows on its own | Starts from the layout you made |
| ------------------------------ | :----------------------: | :-----------------------------: |
| AeroSpace, yabai, Amethyst     |           yes            |               no                |
| Rectangle, Magnet              |            no            |               no                |
| **Snug**                       |          **no**          |             **yes**             |

Tiling managers are great until a window you placed by hand gets moved for you. Snap tools put
windows on preset spots. Snug sits in between: every window, once, only when you ask, and the
layout stays yours.

## Install

You need [Hammerspoon](https://www.hammerspoon.org) with Accessibility permission.

```sh
brew install --cask hammerspoon
git clone https://github.com/zorahrel/Snug.spoon ~/.hammerspoon/Spoons/Snug.spoon
```

Then add two lines to `~/.hammerspoon/init.lua` and reload:

```lua
hs.loadSpoon("Snug")
spoon.Snug:bindHotkeys({ tidy = { { "ctrl", "alt", "cmd" }, "space" } })
```

## Options

```lua
spoon.Snug.raise = true                        -- bring tidied windows to the front (default)
spoon.Snug.filter = function(win)              -- leave some windows alone
  return win:application():name() ~= "Finder"
end
spoon.Snug.options.minArea = 0.05              -- ignore windows under 5% of the screen (default 8%)
spoon.Snug.options.fractions = { 0, 1/2, 1 }   -- snap to halves only
```

Every option and its default is at the top of [`core.lua`](core.lua). To see what a press would
do without moving anything (needs `require("hs.ipc")` in your config):

```sh
hs -c 'print(spoon.Snug:dryRun())'
```

## How it works

[`core.lua`](core.lua) is plain Lua with no Hammerspoon calls, so the whole algorithm runs and is
tested without a Mac. For each screen:

1. Windows that mostly overlap share their area in equal parts, in the direction you nudged them.
2. Edges snap to handy fractions of the screen and to each other.
3. Partial overlaps are cut on a clean fraction. The window in front keeps its place.
4. Every window grows until it touches a neighbour or the screen edge.
5. One more snap pass, so the edges created in step 4 land on clean fractions too.

```sh
lua test/spec.lua
```

Every case checks the expected layout, no overlaps, nothing off screen, and that a second press
moves nothing. The demo above is drawn from those same cases by
[`docs/render-demo.py`](docs/render-demo.py), so it always shows what the code really does.

## License

MIT
