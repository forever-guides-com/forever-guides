-- Chat badge: the add-on logo in front of the message of players who want to be recognized (Presence), then the
-- guild and community logos they chose to show (CrestMark), set into the chat line when it is shown. Only the
-- local display changes, nothing is sent and the text of a message is never touched. Everything is opt-in:
--   add-on logo:      settings.chatBadge on AND the receive consent of "presenceMark" for the group or the guild
--   guild/community:  settings.chatCrestCount > 0 AND (the receive consent of "crestMark" for the group or the guild
--                     OR settings.crestLocal, the local recognition that receives nothing, see CrestLocal)
-- Each part works without the other. Without either the filter passes every line through unchanged and nothing
-- reads a register.
-- Where: a chat message event filter on the player chat events (CBL.EVENTS), never on CHAT_MSG_SYSTEM. A filter
-- only gets the message text and the sender, so the logo sits at the start of the text. Nothing is ever written
-- onto a chat window: replacing AddMessage taints the field for good, and the game's own battleground join
-- code reads it.
-- Order: registered at PLAYER_ENTERING_WORLD, after the filters that rewrite the text (ChatUrl, NoteLink,
-- ChatLabel, ChatNameColor register at load or PLAYER_LOGIN), so those still see the text as the game wrote it.
-- Safety: the filter never raises, a secret line goes through as it is, and three errors switch the badge off.
-- A line that carries a badge is not changed again.
local _, ns = ...
local CBL, PL, PN, Consent, Store = ns.ChatBadgeLogic, ns.PresenceLogic, ns.PlayerName, ns.Consent, ns.Store
local CRL = ns.CrestLogic

local CB = {}
ns.ChatBadge = CB

CB.FN = "presenceMark"
CB.MAX_ERRORS = 3
-- Chat add-ons that format the line themselves: the badge waits for the user's word there.
CB.OTHER_ADDONS = { "ElvUI", "Prat-3.0", "Chatter", "Glass", "Chattynator" }
-- Seconds after entering the world when the windows are checked again (windows are built by deferred passes).
CB.REINSTALL_DELAYS = { 8, 25 }
-- Chat windows are ChatFrame1.. (temporary windows come after the normal ones).
CB.MAX_FRAMES = 50
-- Seconds after entering the world until the first check of the windows.
CB.INSTALL_DELAY = 1

local errors, off = 0, false
-- Lines that went through the filter in this session, lines that got a badge and lines the client called secret
-- (status report: tells a filter that is never called from one that finds nothing to badge).
local seen = { lines = 0, badged = 0, secret = 0 }

-- The last lines that went through the filter, newest last in a ring of TRACE_SIZE preallocated slots. Memory only:
-- no text, only the chat group, the first letters and the length of the name and the facts of the decision.
-- Nothing is formatted here, CB.Trace does that on request.
local TRACE_SIZE = 8
local trace, traceAt = {}, 0
for i = 1, TRACE_SIZE do
  trace[i] = {}
end
-- Facts of the last CB.Prefix call (what the lookup found), read by the trace right after it.
local last = { forever = false, count = 0 }

local function settings()
  return ns.db and ns.db.settings or {}
end

local function g(name)
  return rawget(_G, name)
end

