-- Thanking buffs (Modules/Thanks.lua): the pure rules. Texts with the {name} and {spell} placeholders,
-- the per-caster cooldown and the queue that waits for the end of combat. No game calls.
local _, ns = ...

local TL = {}
ns.ThanksLogic = TL

TL.MODES = { "emote", "whisper", "say" }
TL.DEFAULT_MODE = "emote"
TL.EMOTE = "THANK"
-- Shorter auras are procs and short effects, nobody buffs for those.
TL.MIN_DURATION = 60
TL.COOLDOWN_MIN, TL.COOLDOWN_MAX, TL.COOLDOWN_DEFAULT = 1, 30, 5
-- A thanks that waited in combat is stale after this many seconds.
TL.QUEUE_MAX_AGE = 30
-- The chat limit of one message.
TL.MAX_TEXT = 255

function TL.CleanMode(value)
  for _, mode in ipairs(TL.MODES) do
    if value == mode then
      return mode
    end
  end
  return TL.DEFAULT_MODE
end

function TL.CleanCooldown(value)
  value = tonumber(value) or TL.COOLDOWN_DEFAULT
  return math.max(TL.COOLDOWN_MIN, math.min(TL.COOLDOWN_MAX, math.floor(value + 0.5)))
end

-- A name or spell goes into a chat line: no escape sequences from it.
local function plain(text)
  return (tostring(text or ""):gsub("|", ""))
end

-- Fills the placeholders. In "say" the line starts with the name unless the text has {name} itself.
function TL.Render(template, mode, name, spell)
  name, spell = plain(name), plain(spell)
  template = tostring(template or "")
  local named = template:find("{name}", 1, true) ~= nil
  local text = template
    :gsub("{name}", function()
      return name
    end)
    :gsub("{spell}", function()
      return spell
    end)
  if mode == "say" and not named then
    text = name .. ": " .. text
  end
  return (text:sub(1, TL.MAX_TEXT))
end

-- A buff worth a thanks: it lasts long enough (a number, not a secret value).
function TL.LongEnough(duration)
  return type(duration) == "number" and duration >= TL.MIN_DURATION
end

-- True once per caster and cooldown (seconds); the time is kept in `last` when it says yes.
function TL.Due(last, caster, now, cooldown)
  local before = last[caster]
  if before and now - before < cooldown then
    return false
  end
  last[caster] = now
  return true
end

-- The queue entries of a combat that are still fresh, oldest first. `queue` is emptied.
function TL.Drain(queue, now)
  local out = {}
  for _, entry in ipairs(queue) do
    if now - entry.at <= TL.QUEUE_MAX_AGE then
      out[#out + 1] = entry
    end
  end
  for i = #queue, 1, -1 do
    queue[i] = nil
  end
  return out
end
