-- Run: lua5.4 tests/test_ats_reacat.lua   (from the ReaATS folder)
package.path = "lib/?.lua;" .. package.path
local R = require("ats_reacat")
local ok, fails = 0, 0
local function check(name, cond, extra)
  if cond then ok = ok + 1 else fails = fails + 1; print("FAIL: " .. name .. " " .. tostring(extra or "")) end
end
local function make(P, NF)
  local d = { partials = P, frames = NF, amp = {}, frq = {}, times = {} }
  for f = 1, NF do d.times[f] = (f - 1) * 0.01 end
  for p = 1, P do d.amp[p], d.frq[p] = {}, {}; for f = 1, NF do d.amp[p][f], d.frq[p][f] = 0, 0 end end
  return d
end
local function selrun(p, f0, f1) local s = { [p] = {} }; for f = f0, f1 do s[p][f] = true end; return s end

do -- no selection, two partials
  local d = make(2, 10)
  local r, msg = R.build(d, {})
  check("nothing selected", not r and msg:find("select one partial"), msg)
  local s = selrun(1, 1, 5); s[2] = { [3] = true }
  r, msg = R.build(d, s)
  check("two partials refused", not r and msg:find("ONE partial: 2"), msg)
end

do -- a glide 200 -> 300 Hz with a level change, every frame sounding
  local d = make(1, 11)
  for f = 1, 11 do d.frq[1][f] = 200 + (f - 1) * 10; d.amp[1][f] = 0.1 + (f - 1) * 0.01 end
  local r = R.build(d, selrun(1, 1, 11))
  check("built", r ~= nil)
  check("11 points", #r.freq.points == 11 and #r.amp.points == 11)
  check("range Hz", math.abs(r.freq.lo - 200) < 1e-9 and math.abs(r.freq.hi - 300) < 1e-9, r.freq.lo .. " " .. r.freq.hi)
  check("t from 0 to 1", r.freq.points[1].t == 0 and r.freq.points[11].t == 1)
  check("middle value 0.5", math.abs(r.freq.points[6].v - 0.5) < 1e-9 and math.abs(r.freq.points[6].t - 0.5) < 1e-9)
  check("values back with the range", math.abs(r.freq.lo + r.freq.points[4].v * (r.freq.hi - r.freq.lo) - 230) < 1e-9)
  check("amp range", math.abs(r.amp.lo - 0.1) < 1e-9 and math.abs(r.amp.hi - 0.2) < 1e-9)
  check("no steps", r.freq.points[5].shape == 0)
  check("seconds", math.abs(r.seconds - 0.1) < 1e-9)
end

do -- silent frames: left out, the point before the gap holds (step)
  local d = make(1, 10)
  for f = 1, 10 do d.frq[1][f] = 100 * f; d.amp[1][f] = 0.5 end
  d.amp[1][1] = 0; d.amp[1][5] = 0; d.amp[1][6] = 0; d.amp[1][10] = 0
  local r = R.build(d, selrun(1, 1, 10))
  check("6 sounding points", #r.freq.points == 6, #r.freq.points)
  check("starts at the first sounding frame", math.abs(r.t0 - 0.01) < 1e-9 and math.abs(r.t1 - 0.08) < 1e-9, r.t0 .. " " .. r.t1)
  check("point before the gap is a step", r.freq.points[3].shape == 1 and r.freq.points[2].shape == 0)
  check("after the gap the value of frame 7", math.abs(r.freq.lo + r.freq.points[4].v * (r.freq.hi - r.freq.lo) - 700) < 1e-9)
  check("last point plain", r.freq.points[6].shape == 0)
  check("constant amplitude: v 0.5, range equal", r.amp.points[2].v == 0.5 and r.amp.lo == r.amp.hi)
end

do -- part of a partial selected (box), and a hole in the selection counts as a gap
  local d = make(1, 20)
  for f = 1, 20 do d.frq[1][f] = 440; d.amp[1][f] = 0.3 end
  local s = selrun(1, 5, 9); s[1][12] = true; s[1][13] = true
  local r = R.build(d, s)
  check("7 points", #r.freq.points == 7, #r.freq.points)
  check("step before the selection hole", r.freq.points[5].shape == 1)
  check("too few", not R.build(d, { [1] = { [3] = true } }))
end

do -- too many points
  local n = R.MAX_POINTS + 1
  local d = make(1, n)
  for f = 1, n do d.frq[1][f] = 300; d.amp[1][f] = 0.2 end
  local r, msg = R.build(d, selrun(1, 1, n))
  check("refused above the limit", not r and msg:find("at most"), msg)
end

print(string.format("ats_reacat: %d passed, %d failed", ok, fails))
os.exit(fails == 0 and 0 or 1)
