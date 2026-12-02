-- Rules of the alert system (Modules/Alerts.lua), pure: the check of a type declaration, the cleaning of stored
-- values, the effective setting of an alert, the throttle, the edge machine of level alerts and the list of
-- selectable sounds. Nothing here touches the game, so the tests run it without a client.
local _, ns = ...

local L = {}
ns.AlertsLogic = L

L.MAX_SECONDS = 600
L.MIN_SOUND_GAP = 0.5
L.NO_SOUND = "none"

-- Own sound files: fixed slots 1..N in a folder the add-on never ships, so no update touches it. A slot is stored
-- as "custom:<n>". The add-on cannot list files; PlaySoundFile reports whether a file exists.
L.CUSTOM_SLOTS = 8
L.CUSTOM_DIR = "Interface\\AddOns\\ForeverGuides_Sounds\\"
L.CUSTOM_EXTENSIONS = { "ogg", "mp3" }

L.CHANNELS = { "Master", "SFX" }
L.VISUALS = { "none", "center", "toast", "both" }

-- Order and titles of the categories in the card. An empty category is not shown.
L.CATEGORIES = {
  { id = "general", titleKey = "alerts.cat.general" },
  { id = "fishing", titleKey = "alerts.cat.fishing" },
  { id = "buffs", titleKey = "alerts.cat.buffs" },
}

-- The slot number of a stored sound value like "custom:3", nil for anything else.
function L.CustomSlot(value)
  local n = type(value) == "string" and value:match("^custom:([1-8])$")
  return n and tonumber(n) or nil
end

