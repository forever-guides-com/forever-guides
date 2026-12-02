-- Fishing helper, the contest on the message line (function "fishContest", channel kind group) and the public API
-- for the contest page: Start, Join, Decline, Leave, End, Reset, Rematch, State, Board, History, Compare.
-- There is no server: everybody builds the table from the cumulative reports (C) of the others, the host only
-- decides S (offer and state), E (end early) and X (cancel). Messages (payload starts with the protocol version):
--   S offer/state of the host   J join   C own cumulative state, at most one per 10 s   F the same at the end
--   E end early (host)   X cancel (host)   Q "state please" (after a reload)   L leave (the farewell)
-- Own catches arrive as FG_FISHING_CATCH(itemId, qty, zoneKey, when). Every change fires FG_FISHING_CONTEST(phase).
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local Logic, Store = fish.ContestLogic, fish.ContestStore
local Comm, Consent, PN = FG.Comm, FG.Consent, FG.PlayerName

local K = {}
fish.Contest = K

local FN = "fishContest"
K.FN = FN
-- Seconds between two reports, and between two reports while nothing changes (so a quiet player is not "silent").
K.REPORT_GAP = 10
K.HEARTBEAT = 30
K.COUNTDOWNS = { 30, 60, 120 }

local st, contests
local lastPhase, lastReport = nil, nil
local ticking = false

local function game()
  return fish.Game
end

-- Replaceable in tests: server seconds, a timer and a random number from 0 to 1.
K.clock = function()
  return game().Epoch()
end
K.after = function(delay, fn)
  return game().After(delay, fn)
end
K.random = math.random

local function now()
  return K.clock()
end

local function me()
  return PN.Self()
end

-- Prices ----------------------------------------------------------------------------------------------------------------

local function vendorPrice(id)
  local g = game()
  if g and type(g.SellPrice) == "function" then
    return g.SellPrice(id)
  end
  local get = rawget(_G, "GetItemInfo")
  if type(get) ~= "function" then
    return nil
  end
  local ok, _, _, _, _, _, _, _, _, _, _, sell = pcall(get, id)
  return ok and type(sell) == "number" and sell or nil
end

-- Own auction price source: what the player has seen at the house, then the price add-on he may have.
local function auctionPrice(id)
  local own = FG.PriceDb and FG.PriceDb.Unit(id)
  return own or (FG.PriceSourceAddon and FG.PriceSourceAddon.Unit(id)) or nil
end

local chances
-- Highest base chance of a fish over all open water areas, in 1/100 percent (the common case decides the tier).
local function chanceOf(id)
  if not chances then
    chances = {}
    if fish.FishLogic and fish.PlacesData then
      local index = fish.FishLogic.Index(fish.PlacesData, fish.PoolsData)
      for fishId, entry in pairs(index.byId) do
        chances[fishId] = entry.areas[1] and entry.areas[1].chance or nil
      end
    end
  end
  return chances[id]
end

-- Replaceable in tests.
K.deps = { vendor = vendorPrice, ah = auctionPrice, chanceOf = chanceOf }

local function valueDeps()
  return { me = me(), vendor = K.deps.vendor, ah = K.deps.ah, chanceOf = K.deps.chanceOf }
end

-- Sending ---------------------------------------------------------------------------------------------------------------

-- Everything goes to the group. A refused send (combat, queue full) is not an error here: the next tick tries
-- again for the reports, the rest is repeated by the answer to Q.
local function send(typ, v, priority)
  local payload = Logic.Encode(typ, v)
  if not payload or not st.id then
    return false
  end
  return Comm.Send(FN, typ, payload, "group", nil, { priority = priority or "reply", id = st.id })
end

local function ownState()
  local p = st.players[me()]
  if not p then
    return nil
  end
  local points = Logic.Points(st.mode, p.items, { target = st.target, vendor = K.deps.vendor, chanceOf = K.deps.chanceOf })
  return { seq = p.seq, catches = p.catches, points = points, items = p.items }
end

local function sendReport(final)
  local v = ownState()
  if not v then
    return false
  end
  local ok = send(final and "F" or "C", v, "background")
  if ok then
    lastReport = now()
    st.dirty = nil
  end
  return ok
end

local function emit()
  FG.Emit("FG_FISHING_CONTEST", Logic.Phase(st, now()))
end

-- Settle: the contest ended for a participant, the final report goes out and the table is saved once.
local function settle()
  if st.saved or not st.joined then
    return
  end
  st.saved = true
  sendReport(true)
  local rows, totals = Logic.Board(st, now(), valueDeps())
  Store.Push(contests, Logic.Summary(st, rows, totals, me()))
