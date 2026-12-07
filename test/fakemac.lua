-- A fake macOS for Snug: just enough of the Hammerspoon API to run the real init.lua with plain Lua,
-- plus the macOS behaviours that broke Snug on a real two display Mac. Each rule below was measured
-- with Hammerspoon on a MacBook with a 34" monitor above it (7/12/2026):
--
--   1. A window dragged with the mouse belongs to the display it was dropped on (its Space), even
--      when most of its frame still lies on the other one. hs.window:screen() goes by the largest
--      overlap instead, so the two can disagree.
--   2. A move or resize through Accessibility that leaves most of the frame on another display
--      hands the window to that display, and the window is pushed inside it, below the menu bar
--      (258,-100 asked on the monitor ended at 258,33 on the laptop).
--   3. Apps have minimum sizes and refuse anything smaller (Topics 800x600, Discord 800x500,
--      Spotify 336 wide); Terminal sizes snap to its character grid.
--
-- Every Accessibility call is recorded, so a test can check that no intermediate step hangs a
-- window over another display: that is what lost windows to the laptop, whatever the exact rule
-- macOS applies afterwards.
local M = {}

local function copy(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end
local function inter(a, b)
  local w = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
  local h = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
  return (w > 0 and h > 0) and w * h or 0
end

-- geometry: plain tables with the fields Snug reads (x, y, w, h, size, topleft)
local rect
local RectMT = { __index = {} }
function RectMT.__index.intersect(a, b)
  local x, y = math.max(a.x, b.x), math.max(a.y, b.y)
  local w, h = math.max(0, math.min(a.x + a.w, b.x + b.w) - x), math.max(0, math.min(a.y + a.h, b.y + b.h) - y)
  return rect(x, y, w, h)
end
function rect(x, y, w, h)
  if type(x) == "table" then x, y, w, h = x.x, x.y, x.w, x.h end
  return setmetatable({ x = x, y = y, w = w, h = h, area = w * h, size = { w = w, h = h }, topleft = { x = x, y = y } }, RectMT)
end

function M.new(displays)
  local world = { displays = {}, windows = {}, z = {}, log = {}, nextId = 100, settings = {} }
  -- displays: { name=, frame={x,y,w,h} (below the menu bar), primary=bool }
  for i, d in ipairs(displays) do
    world.displays[i] = { id = i, uuid = "uuid-" .. d.name, name = d.name, f = d.frame, primary = d.primary }
  end

  local function displayAt(px, py)
    for _, d in ipairs(world.displays) do
      local f = d.f
      if px >= f.x and px < f.x + f.w and py >= f.y - 40 and py < f.y + f.h then return d end
    end
  end
  local function majority(fr)
    local best, area = nil, -1
    for _, d in ipairs(world.displays) do
      local a = inter(fr, d.f)
      if a > area then best, area = d, a end
    end
    return best, area
  end
  -- area of the frame lying on displays other than d
  local function spill(fr, d)
    local s = 0
    for _, o in ipairs(world.displays) do if o ~= d then s = s + inter(fr, o.f) end end
    return s
  end

  -- screen objects
  local screens = {}
  local function screenObj(d)
    if not d then return nil end
    if screens[d.id] then return screens[d.id] end
    local s = {}
    function s:frame() return rect(d.f) end
    function s:fullFrame() return rect(d.f) end
    function s:id() return d.id end
    function s:name() return d.name end
    function s:getUUID() return d.uuid end
    screens[d.id] = s
    return s
  end

  -- the macOS reaction to an Accessibility change (rule 2), then the app's own limits (rule 3)
  local function settle(win, before, why)
    local fr = win.f
    local owner = win.display
    local best = majority(fr)
    if best ~= owner and inter(fr, best.f) > inter(fr, owner.f) then
      win.display = best
      local f = best.f
      fr.x = math.max(f.x, math.min(fr.x, f.x + f.w - fr.w))
      fr.y = math.max(f.y, math.min(fr.y, f.y + f.h - 40))
      if fr.y + fr.h > f.y + f.h then fr.h = math.max(f.y + f.h - fr.y, win.minH or 0) end
    end
    world.log[#world.log + 1] = { id = win.id, app = win.app, why = why, frame = copy(fr), display = win.display.name,
      crossed = spill(fr, win.display) > spill(before, win.display) + 1 }
  end
  local function clampSize(win, w, h)
    w, h = math.max(w, win.minW or 0), math.max(h, win.minH or 0)
    if win.grid then
      w = win.grid.w * math.floor((w - win.grid.ox) / win.grid.w + 0.5) + win.grid.ox
      h = win.grid.h * math.floor((h - win.grid.oy) / win.grid.h) + win.grid.oy
    end
    return w, h
  end

  -- window objects
  local function winObj(win)
    if win.obj then return win.obj end
    local o = {}
    function o:id() return win.id end
    function o:frame() return rect(win.f) end
    function o:title() return win.title or win.app end
    function o:isStandard() return true end
    function o:isVisible() return true end
    function o:isFullScreen() return false end
    function o:isMinimized() return false end
    function o:screen() return screenObj((majority(win.f))) end
    function o:application()
      return { bundleID = function() return win.bundle end, name = function() return win.app end }
    end
    function o:setSize(a, b)
      local w, h = a, b
      if type(a) == "table" then w, h = a.w, a.h end
      local before = copy(win.f)
      win.f.w, win.f.h = clampSize(win, w, h)
      settle(win, before, "size")
      return o
    end
    function o:setTopLeft(a, b)
      local x, y = a, b
      if type(a) == "table" then x, y = a.x, a.y end
      local before = copy(win.f)
      win.f.x, win.f.y = x, y
      settle(win, before, "move")
      return o
    end
    -- Hammerspoon's setFrame without animation: size, then position, then size again
    function o:setFrame(r)
      o:setSize(r.w, r.h); o:setTopLeft(r.x, r.y); o:setSize(r.w, r.h)
      return o
    end
    function o:focus()
      for i, w in ipairs(world.z) do if w == win then table.remove(world.z, i) break end end
      table.insert(world.z, 1, win)
      world.focused = win
      return o
    end
    win.obj = o
    return o
  end

  -- public helpers for the tests
  function world.open(spec)
    -- spec: { app=, bundle=, x,y,w,h, display=name (default: by majority), minW, minH, grid }
    world.nextId = world.nextId + 1
    local win = { id = world.nextId, app = spec.app, bundle = spec.bundle or spec.app, title = spec.title,
      f = { x = spec.x, y = spec.y, w = spec.w, h = spec.h }, minW = spec.minW, minH = spec.minH, grid = spec.grid }
    win.display = spec.display and world.display(spec.display) or (majority(win.f))
    table.insert(world.z, 1, win)
    world.focused = win
    world.windows[#world.windows + 1] = win
    return win
  end
  function world.display(name) for _, d in ipairs(world.displays) do if d.name == name then return d end end end
  -- a mouse drag by the title bar: the window ends where it is dropped and belongs to the display
  -- under the pointer (rule 1), and comes to the front
  function world.drag(win, x, y)
    win.f.x, win.f.y = x, y
    win.display = displayAt(x + win.f.w / 2, y + 10) or win.display
    winObj(win):focus()
  end
  function world.window(win) return winObj(win) end

  -- the hs global
  local hs = {}
  hs.geometry = { rect = rect }
  setmetatable(hs.geometry, { __call = function(_, ...) return rect(...) end })
  hs.logger = { new = function() return setmetatable({}, { __index = function() return function() end end }) end }
  hs.settings = {
    get = function(k) return world.settings[k] end,
    set = function(k, v) world.settings[k] = v end,
  }
  hs.screen = {
    find = function(uuid) for _, d in ipairs(world.displays) do if d.uuid == uuid then return screenObj(d) end end end,
    allScreens = function() local t = {} for _, d in ipairs(world.displays) do t[#t + 1] = screenObj(d) end return t end,
    primaryScreen = function() for _, d in ipairs(world.displays) do if d.primary then return screenObj(d) end end end,
  }
  hs.spaces = {
    screensHaveSeparateSpaces = function() return true end,
    windowSpaces = function(w) for _, win in ipairs(world.windows) do if win.id == w:id() then return { win.display.id } end end end,
    spaceDisplay = function(space) return world.displays[space].uuid end,
  }
  hs.window = {
    orderedWindows = function() local t = {} for _, win in ipairs(world.z) do t[#t + 1] = winObj(win) end return t end,
    focusedWindow = function() return world.focused and winObj(world.focused) end,
    get = function(id) for _, win in ipairs(world.windows) do if win.id == id then return winObj(win) end end end,
  }
  hs.spoons = {
    resourcePath = function(f) return M.root .. f end,
    bindHotkeysToSpec = function(fns) world.hotkey = fns.tidy end,
  }
  world.hs = hs
  return world
end

-- Load the real init.lua against a fake world. root: the Spoon folder, with a trailing slash.
function M.loadSnug(world, root)
  M.root = root
  _G.hs = world.hs
  local snug = dofile(root .. "init.lua")
  snug:bindHotkeys({ tidy = { { "ctrl", "alt", "cmd" }, "space" } })
  return snug
end

return M
