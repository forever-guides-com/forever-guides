-- Fishing helper, the contest core without the game: the wire format of the contest messages, the state of one
-- contest (none, invited, countdown, running, ended), scoring per mode, plausibility flags, the local valuation of
-- the reported items and the sortable leaderboard. All times are server seconds handed in by the caller. Prices come
-- in as functions, so every viewer values the same item counts with his own price source.
local _, fish = ...
if not fish.FG then
  return
end

local C = {}
fish.ContestLogic = C

C.PROTOCOL = "p1"
C.MODES = { "count", "value", "fish", "rare" }
local CODE = { count = "c", value = "v", fish = "f", rare = "r" }
local MODE_OF = {}
for mode, code in pairs(CODE) do
  MODE_OF[code] = mode
end

C.LIMITS = {
  MIN_DURATION = 60,
  MAX_DURATION = 6 * 3600,
  -- Longest wait between the offer and the start.
  MAX_LEAD = 600,
  MAX_ITEMS = 200,
  MAX_COUNT = 100000,
  MAX_SEQ = 10000000,
  -- Seconds without a report until a player counts as silent.
  STALE = 60,
  -- Plausibility: catches per minute and the slack of the jump check (catches).
  MAX_PER_MINUTE = 8,
  JUMP_PER_SECOND = 0.25,
  JUMP_SLACK = 1,
}
local L = C.LIMITS

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"

local function toB36(n)
  if n == 0 then
    return "0"
  end
  local out = ""
  while n > 0 do
    local d = n % 36
    out = DIGITS:sub(d + 1, d + 1) .. out
    n = (n - d) / 36
  end
  return out
end

local function fromB36(s, max)
  if type(s) ~= "string" or #s < 1 or #s > 8 or not s:find("^[0-9a-z]+$") then
    return nil
  end
  local n = tonumber(s, 36)
  return n and n <= max and n or nil
end

local function fromDec(s, max)
  if type(s) ~= "string" or #s < 1 or #s > 12 or not s:find("^%d+$") then
    return nil
  end
  local n = tonumber(s)
  return n and n <= max and n or nil
end

