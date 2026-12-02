-- Message planner, pure part (no game calls): the model of a planned chat message, its normalization and
-- validation, which target is due when, the byte count of the text as the client takes it and the lookup of a
-- joined channel. Sending, storage and the reminder frame live in MessagePlan.lua.
--
-- Message: { id, name, text, targets = { { kind, target } }, every (seconds, nil = once or manual),
--   startAt (epoch of the first run, nil = manual only), duration (minutes after startAt, nil = until stopped),
--   active, auto, lastSent = { [targetKey] = epoch } }. A CHANNEL target may carry fallback (second channel name).
-- lastSent also records a skipped reminder, so a skipped run is not offered again before its next turn.
-- Kinds SAY, YELL and CHANNEL need a click of the player (hardware event); they never run on their own.
local _, ns = ...

local ML = {}
ns.MessagePlanLogic = ML

ML.MIN_EVERY = 120
ML.MIN_GAP = 60
-- Seconds between any two automatic sends, whatever the target.
ML.GLOBAL_GAP = 5
ML.KINDS = { "WHISPER", "PARTY", "RAID", "GUILD", "SAY", "YELL", "CHANNEL" }

local KNOWN, CLICK, NAMED = {}, { SAY = true, YELL = true, CHANNEL = true }, { WHISPER = true, CHANNEL = true }
for _, kind in ipairs(ML.KINDS) do
  KNOWN[kind] = true
end

-- The text exit: ns.ChatSafe, or the one a test hands in.
local function exit(safe)
  return safe or ns.ChatSafe
end

-- True for a kind that only a click may send.
function ML.NeedsClick(kind)
  return CLICK[kind] == true
end

-- True for a kind that needs a name (player or channel).
function ML.NeedsName(kind)
  return NAMED[kind] == true
end

local function trim(value)
  return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Key of a target inside lastSent and for the gap per target. Names compare without case.
function ML.TargetKey(target)
  return target.kind .. ":" .. (target.target or ""):lower()
end

local function number(value)
  return type(value) == "number" and value == value and value or nil
end

