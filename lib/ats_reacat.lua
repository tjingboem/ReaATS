-- ats_reacat.lua -- the movement of ONE selected partial as two ReaCat curves: its frequency and its amplitude (tjingboem, 18 Dec 2026).
--
-- His rules: the values go as they are (Hz, and the linear ATS amplitude); scaling is the receiving script's work. A ReaCat curve holds
-- 0..1 over its length, so each curve carries `range` = { lowest, highest } of the partial (and `unit`): a receiver that offers
-- "Original range" gets the real values back with lo + v * (hi - lo). Silent frames (amplitude 0: the partial does not sound) are left
-- out, and the curve HOLDS its last value across them: the point before a gap is a step (shape 1), so nothing slides through the gap.
-- The curves run from the first to the last sounding selected frame (t = 0 .. 1); `seconds` is that length.
-- Pure Lua (no REAPER): M.build(data, sel) -> result | nil, message.

local M = {}

M.MAX_POINTS = 2048        -- what a ReaCat curve holds (ReaCat.MAX_POINTS); more is refused, never thinned

-- sel[p] = { [frame] = true } as in the editor. Returns { partial, frames, t0, t1, seconds, freq = { points, lo, hi }, amp = { ... } }.
function M.build(data, sel)
  local chosen, count = nil, 0
  for p, frames in pairs(sel or {}) do
    if next(frames) then chosen = p; count = count + 1 end
  end
  if count == 0 then return nil, "select one partial first (Ctrl+click on it)" end
  if count > 1 then return nil, string.format("select ONE partial: %d are selected", count) end
  local p = chosen
  local list = {}
  for f in pairs(sel[p]) do list[#list + 1] = f end
  table.sort(list)
  local sounding = {}                                     -- the selected frames where the partial sounds, in time order
  for _, f in ipairs(list) do
    local a = data.amp[p][f] or 0
    if a > 0 then sounding[#sounding + 1] = { f = f } end
  end
  if #sounding < 2 then return nil, "the selected partial sounds in fewer than two of the selected frames" end
  if #sounding > M.MAX_POINTS then
    return nil, string.format("%d sounding frames: ReaCat holds at most %d points; select a shorter stretch", #sounding, M.MAX_POINTS)
  end
  local t0, t1 = data.times[sounding[1].f], data.times[sounding[#sounding].f]
  if not (t1 > t0) then return nil, "the selected frames have no length" end
  local function curve(values)
    local lo, hi = math.huge, -math.huge
    for _, v in ipairs(values) do
      if v < lo then lo = v end
      if v > hi then hi = v end
    end
    local pts = {}
    for k, s in ipairs(sounding) do
      local v = (hi > lo) and (values[k] - lo) / (hi - lo) or 0.5
      local gap = k < #sounding and sounding[k + 1].f > s.f + 1   -- the next frame is silent, or not selected
      pts[k] = { t = (data.times[s.f] - t0) / (t1 - t0), v = v, shape = gap and 1 or 0 }
    end
    pts[1].t, pts[#pts].t = 0, 1
    pts[#pts].shape = 0
    return { points = pts, lo = lo, hi = hi }
  end
  local fq, am = {}, {}
  for k, s in ipairs(sounding) do fq[k] = data.frq[p][s.f]; am[k] = data.amp[p][s.f] end
  return {
    partial = p, frames = #sounding, t0 = t0, t1 = t1, seconds = t1 - t0,
    freq = curve(fq), amp = curve(am),
  }
end

return M
