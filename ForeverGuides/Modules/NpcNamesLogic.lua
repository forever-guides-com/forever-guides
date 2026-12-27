-- Names of NPCs in the language of the client, as pure logic (no client calls; Modules/NpcNames.lua connects it).
-- The data carries English and sometimes German names, the client knows every name in its own language. A name
-- is learned from a creature tooltip query or a unit the player sees and stored per client locale, account wide:
-- store[locale][npcId] = name. Lookup order: learned name, data name of the locale, English data name.
local _, ns = ...

local NN = {}
ns.NpcNamesLogic = NN

-- Seconds after the first world entry before the queries start, between two batches, and the pauses before the
-- retries of the ids that stayed unanswered (the client fills its creature cache asynchronously).
NN.START_DELAY = 10
NN.BATCH_DELAY = 0.25
NN.BATCH_SIZE = 20
NN.RETRY = { 30, 120 }
-- Names kept per locale and the longest accepted name.
NN.MAX_PER_LOCALE = 2000
NN.MAX_NAME = 80

-- Client locales whose names the data already has.
local ENGLISH = { enUS = true, enGB = true }

function NN.NeedsQuery(locale)
  return type(locale) == "string" and locale ~= "" and not ENGLISH[locale]
end

-- The field of a data name table ({ en, de }) a client locale reads.
function NN.Field(locale)
  return locale == "deDE" and "de" or "en"
end

local function validId(id)
  return type(id) == "number" and id > 0 and id == math.floor(id)
end

-- Hyperlink of a creature by npc id; the tooltip API resolves the name from the creature cache.
function NN.Link(npcId)
  if not validId(npcId) then
    return nil
  end
  return string.format("unit:Creature-0-0-0-0-%d-0000000000", npcId)
end

-- Texts the tooltip shows while the creature is not cached yet, in the language of the client.
local PLACEHOLDER_GLOBALS = { "RETRIEVING_DATA", "RETRIEVING_ITEM_INFO", "UNKNOWN" }

function NN.IsPlaceholder(name)
  if name == "?" then
    return true
  end
  for _, key in ipairs(PLACEHOLDER_GLOBALS) do
    if rawget(_G, key) == name then
      return true
    end
  end
  return false
end

local function clean(name)
  if type(name) ~= "string" then
    return nil
  end
  name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$")
  if name == "" or #name > NN.MAX_NAME or NN.IsPlaceholder(name) then
    return nil
  end
  return name
end

-- The name from the tooltip data: the first line with readable text. isSecret (optional) is the client's
-- issecretvalue; a secret line is never touched.
function NN.PickName(data, isSecret)
  local lines = type(data) == "table" and data.lines
  if type(lines) ~= "table" then
    return nil
  end
  for _, line in ipairs(lines) do
    local text = type(line) == "table" and line.leftText
    if text ~= nil then
      return not (isSecret and isSecret(text)) and clean(text) or nil
    end
  end
end

-- Ids ----------------------------------------------------------------------------------------------------------

-- The npc ids of all instance bosses (Data.Instances), instance rares (Data.InstanceRares) and the extra ids
-- (companion creatures of bosses): ordered list without duplicates and the set of them.
function NN.Ids(instances, rares, extra)
  local list, set = {}, {}
  local function add(id)
    if validId(id) and not set[id] then
      set[id] = true
      list[#list + 1] = id
    end
  end
  for _, inst in ipairs(instances or {}) do
    for _, boss in ipairs(inst.bo or {}) do
      add(boss.npc)
    end
  end
  local keys = {}
  for key in pairs(rares or {}) do
    keys[#keys + 1] = key
  end
  table.sort(keys)
  for _, key in ipairs(keys) do
    for _, rare in ipairs(rares[key]) do
      add(rare.npc)
    end
  end
  for _, id in ipairs(extra or {}) do
    add(id)
  end
  return list, set
end

-- Queue ---------------------------------------------------------------------------------------------------------

-- A queue over the ids that have no learned name yet.
function NN.NewQueue(ids, store, locale)
  local q = { ids = ids, todo = {}, round = 0 }
  NN.Requeue(q, store, locale)
  return q
end

-- How many ids still have no learned name.
function NN.Pending(q, store, locale)
  local known = type(store) == "table" and store[locale] or {}
  local count = 0
  for _, id in ipairs(q.ids) do
    if known[id] == nil then
      count = count + 1
    end
  end
  return count
end

-- Fills the queue again with the ids still without a name; returns how many.
function NN.Requeue(q, store, locale)
  local known = type(store) == "table" and store[locale] or {}
  q.todo = {}
  for _, id in ipairs(q.ids) do
    if known[id] == nil then
      q.todo[#q.todo + 1] = id
    end
  end
  q.round = q.round + 1
  return #q.todo
end

-- Takes up to size ids off the front.
function NN.Take(q, size)
  local out = {}
  for _ = 1, math.min(size or NN.BATCH_SIZE, #q.todo) do
    out[#out + 1] = table.remove(q.todo, 1)
  end
  return out
end

-- Seconds to wait before the next retry round, nil when all rounds ran. Round 1 is the first pass.
function NN.RetryDelay(q)
  return NN.RETRY[q.round]
end

-- Store ----------------------------------------------------------------------------------------------------------

-- Remembers a name; returns true when the store changed. Invalid ids and names are dropped, a locale holds at
-- most MAX_PER_LOCALE names.
function NN.Learn(store, locale, npcId, name)
  name = clean(name)
  if type(store) ~= "table" or type(locale) ~= "string" or locale == "" or not validId(npcId) or not name then
    return false
  end
  local known = store[locale]
  if type(known) ~= "table" then
    known = {}
    store[locale] = known
  end
  if known[npcId] == name then
    return false
  end
  if known[npcId] == nil then
    local count = 0
    for _ in pairs(known) do
      count = count + 1
    end
    if count >= NN.MAX_PER_LOCALE then
      return false
    end
  end
  known[npcId] = name
  return true
end

-- The best name: learned in the locale, data name of the locale, English data name, any data name.
function NN.Lookup(store, locale, npcId, n)
  local known = type(store) == "table" and type(store[locale]) == "table" and store[locale] or nil
  local learned = known and known[npcId]
  if type(learned) == "string" and learned ~= "" then
    return learned
  end
  if type(n) ~= "table" then
    return nil
  end
  return n[NN.Field(locale)] or n.en or n.de
end
