-- Access to the item sources of the load-on-demand add-on "Forever Guides: Item sources" (docs/SOURCES-FORMAT.md).
-- The add-on fills ns.ItemSources with packed strings; this module loads it on first use, decodes records lazily and
-- answers the questions of the farm tools: where does an item come from, what does a mob drop, where does a mob live.
local _, ns = ...

local M = {}
ns.ItemSourcesData = M

M.ADDON = "ForeverGuides_Sources"
M.KINDS = { m = "mob", o = "object", v = "vendor", q = "quest", f = "fish", g = "gather" }
local KIND_LETTER = { mob = "m", object = "o", vendor = "v", quest = "q", fish = "f", gather = "g" }
local KIND_ORDER = { m = 1, v = 2, o = 3, q = 4, f = 5, g = 6 }
local DEFAULT_LIMIT = 200

local data
local failed = false
local mobCache, itemCache, nameCache, reverse, itemIds = {}, {}, {}, nil, nil
local sourceCache, ratedIds, nameIndex, mobIndex = {}, nil, nil, nil

local function inCombat()
  local fn = rawget(_G, "InCombatLockdown")
  if type(fn) ~= "function" then
    return false
  end
  local ok, value = pcall(fn)
  return ok and value == true
end

local function loaded()
  local all = rawget(ns, "ItemSources")
  return type(all) == "table" and type(all.items) == "table" and next(all.items) ~= nil and all or nil
end

-- The data table, nil while the add-on is missing or the client is in combat (the next call tries again).
function M.Ensure()
  if data then
    return data
  end
  data = loaded()
  if data or failed or inCombat() then
    return data
  end
  if type(ns.LoadPackage) ~= "function" or ns.LoadPackage(M.ADDON) ~= true then
    failed = true
    return nil
  end
  data = loaded()
  failed = data == nil
  return data
end

