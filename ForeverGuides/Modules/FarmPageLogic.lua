-- Farm page, pure side (no frames, no client calls): sorting of the session table, the search over items and
-- their sources with the level, kind, rate and zone filters, the rows of an expanded item, what a creature drops and
-- the nearest spawn area for a waypoint, the item categories and the sorting of the search. The data accessor (ns.ItemSourcesData) and the price function are passed in,
-- so the rules run without the game. The page is Modules/FarmPage.lua and Modules/FarmPageSearch.lua.
local _, ns = ...

local FP = {}
ns.FarmPageLogic = FP

-- Levels around the player that the browser shows by default.
FP.LEVEL_SPAN = 5
-- Rows a search returns at most.
FP.MAX_ROWS = 400
-- A cell must hold at least this part of the strongest cell to count as a place of the creature.
FP.SPOT_WEIGHT = 0.5

-- The kinds of the filter and the source kinds each one lets through.
FP.KINDS = { "all", "mob", "object", "vendor", "quest", "fish" }
FP.KIND_SOURCES = {
  mob = { mob = true },
  object = { object = true, gather = true },
  vendor = { vendor = true },
  quest = { quest = true },
  fish = { fish = true },
}

-- Categories of the filter ("all" lets everything through) and the sorts of the search.
FP.CATEGORIES = { "all", "material", "gear", "recipe", "consumable", "quest", "other" }
FP.AREAS = { "all", "world", "dungeon" }
FP.SORTS = { "value", "rate", "name", "level" }
FP.QUALITIES = { 0, 1, 2, 3, 4 }
-- Items between two pauses of a search that runs in steps (see Browse, extra.pace).
FP.PACE = 250

-- Item class (ClassID of the client item table) to category. Gems count as material, projectiles, containers,
-- keys and the miscellaneous class as other; the reagent subclass of the miscellaneous class is material.
local CLASS_CATEGORY = {
  [0] = "consumable",
  [2] = "gear",
  [3] = "material",
  [4] = "gear",
  [5] = "material",
  [7] = "material",
  [9] = "recipe",
  [12] = "quest",
}
local MISC_CLASS, MISC_REAGENT = 15, 1

-- The category of an item from its class and subclass; "other" without class data.
function FP.Category(class, subclass)
  if class == MISC_CLASS and subclass == MISC_REAGENT then
    return "material"
  end
  return CLASS_CATEGORY[class] or "other"
end

local function member(list, value)
  for _, v in ipairs(list) do
    if v == value then
      return true
    end
  end
  return false
end

-- The filter values a saved table may carry, each one checked against its list; anything else is the default.
-- Returns { category, area, kind, minQuality, sort, known, allLevels, advanced }.
function FP.CleanFilters(saved)
  saved = type(saved) == "table" and saved or {}
  return {
    category = member(FP.CATEGORIES, saved.category) and saved.category or "all",
    area = member(FP.AREAS, saved.area) and saved.area or "all",
    kind = member(FP.KINDS, saved.kind) and saved.kind or "all",
    minQuality = member(FP.QUALITIES, saved.minQuality) and saved.minQuality or 0,
    sort = member(FP.SORTS, saved.sort) and saved.sort or "value",
    known = saved.known == true,
    allLevels = saved.allLevels == true,
    advanced = saved.advanced == true,
  }
end

local function fold(text)
  local logic = rawget(ns, "SearchLogic")
  if type(logic) == "table" and type(logic.fold) == "function" then
    return logic.fold(text)
  end
  return tostring(text or ""):lower()
end
FP.fold = fold

-- Level filter ------------------------------------------------------------------------------------------------

-- The level range of the default filter: the player level plus and minus the span, nil for "all levels".
function FP.DefaultRange(level, all)
  if all or type(level) ~= "number" or level < 1 then
    return nil, nil
  end
  return math.max(1, level - FP.LEVEL_SPAN), level + FP.LEVEL_SPAN
end

-- Number from an input box, nil for empty or invalid text.
function FP.ParseLevel(text)
  local n = tonumber(type(text) == "string" and text:match("^%s*(%d+)%s*$"))
  return n and math.min(n, 999) or nil
end

