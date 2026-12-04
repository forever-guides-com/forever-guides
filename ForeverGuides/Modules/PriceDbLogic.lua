-- Pure part of the auction house price database (PriceDb.lua): unit price rounding, per item
-- aggregation (min, median, max), the incremental buckets of a scan, the passive browse row rule,
-- trim and purge of the saved items. No game calls; everything that comes from the game is checked
-- here as a plain finite number (the caller may pass a stricter readable test).
-- Saved item entry (flat integers only, server time epoch): mn = lowest unit price in copper,
-- tn = time of mn, md = median, mx = highest, ts = time of md and mx (set by a scan only).
local _, ns = ...

local PL = {}
ns.PriceDbLogic = PL

PL.VERSION = 1
PL.MAX_ITEMS = 20000
PL.PURGE_DAYS = 60
PL.DAY = 86400
-- One scan tick reads this many rows or handles this many items, so no tick runs long.
PL.ROWS_PER_SLICE = 250
PL.ITEMS_PER_SLICE = 150
PL.SLICE_DELAY = 0.01
-- The game allows one full list request per 15 minutes; no answer after the timeout ends the scan.
PL.SCAN_COOLDOWN = 900

-- Without a full scan of a house, data seen within this many seconds counts as fresh.
PL.FRESH_NO_SCAN = 86400
-- A partial sample replaces the stored lowest price when that one is older than this (the offer is
-- likely sold or expired), even when the sample is higher.
PL.PARTIAL_REPLACE = 7200
PL.SCAN_TIMEOUT = 30
-- Rows of one browse event that are read at most.
PL.MAX_PASSIVE_ROWS = 1000
-- Item classes (weapon, armor) whose item level tells variants of one item id apart.
PL.GEAR_CLASSES = { [2] = true, [4] = true }
-- Rows of one page of the classic auction list, and the pages a sell-slot query reads at most.
PL.PAGE_SIZE = 50
PL.MAX_QUERY_PAGES = 10
-- Rough size of one entry in the saved variables file, for the size estimate of the diagnostics.
PL.BYTES_PER_ITEM = 60

local floor, max = math.floor, math.max

local function finite(v)
  return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end
PL.finite = finite

local function round(v)
  return floor(v + 0.5)
end

local function positiveInt(v)
  return finite(v) and v >= 1 and v == floor(v)
end

-- Price of one piece in whole copper (nearest), nil without a usable price or count.
function PL.UnitPrice(buyout, count)
  if not (finite(buyout) and finite(count)) or buyout <= 0 or count < 1 then
    return nil
  end
  local unit = round(buyout / count)
  return unit >= 1 and unit or nil
end

