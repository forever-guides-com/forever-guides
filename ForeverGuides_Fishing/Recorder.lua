-- Records the catches for the journal. It listens to the fishing channel and to the loot window, asks the
-- rules (CatchRules) what is a catch and writes it through CatchStore. It never changes a game setting and
-- never touches a protected frame, so a blocked call of the helper does not stop it. Everything it reads
-- from the game goes through Game.lua.
--
-- It also keeps the session of the character: it starts with the first cast, is stored with every step (so it
-- survives a reload), ends after R.IDLE seconds without a cast or catch, or when R.EndSession is called.
-- Events: FG_FISHING_JOURNAL (the data changed) and FG_FISHING_CATCH(itemId, qty, zoneKey, when), one per
-- confirmed catch item, when = server time.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local Store, Rules = fish.CatchStore, fish.CatchRules

local R = {}
fish.Recorder = R

-- Seconds without a cast or catch after which a session is over.
R.IDLE = 900

local EVENTS = {
  "UNIT_SPELLCAST_CHANNEL_START",
  "UNIT_SPELLCAST_CHANNEL_STOP",
  "LOOT_READY",
  "LOOT_OPENED",
  "LOOT_CLOSED",
}

local db, journal, status, session, optionsOf
local cast, castZone, channeling, stoppedAt, channelAt
local pending = {}
local frame
local registered = {}

local function game()
  return fish.Game
end

local function wanted()
  local options = optionsOf and optionsOf() or nil
  return status ~= "newer" and journal ~= nil and options ~= nil and options.recordCatches == true
end

local function changed()
  FG.Emit("FG_FISHING_JOURNAL")
end

-- Sessions -------------------------------------------------------------------------------------------------------

-- The goal result of a session for the first goal of the character, nil without a goal.
local function goalResult(key, live)
  local goal = Store.Goals(journal, key)[1]
  if not goal then
    return nil
  end
  local options = optionsOf and optionsOf() or nil
  return fish.GoalsLogic.Result(goal, live, fish.Price.Fn(options and options.valueSource), nil)
end

local function finish(key)
  local live = Store.Current(journal, key)
  return Store.EndSession(journal, key, live and goalResult(key, live))
end

-- The running session of the character; one that has been idle for too long is ended first. Starts a new one
-- when `start` is given (the zone of the cast).
local function running(when, start)
  local key = game().Character().key
  if not key then
    return nil, nil
  end
  local live = Store.Current(journal, key)
  if live and when - live.last > R.IDLE then
    finish(key)
    live = nil
  end
  if not live and start then
    live = Store.StartSession(journal, key, start, when)
  end
  return live, key
end

-- Events ----------------------------------------------------------------------------------------------------------

local function setEvents(on)
  if not frame then
    return
  end
  for _, event in ipairs(EVENTS) do
    if on and not registered[event] then
      registered[event] = pcall(frame.RegisterEvent, frame, event) or nil
    elseif not on and registered[event] then
      pcall(frame.UnregisterEvent, frame, event)
      registered[event] = nil
    end
  end
  if on and not registered.GET_ITEM_INFO_RECEIVED and next(pending) then
    registered.GET_ITEM_INFO_RECEIVED = pcall(frame.RegisterEvent, frame, "GET_ITEM_INFO_RECEIVED") or nil
  elseif registered.GET_ITEM_INFO_RECEIVED and (not on or not next(pending)) then
    pcall(frame.UnregisterEvent, frame, "GET_ITEM_INFO_RECEIVED")
    registered.GET_ITEM_INFO_RECEIVED = nil
  end
end

-- Listens only while the option is on and the stored data is usable.
function R.Sync()
  setEvents(wanted())
end

-- Names ------------------------------------------------------------------------------------------------------------

-- Writes the name of an item into the ledgers that hold it.
local function nameItem(id, name)
  if type(name) ~= "string" or name == "" then
    return false
  end
  local done = false
  local function put(ledger)
    local item = ledger and ledger.items[id]
    if item and item.nm ~= name then
      item.nm = name:sub(1, Store.LIMITS.nameLength)
      done = true
    end
  end
  put(journal.account)
  for _, entry in pairs(journal.chars) do
    put(entry.ledger)
  end
  return done
end

local function onItemInfo(id)
  if type(id) ~= "number" or not pending[id] then
    return
  end
  if nameItem(id, game().ItemName(id)) then
    pending[id] = nil
    changed()
  end
  if not next(pending) then
    R.Sync()
  end
end

-- Catches ----------------------------------------------------------------------------------------------------------

local function newCast()
  cast = Rules.NewCast()
end

