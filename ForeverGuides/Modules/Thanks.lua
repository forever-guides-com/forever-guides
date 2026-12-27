-- Thanks for buffs, off by default (setting thanks). A new helpful aura on me from another player
-- is thanked once per caster and cooldown, by the emote /thank, a whisper or a line in say.
-- * Detection: UNIT_AURA of the player. Clients with the update payload report the added auras, the
--   others get a scan of my buffs. Every field is read through Guard.Safe, a secret value ends it.
-- * Not thanked: myself, pets and NPCs, auras shorter than TL.MIN_DURATION, the same caster inside
--   the cooldown, anything while the stop key is held.
-- * Combat: the thanks waits in a queue and goes out after PLAYER_REGEN_ENABLED, stale ones are dropped.
-- * Say needs a hardware event outdoors (since 8.2.5), so there it becomes a button to click. In
--   instances it is sent directly. Whisper and the emote need no hardware event.
local _, ns = ...
local Guard, L, TL, W = ns.AutoGuard, ns.L, ns.ThanksLogic, ns.W

local T = {}
ns.Thanks = T

ns.AddLocale("enUS", {
  ["thanks.default"] = "Thanks for {spell}!",
  ["thanks.preview"] = "Thanks preview (%s): %s",
  ["thanks.previewEmote"] = "You thank %s.",
  ["thanks.prompt"] = "Say thanks to %s",
  ["thanks.sample"] = "Sample",
  ["thanks.mode.emote"] = "Emote /thank",
  ["thanks.mode.whisper"] = "Whisper",
  ["thanks.mode.say"] = "Say",
})
ns.AddLocale("deDE", {
  ["thanks.default"] = "Danke für {spell}!",
  ["thanks.preview"] = "Vorschau Danke (%s): %s",
  ["thanks.previewEmote"] = "Du dankst %s.",
  ["thanks.prompt"] = "%s danken",
  ["thanks.sample"] = "Beispiel",
  ["thanks.mode.emote"] = "Emote /danke",
  ["thanks.mode.whisper"] = "Flüstern",
  ["thanks.mode.say"] = "Sagen",
})

local ID = "thanks"
local PROMPT_SECONDS = 20

local last, queue, seen = {}, {}, {}
local seeded = false

local function settings()
  return ns.db.settings
end

-- The text of the setting, the language default while it is empty.
function T.Template()
  local text = settings().thanksText
  if type(text) ~= "string" or text:match("^%s*$") then
    return L["thanks.default"]
  end
  return text
end

local function readable(value)
  return value == nil or Guard.Safe(value) ~= nil
end

-- Name and name with realm of the player behind a unit token. Nil for myself, pets, NPCs and anything
-- the game does not let me read.
local function caster(unit)
  unit = Guard.Safe(unit)
  if type(unit) ~= "string" or unit == "" then
    return nil
  end
  local _, isPlayer = Guard.Call("UnitIsPlayer", unit)
  if not Guard.Safe(isPlayer) then
    return nil
  end
  local found, same = Guard.Call("UnitIsUnit", unit, "player")
  if not found or not readable(same) or same then
    return nil
  end
  local _, name, realm = Guard.Call("UnitName", unit)
  name, realm = Guard.Safe(name), Guard.Safe(realm)
  if type(name) ~= "string" or name == "" then
    return nil
  end
  local full = (type(realm) == "string" and realm ~= "") and (name .. "-" .. realm) or name
  return name, full
end

-- Every outgoing line passes the chat exit (ChatSafe); an empty one is dropped.
local function send(text, kind, target)
  if ns.ChatSafe.Prepare(text) == "" then
    return
  end
  local api = rawget(_G, "C_ChatInfo")
  ns.ChatSafe.Send(text, kind, target, type(api) == "table" and api.SendChatMessage or nil)
end

local function inInstance()
  local _, inside = Guard.Call("IsInInstance")
  return Guard.Safe(inside) and true or false
end

-- Hides the say button; `serial` keeps an old timer from hiding a newer one.
local prompt, promptSerial

local function hidePrompt()
  if prompt then
    prompt:Hide()
  end
end

-- Outdoors a line in say needs a click: one small button with the line behind it.
local function showPrompt(name, text)
  if not prompt then
    prompt = W.Action(UIParent, {
      text = " ",
      width = 260,
      height = 28,
      variant = "primary",
      onClick = function(self)
        local line = self.fgSay
        self:Hide()
        Guard.Run(ID, function()
          send(line, "SAY")
        end)
      end,
    })
    prompt:SetPoint("TOP", UIParent, "TOP", 0, -140)
    prompt:SetFrameStrata("DIALOG")
  end
  prompt.label:SetText(string.format(L["thanks.prompt"], name))
  prompt.fgSay = text
  prompt:Show()
  promptSerial = (promptSerial or 0) + 1
  local mine = promptSerial
  Guard.After(ID, PROMPT_SECONDS, function()
    if promptSerial == mine then
      hidePrompt()
    end
  end)
end

local function deliver(entry)
  local mode = TL.CleanMode(settings().thanksMode)
  if mode == "emote" then
    Guard.Call("DoEmote", TL.EMOTE, entry.name)
    return
  end
  local text = TL.Render(T.Template(), mode, entry.name, entry.spell)
  if mode == "whisper" then
    send(text, "WHISPER", entry.full)
  elseif inInstance() then
    send(text, "SAY")
  else
    showPrompt(entry.name, text)
  end
