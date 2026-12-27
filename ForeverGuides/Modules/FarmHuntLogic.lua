-- Farm hunt, pure side (no frames, no client calls): the hunt record of one item with its goal, the drops, the
-- kills of the creatures that drop it and the active seconds, the goal reached exactly once, the rates, the saved
-- forms, the history of finished hunts, the rules of a list of hunts (cap, one hunt per item, focus, scope) and the
-- share string with its strict reader. The wiring (events, waypoint, notices) is Modules/FarmHunt.lua.
local _, ns = ...
local XL = ns.XpLogic

local HL = {}
ns.FarmHuntLogic = HL

HL.HISTORY_MAX = 20
-- A hunt shorter than this (active seconds) leaves no history entry.
HL.MIN_SECONDS = 60
HL.GOAL_MAX = 9999
-- Yards from the hunting spot that count as "on site".
HL.ARRIVAL_YARDS = 80
-- Hunts a character runs at the same time (hunts switched off on the character do not count).
HL.CAP = 10
HL.NAME_MAX = 40
HL.SHARE_MAX = 200
HL.ITEM_MAX = 999999
HL.SHARE_TAG = "H1"

local function count(n)
  return type(n) == "number" and n == n and n >= 0 and n < math.huge and math.floor(n) or 0
end

-- A usable goal (1 to GOAL_MAX, whole number) or nil for "no goal".
function HL.Goal(n)
  if type(n) == "number" and n == n and n >= 1 and n < math.huge then
    return math.min(math.floor(n), HL.GOAL_MAX)
  end
  return nil
end

-- A hunt of an item, nil for an id that is no item.
function HL.New(itemId, name, goal, wall)
  if type(itemId) ~= "number" or itemId <= 0 then
    return nil
  end
  return {
    itemId = itemId,
    name = type(name) == "string" and name ~= "" and name or nil,
    goal = HL.Goal(goal),
    count = 0,
    kills = 0,
    active = 0,
    startedAt = wall,
    reached = false,
  }
end

-- Sets (or with nil removes) the goal. A goal the count already meets is no news, so it counts as reached.
function HL.SetGoal(h, goal)
  h.goal = HL.Goal(goal)
  h.reached = h.goal ~= nil and h.count >= h.goal
end

-- Books looted pieces of the hunted item. Returns true once, when this drop brings the count to the goal.
function HL.AddDrop(h, n)
  if type(n) ~= "number" or n < 1 then
    return false
  end
  h.count = h.count + math.floor(n)
  if h.goal and not h.reached and h.count >= h.goal then
    h.reached = true
    return true
  end
  return false
end

function HL.AddKill(h)
  h.kills = h.kills + 1
end

function HL.AddActive(h, seconds)
  if type(seconds) == "number" and seconds > 0 and seconds < math.huge then
    h.active = h.active + seconds
  end
end

-- { count, goal, fraction (0..1, nil without a goal), done }.
function HL.Progress(h)
  local goal = h.goal
  return {
    count = h.count,
    goal = goal,
    fraction = goal and math.min(h.count / goal, 1) or nil,
    done = goal ~= nil and h.count >= goal,
  }
end

-- Drops per active hour, nil until the hunt ran long enough for a rate.
function HL.PerHour(h)
  if h.active >= XL.MIN_RATE_SECONDS then
    return h.count * 3600 / h.active
  end
  return nil
end

-- Drops per kill of the hunted creatures (0..), nil without a kill.
function HL.Observed(h)
  if h.kills > 0 then
    return h.count / h.kills
  end
  return nil
end

-- Whether a distance in yards counts as arrived (nil when the distance is not known).
function HL.Arrived(yards)
  return type(yards) == "number" and yards <= HL.ARRIVAL_YARDS
end

-- Saved form --------------------------------------------------------------------------------------------------

function HL.Save(h)
  return {
    v = 2,
    id = h.id,
    itemId = h.itemId,
    name = h.name,
    goal = h.goal,
    count = h.count,
    kills = h.kills,
    active = h.active,
    startedAt = h.startedAt,
    reached = h.reached,
  }
end

