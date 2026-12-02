-- Message planner, game side: the planned chat messages of this character (ForeverGuidesCharDB.messagePlan), a
-- cheap ticker that finds what is due and the small reminder frame. A message to WHISPER, PARTY, RAID or GUILD
-- with auto on is sent by the ticker. Everything else (SAY, YELL, CHANNEL, or auto off) only shows up in the
-- reminder, and only the click on "Send" sends it: the click is the hardware event the client demands for
-- those chat types. All text leaves through ns.ChatSafe. Nothing runs in combat, due items wait until it ends.
-- The model, due times and byte counts are in MessagePlanLogic.lua, the page that edits messages is another module.
local _, ns = ...
local L, ML, W, Store = ns.L, ns.MessagePlanLogic, ns.W, ns.Store

local MP = {}
ns.MessagePlan = MP

MP.INTERVAL = 5
MP.MAX_MESSAGES = 50
MP.EVENT = "FG_MESSAGEPLAN_CHANGED"

ns.AddLocale("enUS", {
  ["msgplan.title"] = "Planned messages",
  ["msgplan.send"] = "Send",
  ["msgplan.skip"] = "Skip",
  ["msgplan.close"] = "Hide until the next message is due",
  ["msgplan.more"] = "and %d more",
  ["msgplan.untitled"] = "Message",
  ["msgplan.kind.WHISPER"] = "Whisper",
  ["msgplan.kind.PARTY"] = "Party",
  ["msgplan.kind.RAID"] = "Raid",
  ["msgplan.kind.GUILD"] = "Guild",
  ["msgplan.kind.SAY"] = "Say",
  ["msgplan.kind.YELL"] = "Yell",
  ["msgplan.kind.CHANNEL"] = "Channel",
  ["msgplan.reason.restricted"] = "Chat is restricted right now. Try again later.",
  ["msgplan.reason.channel"] = "You have not joined this channel.",
  ["msgplan.reason.group"] = "You are not in a group.",
  ["msgplan.reason.raid"] = "You are not in a raid.",
  ["msgplan.reason.guild"] = "You are not in a guild.",
  ["msgplan.reason.gap"] = "This target got a message less than a minute ago.",
  ["msgplan.reason.error"] = "The message could not be sent.",
  ["msgplan.reason.command"] = "A message must not start with a slash.",
  ["msgplan.reason.missing"] = "This message does not exist any more.",
  ["msgplan.reason.disabled"] = "The message planner is switched off.",
  ["msgplan.failed"] = "%s: %s",
  ["msgplan.set.heading"] = "Message planner",
  ["msgplan.set.enabled"] = "Message planner",
  ["msgplan.set.enabledTip"] = "Runs your planned chat messages. Messages to channels, say and yell only show a reminder, you send them with a click. Off stops all timers and reminders, your messages stay.",
})
ns.AddLocale("deDE", {
  ["msgplan.title"] = "Geplante Nachrichten",
  ["msgplan.send"] = "Senden",
  ["msgplan.skip"] = "Überspringen",
  ["msgplan.close"] = "Ausblenden bis zur nächsten fälligen Nachricht",
  ["msgplan.more"] = "und %d weitere",
  ["msgplan.untitled"] = "Nachricht",
  ["msgplan.kind.WHISPER"] = "Flüstern",
  ["msgplan.kind.PARTY"] = "Gruppe",
  ["msgplan.kind.RAID"] = "Schlachtzug",
  ["msgplan.kind.GUILD"] = "Gilde",
  ["msgplan.kind.SAY"] = "Sagen",
  ["msgplan.kind.YELL"] = "Schreien",
  ["msgplan.kind.CHANNEL"] = "Kanal",
  ["msgplan.reason.restricted"] = "Der Chat ist gerade eingeschränkt. Versuche es später noch einmal.",
  ["msgplan.reason.channel"] = "Du bist diesem Kanal nicht beigetreten.",
  ["msgplan.reason.group"] = "Du bist in keiner Gruppe.",
  ["msgplan.reason.raid"] = "Du bist in keinem Schlachtzug.",
  ["msgplan.reason.guild"] = "Du bist in keiner Gilde.",
  ["msgplan.reason.gap"] = "Dieses Ziel hat vor weniger als einer Minute eine Nachricht bekommen.",
  ["msgplan.reason.error"] = "Die Nachricht ließ sich nicht senden.",
  ["msgplan.reason.command"] = "Eine Nachricht darf nicht mit einem Schrägstrich beginnen.",
  ["msgplan.reason.missing"] = "Diese Nachricht gibt es nicht mehr.",
  ["msgplan.reason.disabled"] = "Der Nachrichtenplaner ist ausgeschaltet.",
  ["msgplan.failed"] = "%s: %s",
  ["msgplan.set.heading"] = "Nachrichtenplaner",
  ["msgplan.set.enabled"] = "Nachrichtenplaner",
  ["msgplan.set.enabledTip"] = "Führt deine geplanten Chatnachrichten aus. Nachrichten an Kanäle, Sagen und Schreien zeigen nur eine Erinnerung, du sendest sie per Klick. Aus stoppt alle Zeitgeber und Erinnerungen, deine Nachrichten bleiben erhalten.",
})

