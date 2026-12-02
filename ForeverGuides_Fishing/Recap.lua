-- Fishing helper, the catch recap: one line for every catch, "+1 Fish, 14x today, 6c, goal 38/40". It shows as a toast
-- while the option recapPopup is on (default off). The general alert "fishing.catch" fires on every catch whatever
-- the option says; the player switches that alert on in the settings of the sounds and hints.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local L = FG.L
local Goals, Price, Store = fish.GoalsLogic, fish.Price, fish.CatchStore

local Recap = {}
fish.Recap = Recap

FG.AddLocale("enUS", {
  ["fish.recap.today"] = "%d× today",
  ["fish.recap.goal"] = "Goal %s/%s",
})
FG.AddLocale("deDE", {
  ["fish.recap.today"] = "%d× heute",
  ["fish.recap.goal"] = "Ziel %s/%s",
})

Recap.SECONDS = 4
local SEPARATOR = " \194\183 "

-- The seconds since midnight of `when`, nil without the client date function.
local function sinceMidnight(when)
  local date = rawget(_G, "date")
  local parts = type(date) == "function" and date("*t", when) or nil
  return type(parts) == "table" and (parts.hour * 3600 + parts.min * 60 + parts.sec) or nil
end

-- How many pieces of an item were caught since midnight: the sessions of this character that ended today and
-- the running one (a session that spans midnight counts whole).
function Recap.Today(itemId, when)
  local journal = fish.Recorder.Journal()
  local key = fish.Recorder.CharKey()
  local live = fish.Recorder.Session()
  local from = sinceMidnight(when)
  local total = 0
  if journal and key then
    for _, session in ipairs(Store.Sessions(journal, key)) do
      if from and (session.stop or session.last) >= when - from then
        total = total + (session.items[itemId] or 0)
      end
    end
  end
  return total + (live and live.items[itemId] or 0)
end

local function goalPart(when)
  local goals = fish.TabStats.Goals()
  local goal = goals[1]
  if not goal then
    return nil
  end
  local source = fish.Controller.Options().valueSource
  local value, target = Goals.Progress(goal, fish.TabStats.LiveSet(when), Price.Fn(source), when)
  value = math.floor(value)
  if goal.kind == "gold" then
    return string.format(L["fish.recap.goal"], fish.TabStats.Money(value) or "0", fish.TabStats.Money(target) or "0")
  elseif goal.kind == "time" then
    return string.format(L["fish.recap.goal"], fish.TabStats.Clock(value), fish.TabStats.Clock(target))
  end
  return string.format(L["fish.recap.goal"], value, target)
end

-- The line of a catch.
function Recap.Text(itemId, qty, when)
  local parts = { string.format("+%d %s", qty, fish.Game.FishName(itemId)) }
  parts[#parts + 1] = string.format(L["fish.recap.today"], Recap.Today(itemId, when))
  local unit = Price.Fn(fish.Controller.Options().valueSource)(itemId)
  local worth = unit and fish.TabStats.Money(unit * qty)
  if worth then
    parts[#parts + 1] = worth
  end
  parts[#parts + 1] = goalPart(when)
  return table.concat(parts, SEPARATOR)
end

function Recap.OnCatch(itemId, qty, _, when)
  local alerts, toast = rawget(FG, "Alerts"), rawget(FG, "Toast")
  local text = Recap.Text(itemId, qty, when)
  if alerts and alerts.Fire then
    alerts.Fire("fishing.catch", { text = text, item = itemId, qty = qty })
  end
  if fish.Controller.Options().recapPopup and toast and toast.Show then
    toast.Show(text, "info", { duration = Recap.SECONDS })
  end
end

FG.On("FG_FISHING_CATCH", function(_, ...)
  FG.Safe("fishing-recap", Recap.OnCatch, ...)
end)