-- Names out of `list` that are loaded add-ons.
local function loaded(list)
  local api = g("C_AddOns")
  local fn = type(api) == "table" and api.IsAddOnLoaded or g("IsAddOnLoaded")
  local out = {}
  if type(fn) == "function" then
    for _, name in ipairs(list) do
      local ok, is = pcall(fn, name)
      if ok and is then
        out[#out + 1] = name
      end
    end
  end
  return out
end

-- Switches ---------------------------------------------------------------------------------------------

-- Receiving is allowed for at least one audience.
function CB.Listening()
  return Consent.Allows(CB.FN, "receive", "group") or Consent.Allows(CB.FN, "receive", "guild")
end

-- Names of the other chat add-ons that are loaded.
function CB.OtherAddons()
  return loaded(CB.OTHER_ADDONS)
end

-- Switch on, consent given and not switched off by errors: the add-on logo may be shown.
function CB.ForeverOn()
  return not off and settings().chatBadge == true and CB.Listening()
end

-- At least one place in the line, not switched off by errors, and a source of logos: the receive consent of
-- crestMark (logos that add-on users send) or the local recognition (no consent, it receives nothing).
function CB.CrestsOn()
  if off or CRL.CleanCount(settings().chatCrestCount) < 1 then
    return false
  end
  return ns.CrestMark.Listening() or ns.CrestLocal.On()
end

-- Something may be shown anywhere.
function CB.On()
  return CB.ForeverOn() or CB.CrestsOn()
end

-- On, and no other chat add-on in the way unless the user said so: the chat windows get the badge.
function CB.Active()
  if not CB.On() then
    return false
  end
  return settings().chatBadgeOtherAddons == true or #CB.OtherAddons() == 0
end

-- The facts the status line of the settings card and CBL.Status work from (memory and settings only, nobody is asked).
function CB.StatusFacts()
  local s = settings()
  local _, switchedOff = CB.Errors()
  return {
    off = switchedOff,
    forever = CB.ForeverOn(),
    switch = s.chatBadge == true,
    listening = CB.Listening(),
    crests = CRL.CleanCount(s.chatCrestCount),
    crestSource = ns.CrestMark.Listening() or ns.CrestLocal.On(),
    crestLocal = ns.CrestLocal.On(),
    directory = CRL.Directory.Count(),
    blockers = s.chatBadgeOtherAddons == true and {} or CB.OtherAddons(),
    heard = ns.Presence.Count(),
    localState = (ns.CrestLocal.Report() or { guildState = "unread" }).guildState,
    channelsOff = CBL.ChannelsOff(s.chatBadgeChannels),
    sending = Consent.Allows(CB.FN, "send", "group") or Consent.Allows(CB.FN, "send", "guild"),
  }
end

function CB.Style()
  return CBL.CleanStyle(settings().chatBadgeStyle)
end

-- Badge markup for a player ("" for everybody else and while nothing is on), for the own message window: the
-- same settings and the same consent as the chat lines. The add-on logo comes first, then the guild and the
-- community logos (as many as chatCrestCount says), the add-on logo shows all of them on hover. Which logos a
-- player has is decided in CrestLocal.Shown (sent by an add-on user, else recognized locally). size: pixel height,
-- default 14. The own name needs settings.chatBadgeSelf.
function CB.Prefix(name, size)
  last.forever, last.count, last.tag, last.first = false, 0, nil, nil
  if type(name) ~= "string" or not CB.On() then
    last.tag = "off"
    return ""
  end
  local s = settings()
  size = CBL.Height(size or s.chatBadgeSize)
  local mine = PN.Equal(name, PN.Self())
  if mine and s.chatBadgeSelf ~= true then
    last.tag = "own name"
    return ""
  end
  local forever = ""
  if CB.ForeverOn() then
    forever = mine and PL.Badge(name, CB.Style(), size) or ns.Presence.Badge(name, CB.Style(), size)
  end
  local crests = CB.CrestsOn()
  local count = crests and CRL.CleanCount(s.chatCrestCount) or 0
  local entries, tag = {}, nil
  if forever ~= "" or count > 0 then
    entries, tag = ns.CrestLocal.Shown(name)
  end
  last.forever, last.count, last.first, last.tag = forever ~= "", count, entries[1], tag
  if count == 0 then
    last.tag = CRL.CleanCount(s.chatCrestCount) < 1 and "count=0" or "no source"
  end
  return CRL.Compose(name, forever, entries, count, size)
end

-- Rewriting --------------------------------------------------------------------------------------------

local function fontSize(frame)
  if type(frame) ~= "table" or type(frame.GetFont) ~= "function" then
    return nil
  end
  local ok, _, size = pcall(frame.GetFont, frame)
  return ok and size or nil
end

-- Puts the facts of one line into the next slot of the ring.
local function record(group, name, why)
  traceAt = traceAt % TRACE_SIZE + 1
  local slot = trace[traceAt]
  slot.group, slot.why = group, why
  if name then
    slot.head, slot.len, slot.realm = name:sub(1, 8), #name, name:find("-", 1, true) ~= nil
  else
    slot.head, slot.len, slot.realm = nil, nil, nil
  end
  if why == "badge" or why == "no logo" then
    slot.forever, slot.count, slot.tag, slot.first = last.forever, last.count, last.tag, last.first
  else
    slot.forever, slot.count, slot.tag, slot.first = nil, nil, nil, nil
  end
end

local function rewrite(frame, event, text, author)
  local s = settings()
  if text ~= nil and ns.AutoGuard.Safe(text) == nil then
    seen.secret = seen.secret + 1
    record(nil, nil, "secret line")
    return nil
  end
  -- Our own whisper lines name the receiver as sender: the logo belongs to the own character there.
  local sender = event == "CHAT_MSG_WHISPER_INFORM" and PN.Self() or author
  local name, group
  local result, why, info = CBL.Rewrite(text, sender, event, {
    safe = ns.AutoGuard.Safe,
    channels = s.chatBadgeChannels,
    badge = function(who, chat)
      name, group = who, chat
      return CB.Prefix(who, CBL.Height(s.chatBadgeSize, fontSize(frame)))
    end,
  })
  if result then
    record(group, name, "badge")
  elseif why == "no logo" then
    record(group, name, why)
  elseif why == "channel off" or why == "has badge" then
    record(info.group, info.name, why)
  end
  return result
end

-- The head of a name for the trace: the first two characters and the length, never the name.
local function who(slot)
  if not slot.head then
    return "-"
  end
  return string.format("%s(%d)%s", PN.Cut(slot.head, 2), slot.len, slot.realm and "+realm" or "")
end

-- What the lookup of a line found, as text.
local function outcome(slot)
  local why = slot.why
  if why == "inactive" then
    return CB.On() and "other addon" or "off"
  elseif why ~= "badge" and why ~= "no logo" then
    return why
  end
  local part = slot.tag
  if part == "local" then
    part = "hit " .. tostring(ns.CrestLocalLogic.Source(slot.first))
  elseif part == "sent" then
    part = "hit sent by the player"
  elseif part == "off" then
    part = "local recognition off"
  elseif part == "no hit" then
    part = "no hit in index"
  elseif part == nil then
    part = "none"
  end
  return string.format("forever=%s local=%s", slot.forever and "yes" or "no", part)
end

-- The last lines of the filter as text, newest first: "<group> <name head>(<length>) <outcome>". Built on request
-- only.
function CB.Trace()
  local out = {}
  for i = 0, TRACE_SIZE - 1 do
    local slot = trace[(traceAt - i - 1) % TRACE_SIZE + 1]
    if not slot.why then
      break
    end
    out[#out + 1] = string.format("%s %s %s", slot.group or "-", who(slot), outcome(slot))
  end
  return out
end

local function fail(err)
  errors = errors + 1
  ns.Log.warn("chatbadge: %s", tostring(err))
  if errors < CB.MAX_ERRORS or off then
    return
  end
  -- Off first: the notice below is itself a chat line.
  off = true
  Store.set("settings.chatBadge", false)
  local text = string.format(ns.L["chatbadge.off"], errors)
  ns.Errors.add({ msg = text, kind = "warning", ctx = "chatbadge" })
  ns.Notify(text, "warning")
end

-- Filter of the game: (frame, event, text, sender, ...) gives false (show the line) and the text with the logo.
function CB.Filter(frame, event, text, author, ...)
  seen.lines = seen.lines + 1
  if not CB.Active() then
    record(nil, nil, "inactive")
    return false
  end
  local ok, result = pcall(rewrite, frame, event, text, author)
  if not ok then
    pcall(fail, result)
    return false
  end
  if result then
    seen.badged = seen.badged + 1
    return false, result, author, ...
  end
  return false
end

local registered = false

-- Adds the filter to every covered event, once.
function CB.Register()
  local add = g("ChatFrame_AddMessageEventFilter")
  if registered or type(add) ~= "function" then
    return registered
  end
  registered = true
  for _, name in ipairs(CBL.EVENTS) do
    pcall(add, "CHAT_MSG_" .. name, CB.Filter)
  end
  return true
end

function CB.Registered()
  return registered
end

-- Puts the hover hooks of the logos into every chat window that exists (see CrestLink), only while the badge is
-- active. Windows are only hooked, never changed. Safe to call often.
function CB.Install()
  if not CB.Active() then
    return false
  end
  for i = 1, CB.MAX_FRAMES do
    local frame = g("ChatFrame" .. i)
    if type(frame) == "table" then
      pcall(ns.CrestLink.Hook, frame)
    end
  end
  return true
end

-- Counters of this session: { lines, badged, secret }.
function CB.Seen()
  return { lines = seen.lines, badged = seen.badged, secret = seen.secret }
end

-- Errors and the switch-off of this session; the user switching the badge on again starts afresh.
function CB.Errors()
  return errors, off
end

local function reset()
  errors, off = 0, false
end

ns.On("PLAYER_ENTERING_WORLD", function()
  CB.Register()
  local timer = g("C_Timer")
  if type(timer) == "table" and type(timer.After) == "function" then
    pcall(timer.After, CB.INSTALL_DELAY, ns.Wrap("chatbadge", CB.Install))
    for _, delay in ipairs(CB.REINSTALL_DELAYS) do
      pcall(timer.After, delay, ns.Wrap("chatbadge", CB.Install))
    end
  end
end)
ns.On("FG_SETTING_CHANGED", function(_, path, value)
  if
    (path == "settings.chatBadge" and value == true)
    or (path == "settings.chatCrestCount" and (tonumber(value) or 0) > 0)
    or (path == "settings.crestLocal" and value == true)
  then
    reset()
  end
  if
    type(path) == "string"
    and (path:find("^settings%.chatBadge") or path:find("^settings%.chatCrest") or path == "settings.crestLocal")
  then
    ns.Safe("chatbadge", CB.Install)
  end
end)
ns.On("FG_CONSENT_CHANGED", function(_, fn, dir, _, value)
  if fn == ns.CrestMark.FN and dir == "receive" and value == true then
    reset()
  end
  if fn == CB.FN or fn == ns.CrestMark.FN then
    ns.Safe("chatbadge", CB.Install)
  end
end)
ns.On("FG_CONSENT_WITHDRAWN", function(_, fn)
  if fn == CB.FN or fn == ns.CrestMark.FN then
    ns.Safe("chatbadge", CB.Install)
  end
end)
ns.On("FG_PRESENCE_UPDATE", function()
  ns.Safe("chatbadge", CB.Install)
end)
ns.On("FG_CREST_UPDATE", function()
  ns.Safe("chatbadge", CB.Install)
end)
-- Temporary windows (whisper pop-outs) appear after login and need the hover hooks too.
local hook = g("hooksecurefunc")
if type(hook) == "function" and type(g("FCF_OpenTemporaryWindow")) == "function" then
  pcall(hook, "FCF_OpenTemporaryWindow", ns.Wrap("chatbadge", CB.Install))
end
