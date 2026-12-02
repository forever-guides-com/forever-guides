-- Fishing helper, the saved data of the contests: ForeverGuidesFishingDB.contests = { v, current, history, best }.
-- current is the contest in progress (it survives /reload), history the last contests with their full tables,
-- best the personal best per mode. Pure functions on the table, the caller owns the saved variable.
local _, fish = ...
if not fish.FG then
  return
end

local S = {}
fish.ContestStore = S

S.VERSION = 1
S.MAX_HISTORY = 30
-- Seconds after its end a saved contest is still taken back at login.
S.KEEP = 6 * 3600

-- The table of the contests inside the saved variable, repaired when a field has the wrong type.
function S.Ensure(db)
  local c = type(db.contests) == "table" and db.contests or {}
  db.contests = c
  c.v = S.VERSION
  c.history = type(c.history) == "table" and c.history or {}
  c.best = type(c.best) == "table" and c.best or {}
  if type(c.current) ~= "table" then
    c.current = nil
  end
  return c
end

-- The state in progress is saved by reference: it is the live table, the game writes it out at logout.
function S.Save(c, st)
  c.current = st.id and st or nil
end

-- The saved contest, or nil when there is none, it has the wrong shape or it ended long ago.
function S.Load(c, now)
  local st = c.current
  if
    type(st) ~= "table"
    or type(st.id) ~= "string"
    or type(st.startAt) ~= "number"
    or type(st.dur) ~= "number"
    or type(st.players) ~= "table"
  then
    c.current = nil
    return nil
  end
  if now > (st.endedAt or st.startAt + st.dur) + S.KEEP then
    c.current = nil
    return nil
  end
  st.declined = type(st.declined) == "table" and st.declined or {}
  return st
end

-- Adds a finished contest (a ContestLogic.Summary) at the top. The same id replaces the older entry. Returns true
-- when it is a new personal best of its mode.
function S.Push(c, summary)
  for i = #c.history, 1, -1 do
    if c.history[i].id == summary.id then
      table.remove(c.history, i)
    end
  end
  table.insert(c.history, 1, summary)
  while #c.history > S.MAX_HISTORY do
    table.remove(c.history)
  end
  local mine = summary.mine
  local best = c.best[summary.mode]
  if mine and mine.points > 0 and (not best or mine.points > best.points) then
    c.best[summary.mode] = { points = mine.points, catches = mine.catches, id = summary.id, at = summary.startAt }
    return true
  end
  return false
end

function S.History(c)
  return c.history
end

function S.Find(c, id)
  for _, s in ipairs(c.history) do
    if s.id == id then
      return s
    end
  end
end

function S.Best(c, mode)
  return c.best[mode]
end
