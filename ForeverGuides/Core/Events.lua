-- One event frame for the whole addon. Names starting with "FG_" are
-- internal messages and never registered with the game. ADDON_LOADED and PLAYER_ENTERING_WORLD are
-- not replayed for late handlers (their arguments cannot be rebuilt); only PLAYER_LOGIN is.
local _, ns = ...

local listeners = {}
-- Where each listener was registered ("File.lua:123"), for the performance probe. Weak keys, filled
-- once per registration, never read on the hot path.
local sources = setmetatable({}, { __mode = "k" })
ns.EventSources = sources
local frame = CreateFrame("Frame")

local function dispatch(event, ...)
  local list = listeners[event]
  if not list then
    return
  end
  for i = 1, #list do
    ns.Safe(event, list[i], event, ...)
  end
end

-- True once this add-on has seen PLAYER_LOGIN itself.
local loginSeen = false

frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    loginSeen = true
  end
  dispatch(event, ...)
end)

local function isInternal(event)
  return event:sub(1, 3) == "FG_"
end

-- Events some clients do not have. Their features have another trigger, so a missing one is logged as info.
local OPTIONAL = {
  TRADE_SKILL_UPDATE = true,
  LEARNED_SPELL_IN_TAB = true,
  INSPECT_TALENT_READY = true,
  VIGNETTES_UPDATED = true,
  PARTY_KILL = true,
  UNIT_DIED = true,
  VIGNETTE_MINIMAP_UPDATED = true,
  NAVIGATION_FRAME_CREATED = true,
  NAVIGATION_FRAME_DESTROYED = true,
  BN_CHAT_MSG_ADDON = true,
  BN_FRIEND_INFO_CHANGED = true,
  BN_FRIEND_ACCOUNT_ONLINE = true,
  BN_FRIEND_ACCOUNT_OFFLINE = true,
}

function ns.On(event, fn)
  local list = listeners[event]
  if not list then
    list = {}
    listeners[event] = list
    if not isInternal(event) then
      local ok = pcall(frame.RegisterEvent, frame, event)
      if not ok then
        ns.Log[OPTIONAL[event] and "info" or "warn"]("event %s not available", event)
      end
    end
  end
  list[#list + 1] = fn
  if type(debugstack) == "function" then
    local file, line = (debugstack(2, 1, 0) or ""):match("([^\\/:]+%.lua):(%d+)")
    sources[fn] = file and (file .. ":" .. line) or nil
  end
  -- PLAYER_LOGIN fires once; a handler registered after it (a sub-addon loaded in a running session)
  -- would never run. The late handler gets one deferred call, with the event name only. Our own
  -- login must have passed too, so a client that answers IsLoggedIn early on a reload cannot run
  -- the handlers of the normal start twice.
  local loggedIn = rawget(_G, "IsLoggedIn")
  if event == "PLAYER_LOGIN" and loginSeen and type(loggedIn) == "function" and loggedIn() then
    local function replay()
      ns.Safe(event, fn, event)
    end
    if C_Timer and C_Timer.After then
      C_Timer.After(0, replay)
    else
      replay()
    end
  end
end

-- True when the game delivers `event` to the add-on's frame (for diagnostics; false for our own messages).
function ns.IsEventRegistered(event)
  local ok, registered = pcall(frame.IsEventRegistered, frame, event)
  return ok and registered == true
end

function ns.Emit(message, ...)
  dispatch(message, ...)
end

-- Throttled timers without OnUpdate: coalesces calls within `delay`.
local pending = {}
function ns.Debounce(key, delay, fn)
  if pending[key] then
    return
  end
  pending[key] = true
  local function run()
    pending[key] = nil
    ns.Safe("debounce", fn)
  end
  if C_Timer and C_Timer.After then
    C_Timer.After(delay, run)
  else
    run()
  end
end
