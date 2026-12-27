-- General alert system: one registry of alert types (a sound plus a visible line, each with its own switch,
-- sound, display, throttle and repeat) and the one place that plays a game sound for them. Triggers call
-- Alerts.Fire for a moment and Alerts.Raise for a level (bags full, a buff about to end). The rules are in
-- Modules/AlertsLogic.lua, the built-in types in Modules/AlertTypes.lua, the card in Modules/AlertsSettings.lua.
-- The channel (Master or SFX) is a global choice; the add-on never changes a sound CVar.
-- Messages: FG_ALERT_REGISTERED(id), FG_ALERT_FIRED(id, ctx), FG_ALERT_CONFIG(id, field).
local _, ns = ...
local AL = ns.AlertsLogic

local A = {}
ns.Alerts = A

ns.AddLocale("enUS", {
  ["alerts.cat.general"] = "General",
  ["alerts.cat.fishing"] = "Fishing",
  ["alerts.cat.buffs"] = "Buffs",
  ["alerts.noSound"] = "This sound is not available in this client.",
  ["alerts.sound.none"] = "No sound",
  ["alerts.sound.custom"] = "Own sound %d",
  ["alerts.fileMissing"] = "File not found: %s or %s",
  ["alerts.sound.RAID_WARNING"] = "Raid warning",
  ["alerts.sound.READY_CHECK"] = "Gong",
  ["alerts.sound.ALARM_CLOCK_WARNING_2"] = "Alarm, short",
  ["alerts.sound.ALARM_CLOCK_WARNING_3"] = "Alarm, long",
  ["alerts.sound.MAP_PING"] = "Ping",
  ["alerts.sound.TELL_MESSAGE"] = "Whisper",
  ["alerts.sound.UI_BNET_TOAST"] = "Bell",
  ["alerts.sound.AUCTION_WINDOW_OPEN"] = "Coins",
  ["alerts.sound.IG_MAINMENU_OPTION_CHECKBOX_ON"] = "Click",
  ["alerts.sound.UI_MAP_WAYPOINT_SUPER_TRACK_ON"] = "Soft chime",
})
ns.AddLocale("deDE", {
  ["alerts.cat.general"] = "Allgemein",
  ["alerts.cat.fishing"] = "Angeln",
  ["alerts.cat.buffs"] = "Buffs",
  ["alerts.noSound"] = "Dieser Ton ist in diesem Client nicht vorhanden.",
  ["alerts.sound.none"] = "Kein Ton",
  ["alerts.sound.custom"] = "Eigener Ton %d",
  ["alerts.fileMissing"] = "Datei nicht gefunden: %s oder %s",
  ["alerts.sound.RAID_WARNING"] = "Raidwarnung",
  ["alerts.sound.READY_CHECK"] = "Gong",
  ["alerts.sound.ALARM_CLOCK_WARNING_2"] = "Wecker, kurz",
  ["alerts.sound.ALARM_CLOCK_WARNING_3"] = "Wecker, lang",
  ["alerts.sound.MAP_PING"] = "Ping",
  ["alerts.sound.TELL_MESSAGE"] = "Flüstern",
  ["alerts.sound.UI_BNET_TOAST"] = "Glocke",
  ["alerts.sound.AUCTION_WINDOW_OPEN"] = "Münzen",
  ["alerts.sound.IG_MAINMENU_OPTION_CHECKBOX_ON"] = "Klick",
  ["alerts.sound.UI_MAP_WAYPOINT_SUPER_TRACK_ON"] = "Sanfter Klang",
})

local registry, order = {}, {}
local lastFired, raised, generation = {}, {}, {}
local lastSound

local function global(name)
  return rawget(_G, name)
end

local function now()
  local get = global("GetTime")
  return type(get) == "function" and get() or 0
end

local function settings()
  local s = ns.db and ns.db.settings
  return type(s) == "table" and type(s.alerts) == "table" and s.alerts or nil
end

-- Registry ------------------------------------------------------------------------------------------------------

