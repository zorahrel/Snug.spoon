-- Awkward situations, run through the real init.lua on a fake two display Mac (test/fakemac.lua).
--   lua test/awkward.lua          checks every case, exit 1 if one fails
--   lua test/awkward.lua --json   start / dropped / after of every case, for docs/render-cases.py
-- Every case checks: each window ends on the display it was put on, nothing is hidden under another
-- window or hangs off a display, no step of the tidy hangs a window over the other display, a
-- window that was on top before the press is still uncovered, and a second press moves nothing.
package.path = "./?.lua;./test/?.lua;" .. package.path
local fake = require("fakemac")
local ROOT = (arg[0]:match("^(.*)test/[^/]*$") or "./")

local BIG = { name = "monitor", frame = { x = -829, y = -1410, w = 3440, h = 1410 } }
local LAP = { name = "laptop", frame = { x = 0, y = 33, w = 1728, h = 1084 }, primary = true }

-- apps with the limits measured on 7/12/2026
local TERM = { app = "Terminal", grid = { w = 7, ox = 12, h = 17, oy = 13 } }
local TOPICS = { app = "Topics", minW = 800, minH = 600 }
local DISCORD = { app = "Discord", minW = 800, minH = 500 }
local SPOTIFY = { app = "Spotify", minW = 336 }
local function W(base, title, x, y, w, h, extra)
  local s = {}
  for k, v in pairs(base) do s[k] = v end
  s.title, s.x, s.y, s.w, s.h = title, x, y, w, h
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end
local function app(name, title, x, y, w, h, extra) return W({ app = name }, title, x, y, w, h, extra) end

