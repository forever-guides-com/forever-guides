-- The data of the catch journal: what is stored, how it is kept small, how an older or damaged saved
-- table becomes a valid one. Pure, no game calls and no clock: times and names come from outside.
--
-- Shape of ForeverGuidesFishingDB.journal (schema version S.VERSION):
--   v        schema version
--   account  one ledger for everything the account caught
--   chars    [characterKey] = { name, realm, last, ledger, cur, sessions, goals }, one entry per character
--            (last = last seen)
-- A ledger holds
--   secs     seconds spent fishing (the length of the fishing channels)
--   items    [itemId] = { n, first, last, best, nm, zones = { [zoneKey] = { n, last, best } } }
--   zones    [zoneKey] = { n, casts, hits, secs, last, nm }
-- n is a count, first and last are server times in seconds, best is the most caught in one session.
-- A character also keeps
--   cur      the running session, nil between sessions
--   sessions the last S.LIMITS.sessions finished sessions, oldest first
--   goals    the goals of the player, the first one is the goal of the running session
-- A session is { start, last (stop in the finished ones), zone, catches, casts, secs, items = { [itemId] = n },
-- goal = { kind, target, item, value, done } (the result, set when it ends) }.
-- Every table has an upper limit (S.LIMITS), the oldest entries leave first.
local _, fish = ...
if not fish.FG then
  return
end

local S = {}
fish.CatchStore = S

S.VERSION = 2

-- Upper limits. A ledger of a character is smaller than the one of the account.
S.LIMITS = {
  items = 300,
  charItems = 150,
  zones = 80,
  zonesPerItem = 16,
  chars = 12,
  nameLength = 64,
  count = 1000000000,
  sessions = 20,
  sessionItems = 40,
  goals = 10,
}

-- Kinds of a goal: a number of catches, a value in copper, a time in seconds, a number of one fish.
S.GOAL_KINDS = { catches = true, gold = true, time = true, fish = true }

-- Steps from one schema version to the next: STEPS[v](journal) turns a table of version v into v + 1.
-- Version 2 only adds optional fields (secs, cur, sessions, goals) that the cleaning fills with empty values,
-- so the step keeps the table as it is and nothing of version 1 is lost.
S.STEPS = {
  [1] = function(raw)
    return raw
  end,
}

local function number(value)
  return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function whole(value, min, max)
  if not number(value) then
    return nil
  end
  value = math.floor(value)
  if value < min or value > max then
    return nil
  end
  return value
end

local function text(value)
  if type(value) ~= "string" or value == "" then
    return nil
  end
  if #value > S.LIMITS.nameLength then
    value = value:sub(1, S.LIMITS.nameLength)
  end
  return value
end

local function count(tbl)
  local n = 0
  for _ in pairs(tbl) do
    n = n + 1
  end
  return n
end

-- Ledgers ---------------------------------------------------------------------------------------------------------

function S.NewLedger()
  return { items = {}, zones = {}, secs = 0 }
end

function S.New()
  return { v = S.VERSION, account = S.NewLedger(), chars = {} }
end

