#!/bin/bash
# Live test on a real Mac with two displays: drags real windows with the mouse, presses the real
# hotkey, and checks what the pure tests in spec.lua cannot see (macOS handing windows between
# displays, apps refusing sizes). It takes over mouse and keyboard, so run it only on an idle Mac.
#
#   test/live.sh [outdir]     needs Hammerspoon with Snug bound to ctrl+alt+cmd+space,
#                             cliclick, and `require("hs.ipc")` for the `hs` command
#
# Every check prints ok/FAIL; exit 1 if any failed, 75 if the mouse guard stopped it (someone came
# back). Two Terminal windows titled SNUGTEST are opened and closed; every other window goes back
# to where it was. Screen recordings of both displays land in outdir.
set -u
OUT=${1:-${TMPDIR:-/tmp}/snug-live}
mkdir -p "$OUT"
CLICK=${CLICK:-cliclick}
fails=0
hsx() { hs -t 20 -c "$1" 2>/dev/null | grep -v '^-- Loading'; }

# --- helpers living inside Hammerspoon ------------------------------------------------------------
hsx '
snugT = {}
function snugT.screens()
  local lap = hs.screen.primaryScreen()
  local big
  for _, s in ipairs(hs.screen.allScreens()) do if s ~= lap then big = s end end
  return big, lap
end
function snugT.spaceScreen(w)
  local sp = hs.spaces.windowSpaces(w)
  local uuid = sp and sp[1] and hs.spaces.spaceDisplay(sp[1])
  return uuid and hs.screen.find(uuid)
end
function snugT.test(n)
  for _, w in ipairs(hs.application.get("com.apple.Terminal"):allWindows()) do
    if w:title():find("SNUGTEST" .. n, 1, true) then return w end
  end