-- { title, displays, windows (front-most first), drags { title, x, y }, expect { title = display } }
local cases = {
  { "Dragged up to the monitor and dropped low, most of it still over the laptop", { BIG, LAP }, {
      W(TERM, "Terminal 1", 200, 200, 800, 900),
      app("Safari", "Safari", -829, -1410, 1720, 1410), app("Notes", "Notes", 1000, 33, 728, 1084) },
    { { "Terminal 1", 300, -360 } }, { ["Terminal 1"] = "monitor" } },
  { "Dragged up to the monitor and dropped high, next to a window already there", { BIG, LAP }, {
      W(TERM, "Terminal 1", 900, 150, 700, 800),
      app("Safari", "Safari", -829, -1410, 1720, 1410), app("Notes", "Notes", 0, 33, 1728, 1084) },
    { { "Terminal 1", 1100, -1300 } }, { ["Terminal 1"] = "monitor" } },
  { "Dragged down from the monitor to the laptop", { BIG, LAP }, {
      W(TERM, "Terminal 1", 891, -1410, 860, 1410), app("Safari", "Safari", -829, -1410, 1720, 1410),
      app("Notes", "Notes", 0, 33, 1728, 1084) },
    { { "Terminal 1", 400, 93 } }, { ["Terminal 1"] = "laptop", Safari = "monitor" } },
  { "A window wider than the laptop, dragged down from the monitor", { BIG, LAP }, {
      app("Browser", "Browser", -829, -1410, 3440, 1410), app("Notes", "Notes", 0, 33, 864, 1084) },
    { { "Browser", -600, 200 } }, { Browser = "laptop", Notes = "laptop" } },
  { "Four apps on the laptop, three refuse to shrink: columns stack instead of overlapping", { BIG, LAP }, {
      W(TERM, "Terminal 1", 864, 33, 163, 1071), W(DISCORD, "Discord", 0, 33, 864, 1084),
      W(SPOTIFY, "Spotify", 1392, 33, 336, 1084), W(TOPICS, "Topics", 928, 33, 800, 1084) },
    {}, { Topics = "laptop", Discord = "laptop", Spotify = "laptop", ["Terminal 1"] = "laptop" } },
  { "A chat that will not go below 500 tall, stacked with two terminals", { BIG, LAP }, {
      W(TERM, "Terminal 1", 891, -1410, 1720, 470), W(TERM, "Terminal 2", 891, -940, 1720, 470),
      W(DISCORD, "Discord", 891, -470, 1720, 470), app("Editor", "Editor", -829, -1410, 1720, 1410) },
    {}, { Discord = "monitor", ["Terminal 1"] = "monitor", ["Terminal 2"] = "monitor", Editor = "monitor" } },
  { "Terminals that snap to their character grid, side by side", { BIG, LAP }, {
      W(TERM, "Terminal 1", -829, -1410, 1100, 1400), W(TERM, "Terminal 2", 200, -1400, 1300, 1390),
      W(TERM, "Terminal 3", 1400, -1410, 1211, 1410) },
    {}, { ["Terminal 1"] = "monitor", ["Terminal 2"] = "monitor", ["Terminal 3"] = "monitor" } },
  { "Two small terminals on the big monitor, as pressed on 7/12 at 19:34: tidied, not left floating", { BIG, LAP }, {
      W(TERM, "Terminal 1", 873, -740, 587, 595), W(TERM, "Terminal 2", 546, -1274, 580, 385),
      app("Discord", "Discord", 752, -1258, 1728, 1084, { minW = 800, minH = 500 }),
      app("Topics", "Topics", -829, -1410, 2125, 1410, { minW = 800, minH = 600 }) },
    {}, { ["Terminal 1"] = "monitor", ["Terminal 2"] = "monitor" }, { tidied = { "Terminal 1", "Terminal 2" } } },
  { "A picture in picture window in front stays on top instead of being buried", { BIG, LAP }, {
      app("Notes", "Notes", 0, 33, 1728, 1084), app("Video", "Picture in picture", 258, -1388, 320, 180), app("Safari", "Safari", -829, -1410, 1720, 1410),
      W(TERM, "Terminal 1", 891, -1410, 1720, 1410) },
    {}, { ["Picture in picture"] = "monitor" } },
  { "Two windows dropped exactly on top of each other on the monitor", { BIG, LAP }, {
      app("Docs", "Docs", 200, 200, 900, 700), app("Remote", "Remote", 300, 250, 900, 700),
      app("Editor", "Editor", -829, -1410, 1146, 1410), app("Terminal", "Terminal", 1463, -1410, 1148, 1410) },
    { { "Remote", 317, -1410 }, { "Docs", 317, -1410 } }, { Docs = "monitor", Remote = "monitor" } },
  { "Laptop only: three windows piled up", { LAP }, {
      app("Browser", "Browser", 0, 33, 1728, 1084), app("Music", "Music", 0, 33, 1728, 1084),
      app("Notes", "Notes", 10, 40, 1700, 1070) },
    {}, { Browser = "laptop", Music = "laptop", Notes = "laptop" } },
  { "More apps than the laptop can hold at their minimum size: they overlap as little as possible", { BIG, LAP }, {
      W(TOPICS, "Topics", 0, 33, 1728, 1084), W(DISCORD, "Discord", 100, 60, 1500, 1000),
      W(TOPICS, "Topics 2", 200, 90, 1400, 1000, { bundle = "Topics2" }), W(DISCORD, "Discord 2", 300, 120, 1400, 990, { bundle = "Discord2" }) },
    {}, { Topics = "laptop", Discord = "laptop" }, { overlapOk = true } },
  { "Eleven windows on the laptop, as pressed on 7/12 at 13:02: all of them visible", { BIG, LAP }, {
      W(TERM, "Terminal 1", 1089, 144, 580, 385), W(TERM, "Terminal 2", 122, 473, 580, 385),
      W(TERM, "Terminal 3", 93, 444, 580, 385), W(TERM, "Terminal 4", 35, 386, 580, 385), W(TERM, "Terminal 5", 35, 386, 580, 385),
      W(SPOTIFY, "Spotify web", 0, 33, 1728, 1064), app("Mail", "Mail", 0, 34, 1728, 1084, { minW = 910 }),
      app("Spotify", "Spotify", 0, 33, 1728, 1084, { bundle = "com.spotify.client", minW = 800, minH = 600 }),
      app("Topics", "Topics", 31, -1410, 2340, 1410), app("Chrome", "Chrome", 22, 55, 1200, 1040),
      app("Safari", "Safari", 0, 33, 1720, 1084, { minW = 574 }) },
    {}, { Topics = "monitor", Mail = "laptop", Safari = "laptop" }, { learned = {
      Safari = { w = 574 }, Spotify = { w = 336 }, Mail = { w = 910 }, ["com.spotify.client"] = { w = 800, h = 600 } } } },
  { "A window left hanging off the bottom of the monitor", { BIG, LAP }, {
      app("Safari", "Safari", -500, -900, 1600, 1000, { display = "monitor" }),
      app("Editor", "Editor", 1700, -1410, 911, 1410) },
    {}, { Safari = "monitor", Editor = "monitor" } },
}