-- A hunt from SavedVariables, nil when the table is not usable.
function HL.Load(raw)
  if type(raw) ~= "table" then
    return nil
  end
  local h = HL.New(raw.itemId, raw.name, raw.goal, type(raw.startedAt) == "number" and raw.startedAt or nil)
  if not h then
    return nil
  end
  h.count, h.kills, h.active = count(raw.count), count(raw.kills), count(raw.active)
  h.reached = h.goal ~= nil and (raw.reached == true or h.count >= h.goal)
  h.id = type(raw.id) == "string" and raw.id:match("^[cg]%d+$") and raw.id or nil
  h.scope = "char"
  return h
end

-- The account-wide definition of a global hunt, and the part of it that belongs to one character (the counts).
function HL.SaveDef(h)
  return { id = h.id, itemId = h.itemId, name = h.name, goal = h.goal, owner = h.owner }
end

function HL.SaveRec(h)
  return { count = h.count, kills = h.kills, active = h.active, startedAt = h.startedAt, reached = h.reached }
end

-- A global hunt of this character: the definition with the counts of this character. off = switched off here.
function HL.LoadGlobal(def, rec, off)
  if type(def) ~= "table" or type(def.id) ~= "string" or not def.id:match("^g%d+$") then
    return nil
  end
  local merged = { id = def.id, itemId = def.itemId, name = def.name, goal = def.goal }
  for _, key in ipairs({ "count", "kills", "active", "startedAt", "reached" }) do
    merged[key] = type(rec) == "table" and rec[key] or nil
  end
  local h = HL.Load(merged)
  if not h then
    return nil
  end
  h.scope, h.off = "global", off == true
  h.owner = type(def.owner) == "string" and def.owner or nil
  return h
end

-- History ---------------------------------------------------------------------------------------------------------

-- The line kept of a finished hunt.
function HL.Summary(h, wall)
  return {
    itemId = h.itemId,
    name = h.name,
    goal = h.goal,
    count = h.count,
    kills = h.kills,
    active = h.active,
    perHour = HL.PerHour(h),
    startedAt = h.startedAt,
    endedAt = wall,
    reached = h.reached,
  }
end

