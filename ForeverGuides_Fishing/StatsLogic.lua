-- The figures of the fishing statistics: rates per hour, the catch rate, the value of the catches and the week
-- window. Pure: the session or ledger figures and a price function come in, plain tables come out.
--
-- A "figure set" is { catches, casts, hits?, secs, span?, items = { [itemId] = n }, start?, last?, stop? }:
-- a session as the store keeps it, a merge of sessions (L.Merge) or a ledger (L.FromLedger).
local _, fish = ...
if not fish.FG then
  return
end

local L = {}
fish.StatsLogic = L

L.HOUR = 3600
L.DAY = 86400

-- Per hour of `secs`, nil while there is no time to divide by.
function L.PerHour(amount, secs)
  if type(amount) ~= "number" or type(secs) ~= "number" or secs < 1 then
    return nil
  end
  return amount * L.HOUR / secs
end

-- The share of casts that brought something, nil without a cast. A ledger passes its hits (0 to 1), a session
-- its catches (items per cast, can pass 1).
function L.CatchRate(got, casts)
  if type(got) ~= "number" or type(casts) ~= "number" or casts < 1 then
    return nil
  end
  return got / casts
end

-- The time a figure set covers in seconds: its span when it has one, else start to stop (to `now` while it
-- runs), never less than the fished time.
function L.Duration(set, now)
  if set.span then
    return math.max(set.span, set.secs or 0)
  end
  local from = set.start or 0
  local to = set.stop or math.max(set.last or from, now or 0)
  return math.max(to - from, set.secs or 0)
end

-- The value of counts { [itemId] = n } with price(itemId) -> copper or nil. Returns the sum, and how many
-- different items had no price (they add nothing) of how many there are.
function L.Value(items, price)
  local sum, unknown, kinds = 0, 0, 0
  for id, n in pairs(items or {}) do
    kinds = kinds + 1
    local unit = price and price(id)
    if type(unit) == "number" then
      sum = sum + unit * n
    else
      unknown = unknown + 1
    end
  end
  return sum, unknown, kinds
end

-- { catches, casts, secs, duration, perHour, rate, value, valuePerHour, unknown } of one figure set.
-- valuePerHour is nil while no item is priced or there is no time.
function L.Summary(set, price, now)
  local duration = L.Duration(set, now)
  local value, unknown, kinds = L.Value(set.items, price)
  return {
    catches = set.catches or 0,
    casts = set.casts or 0,
    secs = set.secs or 0,
    duration = duration,
    perHour = L.PerHour(set.catches or 0, duration),
    rate = L.CatchRate(set.hits or set.catches or 0, set.casts or 0),
    value = value,
    valuePerHour = unknown < kinds and L.PerHour(value, duration) or nil,
    unknown = unknown,
  }
end

-- A figure set from a ledger (the all-time numbers of an account or a character).
function L.FromLedger(ledger)
  local out = { catches = 0, casts = 0, hits = 0, secs = ledger.secs or 0, span = ledger.secs or 0, items = {} }
  for id, item in pairs(ledger.items or {}) do
    out.items[id] = item.n
    out.catches = out.catches + item.n
  end
  for _, zone in pairs(ledger.zones or {}) do
    out.casts = out.casts + (zone.casts or 0)
    out.hits = out.hits + (zone.hits or 0)
  end
  return out
end

-- The finished sessions that ended inside the window of `days` days before `now` (7 is the week).
function L.Window(sessions, now, days)
  local from = now - (days or 7) * L.DAY
  local out = {}
  for _, session in ipairs(sessions or {}) do
    if (session.stop or session.last or 0) >= from then
      out[#out + 1] = session
    end
  end
  return out
end

-- One figure set from many sessions: the sums; the time is the sum of the session times.
function L.Merge(list, now)
  local out = { catches = 0, casts = 0, secs = 0, span = 0, items = {} }
  for _, session in ipairs(list) do
    out.catches = out.catches + (session.catches or 0)
    out.casts = out.casts + (session.casts or 0)
    out.secs = out.secs + (session.secs or 0)
    out.span = out.span + L.Duration(session, now)
    for id, n in pairs(session.items or {}) do
      out.items[id] = (out.items[id] or 0) + n
    end
  end
  return out
end

-- The fish of a figure set by value, biggest first: { id, n, unit, value }. Unpriced fish follow by count.
-- limit cuts the list (optional).
function L.TopFish(items, price, limit)
  local out = {}
  for id, n in pairs(items or {}) do
    local unit = price and price(id)
    out[#out + 1] = { id = id, n = n, unit = unit, value = type(unit) == "number" and unit * n or nil }
  end
  table.sort(out, function(a, b)
    local av, bv = a.value or -1, b.value or -1
    if av ~= bv then
      return av > bv
    end
    if a.n ~= b.n then
      return a.n > b.n
    end
    return a.id < b.id
  end)
  while limit and #out > limit do
    out[#out] = nil
  end
  return out
end