-- Removes the entries with the oldest "last" until at most `limit` remain. `keep` is never removed.
local function trim(tbl, limit, keep)
  local n = count(tbl)
  if n <= limit then
    return
  end
  local order = {}
  for key, entry in pairs(tbl) do
    if key ~= keep then
      order[#order + 1] = { key = key, last = entry.last or 0, n = entry.n or 0, text = tostring(key) }
    end
  end
  table.sort(order, function(a, b)
    if a.last ~= b.last then
      return a.last < b.last
    end
    if a.n ~= b.n then
      return a.n < b.n
    end
    return a.text < b.text
  end)
  for i = 1, n - limit do
    tbl[order[i].key] = nil
  end
end

local function cleanZones(raw, limit)
  local out = {}
  if type(raw) ~= "table" then
    return out
  end
  for key, entry in pairs(raw) do
    if type(key) == "string" and type(entry) == "table" then
      local n = whole(entry.n, 1, S.LIMITS.count)
      if n then
        out[key] = {
          n = n,
          last = whole(entry.last, 0, 4e9) or 0,
          best = whole(entry.best, 0, S.LIMITS.count),
        }
      end
    end
  end
  trim(out, limit)
  return out
end

-- A valid ledger from whatever was stored.
function S.CleanLedger(raw, itemLimit)
  local out = S.NewLedger()
  if type(raw) ~= "table" then
    return out
  end
  if type(raw.items) == "table" then
    for id, entry in pairs(raw.items) do
      local n = type(entry) == "table" and whole(entry.n, 1, S.LIMITS.count)
      if whole(id, 1, 4e9) == id and n then
        out.items[id] = {
          n = n,
          first = whole(entry.first, 0, 4e9),
          last = whole(entry.last, 0, 4e9) or 0,
          best = whole(entry.best, 0, S.LIMITS.count),
          nm = text(entry.nm),
          zones = cleanZones(entry.zones, S.LIMITS.zonesPerItem),
        }
      end
    end
  end
  if type(raw.zones) == "table" then
    for key, entry in pairs(raw.zones) do
      if type(key) == "string" and type(entry) == "table" then
        local n = whole(entry.n, 0, S.LIMITS.count)
        if n then
          out.zones[key] = {
            n = n,
            casts = whole(entry.casts, 0, S.LIMITS.count) or 0,
            hits = whole(entry.hits, 0, S.LIMITS.count) or 0,
            secs = whole(entry.secs, 0, S.LIMITS.count) or 0,
            last = whole(entry.last, 0, 4e9) or 0,
            nm = text(entry.nm),
          }
        end
      end
    end
  end
  out.secs = whole(raw.secs, 0, S.LIMITS.count) or 0
  trim(out.items, itemLimit or S.LIMITS.items)
  trim(out.zones, S.LIMITS.zones)
  return out
end

-- Sessions and goals ----------------------------------------------------------------------------------------------

-- A valid goal or nil. The kind fish needs an item.
function S.CleanGoal(raw)
  if type(raw) ~= "table" or not S.GOAL_KINDS[raw.kind] then
    return nil
  end
  local target = whole(raw.target, 1, S.LIMITS.count)
  if not target then
    return nil
  end
  local item = whole(raw.item, 1, 4e9)
  if raw.kind == "fish" and not item then
    return nil
  end
  return {
    kind = raw.kind,
    target = target,
    item = raw.kind == "fish" and item or nil,
    value = whole(raw.value, 0, S.LIMITS.count),
    done = raw.done == true or nil,
  }
end

-- The counts of a session; the entries have no time, so the smallest counts leave first.
local function cleanSessionItems(raw)
  local out = {}
  if type(raw) ~= "table" then
    return out
  end
  for id, n in pairs(raw) do
    n = whole(n, 1, S.LIMITS.count)
    if whole(id, 1, 4e9) == id and n then
      out[id] = n
    end
  end
  if count(out) > S.LIMITS.sessionItems then
    local order = {}
    for id, qty in pairs(out) do
      order[#order + 1] = { id = id, n = qty }
    end
    table.sort(order, function(a, b)
      if a.n ~= b.n then
        return a.n > b.n
      end
      return a.id < b.id
    end)
    for i = S.LIMITS.sessionItems + 1, #order do
      out[order[i].id] = nil
    end
  end
  return out
end

-- A valid session or nil (a session without a start is no session).
function S.CleanSession(raw)
  if type(raw) ~= "table" then
    return nil
  end
  local start = whole(raw.start, 0, 4e9)
  if not start then
    return nil
  end
  local out = {
    start = start,
    last = math.max(start, whole(raw.last, 0, 4e9) or start),
    zone = text(raw.zone),
    catches = whole(raw.catches, 0, S.LIMITS.count) or 0,
    casts = whole(raw.casts, 0, S.LIMITS.count) or 0,
    secs = whole(raw.secs, 0, S.LIMITS.count) or 0,
    items = cleanSessionItems(raw.items),
    goal = S.CleanGoal(raw.goal),
  }
  if raw.stop ~= nil then
    out.stop = math.max(start, whole(raw.stop, 0, 4e9) or start)
    out.last = out.stop
  end
  return out
end

local function cleanSessions(raw)
  local out = {}
  if type(raw) == "table" then
    for _, entry in ipairs(raw) do
      local session = S.CleanSession(entry)
      if session then
        out[#out + 1] = session
      end
    end
  end
  while #out > S.LIMITS.sessions do
    table.remove(out, 1)
  end
  return out
end

local function cleanGoals(raw)
  local out = {}
  if type(raw) == "table" then
    for _, entry in ipairs(raw) do
      local goal = S.CleanGoal(entry)
      if goal and #out < S.LIMITS.goals then
        goal.value, goal.done = nil, nil
        out[#out + 1] = goal
      end
    end
  end
  return out
end

-- Migration -------------------------------------------------------------------------------------------------------

-- A valid journal from whatever is stored. Returns the journal and a status:
--   "fresh"     nothing usable was stored, a new journal
--   "ok"        the stored table had the current version (cleaned, limits applied)
--   "migrated"  the stored table was older and went through the steps
--   "newer"     the stored table is from a later version of the add-on: returned untouched, nothing may write it
function S.Migrate(raw, steps)
  steps = steps or S.STEPS
  if type(raw) ~= "table" or not number(raw.v) then
    return S.New(), "fresh"
  end
  local version = math.floor(raw.v)
  if version > S.VERSION then
    return raw, "newer"
  end
  if version < 1 then
    return S.New(), "fresh"
  end
  local migrated = false
  while version < S.VERSION do
    local step = steps[version]
    if type(step) ~= "function" then
      return S.New(), "fresh"
    end
    local ok, result = pcall(step, raw)
    if not ok or type(result) ~= "table" then
      return S.New(), "fresh"
    end
    raw, version, migrated = result, version + 1, true
    raw.v = version
  end
  local out = S.New()
  out.account = S.CleanLedger(raw.account, S.LIMITS.items)
  if type(raw.chars) == "table" then
    for key, entry in pairs(raw.chars) do
      if type(key) == "string" and type(entry) == "table" then
        out.chars[key] = {
          name = text(entry.name),
          realm = text(entry.realm),
          last = whole(entry.last, 0, 4e9) or 0,
          ledger = S.CleanLedger(entry.ledger, S.LIMITS.charItems),
          cur = S.CleanSession(entry.cur),
          sessions = cleanSessions(entry.sessions),
          goals = cleanGoals(entry.goals),
        }
      end
    end
    trim(out.chars, S.LIMITS.chars)
  end
  return out, migrated and "migrated" or "ok"
end

-- Recording --------------------------------------------------------------------------------------------------------

-- The key of a place: the map id when the game tells it, else the zone name. A place that is not known at all
-- gets one shared key so its catches are not lost.
function S.ZoneKey(zone)
  if type(zone) == "table" then
    if whole(zone.id, 1, 1e9) then
      return "m" .. whole(zone.id, 1, 1e9)
    end
    if text(zone.name) then
      return "n" .. text(zone.name)
    end
  end
  return "?"
end

local function zoneEntry(ledger, key, zone)
  local entry = ledger.zones[key]
  if not entry then
    entry = { n = 0, casts = 0, hits = 0, last = 0 }
    ledger.zones[key] = entry
  end
  local name = type(zone) == "table" and text(zone.name) or nil
  if name then
    entry.nm = name
  end
  return entry
end

local function addTo(ledger, limitItems, ev, zoneKey, zone, hit)
  local qty = whole(ev.qty, 1, S.LIMITS.count)
  local id = whole(ev.item, 1, 4e9)
  if not (qty and id) then
    return false
  end
  local time = whole(ev.time, 0, 4e9) or 0
  local item = ledger.items[id]
  if not item then
    item = { n = 0, first = time, last = time, zones = {} }
    ledger.items[id] = item
  end
  item.n = math.min(S.LIMITS.count, item.n + qty)
  item.first = item.first or time
  item.last = math.max(item.last or 0, time)
  local name = text(ev.name)
  if name then
    item.nm = name
  end
  if whole(ev.sessionItem, 0, S.LIMITS.count) then
    item.best = math.max(item.best or 0, whole(ev.sessionItem, 0, S.LIMITS.count))
  end
  local at = item.zones[zoneKey]
  if not at then
    at = { n = 0, last = time }
    item.zones[zoneKey] = at
  end
  at.n = math.min(S.LIMITS.count, at.n + qty)
  at.last = math.max(at.last or 0, time)
  if whole(ev.sessionZone, 0, S.LIMITS.count) then
    at.best = math.max(at.best or 0, whole(ev.sessionZone, 0, S.LIMITS.count))
  end
  local z = zoneEntry(ledger, zoneKey, zone)
  z.n = math.min(S.LIMITS.count, z.n + qty)
  z.last = math.max(z.last or 0, time)
  if hit then
    z.hits = math.min(S.LIMITS.count, z.hits + 1)
  end
  trim(item.zones, S.LIMITS.zonesPerItem, zoneKey)
  trim(ledger.items, limitItems, id)
  trim(ledger.zones, S.LIMITS.zones, zoneKey)
  return true
end

-- The ledger of a character, created on first use. Old characters leave when there are too many.
function S.CharLedger(journal, key, info)
  if type(key) ~= "string" or key == "" then
    return nil
  end
  local entry = journal.chars[key]
  if not entry then
    entry = { ledger = S.NewLedger(), last = 0, sessions = {}, goals = {} }
    journal.chars[key] = entry
  end
  entry.name = info and text(info.name) or entry.name
  entry.realm = info and text(info.realm) or entry.realm
  entry.last = info and whole(info.time, 0, 4e9) or entry.last or 0
  trim(journal.chars, S.LIMITS.chars, key)
  return entry.ledger
end

-- Writes one caught item into the account ledger and the one of the character.
-- ev: item, qty, time, name, sessionItem, sessionZone (the session totals after this catch), first (the
-- first item of a cast: counts the cast as a hit). zone: { id, name }. char: { key, name, realm }.
function S.Record(journal, char, zone, ev)
  local key = S.ZoneKey(zone)
  local ok = addTo(journal.account, S.LIMITS.items, ev, key, zone, ev.first == true)
  local mine = char and S.CharLedger(journal, char.key, { name = char.name, realm = char.realm, time = ev.time })
  if mine then
    addTo(mine, S.LIMITS.charItems, ev, key, zone, ev.first == true)
  end
  return ok
end

-- Counts one cast that began in a zone (the denominator of the hit rate).
function S.NoteCast(journal, char, zone, time)
  local key = S.ZoneKey(zone)
  local when = whole(time, 0, 4e9) or 0
  local function bump(ledger)
    local z = zoneEntry(ledger, key, zone)
    z.casts = math.min(S.LIMITS.count, z.casts + 1)
    z.last = math.max(z.last or 0, when)
    trim(ledger.zones, S.LIMITS.zones, key)
  end
  bump(journal.account)
  local mine = char and S.CharLedger(journal, char.key, { name = char.name, realm = char.realm, time = when })
  if mine then
    bump(mine)
  end
end

-- Adds the length of one fishing channel (seconds) to the ledgers and to the zone it ran in.
function S.NoteSecs(journal, char, zone, secs, time)
  secs = whole(secs, 1, 3600)
  if not secs then
    return
  end
  local key = S.ZoneKey(zone)
  local when = whole(time, 0, 4e9) or 0
  local function bump(ledger)
    ledger.secs = math.min(S.LIMITS.count, (ledger.secs or 0) + secs)
    local z = zoneEntry(ledger, key, zone)
    z.secs = math.min(S.LIMITS.count, (z.secs or 0) + secs)
    z.last = math.max(z.last or 0, when)
    trim(ledger.zones, S.LIMITS.zones, key)
  end
  bump(journal.account)
  local mine = char and S.CharLedger(journal, char.key, { name = char.name, realm = char.realm, time = when })
  if mine then
    bump(mine)
  end
end

-- Totals of a ledger: catches, different items, places.
function S.Totals(ledger)
  local total, kinds = 0, 0
  for _, item in pairs(ledger.items) do
    total = total + item.n
    kinds = kinds + 1
  end
  return { catches = total, kinds = kinds, places = count(ledger.zones), secs = ledger.secs or 0 }
end

-- The ledger to read: the account, or one character.
function S.Scope(journal, key)
  if key and journal.chars[key] then
    return journal.chars[key].ledger
  end
  return journal.account
end

-- A session: the counts since login, to find the best session of an item and of an item in a place.
function S.NewSession()
  local session = { items = {}, places = {} }
  -- Adds a catch, returns the session total of the item and of the item in the place.
  function session:Add(item, zoneKey, qty)
    self.items[item] = (self.items[item] or 0) + qty
    local place = self.places[zoneKey]
    if not place then
      place = {}
      self.places[zoneKey] = place
    end
    place[item] = (place[item] or 0) + qty
    return self.items[item], place[item]
  end
  return session
end

-- The saved sessions and goals of a character ---------------------------------------------------------------------

-- The entry of a character, created on first use, nil without a key.
local function charEntry(journal, key)
  if S.CharLedger(journal, key) then
    return journal.chars[key]
  end
  return nil
end

-- The running session of a character, nil when none runs.
function S.Current(journal, key)
  local entry = key and journal.chars[key]
  return entry and entry.cur or nil
end

-- Starts a session at `when` in a zone and returns it. A running one is replaced, end it first.
function S.StartSession(journal, key, zone, when)
  local entry = charEntry(journal, key)
  if not entry then
    return nil
  end
  when = whole(when, 0, 4e9) or 0
  entry.cur = {
    start = when,
    last = when,
    zone = S.ZoneKey(zone),
    catches = 0,
    casts = 0,
    secs = 0,
    items = {},
  }
  return entry.cur
end

-- What a running session notes. kind "cast": a cast began. "secs": a channel of a seconds ended.
-- "catch": a (qty) of the item b came in.
function S.NoteSession(session, kind, when, a, b)
  session.last = math.max(session.last, whole(when, 0, 4e9) or 0)
  if kind == "cast" then
    session.casts = math.min(S.LIMITS.count, session.casts + 1)
  elseif kind == "secs" then
    session.secs = math.min(S.LIMITS.count, session.secs + (whole(a, 0, 3600) or 0))
  elseif kind == "catch" then
    local qty, id = whole(a, 1, S.LIMITS.count), whole(b, 1, 4e9)
    if qty and id then
      session.catches = math.min(S.LIMITS.count, session.catches + qty)
      session.items[id] = math.min(S.LIMITS.count, (session.items[id] or 0) + qty)
    end
  end
end

-- Moves the running session into the ring (the oldest leave first) and returns it. `result` is the goal result
-- ({ kind, target, item, value, done }) or nil. A session without a cast is dropped and returns nil.
function S.EndSession(journal, key, result)
  local entry = key and journal.chars[key]
  local session = entry and entry.cur
  if not session then
    return nil
  end
  entry.cur = nil
  if session.casts == 0 and session.catches == 0 then
    return nil
  end
  session.stop, session.goal = session.last, S.CleanGoal(result)
  entry.sessions = entry.sessions or {}
  entry.sessions[#entry.sessions + 1] = session
  while #entry.sessions > S.LIMITS.sessions do
    table.remove(entry.sessions, 1)
  end
  return session
end

-- The finished sessions of a character, oldest first.
function S.Sessions(journal, key)
  local entry = key and journal.chars[key]
  return entry and entry.sessions or {}
end

-- The goals of a character (a list).
function S.Goals(journal, key)
  local entry = key and journal.chars[key]
  return entry and entry.goals or {}
end

-- Replaces the goals of a character with the valid ones of the list. Returns how many were kept.
function S.SetGoals(journal, key, list)
  local entry = charEntry(journal, key)
  if not entry then
    return 0
  end
  entry.goals = cleanGoals(list)
  return #entry.goals
end