-- Newest last, at most HISTORY_MAX. Returns the summary when it was kept, nil for a hunt that was too short.
function HL.PushHistory(list, h, wall)
  if h.active < HL.MIN_SECONDS then
    return nil
  end
  local summary = HL.Summary(h, wall)
  list[#list + 1] = summary
  while #list > HL.HISTORY_MAX do
    table.remove(list, 1)
  end
  return summary
end

-- Valid entries of a saved history, at most the limit.
function HL.LoadHistory(raw)
  local out = {}
  for _, row in ipairs(type(raw) == "table" and raw or {}) do
    if type(row) == "table" and type(row.itemId) == "number" and type(row.count) == "number" then
      out[#out + 1] = row
    end
  end
  while #out > HL.HISTORY_MAX do
    table.remove(out, 1)
  end
  return out
end

-- Lists of hunts ----------------------------------------------------------------------------------------------

-- A hunt record is { id, scope ("char" | "global"), off (a global hunt switched off on this character), itemId, ... }.
function HL.Find(list, id)
  for _, h in ipairs(list) do
    if h.id == id then
      return h
    end
  end
  return nil
end

function HL.FindItem(list, itemId)
  for _, h in ipairs(list) do
    if h.itemId == itemId then
      return h
    end
  end
  return nil
end

function HL.ActiveCount(list)
  local n = 0
  for _, h in ipairs(list) do
    if not h.off then
      n = n + 1
    end
  end
  return n
end

-- First free id "<prefix><n>" (prefix "c" for char hunts, "g" for global ones) among the ids of `lists`.
function HL.NextId(prefix, ...)
  local taken = {}
  for _, list in ipairs({ ... }) do
    for _, h in ipairs(list) do
      taken[h.id] = true
    end
  end
  local n = 1
  while taken[prefix .. n] do
    n = n + 1
  end
  return prefix .. n
end

-- What a start or an import of an item does: "add" (a new hunt), "exists" (the item is hunted already, the hunt is
-- returned) or "cap" (the character runs HL.CAP hunts). A hunt switched off counts as existing: it is switched on
-- again, which needs a free slot.
function HL.PlanStart(list, itemId)
  local found = HL.FindItem(list, itemId)
  if found then
    if found.off and HL.ActiveCount(list) >= HL.CAP then
      return "cap", found
    end
    return "exists", found
  end
  if HL.ActiveCount(list) >= HL.CAP then
    return "cap"
  end
  return "add"
end

-- What an imported hunt does on top of PlanStart: "enable" when the own hunt of the item is switched off (it is
-- switched on again, its goal stays), "goal" / "goalAll" (a global hunt, the goal changes on every character) when
-- the shared goal is higher than the own one (or the own hunt has none), the other results as in PlanStart.
function HL.PlanImport(list, shared)
  local plan, found = HL.PlanStart(list, shared.itemId)
  if plan == "exists" and found.off then
    return "enable", found
  end
  if plan == "exists" and shared.goal and (not found.goal or shared.goal > found.goal) then
    return found.scope == "global" and "goalAll" or "goal", found
  end
  return plan, found
end

-- The hunt that gets the focus: `preferred` (an id) when it runs, else the hunt started last (the later one in the
-- list on a tie), nil without a running hunt.
function HL.PickFocus(list, preferred)
  local best
  for _, h in ipairs(list) do
    if not h.off then
      if h.id == preferred then
        return h.id
      end
      if not best or (h.startedAt or 0) >= (best.startedAt or 0) then
        best = h
      end
    end
  end
  return best and best.id or nil
end

-- Adds a hunt unless its id or its item is in the list already. Returns whether it was added.
function HL.Insert(list, h)
  if not h.id or HL.Find(list, h.id) or HL.FindItem(list, h.itemId) then
    return false
  end
  list[#list + 1] = h
  return true
end

-- Share -----------------------------------------------------------------------------------------------------------

-- A name for the wire: no control characters, no pipes or brackets (they break chat links), at most NAME_MAX
-- characters (never cut inside a UTF-8 character). nil for nothing usable.
function HL.CleanName(name)
  if type(name) ~= "string" then
    return nil
  end
  name = name:gsub("[%c|%[%]]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  local out, n = {}, 0
  for ch in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    n = n + 1
    if n > HL.NAME_MAX then
      break
    end
    out[n] = ch
  end
  name = table.concat(out)
  return name ~= "" and name or nil
end

-- The content of a share link: tag, item id, goal (0 = none) and name, without any count.
function HL.Pack(h)
  return string.format("%s;%d;%d;%s", HL.SHARE_TAG, h.itemId, h.goal or 0, HL.CleanName(h.name) or "")
end

-- Reads a received content strictly: { itemId, goal (nil without), name (nil without) } or nil.
function HL.Unpack(raw)
  if type(raw) ~= "string" or #raw > HL.SHARE_MAX then
    return nil
  end
  local item, goal, name = raw:match("^" .. HL.SHARE_TAG .. ";(%d+);(%d+);(.*)$")
  item, goal = tonumber(item), tonumber(goal)
  if not item or item < 1 or item > HL.ITEM_MAX or goal > HL.GOAL_MAX then
    return nil
  end
  return { itemId = item, goal = goal >= 1 and goal or nil, name = HL.CleanName(name) }
end

-- Text of the link behind its label: the name (the item id without one) and the goal.
function HL.Title(h)
  local name = HL.CleanName(h.name) or tostring(h.itemId)
  return h.goal and string.format("%s (%d)", name, h.goal) or name
end

-- Spots ---------------------------------------------------------------------------------------------------------------

-- The zones of an item to walk to, nearest first: FarmAreasLogic.ZonesForItem with the player's own map first
-- (then by the squared map distance of the spot), the others in the order of the rate. here = { map, x, y } or
-- nil. skip = list of map ids that are left out (the zones already visited).
function HL.Spots(D, itemId, here, skip)
  local left = {}
  for _, map in ipairs(skip or {}) do
    left[map] = true
  end
  local near, far = {}, {}
  for _, zone in ipairs(ns.FarmAreasLogic.ZonesForItem(D, itemId, here)) do
    if not left[zone.map] then
      if here and zone.map == here.map then
        zone.distance = (zone.spot.x - here.x) ^ 2 + (zone.spot.y - here.y) ^ 2
        near[#near + 1] = zone
      else
        far[#far + 1] = zone
      end
    end
  end
  table.sort(near, function(a, b)
    return a.distance < b.distance
  end)
  for _, zone in ipairs(far) do
    near[#near + 1] = zone
  end
  return near
end
