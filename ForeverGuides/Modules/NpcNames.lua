-- Names of instance bosses and instance rares in the client language (pure side: NpcNamesLogic.lua). After the
-- first world entry the creature tooltip API is asked for every npc id of Data.Instances and Data.InstanceRares in
-- small batches, ids without an answer are asked again after 30 and 120 seconds. Units the player targets, mouses
-- over or sees as nameplate inside an instance teach their name too. Queries run only on a non-English client: the English data names
-- already are what an English client shows, so it would cost a few hundred queries for nothing. Learning from units
-- runs on every client and costs one table write per new name.
-- Every client call is checked, an API the client lacks leaves the data name.
local _, ns = ...
local NN, RL = ns.NpcNamesLogic, ns.RareLogic

local M = {}
ns.NpcNames = M

local ids, idSet, queue, started

local function global(name)
  return rawget(_G, name)
end

local function secret(value)
  local fn = global("issecretvalue")
  return type(fn) == "function" and fn(value) == true
end

local function clientLocale()
  local fn = global("GetLocale")
  if type(fn) ~= "function" then
    return nil
  end
  local ok, value = pcall(fn)
  return ok and type(value) == "string" and value or nil
end

local function store()
  local db = ns.db
  if type(db) ~= "table" then
    return nil
  end
  if type(db.npcNames) ~= "table" then
    db.npcNames = {}
  end
  return db.npcNames
end

local function wanted()
  if not ids then
    ids, idSet = NN.Ids(ns.Data.Instances, ns.Data.InstanceRares, ns.InstanceRunLogic.CompanionIds())
  end
  return ids, idSet
end

-- The best name of an npc for the client language; nField is the data name table ({ en, de }) of the npc.
function M.Get(npcId, nField)
  return NN.Lookup(store(), clientLocale(), npcId, nField)
end

local function learn(npcId, name)
  local locale, names = clientLocale(), store()
  if locale and names and NN.Learn(names, locale, npcId, name) then
    ns.Emit("FG_NPCNAME_LEARNED", npcId, names[locale][npcId])
  end
end

local function queryOne(npcId)
  local api, link = global("C_TooltipInfo"), NN.Link(npcId)
  local fn = type(api) == "table" and api.GetHyperlink
  if type(fn) ~= "function" or not link then
    return
  end
  local ok, data = pcall(fn, link)
  if ok and not secret(data) then
    local name = NN.PickName(data, secret)
    if name then
      learn(npcId, name)
    end
  end
end

local function after(seconds, fn)
  local api = global("C_Timer")
  if type(api) == "table" and type(api.After) == "function" then
    api.After(seconds, function()
      ns.Safe("npcnames", fn)
    end)
  end
end

local step

local function retry()
  local delay = NN.RetryDelay(queue)
  -- Nothing unanswered: no timer to wait for.
  if delay and NN.Pending(queue, store(), clientLocale()) > 0 then
    after(delay, function()
      if NN.Requeue(queue, store(), clientLocale()) > 0 then
        step()
      end
    end)
  end
end

function step()
  for _, id in ipairs(NN.Take(queue, NN.BATCH_SIZE)) do
    queryOne(id)
  end
  if #queue.todo > 0 then
    after(NN.BATCH_DELAY, step)
  else
    -- Ids the client has not cached yet answer later; ask the missing ones again.
    retry()
  end
end

function M.Start()
  local locale = clientLocale()
  if started or not NN.NeedsQuery(locale) or not store() then
    return
  end
  started = true
  queue = NN.NewQueue((wanted()), store(), locale)
  if #queue.todo > 0 then
    step()
  end
end

local function inInstance()
  local fn = global("IsInInstance")
  if type(fn) ~= "function" then
    return false
  end
  local ok, value = pcall(fn)
  return ok and value == true
end

-- Only inside an instance: that is where its bosses and rares are, and plate events elsewhere stay free of
-- client calls.
local function onUnit(unit)
  if type(unit) ~= "string" or not inInstance() then
    return
  end
  local getGuid, getName = global("UnitGUID"), global("UnitName")
  if type(getGuid) ~= "function" or type(getName) ~= "function" then
    return
  end
  local okG, guid = pcall(getGuid, unit)
  if not okG or secret(guid) then
    return
  end
  local id = RL.NpcId(guid)
  local _, set = wanted()
  if not id or not set[id] then
    return
  end
  local okN, name = pcall(getName, unit)
  if okN and not secret(name) then
    learn(id, name)
  end
end

ns.On("PLAYER_ENTERING_WORLD", function()
  if not started then
    after(NN.START_DELAY, M.Start)
  end
end)
ns.On("PLAYER_TARGET_CHANGED", function()
  onUnit("target")
end)
ns.On("UPDATE_MOUSEOVER_UNIT", function()
  onUnit("mouseover")
end)
ns.On("NAME_PLATE_UNIT_ADDED", function(_, unit)
  onUnit(unit)
end)
