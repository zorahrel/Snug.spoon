-- Run with: lua test/spec.lua   (from the repo root, no Hammerspoon needed)
-- Every case checks four things:
--   the expected layout, no two windows overlap, nothing leaves the screen, a second run changes nothing.
-- `lua test/spec.lua --json` prints before/after of every case, used to draw docs/demo.gif.
package.path = "./?.lua;" .. package.path
local core = require("core")

local BIG = { x = -829, y = -1410, w = 3440, h = 1410 }  -- 34" ultrawide above the laptop
local LAP = { x = 0, y = 33, w = 1728, h = 1084 }        -- 14" MacBook, below the menu bar

local cases = {
  { "Your layout, already clean: left half, three stacked on the right", BIG, {
      { "Terminal A", 891, -1410, 1721, 455 }, { "Terminal B", 891, -955, 1721, 455 },
      { "Chat", 891, -500, 1720, 500 }, { "Editor", -829, -1410, 1720, 1410 } },
    { "Chat 891,-470 1720x470", "Editor -829,-1410 1720x1410", "Terminal A 891,-1410 1720x470", "Terminal B 891,-940 1720x470" } },
  { "Two columns at 2/3 with gaps and edges off screen", BIG, {
      { "Terminal A", 330, -1400, 1500, 700 }, { "Terminal B", 300, -690, 1560, 680 }, { "Editor", -820, -1405, 1100, 1390 } },
    { "Editor -829,-1410 1147x1410", "Terminal A 318,-1410 2293x705", "Terminal B 318,-705 2293x705" } },
  { "A single window on half the screen fills it", LAP, { { "Music", 864, 33, 864, 1084 } },
    { "Music 0,33 1728x1084" } },
  { "A browser opened in the middle, over music on the right", LAP, {
      { "Browser", 421, 72, 1280, 900 }, { "Music", 864, 33, 864, 1084 } },
    { "Browser 0,33 1152x1084", "Music 1152,33 576x1084" } },
  { "A browser opened over two of three columns", BIG, {
      { "Browser", 100, -1200, 1400, 900 }, { "Editor", -829, -1410, 1146, 1410 },
      { "Docs", 317, -1410, 1146, 1410 }, { "Terminal", 1463, -1410, 1148, 1410 } },
    { "Browser 318,-1410 1146x705", "Docs 318,-705 1146x705", "Editor -829,-1410 1147x1410", "Terminal 1464,-1410 1147x1410" } },
  { "Two windows exactly on top of each other share the column", BIG, {
      { "Docs", 317, -1410, 1146, 1410 }, { "Remote", 317, -1410, 1146, 1410 },
      { "Editor", -829, -1410, 1146, 1410 }, { "Terminal", 1463, -1410, 1148, 1410 } },
    { "Docs 318,-1410 1146x705", "Editor -829,-1410 1147x1410", "Remote 318,-705 1146x705", "Terminal 1464,-1410 1147x1410" } },
  { "A narrow window in front of a wide one", BIG, {
      { "Terminal A", 891, -1410, 776, 1407 }, { "Terminal B", 891, -1410, 1721, 1407 }, { "Editor", -829, -1410, 1720, 1410 } },
    { "Editor -829,-1410 1720x1410", "Terminal A 891,-1410 860x1410", "Terminal B 1751,-1410 860x1410" } },
  { "Three full screen windows on top of each other", LAP, {
      { "Browser", 0, 33, 1728, 1084 }, { "Music", 0, 33, 1728, 1084 }, { "Notes", 10, 40, 1700, 1070 } },
    { "Browser 576,33 576x1084", "Music 1152,33 576x1084", "Notes 0,33 576x1084" } },
  { "Two full width windows, one nudged right: side by side", LAP, {
      { "Browser", 250, 33, 1478, 1084 }, { "Music", 0, 33, 1728, 1084 } },
    { "Browser 864,33 864x1084", "Music 0,33 864x1084" } },
  { "Two full width windows, one nudged down: stacked", BIG, {
      { "Terminal", -829, -1000, 3440, 1000 }, { "Docs", -829, -1410, 3440, 1410 } },
    { "Docs -829,-1410 3440x705", "Terminal -829,-705 3440x705" } },
  { "Three full screen windows nudged right like stairs", BIG, {
      { "C", -429, -1410, 3040, 1410 }, { "B", -629, -1410, 3240, 1410 }, { "A", -829, -1410, 3440, 1410 } },
    { "A -829,-1410 1147x1410", "B 318,-1410 1146x1410", "C 1464,-1410 1147x1410" } },
}