end

local function tick()
  ticking = false
  if not contests then
    return
  end
  local t = now()
  local phase = Logic.Phase(st, t)
  if phase == "none" and st.id then
    -- An offer nobody joined ran out.
    Logic.Reset(st)
  end
  if phase == "ended" then
    settle()
  elseif phase == "running" or phase == "countdown" then
    local gap = lastReport and t - lastReport or math.huge
    if (st.dirty and gap >= K.REPORT_GAP) or gap >= K.HEARTBEAT then
      sendReport(false)
    end
  end
  Store.Save(contests, st)
  if phase ~= lastPhase then
    lastPhase = phase
    emit()
  end
  if phase ~= "none" and not (phase == "ended" and st.saved) then
    K.schedule()
  end
end

function K.schedule()
  if not ticking and contests then
    ticking = K.after(1, function()
      FG.Safe("fishing contest", tick)
    end) ~= false
  end
end

-- Receiving -------------------------------------------------------------------------------------------------------------

local function isHost(sender)
  return st.host ~= nil and PN.Equal(st.host, sender)
end

local function changed()
  Store.Save(contests, st)
  K.schedule()
  emit()
end

local function onOffer(sender, value, meta)
  if value.bad then
    st.mismatch = { from = sender, at = now() }
    return emit()
  end
  local ok, why = Logic.Offer(st, sender, meta.id, value, now())
  if ok then
    st.mismatch = nil
    changed()
  elseif why == "busy" then
    FG.Emit("FG_FISHING_CONTEST_BUSY", sender)
  end
end

local function onJoin(sender)
  Logic.PlayerJoined(st, sender, now())
  changed()
end

local function onReport(sender, value, meta)
  if not st.id or meta.id ~= st.id or value.bad then
    return
  end
  if Logic.Report(st, sender, value, now()) then
    changed()
  end
end

-- The host answers Q with the state; a participant repeats the last report after a random wait, so the group
-- does not answer in one burst.
local function onQuery(_, _, meta)
  if not st.id or meta.id ~= st.id then
    return
  end
  if st.joined and isHost(me()) then
    send("S", st, "reply")
  elseif st.joined and st.players[me()] then
    K.after(K.random() * 5, function()
      if st.id == meta.id and st.joined then
        sendReport(Logic.Phase(st, now()) == "ended")
      end
    end)
  end
end

local function onEnd(sender, _, meta)
  if st.id and meta.id == st.id and isHost(sender) and Logic.End(st, now()) then
    changed()
  end
end

local function onCancel(sender, _, meta)
  if st.id and meta.id == st.id and isHost(sender) then
    Logic.Cancel(st)
    changed()
  end
end

local function onLeave(sender, _, meta)
  if st.id and meta.id == st.id then
    Logic.PlayerLeft(st, sender)
    changed()
  end
end

local function register()
  local ok, why = Comm.Register(FN, {
    version = 1,
    audiences = { "group" },
    on = { S = onOffer, J = onJoin, C = onReport, F = onReport, E = onEnd, X = onCancel, Q = onQuery, L = onLeave },
    decode = function(payload, typ)
      local value, reason = Logic.Decode(typ, payload)
      -- Another protocol version still reaches the handler, so the page can say "version does not fit".
      return value or (reason == "version" and { bad = "version" }) or nil
    end,
    clickTyp = "S",
    farewell = "L",
  })
  if not ok then
    FG.Log.warn("fishing contest: not registered (%s)", tostring(why))
  end
  Consent.MarkAvailable(FN)
  return ok
end

-- Setup -----------------------------------------------------------------------------------------------------------------

-- Loads the saved contest from the saved variable (db is for tests). After a reload a participant asks the group
-- for the state (Q).
function K.Init(db)
  if contests then
    return
  end
  db = db or rawget(_G, "ForeverGuidesFishingDB")
  if type(db) ~= "table" then
    db = {}
    _G.ForeverGuidesFishingDB = db
  end
  contests = Store.Ensure(db)
  st = Store.Load(contests, now()) or Logic.New()
  lastPhase = Logic.Phase(st, now())
  if lastPhase ~= "none" then
    K.schedule()
    if st.joined and lastPhase ~= "ended" then
      K.after(3, function()
        if st.id then
          send("Q", {}, "reply")
        end
      end)
    end
  end
end

FG.On("PLAYER_LOGIN", function()
  K.Init()
end)

FG.On("FG_FISHING_CATCH", function(_, itemId, qty, _, when)
  K.Init()
  local t = now()
  when = type(when) == "number" and when > 1e9 and when or t
  if Logic.AddOwn(st, me(), itemId, qty or 1, when, t) then
    st.dirty = true
    changed()
  end
end)

