-- Journal.lua: one line per generation, written into the item's notes AND the project notes (tjingboem, 18 Dec 2026: "both, item notes and project notes").
-- Both are REAPER's own notes, shown by the SWS Notes window (Item notes / Project notes) and saved in the .RPP.
-- Why both (measured in REAPER 7.86, 18 Dec 2026): item notes survive split (both halves keep them) and "apply FX as new take", but GLUE
-- loses them (one item or several: the glued item has empty notes). The project notes keep every line whatever happens to the item.
--
-- The master copy lives in ReaTjingboem/lib/Journal.lua; tools carry an identical copy (never edit a copy, copy from here).
--
-- Use:
--   local Journal = dofile(script_dir .. "/Journal.lua")
--   Journal.write(item, "ReaMaskM", "Generate", { seed = 42, notes = 300 })      -- settings: a table (sorted key=value) or a string
--
-- Item notes get:    2026-12-18 14:30  ReaMaskM Generate  seed=42 notes=300
-- Project notes get: 2026-12-18 14:30  ReaMaskM Generate  track 2 "Piano", 12.500 s, "take name"  seed=42 notes=300
-- Lines are added at the end; what is already in the notes (his own text, ReaSnap's stamps) stays. Nothing here is undoable on its own: the caller's
-- undo block covers the item notes; the project notes are marked dirty so a save keeps them.

local J = {}
J.MAX_SETTINGS = 400                -- characters of settings text, longer is cut with "..."

local function one_line(s) return (tostring(s):gsub("[\r\n]+", " ")) end

-- settings as text: a table becomes key=value pairs sorted by key (numbers with at most 4 decimals), a string stays (on one line)
function J.settings_text(settings)
  if settings == nil then return "" end
  local s
  if type(settings) == "table" then
    local keys = {}
    for k in pairs(settings) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do
      local v = settings[k]
      if v == nil then v = settings[tonumber(k)] end
      if type(v) == "number" and v ~= math.floor(v) then v = (string.format("%.4f", v):gsub("0+$", "")) end
      if type(v) == "table" then
        local t = {}
        for _, x in ipairs(v) do t[#t + 1] = tostring(x) end
        v = table.concat(t, ",")
      end
      parts[#parts + 1] = k .. "=" .. one_line(v)
    end
    s = table.concat(parts, " ")
  else
    s = one_line(settings)
  end
  if #s > J.MAX_SETTINGS then s = s:sub(1, J.MAX_SETTINGS - 3) .. "..." end
  return s
end

-- the line itself (pure: `when` is os.time() if not given, `place` is put between the action and the settings)
function J.line(tool, action, settings, place, when)
  local head = os.date("%Y-%m-%d %H:%M", when or os.time()) .. "  " .. one_line(tool) .. (action and action ~= "" and (" " .. one_line(action)) or "")
  local s = J.settings_text(settings)
  return head .. (place and place ~= "" and ("  " .. place) or "") .. (s ~= "" and ("  " .. s) or "")
end

-- add a line at the end of a notes text, with the line ending the text already uses ("\r\n" on Windows, else "\n")
function J.append(text, line)
  text = text or ""
  local nl = text:find("\r\n", 1, true) and "\r\n" or "\n"
  if text == "" then return line end
  if text:sub(-#nl) == nl then return text .. line end
  return text .. nl .. line
end

-- where the item is, for the project notes: track number and name, position in seconds, take name
function J.place(item)
  if not item or not reaper.ValidatePtr2(0, item, "MediaItem*") then return "" end
  local parts = {}
  local tr = reaper.GetMediaItem_Track(item)
  if tr then
    local n = math.floor(reaper.GetMediaTrackInfo_Value(tr, "IP_TRACKNUMBER") + 0.5)
    local _, name = reaper.GetTrackName(tr)
    parts[#parts + 1] = "track " .. n .. ((name and name ~= "" and name ~= ("Track " .. n)) and (' "' .. one_line(name) .. '"') or "")
  end
  parts[#parts + 1] = string.format("%.3f s", reaper.GetMediaItemInfo_Value(item, "D_POSITION"))
  local take = reaper.GetActiveTake(item)
  if take then
    local name = reaper.GetTakeName(take)
    if name and name ~= "" then parts[#parts + 1] = '"' .. one_line(name) .. '"' end
  end
  return table.concat(parts, ", ")
end

-- write the line into the item's notes (when an item is given) and the project notes. Returns the item line.
function J.write(item, tool, action, settings)
  local when = os.time()
  local has_item = item and reaper.ValidatePtr2(0, item, "MediaItem*")
  local iline = J.line(tool, action, settings, nil, when)
  if has_item then
    local _, old = reaper.GetSetMediaItemInfo_String(item, "P_NOTES", "", false)
    reaper.GetSetMediaItemInfo_String(item, "P_NOTES", J.append(old, iline), true)
  end
  local okp, place = pcall(J.place, item)          -- (where the item is cannot be told: the line still goes into the project notes)
  local pline = J.line(tool, action, settings, (has_item and okp) and place or nil, when)
  local proj = reaper.GetSetProjectNotes(0, false, "")
  reaper.GetSetProjectNotes(0, true, J.append(proj, pline))
  if reaper.MarkProjectDirty then reaper.MarkProjectDirty(0) end
  return iline
end

return J
