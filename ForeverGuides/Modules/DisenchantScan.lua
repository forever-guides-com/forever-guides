-- The disenchant list at the auction house, game side: walks the saved prices of the house in slices
-- (PriceDb.Items), asks the item cache for weapons and armor and keeps the rows of
-- DisenchantScanLogic per house and scan time. The list tab (Modules/AuctionDisenchant.lua) only reads
-- DS.State(); nothing here buys, bids or sends a query of its own except the gentle load requests for
-- gear the client does not know yet (a few per run, each item once per session).
local _, ns = ...
local DL, DSL, PL = ns.DisenchantLogic, ns.DisenchantScanLogic, ns.PriceDbLogic

local DS = {}
ns.DisenchantScan = DS

DS.SLICE = 200
DS.SLICE_DELAY = 0.02
-- Load requests for unknown gear per run; the answers (GET_ITEM_INFO_RECEIVED) start the next run.
DS.MAX_REQUESTS = 120
DS.MORE_DELAY = 2
DS.UPDATE_DELAY = 5

-- [itemId] = false (cannot be disenchanted) | { quality, materials }
local facts = {}
local asked = {}
-- built: the finished list { key, rows, ... }, job: the run in progress, stale: prices changed since.
local state = { built = nil, job = nil, stale = false, watching = false }

function DS.Enabled()
  return ns.Store.get("settings.disenchantScan") ~= false
end

local function method(tableName, name)
  local t = rawget(_G, tableName)
  local f = type(t) == "table" and t[name] or rawget(_G, name)
  return type(f) == "function" and f or nil
end

local function now()
  local f = rawget(_G, "GetServerTime")
  local ok, t = pcall(f or ns.U.now)
  return ok and ns.ItemInfo.readable(t) and t or ns.U.now()
end
DS.Now = now

local function after(delay, fn)
  local timer = rawget(_G, "C_Timer")
  if type(timer) == "table" and type(timer.After) == "function" then
    timer.After(delay, fn)
    return true
  end
  return false
end

-- Facts of an item: false when it is no gear we can disenchant, nil while the client has no data yet.
local function itemFacts(id, budget)
  local known = facts[id]
  if known ~= nil then
    return known
  end
  local instant = method("C_Item", "GetItemInfoInstant")
  if not instant then
    return nil
  end
  local ok, _, _, _, _, _, class = pcall(instant, id)
  if not (ok and ns.ItemInfo.readable(class)) then
    return nil
  end
  if not PL.GEAR_CLASSES[class] then
    facts[id] = false
    return false
  end
  local get = method("C_Item", "GetItemInfo")
  if not get then
    return nil
  end
  -- name, link, quality, item level
  local good, _, _, quality, level = pcall(get, id)
  if good and ns.ItemInfo.readable(quality) and ns.ItemInfo.readable(level) then
    local materials = DL.Materials(class, quality, level)
    facts[id] = materials and { quality = quality, materials = materials } or false
    return facts[id]
  end
  if not asked[id] and budget.requests > 0 then
    asked[id] = true
    budget.requests = budget.requests - 1
    local request = method("C_Item", "RequestLoadItemDataByID")
    if request then
      pcall(request, id)
    end
  end
  return nil
end

local function house()
  local db = ns.PriceDb
  return db.House() or db.OwnHouse()
end

local function keyOf(h)
  local scan = h and ns.PriceDb.LastScan(h)
  return h and (h .. ":" .. (scan and scan.at or 0)) or nil
end

local function priceReader(h)
  local memo = {}
  return function(id)
    local m = memo[id]
    if m == nil then
      local e = ns.PriceDb.Get(id, h)
      m = e and { e.min, e.minAt } or false
      memo[id] = m
    end
    if m then
      return m[1], m[2]
    end
  end
end

local function finish(job)
  if job ~= state.job then
    return
  end
  state.job = nil
  state.built = {
    key = job.key,
    house = job.house,
    cut = job.cut,
    rows = DSL.Sort(job.rows),
    at = job.at,
    builtAt = now(),
    missing = job.missing,
    pending = job.pending,
    requested = DS.MAX_REQUESTS - job.budget.requests,
  }
  ns.Emit("FG_DESCAN_UPDATED")