local function overlaps(low, high, minLevel, maxLevel)
  if not (minLevel or maxLevel) or not (low or high) then
    return true
  end
  return (high or low) >= (minLevel or 0) and (low or high) <= (maxLevel or math.huge)
end

-- Source filter ---------------------------------------------------------------------------------------------

-- Whether a source passes the filter f = { kind ("all" or a key of KIND_SOURCES), area ("all", "world" or "dungeon"),
-- minLevel, maxLevel, known (only sources with a known rate), zone (uiMapId or nil) }. zoneToo = false leaves the zone out (to list the zones).
function FP.Fits(source, f, zoneToo)
  if f.kind and f.kind ~= "all" and not (FP.KIND_SOURCES[f.kind] or {})[source.kind] then
    return false
  end
  if f.known and source.rate == nil then
    return false
  end
  if (f.area == "world" and source.dungeon) or (f.area == "dungeon" and not source.dungeon) then
    return false
  end
  if not overlaps(source.minLevel, source.maxLevel, f.minLevel, f.maxLevel) then
    return false
  end
  if zoneToo ~= false and f.zone then
    for _, zone in ipairs(source.zones or {}) do
      if zone == f.zone then
        return true
      end
    end
    return false
  end
  return true
end

-- Copper an item brings per kill: the rate (percent) times the price of one piece, nil without both.
function FP.PerKill(rate, unit)
  if type(rate) == "number" and type(unit) == "number" and unit > 0 then
    return rate / 100 * unit
  end
end

local function byValue(a, b)
  if (a.perKill ~= nil) ~= (b.perKill ~= nil) then
    return a.perKill ~= nil
  end
  if a.perKill ~= b.perKill then
    return a.perKill > b.perKill
  end
  if (a.rate or -1) ~= (b.rate or -1) then
    return (a.rate or -1) > (b.rate or -1)
  end
  if a.key ~= b.key then
    return a.key < b.key
  end
  return a.id < b.id
end

local function byRate(a, b)
  if (a.rate or -1) ~= (b.rate or -1) then
    return (a.rate or -1) > (b.rate or -1)
  end
  return byValue(a, b)
end

local function byName(a, b)
  if a.key ~= b.key then
    return a.key < b.key
  end
  return a.id < b.id
end

-- Lowest level of the best source first, rows without a level last.
local function byLevel(a, b)
  local x = a.best and (a.best.minLevel or a.best.maxLevel) or math.huge
  local y = b.best and (b.best.minLevel or b.best.maxLevel) or math.huge
  if x ~= y then
    return x < y
  end
  return byName(a, b)
end

local SORTERS = { value = byValue, rate = byRate, name = byName, level = byLevel }

-- Search -------------------------------------------------------------------------------------------------------