local function split(text, separator)
  local out, from = {}, 1
  while true do
    local at = text:find(separator, from, true)
    if not at then
      out[#out + 1] = text:sub(from)
      return out
    end
    out[#out + 1] = text:sub(from, at - 1)
    from = at + #separator
  end
end

local function fold(text)
  local logic = rawget(ns, "SearchLogic")
  if type(logic) == "table" and type(logic.fold) == "function" then
    return logic.fold(text)
  end
  return tostring(text or ""):lower()
end

local function playerLevel()
  local fn = rawget(_G, "UnitLevel")
  if type(fn) ~= "function" then
    return nil
  end
  local ok, level = pcall(fn, "player")
  return ok and type(level) == "number" and level or nil
end

local function german()
  local fn = rawget(_G, "GetLocale")
  local ok, locale = pcall(fn or function() end)
  return ok and locale == "deDE"
end

local function zoneList(text)
  local zones = {}
  for id in (text or ""):gmatch("%d+") do
    zones[#zones + 1] = tonumber(id)
  end
  return zones
end

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local VALUE = {}
for index = 1, #ALPHABET do
  VALUE[ALPHABET:byte(index)] = index - 1
end

local function decodeCells(text, grid)
  local cells = {}
  for start = 1, #text - 2, 3 do
    local hi, lo = VALUE[text:byte(start)], VALUE[text:byte(start + 1)]
    local weight = tonumber(text:sub(start + 2, start + 2))
    if hi and lo and weight then
      local index = hi * 64 + lo
      local col, row = index % grid, math.floor(index / grid)
      cells[#cells + 1] = {
        col = col,
        row = row,
        x0 = col / grid,
        y0 = row / grid,
        x1 = (col + 1) / grid,
        y1 = (row + 1) / grid,
        weight = weight / 9,
      }
    end
  end
  return cells
end

-- Mob record: { id, name, nameDe, minLevel, maxLevel, rank, dungeon, zones = { uiMapId, ... }, areas = { [uiMapId] = packed } }.
function M.Mob(id)
  local cached = mobCache[id]
  if cached ~= nil then
    return cached or nil
  end
  local all = M.Ensure()
  local text = all and all.mobs and all.mobs[id]
  if type(text) ~= "string" then
    return nil
  end
  local f = split(text, "|")
  local mob = {
    id = id,
    name = f[1],
    nameDe = f[2] ~= "" and f[2] or nil,
    minLevel = tonumber(f[3]),
    maxLevel = tonumber(f[4]),
    rank = tonumber(f[5]),
    dungeon = f[6] == "1",
    zones = {},
    areas = {},
  }
  for _, part in ipairs(split(f[7] or "", ";")) do
    local map, cells = part:match("^(%d+):(.*)$")
    if map then
      mob.zones[#mob.zones + 1] = tonumber(map)
      mob.areas[tonumber(map)] = cells
    end
  end
  mobCache[id] = mob
  return mob
end

-- Name of a mob in the client language (German when the data has it), English otherwise.
function M.MobName(id)
  local mob = M.Mob(id)
  if not mob then
    return nil
  end
  return german() and mob.nameDe or mob.name
end

-- Cells per side of the spawn grid.
function M.Grid()
  local all = M.Ensure()
  return all and all.grid or 20
end

-- Grid cells of a mob on one zone map: { { col, row, x0, y0, x1, y1, weight 0..1 }, ... }, empty when unknown.
function M.Areas(mobId, uiMapId)
  local mob = M.Mob(mobId)
  local packed = mob and mob.areas[uiMapId]
  if not packed or packed == "" then
    return {}
  end
  return decodeCells(packed, data.grid or 20)
end

-- Rows of the record "name|tokens|class" of an item: { name, class, subclass, tokens = { { kind letter, id, rate } } }.
local function item(id)
  local cached = itemCache[id]
  if cached ~= nil then
    return cached or nil
  end
  local all = M.Ensure()
  local text = all and all.items[id]
  if type(text) ~= "string" then
    return nil
  end
  local name, body, class = text:match("^(.-)|([^|]*)|?(.*)$")
  local rec = { id = id, name = name or text, tokens = {} }
  local c, sub = (class or ""):match("^(%d+)%.?(%d*)$")
  rec.class, rec.subclass = tonumber(c), tonumber(sub)
  for kind, source, rate in (body or ""):gmatch("(%a)(%d+)=?([%d%.]*)") do
    rec.tokens[#rec.tokens + 1] = { kind = kind, id = tonumber(source), rate = tonumber(rate) }
  end
  itemCache[id] = rec
  return rec
end

local function details(token)
  local all = data
  local out = { kind = M.KINDS[token.kind], id = token.id, rate = token.rate, zones = {}, dungeon = false }
  if token.kind == "m" or token.kind == "v" then
    local mob = M.Mob(token.id)
    if not mob then
      return nil
    end
    out.minLevel, out.maxLevel, out.zones, out.dungeon = mob.minLevel, mob.maxLevel, mob.zones, mob.dungeon
    out.name = M.MobName(token.id)
  else
    local text = ({ o = all.objects, q = all.quests, f = all.fish, g = all.gather })[token.kind]
    text = text and text[token.id]
    local f = split(type(text) == "string" and text or "", "|")
    out.name = f[1] ~= "" and f[1] or nil
    if token.kind == "q" then
      out.minLevel, out.maxLevel = tonumber(f[2]), tonumber(f[3])
    else
      out.zones = zoneList(f[2])
    end
  end
  return out
end

-- Distance of the player level from the level range of a source, 0 inside or unknown.
local function levelGap(source, level)
  if not level then
    return 0
  end
  local low, high = source.minLevel, source.maxLevel
  if low and level < low then
    return low - level
  end
  if high and level > high then
    return level - high
  end
  return 0
end

-- Sources of an item, the most useful first: a known rate, open world before dungeon, higher rate, closer to the
-- player level, then kind and id. Each entry: { kind = mob|object|vendor|quest|fish|gather, id, name, rate (percent
-- per kill or nil), minLevel, maxLevel, zones = { uiMapId }, dungeon }. A pure level range of a quest is its
-- minimum and quest level.
function M.Sources(itemId)
  local rec = item(itemId)
  if not rec then
    return {}
  end
  local level = playerLevel()
  -- The order depends on the player level only: the list is built once per level and shared (read only).
  local cached = sourceCache[itemId]
  if cached and cached.level == (level or false) then
    return cached.list
  end
  local list = {}
  for _, token in ipairs(rec.tokens) do
    local source = details(token)
    if source then
      source.gap = levelGap(source, level)
      source.order = KIND_ORDER[token.kind]
      list[#list + 1] = source
    end
  end
  table.sort(list, function(a, b)
    if (a.rate ~= nil) ~= (b.rate ~= nil) then
      return a.rate ~= nil
    end
    if a.dungeon ~= b.dungeon then
      return not a.dungeon
    end
    if a.rate ~= b.rate then
      return (a.rate or 0) > (b.rate or 0)
    end
    if a.gap ~= b.gap then
      return a.gap < b.gap
    end
    if a.order ~= b.order then
      return a.order < b.order
    end
    return a.id < b.id
  end)
  sourceCache[itemId] = { level = level or false, list = list }
  return list
end

-- Class and subclass of the client item table of an item, nil when the data has none.
function M.ItemClass(itemId)
  local rec = item(itemId)
  if rec then
    return rec.class, rec.subclass
  end
end

-- Ids of the mobs that drop the item, in the order of Sources.
function M.MobsFor(itemId)
  local out = {}
  for _, source in ipairs(M.Sources(itemId)) do
    if source.kind == "mob" then
      out[#out + 1] = source.id
    end
  end
  return out
end

local function buildReverse()
  reverse = {}
  local all = M.Ensure()
  for itemId in pairs(all and all.items or {}) do
    local rec = item(itemId)
    for _, token in ipairs(rec and rec.tokens or {}) do
      if token.kind == "m" or token.kind == "v" then
        local list = reverse[token.id]
        if not list then
          list = {}
          reverse[token.id] = list
        end
        list[#list + 1] = { itemId = itemId, kind = M.KINDS[token.kind], rate = token.rate }
      end
    end
  end
  for _, list in pairs(reverse) do
    table.sort(list, function(a, b)
      if (a.rate ~= nil) ~= (b.rate ~= nil) then
        return a.rate ~= nil
      end
      if a.rate ~= b.rate then
        return (a.rate or 0) > (b.rate or 0)
      end
      return a.itemId < b.itemId
    end)
  end
end

-- What a mob drops or sells: { { itemId, kind = mob|vendor, rate }, ... }, known rates first (built once).
function M.ItemsFrom(mobId)
  if not reverse then
    buildReverse()
  end
  return reverse[mobId] or {}
end

-- Ids of all items of the data, ascending (built once).
function M.ItemIds()
  if itemIds then
    return itemIds
  end
  local all, list = M.Ensure(), {}
  for itemId in pairs(all and all.items or {}) do
    list[#list + 1] = itemId
  end
  table.sort(list)
  -- Not kept while the data is missing, so a later call (after combat) tries again.
  itemIds = all and list or nil
  return list
end

-- Ids of the items with at least one measured rate, ascending (built once, from the packed text only).
function M.RatedItemIds()
  if ratedIds then
    return ratedIds
  end
  local all, list = M.Ensure(), {}
  for itemId, text in pairs(all and all.items or {}) do
    local bar = type(text) == "string" and text:find("|", 1, true)
    if bar and text:find("=%d", bar) then
      list[#list + 1] = itemId
    end
  end
  table.sort(list)
  ratedIds = all and list or nil
  return list
end

-- Name of an item in the client language: the client cache first, then the English name of the data.
function M.ItemName(itemId)
  local cached = nameCache[itemId]
  if cached then
    return cached
  end
  local api = rawget(_G, "C_Item")
  local fn = type(api) == "table" and api.GetItemNameByID or rawget(_G, "GetItemInfo")
  if type(fn) == "function" then
    local ok, name = pcall(fn, itemId)
    if ok and type(name) == "string" and name ~= "" then
      nameCache[itemId] = name
      return name
    end
  end
  local rec = item(itemId)
  return rec and rec.name or nil
end

local function overlaps(low, high, minLevel, maxLevel)
  if not (minLevel or maxLevel) or not (low or high) then
    return true
  end
  return (high or low) >= (minLevel or 0) and (low or high) <= (maxLevel or math.huge)
end

-- Folded names, built once from the packed text: { [itemId] = folded English name } and the sorted list of the
-- mobs { id, en, de, low, high }.
local function itemNames()
  if nameIndex then
    return nameIndex
  end
  local all, index = M.Ensure(), {}
  for itemId, text in pairs(all and all.items or {}) do
    if type(text) == "string" then
      index[itemId] = fold(text:match("^(.-)|") or text)
    end
  end
  nameIndex = all and index or nil
  return index
end

local function mobNames()
  if mobIndex then
    return mobIndex
  end
  local all, list = M.Ensure(), {}
  for id, text in pairs(all and all.mobs or {}) do
    if type(text) == "string" then
      local en, de, low, high = text:match("^([^|]*)|([^|]*)|(%d*)|(%d*)")
      list[#list + 1] = { id = id, en = fold(en or ""), de = fold(de or ""), low = tonumber(low), high = tonumber(high) }
    end
  end
  table.sort(list, function(a, b)
    return a.id < b.id
  end)
  mobIndex = all and list or nil
  return list
end

-- True for a client whose item names differ from the English names of the data.
local function clientNames()
  local fn = rawget(_G, "GetLocale")
  local ok, locale = pcall(fn or function() end)
  return not (ok and (locale == "enUS" or locale == "enGB"))
end

-- Search over item and mob names (folded, so "duesterbruch" finds umlauts). opts: minLevel, maxLevel (level range
-- of the source must overlap), kind (mob|object|vendor|quest|fish|gather: items need such a source, mobs show only for
-- mob or vendor), limit (default 200). Returns { { type = "item"|"mob", id, name, kind? }, ... }, items first.
function M.Search(text, opts)
  opts = opts or {}
  local query = fold(text)
  local out = {}
  local all = M.Ensure()
  if query == "" or not all then
    return out
  end
  local limit = opts.limit or DEFAULT_LIMIT
  local letter = opts.kind and KIND_LETTER[opts.kind]
  local index = itemNames()
  local localized = clientNames()
  for _, itemId in ipairs(M.ItemIds()) do
    if #out >= limit then
      return out
    end
    -- The English name of the data first (a plain find), the client name only for a client in another language.
    local found = (index[itemId] or ""):find(query, 1, true) ~= nil
    local name
    if not found and localized then
      name = M.ItemName(itemId)
      found = name ~= nil and fold(name):find(query, 1, true) ~= nil
    end
    local rec = found and item(itemId)
    if rec then
      local fits = false
      for _, token in ipairs(rec.tokens) do
        if not letter or token.kind == letter then
          local source = details(token)
          if source and overlaps(source.minLevel, source.maxLevel, opts.minLevel, opts.maxLevel) then
            fits = true
            break
          end
        end
      end
      if fits then
        out[#out + 1] = { type = "item", id = itemId, name = name or M.ItemName(itemId) }
      end
    end
  end
  if letter and letter ~= "m" and letter ~= "v" then
    return out
  end
  local inGerman = german()
  for _, entry in ipairs(mobNames()) do
    if #out >= limit then
      break
    end
    if
      overlaps(entry.low, entry.high, opts.minLevel, opts.maxLevel)
      and (entry.en:find(query, 1, true) or (inGerman and entry.de:find(query, 1, true)))
    then
      local mob = M.Mob(entry.id)
      if mob then
        out[#out + 1] = { type = "mob", id = entry.id, name = M.MobName(entry.id) or mob.name }
      end
    end
  end
  return out
end

-- Forgets decoded records and names (tests, locale change).
function M.Reset()
  data, failed = nil, false
  mobCache, itemCache, nameCache, reverse, itemIds = {}, {}, {}, nil, nil
  sourceCache, ratedIds, nameIndex, mobIndex = {}, nil, nil, nil
end
