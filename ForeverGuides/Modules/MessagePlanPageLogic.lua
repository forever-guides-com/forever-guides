-- Message planner page, pure part (no frames, no game calls): the editor draft and its conversion to and from
-- a stored message, minutes and seconds, the "next run" wording, the recipe picker list and the channel list
-- of the client. The widgets are in MessagePlanPage.lua.
local _, ns = ...
local ML = ns.MessagePlanLogic

local PL = {}
ns.MessagePlanPageLogic = PL

PL.MAX_TARGETS = 8
PL.MAX_RECIPES = 200
PL.MIN_MINUTES = ML.MIN_EVERY / 60
PL.MAX_MINUTES = 7 * 24 * 60

-- Whole minutes from a text field, nil for an empty or unreadable one.
function PL.ParseMinutes(text)
  local digits = tostring(text or ""):match("^%s*(%d+)%s*$")
  local n = digits and tonumber(digits)
  if not n then
    return nil
  end
  return math.min(n, PL.MAX_MINUTES)
end

-- A new message in the editor.
function PL.NewDraft()
  return {
    name = "",
    text = "",
    targets = { { kind = "GUILD" } },
    every = 10,
    startIn = 0,
    startDirty = true,
    duration = nil,
    active = false,
    auto = false,
  }
end

local function copyTargets(targets)
  local out = {}
  for i, t in ipairs(targets or {}) do
    out[i] = { kind = t.kind, target = t.target, fallback = t.fallback }
  end
  return out
end

-- The editor draft of a stored message: seconds become minutes, the start stays as it is until the player
-- changes it (saving a changed start restarts the schedule).
function PL.FromMessage(msg)
  return {
    id = msg.id,
    name = msg.name or "",
    text = msg.text or "",
    targets = copyTargets(msg.targets),
    every = msg.every and math.floor(msg.every / 60) or nil,
    startAt = msg.startAt,
    startDirty = false,
    duration = msg.duration,
    active = msg.active == true,
    auto = msg.auto == true,
    lastSent = msg.lastSent,
  }
end

-- Message for MP.Save. An active message without an own start begins now.
function PL.ToMessage(draft, now)
  local startAt = draft.startAt
  if draft.startDirty then
    startAt = draft.startIn ~= nil and (now + draft.startIn * 60) or nil
  end
  if draft.active and not startAt then
    startAt = now
  end
  local every = draft.every and draft.every > 0 and math.max(PL.MIN_MINUTES, draft.every) * 60 or nil
  return {
    id = draft.id,
    name = draft.name,
    text = draft.text,
    targets = copyTargets(draft.targets),
    every = every,
    startAt = startAt,
    duration = draft.duration and draft.duration > 0 and draft.duration or nil,
    active = draft.active,
    auto = draft.auto,
    lastSent = draft.lastSent,
  }
end

-- Page-side check before saving: "every" for an interval between 1 minute and the minimum, nil when fine.
function PL.Check(draft)
  local every = draft.every
  if every and every > 0 and every < PL.MIN_MINUTES then
    return "every"
  end
end

-- A stored message switched on again: the first run comes one interval from now, not at the old start.
function PL.Activate(msg, now)
  msg.active = true
  msg.startAt = now + (msg.every or 0)
  return msg
end

-- Copy of a stored message as a new one: no id, paused, nothing sent yet.
function PL.Duplicate(msg, suffix)
  local name = msg.name and msg.name ~= "" and (msg.name .. suffix) or nil
  local out = PL.FromMessage(msg)
  out.id, out.name, out.active, out.lastSent = nil, name or "", false, nil
  out.startAt, out.startDirty, out.startIn = nil, true, 0
  return out
end

-- Is there a target that runs without a click (the "send automatically" box needs one)?
function PL.CanAuto(targets)
  for _, t in ipairs(targets or {}) do
    if not ML.NeedsClick(t.kind) then
      return true
    end
  end
  return false
end

-- How far away an epoch is: "none" (nil), "due" (reached), "min" or "hour" with a whole number.
function PL.When(at, now)
  if not at then
    return "none"
  end
  local left = at - now
  if left <= 0 then
    return "due"
  elseif left < 3600 then
    return "min", math.max(1, math.ceil(left / 60))
  end
  return "hour", math.floor(left / 3600), math.floor((left % 3600) / 60)
end

-- Next run of one message (the earliest of its targets), nil when none is planned.
function PL.NextRun(msg)
  return ML.NextRun({ msg })
end

-- Key suffix of a MP.Save reason; an unknown reason reads as "unknown".
local REASONS = { every = true, text = true, targets = true, command = true, limit = true, storage = true }
function PL.ReasonKey(reason)
  return REASONS[reason] and reason or "unknown"
end

-- Names of the channels the client lists: GetChannelList returns (id, name, disabled) triples, handed in as
-- one table.
function PL.ChannelNames(list)
  local out, seen = {}, {}
  list = type(list) == "table" and list or {}
  for i = 1, #list - 1, 3 do
    local name, disabled = list[i + 1], list[i + 2]
    if type(name) == "string" and name ~= "" and not disabled and not seen[name] then
      seen[name] = true
      out[#out + 1] = name
    end
  end
  return out
end

-- Recipes of one profession for the picker: { spell, item, name } of the known ones whose name contains the
-- filter, sorted by name and cut at MAX_RECIPES. nameOf(recipe) gives the display name.
function PL.Recipes(list, known, nameOf, filter)
  local needle = tostring(filter or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local out = {}
  for _, r in ipairs(list or {}) do
    if known(r.s) then
      local name = nameOf(r)
      if needle == "" or name:lower():find(needle, 1, true) then
        out[#out + 1] = { spell = r.s, item = r.i, name = name, skill = type(r.sk) == "table" and r.sk[1] or nil }
      end
    end
  end
  table.sort(out, function(a, b)
    return a.name:lower() < b.name:lower()
  end)
  for i = #out, PL.MAX_RECIPES + 1, -1 do
    out[i] = nil
  end
  return out
end

-- Text with the line breaks of a pasted text turned into spaces (one message is one line).
function PL.OneLine(text)
  return (tostring(text or ""):gsub("[\r\n]+", " "))
end

-- Number of links in raw that the prepared text no longer has as links (ChatSafe reduced them to text).
function PL.LostLinks(raw, prepared)
  local function count(text)
    local n = 0
    for _ in tostring(text or ""):gmatch("|H[^|]*|h") do
      n = n + 1
    end
    return n
  end
  return math.max(0, count(raw) - count(prepared))
end
