-- Farm session, pure side (no frames, no client calls): the session table, kills counted once per corpse, looted
-- items and gold, the value of the loot by the chosen source and qualities, the totals per active hour, the
-- saved form and the history of finished sessions. The clock is an XpLogic session, so pauses, idle and away
-- time leave the active seconds the same way as on the XP bar. The wiring is Modules/FarmSession.lua.
local _, ns = ...
local XL = ns.XpLogic

local FS = {}
ns.FarmSessionLogic = FS

FS.HISTORY_MAX = 20
-- Corpses remembered for the dedupe; older ones cannot be looted any more.
FS.CORPSE_MAX = 200

-- Item qualities that can count (0 poor to 4 epic) and the setting key of each.
FS.QUALITIES = { 0, 1, 2, 3, 4 }
FS.QUALITY_KEYS = {
  [0] = "farmValueGray",
  "farmValueWhite",
  "farmValueGreen",
  "farmValueBlue",
  "farmValuePurple",
}

local function count(n)
  return type(n) == "number" and n == n and n >= 0 and n < math.huge and math.floor(n) or 0
end

function FS.New(now, wall)
  return {
    clock = XL.SessionNew(now, wall),
    startedAt = wall,
    kills = 0,
    byNpc = {},
    items = {},
    money = 0,
    corpses = {},
    seen = {},
  }
end

-- Settings ------------------------------------------------------------------------------------------------

-- "auto" (auction price, else vendor price), "vendor" or "ah".
function FS.Mode(settings)
  local v = type(settings) == "table" and settings.farmValueMode
  return (v == "vendor" or v == "ah") and v or "auto"
end

function FS.QualityOn(settings, quality)
  local v = type(settings) == "table" and settings[FS.QUALITY_KEYS[quality]]
  return v ~= false
end

-- Counting ------------------------------------------------------------------------------------------------

