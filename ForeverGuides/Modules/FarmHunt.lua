-- Farm hunt: the items the player hunts, each with a goal and its own record. A hunt outlives the farm session: a
-- session Stop leaves it running, a hunt Stop ends only the hunt (it goes to the hunt history when it ran at least a
-- minute). A hunt counts the looted pieces of the item (loot chat lines, with or without a session), the kills of
-- the creatures that drop it (while a session counts kills) and the active seconds (the 5 s farm tick, only while no
-- session is paused). A character runs up to HL.CAP hunts; one of them has the focus: it gets the waypoint to the
-- nearest farm spot (unless the player has a waypoint of their own active, cleared on arrival), the map areas and the
-- row of the session window. The default focus is the hunt started last.
-- A hunt is "char" (stored with the character) or "global" (the definition is account-wide, the counts stay per
-- character and a character can switch it off for itself). Pure rules in Modules/FarmHuntLogic.lua.
--
-- API (ns.FarmHunt): State(id) the hunt (default: the focus) with its rates or nil, List() all hunts in list order
-- (each with id, scope, off, focus), Item() the item id of the focus or nil, Start(itemId, name, goal, scope) the
-- state or nil and "cap" | "item" (an item that is hunted already is focused, a goal given is set), SetGoal(n, id),
-- Stop(id) summary or nil, Focus(id), SetScope(id, "global"), SetEnabled(id, on) for global hunts,
-- DeleteGlobal(id), Import(shared) action and state (see HL.PlanImport), Ui(id) the saved window state of a hunt on
-- this character, Retarget() the next farm spot of the focus, History(), RemoveHistory(index), ZonesForItem(itemId)
-- the zones of an item (FarmAreasLogic.ZonesForItem, best rate first, empty for items without an open-world creature
-- source), OnLoot(itemId, n) and OnKill(npcId) (called by FarmSession), Tick().
-- Messages: FG_FARM_CHANGED (second argument: the session) after every change, FG_FARM_GOAL(state) once when the
-- goal of a hunt is reached.
local _, ns = ...
local L = ns.L
local HL = ns.FarmHuntLogic

local M = {}
ns.FarmHunt = M

-- Longest gap of the tick that still counts as played time (a reload or a freeze is no hunting).
local MAX_STEP = 15
local GOAL_SOUND = "UI_BNET_TOAST"

ns.AddLocale("enUS", {
  ["farm.hunt.dropped"] = "Hunted item %s: %d of %d.",
  ["farm.hunt.droppedNoGoal"] = "Hunted item %s: %d so far.",
  ["farm.hunt.goalReached"] = "Goal reached: %d of %s.",
  ["farm.hunt.arrived"] = "You are at the farm spot for %s.",
  ["farm.hunt.waypoint"] = "Waypoint set to the nearest farm spot for %s.",
  ["farm.hunt.waypointKept"] = "Your own waypoint stays, no hunt waypoint set.",
  ["farm.hunt.waypointNone"] = "No farm spot known for %s.",
  ["farm.hunt.stopped"] = "Hunt ended: %d of %s.",
  ["farm.hunt.noHunt"] = "No hunt running. Start one with /fg farm hunt <name>.",
  ["farm.hunt.cap"] = "A character can run %d hunts at once. End one first.",
  ["farm.hunt.focused"] = "Focus: %s.",
  ["farm.hunt.listHead"] = "Hunts (%d):",
  ["farm.hunt.listRow"] = "%s: %s%s",
  ["farm.hunt.global"] = " (all characters)",
  ["farm.hunt.off"] = " (off here)",
  ["farm.hunt.focusMark"] = " <- focus",
  ["farm.hunt.global.item"] = "%s is already hunted on all characters.",
  ["farm.goal.set"] = "Goal: %d.",
  ["farm.goal.cleared"] = "No goal.",
  ["farm.goal.usage"] = "/fg farm goal <number> (0 removes the goal)",
})
ns.AddLocale("deDE", {
  ["farm.hunt.dropped"] = "Gesuchtes Item %s: %d von %d.",
  ["farm.hunt.droppedNoGoal"] = "Gesuchtes Item %s: bisher %d.",
  ["farm.hunt.goalReached"] = "Ziel erreicht: %d von %s.",
  ["farm.hunt.arrived"] = "Du bist am Farmplatz für %s.",
  ["farm.hunt.waypoint"] = "Wegpunkt zum nächsten Farmplatz für %s gesetzt.",
  ["farm.hunt.waypointKept"] = "Dein eigener Wegpunkt bleibt, es wurde kein Jagd-Wegpunkt gesetzt.",
  ["farm.hunt.waypointNone"] = "Kein Farmplatz bekannt für %s.",
  ["farm.hunt.stopped"] = "Jagd beendet: %d von %s.",
  ["farm.hunt.noHunt"] = "Keine Jagd aktiv. Starte eine mit /fg farm hunt <Name>.",
  ["farm.hunt.cap"] = "Ein Charakter kann %d Jagden gleichzeitig führen. Beende zuerst eine.",
  ["farm.hunt.focused"] = "Fokus: %s.",
  ["farm.hunt.listHead"] = "Jagden (%d):",
  ["farm.hunt.listRow"] = "%s: %s%s",
  ["farm.hunt.global"] = " (alle Charaktere)",
  ["farm.hunt.off"] = " (hier aus)",
  ["farm.hunt.focusMark"] = " <- Fokus",
  ["farm.hunt.global.item"] = "%s wird schon auf allen Charakteren gejagt.",
  ["farm.goal.set"] = "Ziel: %d.",
  ["farm.goal.cleared"] = "Kein Ziel.",
  ["farm.goal.usage"] = "/fg farm goal <Zahl> (0 entfernt das Ziel)",
})

