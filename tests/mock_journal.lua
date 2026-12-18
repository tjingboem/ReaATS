REAATS_TEST_ANALYSIS_LAYOUT = (os.getenv("PWD") or ".") .. "/tests/analysis_layout_test.lua"
REAATS_TEST_LAYOUT = (os.getenv("PWD") or ".") .. "/tests/editor_layout_test.lua"            -- the editor layout the clicks below are made for
-- Run: lua5.4 tests/mock_journal.lua   (from the ReaATS folder; REAATS_SCRATCH=<folder> for the files)
-- The journal (18 Dec 2026): EXPORT NOTES writes a line into the new MIDI item's notes and into the project notes.
local root = os.getenv("PWD")
local scratch = (os.getenv("REAATS_SCRATCH") or "/tmp") .. "/"
local work = scratch .. "jn_test.ats"
local catdir = scratch .. "jn_res"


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
TRACK, ITEM, PROJ = {}, nil, ""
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
  GetResourcePath = function() return scratch .. "jn_res_root" end,
  RecursiveCreateDirectory = function(p) os.execute("mkdir -p '" .. p .. "'") return 1 end,
  EnumerateFiles = function(dir, i)
    local ph = io.popen("ls '" .. dir .. "' 2>/dev/null"); local list = {}
    for l in ph:lines() do list[#list + 1] = l end; ph:close()
    return list[i + 1]
  end,
  GetCursorPosition = function() return 1.5 end,
  GetSelectedTrack = function() return TRACK end,
  CountTracks = function() return 1 end, GetTrack = function() return TRACK end,
  InsertTrackAtIndex = function() end, SetOnlyTrackSelected = function() end,
  GetSetMediaTrackInfo_String = function() return true, "" end,
  Undo_BeginBlock = function() end, Undo_EndBlock = function() end, UpdateItemInProject = function() end, UpdateArrange = function() end,
  CreateNewMIDIItemInProj = function(tr, a, b) ITEM = { notes = "", pos = a, take = { name = "" } }; return ITEM end,
  GetActiveTake = function(it) return it.take end,
  MIDI_GetPPQPosFromProjTime = function(_, t) return t * 960 end,
  MIDI_SetAllEvts = function() return true end,
  ColorToNative = function() return 0 end, SetMediaItemInfo_Value = function() end,
  GetSetMediaItemTakeInfo_String = function(tk, k, v, set) if set then tk.name = v end return true, tk.name end,
  GetSetMediaItemInfo_String = function(it, k, v, set) if k ~= "P_NOTES" then return true, "" end if set then it.notes = v end return true, it.notes end,
  ValidatePtr2 = function(_, p) return p == ITEM end,
  GetMediaItem_Track = function() return TRACK end,
  GetMediaTrackInfo_Value = function() return 2 end,
  GetTrackName = function() return true, "Voice" end,
  GetMediaItemInfo_Value = function(it, k) return k == "D_POSITION" and it.pos or 0 end,
  GetTakeName = function(tk) return tk.name end,
  GetSetProjectNotes = function(_, set, v) if set then PROJ = v end return PROJ end,
  MarkProjectDirty = function() end,
  InsertMedia = function(wav) ITEM = { notes = "", pos = 1.5, take = { name = "", src = wav } } end,
  CountTrackMediaItems = function() return ITEM and 1 or 0 end, GetTrackMediaItem = function() return ITEM end,
  GetMediaItemTake_Source = function(tk) return tk.src end, GetMediaSourceFileName = function(src) return src end,
  SetMediaTrackInfo_Value = function() end,
  TimeMap_GetDividedBpmAtTime = function() return 120 end,
}
os.execute("rm -rf '" .. scratch .. "jn_res_root'")
dofile("ReaATS.lua")
script.keys = { 111 }; do local f = deferred; deferred = nil; f() end          -- O: open the fixture

local function frame() local fn = deferred; deferred = nil; assert(fn, "stopped"); fn() end
local function saw(pattern) for _, s in ipairs(strings) do if s:find(pattern) then return s end end return nil end
local function status_has(pattern) frame(); return saw(pattern) end
local px, py, pw, ph = 62, 70, 988, 516
local function y_of(freq) local f0, f1 = 200 * 0.99 / 1.4, 700 * 1.4; return py + ph - math.log(freq / f0) / math.log(f1 / f0) * ph end
local function click_cap(x, y, cap) gfx.mouse_cap = cap; gfx.mouse_x, gfx.mouse_y = x, y; frame(); gfx.mouse_cap = 0; frame() end
local function press_button() strings = {}; click_cap(795, 43, 1) end

-- EXPORT NOTES: the panel opens with the button, Enter exports
strings = {}; click_cap(126 + 58, 39, 1)
assert(saw("Favour") or saw("EXPORT"), "the export panel opens")
script.keys = { 13 }; strings = {}; frame(); frame()
assert(ITEM, "a MIDI item was made: " .. tostring(saw("notes") or saw("export")))
assert(ITEM.notes:find("^%d+%-%d+%-%d+ %d+:%d+  ReaATS Export notes  channels=%d+ envelope=no %(2 notes%) favour=[%d%.]+ file=jn_test%.ats midi=jn_test_notes%d+%.mid notes=%d+ partials_found=%d+ source=whole sound$"), "item notes: " .. ITEM.notes)
assert(PROJ:find('ReaATS Export notes  track 2 "Voice", 1%.500 s, "ReaATS notes[^"]*"  channels='), "project notes: " .. PROJ)
-- PRINT: the sound is made (some frames), then the item gets its line
local export_item = ITEM
script.keys = { 16 }; strings = {}                                              -- Ctrl+P
for i = 1, 4000 do frame(); if ITEM ~= export_item then break end end
assert(ITEM ~= export_item, "PRINT made an item: " .. tostring(saw("print") or saw("prepar")))
assert(ITEM.notes:find("^%d+%-%d+%-%d+ %d+:%d+  ReaATS Print  channels=1 file=jn_test%.ats from=0%.000 s layers=sines length=[%d%.]+ s synthesis=%a+ wav=jn_test_print%d+%.wav$"), "print item notes: " .. ITEM.notes)
assert(select(2, PROJ:gsub("\n", "")) == 1 and PROJ:find("ReaATS Print  track 2"), "project notes: two lines: " .. PROJ)
print("journal OK: " .. ITEM.notes)
os.remove(work); for _, f in ipairs({ "jn_test_notes1.mid", "jn_test_notes2.mid", "jn_test_print1.wav" }) do os.remove(scratch .. f) end