-- A kill by the GUID of its corpse: true when it is new. npcId (or nil) feeds the per-creature counts.
function FS.CountKill(s, guid, npcId)
  if type(guid) ~= "string" or guid == "" or s.seen[guid] then
    return false
  end
  s.seen[guid] = true
  s.corpses[#s.corpses + 1] = guid
  if #s.corpses > FS.CORPSE_MAX then
    s.seen[table.remove(s.corpses, 1)] = nil
  end
  s.kills = s.kills + 1
  if type(npcId) == "number" and npcId > 0 then
    s.byNpc[npcId] = (s.byNpc[npcId] or 0) + 1
  end
  return true
end

function FS.IsCounted(s, guid)
  return s.seen[guid] == true
end

function FS.AddItem(s, itemId, n)
  n = n or 1
  if type(itemId) == "number" and itemId > 0 and type(n) == "number" and n >= 1 then
    s.items[itemId] = (s.items[itemId] or 0) + math.floor(n)
    return true
  end
  return false
end

-- Looted gold only: a positive amount in copper.
function FS.AddMoney(s, copper)
  if type(copper) == "number" and copper == copper and copper >= 1 and copper < math.huge then
    s.money = s.money + math.floor(copper)
    return true
  end
  return false
end

function FS.HasContent(s)
  return s.kills > 0 or s.money > 0 or next(s.items) ~= nil
end

-- Value -----------------------------------------------------------------------------------------------------

-- Copper of one piece by the mode; info = { vendor, ah } (a missing price counts as nothing).
function FS.UnitValue(mode, info)
  local vendor, ah = info.vendor or 0, info.ah or 0
  if mode == "vendor" then
    return vendor
  elseif mode == "ah" then
    return ah
  end
  return info.ah or vendor
end

-- What the loot is worth. lookup(id) gives { quality, vendor, ah }, nil while the item is not in the client
-- cache (counted in unknown, added once it resolves). copper counts the qualities switched on, byQuality all.
function FS.Value(s, settings, lookup)
  local out = { copper = 0, items = 0, unknown = 0, byQuality = { [0] = 0, 0, 0, 0, 0 } }
  local mode = FS.Mode(settings)
  for id, n in pairs(s.items) do
    out.items = out.items + n
    local info = lookup(id)
    if type(info) ~= "table" or type(info.quality) ~= "number" then
      out.unknown = out.unknown + 1
    elseif out.byQuality[info.quality] then
      out.byQuality[info.quality] = out.byQuality[info.quality] + FS.UnitValue(mode, info) * n
    end
  end
  for _, q in ipairs(FS.QUALITIES) do
    if FS.QualityOn(settings, q) then
      out.copper = out.copper + out.byQuality[q]
    end
  end
  return out
end

-- The looted items as table rows: { id, count, quality, unit, total, source ("ah" | "vendor" | nil), counts, share }.
-- unit and total are copper, counts says whether the quality is switched on (the row then shares in the value),
-- share is the part of the item value (0..1). An item the client does not know yet has no quality and no value.
function FS.ItemRows(s, settings, lookup)
  local mode, rows, sum = FS.Mode(settings), {}, 0
  for id, n in pairs(s.items) do
    local info = lookup(id)
    local row = { id = id, count = n, unit = 0, total = 0, counts = true }
    if type(info) == "table" and type(info.quality) == "number" then
      row.quality = info.quality
      row.unit = FS.UnitValue(mode, info)
      row.total = row.unit * n
      row.counts = FS.QualityOn(settings, info.quality)
      if row.unit > 0 then
        row.source = (mode == "ah" or (mode == "auto" and (info.ah or 0) > 0)) and "ah" or "vendor"
      end
    end
    if row.counts then
      sum = sum + row.total
    end
    rows[#rows + 1] = row
  end
  for _, row in ipairs(rows) do
    row.share = row.counts and sum > 0 and row.total / sum or 0
  end
  return rows
end

-- The numbers of the window: active seconds, kills, gold, item value, total and the total per active hour
-- (nil until the session ran long enough for a rate). The hunted item is not part of the session (FarmHunt).
function FS.Totals(s, now, settings, lookup)
  local v = FS.Value(s, settings, lookup)
  local active = XL.ActiveSeconds(s.clock, now)
  local total = s.money + v.copper
  local out = {
    active = active,
    kills = s.kills,
    money = s.money,
    itemValue = v.copper,
    items = v.items,
    unknown = v.unknown,
    byQuality = v.byQuality,
    total = total,
    perHour = active >= XL.MIN_RATE_SECONDS and math.floor(total * 3600 / active + 0.5) or nil,
  }
  return out
end

-- History ---------------------------------------------------------------------------------------------------

-- Most rows kept per finished session (items by value, creatures by kills).
FS.DETAIL_MAX = 30

local function byValue(a, b)
  if a.total ~= b.total then
    return a.total > b.total
  end
  return a.id < b.id
end

-- The line kept of a finished session, with its best items and creatures for the detail view. targetId is the
-- item hunted at the end, kept with the count this session looted of it.
function FS.Summary(s, now, wall, settings, lookup, targetId)
  local t = FS.Totals(s, now, settings, lookup)
  local loot = FS.ItemRows(s, settings, lookup)
  table.sort(loot, byValue)
  for i = #loot, FS.DETAIL_MAX + 1, -1 do
    loot[i] = nil
  end
  local mobs = {}
  for id, kills in pairs(s.byNpc) do
    mobs[#mobs + 1] = { id = id, kills = kills }
  end
  table.sort(mobs, function(a, b)
    if a.kills ~= b.kills then
      return a.kills > b.kills
    end
    return a.id < b.id
  end)
  for i = #mobs, FS.DETAIL_MAX + 1, -1 do
    mobs[i] = nil
  end
  return {
    zone = s.zone,
    loot = loot,
    mobs = mobs,
    startedAt = s.startedAt,
    endedAt = wall,
    active = t.active,
    kills = t.kills,
    money = t.money,
    itemValue = t.itemValue,
    items = t.items,
    total = t.total,
    perHour = t.perHour,
    target = targetId and { id = targetId, count = s.items[targetId] or 0 } or nil,
  }
end

-- Newest last; the oldest ones fall out beyond the limit.
function FS.PushHistory(list, summary)
  list[#list + 1] = summary
  while #list > FS.HISTORY_MAX do
    table.remove(list, 1)
  end
  return list
end

-- Saved form ----------------------------------------------------------------------------------------------------

local function copyCounts(from)
  local out = {}
  for id, n in pairs(type(from) == "table" and from or {}) do
    if type(id) == "number" and id > 0 and count(n) >= 1 then
      out[id] = count(n)
    end
  end
  return out
end

function FS.Save(s, now, wall)
  local corpses = {}
  for i, guid in ipairs(s.corpses) do
    corpses[i] = guid
  end
  return {
    v = 1,
    clock = XL.SessionSave(s.clock, now, wall),
    startedAt = s.startedAt,
    zone = s.zone,
    kills = s.kills,
    money = s.money,
    byNpc = copyCounts(s.byNpc),
    items = copyCounts(s.items),
    corpses = corpses,
  }
end

-- A session from SavedVariables, nil when the table is not usable.
function FS.Load(raw, now)
  if type(raw) ~= "table" then
    return nil
  end
  local clock = XL.SessionLoad(raw.clock, now)
  if not clock then
    return nil
  end
  local s = FS.New(now, nil)
  s.clock = clock
  s.startedAt = type(raw.startedAt) == "number" and raw.startedAt or nil
  s.zone = type(raw.zone) == "number" and raw.zone or nil
  s.kills, s.money = count(raw.kills), count(raw.money)
  s.byNpc, s.items = copyCounts(raw.byNpc), copyCounts(raw.items)
  for _, guid in ipairs(type(raw.corpses) == "table" and raw.corpses or {}) do
    if type(guid) == "string" and not s.seen[guid] then
      s.seen[guid] = true
      s.corpses[#s.corpses + 1] = guid
    end
  end
  return s
end

-- Valid summaries of a saved history, at most the limit.
function FS.LoadHistory(raw)
  local out = {}
  for _, row in ipairs(type(raw) == "table" and raw or {}) do
    if type(row) == "table" and type(row.total) == "number" then
      out[#out + 1] = row
    end
  end
  while #out > FS.HISTORY_MAX do
    table.remove(out, 1)
  end
  return out
end