local function toWins(list)
  local wins = {}
  for _, w in ipairs(list) do wins[#wins + 1] = { id = w[1], x = w[2], y = w[3], w = w[4], h = w[5] } end
  return wins
end
local function fmt(plan)
  local out = {}
  for _, p in ipairs(plan) do out[#out + 1] = string.format("%s %d,%d %dx%d", p.id, p.x, p.y, p.w, p.h) end
  table.sort(out)
  return out
end

if arg[1] == "--json" then
  local function rect(r) return string.format('{"x":%d,"y":%d,"w":%d,"h":%d}', r.x, r.y, r.w, r.h) end
  local parts = {}
  for _, c in ipairs(cases) do
    local wins = toWins(c[3])
    local plan = core.planScreen(c[2], wins)
    local after = {}
    for _, p in ipairs(plan) do after[p.id] = p end
    local ws = {}
    -- back-most first, so later ones are drawn on top
    for i = #wins, 1, -1 do
      local w = wins[i]
      ws[#ws + 1] = string.format('{"id":"%s","before":%s,"after":%s}', w.id, rect(w), rect(after[w.id]))
    end
    parts[#parts + 1] = string.format('{"title":"%s","screen":%s,"windows":[%s]}', c[1], rect(c[2]), table.concat(ws, ","))
  end
  print("[" .. table.concat(parts, ",") .. "]")
  return
end

local failed = 0
for n, c in ipairs(cases) do
  local title, S, expected = c[1], c[2], c[4]
  local wins = toWins(c[3])
  local plan = core.planScreen(S, wins)
  local got = fmt(plan)
  local problems = {}
  if table.concat(got, " | ") ~= table.concat(expected, " | ") then
    problems[#problems + 1] = "layout:\n      got      " .. table.concat(got, " | ") .. "\n      expected " .. table.concat(expected, " | ")
  end
  for i = 1, #plan do
    local a = plan[i]
    if a.x < S.x or a.y < S.y or a.x + a.w > S.x + S.w or a.y + a.h > S.y + S.h then
      problems[#problems + 1] = a.id .. " leaves the screen"
    end
    for j = i + 1, #plan do
      local b = plan[j]
      local ow = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
      local oh = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
      if ow > 0 and oh > 0 then problems[#problems + 1] = a.id .. " overlaps " .. b.id end
    end
  end
  -- second press: feed the result back in, front-most first, it must not move anything
  local again = {}
  for i = #plan, 1, -1 do again[#again + 1] = plan[i] end
  if table.concat(fmt(core.planScreen(S, again)), " | ") ~= table.concat(got, " | ") then
    problems[#problems + 1] = "a second run moves windows again"
  end
  if #problems == 0 then
    print(string.format("ok   %2d  %s", n, title))
  else
    failed = failed + 1
    print(string.format("FAIL %2d  %s", n, title))
    for _, p in ipairs(problems) do print("      " .. p) end
  end
end
-- A window whose app refused a smaller size keeps it and stays on screen; the others fit around it.
do
  local S = { x = 0, y = 0, w = 1200, h = 800 }
  local plan = core.planScreen(S, { { id = "Movable", x = 0, y = 0, w = 600, h = 800 },
                                    { id = "Rigid", x = 500, y = 0, w = 700, h = 800 } }, { Rigid = true })
  local got = table.concat(fmt(plan), " | ")
  local want = "Movable 0,0 500x800 | Rigid 500,0 700x800"
  cases[#cases + 1] = true
  if got == want then print(string.format("ok   %2d  A window that refuses to shrink keeps its size, the other fits around it", #cases))
  else failed = failed + 1; print(string.format("FAIL %2d  rigid window\n      got      %s\n      expected %s", #cases, got, want)) end
end
-- Your laptop on 7/12: four apps, three of them with a minimum size (Discord 800x500, Topics
-- 800x600, Spotify 336 wide) that cannot all stand side by side in 1728 points. Before, Topics covered the Terminal and Spotify
-- went off screen. Now the narrow columns stack, nothing overlaps, and a second press changes nothing.
do
  local wins = { { id = "Terminal", x = 864, y = 33, w = 163, h = 1071 }, { id = "Discord", x = 0, y = 33, w = 864, h = 1084, minW = 800, minH = 500 },
                 { id = "Spotify", x = 1688, y = 33, w = 336, h = 1084, minW = 336 },
                 { id = "Topics", x = 928, y = 33, w = 800, h = 1084, minW = 800, minH = 600 } }
  local plan = core.planScreen(LAP, wins)
  local got = table.concat(fmt(plan), " | ")
  local want = "Discord 0,33 864x1084 | Spotify 864,875 864x242 | Terminal 864,33 864x242 | Topics 864,275 864x600"
  local known = {}
  for _, w in ipairs(wins) do known[w.id] = w end
  local again = {}
  for i = #plan, 1, -1 do
    local p = plan[i]
    again[#again + 1] = { id = p.id, x = p.x, y = p.y, w = p.w, h = p.h, minW = known[p.id].minW, minH = known[p.id].minH }
  end
  local second = table.concat(fmt(core.planScreen(LAP, again)), " | ")
  cases[#cases + 1] = true
  if got == want and second == got then
    print(string.format("ok   %2d  Apps with a minimum width that do not fit side by side stack instead of overlapping", #cases))
  else
    failed = failed + 1
    print(string.format("FAIL %2d  minimum widths\n      got      %s\n      expected %s\n      second   %s", #cases, got, want, second))
  end
end
print(string.format("\n%d/%d passed", #cases - failed, #cases))
os.exit(failed == 0 and 0 or 1)