-- Adds a type. An id that exists is replaced only by a declaration of the same owner. Returns true when stored.
function A.Register(def)
  local ok, reason = AL.CheckDef(def)
  if not ok then
    ns.Log.warn("alerts: type rejected (%s)", tostring(reason))
    return false
  end
  local old = registry[def.id]
  if old and old.owner ~= def.owner then
    ns.Log.warn("alerts: id %s is taken", def.id)
    return false
  end
  if not old then
    order[#order + 1] = def.id
  end
  registry[def.id] = def
  ns.Emit("FG_ALERT_REGISTERED", def.id)
  return true
end

function A.Def(id)
  return registry[id]
end

-- The types of a category (nil = all) that the card shows, in declaration order. Hidden types stay out.
function A.List(category)
  local out = {}
  for _, id in ipairs(order) do
    local def = registry[id]
    if not def.hidden and (category == nil or def.category == category) then
      out[#out + 1] = def
    end
  end
  return out
end

-- Settings ------------------------------------------------------------------------------------------------------

function A.MasterOn()
  local s = settings()
  return s == nil or s.master ~= false
end

function A.Channel()
  local s = settings()
  return s and AL.IsChannel(s.channel) and s.channel or "Master"
end

function A.SetMaster(on)
  ns.Store.set("settings.alerts.master", on == true)
  ns.Emit("FG_ALERT_CONFIG", nil, "master")
end

function A.SetChannel(channel)
  if AL.IsChannel(channel) then
    ns.Store.set("settings.alerts.channel", channel)
    ns.Emit("FG_ALERT_CONFIG", nil, "channel")
  end
end

-- The effective setting of an alert (defaults plus valid stored values), nil for an unknown id.
function A.Resolve(id)
  local def = registry[id]
  if not def then
    return nil
  end
  local s = settings()
  local cfg = AL.Resolve(def, s and type(s.types) == "table" and s.types[id] or nil)
  if def.hidden then
    cfg.on = false
  end
  return cfg
end

-- Stores one field of an alert. A value equal to the default is not kept. Returns true when stored.
function A.Set(id, field, value)
  local def = registry[id]
  local s = settings()
  if not def or not s then
    return false
  end
  local clean = AL.CleanField(def, field, value)
  if clean == nil then
    return false
  end
  local types = type(s.types) == "table" and s.types or {}
  local entry = type(types[id]) == "table" and types[id] or {}
  if clean == AL.DefaultOf(def, field) then
    entry[field] = nil
  else
    entry[field] = clean
  end
  types[id] = next(entry) ~= nil and entry or nil
  -- The id holds a dot, so the whole table is written instead of a path through it.
  ns.Store.set("settings.alerts.types", types)
  ns.Emit("FG_ALERT_CONFIG", id, field)
  return true
end

function A.Enabled(id)
  local cfg = A.Resolve(id)
  return cfg ~= nil and cfg.on and A.MasterOn()
end

-- True when any alert of the category is on, so a sub-add-on registers its events only when needed.
function A.AnyEnabled(category)
  for _, def in ipairs(A.List(category)) do
    if A.Enabled(def.id) then
      return true
    end
  end
  return false
end

-- Output --------------------------------------------------------------------------------------------------------

-- Plays an own file of a slot: tries .ogg, then .mp3. Returns true when the client accepts one of them.
local function playCustom(slot, channel)
  local play = global("PlaySoundFile")
  if type(play) ~= "function" then
    return false
  end
  for _, path in ipairs(AL.CustomPaths(slot)) do
    local ok, willPlay = pcall(play, path, channel)
    if ok and willPlay then
      return true
    end
  end
  return false
end

-- The one place that plays a game sound for an alert. sound: a name in SOUNDKIT or "custom:<slot>". Silent
-- without it.
function A.PlaySound(sound, channel)
  channel = AL.IsChannel(channel) and channel or "Master"
  local slot = AL.CustomSlot(sound)
  if slot then
    return playCustom(slot, channel)
  end
  local kit, play = global("SOUNDKIT"), global("PlaySound")
  local id = type(kit) == "table" and kit[sound] or nil
  if id == nil or type(play) ~= "function" then
    return false
  end
  return (pcall(play, id, channel))
end

-- Chat note for a sound that did not play: the missing file of a slot, or a name this client lacks.
local function reportMissing(sound)
  local slot = AL.CustomSlot(sound)
  if slot then
    local paths = AL.CustomPaths(slot)
    ns.Notify.chat(string.format(ns.L["alerts.fileMissing"], paths[1], paths[2]))
  else
    ns.Notify.chat(ns.L["alerts.noSound"])
  end
end

-- Plays a sound once for the card (choosing it, test button) and says so when it cannot play.
function A.Preview(sound)
  if sound == AL.NO_SOUND then
    return false
  end
  local played = A.PlaySound(sound, A.Channel())
  if not played then
    reportMissing(sound)
  end
  return played
end

local function centerText(text)
  local add, frame = global("RaidNotice_AddMessage"), global("RaidWarningFrame")
  if type(add) ~= "function" or type(frame) ~= "table" then
    return false
  end
  local info = global("ChatTypeInfo")
  info = type(info) == "table" and info.RAID_WARNING or { r = 1, g = 0.82, b = 0 }
  return (pcall(add, frame, text, info))
end

-- Center line for modules that raise their own message (the gear bar).
A.Center = centerText

local function lineOf(def, ctx)
  if type(ctx) == "table" and type(ctx.text) == "string" then
    return ctx.text
  end
  if type(def.text) == "function" then
    local ok, text = pcall(def.text, ctx)
    return ok and tostring(text or "") or ""
  end
  return ns.L[def.text]
end

local function show(def, cfg, ctx)
  local visual = cfg.visual
  if visual == "none" then
    return
  end
  local text = lineOf(def, ctx)
  if text == "" then
    return
  end
  local shown = false
  if visual == "center" or visual == "both" then
    shown = centerText(text)
  end
  if visual == "toast" or visual == "both" or not shown then
    ns.Notify(text, "info", { force = true, duration = 5 })
  end
end

-- Sound and line of one alert. withGap keeps two sounds of different alerts apart (a loot burst).
local function output(def, cfg, ctx, withGap)
  local played = false
  if cfg.sound ~= AL.NO_SOUND then
    local t = now()
    if not (withGap and lastSound and t - lastSound < AL.MIN_SOUND_GAP) then
      played = A.PlaySound(cfg.sound, A.Channel())
      if played then
        lastSound = t
      end
    end
  end
  show(def, cfg, ctx)
  return played
end

local function fire(id, ctx, skipThrottle)
  local def, cfg = registry[id], A.Resolve(id)
  if not cfg or not cfg.on or not A.MasterOn() then
    return false
  end
  if def.condition then
    local ok, pass = pcall(def.condition, ctx)
    if not ok or not pass then
      return false
    end
  end
  if not skipThrottle and not AL.Allow(lastFired[id], now(), cfg.throttle) then
    return false
  end
  output(def, cfg, ctx, true)
  lastFired[id] = now()
  ns.Emit("FG_ALERT_FIRED", id, ctx)
  return true
end

-- Fires an alert once if it is on, the condition holds and the throttle has passed. Never raises an error.
function A.Fire(id, ctx)
  local ok, fired = ns.Safe("alerts.fire", fire, id, ctx)
  return ok and fired == true
end

-- Sound and line for the test button: ignores the switches, the condition and the throttle.
function A.Test(id)
  local def, cfg = registry[id], A.Resolve(id)
  if not cfg then
    return false
  end
  if not output(def, cfg, nil, false) and cfg.sound ~= AL.NO_SOUND then
    reportMissing(cfg.sound)
  end
  return true
end

-- Level alerts ---------------------------------------------------------------------------------------------------

-- Sets the state of a level without firing (the first reading after login).
function A.Prime(id, active)
  raised[id] = active == true
  generation[id] = (generation[id] or 0) + 1
end

local function tick(id, gen)
  if generation[id] ~= gen or not raised[id] then
    return
  end
  local cfg = A.Resolve(id)
  if not cfg or cfg.repeatSec <= 0 then
    return
  end
  ns.Safe("alerts.repeat", fire, id, nil, true)
  C_Timer.After(cfg.repeatSec, function()
    tick(id, gen)
  end)
end

-- A level alert: fires on the change from not active to active, and again every repeatSec while it stays active.
function A.Raise(id, active, ctx)
  local state, event = AL.Edge(raised[id] == true, active)
  raised[id] = state
  if not state then
    generation[id] = (generation[id] or 0) + 1
    return false
  end
  if event ~= "rise" then
    return false
  end
  local gen = (generation[id] or 0) + 1
  generation[id] = gen
  local fired = A.Fire(id, ctx)
  local cfg = A.Resolve(id)
  if cfg and cfg.repeatSec > 0 and type(C_Timer) == "table" then
    C_Timer.After(cfg.repeatSec, function()
      tick(id, gen)
    end)
  end
  return fired
end
