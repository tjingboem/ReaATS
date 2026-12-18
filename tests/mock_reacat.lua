REAATS_TEST_ANALYSIS_LAYOUT = (os.getenv("PWD") or ".") .. "/tests/analysis_layout_test.lua"
REAATS_TEST_LAYOUT = (os.getenv("PWD") or ".") .. "/tests/editor_layout_test.lua"            -- the editor layout the clicks below are made for
-- Run: lua5.4 tests/mock_reacat.lua   (from the ReaATS folder; REAATS_SCRATCH=<folder> for the files)
-- TO ReaCat: one selected partial goes to the catalogue as two curves (frequency, amplitude) with their range; refusals without a selection and with two partials.
local root = os.getenv("PWD")
local scratch = (os.getenv("REAATS_SCRATCH") or "/tmp") .. "/"
local work = scratch .. "rc_test.ats"
local catdir = scratch .. "rc_res"
os.execute("rm -rf '" .. catdir .. "'")

local ats = dofile("lib/ats_file.lua")
local NF, HOP = 50, 0.01
-- p1 glides 200 -> 210 Hz, its level rises, silent in frames 20-24; p2 700 Hz steady
local d = { sr = 44100, frame_size = 441, window_size = 1764, partials = 2, frames = NF, dur = NF * HOP,
            has_phase = false, has_noise = false, amp = {}, frq = {}, times = {} }
for f = 1, NF do d.times[f] = (f - 1) * HOP end
for p = 1, 2 do d.amp[p], d.frq[p] = {}, {} end
for f = 1, NF do
  d.frq[1][f] = 200 + 10 * (f - 1) / (NF - 1)
  d.amp[1][f] = (f >= 20 and f <= 24) and 0 or (0.2 + 0.2 * (f - 1) / (NF - 1))
  d.amp[2][f], d.frq[2][f] = 0.3, 700
end
assert(ats.save(work, d))

local strings = {}
gfx = { w = 1100, h = 640, mouse_x = 0, mouse_y = 0, mouse_cap = 0, mouse_wheel = 0, x = 0, y = 0, a = 1, dest = -1 }
for _, n in ipairs({ "set", "rect", "line", "circle", "setimgdim", "setfont", "update", "init", "blit" }) do gfx[n] = function() return 0 end end
gfx.getpixel = function() return 0 end
gfx.dock = function() return 1 end                                     -- (docked: no window place)
setmetatable(gfx, { __index = function() return function() return 0 end end })    -- (gfx calls this test does not care about)
gfx.drawstr = function(s) strings[#strings + 1] = s end
gfx.measurestr = function(s) return #s * 7, 14 end
local script = { keys = {} }
gfx.getchar = function() return table.remove(script.keys, 1) or 0 end
local deferred
local ext = {}
reaper = {
  time_precise = function() return os.clock() end,
  ExecProcess = function(cmd) local ph = io.popen(cmd .. " 2>&1"); local out = ph:read("a"); ph:close(); return out end,
  get_action_context = function() return true, root .. "/ReaATS.lua", 0, 0 end,
  GetExtState = function(sec, key) if key == "last_file" then return work end return ext[sec .. "/" .. key] or "" end,
  SetExtState = function(sec, key, v) ext[sec .. "/" .. key] = v end,
  ShowConsoleMsg = function() end,
  MB = function() return 6 end,
  JS_Dialog_BrowseForSaveFile = function() return 0, "" end,
  GetUserInputs = function() return false, "" end,
  file_exists = function(p) local f = io.open(p, "rb"); if f then f:close() return true end return false end,
  GetUserFileNameForRead = function() return true, work end,
  defer = function(fn) deferred = fn end,
  atexit = function() end,
  GetResourcePath = function() return scratch .. "rc_res_root" end,
  RecursiveCreateDirectory = function(p) os.execute("mkdir -p '" .. p .. "'") return 1 end,
  EnumerateFiles = function(dir, i)
    local ph = io.popen("ls '" .. dir .. "' 2>/dev/null"); local list = {}
    for l in ph:lines() do list[#list + 1] = l end; ph:close()
    return list[i + 1]
  end,
  GetCursorPosition = function() return 0 end,
  TimeMap_GetDividedBpmAtTime = function() return 120 end,
}
os.execute("rm -rf '" .. scratch .. "rc_res_root'")
dofile("ReaATS.lua")
script.keys = { 111 }; do local f = deferred; deferred = nil; f() end          -- O: open the fixture

local function frame() local fn = deferred; deferred = nil; assert(fn, "stopped"); fn() end
local function saw(pattern) for _, s in ipairs(strings) do if s:find(pattern) then return s end end return nil end
local function status_has(pattern) frame(); return saw(pattern) end
local px, py, pw, ph = 62, 70, 988, 516
local function y_of(freq) local f0, f1 = 200 * 0.99 / 1.4, 700 * 1.4; return py + ph - math.log(freq / f0) / math.log(f1 / f0) * ph end
local function click_cap(x, y, cap) gfx.mouse_cap = cap; gfx.mouse_x, gfx.mouse_y = x, y; frame(); gfx.mouse_cap = 0; frame() end
local function press_button() strings = {}; click_cap(795, 43, 1) end

-- nothing selected
press_button()
assert(status_has("TO ReaCat: select one partial"), "no selection: " .. tostring(saw("ReaCat")))
-- two partials selected
click_cap(px + pw * 0.2, y_of(201.6), 1 + 4)                                     -- Ctrl+click: p1 (the stretch before its silent frames)
click_cap(px + pw * 0.5, y_of(700), 1 + 8)                                        -- Shift+click: p2 as well
press_button()
assert(status_has("select ONE partial: 2"), "two partials: " .. tostring(saw("ReaCat") or saw("partial")))
-- one partial: Ctrl+click on p1 selects its whole run (frames 1-19)
script.keys = { 27 }; frame()
click_cap(px + pw * 0.2, y_of(201.6), 1 + 4)
press_button()
assert(status_has("^sent to ReaCat: rc_test partial 1 frequency"), "sent: " .. tostring(saw("ReaCat") or saw("selected")))
local files = {}
local p = io.popen("ls '" .. scratch .. "rc_res_root/Data/ReaCat'"); for l in p:lines() do if l:match("%.") then files[#files + 1] = l end end; p:close()
assert(#files == 2, "two entries in the catalogue: " .. #files)
local texts = {}
for _, f in ipairs(files) do local h = io.open(scratch .. "rc_res_root/Data/ReaCat/" .. f); texts[#texts + 1] = h:read("a"); h:close() end
local all = table.concat(texts, "\n----\n")
assert(all:find("unit=Hz") and all:find("unit=amplitude"), "units: " .. all:sub(1, 400))
assert(all:find("range=200,203%.67") and all:find("range=0%.2,0%.273"), "ranges: lowest and highest of the selected stretch")
assert(all:find("source=ReaATS") and all:find("name=rc_test partial 1 frequency"), "names: " .. all:sub(1, 300))
print("TO ReaCat OK: refuses without one partial, sends frequency and amplitude with their units")
os.remove(work)