-- list: the hunts of this character in order (char hunts, then the global ones, switched-off ones included).
local list, focusId, history, ready = {}, nil, {}, false
-- The farm spot the waypoint points at (for the focus hunt), the id of the waypoint when this hunt created it (never
-- a waypoint of the player), whether the player arrived and the zones already used for "next spot".
local spot, wpId, onSite, tried = nil, nil, false, {}
local lastTick

-- Client access ---------------------------------------------------------------------------------------------

local function clock()
  local fn = rawget(_G, "GetTime")
  local ok, value = pcall(type(fn) == "function" and fn or error)
  return ok and type(value) == "number" and value or 0
end

local function wall()
  return ns.CharRoster.Now()
end

local function settings()
  return ns.db and ns.db.settings or {}
end

local function waypoints()
  return rawget(ns, "Waypoints")
end

local function focusHunt()
  return focusId and HL.Find(list, focusId) or nil
end

local function itemName(itemId)
  local h = HL.FindItem(list, itemId)
  return (h and h.name) or ns.ItemSourcesData.ItemName(itemId) or tostring(itemId)
end

-- Storage ---------------------------------------------------------------------------------------------------

local function box()
  local db = ns.charDB
  if type(db) ~= "table" then
    return nil
  end
  if type(db.farm) ~= "table" then
    db.farm = { session = {}, history = {}, window = {} }
  end
  return db.farm
end

-- Account-wide definitions of the global hunts (ns.db.farmHunts), created on first use.
local function definitions()
  if type(ns.db) ~= "table" then
    return {}
  end
  if type(ns.db.farmHunts) ~= "table" then
    ns.db.farmHunts = {}
  end
  return ns.db.farmHunts
end

