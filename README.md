# Snug.spoon

[![test](https://github.com/zorahrel/Snug.spoon/actions/workflows/test.yml/badge.svg)](https://github.com/zorahrel/Snug.spoon/actions/workflows/test.yml)

**One hotkey that tidies the windows you already have.** No preset layout to learn, no tiling
manager taking over your Mac. Drag windows roughly where you want them, press the hotkey, and
Snug makes that layout clean.

![Before and after one press](docs/demo.gif)

## What one press does

- **Keeps your layout.** Two columns stay two columns, a stack stays a stack. Snug reads what
  you made by hand, it does not impose a grid.
- **Snaps edges to clean fractions**: halves, thirds, quarters, and to each other.
- **No gaps, no overlaps.** Every window grows until it touches a neighbour or the screen edge.
  Nothing stays hidden under another window, nothing hangs off the screen.
- **Follows your nudge.** Two full screen windows on top of each other: nudge one sideways and
  they go side by side, nudge it down and they stack.
- **Brings everything to the front**, then gives focus back to the window you were using.
- **Pressing it again changes nothing.** The result is stable, so the hotkey is safe to mash.
- **Respects stubborn apps.** If an app refuses a size (minimum heights, the Terminal character
  grid), Snug keeps that window as it is and plans the rest around it.

Nothing moves until you press the hotkey: no watchers, no background tiling, no windows parked
off screen.

## Why not a tiling manager?

[AeroSpace](https://github.com/nikitabobko/AeroSpace), [yabai](https://github.com/koekeishiya/yabai)
and [Amethyst](https://github.com/ianyh/Amethyst) tile all the time, which is great until a window
you placed by hand gets moved for you. [Rectangle](https://rectangleapp.com) and friends move one
window per shortcut. Snug sits in between: **all windows, once, only when you ask, starting from
your own layout.**

## Install

You need [Hammerspoon](https://www.hammerspoon.org) (`brew install --cask hammerspoon`) with
Accessibility permission.

```sh
git clone https://github.com/zorahrel/Snug.spoon ~/.hammerspoon/Spoons/Snug.spoon
```

Then in `~/.hammerspoon/init.lua`:

```lua
hs.loadSpoon("Snug")
spoon.Snug:bindHotkeys({ tidy = { { "ctrl", "alt", "cmd" }, "space" } })
```

## Options

```lua
spoon.Snug.raise = true                -- bring tidied windows to the front (default)
spoon.Snug.filter = function(win)      -- leave some windows alone
  return win:application():name() ~= "Finder"
end
spoon.Snug.options.minArea = 0.05      -- ignore windows smaller than 5% of the screen (default 8%)
spoon.Snug.options.fractions = { 0, 1/2, 1 }  -- only halves
```

Every option is listed with its default at the top of [`core.lua`](core.lua).

Dry run, from a terminal (needs `require("hs.ipc")` in your config):

```sh
hs -c 'print(spoon.Snug:dryRun())'
```

## How it works

[`core.lua`](core.lua) is plain Lua with no Hammerspoon calls, so the whole algorithm is tested
without a Mac:

1. Windows that overlap a lot share their area in equal parts, in the direction you nudged them.
2. Edges snap to handy fractions of the screen and to each other.
3. Partial overlaps are cut on a clean fraction. The window in front keeps its place.
4. Every window grows until it touches a neighbour or the screen edge.
5. One more snap pass, so the edges created in step 4 land on clean fractions too.

```sh
lua test/spec.lua
```

Each case checks the expected layout, no overlaps, nothing off screen, and that a second press
moves nothing.

## License

MIT
