-- Access requirements of instances, the pure side: filter, check per condition, totals and the
-- saved state per character. No game access, AccessView.lua reads the game and passes it in as
-- `env`. Data: ns.Data.Access (docs/ZUGANG-FORMAT.md).
--
-- env = {
--   itemCount(id) -> number|nil   live count of the current character,
--   inventory = snapshot|nil      stored inventory (InventoryLogic) of the character,
--   quest(id) -> boolean|nil      quest completed,
--   standing(id) -> number|nil    reputation standing 1..8,
--   level = number|nil,
-- }
-- A check returns "yes", "no" or "unknown" (value not readable); a note has no check (nil).
-- Steps (the quest graph of an instance, field `steps` of its entry) are read by Steps.
local _, ns = ...

local Logic = {}
ns.AccessLogic = Logic

Logic.KINDS = { item = true, quest = true, rep = true, level = true, note = true }
Logic.MAX_SAVED = 200
Logic.MAX_COUNT = 99
Logic.STEP_KINDS = { quest = "quest", item = "item", kill = "npc", level = "level", rep = "faction", interact = "npc" }
Logic.MAX_STEPS = 400

local function int(v, lo, hi)
  if type(v) ~= "number" or v ~= v or v < lo or v > hi then
    return nil
  end
  return math.floor(v)
end

