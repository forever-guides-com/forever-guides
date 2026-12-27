-- Farm session: the clock, kills, looted items and looted gold of one farming trip, kept across a /reload.
-- Kills come from what the restricted client still lets an add-on read, never from the combat log: the corpse GUID
-- of a loot window (once per corpse) and, for corpses without loot, a dead creature under target or mouseover that
-- is not tapped by someone else and reports nothing to loot. Items come from our own loot chat lines, gold from the
-- money lines. Every reading is guarded: a secret value is skipped. Idle and away time leave the clock the same way
-- as on the XP bar. Pure rules in Modules/FarmSessionLogic.lua, the window in Modules/FarmSessionWindow.lua.
--
-- The hunted item is not part of the session: it lives in Modules/FarmHunt.lua and outlives a Stop. The loot lines
-- and kills are passed on to it from here.
--
-- API (ns.FarmSession): Current(), Start(), Pause(), Resume(), Stop(), Reset(), SetTarget(itemId) (starts or ends the
-- hunt), Totals() (with the hunt as `target`), IsVerb(text), Lookup(itemId), Hunt(itemId, name, goal), History(),
-- RemoveHistory(index), EnsureTicker(), Probe(), Slash(rest). Message FG_FARM_CHANGED after every change, FG_FARM_OVERVIEW
-- when the window asks for the overview (second argument: the tab, "session" or "hunt").
local _, ns = ...
local L = ns.L
local FS, XL, LL, LC = ns.FarmSessionLogic, ns.XpLogic, ns.LootLine, ns.LootCapture

local M = {}
ns.FarmSession = M

-- Seconds a dead creature must stay without loot before its corpse counts as empty.
local EMPTY_DELAY = 1.5
local TICK = 5

local cur, history, ready = nil, {}, false
local lastActive = 0
local ticker, watcher
local judging = {}
local probe = {}

ns.AddLocale("enUS", {
  ["farm.usage"] = "/fg farm start | pause | resume | stop | reset | show | overview | hunt <name, link or id> | hunt list | hunt stop | goal <number> | target [item] | probe",
  ["farm.huntNone"] = 'No item found for "%s".',
  ["farm.none"] = "No farm session. Start one with /fg farm start.",
  ["farm.started"] = "Farm session started.",
  ["farm.running"] = "A farm session is already running.",
  ["farm.paused"] = "Farm session paused.",
  ["farm.resumed"] = "Farm session continues.",
  ["farm.stopped"] = "Farm session finished: %d kills, %s in total, %s per hour.",
  ["farm.reset"] = "Farm session reset.",
  ["farm.targetSet"] = "Hunting item %d.",
  ["farm.targetCleared"] = "No hunted item.",
  ["farm.perHourNone"] = "no rate yet",
  ["farm.probe.title"] = "Farm probe: what the client lets the add-on read",
  ["farm.probe.row"] = "%s: %s",
  ["farm.probe.readable"] = "readable",
  ["farm.probe.secret"] = "secret",
  ["farm.probe.missing"] = "not available",
  ["farm.probe.error"] = "error",
  ["farm.probe.none"] = "nothing seen yet",
  ["farm.probe.lootSource"] = "Last loot window (corpse GUID)",
  ["farm.probe.lootLine"] = "Last loot chat line",
  ["farm.probe.moneyLine"] = "Last money chat line",
  ["farm.probe.noTarget"] = "No target. Target a dead creature first.",
})
ns.AddLocale("deDE", {
  ["farm.usage"] = "/fg farm start | pause | resume | stop | reset | show | overview | hunt <Name, Link oder ID> | hunt list | hunt stop | goal <Zahl> | target [Item] | probe",
  ["farm.huntNone"] = 'Kein Gegenstand gefunden für "%s".',
  ["farm.none"] = "Keine Farm-Sitzung. Starte eine mit /fg farm start.",
  ["farm.started"] = "Farm-Sitzung gestartet.",
  ["farm.running"] = "Eine Farm-Sitzung läuft bereits.",
  ["farm.paused"] = "Farm-Sitzung pausiert.",
  ["farm.resumed"] = "Farm-Sitzung läuft weiter.",
  ["farm.stopped"] = "Farm-Sitzung beendet: %d Kills, %s gesamt, %s pro Stunde.",
  ["farm.reset"] = "Farm-Sitzung zurückgesetzt.",
  ["farm.targetSet"] = "Gesucht wird Item %d.",
  ["farm.targetCleared"] = "Kein gesuchtes Item.",
  ["farm.perHourNone"] = "noch keine Rate",
  ["farm.probe.title"] = "Farm-Probe: was der Client dem Addon zu lesen gibt",
  ["farm.probe.row"] = "%s: %s",
  ["farm.probe.readable"] = "lesbar",
  ["farm.probe.secret"] = "geheim",
  ["farm.probe.missing"] = "nicht vorhanden",
  ["farm.probe.error"] = "Fehler",
  ["farm.probe.none"] = "noch nichts gesehen",
  ["farm.probe.lootSource"] = "Letztes Beutefenster (Leichen-GUID)",
  ["farm.probe.lootLine"] = "Letzte Beute-Chatzeile",
  ["farm.probe.moneyLine"] = "Letzte Geld-Chatzeile",
  ["farm.probe.noTarget"] = "Kein Ziel. Wähle zuerst eine tote Kreatur an.",
})