-- Rows for the search text and the filter f (see Fits, plus category, minQuality and sort, one of FP.SORTS, default
-- "value" = best value per kill first). D = ns.ItemSourcesData, price(itemId) = copper of one piece or nil,
-- nameOf(itemId) = name of the item. extra (optional): quality(itemId) = quality of the item or nil (needed for
-- f.minQuality, an item of unknown quality is hidden then), pace() = called every FP.PACE items, so a caller in a
-- coroutine can spread the work over frames. Without a text only items with a known rate are listed (the list would
-- be endless otherwise). Returns rows, zones (set of uiMapIds the matches are found in, before the zone filter),
-- truncated.
-- Item row: { type = "item", id, name, key, category, best (source), more (number of other sources), sources, rate,
-- perKill, unit }. Creature row: { type = "mob", id, name, key, minLevel, maxLevel, zones, drops }.
function FP.Browse(D, text, f, price, nameOf, extra)
  extra = extra or {}
  local query = fold(text or "")
  local rows, zones = {}, {}
  local ids = {}
  local mobs = {}
  if query == "" then
    ids = D.RatedItemIds()
  else
    for _, hit in ipairs(D.Search(text, { limit = 1000, minLevel = f.minLevel, maxLevel = f.maxLevel })) do
      if hit.type == "item" then
        ids[#ids + 1] = hit.id
      else
        mobs[#mobs + 1] = hit
      end
    end
  end
  local category = f.category ~= "all" and f.category or nil
  local minQuality = f.minQuality or 0
  for n, itemId in ipairs(ids) do
    if extra.pace and n % FP.PACE == 0 then
      extra.pace()
    end
    local kind = FP.Category(D.ItemClass(itemId))
    if not category or kind == category then
      local sources = D.Sources(itemId)
      local best
      for _, source in ipairs(sources) do
        if FP.Fits(source, f, false) then
          for _, zone in ipairs(source.zones or {}) do
            zones[zone] = true
          end
          if not best and FP.Fits(source, f, true) then
            best = source
          end
        end
      end
      if best and (query ~= "" or best.rate ~= nil) then
        if minQuality == 0 or (extra.quality and extra.quality(itemId) or -1) >= minQuality then
          local name = nameOf(itemId) or tostring(itemId)
          local unit = price(itemId)
          rows[#rows + 1] = {
            type = "item",
            id = itemId,
            name = name,
            key = fold(name),
            category = kind,
            best = best,
            more = #sources - 1,
            sources = sources,
            rate = best.rate,
            unit = unit,
            perKill = FP.PerKill(best.rate, unit),
          }
        end
      end
    end
  end
  table.sort(rows, SORTERS[f.sort] or byValue)
  local truncated = #rows > FP.MAX_ROWS
  for i = #rows, FP.MAX_ROWS + 1, -1 do
    rows[i] = nil
  end
  if f.kind == "all" or f.kind == "mob" or f.kind == "vendor" or f.kind == nil then
    for _, hit in ipairs(mobs) do
      local mob = D.Mob(hit.id)
      local inZone = not f.zone
      for _, zone in ipairs(mob and mob.zones or {}) do
        zones[zone] = true
        inZone = inZone or zone == f.zone
      end
      local inArea = not mob or (f.area ~= "world" and f.area ~= "dungeon") or (f.area == "dungeon") == (mob.dungeon == true)
      -- Creatures are no items: a category hides them.
      if mob and inZone and inArea and not category then
        rows[#rows + 1] = {
          type = "mob",
          id = hit.id,
          name = hit.name,
          key = fold(hit.name),
          minLevel = mob.minLevel,
          maxLevel = mob.maxLevel,
          zones = mob.zones,
          drops = #D.ItemsFrom(hit.id),
        }
      end
    end
  end
  return rows, zones, truncated
end

-- The item a typed name means: hits = D.Search result. An exact name wins, then a name that starts with the text,
-- then the shortest name; ids break ties. Returns the hit or nil.
function FP.BestItem(hits, text)
  local query = fold(text or "")
  local best, bestRank, bestLen
  for _, hit in ipairs(hits or {}) do
    if hit.type == "item" then
      local name = fold(hit.name)
      local rank = name == query and 0 or name:sub(1, #query) == query and 1 or 2
      if
        not best
        or rank < bestRank
        or (rank == bestRank and (#name < bestLen or (#name == bestLen and hit.id < best.id)))
      then
        best, bestRank, bestLen = hit, rank, #name
      end
    end
  end
  return best
end

-- The list shown: every item row, followed by its sources while it is expanded (expanded[itemId] = true).
-- Source row: { type = "source", item = itemId, itemName, source, index, count }.
function FP.Flatten(rows, expanded)
  local out = {}
  for _, row in ipairs(rows) do
    out[#out + 1] = row
    if row.type == "item" and expanded[row.id] then
      for index, source in ipairs(row.sources) do
        out[#out + 1] = {
          type = "source",
          item = row.id,
          itemName = row.name,
          source = source,
          index = index,
          count = #row.sources,
          unit = row.unit,
          perKill = FP.PerKill(source.rate, row.unit),
        }
      end
    end
  end
  return out
end

-- What a creature drops or sells, the best value per kill first: { type = "drop", id, name, key, rate, kind,
-- unit, perKill }.
function FP.MobDrops(D, mobId, price, nameOf)
  local rows = {}
  for _, drop in ipairs(D.ItemsFrom(mobId)) do
    local name = nameOf(drop.itemId) or tostring(drop.itemId)
    local unit = price(drop.itemId)
    rows[#rows + 1] = {
      type = "drop",
      id = drop.itemId,
      name = name,
      key = fold(name),
      rate = drop.rate,
      kind = drop.kind,
      unit = unit,
      perKill = FP.PerKill(drop.rate, unit),
    }
  end
  table.sort(rows, byValue)
  return rows
end

-- Waypoint ------------------------------------------------------------------------------------------------------

-- The place to walk to in one zone for a creature: the strongest cell, or the nearest strong cell when the player
-- (here = { map, x, y }) stands on that map. Nil without cells there.
function FP.SpotIn(D, mobId, zone, here)
  local cells = D.Areas(mobId, zone)
  if #cells == 0 then
    return nil
  end
  local peak = 0
  for _, cell in ipairs(cells) do
    peak = math.max(peak, cell.weight)
  end
  local best, bestScore
  for _, cell in ipairs(cells) do
    if cell.weight >= peak * FP.SPOT_WEIGHT then
      local cx, cy = (cell.x0 + cell.x1) / 2, (cell.y0 + cell.y1) / 2
      local score
      if here and here.map == zone then
        score = (cx - here.x) ^ 2 + (cy - here.y) ^ 2
      else
        score = -cell.weight
      end
      if not bestScore or score < bestScore then
        best, bestScore = { map = zone, x = cx, y = cy }, score
      end
    end
  end
  return best
end

-- The place to walk to for a creature: { map, x, y } or nil without any spawn area. The player's own map wins
-- (then the nearest strong cell to the player), else the first map with cells (its strongest cell).
-- here = { map, x, y } of the player or nil.
function FP.Spot(D, mobId, here)
  local mob = D.Mob(mobId)
  if not mob then
    return nil
  end
  local order = {}
  for _, zone in ipairs(mob.zones) do
    if here and zone == here.map then
      table.insert(order, 1, zone)
    else
      order[#order + 1] = zone
    end
  end
  for _, zone in ipairs(order) do
    local spot = FP.SpotIn(D, mobId, zone, here)
    if spot then
      return spot
    end
  end
  return nil
end

-- Session table ---------------------------------------------------------------------------------------------

-- Column ids of the item table that can be sorted.
FP.SESSION_COLUMNS = { "name", "count", "unit", "total", "share" }

-- Sorts rows (FarmSessionLogic.ItemRows plus name and key) by a column, ties by name then id.
function FP.SortRows(rows, column, direction)
  local desc = direction == "desc"
  table.sort(rows, function(a, b)
    local x, y
    if column == "name" then
      x, y = a.key or "", b.key or ""
    else
      x, y = a[column] or 0, b[column] or 0
    end
    if x ~= y then
      if desc then
        return x > y
      end
      return x < y
    end
    if (a.key or "") ~= (b.key or "") then
      return (a.key or "") < (b.key or "")
    end
    return a.id < b.id
  end)
  return rows
end

-- Names and sort keys for the rows of a session; nameOf(itemId) gives the client name or nil.
function FP.Name(rows, nameOf)
  for _, row in ipairs(rows) do
    row.name = nameOf(row.id) or tostring(row.id)
    row.key = fold(row.name)
  end
  return rows
end

-- Creatures of a session: { { id, kills, name, key } } by kills, then name. nameOf(npcId) may answer nil.
function FP.Mobs(counts, nameOf)
  local rows = {}
  for id, kills in pairs(counts) do
    local name = nameOf(id) or tostring(id)
    rows[#rows + 1] = { id = id, kills = kills, name = name, key = fold(name) }
  end
  table.sort(rows, function(a, b)
    if a.kills ~= b.kills then
      return a.kills > b.kills
    end
    if a.key ~= b.key then
      return a.key < b.key
    end
    return a.id < b.id
  end)
  return rows
end

-- Display text -------------------------------------------------------------------------------------------------

-- "12-14", "12" or nil for an unknown level range.
function FP.LevelText(low, high)
  if not (low or high) then
    return nil
  end
  low, high = low or high, high or low
  return low == high and tostring(low) or (low .. "-" .. high)
end

-- Rate in percent with at most one decimal; decimal is the separator of the language.
function FP.RateText(rate, decimal)
  if type(rate) ~= "number" then
    return nil
  end
  local text = rate >= 10 and string.format("%d", math.floor(rate + 0.5))
    or string.format("%.1f", rate):gsub("%.0$", "")
  return (text:gsub("%.", decimal or ".")) .. " %"
end