-- A clean copy. now (epoch) fills a missing startAt of a repeating active message with now + every.
function ML.Normalize(msg, now)
  msg = type(msg) == "table" and msg or {}
  local out = {
    id = msg.id ~= nil and tostring(msg.id) or nil,
    name = trim(msg.name),
    text = type(msg.text) == "string" and msg.text or "",
    targets = {},
    active = msg.active == true,
    lastSent = {},
  }
  local seen = {}
  for _, t in ipairs(type(msg.targets) == "table" and msg.targets or {}) do
    local kind = type(t) == "table" and type(t.kind) == "string" and t.kind:upper() or nil
    if kind and KNOWN[kind] then
      local entry = { kind = kind }
      if NAMED[kind] then
        entry.target = trim(t.target)
      end
      if kind == "CHANNEL" and trim(t.fallback) ~= "" then
        entry.fallback = trim(t.fallback)
      end
      if (not NAMED[kind] or entry.target ~= "") and not seen[ML.TargetKey(entry)] then
        seen[ML.TargetKey(entry)] = true
        out.targets[#out.targets + 1] = entry
      end
    end
  end
  local every = number(msg.every)
  out.every = every and every > 0 and math.max(ML.MIN_EVERY, math.floor(every)) or nil
  out.startAt = number(msg.startAt) and math.floor(msg.startAt) or nil
  local duration = number(msg.duration)
  out.duration = duration and duration > 0 and math.floor(duration) or nil
  if out.active and out.every and not out.startAt and number(now) then
    out.startAt = math.floor(now) + out.every
  end
  -- Automatic sending needs at least one target that may run without a click.
  out.auto = false
  if msg.auto == true then
    for _, t in ipairs(out.targets) do
      if not CLICK[t.kind] then
        out.auto = true
      end
    end
  end
  for key, at in pairs(type(msg.lastSent) == "table" and msg.lastSent or {}) do
    if type(key) == "string" and number(at) then
      out.lastSent[key] = at
    end
  end
  if out.name == "" then
    out.name = nil
  end
  return out
end

-- True, or false with the first failing rule: "text", "targets" (none or a name missing).
-- Call it on a normalized message; a text that is empty once the client has reduced it counts as empty.
function ML.Validate(msg, safe)
  if type(msg) ~= "table" then
    return false, "text"
  end
  local cs = exit(safe)
  local text = type(msg.text) == "string" and msg.text or ""
  if text:find("^%s*/") then
    return false, "command"
  end
  if text:find("^%s*$") or (cs and cs.Prepare(text):find("^%s*$")) then
    return false, "text"
  end
  if type(msg.targets) ~= "table" or #msg.targets == 0 then
    return false, "targets"
  end
  for _, t in ipairs(msg.targets) do
    if not KNOWN[t.kind] or (NAMED[t.kind] and trim(t.target) == "") then
      return false, "targets"
    end
  end
  return true
end

-- Does this target run on its own? Only for a message with auto on and a kind that needs no click.
function ML.RunsAuto(msg, target)
  return msg.auto == true and not CLICK[target.kind]
end

-- Epoch of the next run of one target, nil for none (inactive, manual only, once and already done).
function ML.TargetNext(msg, target)
  if not msg.active then
    return nil
  end
  local last = msg.lastSent and msg.lastSent[ML.TargetKey(target)]
  local at = msg.startAt
  if last then
    at = msg.every and last + msg.every or nil
  end
  if at and msg.duration and msg.startAt and at > msg.startAt + msg.duration * 60 then
    return nil
  end
  return at
end

-- Latest send or skip of this target over all messages.
local function lastAny(messages, key)
  local last
  for _, m in ipairs(messages) do
    local at = m.lastSent and m.lastSent[key]
    if at and (not last or at > last) then
      last = at
    end
  end
  return last
end

-- Earliest epoch at which the target may be used again (60 s after the last use of it by any message).
function ML.GapEnd(messages, target)
  local last = lastAny(messages, ML.TargetKey(target))
  return last and last + ML.MIN_GAP or nil
end

-- True when the global gap between two automatic sends is over at now.
function ML.GlobalOk(messages, now)
  for _, m in ipairs(messages) do
    for _, at in pairs(m.lastSent or {}) do
      if now < at + ML.GLOBAL_GAP then
        return false
      end
    end
  end
  return true
end

-- True when the gap per target is over at now.
function ML.GapOk(messages, target, now)
  local at = ML.GapEnd(messages, target)
  return at == nil or now >= at
end

-- What is due at now: a list of { message, target, key, due } oldest first. One entry per target, the later
-- messages of the same target wait for the gap. pending ["<id>\n<key>"] = true skips what already waits.
function ML.Due(messages, now, pending)
  local list = {}
  for _, m in ipairs(messages) do
    for _, t in ipairs(m.targets or {}) do
      local key = ML.TargetKey(t)
      local at = ML.TargetNext(m, t)
      if at and now >= at and not (pending and pending[tostring(m.id) .. "\n" .. key]) then
        list[#list + 1] = { message = m, target = t, key = key, due = at }
      end
    end
  end
  table.sort(list, function(a, b)
    if a.due ~= b.due then
      return a.due < b.due
    end
    return tostring(a.message.id) < tostring(b.message.id)
  end)
  local out, taken = {}, {}
  for _, item in ipairs(list) do
    if not taken[item.key] and ML.GapOk(messages, item.target, now) then
      taken[item.key] = true
      out[#out + 1] = item
    end
  end
  return out
end

-- Epoch of the next run over all messages (the gap counts), nil when nothing is planned.
function ML.NextRun(messages)
  local best
  for _, m in ipairs(messages) do
    for _, t in ipairs(m.targets or {}) do
      local at = ML.TargetNext(m, t)
      if at then
        local gap = ML.GapEnd(messages, t)
        at = gap and math.max(at, gap) or at
        if not best or at < best then
          best = at
        end
      end
    end
  end
  return best
end

-- The text as the client takes it.
function ML.Preview(text, safe)
  local cs = exit(safe)
  return cs and cs.Prepare(text) or ""
end

-- Bytes of the sent text, the limit, and whether the text had to be cut.
function ML.ByteCount(text, safe)
  local cs = exit(safe)
  local limit = cs and cs.MAX_BYTES or 255
  local full = cs and cs.Prepare(text, math.huge) or ""
  local sent = cs and cs.Prepare(text, limit) or ""
  return #sent, limit, #full > #sent, #full
end

-- Number of a joined channel, nil when the player has not joined it. getChannelName(name) is the game's
-- GetChannelName (returns the number, 0 for a channel that is not joined).
function ML.ResolveChannel(name, getChannelName)
  if type(name) ~= "string" or name == "" or type(getChannelName) ~= "function" then
    return nil
  end
  local ok, id = pcall(getChannelName, name)
  if ok and type(id) == "number" and id > 0 then
    return id
  end
  return nil
end

-- Next free id ("m1", "m2", ...) among the messages.
function ML.NextId(messages)
  local top = 0
  for _, m in ipairs(messages) do
    top = math.max(top, tonumber(tostring(m.id):match("^m(%d+)$")) or 0)
  end
  return "m" .. (top + 1)
end
