-- Fishing helper, how a fish is caught: a reverse index over the open water areas (FishingPlaces.lua) and the
-- pools (FishPools.lua) and a search by name. Pure functions, no frames, no client calls: names come in as functions.
local _, fish = ...
if not fish.FG then
  return
end

local L = {}
fish.FishLogic = L

L.OPEN, L.BOTH, L.POOL = 1, 2, 3

local function entryFor(index, id)
  local entry = index.byId[id]
  if not entry then
    entry = { id = id, areas = {}, pools = {} }
    index.byId[id] = entry
  end
  return entry
end

-- { byId = { [fish id] = { id, method, areas = { { area, chance, minSkill } }, pools = { { key, name, chance,
-- zones } } } } }. Areas and pools are sorted by chance, highest first. `method` comes from the pool data and falls
-- back to open water for a fish that only the areas know.
function L.Index(places, poolData)
  local index = { byId = {} }
  for area, row in pairs(places and places.areas or {}) do
    local list = row[4]
    for i = 1, #list - 1, 2 do
      local areas = entryFor(index, list[i]).areas
      areas[#areas + 1] = { area = area, chance = list[i + 1], minSkill = row[1] }
    end
  end
  for key, pool in pairs(poolData and poolData.pools or {}) do
    local list = pool[3]
    for i = 1, pool[2] == 1 and #list - 1 or 0, 2 do
      local pools = entryFor(index, list[i]).pools
      pools[#pools + 1] = { key = key, name = pool[1], chance = list[i + 1], zones = pool[4] }
    end
  end
  for id, entry in pairs(index.byId) do
    entry.method = poolData and poolData.method and poolData.method[id] or L.OPEN
    table.sort(entry.areas, function(a, b)
      if a.chance ~= b.chance then
        return a.chance > b.chance
      end
      return a.area < b.area
    end)
    table.sort(entry.pools, function(a, b)
      if a.chance ~= b.chance then
        return a.chance > b.chance
      end
      return a.key < b.key
    end)
  end
  return index
end

-- The fish whose client name (`clientName(id)`) or English name (`englishNames[id]`) holds the query, without
-- case. Returns { id, name, method, areas, pools } sorted by name; an empty query finds nothing.
function L.Search(index, query, clientName, englishNames)
  local results = {}
  local needle = type(query) == "string" and query:lower():match("^%s*(.-)%s*$") or ""
  if needle == "" or not index then
    return results
  end
  for id, entry in pairs(index.byId) do
    local client = clientName and clientName(id) or nil
    local english = englishNames and englishNames[id] or nil
    local hit = type(client) == "string" and client:lower():find(needle, 1, true)
      or type(english) == "string" and english:lower():find(needle, 1, true)
    if hit then
      local name = type(client) == "string" and client ~= "" and client or english or tostring(id)
      results[#results + 1] =
        { id = id, name = name, method = entry.method, areas = entry.areas, pools = entry.pools }
    end
  end
  table.sort(results, function(a, b)
    if a.name:lower() ~= b.name:lower() then
      return a.name:lower() < b.name:lower()
    end
    return a.id < b.id
  end)
  return results
end

-- Sanity check of the shipped pool table: the problems as a list of texts, empty when fine.
function L.Check(data)
  local problems = {}
  if type(data) ~= "table" or data.v ~= 1 or type(data.pools) ~= "table" or type(data.method) ~= "table" then
    return { "no table of version 1" }
  end
  for key, pool in pairs(data.pools) do
    if type(pool[1]) ~= "string" or (pool[2] ~= 1 and pool[2] ~= 2) or #pool[3] % 2 ~= 0 or #pool[3] == 0 then
      problems[#problems + 1] = "bad pool " .. tostring(key)
    end
  end
  for id, method in pairs(data.method) do
    if method ~= 1 and method ~= 2 and method ~= 3 then
      problems[#problems + 1] = "bad method of " .. tostring(id)
    end
  end
  return problems
end
