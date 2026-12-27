-- Run of a party or raid instance: connects InstanceRunLogic to the client. The clock starts with the first
-- pull or kill inside. Kills come from the events the client delivers to add-ons (PARTY_KILL, UNIT_DIED, the
-- hostile death chat line read with the client's own format strings), from dead units in sight and from looted
-- boss corpses (FG_LOOT_SOURCE); the combat log is not available. XP comes from the XP chat lines, money from
-- PLAYER_MONEY, looted items from our own loot chat lines (run.loot, item id to count), the end from the instance reset message. Reset signals (each one optional): the system message
-- (any instance name, mapped to our runs tolerantly), the ResetInstances call, a new copy (zone uid of a creature
-- GUID), a boss marked dead that is seen alive again (a leader reset is not reported to members) and the manual
-- restart of the window. Runs live in ns.charDB.instanceRuns and survive a
-- reload; FG_INSTRUN_CHANGED(run) follows every change. Every client call is guarded, a secret value is not read.
local _, ns = ...

local IR, XL, WG = ns.InstanceRunLogic, ns.XpLogic, ns.InstanceWingLogic

local M = {}
ns.InstanceRun = M

local current, roster = nil, {}
local lastMoney, xpParsers, deathPatterns, resetPattern
local unmappedAt, matchedAt, stale
local lastStart -- { run, resumed } of the latest start, read by the entry check

local function global(name)
  return rawget(_G, name)
end

local function secret(value)
  local fn = global("issecretvalue")
  return type(fn) == "function" and fn(value) == true
end

-- First result of a guarded client call, nil on an error or a secret value.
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

local function text(value)
  return type(value) == "string" and not secret(value) and value or nil
end

local function now()
  return ns.CharRoster.Now()
end

local function runs()
  local db = ns.charDB
  if type(db) ~= "table" then
    return nil
  end
  if type(db.instanceRuns) ~= "table" then
    db.instanceRuns = {}
  end
  return db.instanceRuns
end

local function nameOf(npc, data)
  return ns.NpcNames and ns.NpcNames.Get(npc, data) or nil
end

local function emit(run)
  ns.Emit("FG_INSTRUN_CHANGED", run)
end

-- Where the player is: instance id and client name of the party or raid instance, nil elsewhere.
local function place()
  local inside, kind = false, nil
  local fn = global("IsInInstance")
  if type(fn) == "function" then
    local ok, a, b = pcall(fn)
    inside, kind = ok and a == true, ok and b or nil
  end
  if not inside or (kind ~= "party" and kind ~= "raid") then
    return nil
  end
  local info = global("GetInstanceInfo")
  if type(info) ~= "function" then
    return nil
  end
  local r = { pcall(info) }
  local id = r[1] and r[9]
  if type(id) ~= "number" or secret(id) then
    return nil
  end
  return id, text(r[2])
end

local function empty(run)
  return not (
    run.started
    or next(run.killed)
    or next(run.seen)
    or (run.xp or 0) > 0
    or (run.money or 0) > 0
    or next(run.loot or {})
  )
end

local function leave()
  local run = current
  if not run then
    return
  end
  current = nil
  IR.Touch(run, now())
  if empty(run) then
    local list = runs() or {}
    for i = #list, 1, -1 do
      if list[i] == run then
        table.remove(list, i)
      end
    end
  end
  emit(run)
end

local function start(id, name, copy)
  local list, t = runs(), now()
  if not list then
    return
  end
  roster = IR.Roster(id, call("UnitFactionGroup", "player"))
  if #roster == 0 then
    return
  end
  local run = IR.Resume(list, id, copy, t)
  if run and stale(run, t) then
    run.closed = true
    run = nil
  end
  local resumed = run ~= nil
  if not run then
    run = IR.NewRun(id, t, name, copy)
    list[#list + 1] = run
    IR.Trim(list)
  end
  IR.Touch(run, t)
  current = run
  lastStart = { run = run, resumed = resumed }
  emit(run)
end

-- Looks at the position of the player and starts, continues or ends the run to match.
function M.Refresh()
  local id, name = place()
  if current and current.instanceId == id then
    return
  end
  leave()
  if id then
    start(id, name)
  end
end

function M.Current()
  return current
end

-- Closes the current run (it stays in the history) and starts a fresh one of the same instance: timer, XP, gold
-- and kills begin at zero. Data only, no secure frame is touched.
function M.Restart(copy)
  local run = current
  if not run then
    return false
  end
  run.closed = true
  local id, name = run.instanceId, run.name
  leave()
  start(id, name, copy)
  return true
end

function M.Roster()
  return roster
end

-- The copy of the instance comes with the first creature GUID. A run of another copy was reset behind our
-- back, so the creature starts a new run.
local function copySeen(map, copy)
  if not current or map ~= current.instanceId or type(copy) ~= "number" or copy <= 0 then
    return false
  end
  if current.copy == nil then
    current.copy = copy
    return true
  end
  if current.copy ~= copy then
    return M.Restart(copy)
  end
  return false
end

local function kill(key)
  if not current then
    return false
  end
  local t = now()
  local done = IR.Kill(current, roster, key, t, nameOf)
  if #done > 0 then
    IR.Touch(current, t)
    return true
  end
  return false
end

-- A creature GUID in sight or dead. dead: the unit is known to be dead, alive: known to be alive.
local function creature(guid, dead, alive)
  guid = text(guid)
  local npc, map, copy = IR.ParseGuid(guid)
  if not (current and npc) then
    return
  end
  if alive and map == current.instanceId and IR.Revived(current, roster, npc, now(), nameOf) then
    M.Restart(type(copy) == "number" and copy > 0 and copy or nil)
    if not current then
      return
    end
  end
  local changed = copySeen(map, copy)
  if IR.Seen(current, roster, npc, now()) then
    changed = true
  end
  if WG.Detect(current, WG.FromNpc(current.instanceId, npc), "npc") then
    changed = true
  end
  if dead and kill(npc) then
    changed = true
  end
  if changed then
    emit(current)
  end
end

local function unit(unitId)
  if not current or type(unitId) ~= "string" then
    return
  end
  local guid = call("UnitGUID", unitId)
  local state = call("UnitIsDead", unitId)
  if text(guid) then
    creature(guid, state == true, state == false)
    return
  end
  -- Secret GUID: the client name still shows a killed boss that stands there alive.
  local name = text(call("UnitName", unitId))
  if
    name
    and state == false
    and call("UnitIsPlayer", unitId) ~= true
    and IR.Revived(current, roster, name, now(), nameOf)
  then
    M.Restart()
  end
end

-- Kill events -------------------------------------------------------------------------------------------------

-- The victim is the last creature GUID of the event (PARTY_KILL lists killer, then victim).
local function onKillEvent(_, ...)
  if not current then
    return
  end
  local victim
  for i = 1, select("#", ...) do
    local guid = text((select(i, ...)))
    if guid and IR.ParseGuid(guid) then
      victim = guid
    end
  end
  if victim then
    creature(victim, true)
  end
end

local DEATH_STRINGS = { "UNITDIESOTHER", "PARTYKILLOTHER", "SELFKILLOTHER" }

-- The patterns of the death lines in the client language: { pattern, capture of the victim }.
local function deathLines()
  if not deathPatterns then
    deathPatterns = {}
    for _, key in ipairs(DEATH_STRINGS) do
      local pattern, args = XL.FormatPattern(global(key))
      if pattern then
        for at, arg in ipairs(args) do
          if arg == 1 then
            deathPatterns[#deathPatterns + 1] = { pattern = pattern, at = at }
          end
        end
      end
    end
  end
  return deathPatterns
end

ns.On("PARTY_KILL", onKillEvent)
ns.On("UNIT_DIED", onKillEvent)

ns.On("CHAT_MSG_COMBAT_HOSTILE_DEATH", function(_, line)
  line = text(line)
  if not (current and line) then
    return
  end
  for _, p in ipairs(deathLines()) do
    local found = { line:match(p.pattern) }
    if found[1] ~= nil then
      if kill(found[p.at]) then
        emit(current)
      end
      return
    end
  end
end)

ns.On("FG_LOOT_SOURCE", function(_, instanceId, npcId, name)
  if current and instanceId == current.instanceId and kill(type(npcId) == "number" and npcId or name) then
    emit(current)
  end
end)

ns.On("NAME_PLATE_UNIT_ADDED", function(_, unitId)
  unit(unitId)
end)
ns.On("PLAYER_TARGET_CHANGED", function()
  unit("target")
end)
ns.On("UPDATE_MOUSEOVER_UNIT", function()
  unit("mouseover")
end)

-- Clock, XP, money, reset ---------------------------------------------------------------------------------------

ns.On("PLAYER_REGEN_DISABLED", function()
  if current and IR.Pull(current, now()) then
    IR.Touch(current, now())
    emit(current)
  end
end)

ns.On("CHAT_MSG_COMBAT_XP_GAIN", function(_, line)
  line = text(line)
  if not (current and line) then
    return
  end
  xpParsers = xpParsers or XL.ChatParsers(global)
  local gain = XL.ParseGain(xpParsers, line)
  if gain and gain.kind == "kill" and IR.AddXp(current, gain.xp) then
    IR.Touch(current, now())
    emit(current)
  end
end)

ns.On("PLAYER_MONEY", function()
  local money = call("GetMoney")
  if type(money) ~= "number" then
    return
  end
  local before = lastMoney
  lastMoney = money
  if current and before and IR.AddMoney(current, money - before) then
    IR.Touch(current, now())
    emit(current)
  end
end)

-- Loot ------------------------------------------------------------------------------------------------------------

ns.On("CHAT_MSG_LOOT", function(_, line)
  line = text(line)
  if not (current and line) then
    return
  end
  local id, count = ns.LootLine.Item(line)
  if id and IR.AddItem(current, id, count) then
    IR.Touch(current, now())
    emit(current)
  end
end)

-- Quality and vendor price of an item from the client cache; nil until it is cached (a load is requested, the
-- window repaints on GET_ITEM_INFO_RECEIVED).
function M.ItemValue(itemId)
  local api = global("C_Item")
  local fn = type(api) == "table" and api.GetItemInfo or global("GetItemInfo")
  if type(fn) == "function" then
    local r = { pcall(fn, itemId) }
    local quality, price = r[4], r[12]
    if r[1] and type(quality) == "number" and type(price) == "number" and not secret(quality) and not secret(price) then
      return quality, price
    end
  end
  local load = type(api) == "table" and api.RequestLoadItemDataByID
  if type(load) == "function" then
    pcall(load, itemId)
  end
end

-- Reset signals ---------------------------------------------------------------------------------------------

-- Other names of the instance of a run: the zone text of the client and the data names.
local function namesOf(run)
  local out = { text(call("GetRealZoneText", run.instanceId)) }
  local _, inst = ns.PinLogic.BossList(run.instanceId)
  local n = type(inst) == "table" and inst.n
  if type(n) == "table" then
    out[#out + 1], out[#out + 2] = n.en, n.de
  end
  return out
end

-- True when the name is one of ours: a run (open or not) or an instance of the data.
local function known(list, name)
  for _, run in ipairs(list) do
    if IR.Matches(run, name, namesOf) then
      return true
    end
  end
  local want = IR.NameKey(name)
  for _, inst in ipairs(ns.Data.Instances or {}) do
    local n = type(inst.n) == "table" and inst.n or {}
    if IR.NameKey(n.en) == want or IR.NameKey(n.de) == want then
      return true
    end
  end
  return false
end

-- After a reset the current run may be a closed one (a message named the instance the player stands in).
local function afterReset()
  if current and current.closed then
    current = nil
    M.Refresh()
  end
  emit(nil)
end

-- A reset message names something we cannot map: the run that comes back next is closed, unless a message of the
-- same burst closed a run by name. Without a timer this is decided at the next start.
local UNMAPPED_TTL = 10 * 60

function stale(run, t)
  if not unmappedAt then
    return false
  end
  local fresh = t - unmappedAt <= UNMAPPED_TTL and not (matchedAt and matchedAt >= unmappedAt - 5)
  unmappedAt = nil
  return fresh and run ~= nil
end

ns.On("CHAT_MSG_SYSTEM", function(_, line)
  line = text(line)
  local list = line and runs()
  if not list then
    return
  end
  resetPattern = resetPattern or ns.InstanceResetLogic.Pattern(global("INSTANCE_RESET_SUCCESS")) or false
  local found = resetPattern and line:match(resetPattern)
  if not found then
    return
  end
  local name = ns.InstanceResetLogic.CleanName(found)
  if not name then
    return
  end
  if IR.Reset(list, name, namesOf) > 0 then
    matchedAt = now()
    afterReset()
  elseif not known(list, name) then
    unmappedAt = unmappedAt or now()
  end
end)

-- A call of ResetInstances (hooked once by InstanceReset, which collects the answer of the game): as the group
-- leader or alone the runs of the instances the player is not inside end with it, unless the game names a failure.
ns.On("FG_INSTANCES_RESET_CALL", function(_, batch)
  local list = runs()
  if
    not list
    or type(batch) ~= "table"
    or (call("IsInGroup") == true and call("UnitIsGroupLeader", "player") == false)
  then
    return
  end
  local failed = batch.failed or {}
  if #failed > 0 and #(batch.done or {}) == 0 then
    return
  end
  local inside = place()
  local closed = IR.ResetOutside(list, inside, function(run)
    for _, name in ipairs(failed) do
      if IR.Matches(run, name, namesOf) then
        return true
      end
    end
    return false
  end)
  if closed > 0 then
    afterReset()
  end
end)

-- A real entry resumes a run the player left; FG_INSTRUN_ENTERED lets the reset question look at it. A reload or
-- a reconnect inside the instance is no entry.
local function entered(_, initialLogin, reloadingUi)
  lastMoney = call("GetMoney") or lastMoney
  lastStart = nil
  M.Refresh()
  if lastStart and lastStart.resumed and initialLogin ~= true and reloadingUi ~= true then
    ns.Emit("FG_INSTRUN_ENTERED", lastStart.run)
  end
end

ns.On("PLAYER_ENTERING_WORLD", entered)
ns.On("ZONE_CHANGED_NEW_AREA", M.Refresh)

-- Wing of the run ---------------------------------------------------------------------------------------------

-- The zone texts the client gives: { source, text } in the order of trust. Secret or missing texts are left out.
local function zoneTexts()
  local out = {}
  for _, row in ipairs({ { "subzone", "GetSubZoneText" }, { "minimap", "GetMinimapZoneText" } }) do
    local value = text(call(row[2]))
    if value and value ~= "" then
      out[#out + 1] = { row[1], value }
    end
  end
  return out
end

-- Reads the zone texts and keeps the wing they name; an unknown text leaves the wing as it is (sticky).
local function detectWing()
  if not current then
    return
  end
  for _, z in ipairs(zoneTexts()) do
    local index = WG.FromText(current.instanceId, z[2])
    if index then
      if WG.Detect(current, index, z[1]) then
        emit(current)
      end
      return
    end
  end
end

for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
  ns.On(event, detectWing)
end

local function wingName(run, index)
  local wing = WG.List(run.instanceId)[index]
  return wing and (ns.T(wing.inst.n) or wing.en) or tostring(index)
end

-- /fg instrun check: what the detection sees right now.
local function check()
  local L = ns.L
  local id, name = place()
  ns.Print(string.format(L["instrun.check.instance"], tostring(id), tostring(name)))
  for _, z in ipairs(zoneTexts()) do
    ns.Print(string.format(L["instrun.check.zone"], z[1], z[2], tostring(WG.FromText(id, z[2]))))
  end
  local run = current
  if not run then
    ns.Print(L["instrun.check.norun"])
    return
  end
  local active = WG.Active(run)
  ns.Print(
    string.format(
      L["instrun.check.wing"],
      active and wingName(run, active) or L["instrun.check.none"],
      run.wingManual and L["instrun.check.manual"] or run.wingSource or "-",
      #WG.List(run.instanceId)
    )
  )
end

-- /fg instrun [check | wing <name | number | auto>]
function M.Slash(rest)
  local L = ns.L
  rest = type(rest) == "string" and rest or ""
  local cut = rest:find("%s")
  local word, arg = (cut and rest:sub(1, cut - 1) or rest):lower(), cut and rest:sub(cut + 1) or ""
  if word == "wing" or word == "fluegel" then
    local run = current
    if not run or #WG.List(run.instanceId) == 0 then
      ns.Print(L["instrun.wing.none"])
      return
    end
    local index = WG.Parse(run.instanceId, arg)
    if index == nil then
      ns.Print(L["instrun.wing.unknown"])
      return
    end
    if WG.Choose(run, index or nil) then
      emit(run)
    end
    ns.Print(index and string.format(L["instrun.wing.set"], wingName(run, index)) or L["instrun.wing.auto"])
    return
  end
  check()
end

ns.AddLocale("enUS", {
  ["instrun.check.instance"] = "Instance progress: instance id %s, client name %s.",
  ["instrun.check.zone"] = 'Zone text (%s): "%s", wing index %s.',
  ["instrun.check.norun"] = "No run is active.",
  ["instrun.check.wing"] = "Wing: %s (source: %s, wings in this instance: %d).",
  ["instrun.check.none"] = "unknown, all wings shown",
  ["instrun.check.manual"] = "manual",
  ["instrun.wing.none"] = "This instance has no wings or no run is active.",
  ["instrun.wing.unknown"] = "Unknown wing. Use a number, the wing name or auto.",
  ["instrun.wing.set"] = "Wing set by hand: %s.",
  ["instrun.wing.auto"] = "Wing detection is automatic again.",
})
ns.AddLocale("deDE", {
  ["instrun.check.instance"] = "Instanzfortschritt: Instanz-ID %s, Clientname %s.",
  ["instrun.check.zone"] = 'Zonentext (%s): "%s", Flügelindex %s.',
  ["instrun.check.norun"] = "Kein Durchlauf aktiv.",
  ["instrun.check.wing"] = "Flügel: %s (Quelle: %s, Flügel in dieser Instanz: %d).",
  ["instrun.check.none"] = "unbekannt, alle Flügel sichtbar",
  ["instrun.check.manual"] = "manuell",
  ["instrun.wing.none"] = "Diese Instanz hat keine Flügel oder es läuft kein Durchlauf.",
  ["instrun.wing.unknown"] = "Unbekannter Flügel. Nutze eine Zahl, den Flügelnamen oder auto.",
  ["instrun.wing.set"] = "Flügel von Hand gesetzt: %s.",
  ["instrun.wing.auto"] = "Die Flügelerkennung ist wieder automatisch.",
})