-- A text or { en, de } of short strings (a zone or an own name), nil otherwise.
local function label(v)
  if type(v) == "string" and v ~= "" and #v <= 80 then
    return v
  end
  if type(v) == "table" then
    local en, de = type(v.en) == "string" and v.en or nil, type(v.de) == "string" and v.de or nil
    if (en and en ~= "" and #en <= 80) or (de and de ~= "" and #de <= 80) then
      return { en = en and #en <= 80 and en or nil, de = de and #de <= 80 and de or nil }
    end
  end
  return nil
end

-- The function result, nil when it is missing or fails.
local function call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, value = pcall(fn, ...)
  if not ok then
    return nil
  end
  return value
end

-- The valid conditions of a list for a faction ("A"/"H"/nil = all). opts.optional == false
-- leaves out the optional ones.
function Logic.Conditions(list, opts)
  opts = opts or {}
  local out = {}
  for _, c in ipairs(type(list) == "table" and list or {}) do
    if
      type(c) == "table"
      and Logic.KINDS[c.kind]
      and (opts.faction == nil or c.faction == nil or c.faction == opts.faction)
      and (opts.optional ~= false or not c.optional)
    then
      out[#out + 1] = c
    end
  end
  return out
end

function Logic.Check(cond, env)
  env = type(env) == "table" and env or {}
  local kind = cond.kind
  if kind == "note" then
    return nil
  end
  if kind == "level" then
    local need, have = int(cond.need, 1, 200), int(env.level, 1, 200)
    if not (need and have) then
      return "unknown"
    end
    return have >= need and "yes" or "no"
  end
  local id = int(cond.id, 1, 1e8)
  if not id then
    return "unknown"
  end
  if kind == "item" then
    local need = int(cond.need, 1, 1e6) or 1
    local have, read = 0, false
    local live = call(env.itemCount, id)
    if type(live) == "number" and live == live then
      have, read = live, true
    end
    if type(env.inventory) == "table" then
      local _, sum = ns.InventoryLogic.Counts(env.inventory, id)
      have, read = math.max(have, sum), true
    end
    if have >= need then
      return "yes"
    end
    return read and "no" or "unknown"
  elseif kind == "quest" then
    local done = call(env.quest, id)
    if type(done) ~= "boolean" then
      return "unknown"
    end
    return done and "yes" or "no"
  elseif kind == "rep" then
    local need, have = int(cond.need, 1, 8), int(call(env.standing, id), 1, 8)
    if not (need and have) then
      return "unknown"
    end
    return have >= need and "yes" or "no"
  end
  return "unknown"
end

-- { { cond, state } } in list order.
function Logic.Evaluate(conds, env)
  local rows = {}
  for i, c in ipairs(conds) do
    rows[i] = { cond = c, state = Logic.Check(c, env) }
  end
  return rows
end

-- Totals over the required conditions (not optional, no notes): done, total, unknown.
function Logic.Summary(rows)
  local done, total, unknown = 0, 0, 0
  for _, row in ipairs(rows) do
    if row.state and not row.cond.optional then
      total = total + 1
      if row.state == "yes" then
        done = done + 1
      elseif row.state == "unknown" then
        unknown = unknown + 1
      end
    end
  end
  return done, total, unknown
end

-- Number of required conditions (not optional, no notes) of a list from Conditions.
function Logic.Total(conds)
  local n = 0
  for _, c in ipairs(conds) do
    if c.kind ~= "note" and not c.optional then
      n = n + 1
    end
  end
  return n
end

-- The required rows that are not met yet (unknown ones included, they are not proven).
function Logic.Missing(rows)
  local out = {}
  for _, row in ipairs(rows) do
    if (row.state == "no" or row.state == "unknown") and not row.cond.optional then
      out[#out + 1] = row
    end
  end
  return out
end

-- Steps ---------------------------------------------------------------------------------

local function copyIds(list, known, id, notes)
  local out = {}
  for _, ref in ipairs(type(list) == "table" and list or {}) do
    if ref ~= id and known[ref] then
      out[#out + 1] = ref
    else
      notes[#notes + 1] = string.format("%s: unknown predecessor %s dropped", id, tostring(ref))
    end
  end
  return out
end

-- Drops the predecessor edges that close a cycle (depth first, in list order).
local function breakCycles(steps, notes)
  local byId, state = {}, {}
  for _, step in ipairs(steps) do
    byId[step.id] = step
  end
  local function visit(step)
    state[step.id] = 1
    for _, field in ipairs({ "pre", "preAny" }) do
      local list = step[field]
      for i = #(list or {}), 1, -1 do
        local ref = byId[list[i]]
        if state[ref.id] == 1 then
          notes[#notes + 1] = string.format("%s: predecessor %s closes a cycle, dropped", step.id, ref.id)
          table.remove(list, i)
          if #list == 0 then
            step[field] = nil
          end
        elseif not state[ref.id] then
          visit(ref)
        end
      end
    end
    state[step.id] = 2
  end
  for _, step in ipairs(steps) do
    if not state[step.id] then
      visit(step)
    end
  end
end

-- The validated steps of an instance entry (key = slug of the instance, or the instance table) as a copy, plus a list of notes for every
-- dropped item (bad step, unknown predecessor, cycle). Without steps: an empty list.
function Logic.Steps(key)
  if type(key) == "table" then
    key = ns.RefLogic.InstanceSlug(key)
  end
  local data = ns.Data and ns.Data.Access
  local entry = type(data) == "table" and data[key]
  local raw = type(entry) == "table" and entry.steps
  local out, notes, known = {}, {}, {}
  if type(raw) ~= "table" then
    return out, notes
  end
  for i, src in ipairs(raw) do
    local field = type(src) == "table" and Logic.STEP_KINDS[src.kind]
    local id = type(src) == "table" and src.id
    local valid = field
      and type(id) == "string"
      and id ~= ""
      and #id <= 40
      and not known[id]
      and #out < Logic.MAX_STEPS
      and (field == "faction" and int(src.faction, 1, 1e8) and int(src.standing, 1, 8) or int(src[field], 1, 1e8))
    if valid then
      known[id] = true
      out[#out + 1] = {
        id = id,
        kind = src.kind,
        quest = src.kind == "quest" and src.quest or nil,
        phase = src.kind == "quest" and (src.phase == "accept" or src.phase == "turnin") and src.phase or nil,
        item = src.kind == "item" and src.item or nil,
        count = src.kind == "item" and int(src.count, 1, 1e6) or nil,
        npc = field == "npc" and src.npc or nil,
        level = field == "level" and src.level or nil,
        faction = field == "faction" and src.faction or nil,
        standing = field == "faction" and src.standing or nil,
        side = (src.side == "A" or src.side == "H") and src.side or nil,
        inDungeon = src.inDungeon == true or nil,
        optional = src.optional == true or nil,
        zone = int(src.zone, 1, 1e8) or label(src.zone),
        name = label(src.name),
        pre = src.pre,
        preAny = src.preAny,
      }
    else
      notes[#notes + 1] = string.format("step #%d (%s) dropped", i, tostring(id))
    end
  end
  for _, step in ipairs(out) do
    step.pre = copyIds(step.pre, known, step.id, notes)
    step.preAny = copyIds(step.preAny, known, step.id, notes)
    step.pre = #step.pre > 0 and step.pre or nil
    step.preAny = #step.preAny > 0 and step.preAny or nil
  end
  breakCycles(out, notes)
  return out, notes
end

-- Saved state ---------------------------------------------------------------------------

-- A clean copy of a stored { [instanceKey] = { done, total, at } }; nil when nothing is left.
function Logic.CleanSaved(raw)
  if type(raw) ~= "table" then
    return nil
  end
  local out, count = {}, 0
  for key, v in pairs(raw) do
    if type(key) == "string" and key ~= "" and #key <= 60 and type(v) == "table" and count < Logic.MAX_SAVED then
      local total = int(v.total, 1, Logic.MAX_COUNT)
      local done = int(v.done, 0, total or 0)
      if total and done then
        out[key] = { done = done, total = total, at = int(v.at, 0, 1e11) or 0 }
        count = count + 1
      end
    end
  end
  return next(out) and out or nil
end

-- The stored state of an instance, nil when there is none or the number of conditions changed
-- since (the data was updated, the state is outdated).
function Logic.Saved(saved, key, expectedTotal)
  local v = type(saved) == "table" and saved[key]
  if type(v) == "table" and v.total == expectedTotal then
    return v
  end
  return nil
end
