-- Fishing helper, the events of the overview without the game: the window of the Stranglethorn Fishing Extravaganza
-- computed from the clock, and the choice of the fishing quests worth showing. Pure: the clock and the realm time
-- offset come in as numbers, the quest state as a function.
local _, fish = ...
if not fish.FG then
  return
end

local E = {}
fish.EventsLogic = E

local DAY, HOUR, MINUTE = 86400, 3600, 60

-- What the card says about the event. The quest of Riggle Bassbait is in the Forever quest list, the schedule, the
-- number of fish and the rule of the first turn-in are not checked against Forever.
E.FACTS = {
  item = 19807, -- Speckled Tastyfish
  count = 40,
  master = 15077, -- Riggle Bassbait
  apprentice = 15078, -- Jang
  quests = { master = 8193, apprentice = 8194 },
  map = 1434, -- Stranglethorn Vale, the position is Booty Bay
  x = 0.274,
  y = 0.769,
}

-- The limits and defaults of the event options. Weekdays count 1 Sunday to 7 Saturday, like os.date.
local function limits()
  return fish.Options.EVENT
end

-- A clean { weekday, hour, minutes } from the fishing options. A missing or damaged value falls back to the default.
function E.Spec(options)
  local out = {}
  for key, name in pairs({ weekday = "eventWeekday", hour = "eventHour", minutes = "eventMinutes" }) do
    local value = type(options) == "table" and fish.Options.CleanValue(name, options[name]) or nil
    out[key] = value == nil and limits()[name].default or value
  end
  return out
end

function E.IsDefault(spec)
  for key, name in pairs({ weekday = "eventWeekday", hour = "eventHour", minutes = "eventMinutes" }) do
    if spec[key] ~= limits()[name].default then
      return false
    end
  end
  return true
end

-- The weekday (1 Sunday to 7 Saturday) of a clock value in seconds since the epoch. 1 January 1970 was a Thursday.
local function weekdayOf(seconds)
  return (math.floor(seconds / DAY) + 4) % 7 + 1
end
E.Weekday = weekdayOf

-- The running window, or else the next one. `now` is UTC seconds, `offset` the seconds the realm clock is ahead of
-- UTC. Returns { start, stop (UTC seconds), running, secsToStart, secsToEnd }. A window may reach into the next day
-- or the next week; a window never overlaps the next one (the length is limited to a day).
function E.Window(now, offset, spec)
  local wall = now + (offset or 0)
  local days = math.floor(wall / DAY)
  -- The latest start at or before now: the start of this week's weekday, or the week before.
  local back = (weekdayOf(wall) - spec.weekday) % 7
  local start = (days - back) * DAY + spec.hour * HOUR
  if start > wall then
    start = start - 7 * DAY
  end
  local length = spec.minutes * MINUTE
  local running = wall < start + length
  if not running then
    start = start + 7 * DAY
  end
  local utcStart = start - (offset or 0)
  local utcStop = utcStart + length
  return {
    start = utcStart,
    stop = utcStop,
    running = running,
    secsToStart = math.max(0, utcStart - now),
    secsToEnd = math.max(0, utcStop - now),
  }
end

-- Days, hours, minutes and seconds of a number of seconds.
function E.Parts(seconds)
  seconds = math.max(0, math.floor(tonumber(seconds) or 0))
  return math.floor(seconds / DAY), math.floor(seconds / HOUR) % 24, math.floor(seconds / MINUTE) % 60, seconds % 60
end

-- "14:00" of a clock value at the realm.
function E.Clock(seconds, offset)
  local wall = math.floor(seconds + (offset or 0))
  return string.format("%02d:%02d", math.floor(wall / HOUR) % 24, math.floor(wall / MINUTE) % 60)
end

-- Quests --------------------------------------------------------------------------------------------------------------

-- The quests of the generated data this character can still do, in the order the card shows them: the ones for
-- the character's level first, then by level and id. A quest of the other faction and a finished one are left
-- out; the event quests can be repeated, so they stay. ctx: faction ("A", "H" or nil), level, skill, done(id).
-- Returns the list of { id, quest, ready (the level is reached) }.
function E.OpenQuests(quests, ctx)
  local out = {}
  for id, q in pairs(quests or {}) do
    local own = q.f == "" or ctx.faction == nil or q.f == ctx.faction
    local finished = q.k ~= "event" and type(ctx.done) == "function" and ctx.done(id) == true
    if own and not finished then
      out[#out + 1] = { id = id, quest = q, ready = (ctx.level or 0) >= q.l }
    end
  end
  table.sort(out, function(a, b)
    if a.ready ~= b.ready then
      return a.ready
    end
    if a.quest.l ~= b.quest.l then
      return a.quest.l < b.quest.l
    end
    return a.id < b.id
  end)
  return out
end