local function upsertDefinition(h)
  local defs = definitions()
  for _, def in ipairs(defs) do
    if def.id == h.id then
      for key, value in pairs(HL.SaveDef(h)) do
        def[key] = value
      end
      def.goal = h.goal
      return
    end
  end
  defs[#defs + 1] = HL.SaveDef(h)
end

local function removeDefinition(id)
  local defs = definitions()
  for i = #defs, 1, -1 do
    if defs[i].id == id then
      table.remove(defs, i)
    end
  end
end

local function persist()
  local b = box()
  if not b then
    return
  end
  local chars, recs, off = {}, {}, {}
  for _, h in ipairs(list) do
    if h.scope == "global" then
      recs[h.id] = HL.SaveRec(h)
      off[h.id] = h.off and true or nil
      upsertDefinition(h)
    else
      chars[#chars + 1] = HL.Save(h)
    end
  end
  b.huntList, b.huntGlobal, b.huntOff, b.huntFocus = chars, recs, off, focusId
  b.hunt = nil
  local f = focusHunt()
  b.huntSpot = f and spot and { map = spot.map, x = spot.x, y = spot.y, id = wpId, onSite = onSite } or nil
  b.hunts = history
end

local function changed()
  persist()
  ns.Emit("FG_FARM_CHANGED", ns.FarmSession.Current())
end

-- The hunt record of an old save: the target of the saved session, counted from what that session looted.
local function migrate(b)
  local raw = b.session
  if type(raw) ~= "table" or type(raw.target) ~= "number" or raw.target <= 0 then
    return nil
  end
  local h = HL.New(raw.target, nil, nil, type(raw.startedAt) == "number" and raw.startedAt or nil)
  local looted = type(raw.items) == "table" and raw.items[raw.target]
  h.count = type(looted) == "number" and looted >= 0 and math.floor(looted) or 0
  raw.target = nil
  return h
end

local function ensure()
  if ready or type(ns.charDB) ~= "table" then
    return
  end
  ready = true
  local b = box()
  list = {}
  -- Before the list existed a character had one hunt: it becomes a hunt of the character with its counts.
  local legacy = b.huntList == nil and (HL.Load(b.hunt) or migrate(b)) or nil
  if legacy then
    legacy.id = "c1"
    HL.Insert(list, legacy)
  end
  for _, raw in ipairs(type(b.huntList) == "table" and b.huntList or {}) do
    local h = HL.Load(raw)
    if h then
      h.id = h.id or HL.NextId("c", list)
      HL.Insert(list, h)
    end
  end
  for _, def in ipairs(definitions()) do
    local h = HL.LoadGlobal(
      def,
      type(b.huntGlobal) == "table" and b.huntGlobal[def.id],
      type(b.huntOff) == "table" and b.huntOff[def.id]
    )
    if h then
      HL.Insert(list, h)
    end
  end
  focusId = HL.PickFocus(list, b.huntFocus)
  history = HL.LoadHistory(b.hunts)
  lastTick = clock()
  local saved = b.huntSpot
  if focusId and type(saved) == "table" and type(saved.map) == "number" and type(saved.x) == "number" then
    spot = { map = saved.map, x = saved.x, y = saved.y }
    wpId = type(saved.id) == "string" and saved.id or nil
    onSite = saved.onSite == true
  end
  -- Window state of hunts that are gone does not pile up.
  if type(b.huntWin) == "table" then
    for id in pairs(b.huntWin) do
      if not HL.Find(list, id) then
        b.huntWin[id] = nil
      end
    end
  end
  persist()
  -- Loads the session too, which announces the loaded state.
  ns.FarmSession.Current()
end

-- Waypoint --------------------------------------------------------------------------------------------------

-- Removes the waypoint this hunt created, when it still is the one it made.
local function removeOwn()
  local wp = waypoints()
  local own = wpId and wp and wp.Get(wpId)
  if own and spot and own.map == spot.map and own.x == spot.x and own.y == spot.y then
    wp.Remove(wpId, true)
  end
  wpId = nil
end

local function forget()
  removeOwn()
  spot, onSite, tried = nil, false, {}
end

-- Points the waypoint at the nearest farm spot of the focus hunt (retarget: the next zone). Returns true, or false
-- and the reason: "off", "busy" (a waypoint of the player is active), "nodata" or "none".
local function place(retarget)
  local wp = waypoints()
  local f = focusHunt()
  if not (f and wp) or settings().huntWaypoint == false then
    return false, "off"
  end
  local active = wp.Active()
  if active and active.id ~= wpId and not active.arrivedAt then
    return false, "busy"
  end
  local D = ns.ItemSourcesData
  if not D.Ensure() then
    return false, "nodata"
  end
  local map, x, y = wp.PlayerPosition()
  local here = map and { map = map, x = x, y = y } or nil
  local zones = HL.Spots(D, f.itemId, here, retarget and tried or nil)
  if #zones == 0 and #tried > 0 then
    tried = {}
    zones = HL.Spots(D, f.itemId, here)
  end
  local zone = zones[1]
  if not zone then
    return false, "none"
  end
  removeOwn()
  local point, status = wp.Set({ map = zone.spot.map, x = zone.spot.x, y = zone.spot.y, title = itemName(f.itemId) })
  if not point then
    return false, "none"
  end
  -- A spot that already was a waypoint of the player is guided to but never removed by the hunt.
  wpId = status == "added" and point.id or nil
  spot, onSite = zone.spot, false
  tried[#tried + 1] = zone.map
  return true
end

local function announceWaypoint(ok, reason)
  local f = focusHunt()
  if not f then
    return
  end
  if ok then
    ns.Notify(string.format(L["farm.hunt.waypoint"], itemName(f.itemId)), "success")
  elseif reason == "busy" then
    ns.Notify(L["farm.hunt.waypointKept"], "info")
  elseif reason == "none" then
    ns.Notify(string.format(L["farm.hunt.waypointNone"], itemName(f.itemId)), "info")
  end
end

-- Control ---------------------------------------------------------------------------------------------------

-- A hunt with its rates. A copy: the caller cannot change the record.
local function view(h)
  local p = HL.Progress(h)
  local isFocus = h.id == focusId
  return {
    id = h.id,
    scope = h.scope,
    off = h.off == true,
    focus = isFocus,
    owner = h.owner,
    itemId = h.itemId,
    name = h.name,
    goal = h.goal,
    count = h.count,
    kills = h.kills,
    active = h.active,
    startedAt = h.startedAt,
    fraction = p.fraction,
    done = p.done,
    perHour = HL.PerHour(h),
    observed = HL.Observed(h),
    spot = isFocus and spot and { map = spot.map, x = spot.x, y = spot.y } or nil,
    onSite = isFocus and onSite or false,
  }
end

-- The hunt `id` (default: the focus) with its rates, or nil.
function M.State(id)
  ensure()
  local h = id and HL.Find(list, id) or (not id and focusHunt()) or nil
  return h and view(h) or nil
end

-- Every hunt of this character in list order, those switched off included.
function M.List()
  ensure()
  local out = {}
  for i, h in ipairs(list) do
    out[i] = view(h)
  end
  return out
end

function M.Item()
  ensure()
  local f = focusHunt()
  return f and f.itemId or nil
end

-- Window state of a hunt on this character: { shown, locked, point, rel, x, y }, created on first use. Nil for an
-- unknown hunt.
function M.Ui(id)
  ensure()
  local b = box()
  if not (b and HL.Find(list, id)) then
    return nil
  end
  if type(b.huntWin) ~= "table" then
    b.huntWin = {}
  end
  if type(b.huntWin[id]) ~= "table" then
    b.huntWin[id] = {}
  end
  return b.huntWin[id]
end

-- Moves the focus after the focused hunt left: the hunt started last, with a waypoint for it.
local function refocus()
  forget()
  focusId = HL.PickFocus(list)
  if focusId then
    place(false)
  end
end

-- Ends a hunt: history line (when it ran a minute), then a char hunt is gone and a global one is switched off here
-- with a fresh record.
local function finish(h)
  local summary = HL.PushHistory(history, h, wall())
  if h.scope == "global" then
    h.count, h.kills, h.active, h.reached, h.startedAt, h.off = 0, 0, 0, false, nil, true
  else
    for i, other in ipairs(list) do
      if other == h then
        table.remove(list, i)
        break
      end
    end
    local b = box()
    if b and type(b.huntWin) == "table" then
      b.huntWin[h.id] = nil
    end
  end
  if h.id == focusId then
    refocus()
  end
  return summary
end

local function setFocus(id)
  forget()
  focusId = id
  announceWaypoint(place(false))
end

-- Hunts an item (scope "char", default, or "global"). An item that is hunted already is focused and switched on
-- again when needed; its count stays, a goal given is set. Returns the state, or nil and "item" | "cap".
function M.Start(itemId, name, goal, scope)
  ensure()
  if type(itemId) ~= "number" or itemId <= 0 then
    return nil, "item"
  end
  local plan, h = HL.PlanStart(list, itemId)
  if plan == "cap" then
    ns.Notify(string.format(L["farm.hunt.cap"], HL.CAP), "warning")
    return nil, "cap"
  end
  if plan == "exists" then
    if goal then
      HL.SetGoal(h, goal)
    end
    h.off = nil
  else
    h = HL.New(itemId, name or ns.ItemSourcesData.ItemName(itemId), goal, wall())
    h.scope = scope == "global" and "global" or "char"
    h.id = h.scope == "global" and HL.NextId("g", list, definitions()) or HL.NextId("c", list)
    if h.scope == "global" then
      h.owner = ns.CharRoster.CurrentKey()
    end
    HL.Insert(list, h)
  end
  lastTick = clock()
  ns.FarmSession.EnsureTicker()
  if focusId ~= h.id then
    setFocus(h.id)
  end
  changed()
  return view(h)
end

-- Sets the goal (nil or 0 removes it) of a hunt (default: the focus). False without a hunt.
function M.SetGoal(n, id)
  ensure()
  local h = id and HL.Find(list, id) or focusHunt()
  if not h then
    return false
  end
  HL.SetGoal(h, n)
  changed()
  return true
end

-- Ends a hunt (default: the focus); returns its history line, nil without a hunt or when it ran under a minute.
function M.Stop(id)
  ensure()
  local h = id and HL.Find(list, id) or focusHunt()
  if not h or h.off then
    return nil
  end
  local summary = finish(h)
  changed()
  return summary
end

-- Gives the focus (waypoint, map areas, session row) to a hunt that runs. False for an unknown or switched-off hunt.
function M.Focus(id)
  ensure()
  local h = HL.Find(list, id)
  if not h or h.off then
    return false
  end
  if focusId ~= id then
    setFocus(id)
    changed()
  elseif not spot then
    announceWaypoint(place(false))
    changed()
  end
  return true
end

-- A hunt of this character becomes global (all characters), its counts stay with this character. Returns true, or
-- false and "item" (another global hunt has the item) | "unknown" | "scope".
function M.SetScope(id, scope)
  ensure()
  local h = HL.Find(list, id)
  if not h then
    return false, "unknown"
  end
  if scope ~= "global" or h.scope ~= "char" then
    return false, "scope"
  end
  for _, def in ipairs(definitions()) do
    if def.itemId == h.itemId then
      ns.Notify(string.format(L["farm.hunt.global.item"], itemName(h.itemId)), "warning")
      return false, "item"
    end
  end
  local oldId = h.id
  h.scope, h.id, h.owner = "global", HL.NextId("g", list, definitions()), ns.CharRoster.CurrentKey()
  local b = box()
  if b and type(b.huntWin) == "table" then
    b.huntWin[h.id], b.huntWin[oldId] = b.huntWin[oldId], nil
  end
  if focusId == oldId then
    focusId = h.id
  end
  changed()
  return true
end

-- Switches a global hunt on or off for this character; off keeps the counts. False for another kind of hunt or when
-- switching on would pass the cap.
function M.SetEnabled(id, on)
  ensure()
  local h = HL.Find(list, id)
  if not h or h.scope ~= "global" then
    return false
  end
  if on == not h.off then
    return true
  end
  if on then
    if HL.ActiveCount(list) >= HL.CAP then
      ns.Notify(string.format(L["farm.hunt.cap"], HL.CAP), "warning")
      return false
    end
    h.off = nil
    if not focusId then
      setFocus(h.id)
    end
  else
    h.off = true
    if focusId == h.id then
      refocus()
    end
  end
  changed()
  return true
end

-- Removes a global hunt for every character (on the others it is gone after their next login).
function M.DeleteGlobal(id)
  ensure()
  local h = HL.Find(list, id)
  if not h or h.scope ~= "global" then
    return false
  end
  if not h.off then
    HL.PushHistory(history, h, wall())
  end
  for i, other in ipairs(list) do
    if other == h then
      table.remove(list, i)
      break
    end
  end
  removeDefinition(id)
  local b = box()
  if b and type(b.huntWin) == "table" then
    b.huntWin[id] = nil
  end
  if focusId == id then
    refocus()
  end
  changed()
  return true
end

-- A shared hunt (HL.Unpack result) on this character: a new char hunt, a higher goal for a hunted item, or the focus
-- on it. Returns the action ("add" | "goal" | "goalAll" | "enable" | "exists" | "cap") and the state of the hunt (nil for "cap" of a new
-- item).
function M.Import(shared)
  ensure()
  local plan, h = HL.PlanImport(list, shared)
  if plan == "cap" then
    ns.Notify(string.format(L["farm.hunt.cap"], HL.CAP), "warning")
    return plan, h and view(h) or nil
  end
  local raises = plan == "add" or plan == "goal" or plan == "goalAll"
  local state =
    M.Start(shared.itemId, ns.ItemSourcesData.ItemName(shared.itemId) or shared.name, raises and shared.goal or nil)
  return plan, state
end

-- The waypoint to the next zone with the item of the focus. Returns true or false and the reason (see place).
function M.Retarget()
  ensure()
  if not focusHunt() then
    return false, "off"
  end
  local ok, reason = place(true)
  announceWaypoint(ok, reason)
  if ok then
    changed()
  end
  return ok, reason
end

function M.History()
  ensure()
  return history
end

function M.RemoveHistory(index)
  ensure()
  if type(index) ~= "number" or not history[index] then
    return false
  end
  table.remove(history, index)
  changed()
  return true
end

-- The zones of an item for the zone list, nearest to the player's map first by rate order (see
-- FarmAreasLogic.ZonesForItem); empty without data or for an item no open-world creature drops.
function M.ZonesForItem(itemId)
  local D = ns.ItemSourcesData
  if type(itemId) ~= "number" or not D.Ensure() then
    return {}
  end
  local map, x, y
  if waypoints() then
    map, x, y = waypoints().PlayerPosition()
  end
  return ns.FarmAreasLogic.ZonesForItem(D, itemId, map and { map = map, x = x, y = y } or nil)
end

-- Counting --------------------------------------------------------------------------------------------------

local function notice(text)
  if settings().huntNotify ~= false then
    ns.Notify.chat(text)
  end
end

local function playGoalSound()
  local alerts = rawget(ns, "Alerts")
  if alerts and settings().huntNotify ~= false then
    alerts.PlaySound(GOAL_SOUND, alerts.Channel())
  end
end

-- Looted pieces of any item; only hunted ones count (a hunt switched off on this character does not).
function M.OnLoot(itemId, n)
  ensure()
  local h = HL.FindItem(list, itemId)
  if not h or h.off then
    return
  end
  local reached = HL.AddDrop(h, n)
  local name = itemName(itemId)
  if h.goal then
    notice(string.format(L["farm.hunt.dropped"], name, h.count, h.goal))
  else
    notice(string.format(L["farm.hunt.droppedNoGoal"], name, h.count))
  end
  if reached then
    notice(string.format(L["farm.hunt.goalReached"], h.count, name))
    playGoalSound()
    ns.Emit("FG_FARM_GOAL", view(h))
    if settings().huntAutoStop == true then
      finish(h)
    end
  end
  changed()
end

-- A kill of a creature (by npc id): counts for every hunt of an item that creature drops.
function M.OnKill(npcId)
  ensure()
  if type(npcId) ~= "number" or HL.ActiveCount(list) == 0 then
    return
  end
  local D = ns.ItemSourcesData
  if not D.Ensure() then
    return
  end
  local any = false
  for _, h in ipairs(list) do
    if not h.off then
      for _, source in ipairs(D.Sources(h.itemId)) do
        if source.kind == "mob" and source.id == npcId then
          HL.AddKill(h)
          any = true
          break
        end
      end
    end
  end
  if any then
    changed()
  end
end

-- Every 5 s: active time of every running hunt while no session is paused, arrival at the farm spot of the focus.
function M.Tick()
  ensure()
  if HL.ActiveCount(list) == 0 then
    return
  end
  local now = clock()
  local step = lastTick and now - lastTick or 0
  lastTick = now
  local session = ns.FarmSession.Current()
  local dirty, announce = false, false
  if step > 0 and step <= MAX_STEP and (not session or session.clock.running) then
    for _, h in ipairs(list) do
      if not h.off then
        HL.AddActive(h, step)
      end
    end
    dirty = true
  end
  local f = focusHunt()
  local wp = waypoints()
  if f and spot and wp and not onSite then
    local active = wp.Active()
    if wpId and active and active.id ~= wpId then
      -- The player picked another waypoint: the hunt stops guiding.
      forget()
      dirty, announce = true, true
    elseif HL.Arrived(wp.Distance(spot)) then
      removeOwn()
      onSite = true
      ns.Notify(string.format(L["farm.hunt.arrived"], itemName(f.itemId)), "success")
      dirty, announce = true, true
    end
  end
  if announce then
    changed()
  elseif dirty then
    persist()
  end
end

ns.On("FG_FARM_TICK", function()
  ns.Safe("farm-hunt-tick", M.Tick)
end)
ns.On("PLAYER_LOGIN", ensure)
