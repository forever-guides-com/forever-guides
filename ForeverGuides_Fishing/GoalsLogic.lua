-- The goal of a fishing session: how far the session is and whether it is done. Pure. A goal is
-- { kind, target, item } as the store keeps it:
--   catches  target catches
--   gold     target copper worth of catches (with the price function the caller gives)
--   time     target seconds of session time
--   fish     target pieces of the fish `item`
local _, fish = ...
if not fish.FG then
  return
end

local L = {}
fish.GoalsLogic = L

-- The kinds in the order of the goal dialog.
L.KINDS = { "catches", "gold", "time", "fish" }

-- How far a session is: value, target, fraction (0 to 1) and done.
-- session: a figure set (see StatsLogic). price: price(itemId) -> copper, needed by "gold". now: the clock
-- for the time of a running session.
function L.Progress(goal, session, price, now)
  local stats = fish.StatsLogic
  local value = 0
  if goal.kind == "catches" then
    value = session.catches or 0
  elseif goal.kind == "gold" then
    value = (stats.Value(session.items, price))
  elseif goal.kind == "time" then
    value = stats.Duration(session, now)
  elseif goal.kind == "fish" then
    value = (session.items or {})[goal.item] or 0
  end
  local target = goal.target or 0
  local fraction = target > 0 and math.min(1, value / target) or 0
  return value, target, fraction, target > 0 and value >= target
end

-- The goal with its result as the store keeps it with a finished session: { kind, target, item, value, done }.
function L.Result(goal, session, price, now)
  local value, _, _, done = L.Progress(goal, session, price, now)
  return { kind = goal.kind, target = goal.target, item = goal.item, value = math.floor(value), done = done }
end