end

local function allowed(name)
  local s = settings()
  if s.thanksNoInstance == true and inInstance() then
    return false
  end
  if s.thanksStrangersOnly == true and Guard.Trusted(name) then
    return false
  end
  return true
end

-- One new buff of the player: the table of an aura (fields may be missing or secret).
function T.OnAura(aura)
  aura = Guard.Safe(aura)
  if type(aura) ~= "table" then
    return
  end
  if aura.isHelpful ~= nil and Guard.Safe(aura.isHelpful) ~= true then
    return
  end
  local spell, duration = Guard.Safe(aura.name), Guard.Safe(aura.duration)
  if type(spell) ~= "string" or spell == "" or not TL.LongEnough(duration) then
    return
  end
  local name, full = caster(aura.sourceUnit)
  if not name or not allowed(name) then
    return
  end
  local reason = Guard.Paused()
  if reason == "key" then
    return
  end
  local now = Guard.Now()
  local cooldown = TL.CleanCooldown(settings().thanksCooldown) * 60
  if not TL.Due(last, full, now, cooldown) then
    return
  end
  local entry = { name = name, full = full, spell = spell, at = now }
  if reason == "combat" then
    queue[#queue + 1] = entry
    return
  end
  deliver(entry)
end

local function remember(aura)
  local id = type(aura) == "table" and Guard.Safe(aura.auraInstanceID)
  if id == nil or id == false then
    local spell = type(aura) == "table" and Guard.Safe(aura.spellId)
    local unit = type(aura) == "table" and Guard.Safe(aura.sourceUnit)
    id = tostring(spell) .. ":" .. tostring(unit)
  end
  return id
end

-- My buffs one by one, from whichever API the client has.
local function scan()
  local out = {}
  local found = Guard.Has("C_UnitAuras.GetAuraDataByIndex")
  for index = 1, 40 do
    local aura
    if found then
      local _, data = Guard.Call("C_UnitAuras.GetAuraDataByIndex", "player", index, "HELPFUL")
      aura = data
    else
      local ok, name, _, _, _, duration, _, source, _, _, spellId = Guard.Call("UnitBuff", "player", index)
      aura = ok and name and { name = name, duration = duration, sourceUnit = source, spellId = spellId } or nil
    end
    if not aura then
      break
    end
    out[#out + 1] = aura
  end
  return out
end

-- Full update (or a client without the payload): the buffs that were not there before.
local function rescan()
  local current = {}
  for _, aura in ipairs(scan()) do
    local id = remember(aura)
    current[id] = true
    if seeded and not seen[id] then
      T.OnAura(aura)
    end
  end
  seen, seeded = current, true
end

function T.OnUnitAura(unit, info)
  if Guard.Safe(unit) ~= "player" then
    return
  end
  if not seeded then
    return rescan()
  end
  info = Guard.Safe(info)
  local added = type(info) == "table" and Guard.Safe(info.addedAuras)
  if type(added) ~= "table" or Guard.Safe(info.isFullUpdate) == true then
    return rescan()
  end
  for _, aura in ipairs(added) do
    local id = remember(aura)
    if not seen[id] then
      seen[id] = true
      T.OnAura(aura)
    end
  end
  local removed = Guard.Safe(info.removedAuraInstanceIDs)
  for _, id in ipairs(type(removed) == "table" and removed or {}) do
    seen[id] = nil
  end
end

-- Combat is over: the thanks that waited and are still fresh.
function T.OnCombatEnd()
  if #queue == 0 then
    return
  end
  local now = Guard.Now()
  for _, entry in ipairs(TL.Drain(queue, now)) do
    if allowed(entry.name) then
      deliver(entry)
    end
  end
end

-- The settings button: shows the line locally and sends nothing.
function T.Preview()
  local mode = TL.CleanMode(settings().thanksMode)
  local name, spell = L["thanks.sample"], L["thanks.sample"]
  if mode == "emote" then
    ns.Notify.chat(string.format(L["thanks.previewEmote"], name))
    return
  end
  local text = TL.Render(T.Template(), mode, name, spell)
  ns.Notify.chat(string.format(L["thanks.preview"], L["thanks.mode." .. mode], text))
end

ns.On("UNIT_AURA", function(_, unit, info)
  if unit == "player" then
    Guard.Run(ID, T.OnUnitAura, unit, info)
  end
end)

-- A new zone hands out new aura ids: the buffs I carry are known, not new.
ns.On("PLAYER_ENTERING_WORLD", function()
  seeded = false
  Guard.Run(ID, rescan)
end)

ns.On("PLAYER_REGEN_ENABLED", function()
  Guard.Run(ID, T.OnCombatEnd)
end)

-- Switching it on takes the buffs I already have as known, so they are not thanked later.
ns.On("FG_SETTING_CHANGED", function(_, path)
  if path == "settings.thanks" then
    seeded = false
    for i = #queue, 1, -1 do
      queue[i] = nil
    end
    hidePrompt()
    Guard.Run(ID, rescan)
  end
end)

-- Test hook: the say button, nil until it was needed.
function T.Prompt()
  return prompt
end

-- Test hook: forgets thanked casters, queue and known buffs.
function T.Reset()
  last, seen, seeded = {}, {}, false
  for i = #queue, 1, -1 do
    queue[i] = nil
  end
  hidePrompt()
end