-- The file paths a slot tries, in order.
function L.CustomPaths(slot)
  local out = {}
  for _, ext in ipairs(L.CUSTOM_EXTENSIONS) do
    out[#out + 1] = L.CUSTOM_DIR .. slot .. "." .. ext
  end
  return out
end

-- Curated sounds: names in SOUNDKIT, never numbers. A name the client does not know is left out of the choice
-- (AvailableSounds) and plays nothing.
L.SOUNDS = {
  { name = "RAID_WARNING", key = "alerts.sound.RAID_WARNING" },
  { name = "READY_CHECK", key = "alerts.sound.READY_CHECK" },
  { name = "ALARM_CLOCK_WARNING_2", key = "alerts.sound.ALARM_CLOCK_WARNING_2" },
  { name = "ALARM_CLOCK_WARNING_3", key = "alerts.sound.ALARM_CLOCK_WARNING_3" },
  { name = "MAP_PING", key = "alerts.sound.MAP_PING" },
  { name = "TELL_MESSAGE", key = "alerts.sound.TELL_MESSAGE" },
  { name = "UI_BNET_TOAST", key = "alerts.sound.UI_BNET_TOAST" },
  { name = "AUCTION_WINDOW_OPEN", key = "alerts.sound.AUCTION_WINDOW_OPEN" },
  { name = "IG_MAINMENU_OPTION_CHECKBOX_ON", key = "alerts.sound.IG_MAINMENU_OPTION_CHECKBOX_ON" },
  { name = "UI_MAP_WAYPOINT_SUPER_TRACK_ON", key = "alerts.sound.UI_MAP_WAYPOINT_SUPER_TRACK_ON" },
}

local function has(list, value)
  for _, v in ipairs(list) do
    if v == value then
      return true
    end
  end
  return false
end

local function soundKnown(name)
  if name == L.NO_SOUND or L.CustomSlot(name) then
    return true
  end
  for _, s in ipairs(L.SOUNDS) do
    if s.name == name then
      return true
    end
  end
  return false
end

local function seconds(v)
  v = tonumber(v)
  if not v or v ~= v then
    return nil
  end
  return math.min(L.MAX_SECONDS, math.max(0, math.floor(v + 0.5)))
end

function L.IsChannel(v)
  return has(L.CHANNELS, v)
end

function L.IsCategory(id)
  for _, c in ipairs(L.CATEGORIES) do
    if c.id == id then
      return true
    end
  end
  return false
end

-- The sounds the client knows, in list order. kit: the SOUNDKIT table (nil = none known).
function L.AvailableSounds(kit)
  local out = {}
  if type(kit) ~= "table" then
    return out
  end
  for _, s in ipairs(L.SOUNDS) do
    if kit[s.name] ~= nil then
      out[#out + 1] = s
    end
  end
  return out
end

-- Checks a type declaration, returns true or false plus the reason.
function L.CheckDef(def)
  if type(def) ~= "table" then
    return false, "not a table"
  end
  if type(def.id) ~= "string" or not def.id:match("^%a[%w]*%.[%w_]+$") then
    return false, "id must look like category.name"
  end
  if not L.IsCategory(def.category) then
    return false, "unknown category"
  end
  if type(def.labelKey) ~= "string" then
    return false, "labelKey missing"
  end
  local d = def.default
  if type(d) ~= "table" then
    return false, "default missing"
  end
  if type(d.on) ~= "boolean" or not soundKnown(d.sound) or not has(L.VISUALS, d.visual) then
    return false, "default on, sound or visual invalid"
  end
  if not seconds(d.throttle) or not seconds(d.repeatSec) then
    return false, "default throttle or repeatSec invalid"
  end
  if type(def.text) ~= "string" and type(def.text) ~= "function" then
    return false, "text missing"
  end
  for _, p in ipairs(def.params or {}) do
    if type(p.id) ~= "string" or p.kind ~= "slider" or type(p.min) ~= "number" or type(p.max) ~= "number"
      or p.max < p.min or type(p.default) ~= "number" or p.default < p.min or p.default > p.max
      or type(p.labelKey) ~= "string" then
      return false, "invalid param " .. tostring(p.id)
    end
  end
  return true
end

local function param(def, field)
  for _, p in ipairs(def.params or {}) do
    if p.id == field then
      return p
    end
  end
end

-- One stored field cleaned: the value, or nil when it is not valid for that field (the caller falls back).
function L.CleanField(def, field, value)
  if field == "on" then
    if type(value) == "boolean" then
      return value
    end
    return nil
  elseif field == "sound" then
    return type(value) == "string" and soundKnown(value) and value or nil
  elseif field == "visual" then
    return has(L.VISUALS, value) and value or nil
  elseif field == "throttle" or field == "repeatSec" then
    return seconds(value)
  end
  local p = param(def, field)
  if p then
    local v = tonumber(value)
    if not v or v ~= v then
      return nil
    end
    v = math.min(p.max, math.max(p.min, v))
    if p.step and p.step > 0 then
      v = p.min + math.floor((v - p.min) / p.step + 0.5) * p.step
    end
    return v
  end
  return nil
end

-- The effective setting of an alert: type defaults with the valid stored overrides on top.
function L.Resolve(def, stored)
  local out = { on = def.default.on, sound = def.default.sound, visual = def.default.visual }
  out.throttle, out.repeatSec = seconds(def.default.throttle), seconds(def.default.repeatSec)
  for _, p in ipairs(def.params or {}) do
    out[p.id] = p.default
  end
  if type(stored) == "table" then
    for field in pairs(out) do
      local v = L.CleanField(def, field, stored[field])
      if v ~= nil then
        out[field] = v
      end
    end
  end
  return out
end

-- The default value of a field, for thin storing (a value equal to it is not kept).
function L.DefaultOf(def, field)
  return L.Resolve(def, nil)[field]
end

-- True when an alert may fire again: no earlier firing, no throttle, or the throttle has passed.
function L.Allow(last, now, throttle)
  if last == nil or (tonumber(throttle) or 0) <= 0 then
    return true
  end
  return now - last >= throttle
end

-- Edge machine of a level alert. state: nil before the first reading, then true or false. Returns the new state
-- and "rise" on the change from false to true. The first reading only sets the state (no alert at login).
function L.Edge(state, active)
  active = active == true
  if state == nil then
    return active, nil
  end
  return active, (active and not state) and "rise" or nil
end
