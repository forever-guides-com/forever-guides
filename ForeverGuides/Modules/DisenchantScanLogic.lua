-- Pure rules of the disenchant list at the auction house (Modules/DisenchantScan.lua): what an item bought
-- at the lowest price is worth after disenchanting and selling the materials, the auction house cut of
-- the house, the filters and the order of the list. No game calls; prices arrive as functions.
local _, ns = ...
local DL, PL = ns.DisenchantLogic, ns.PriceDbLogic

local DSL = {}
ns.DisenchantScanLogic = DSL

-- Share the auction house keeps from a sale: the own faction house 5 %, a neutral house 15 %.
DSL.CUT_FACTION = 0.05
DSL.CUT_NEUTRAL = 0.15

DSL.QUALITIES = { 2, 3, 4 }
DSL.GOLD = 10000
DSL.MAX_GOLD = 99999
DSL.HOURS_MIN, DSL.HOURS_MAX = 1, 720
-- Rows the list paints at most (the best ones, the rest only counts).
DSL.MAX_ROWS = 100

DSL.DEFAULTS = {
  minProfit = 0,
  maxAgeHours = 24,
  qualities = { [2] = true, [3] = true, [4] = true },
}

local floor = math.floor

local function round(v)
  return floor(v + 0.5)
end

function DSL.FeeRate(house)
  return PL.IsNeutral(house) and DSL.CUT_NEUTRAL or DSL.CUT_FACTION
end

-- A whole number inside the limits from a text field, nil for anything that is no number.
function DSL.ParseNumber(text, lo, hi)
  local n = type(text) == "string" and text:match("^%s*(%d+)%s*$") and tonumber(text)
  if not n then
    return nil
  end
  return math.max(lo, math.min(hi, n))
end

-- The row of one item, or nil and why ("missing" = a material has no price, "cheap" = no usable buy price).
-- entry: saved price entry of the item, facts: { quality, materials } (materials from DisenchantLogic),
-- ctx: { cut, price(id) -> unit copper, time of that price }. Money in copper, after the cut; pct is the
-- profit in percent of the buy price, worst the value of the cheapest outcome of one disenchant.
function DSL.Row(id, entry, facts, ctx)
  local buy = type(entry) == "table" and entry.mn
  if not PL.Valid(entry) then
    return nil, "cheap"
  end
  local oldest = entry.tn
  local function price(materialId)
    local unit, at = ctx.price(materialId)
    if unit and type(at) == "number" and at < oldest then
      oldest = at
    end
    return unit
  end
  local expected, missing = DL.Expected(facts.materials, price)
  if missing > 0 then
    return nil, "missing"
  end
  local keep = 1 - ctx.cut
  local worst
  for _, m in ipairs(facts.materials) do
    if (m.chance or 0) > 0 then
      local value = m.min * ctx.price(m.id) * keep
      worst = worst and math.min(worst, value) or value
    end
  end
  local value = round(expected * keep)
  return {
    id = id,
    quality = facts.quality,
    buy = buy,
    value = value,
    profit = value - buy,
    pct = (value - buy) / buy * 100,
    worst = round(worst or 0),
    stamp = oldest,
  }
end

-- Best profit first; equal profit by percent, then item id so the order never jumps.
function DSL.Sort(rows)
  table.sort(rows, function(a, b)
    if a.profit ~= b.profit then
      return a.profit > b.profit
    end
    if a.pct ~= b.pct then
      return a.pct > b.pct
    end
    return a.id < b.id
  end)
  return rows
end

-- The rows that pass the filters, in the order they came. opts: minProfit (copper), maxAgeHours,
-- qualities ({ [quality] = true }).
function DSL.Filter(rows, opts, now)
  local out, limit = {}, opts.maxAgeHours * 3600
  for _, r in ipairs(rows) do
    if opts.qualities[r.quality] and r.profit >= opts.minProfit and now - r.stamp <= limit then
      out[#out + 1] = r
    end
  end
  return out
end

-- How many rows the filters hide, each row once by the first filter it fails (age, quality, profit), so
-- the numbers add up to what Filter leaves out.
function DSL.Hidden(rows, opts, now)
  local n, limit = { age = 0, quality = 0, profit = 0 }, opts.maxAgeHours * 3600
  for _, r in ipairs(rows) do
    if now - r.stamp > limit then
      n.age = n.age + 1
    elseif not opts.qualities[r.quality] then
      n.quality = n.quality + 1
    elseif r.profit < opts.minProfit then
      n.profit = n.profit + 1
    end
  end
  return n
end

-- Age of a price in whole minutes, never negative.
function DSL.AgeMinutes(now, stamp)
  return math.max(0, floor((now - stamp) / 60))
end