-- API -------------------------------------------------------------------------------------------------------------------

local function inGroup()
  local f = rawget(_G, "IsInGroup")
  return type(f) == "function" and f() == true
end

local function version()
  return FG.version or ""
end

-- Starts a contest. opts: mode (count, value, fish, rare), dur (seconds), lead (seconds until the start, default
-- 30), target (item id, mode fish). The page asks for the one-line confirm before it calls this: it switches the
-- group consent for the contest on. Returns true, or false and the reason (group, busy, mode, dur, target, combat).
function K.Start(opts)
  K.Init()
  opts = opts or {}
  if not inGroup() then
    return false, "group"
  end
  local t = now()
  local o = { mode = opts.mode, dur = opts.dur, startAt = t + (opts.lead or K.COUNTDOWNS[1]), target = opts.target }
  o.hostVer = version()
  local _, bad = Logic.Encode("S", o)
  if bad then
    return false, bad
  end
  local id = Logic.NewId(function(n)
    return math.floor(K.random() * n) + 1
  end)
  local ok, why = Logic.Host(st, me(), id, o, t)
  if not ok then
    return false, why
  end
  Consent.EnableGroup(FN)
  local sent, reason = send("S", st, "click")
  if not sent then
    Logic.Reset(st)
    return false, reason or "send"
  end
  lastReport = nil
  changed()
  return true
end

-- Takes part in the offer shown to the player. Same consent rule as Start.
function K.Join()
  K.Init()
  local ok, why = Logic.Join(st, me(), now())
  if not ok then
    return false, why
  end
  Consent.EnableGroup(FN)
  send("J", {}, "reply")
  lastReport = nil
  changed()
  return true
end

function K.Decline()
  K.Init()
  Logic.Decline(st)
  changed()
end

function K.Leave()
  K.Init()
  if st.id and st.joined then
    send("L", {}, "reply")
  end
  Logic.Leave(st)
  changed()
end

-- The host ends the contest now.
function K.End()
  K.Init()
  if not (st.id and st.joined and isHost(me())) then
    return false, "host"
  end
  if not Logic.End(st, now()) then
    return false, "phase"
  end
  send("E", {}, "reply")
  settle()
  changed()
  return true
end

-- Clears a finished contest from the page; the host of a contest that is still on cancels it for everybody (X).
function K.Reset()
  K.Init()
  if st.id and not st.saved and isHost(me()) and Logic.Phase(st, now()) ~= "ended" then
    send("X", {}, "reply")
  end
  Logic.Reset(st)
  changed()
end

-- A new round with the rules of the last one, as host.
function K.Rematch()
  K.Init()
  local last = contests.history[1]
  local mode, dur, target = st.mode, st.dur, st.target
  if not mode and last then
    mode, dur, target = last.mode, last.dur, last.target
  end
  if not mode then
    return false, "none"
  end
  Logic.Reset(st)
  return K.Start({ mode = mode, dur = dur, target = target })
end

-- What the page needs to draw the header and the banner; nil values for fields that do not apply.
function K.State()
  K.Init()
  local t = now()
  local phase = Logic.Phase(st, t)
  local s = { phase = phase, mismatch = st.mismatch ~= nil, cancelled = st.cancelled }
  if phase ~= "none" then
    s.id, s.host, s.mode, s.dur, s.target = st.id, st.host, st.mode, st.dur, st.target
    s.startAt, s.endAt, s.joined = st.startAt, Logic.EndAt(st), st.joined
    s.isHost = st.host ~= nil and PN.Equal(st.host, me())
    s.untilStart = math.max(0, st.startAt - t)
    s.remaining = math.max(0, Logic.EndAt(st) - math.max(t, st.startAt))
    s.players = 0
    for _ in pairs(st.players) do
      s.players = s.players + 1
    end
  end
  return s
end

function K.Board(sortKey)
  K.Init()
  if not st.id or not st.joined then
    return {}, { catches = 0, vendor = 0, ah = 0, points = 0, players = 0 }
  end
  return Logic.Board(st, now(), valueDeps(), sortKey)
end

function K.History()
  K.Init()
  return Store.History(contests)
end

function K.Best(mode)
  K.Init()
  return Store.Best(contests, mode)
end

-- a, b: summaries or contest ids of the history.
function K.Compare(a, b)
  K.Init()
  return Logic.Compare(type(a) == "string" and Store.Find(contests, a) or a, type(b) == "string" and Store.Find(contests, b) or b)
end

register()