local function onChannelStart(unit, spellId)
  if unit ~= "player" then
    return
  end
  local g = game()
  if not (g.IsFishingSpell(spellId) or g.Channeling()) then
    return
  end
  newCast()
  channeling, stoppedAt, channelAt = true, nil, g.Now()
  castZone = g.Zone()
  local when = g.Epoch()
  Store.NoteCast(journal, g.Character(), castZone, when)
  local current = running(when, castZone)
  if current then
    Store.NoteSession(current, "cast", when)
  end
  changed()
end

local function onChannelStop(unit)
  if unit == "player" and channeling then
    local g = game()
    channeling, stoppedAt = false, g.Now()
    local secs = channelAt and math.floor(stoppedAt - channelAt + 0.5) or 0
    channelAt = nil
    if secs > 0 then
      local when = g.Epoch()
      Store.NoteSecs(journal, g.Character(), castZone or g.Zone(), secs, when)
      local current = running(when)
      if current then
        Store.NoteSession(current, "secs", when, secs)
      end
    end
  end
end

local function onLoot()
  local g = game()
  cast = cast or Rules.NewCast()
  local ctx = { channeling = channeling == true }
  if stoppedAt then
    ctx.sinceStop = g.Now() - stoppedAt
  end
  local found = Rules.Catches(g.LootSnapshot(), ctx, cast)
  if #found == 0 then
    return
  end
  local char, zone, when = g.Character(), castZone or g.Zone(), g.Epoch()
  local key = Store.ZoneKey(zone)
  local current = running(when, zone)
  for _, got in ipairs(found) do
    local inItem, inZone = session:Add(got.item, key, got.qty)
    local name = g.ItemName(got.item)
    local first = not cast.hit
    cast.hit = true
    Store.Record(journal, char, zone, {
      item = got.item,
      qty = got.qty,
      time = when,
      name = name,
      sessionItem = inItem,
      sessionZone = inZone,
      first = first,
    })
    if current then
      Store.NoteSession(current, "catch", when, got.qty, got.item)
    end
    if not name then
      pending[got.item] = true
    end
    FG.Emit("FG_FISHING_CATCH", got.item, got.qty, key, when)
  end
  R.Sync()
  changed()
end

local function onLootClosed()
  newCast()
end

-- One entry for every event, also what the tests call.
function R.OnEvent(event, ...)
  if not wanted() then
    return
  end
  if event == "UNIT_SPELLCAST_CHANNEL_START" then
    local unit, _, spellId = ...
    onChannelStart(unit, spellId)
  elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
    onChannelStop((...))
  elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
    onLoot()
  elseif event == "LOOT_CLOSED" then
    onLootClosed()
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    onItemInfo((...))
  end
end

-- Session --------------------------------------------------------------------------------------------------------

-- The journal of this session (nil while the stored data is from a later version).
function R.Journal()
  if status == "newer" then
    return nil
  end
  return journal
end

-- The running session of this character ({ start, last, zone, catches, casts, secs, items }), nil when none
-- runs or the last step is older than R.IDLE. Read only, it never starts or ends one.
function R.Session()
  if status == "newer" or not journal then
    return nil
  end
  local live = Store.Current(journal, game().Character().key)
  if live and game().Epoch() - live.last > R.IDLE then
    return nil
  end
  return live
end

-- Ends the running session now: it goes into the ring of finished sessions with the result of the first goal.
-- Returns the finished session, nil when none ran or it had no cast.
function R.EndSession()
  if status == "newer" or not journal then
    return nil
  end
  local key = game().Character().key
  local done = key and finish(key)
  changed()
  return done
end

-- "fresh", "ok", "migrated" or "newer".
function R.Status()
  return status
end

-- The character the journal reads for "this character".
function R.CharKey()
  return game().Character().key
end

-- Starts with the SavedVariables table of the helper. options is a function that returns the clean options.
function R.Start(saved, options)
  db = type(saved) == "table" and saved or {}
  optionsOf = options
  journal, status = Store.Migrate(db.journal)
  if status ~= "newer" then
    db.journal = journal
  end
  session = Store.NewSession()
  cast, castZone, channeling, stoppedAt, channelAt = nil, nil, false, nil, nil
  pending = {}
  if status ~= "newer" then
    -- A session that was left idle before the reload or the logout ends now; a fresh one resumes.
    running(game().Epoch())
  end
  if not frame then
    frame = CreateFrame("Frame")
    frame:SetScript("OnEvent", function(_, event, ...)
      FG.Safe("fishing journal:" .. event, R.OnEvent, event, ...)
    end)
  end
  R.Sync()
end

function R.Stop()
  setEvents(false)
  db, journal, status, session = nil, nil, nil, nil
end

-- The player switched the recording on or off.
FG.On("FG_FISHING_CHANGED", function(_, id)
  if id == "recordCatches" and journal then
    R.Sync()
  end
end)

-- What the tests look at.
function R.Parts()
  return { frame = frame, pending = pending, session = session, registered = registered }
end