-- min, median, max of a list of copper prices (sorted or not, the list is not changed). The median of
-- an even count is the mean of the two middle values, rounded to whole copper. Entries that are not
-- finite numbers are ignored; nil when no price is left.
function PL.Aggregate(prices)
  local values = {}
  for i = 1, #(type(prices) == "table" and prices or {}) do
    if finite(prices[i]) then
      values[#values + 1] = prices[i]
    end
  end
  local n = #values
  if n == 0 then
    return nil
  end
  table.sort(values)
  local median = values[(n + 1) / 2]
  if n % 2 == 0 then
    median = round((values[n / 2] + values[n / 2 + 1]) / 2)
  end
  return values[1], median, values[n]
end

-- Buckets ------------------------------------------------------------------------------------------

function PL.NewBuckets()
  return { items = {}, rows = 0, skipped = 0 }
end

-- One row into its item bucket. Returns true when the row was used (positive integer item id,
-- buyout above 0, count above 0), false when it was skipped.
function PL.Bucket(buckets, itemId, buyout, count)
  local unit = positiveInt(itemId) and PL.UnitPrice(buyout, count)
  if not unit then
    buckets.skipped = buckets.skipped + 1
    return false
  end
  local list = buckets.items[itemId]
  if not list then
    list = {}
    buckets.items[itemId] = list
  end
  list[#list + 1] = unit
  buckets.rows = buckets.rows + 1
  return true
end

-- The rows { itemId, buyout, count } in one go. Returns used, skipped of this call.
function PL.Add(buckets, rows)
  local used, skipped = 0, 0
  for _, row in ipairs(type(rows) == "table" and rows or {}) do
    if type(row) == "table" and PL.Bucket(buckets, row.itemId, row.buyout, row.count) then
      used = used + 1
    else
      skipped = skipped + 1
      if type(row) ~= "table" then
        buckets.skipped = buckets.skipped + 1
      end
    end
  end
  return used, skipped
end

-- Item ids of the buckets, ascending.
function PL.Ids(buckets)
  local ids = {}
  for id in pairs(buckets.items) do
    ids[#ids + 1] = id
  end
  table.sort(ids)
  return ids
end

-- Saved items --------------------------------------------------------------------------------------

-- The newest time of an entry (0 for a damaged one).
function PL.Stamp(entry)
  if type(entry) ~= "table" then
    return 0
  end
  return max(finite(entry.tn) and entry.tn or 0, finite(entry.ts) and entry.ts or 0)
end

-- A usable entry: a lowest price of 1 copper or more and its time.
function PL.Valid(entry)
  return type(entry) == "table" and positiveInt(entry.mn) and finite(entry.tn) and entry.tn > 0
end

-- The lowest price seen passively (browse, search): a newer sample replaces the lowest price, higher or
-- lower. An older sighting never replaces a newer one. Median and highest of an older complete
-- observation only stay while the lowest price is the same, otherwise they no longer describe the
-- market and are dropped until the next complete observation. Returns true when the entry is new.
function PL.Passive(items, itemId, price, now)
  local e = items[itemId]
  if not PL.Valid(e) then
    items[itemId] = { mn = price, tn = now }
    return true
  end
  if now >= e.tn then
    if e.mn ~= price then
      e.md, e.mx, e.ts = nil, nil, nil
    end
    e.mn, e.tn = price, now
  end
  return false
end

-- min, median, max of rows { price, qty } where every unit counts once (a commodity list holds one row per
-- price level). The median of an even number of units is the mean of the two middle units, rounded.
-- Rows without a finite price or a whole quantity of 1 or more are ignored; nil when none is left.
function PL.AggregateWeighted(rows)
  local list, total = {}, 0
  for _, r in ipairs(type(rows) == "table" and rows or {}) do
    if type(r) == "table" and finite(r.price) and r.price > 0 and positiveInt(r.qty) then
      list[#list + 1] = { price = r.price, qty = r.qty }
      total = total + r.qty
    end
  end
  if total == 0 then
    return nil
  end
  table.sort(list, function(a, b)
    return a.price < b.price
  end)
  local function unit(k)
    for _, r in ipairs(list) do
      k = k - r.qty
      if k <= 0 then
        return r.price
      end
    end
  end
  local median = total % 2 == 1 and unit((total + 1) / 2) or round((unit(total / 2) + unit(total / 2 + 1)) / 2)
  return list[1].price, median, list[#list].price
end

-- Merge rule of the live capture (browse pages, search pages, sell-slot query). A complete snapshot of
-- an item (the whole result set was seen) replaces its values like a scan does (PL.ApplyScan). A
-- partial one (one page of many) only merges: the lowest price drops when the sample is lower, the
-- highest rises when the sample is higher, the median stays (a page is no fair sample). The sample
-- also replaces the lowest price when that one is older than the last full scan (scanAt) or older
-- than PL.PARTIAL_REPLACE, since the old offer is likely gone. mx may be nil (a single known price).
function PL.MergePartial(items, itemId, mn, mx, now, scanAt)
  local e = items[itemId]
  if not PL.Valid(e) then
    items[itemId] = { mn = mn, tn = now }
    return
  end
  local stale = now - e.tn > PL.PARTIAL_REPLACE or (finite(scanAt) and e.tn < scanAt)
  if mn < e.mn or (stale and now >= e.tn) then
    e.mn, e.tn = mn, now
  end
  if finite(e.md) and finite(e.mx) and finite(e.ts) then
    if mx and mx > e.mx then
      e.mx = mx
    end
    e.md = max(e.md, e.mn)
    e.mx = max(e.mx, e.mn)
  end
end

-- Whether data of this time counts as fresh for a house whose last full scan was at scanAt (0 or nil
-- without one): at or after the scan, or without a scan within PL.FRESH_NO_SCAN of now.
function PL.IsFresh(stamp, scanAt, now)
  if not finite(stamp) or stamp <= 0 then
    return false
  end
  if finite(scanAt) and scanAt > 0 then
    return stamp >= scanAt
  end
  return now - stamp <= PL.FRESH_NO_SCAN
end

-- The price of PriceDb.Get values for planning, nil when stale. Fresh means the newest time of the
-- entry (lowest price or scan) passes PL.IsFresh. wantMedian: the median while its own time (scanAt of
-- the values) is fresh, otherwise the lowest price.
function PL.FreshPrice(v, scanAt, now, wantMedian)
  if type(v) ~= "table" or not positiveInt(v.min) then
    return nil
  end
  local stamp = max(finite(v.minAt) and v.minAt or 0, finite(v.scanAt) and v.scanAt or 0)
  if not PL.IsFresh(stamp, scanAt, now) then
    return nil
  end
  if wantMedian and positiveInt(v.median) and PL.IsFresh(v.scanAt, scanAt, now) then
    -- A lowest price seen after the median was taken and above it means the cheap offers are gone.
    if finite(v.minAt) and finite(v.scanAt) and v.minAt > v.scanAt and v.min > v.median then
      return v.min
    end
    return v.median
  end
  return v.min
end

-- Aggregates every item of the buckets (PL.Aggregate) and writes it: complete = the buckets hold the
-- whole result set of these items. Returns the number of items written.
function PL.Capture(items, buckets, complete, now, scanAt)
  local n = 0
  for _, id in ipairs(PL.Ids(buckets)) do
    local mn, md, mx = PL.Aggregate(buckets.items[id])
    if mn then
      if complete then
        PL.ApplyScan(items, id, mn, md, mx, now)
      else
        PL.MergePartial(items, id, mn, mx, now, scanAt)
      end
      n = n + 1
    end
  end
  return n
end

-- The result of a scan for one item. A lowest price seen passively after the scan data stays.
function PL.ApplyScan(items, itemId, mn, md, mx, now)
  local e = items[itemId]
  if not PL.Valid(e) then
    e = {}
    items[itemId] = e
  end
  if not PL.Valid(e) or now >= e.tn then
    e.mn, e.tn = mn, now
  end
  e.md, e.mx, e.ts = md, mx, now
end

function PL.Count(items)
  local n = 0
  for _ in pairs(type(items) == "table" and items or {}) do
    n = n + 1
  end
  return n
end

-- Drops the entries with the oldest newest-time until `cap` are left (ties: lower item id first).
-- Counts the times first and sorts only the distinct ones, so a scan (one time for all) stays cheap.
-- Returns how many were dropped.
function PL.Trim(items, cap)
  cap = max(0, floor(finite(cap) and cap or PL.MAX_ITEMS))
  local total, tally = 0, {}
  for _, e in pairs(items) do
    local stamp = PL.Stamp(e)
    tally[stamp] = (tally[stamp] or 0) + 1
    total = total + 1
  end
  local excess = total - cap
  if excess <= 0 then
    return 0
  end
  local stamps = {}
  for stamp in pairs(tally) do
    stamps[#stamps + 1] = stamp
  end
  table.sort(stamps)
  local whole, partial, remaining = nil, nil, excess
  for _, stamp in ipairs(stamps) do
    if tally[stamp] <= remaining then
      whole, remaining = stamp, remaining - tally[stamp]
    else
      partial = stamp
      break
    end
  end
  local ties = {}
  for id, e in pairs(items) do
    local stamp = PL.Stamp(e)
    if whole and stamp <= whole then
      items[id] = nil
    elseif stamp == partial then
      ties[#ties + 1] = id
    end
  end
  table.sort(ties, function(a, b)
    local na, nb = type(a) == "number", type(b) == "number"
    if na and nb then
      return a < b
    end
    if na ~= nb then
      return na
    end
    return tostring(a) < tostring(b)
  end)
  for i = 1, remaining do
    items[ties[i]] = nil
  end
  return excess
end

-- Drops damaged entries (no usable price, no item id) and those not seen for `days` days.
-- Returns how many were dropped.
function PL.Purge(items, now, days)
  local limit = now - days * PL.DAY
  local dropped = 0
  for id, e in pairs(items) do
    if not (positiveInt(id) and PL.Valid(e)) or PL.Stamp(e) < limit then
      items[id] = nil
      dropped = dropped + 1
    end
  end
  return dropped
end

-- Seconds until the next full list request is allowed (0 when it is), from the last request time.
-- A request time in the future (a clock that moved back) counts as a request just now.
function PL.CooldownLeft(requested, now)
  if not (finite(requested) and finite(now)) or requested <= 0 then
    return 0
  end
  return math.min(PL.SCAN_COOLDOWN, max(0, floor(requested + PL.SCAN_COOLDOWN - now)))
end

-- Houses ---------------------------------------------------------------------------------------------------
-- A house key names one auction house: "alliance" and "horde" (the faction houses, whatever city the
-- auctioneer stands in), one key per neutral house and "legacy:<tag>" for the data of older versions.
-- Stored per realm as "<realm>-<key>" (PL.HouseKey).

PL.ALLIANCE, PL.HORDE = "alliance", "horde"
PL.FACTION_KEYS = { Alliance = PL.ALLIANCE, Horde = PL.HORDE }

-- The neutral houses, found by the map of the zone (uiMapId, parents of a sub map included) or, when
-- the client reports no known map, by a part of the zone or sub zone text (lower case). The key of a
-- house is the only thing that decides what is kept apart: to merge the neutral houses, give them the
-- same key in NEUTRAL_KEY (stored data follows through KEY_ALIAS and PL.MigrateHouses).
PL.NEUTRAL_HOUSES = {
  { site = "gadgetzan", mapId = 1446, names = { "gadgetzan" } },
  { site = "booty", mapId = 1434, names = { "booty bay", "beutebucht" } },
  { site = "everlook", mapId = 1452, names = { "everlook", "ewige warte" } },
}
PL.NEUTRAL_KEY = {
  gadgetzan = "neutral:gadgetzan",
  booty = "neutral:booty",
  everlook = "neutral:everlook",
}
-- Stored key -> key it is read as (set when two houses become one).
PL.KEY_ALIAS = {}

-- The keys of the neutral houses, each once, in the order of PL.NEUTRAL_HOUSES.
function PL.NeutralKeys()
  local keys, seen = {}, {}
  for _, h in ipairs(PL.NEUTRAL_HOUSES) do
    local key = PL.NEUTRAL_KEY[h.site]
    if key and not seen[key] then
      seen[key] = true
      keys[#keys + 1] = key
    end
  end
  return keys
end

-- "alliance" or "horde" for a faction group, nil for any other answer.
function PL.FactionKey(group)
  return PL.FACTION_KEYS[group]
end

function PL.OtherFaction(key)
  return key == PL.ALLIANCE and PL.HORDE or key == PL.HORDE and PL.ALLIANCE or nil
end

function PL.IsNeutral(key)
  return type(key) == "string" and key:find("^neutral") ~= nil
end

function PL.IsLegacy(key)
  return type(key) == "string" and key:find("^legacy:") ~= nil
end

-- The legacy key that belongs to a house key: the faction of the scan, "unknown" for the rest.
function PL.LegacyKey(key)
  return "legacy:" .. ((key == PL.ALLIANCE or key == PL.HORDE) and key or "unknown")
end

-- The house of one visit. group: faction group of the auctioneer (nil = no faction), mapIds: the map
-- of the player and its parents, texts: zone and sub zone text. Returns the house key and how it was
-- decided ("faction", "map" or "text"), nil when the house cannot be told.
function PL.ChooseKey(group, mapIds, texts)
  local faction = PL.FactionKey(group)
  if faction then
    return faction, "faction"
  end
  for _, id in ipairs(type(mapIds) == "table" and mapIds or {}) do
    for _, h in ipairs(PL.NEUTRAL_HOUSES) do
      if h.mapId == id then
        return PL.NEUTRAL_KEY[h.site], "map"
      end
    end
  end
  for _, text in ipairs(type(texts) == "table" and texts or {}) do
    if type(text) == "string" and text ~= "" then
      local low = text:lower()
      for _, h in ipairs(PL.NEUTRAL_HOUSES) do
        for _, name in ipairs(h.names) do
          if low:find(name, 1, true) then
            return PL.NEUTRAL_KEY[h.site], "text"
          end
        end
      end
    end
  end
  return nil
end

function PL.HouseKey(realm, key)
  return string.format("%s-%s", type(realm) == "string" and realm ~= "" and realm or "unknown", key)
end

-- Version 1 stored "<realm>-Horde", "-Alliance" and "-Neutral" (all neutral houses in one).
local OLD_HOUSES = { Horde = "legacy:horde", Alliance = "legacy:alliance", Neutral = "legacy:unknown" }

-- Puts the items of src into dst: per item the entry with the newer time stays, per house the newer scan.
function PL.MergeHouse(dst, src)
  for id, e in pairs(src.items) do
    local mine = dst.items[id]
    if not mine or PL.Stamp(e) > PL.Stamp(mine) then
      dst.items[id] = e
    end
  end
  local a, b = dst.scan, src.scan
  if type(b) == "table" and (type(a) ~= "table" or (finite(b.at) and b.at > (finite(a.at) and a.at or 0))) then
    dst.scan = b
  end
end

-- Brings the saved houses to the current keys: the houses of version 1 become legacy houses (tagged with
-- the faction of the scan, neutral = unknown) and aliased keys move into their target. Nothing is
-- dropped, houses that meet are merged. Safe to run again. Returns the number of houses moved.
function PL.MigrateHouses(prices)
  local houses = type(prices) == "table" and prices.houses
  if type(houses) ~= "table" then
    return 0
  end
  local keys = {}
  for key in pairs(houses) do
    keys[#keys + 1] = key
  end
  table.sort(keys, function(a, b)
    return tostring(a) < tostring(b)
  end)
  local moved = 0
  for _, key in ipairs(keys) do
    local realm, suffix = tostring(key):match("^(.*)%-([^%-]+)$")
    local target = realm and (OLD_HOUSES[suffix] or PL.KEY_ALIAS[suffix])
    local h = houses[key]
    if target and type(h) == "table" then
      local to = PL.HouseKey(realm, target)
      local mine = houses[to]
      if type(mine) ~= "table" or type(mine.items) ~= "table" then
        houses[to] = h
      elseif type(h.items) == "table" then
        PL.MergeHouse(mine, h)
      end
      houses[key] = nil
      moved = moved + 1
    end
  end
  return moved
end

-- Browse -------------------------------------------------------------------------------------------

-- The item id of an item key when it stands for one plain item: no suffix, no battle pet, no item
-- level (gear carries one). Gear counts as plain only at the base item level of its id (baseLevelOf,
-- optional, nil when unknown); any other level is an upgraded or scaled variant and would pass off as
-- the base item. A missing field counts as 0; a field that is there and not
-- readable rejects the key. `readable` (optional) is the caller's stricter test of a number. classOf
-- (optional) answers the item class of an id: only weapons and armor come in item level variants, so
-- the key of any other class (a recipe carries an item level) stays plain.
function PL.PlainItemId(key, readable, classOf, baseLevelOf)
  readable = readable or finite
  if type(key) ~= "table" or not readable(key.itemID) or not positiveInt(key.itemID) then
    return nil
  end
  for _, field in ipairs({ "itemSuffix", "battlePetSpeciesID", "itemLevel" }) do
    local v = key[field]
    if v ~= nil and not (readable(v) and v == 0) then
      local class = field == "itemLevel" and readable(v) and classOf and classOf(key.itemID) or nil
      local plainClass = type(class) == "number" and not PL.GEAR_CLASSES[class]
      local base = field == "itemLevel" and class and baseLevelOf and baseLevelOf(key.itemID) or nil
      local atBase = type(base) == "number" and base > 0 and v == base
      if not (plainClass or atBase) then
        return nil
      end
    end
  end
  return key.itemID
end

-- itemId, price of one browse result row (minPrice is the lowest unit price), nil when the row is
-- not a plain item or has no readable price.
function PL.BrowseRow(row, readable, classOf, baseLevelOf)
  readable = readable or finite
  if type(row) ~= "table" then
    return nil
  end
  local id = PL.PlainItemId(row.itemKey, readable, classOf, baseLevelOf)
  local price = row.minPrice
  if id and readable(price) and price >= 1 then
    return id, round(price)
  end
  return nil
end