local function snapshot(world)
  local out = {}
  for _, win in ipairs(world.windows) do
    out[#out + 1] = { id = win.title, app = win.app, x = win.f.x, y = win.f.y, w = win.f.w, h = win.f.h, display = win.display.name }
  end
  return out
end
local function zorder(world) local t = {} for i, win in ipairs(world.z) do t[win.title] = i end return t end
-- windows under 2% of their display (palettes, picture in picture) are left alone by Snug and may
-- float over others; they only must not end up buried
local function small(win) local s = win.display.f return win.f.w * win.f.h < 0.02 * s.w * s.h end
local function covered(world, win, evenSmall)
  for _, o in ipairs(world.z) do
    if o == win then return false end
    if not evenSmall and small(o) then goto continue end
    local a, b = o.f, win.f
    local ow = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
    local oh = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
    if ow > 4 and oh > 4 then return o.title end
    ::continue::
  end
  return false
end

local function run(c)
  local title, displays, wins, drags, expect, opts = c[1], c[2], c[3], c[4], c[5], c[6] or {}
  local world = fake.new(displays)
  -- open back-most first, so the first listed ends in front
  local byTitle = {}
  for i = #wins, 1, -1 do byTitle[wins[i].title] = world.open(wins[i]) end
  if opts.learned then world.settings["Snug.minimumSizes"] = opts.learned end
  local snug = fake.loadSnug(world, ROOT)
  local start = snapshot(world)
  for _, d in ipairs(drags) do world.drag(byTitle[d[1]], d[2], d[3]) end
  local dropped = snapshot(world)
  local onTop = {}
  for _, win in ipairs(world.windows) do if not covered(world, win, true) then onTop[#onTop + 1] = win end end
  world.log = {}
  world.hotkey()
  local after = snapshot(world)
  local problems = {}
  for _, l in ipairs(world.log) do
    if l.crossed then problems[#problems + 1] = string.format("%s hung over another display while being moved (%s)", l.id and l.app, l.why); break end
  end
  for t, d in pairs(expect) do
    if byTitle[t].display.name ~= d then problems[#problems + 1] = t .. " ended on the " .. byTitle[t].display.name .. ", not the " .. d end
  end
  for _, win in ipairs(world.windows) do
    local f, s = win.f, win.display.f
    if f.x < s.x - 4 or f.y < s.y - 4 or f.x + f.w > s.x + s.w + 4 or f.y + f.h > s.y + s.h + 4 then
      problems[#problems + 1] = win.title .. " hangs off the " .. win.display.name
    end
    local by = covered(world, win)
    if by and not opts.overlapOk then problems[#problems + 1] = win.title .. " is under " .. by end
  end
  for _, t in ipairs(opts.tidied or {}) do
    local d, w = nil, byTitle[t]
    for _, x in ipairs(dropped) do if x.id == t then d = x end end
    if math.abs(d.x - w.f.x) + math.abs(d.y - w.f.y) + math.abs(d.w - w.f.w) + math.abs(d.h - w.f.h) < 4 then
      problems[#problems + 1] = t .. " was left floating where it was"
    end
  end
  for _, win in ipairs(opts.overlapOk and {} or onTop) do
    local by = covered(world, win, true)
    if by then problems[#problems + 1] = win.title .. " was on top and got buried under " .. by end
  end
  local before2 = snapshot(world)
  world.hotkey()
  local after2 = snapshot(world)
  for i, a in ipairs(after2) do
    local b = before2[i]
    if math.abs(a.x - b.x) + math.abs(a.y - b.y) + math.abs(a.w - b.w) + math.abs(a.h - b.h) > 4 or a.display ~= b.display then
      problems[#problems + 1] = "a second press moved " .. a.id; break
    end
  end
  return { title = title, displays = displays, start = start, dropped = dropped, after = after, z = zorder(world), problems = problems }
end

local results = {}
for _, c in ipairs(cases) do results[#results + 1] = run(c) end

if arg[1] == "--json" then
  local function enc(v)
    local t = type(v)
    if t == "number" then return string.format("%d", math.floor(v + 0.5))
    elseif t == "string" then return '"' .. v:gsub('"', '\\"') .. '"'
    elseif t == "boolean" then return tostring(v)
    elseif t == "table" then
      if #v > 0 or next(v) == nil then local p = {} for _, x in ipairs(v) do p[#p + 1] = enc(x) end return "[" .. table.concat(p, ",") .. "]" end
      local p = {}
      for k, x in pairs(v) do p[#p + 1] = enc(tostring(k)) .. ":" .. enc(x) end
      return "{" .. table.concat(p, ",") .. "}"
    end
    return "null"
  end
  print(enc(results))
  return
end

local failed = 0
for n, r in ipairs(results) do
  if #r.problems == 0 then print(string.format("ok   %2d  %s", n, r.title))
  else
    failed = failed + 1
    print(string.format("FAIL %2d  %s", n, r.title))
    for _, p in ipairs(r.problems) do print("      " .. p) end
  end
end
print(string.format("\n%d/%d passed", #results - failed, #results))
os.exit(failed == 0 and 0 or 1)