-- Client access ---------------------------------------------------------------------------------------------

local function global(name)
  return rawget(_G, name)
end

local function secret(value)
  local fn = global("issecretvalue")
  return type(fn) == "function" and fn(value) == true
end

-- First result of a guarded client call, nil on an error, a missing function or a secret value.
local function call(name, ...)
  local fn = global(name)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, value = pcall(fn, ...)
  if ok and not secret(value) then
    return value
  end
end

local function clock()
  return call("GetTime") or 0
end

local function wall()
  return ns.CharRoster.Now()
end

local function settings()
  return ns.db and ns.db.settings or {}
end

local function after(delay, fn)
  local timer = global("C_Timer")
  if type(timer) == "table" and type(timer.After) == "function" then
    pcall(timer.After, delay, fn)
  end
end

-- Storage ---------------------------------------------------------------------------------------------------

local function store()
  local db = ns.charDB
  if type(db) ~= "table" then
    return nil
  end
  if type(db.farm) ~= "table" then
    db.farm = { session = {}, history = {}, window = {} }
  end
  return db.farm
end

local function persist()
  local box = store()
  if box then
    box.session = cur and FS.Save(cur, clock(), wall()) or {}
    box.history = history
  end
end

local function running()
  return cur ~= nil and cur.clock.running
end

-- The map the player stands on, kept with the session for its history line.
local function zoneNow()
  local wp = rawget(ns, "Waypoints")
  return wp and wp.CurrentMap() or nil
end

-- Unit events for the empty-corpse check only while a session runs.
local function syncWatcher()
  if not watcher then
    if not global("CreateFrame") then
      return
    end
    watcher = CreateFrame("Frame")
    watcher:SetScript(
      "OnEvent",
      ns.Wrap("farm-unit", function(_, _, unit)
        M.Judge(unit)
      end)
    )
  end
  if running() then
    pcall(watcher.RegisterUnitEvent, watcher, "UNIT_HEALTH", "target", "mouseover")
  else
    watcher:UnregisterAllEvents()
  end
end

local function changed()
  persist()
  syncWatcher()
  ns.Emit("FG_FARM_CHANGED", cur)
end

local tick

local function startTicker()
  local timer = global("C_Timer")
  if not ticker and type(timer) == "table" and type(timer.NewTicker) == "function" then
    local ok, t = pcall(timer.NewTicker, TICK, function()
      tick()
    end)
    ticker = ok and t or nil
  end
end