end

local function step(job)
  if job ~= state.job then
    return
  end
  local ids, budget = job.ids, job.budget
  local last = math.min(#ids, job.index + DS.SLICE)
  for i = job.index + 1, last do
    local id = ids[i]
    local f = itemFacts(id, budget)
    if f then
      local row, why = DSL.Row(id, job.items[id], f, job.ctx)
      if row then
        job.rows[#job.rows + 1] = row
      elseif why == "missing" then
        job.missing = job.missing + 1
      end
    elseif f == nil then
      job.pending = job.pending + 1
    end
  end
  job.index = last
  if last >= #ids then
    finish(job)
  elseif not after(DS.SLICE_DELAY, function()
    ns.Safe("descan-step", step, job)
  end) then
    step(job)
  end
end

-- Starts the calculation for the house of the visit unless the list of this house and scan is current.
-- force: also when it is. Returns true when a run was started.
function DS.Request(force)
  if state.job or not DS.Enabled() then
    return false
  end
  local h = house()
  local key = keyOf(h)
  local built = state.built
  if built and built.key == key and not state.stale and not force then
    return false
  end
  state.stale = false
  local items = h and ns.PriceDb.Items(h)
  if not (h and items) then
    state.built =
      { key = key, rows = {}, missing = 0, pending = 0, requested = 0, cut = DSL.FeeRate(h), builtAt = now() }
    ns.Emit("FG_DESCAN_UPDATED")
    return false
  end
  local ids = {}
  for id in pairs(items) do
    ids[#ids + 1] = id
  end
  local scan = ns.PriceDb.LastScan(h)
  local cut = DSL.FeeRate(h)
  state.job = {
    key = key,
    house = h,
    cut = cut,
    at = scan and scan.at or nil,
    items = items,
    ids = ids,
    index = 0,
    rows = {},
    missing = 0,
    pending = 0,
    budget = { requests = DS.MAX_REQUESTS },
    ctx = { cut = cut, price = priceReader(h) },
  }
  step(state.job)
  return true
end

-- { rows, house, cut, at, builtAt, missing, pending, building, total }: the last finished list (rows sorted by
-- profit, nil before the first one), building = a run is on, missing = items left out for a missing
-- material price, pending = gear the client has not told yet. Requests of a run that asked the client
-- for items start one more run when the answers arrive.
function DS.State()
  local b = state.built
  local job = state.job
  return {
    rows = b and b.rows or nil,
    house = b and b.house,
    cut = b and b.cut,
    at = b and b.at,
    builtAt = b and b.builtAt,
    missing = b and b.missing or 0,
    pending = b and b.pending or 0,
    building = job ~= nil,
    done = job and job.index or 0,
    total = job and #job.ids or 0,
  }
end

-- The list tab says whether it is on screen: only then prices that change or items that arrive trigger a
-- new run.
function DS.SetWatching(on)
  state.watching = on == true
end

-- The same filters for every view, kept for the session.
local filters = {
  minProfit = DSL.DEFAULTS.minProfit,
  maxAgeHours = DSL.DEFAULTS.maxAgeHours,
  qualities = { [2] = true, [3] = true, [4] = true },
}

function DS.Filters()
  return filters
end

-- The rows that pass the filters (all of them, the caller cuts the list to what it paints).
function DS.Shown()
  local rows = state.built and state.built.rows
  return rows and DSL.Filter(rows, filters, now()) or {}
end

-- Forgets everything (tests, deleted price data).
function DS.Reset()
  state.built, state.job, state.stale = nil, nil, false
  facts, asked = {}, {}
end

ns.On("FG_PRICES_UPDATED", function()
  state.stale = true
  if state.watching then
    ns.Debounce("descan-update", DS.UPDATE_DELAY, function()
      DS.Request()
    end)
  end
end)

ns.On("GET_ITEM_INFO_RECEIVED", function()
  local b = state.built
  if state.watching and b and b.requested > 0 and not state.job then
    ns.Debounce("descan-more", DS.MORE_DELAY, function()
      DS.Request(true)
    end)
  end
end)