local function split(text)
  local out, from = {}, 1
  while true do
    local at = text:find(";", from, true)
    if not at then
      out[#out + 1] = text:sub(from)
      return out
    end
    out[#out + 1] = text:sub(from, at - 1)
    from = at + 1
  end
end

local function isCount(n)
  return type(n) == "number" and n == n and n >= 0 and n % 1 == 0
end

-- Wire format ---------------------------------------------------------------------------------------------------------

-- Contest id of the envelope, 4 characters 0-9a-z.
function C.NewId(random)
  random = random or math.random
  local out = {}
  for i = 1, 4 do
    local r = math.min(36, math.max(1, math.floor(tonumber(random(36)) or 1)))
    out[i] = DIGITS:sub(r, r)
  end
  return table.concat(out)
end

-- { [item id] = count } to "id:count,id:count" (base 36, sorted by id), and back. Decode returns the map and the
-- sum of the counts, nil for anything malformed.
function C.EncodeItems(items)
  local ids = {}
  for id, n in pairs(items or {}) do
    if isCount(id) and id > 0 and isCount(n) and n > 0 then
      ids[#ids + 1] = id
    end
  end
  table.sort(ids)
  local parts = {}
  for i, id in ipairs(ids) do
    parts[i] = toB36(id) .. ":" .. toB36(items[id])
  end
  return table.concat(parts, ",")
end

function C.DecodeItems(text)
  local items, total, n = {}, 0, 0
  if text == "" then
    return items, 0
  end
  local from = 1
  while from <= #text + 1 do
    local at = text:find(",", from, true) or #text + 1
    local id, count = text:sub(from, at - 1):match("^([0-9a-z]+):([0-9a-z]+)$")
    id, count = fromB36(id, 2 ^ 31), fromB36(count, L.MAX_COUNT)
    n = n + 1
    if not id or not count or id < 1 or count < 1 or items[id] or n > L.MAX_ITEMS then
      return nil
    end
    items[id], total = count, total + count
    from = at + 1
  end
  return items, total
end

local PLAIN = { J = true, Q = true, L = true, E = true, X = true }

-- Payload of one message type. S: { mode, dur, startAt, target, hostVer, rules }; C and F: { seq, catches, points,
-- items }; the others carry only the protocol version. Returns the text, or nil and the refused field.
function C.Encode(typ, v)
  local p = C.PROTOCOL
  if PLAIN[typ] then
    return p
  elseif typ == "S" then
    v = v or {}
    if not CODE[v.mode] then
      return nil, "mode"
    elseif not isCount(v.dur) or v.dur < L.MIN_DURATION or v.dur > L.MAX_DURATION then
      return nil, "dur"
    elseif not isCount(v.startAt) then
      return nil, "startAt"
    elseif v.target ~= nil and not (isCount(v.target) and v.target > 0) then
      return nil, "target"
    end
    local ver = tostring(v.hostVer or ""):gsub("[^%w%.%-]", ""):sub(1, 12)
    local rules = tostring(v.rules or ""):gsub("[^%w,%-]", ""):sub(1, 24)
    return table.concat({
      p,
      CODE[v.mode],
      v.dur,
      v.startAt,
      v.target and toB36(v.target) or "",
      ver,
      rules,
    }, ";")
  elseif typ == "C" or typ == "F" then
    v = v or {}
    if not isCount(v.seq) or v.seq > L.MAX_SEQ then
      return nil, "seq"
    elseif not isCount(v.catches) or not isCount(v.points) then
      return nil, "catches"
    end
    return table.concat({ p, toB36(v.seq), toB36(v.catches), toB36(v.points), C.EncodeItems(v.items) }, ";")
  end
  return nil, "typ"
end

-- Value of a payload, nil and the reason ("version" for another protocol, "format") otherwise.
function C.Decode(typ, payload)
  if type(payload) ~= "string" or #payload > 4000 then
    return nil, "format"
  end
  local f = split(payload)
  if f[1] ~= C.PROTOCOL then
    return nil, f[1] and f[1]:find("^p%d+$") and "version" or "format"
  end
  if PLAIN[typ] then
    if #f ~= 1 then
      return nil, "format"
    end
    return {}
  elseif typ == "S" then
    local mode, dur, startAt = MODE_OF[f[2]], fromDec(f[3], L.MAX_DURATION), fromDec(f[4], 4e9)
    local target = f[5] ~= "" and fromB36(f[5], 2 ^ 31) or nil
    if #f ~= 7 or not mode or not dur or dur < L.MIN_DURATION or not startAt or (f[5] ~= "" and not target) then
      return nil, "format"
    end
    if not f[6]:find("^[%w%.%-]*$") or not f[7]:find("^[%w,%-]*$") then
      return nil, "format"
    end
    return { mode = mode, dur = dur, startAt = startAt, target = target, hostVer = f[6], rules = f[7] }
  elseif typ == "C" or typ == "F" then
    local seq, catches, points = fromB36(f[2], L.MAX_SEQ), fromB36(f[3], 1e7), fromB36(f[4], 2 ^ 40)
    local items = #f == 5 and C.DecodeItems(f[5]) or nil
    if not seq or not catches or not points or not items then
      return nil, "format"
    end
    return { seq = seq, catches = catches, points = points, items = items, final = typ == "F" }
  end
  return nil, "format"
end

-- Scoring -------------------------------------------------------------------------------------------------------------

-- Points of one rare catch from the base chance of the fish in 1/100 percent (the unit of the places data).
function C.RareTier(chance)
  if type(chance) ~= "number" then
    return 1
  elseif chance >= 1000 then
    return 1
  elseif chance >= 200 then
    return 3
  elseif chance >= 50 then
    return 10
  end
  return 25
end

local function sum(items)
  local total = 0
  for _, n in pairs(items) do
    total = total + n
  end
  return total
end

-- Local valuation: vendor and auction value in copper from the item counts. An item without a price adds nothing;
-- the third result is how many items had no auction price.
function C.Valuate(items, vendorOf, ahOf)
  local vendor, ah, unknown = 0, 0, 0
  for id, n in pairs(items or {}) do
    vendor = vendor + n * (vendorOf and vendorOf(id) or 0)
    local price = ahOf and ahOf(id)
    if price then
      ah = ah + n * price
    else
      unknown = unknown + 1
    end
  end
  return vendor, ah, unknown
end

-- Points of an item list in a mode. deps: target (fish mode), vendor(id), chanceOf(id).
function C.Points(mode, items, deps)
  items, deps = items or {}, deps or {}
  if mode == "count" then
    return sum(items)
  elseif mode == "value" then
    return (C.Valuate(items, deps.vendor, nil))
  elseif mode == "fish" then
    return deps.target and items[deps.target] or 0
  elseif mode == "rare" then
    local points = 0
    for id, n in pairs(items) do
      points = points + n * C.RareTier(deps.chanceOf and deps.chanceOf(id))
    end
    return points
  end
  return 0
end

-- State ---------------------------------------------------------------------------------------------------------------

local function same(a, b)
  return a ~= nil and b ~= nil and a:lower() == b:lower()
end

-- A fresh state. `declined` survives a reset: the ids of offers the player turned down or left, so the next
-- state message of the host does not invite him again.
function C.New()
  return { players = {}, declined = {} }
end

local function clear(st)
  for _, key in ipairs({ "id", "host", "mode", "dur", "startAt", "target", "hostVer", "rules", "endedAt", "saved" }) do
    st[key] = nil
  end
  st.joined, st.players, st.cancelled = false, {}, nil
end

function C.EndAt(st)
  return st.id and (st.endedAt or st.startAt + st.dur) or nil
end

-- none, invited, countdown, running or ended at the given time. An offer nobody joined is gone when its time is over.
function C.Phase(st, now)
  if not st.id then
    return "none"
  elseif st.endedAt then
    return st.joined and "ended" or "none"
  elseif now >= st.startAt + st.dur then
    return st.joined and "ended" or "none"
  elseif not st.joined then
    return "invited"
  end
  return now < st.startAt and "countdown" or "running"
end

local function player(st, name, now)
  local p = st.players[name]
  if not p then
    p = { name = name, seq = 0, catches = 0, points = 0, items = {}, at = nil, joinedAt = now, flags = {} }
    st.players[name] = p
  end
  return p
end

local function take(st, id, host, o)
  clear(st)
  st.id, st.host, st.mode, st.dur, st.startAt = id, host, o.mode, o.dur, o.startAt
  st.target, st.hostVer, st.rules = o.target, o.hostVer or "", o.rules or ""
end

-- The player starts a contest: o = { mode, dur, startAt, target, hostVer, rules }. He is the host and a participant.
function C.Host(st, me, id, o, now)
  if C.Phase(st, now) ~= "none" and C.Phase(st, now) ~= "ended" then
    return false, "busy"
  elseif o.mode == "fish" and not o.target then
    return false, "target"
  end
  take(st, id, me, o)
  st.joined = true
  player(st, me, now)
  return true
end

-- A state message of a host (S). Returns true and "new" or "same", or false and the reason: busy (another contest
-- is on), declined, range (over or too far ahead), host (a state message of a stranger for a known id).
function C.Offer(st, host, id, o, now)
  if o.startAt + o.dur <= now or o.startAt > now + L.MAX_LEAD + o.dur then
    return false, "range"
  elseif st.id == id then
    return same(st.host, host) and true or false, same(st.host, host) and "same" or "host"
  elseif st.declined[id] then
    return false, "declined"
  end
  local phase = C.Phase(st, now)
  if phase ~= "none" and phase ~= "ended" then
    return false, "busy"
  end
  take(st, id, host, o)
  return true, "new"
end

function C.Join(st, me, now)
  local phase = C.Phase(st, now)
  if phase ~= "invited" and phase ~= "countdown" and phase ~= "running" then
    return false, "phase"
  end
  st.joined = true
  player(st, me, now)
  return true
end

local function drop(st)
  if st.id then
    st.declined[st.id] = true
  end
  clear(st)
end

function C.Decline(st)
  drop(st)
end

function C.Leave(st)
  drop(st)
end

function C.Reset(st)
  clear(st)
end

-- The host ended it early (E).
function C.End(st, now)
  if st.id and not st.endedAt then
    st.endedAt = math.min(now, st.startAt + st.dur)
    return true
  end
  return false
end

-- The host cancelled it (X): gone for everybody.
function C.Cancel(st)
  if st.id then
    st.declined[st.id] = true
    clear(st)
    st.cancelled = true
  end
end

function C.PlayerJoined(st, name, now)
  if st.joined and not st.endedAt then
    player(st, name, now)
  end
end

function C.PlayerLeft(st, name)
  st.players[name] = nil
end

-- A cumulative report (C or F) of another player about himself. The numbers must only grow. Returns true, or false
-- and why: phase, stale (seq fell), regress (a count fell). Unusual rates set a flag, never exclude.
function C.Report(st, name, m, now)
  if not st.joined then
    return false, "phase"
  end
  local p = player(st, name, now)
  -- The same seq is fine: the heartbeat and the final report repeat the last state.
  if p.final or (p.at and m.seq < p.seq) then
    return false, "stale"
  end
  for id, n in pairs(p.items) do
    if (m.items[id] or 0) < n then
      return false, "regress"
    end
  end
  local total = sum(m.items)
  if total ~= m.catches then
    p.flags.mismatch = true
  end
  local minutes = math.max(1, (now - st.startAt) / 60)
  if m.catches / minutes > L.MAX_PER_MINUTE then
    p.flags.rate = true
  end
  -- The first report of a player has no baseline (he may have reloaded), only the rate counts for it.
  if p.at and total - p.catches > (now - p.at) * L.JUMP_PER_SECOND + L.JUMP_SLACK then
    p.flags.jump = true
  end
  p.seq, p.catches, p.points, p.items, p.at = m.seq, total, m.points, m.items, now
  p.final = m.final == true
  return true
end

-- An own catch while the contest runs; `when` is a server time. Returns true when it counted.
function C.AddOwn(st, me, itemId, qty, when, now)
  if C.Phase(st, now) ~= "running" or when < st.startAt or when >= st.startAt + st.dur then
    return false
  end
  local p = player(st, me, now)
  p.items[itemId] = (p.items[itemId] or 0) + qty
  p.catches, p.seq, p.at = p.catches + qty, p.seq + 1, now
  return true
end

-- Leaderboard ---------------------------------------------------------------------------------------------------------

-- The sort key that belongs to a mode.
function C.DefaultSort(mode)
  return mode == "value" and "vendor" or (mode == "count" and "catches" or "points")
end

local DESC = { catches = true, vendor = true, ah = true, points = true }

-- Rows and the totals row. deps: me (own name), vendor(id), ah(id), chanceOf(id). sortKey: catches, vendor, ah,
-- points (all highest first), name or last (a recent report first). The rank follows the points of the mode, not
-- the sort. Values are computed here from the item counts, never taken from the sender.
function C.Board(st, now, deps, sortKey)
  deps = deps or {}
  local scoring = { target = st.target, vendor = deps.vendor, chanceOf = deps.chanceOf }
  local rows = {}
  local totals = { catches = 0, vendor = 0, ah = 0, points = 0, players = 0 }
  for name, p in pairs(st.players) do
    local isMe = deps.me ~= nil and same(name, deps.me)
    local vendor, ah, unknown = C.Valuate(p.items, deps.vendor, deps.ah)
    local row = {
      name = name,
      me = isMe,
      catches = p.catches,
      vendor = vendor,
      ah = ah,
      ahUnknown = unknown,
      points = C.Points(st.mode, p.items, scoring),
      items = p.items,
      flags = p.flags,
      at = p.at,
      silent = not isMe and (now - (p.at or p.joinedAt or now)) > L.STALE,
      final = p.final == true,
    }
    rows[#rows + 1] = row
    totals.catches, totals.vendor, totals.ah = totals.catches + row.catches, totals.vendor + vendor, totals.ah + ah
    totals.points, totals.players = totals.points + row.points, totals.players + 1
  end
  table.sort(rows, function(a, b)
    if a.points ~= b.points then
      return a.points > b.points
    elseif a.catches ~= b.catches then
      return a.catches > b.catches
    end
    return a.name:lower() < b.name:lower()
  end)
  local rank
  for i, row in ipairs(rows) do
    if i == 1 or row.points ~= rows[i - 1].points then
      rank = i
    end
    row.rank = rank
  end
  sortKey = sortKey or C.DefaultSort(st.mode)
  if sortKey == "name" then
    table.sort(rows, function(a, b)
      return a.name:lower() < b.name:lower()
    end)
  elseif sortKey == "last" then
    table.sort(rows, function(a, b)
      if (a.at or 0) ~= (b.at or 0) then
        return (a.at or 0) > (b.at or 0)
      end
      return a.name:lower() < b.name:lower()
    end)
  elseif DESC[sortKey] and sortKey ~= "points" then
    table.sort(rows, function(a, b)
      if a[sortKey] ~= b[sortKey] then
        return a[sortKey] > b[sortKey]
      elseif a.rank ~= b.rank then
        return a.rank < b.rank
      end
      return a.name:lower() < b.name:lower()
    end)
  end
  return rows, totals
end

-- Compact record of a finished contest for the history: the table with item counts and values as seen by the owner.
function C.Summary(st, board, totals, me)
  local rows, mine = {}, nil
  for i, row in ipairs(board) do
    rows[i] = {
      name = row.name,
      rank = row.rank,
      catches = row.catches,
      vendor = row.vendor,
      ah = row.ah,
      points = row.points,
      items = row.items,
      flags = next(row.flags) and row.flags or nil,
    }
    if row.me then
      mine = rows[i]
    end
  end
  return {
    id = st.id,
    host = st.host,
    mode = st.mode,
    target = st.target,
    dur = st.dur,
    startAt = st.startAt,
    endedAt = C.EndAt(st),
    me = me,
    mine = mine,
    players = #rows,
    rows = rows,
    totals = totals,
  }
end

-- Two summaries side by side: the own line of each (rank, points, catches, vendor, ah), the number of players and
-- the duration, with the difference b minus a. `sameMode` tells whether the points are comparable.
function C.Compare(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then
    return nil
  end
  local function line(s)
    local m = s.mine or {}
    return {
      rank = m.rank,
      points = m.points or 0,
      catches = m.catches or 0,
      vendor = m.vendor or 0,
      ah = m.ah or 0,
      players = s.players or 0,
      dur = s.dur or 0,
    }
  end
  local la, lb = line(a), line(b)
  local rows = {}
  for _, key in ipairs({ "rank", "points", "catches", "vendor", "ah", "players", "dur" }) do
    local va, vb = la[key], lb[key]
    rows[#rows + 1] = { key = key, a = va, b = vb, diff = va and vb and vb - va or nil }
  end
  return { sameMode = a.mode == b.mode, a = la, b = lb, rows = rows }
end