local function ensure()
  if ready or type(ns.charDB) ~= "table" then
    return
  end
  ready = true
  local box = store()
  -- The hunt loads first: it takes the target of an old saved session before the session is saved again.
  local hunting = ns.FarmHunt.Item()
  cur = FS.Load(box.session, clock())
  history = FS.LoadHistory(box.history)
  lastActive = clock()
  if cur or hunting then
    startTicker()
  end
  syncWatcher()
  ns.Emit("FG_FARM_CHANGED", cur)
end

-- The 5 s tick (FG_FARM_TICK) also drives a hunt without a session.
function M.EnsureTicker()
  ensure()
  startTicker()
end

-- Control ---------------------------------------------------------------------------------------------------

function M.Current()
  ensure()
  return cur
end

-- Starts a session, or continues a paused one. Returns "started", "resumed" or "running".
function M.Start()
  ensure()
  if cur then
    if cur.clock.running then
      return "running"
    end
    M.Resume()
    return "resumed"
  end
  cur = FS.New(clock(), wall())
  cur.zone = zoneNow()
  lastActive = clock()
  startTicker()
  changed()
  return "started"
end

function M.Pause()
  ensure()
  if cur and XL.Pause(cur.clock, clock(), false) then
    changed()
    return true
  end
  return false
end

function M.Resume()
  ensure()
  if cur and XL.Resume(cur.clock, clock()) then
    lastActive = clock()
    changed()
    return true
  end
  return false
end

-- Ends the session; one with something in it goes to the history. Returns the summary or nil.
function M.Stop()
  ensure()
  if not cur then
    return nil
  end
  local summary
  if FS.HasContent(cur) then
    summary = FS.Summary(cur, clock(), wall(), settings(), M.Lookup, ns.FarmHunt.Item())
    FS.PushHistory(history, summary)
  end
  cur = nil
  changed()
  return summary
end

-- Throws the counters away and starts again; a manually paused session stays paused.
function M.Reset()
  ensure()
  if not cur then
    return false
  end
  local paused = not cur.clock.running and not cur.clock.auto
  cur = FS.New(clock(), wall())
  cur.zone = zoneNow()
  if paused then
    XL.Pause(cur.clock, clock(), false)
  end
  lastActive = clock()
  changed()
  return true
end

-- Starts the hunt of an item (nil ends it). Needs no session.
function M.SetTarget(itemId)
  ensure()
  if itemId then
    ns.FarmHunt.Start(itemId)
  else
    ns.FarmHunt.Stop()
  end
end

-- Hunts an item: starts a session when none runs and starts the hunt, with a goal when given.
function M.Hunt(itemId, name, goal)
  ensure()
  if not cur then
    M.Start()
    ns.Notify(L["farmpage.hunt.started"], "info")
  end
  if ns.FarmHunt.Start(itemId, name, goal) then
    ns.Notify(
      string.format(L["farmpage.hunt.set"], name or ns.ItemSourcesData.ItemName(itemId) or tostring(itemId)),
      "success"
    )
  end
end