end
-- every managed window on a screen: inside it, not hidden under another (4 points of slack)
function snugT.problems()
  local out, byScreen = {}, {}
  for _, w in ipairs(hs.window.orderedWindows()) do
    if w:isStandard() and w:isVisible() and not w:isFullScreen() then
      local s = snugT.spaceScreen(w) or w:screen()
      local f, sf = w:frame(), s:frame()
      if f.w * f.h >= 0.08 * sf.w * sf.h then
        byScreen[s:id()] = byScreen[s:id()] or {}
        table.insert(byScreen[s:id()], w)
        if f.x < sf.x - 4 or f.y < sf.y - 4 or f.x + f.w > sf.x + sf.w + 4 or f.y + f.h > sf.y + sf.h + 4 then
          out[#out + 1] = w:application():name() .. " leaves " .. s:name()
        end
      end
    end
  end
  for _, list in pairs(byScreen) do
    for i = 1, #list do for j = i + 1, #list do
      local a, b = list[i]:frame(), list[j]:frame()
      local ow = math.min(a.x + a.w, b.x + b.w) - math.max(a.x, b.x)
      local oh = math.min(a.y + a.h, b.y + b.h) - math.max(a.y, b.y)
      if ow > 4 and oh > 4 then out[#out + 1] = list[i]:application():name() .. " overlaps " .. list[j]:application():name() end
    end end
  end
  return table.concat(out, "; ")
end
function snugT.frames()
  local t = {}
  for _, w in ipairs(hs.window.orderedWindows()) do t[#t + 1] = w:id() .. "=" .. tostring(w:frame()) end
  table.sort(t)
  return table.concat(t, "\n")
end
' >/dev/null

# --- preflight: a locked screen hides every window from Accessibility, and nothing can be tested --
if ioreg -n Root -d1 -a | grep -A1 CGSSessionScreenIsLocked | grep -q true; then echo "STOP: screen locked"; exit 75; fi
guard() { "$@"; local rc=$?; if [ $rc = 75 ]; then echo "STOP: someone is using the Mac"; exit 75; fi; return $rc; }
[ "$(hsx 'print(#hs.window.orderedWindows())')" -gt 0 ] || { echo "STOP: no windows visible to Hammerspoon"; exit 75; }

# --- setup ----------------------------------------------------------------------------------------
hsx 'snugSaved = {} for _, w in ipairs(hs.window.orderedWindows()) do snugSaved[w:id()] = w:frame() end' >/dev/null
for n in 1 2; do
  osascript -e "tell application \"Terminal\" to do script \"printf '\\\\033]0;SNUGTEST$n\\\\007'; clear; echo Snug live test $n\"" >/dev/null
done
sleep 2
read -r BX BY BW BH LX LY LW LH < <(hsx 'local b, l = snugT.screens() local f, g = b:frame(), l:frame() local r = math.floor print(r(f.x), r(f.y), r(f.w), r(f.h), r(g.x), r(g.y), r(g.w), r(g.h))')
echo "big $BX,$BY ${BW}x$BH  laptop $LX,$LY ${LW}x$LH"

# record both displays while the scenarios run
screencapture -v -V 240 -D 1 -x "$OUT/laptop.mov" >/dev/null 2>&1 &
rec1=$!
screencapture -v -V 240 -D 2 -x "$OUT/big.mov" >/dev/null 2>&1 &
rec2=$!

cleanup() {
  kill -INT $rec1 $rec2 2>/dev/null
  osascript -e 'tell application "Terminal" to close (every window whose name contains "SNUGTEST")' >/dev/null 2>&1
  hsx 'for id, f in pairs(snugSaved or {}) do local w = hs.window.get(id) if w then w:setFrame(f, 0) end end' >/dev/null
}
trap cleanup EXIT

# drag window n by its title bar so that its top-left lands at (x, y)
drag() {
  local n=$1 x=$2 y=$3
  read -r wx wy ww < <(hsx "local f = snugT.test($n):frame() print(math.floor(f.x), math.floor(f.y), math.floor(f.w))")
  local gx=$((wx + ww / 2)) gy=$((wy + 12))
  local tx=$((x + ww / 2)) ty=$((y + 12))
  local mx=$(((gx + tx) / 2)) my=$(((gy + ty) / 2))
  guard $CLICK "dd:=$gx,=$gy" w:150 "dm:=$mx,=$my" w:150 "dm:=$tx,=$ty" w:150 "du:=$tx,=$ty" w:400
}
press() { guard $CLICK kd:ctrl,alt,cmd kp:space ku:ctrl,alt,cmd w:1500; }

check() { # name expectedScreen(big|laptop) window
  local name=$1 want=$2 n=$3
  local got probs
  got=$(hsx "local b, l = snugT.screens() local w = snugT.test($n) local s = snugT.spaceScreen(w) print((s == b and 'big' or 'laptop') .. '/' .. (w:screen() == b and 'big' or 'laptop'))")
  probs=$(hsx 'print(snugT.problems())')
  local before after
  before=$(hsx 'print(snugT.frames())'); press; after=$(hsx 'print(snugT.frames())')
  local ok=1
  [ "$got" = "$want/$want" ] || ok=0
  [ -z "$probs" ] || ok=0
  [ "$before" = "$after" ] || ok=0
  if [ $ok = 1 ]; then echo "ok    $name"
  else
    fails=$((fails + 1)); echo "FAIL  $name"
    [ "$got" = "$want/$want" ] || echo "      window is on $got (space/frame), wanted $want"
    [ -n "$probs" ] && echo "      $probs"
    [ "$before" = "$after" ] || { echo "      a second press moved windows:"; diff <(echo "$before") <(echo "$after") | sed 's/^/        /' | head -8; }
  fi
}

# --- scenarios ------------------------------------------------------------------------------------
# A screensaver or a sleeping display eats the first mouse event: wake it with a small move. It
# goes here, right before the first drag: the mouse guard lets a run continue only while its calls
# come less than 10 s apart (14:23 on 7/12 the setup took longer and the guard stopped the run).
guard $CLICK m:+1,+0 w:300 m:-1,+0 w:1500
if pgrep -q -x ScreenSaverEngine || pgrep -q -f legacyScreenSaver; then echo "STOP: screensaver still running"; exit 75; fi
setlap() { guard $CLICK w:1; hsx "snugT.test($1):setFrame(hs.geometry.rect($2, $3, $4, $5), 0)" >/dev/null; sleep 0.4; }

# 1. laptop -> big, dropped low: most of the frame still over the laptop
setlap 1 200 200 800 900
drag 1 300 $((BY + BH - 250)); press
check "laptop to big, dropped low (most of it still over the laptop)" big 1

# 2. laptop -> big, dropped high
setlap 2 900 150 700 800
drag 2 $((BX + BW / 2)) $((BY + 100)); press
check "laptop to big, dropped high" big 2

# 3. big -> laptop, dropped just below the edge
drag 1 400 $((LY + 60)); press
check "big to laptop" laptop 1

# 4. on the big monitor, dropped over another window
drag 2 $((BX + 200)) $((BY + 300)); press
check "big, dropped over another window" big 2

# 5. both test windows on the laptop with whatever is already there
drag 2 600 $((LY + 200)); press
check "laptop, crowded" laptop 2

echo "recordings: $OUT/laptop.mov $OUT/big.mov"
[ $fails = 0 ] && echo "all live checks passed" || echo "$fails live checks failed"
exit $((fails > 0))