local callbacks = {}
local pending, pendingSeq = {}, 0
local ticker
local dismissed = false

-- Storage -------------------------------------------------------------------------------------------

local function store()
  local db = ns.charDB
  if type(db) ~= "table" then
    return nil
  end
  if type(db.messagePlan) ~= "table" or type(db.messagePlan.messages) ~= "table" then
    db.messagePlan = { v = 1, messages = {} }
  end
  return db.messagePlan
end

local sanitized

-- Each stored entry is normalized once per session; a bad entry is dropped, the others stay.
local function sanitize(s)
  local clean = {}
  for _, m in ipairs(s.messages) do
    local n = ML.Normalize(m)
    if type(m) == "table" and n.id and ML.Validate(n) then
      clean[#clean + 1] = n
    end
  end
  s.messages = clean
  s.v = 1
  sanitized = s
end

local function messages()
  local s = store()
  if s and sanitized ~= s then
    sanitize(s)
  end
  return s and s.messages or {}
end

local function find(id)
  for i, m in ipairs(messages()) do
    if m.id == tostring(id) then
      return m, i
    end
  end
end

local function copy(value)
  if type(value) ~= "table" then
    return value
  end
  local out = {}
  for k, v in pairs(value) do
    out[k] = copy(v)
  end
  return out
end

-- Epoch seconds.
function MP.Now()
  local fn = rawget(_G, "GetServerTime") or rawget(_G, "time")
  return type(fn) == "function" and fn() or 0
end

function MP.Enabled()
  return ns.db ~= nil and ns.db.settings ~= nil and ns.db.settings.messagePlanner ~= false
end

-- Reading API ---------------------------------------------------------------------------------------

-- All messages of this character as copies, in the order they were created.
function MP.List()
  return copy(messages())
end

-- One message as a copy, nil for an unknown id.
function MP.Get(id)
  return copy((find(id)))
end

-- Text of a target for lists: "Whisper: Name", "Channel: Trade", "Guild".
function MP.TargetLabel(target)
  local kind = L["msgplan.kind." .. tostring(target.kind)]
  if target.target and target.target ~= "" then
    return kind .. ": " .. target.target
  end
  return kind
end

-- Name of a message for lists: its name, else the start of its text.
function MP.Label(msg)
  if msg.name and msg.name ~= "" then
    return msg.name
  end
  local text = ML.Preview(msg.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|r", "")
  if text == "" then
    return L["msgplan.untitled"]
  end
  return #text > 28 and (text:sub(1, 27) .. "...") or text
end

-- Waiting entries as copies: { id, msgId, label, kind, target, key, unavailable }.
function MP.Pending()
  return copy(pending)
end

function MP.OnChange(callback)
  if type(callback) ~= "function" then
    return
  end
  callbacks[#callbacks + 1] = callback
  return function()
    for i, fn in ipairs(callbacks) do
      if fn == callback then
        table.remove(callbacks, i)
        return
      end
    end
  end
end

-- Forward declarations: the frame and the ticker need the change notice and the other way round.
local refreshFrame, refreshTicker

local function changed()
  refreshFrame()
  refreshTicker()
  for _, fn in ipairs(callbacks) do
    pcall(fn)
  end
  ns.Emit(MP.EVENT)
end

-- Sending -------------------------------------------------------------------------------------------

local function restricted()
  local info = rawget(_G, "C_ChatInfo")
  if type(info) == "table" and type(info.InChatMessagingLockdown) == "function" then
    local ok, value = pcall(info.InChatMessagingLockdown)
    if ok and value == true then
      return true
    end
  end
  return ns.AddonRestricted("Chat")
end

local function call(name, ...)
  local fn = rawget(_G, name)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, value = pcall(fn, ...)
  return ok and value or nil
end

-- True, or false with the reason a target cannot be used right now. CHANNEL also gives its number.
function MP.Available(target)
  local kind = target.kind
  if kind == "CHANNEL" then
    -- By name at send time, never a stored number; the fallback name only counts when the main channel is not joined.
    local get = rawget(_G, "GetChannelName")
    local number = ML.ResolveChannel(target.target, get) or ML.ResolveChannel(target.fallback, get)
    return number ~= nil, "channel", number
  elseif kind == "GUILD" then
    return call("IsInGuild") == true, "guild"
  elseif kind == "PARTY" then
    return call("IsInGroup") == true, "group"
  elseif kind == "RAID" then
    return call("IsInRaid") == true, "raid"
  end
  return true
end

-- Chat type for the client: a group made by the dungeon finder talks on INSTANCE_CHAT.
local function chatType(kind)
  if (kind == "PARTY" or kind == "RAID") and call("IsInGroup", 2) == true and call("IsInGroup", 1) ~= true then
    return "INSTANCE_CHAT"
  end
  return kind
end

local function chatFunction()
  local info = rawget(_G, "C_ChatInfo")
  if type(info) == "table" and type(info.SendChatMessage) == "function" then
    return info.SendChatMessage
  end
  return rawget(_G, "SendChatMessage")
end

local function record(msg, target, now)
  msg.lastSent[ML.TargetKey(target)] = now
end

local function dropPending(msgId, key)
  for i = #pending, 1, -1 do
    local p = pending[i]
    if p.msgId == msgId and (key == nil or p.key == key) then
      table.remove(pending, i)
    end
  end
end

-- Sends one target of a message. True, or false with a reason (a key of msgplan.reason.*).
local function deliver(msg, target, now)
  if not MP.Enabled() then
    return false, "disabled"
  end
  if restricted() then
    return false, "restricted"
  end
  local ok, reason, number = MP.Available(target)
  if not ok then
    return false, reason
  end
  if not ML.GapOk(messages(), target, now) then
    return false, "gap"
  end
  local send = chatFunction()
  local to = target.kind == "CHANNEL" and number or target.target
  local sent = type(send) == "function" and pcall(ns.ChatSafe.Send, msg.text, chatType(target.kind), to, send)
  if not sent then
    return false, "error"
  end
  record(msg, target, now)
  return true
end

local function fail(msg, reason)
  ns.Notify.chat(string.format(L["msgplan.failed"], MP.Label(msg), L["msgplan.reason." .. reason]))
end

-- Sends the message to all its targets. Call it from a click handler only: SAY, YELL and CHANNEL need the
-- hardware event of the click. Returns the number sent and a list { kind, target, ok, reason }.
function MP.SendNow(id)
  local msg = find(id)
  if not msg then
    return 0, { { ok = false, reason = "missing" } }
  end
  local now, results, sent = MP.Now(), {}, 0
  for _, target in ipairs(msg.targets) do
    local ok, reason = deliver(msg, target, now)
    results[#results + 1] = { kind = target.kind, target = target.target, ok = ok, reason = reason }
    if ok then
      sent = sent + 1
      dropPending(msg.id, ML.TargetKey(target))
    else
      fail(msg, reason)
    end
  end
  if sent > 0 then
    changed()
  end
  return sent, results
end

local function pendingById(id)
  for _, p in ipairs(pending) do
    if p.id == id then
      return p
    end
  end
end

-- The click on "Send" of a reminder entry. True, or false with a reason; a failed entry stays.
function MP.SendPending(id)
  local entry = pendingById(id)
  local msg = entry and find(entry.msgId)
  if not msg then
    return false, "missing"
  end
  local target = { kind = entry.kind, target = entry.target, fallback = entry.fallback }
  local ok, reason = deliver(msg, target, MP.Now())
  if ok then
    dropPending(msg.id, entry.key)
    changed()
  else
    fail(msg, reason)
  end
  return ok, reason
end

-- "Skip": the run counts as done, the next one comes after the interval.
function MP.SkipPending(id)
  local entry = pendingById(id)
  local msg = entry and find(entry.msgId)
  if msg then
    record(msg, { kind = entry.kind, target = entry.target }, MP.Now())
  end
  if entry then
    dropPending(entry.msgId, entry.key)
    changed()
  end
  return entry ~= nil
end

-- Ticker --------------------------------------------------------------------------------------------

local function pendingSet()
  local set = {}
  for _, p in ipairs(pending) do
    set[p.msgId .. "\n" .. p.key] = true
  end
  return set
end

function MP.Tick()
  if not MP.Enabled() or ns.InCombat() then
    return
  end
  local now, list, dirty, added = MP.Now(), messages(), false, false
  local autoSent = false
  for _, item in ipairs(ML.Due(list, now, pendingSet())) do
    local msg, target = item.message, item.target
    local available, reason = MP.Available(target)
    if ML.RunsAuto(msg, target) then
      -- A target that cannot be reached skips this run. A restricted chat, the global gap or an earlier send
      -- in this tick make it try again next tick.
      if not available then
        record(msg, target, now)
        dirty = true
      elseif not autoSent and ML.GlobalOk(list, now) and deliver(msg, target, now) then
        autoSent, dirty = true, true
      end
    else
      pendingSeq = pendingSeq + 1
      pending[#pending + 1] = {
        id = "p" .. pendingSeq,
        msgId = msg.id,
        label = MP.Label(msg) .. ": " .. MP.TargetLabel(target),
        kind = target.kind,
        target = target.target,
        fallback = target.fallback,
        key = item.key,
        unavailable = not available and reason or nil,
      }
      dismissed = false
      dirty, added = true, true
    end
  end
  if added then
    local play, kit = rawget(_G, "PlaySound"), rawget(_G, "SOUNDKIT")
    if type(play) == "function" and type(kit) == "table" and kit.TELL_MESSAGE then
      pcall(play, kit.TELL_MESSAGE)
    end
  end
  if dirty then
    changed()
  end
end

function refreshTicker()
  local wanted = MP.Enabled() and ML.NextRun(messages()) ~= nil
  if wanted and not ticker then
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.NewTicker) == "function" then
      ticker = timer.NewTicker(MP.INTERVAL, MP.Tick)
    end
  elseif not wanted and ticker then
    ticker:Cancel()
    ticker = nil
  end
end

function MP.TickerActive()
  return ticker ~= nil
end

-- Writing API ---------------------------------------------------------------------------------------

-- Saves a message (new without id, else replaces the one with this id). Returns the id, or nil and the
-- reason: "text", "targets", "limit", "storage". Changing the start time restarts the schedule.
function MP.Save(msg)
  local list = messages()
  if not store() then
    return nil, "storage"
  end
  local clean = ML.Normalize(msg, MP.Now())
  local ok, reason = ML.Validate(clean)
  if not ok then
    return nil, reason
  end
  local old, index = nil, nil
  if clean.id then
    old, index = find(clean.id)
  end
  if old then
    if type(msg.lastSent) ~= "table" then
      clean.lastSent = old.lastSent
    end
    if old.startAt ~= clean.startAt then
      clean.lastSent = {}
    end
    list[index] = clean
  else
    if #list >= MP.MAX_MESSAGES then
      return nil, "limit"
    end
    clean.id = ML.NextId(list)
    list[#list + 1] = clean
  end
  local keep = {}
  for _, t in ipairs(clean.targets) do
    keep[ML.TargetKey(t)] = true
  end
  for i = #pending, 1, -1 do
    local p = pending[i]
    if p.msgId == clean.id and not (clean.active and keep[p.key]) then
      table.remove(pending, i)
    end
  end
  changed()
  return clean.id
end

function MP.Delete(id)
  local msg, index = find(id)
  if not msg then
    return false
  end
  table.remove(messages(), index)
  dropPending(msg.id)
  changed()
  return true
end

-- Shows the reminder again after the player hid it.
function MP.ShowReminder()
  dismissed = false
  refreshFrame()
end

-- Reminder frame ------------------------------------------------------------------------------------

local WIDTH, ROW_H, HEAD_H, MAX_ROWS = 400, 30, 30, 5
local frame

local function savePosition(f)
  local s = store()
  local point, _, relPoint, x, y = f:GetPoint()
  if s and point then
    s.pos = { point = point, relPoint = relPoint, x = x, y = y }
  end
end

local function place(f)
  local s = store()
  local pos = s and s.pos
  f:ClearAllPoints()
  if type(pos) == "table" and type(pos.point) == "string" and type(pos.x) == "number" and type(pos.y) == "number" then
    f:SetPoint(pos.point, UIParent, type(pos.relPoint) == "string" and pos.relPoint or pos.point, pos.x, pos.y)
  else
    f:SetPoint("TOP", UIParent, "TOP", 0, -160)
  end
end

local function newRow(f)
  local row = CreateFrame("Frame", nil, f)
  row:SetHeight(ROW_H)
  row.label = W.Text(row, { text = "", role = "ui" })
  row.note = W.Text(row, { text = "", role = "micro", color = "textMuted", wrap = false })
  row.skip = W.Button(row, {
    key = "msgplan.skip",
    variant = "ghost",
    width = 100,
    height = 24,
    onClick = function()
      MP.SkipPending(row.entryId)
    end,
  })
  row.send = W.Button(row, {
    key = "msgplan.send",
    variant = "primary",
    width = 70,
    height = 24,
    onClick = function()
      MP.SendPending(row.entryId)
    end,
  })
  row.skip:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  row.send:SetPoint("RIGHT", row.skip, "LEFT", -4, 0)
  row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
  row.label:SetPoint("RIGHT", row.send, "LEFT", -6, 0)
  row.note:SetPoint("LEFT", row, "LEFT", 0, -12)
  return row
end

local function create()
  local f = CreateFrame("Frame", "FGMessagePlanReminder", UIParent)
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript(
    "OnDragStop",
    ns.Wrap("msgplan-move", function()
      f:StopMovingOrSizing()
      savePosition(f)
    end)
  )
  W.Fill(f, "bg", 0.94)
  W.Border(f, "accentDim", 1)
  f.title = W.Text(f, { key = "msgplan.title", role = "ui", family = "heading", color = "accent2" })
  f.title:SetPoint("TOPLEFT", 10, -8)
  f.close = W.Action(f, {
    icon = "close",
    size = 18,
    tooltip = "msgplan.close",
    onClick = function()
      dismissed = true
      refreshFrame()
    end,
  })
  f.close:SetPoint("TOPRIGHT", -6, -6)
  f.more = W.Text(f, { text = "", role = "micro", color = "textMuted" })
  f.rows = {}
  f:SetWidth(WIDTH)
  place(f)
  f:Hide()
  return f
end

function refreshFrame()
  local show = MP.Enabled() and #pending > 0 and not dismissed and not ns.InCombat()
  if not show then
    if frame then
      frame:Hide()
    end
    return
  end
  frame = frame or create()
  local shown = math.min(#pending, MAX_ROWS)
  for i = 1, shown do
    local row = frame.rows[i] or newRow(frame)
    frame.rows[i] = row
    local entry = pending[i]
    row.entryId = entry.id
    row.label.fgText = entry.label
    row.label:SetText(entry.label)
    row.send:SetShown(not entry.unavailable)
    row.note.fgText = entry.unavailable and L["msgplan.reason." .. entry.unavailable] or ""
    row.note:SetText(row.note.fgText)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -(HEAD_H + (i - 1) * ROW_H))
    row:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -(HEAD_H + (i - 1) * ROW_H))
    row:Show()
  end
  for i = shown + 1, #frame.rows do
    frame.rows[i]:Hide()
  end
  local extra = #pending - shown
  frame.more.fgText = extra > 0 and string.format(L["msgplan.more"], extra) or ""
  frame.more:SetText(frame.more.fgText)
  frame.more:ClearAllPoints()
  frame.more:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -(HEAD_H + shown * ROW_H))
  frame:SetHeight(HEAD_H + shown * ROW_H + (extra > 0 and 18 or 6))
  frame:Show()
end

function MP.Frame()
  return frame
end

-- Events and settings -------------------------------------------------------------------------------

ns.On("PLAYER_LOGIN", function()
  refreshTicker()
end)
-- A channel joined later frees the entries that wait for it (events coalesced).
local function recheck()
  local dirty = false
  for _, p in ipairs(pending) do
    if p.unavailable then
      local ok, reason = MP.Available({ kind = p.kind, target = p.target, fallback = p.fallback })
      local now = (not ok) and reason or nil
      if now ~= p.unavailable then
        p.unavailable, dirty = now, true
      end
    end
  end
  if dirty then
    changed()
  end
end
for _, event in ipairs({ "CHANNEL_UI_UPDATE", "PLAYER_ENTERING_WORLD" }) do
  ns.On(event, function()
    ns.Debounce("msgplan-recheck", 0.2, recheck)
  end)
end
ns.On("PLAYER_REGEN_ENABLED", refreshFrame)
ns.On("PLAYER_REGEN_DISABLED", refreshFrame)
ns.On("FG_SETTING_CHANGED", function(_, key)
  if key == "settings.messagePlanner" then
    changed()
  end
end)

function MP.AddSettings(view)
  ns.AddHeading(view, "msgplan.set.heading")
  view.stack:Add(
    W.Toggle(view.content, {
      key = "msgplan.set.enabled",
      get = MP.Enabled,
      set = function(v)
        Store.set("settings.messagePlanner", v == true)
      end,
      tooltip = "msgplan.set.enabled",
      tooltipText = "msgplan.set.enabledTip",
    }),
    { height = 24, gap = 6 }
  )
end

ns.SettingsPage.Add(MP.AddSettings, "social", "messageplan.main")