-- The item of a command text: an item link, an id or a name (best match of the source data).
local function huntItem(text)
  local id = tonumber(text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$"))
  if id then
    return id
  end
  local D = ns.ItemSourcesData
  if not D.Ensure() then
    return nil, "farmpage.search.nodata"
  end
  local hit = ns.FarmPageLogic.BestItem(D.Search(text, { limit = 1000 }), text)
  return hit and hit.id, hit and hit.name
end

function M.History()
  ensure()
  return history
end

-- Removes one finished session from the history; false for an index that is not there.
function M.RemoveHistory(index)
  ensure()
  if type(index) ~= "number" or not history[index] then
    return false
  end
  table.remove(history, index)
  changed()
  return true
end

-- Item with quality, vendor price and auction price: nil until the client knows the item.
function M.Lookup(itemId)
  local quality, vendor = ns.InstanceRun.ItemValue(itemId)
  if not quality then
    return nil
  end
  local ah
  for _, source in ipairs({ "PriceDb", "PriceSourceAddon" }) do
    local api = rawget(ns, source)
    if api and not ah then
      local ok, price = pcall(api.Unit, itemId)
      ah = ok and type(price) == "number" and price > 0 and price or nil
    end
  end
  return { quality = quality, vendor = vendor, ah = ah }
end

-- The numbers of the session (nil without one); `target` is the hunted item { id, count, goal, copper } of the hunt.
function M.Totals()
  ensure()
  local t = cur and FS.Totals(cur, clock(), settings(), M.Lookup)
  local hunt = ns.FarmHunt.State()
  if t and hunt then
    local info = hunt.count > 0 and M.Lookup(hunt.itemId) or nil
    local unit = info and FS.UnitValue(FS.Mode(settings()), info) or 0
    t.target = { id = hunt.itemId, count = hunt.count, goal = hunt.goal, copper = unit * hunt.count }
  end
  return t
end

-- Counting --------------------------------------------------------------------------------------------------

local function countKill(guid)
  local kind, id = LC.ParseGuid(guid)
  if kind == "n" and FS.CountKill(cur, guid, id) then
    ns.FarmHunt.OnKill(id)
    changed()
  end
end

-- The corpses of the open loot window, once each.
local function lootWindow()
  local fn, total = global("GetLootSourceInfo"), call("GetNumLootItems")
  if type(fn) ~= "function" or type(total) ~= "number" then
    probe.source = "none"
    return
  end
  for slot = 1, total do
    local r = { pcall(fn, slot) }
    for i = 2, #r, 2 do
      if secret(r[i]) then
        probe.source = "secret"
      elseif type(r[i]) == "string" then
        probe.source = "readable"
        if running() then
          countKill(r[i])
        end
      end
    end
  end
end

ns.On("LOOT_READY", function()
  ensure()
  lootWindow()
end)
ns.On("LOOT_OPENED", function()
  ensure()
  lootWindow()
end)

local function lineState(line)
  return secret(line) and "secret" or type(line) == "string" and "readable" or "none"
end

ns.On("CHAT_MSG_LOOT", function(_, line)
  ensure()
  probe.line = lineState(line)
  if probe.line == "readable" then
    local id, n = LL.Item(line)
    if id and running() and FS.AddItem(cur, id, n) then
      changed()
    end
    if id then
      ns.FarmHunt.OnLoot(id, n or 1)
    end
  end
end)

ns.On("CHAT_MSG_MONEY", function(_, line)
  ensure()
  probe.money = lineState(line)
  if running() and probe.money == "readable" and FS.AddMoney(cur, LL.Money(line)) then
    changed()
  end
end)

-- A dead creature under target or mouseover that nobody else tagged: after a moment it counts as a kill when
-- there is nothing to loot (a lootable corpse counts when its window opens). Solo only, as a group shares corpses.
function M.Judge(unit)
  if not running() then
    return
  end
  local guid = call("UnitGUID", unit)
  if type(guid) ~= "string" or FS.IsCounted(cur, guid) or judging[guid] then
    return
  end
  if call("UnitIsDead", unit) ~= true or call("UnitIsPlayer", unit) == true then
    return
  end
  if call("UnitIsTapDenied", unit) == true or call("IsInGroup") == true or LC.ParseGuid(guid) ~= "n" then
    return
  end
  judging[guid] = true
  after(EMPTY_DELAY, function()
    judging[guid] = nil
    if running() and not FS.IsCounted(cur, guid) and call("CanLootUnit", guid) == false then
      countKill(guid)
    end
  end)
end

-- Activity ---------------------------------------------------------------------------------------------------

local function idleCheck()
  if not cur then
    return
  end
  if settings().farmIdlePause ~= false then
    if XL.IdleCheck(cur.clock, clock(), lastActive, XL.IDLE_DEFAULT) then
      changed()
    end
  elseif cur.clock.cause == "idle" and XL.Resume(cur.clock, clock()) then
    changed()
  end
end

-- A sign of play: the idle clock starts again and an idle pause ends. A gap that already outlasted the idle
-- time is booked first, so it counts as idle even when no check ran in between.
local function active()
  local t = clock()
  if t - lastActive >= XL.IDLE_MIN then
    idleCheck()
  end
  lastActive = t
  if cur and XL.Activity(cur.clock, t) then
    changed()
  end
end

local function playing()
  return call("IsPlayerMoving") == true
    or (call("GetUnitSpeed", "player") or 0) > 0
    or call("UnitOnTaxi", "player") == true
    or call("InCombatLockdown") == true
    or call("UnitAffectingCombat", "player") == true
end

function tick()
  if playing() then
    active()
  end
  idleCheck()
  ns.Emit("FG_FARM_TICK")
end

-- The game marks a player away after five minutes without input: that time leaves the clock.
local function syncAfk()
  if not cur then
    return
  end
  local afk, t = call("UnitIsAFK", "player"), clock()
  if afk == true then
    local at = settings().farmIdlePause ~= false and lastActive or t
    if XL.PauseAt(cur.clock, t, at, "afk") or XL.ToAfk(cur.clock, t) then
      changed()
    end
  elseif afk == false and cur.clock.auto and cur.clock.cause ~= "idle" then
    lastActive = t
    if XL.Resume(cur.clock, t) then
      changed()
    end
  end
end

ns.On("PLAYER_FLAGS_CHANGED", function(_, unit)
  if unit == "player" then
    ensure()
    syncAfk()
  end
end)

for _, event in ipairs({
  "PLAYER_STARTED_MOVING",
  "PLAYER_STOPPED_MOVING",
  "PLAYER_REGEN_DISABLED",
  "PLAYER_REGEN_ENABLED",
  "PLAYER_TARGET_CHANGED",
  "LOOT_OPENED",
}) do
  ns.On(event, function()
    if cur then
      active()
    end
  end)
end

ns.On("PLAYER_LOGIN", ensure)
ns.On("PLAYER_ENTERING_WORLD", ensure)

-- Probe -----------------------------------------------------------------------------------------------------

-- "readable", "secret", "missing" or "error" plus the value for a client call.
local function describe(name, ...)
  local fn = global(name)
  if type(fn) ~= "function" then
    return L["farm.probe.missing"]
  end
  local ok, value = pcall(fn, ...)
  if not ok then
    return L["farm.probe.error"]
  end
  if secret(value) then
    return L["farm.probe.secret"]
  end
  return L["farm.probe.readable"] .. " (" .. tostring(value) .. ")"
end

local function say(label, state)
  ns.Print(string.format(L["farm.probe.row"], label, state))
end

local function seen(state)
  return state and L["farm.probe." .. state] or L["farm.probe.none"]
end

-- Prints what the client lets the add-on read about the target and the last loot (checks the restrictions in game).
function M.Probe()
  ns.Print(L["farm.probe.title"])
  if call("UnitExists", "target") == true then
    say("UnitGUID", describe("UnitGUID", "target"))
    say("UnitIsDead", describe("UnitIsDead", "target"))
    say("UnitIsTapDenied", describe("UnitIsTapDenied", "target"))
    local guid = call("UnitGUID", "target")
    say("CanLootUnit", guid and describe("CanLootUnit", guid) or L["farm.probe.secret"])
  else
    ns.Print(L["farm.probe.noTarget"])
  end
  say(L["farm.probe.lootSource"], seen(probe.source))
  say(L["farm.probe.lootLine"], seen(probe.line))
  say(L["farm.probe.moneyLine"], seen(probe.money))
end

-- Slash ---------------------------------------------------------------------------------------------------------

local function perHourText(t)
  return t.perHour and ns.CostLogic.Format(t.perHour) or L["farm.perHourNone"]
end

local VERBS = {
  start = true,
  pause = true,
  resume = true,
  stop = true,
  reset = true,
  show = true,
  target = true,
  hunt = true,
  goal = true,
  probe = true,
  overview = true,
}

-- Whether the first word of a command text is a session word.
function M.IsVerb(rest)
  return type(rest) == "string" and VERBS[(rest:match("^%s*(%a+)") or ""):lower()] == true
end

function M.Slash(rest)
  ensure()
  rest = type(rest) == "string" and rest or ""
  local cut = rest:find("%s")
  local word, arg = (cut and rest:sub(1, cut - 1) or rest):lower(), cut and rest:sub(cut + 1) or ""
  if word == "start" then
    local state = M.Start()
    ns.Store.set("settings.farmWindow", true)
    ns.Print(L[state == "started" and "farm.started" or state == "resumed" and "farm.resumed" or "farm.running"])
  elseif word == "pause" then
    if cur and not cur.clock.running then
      M.Resume()
      ns.Print(L["farm.resumed"])
    elseif M.Pause() then
      ns.Print(L["farm.paused"])
    else
      ns.Print(L["farm.none"])
    end
  elseif word == "resume" then
    ns.Print(M.Resume() and L["farm.resumed"] or L["farm.none"])
  elseif word == "stop" then
    local t = cur and FS.Totals(cur, clock(), settings(), M.Lookup)
    if t then
      M.Stop()
      ns.Print(string.format(L["farm.stopped"], t.kills, ns.CostLogic.Format(t.total) or "0", perHourText(t)))
    else
      ns.Print(L["farm.none"])
    end
  elseif word == "reset" then
    ns.Print(M.Reset() and L["farm.reset"] or L["farm.none"])
  elseif word == "show" then
    ns.Store.set("settings.farmWindow", settings().farmWindow ~= true)
  elseif word == "target" then
    local id = tonumber(arg:match("item:(%d+)") or arg:match("^%s*(%d+)%s*$"))
    M.SetTarget(id)
    ns.Print(id and string.format(L["farm.targetSet"], id) or L["farm.targetCleared"])
  elseif word == "hunt" then
    local text = ns.U.trim(arg)
    local id, name = nil, nil
    if text:lower() == "list" then
      local hunts = ns.FarmHunt.List()
      if #hunts == 0 then
        ns.Print(L["farm.hunt.noHunt"])
        return
      end
      ns.Print(string.format(L["farm.hunt.listHead"], #hunts))
      for _, h in ipairs(hunts) do
        local progress = h.goal and (h.count .. "/" .. h.goal) or tostring(h.count)
        local tags = (h.scope == "global" and L["farm.hunt.global"] or "")
          .. (h.off and L["farm.hunt.off"] or "")
          .. (h.focus and L["farm.hunt.focusMark"] or "")
        ns.Print(string.format(L["farm.hunt.listRow"], h.name or tostring(h.itemId), progress, tags))
      end
      return
    end
    if text:lower() == "stop" then
      local state = ns.FarmHunt.State()
      if state then
        ns.FarmHunt.Stop()
        ns.Print(string.format(L["farm.hunt.stopped"], state.count, state.name or tostring(state.itemId)))
      else
        ns.Print(L["farm.hunt.noHunt"])
      end
      return
    end
    if text ~= "" then
      id, name = huntItem(text)
    end
    if id then
      ns.Store.set("settings.farmWindow", true)
      M.Hunt(id, name)
    elseif text == "" then
      ns.Print(L["farm.usage"])
    else
      ns.Print(name and L[name] or string.format(L["farm.huntNone"], text))
    end
  elseif word == "goal" then
    local n = tonumber(ns.U.trim(arg))
    if n == nil then
      ns.Print(L["farm.goal.usage"])
    elseif not ns.FarmHunt.SetGoal(n) then
      ns.Print(L["farm.hunt.noHunt"])
    elseif n >= 1 then
      ns.Print(string.format(L["farm.goal.set"], ns.FarmHuntLogic.Goal(n)))
    else
      ns.Print(L["farm.goal.cleared"])
    end
  elseif word == "overview" then
    ns.Emit("FG_FARM_OVERVIEW", cur, "session")
  elseif word == "probe" then
    M.Probe()
  else
    ns.Print(L["farm.usage"])
  end
end
