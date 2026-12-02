-- Page "Nachrichtenplaner" (/fg planer, /fg planner): master/detail view. Left the list of planned chat messages,
-- right the editor of the selected one (text with item and recipe links, byte counter and preview) with the
-- sections link picker, targets and schedule behind tabs. The core (storage, ticker, sending) is MessagePlan.lua,
-- the pure helpers are MessagePlanPageLogic.lua. Sending happens only from a click handler of this page
-- ("Send now") or of the reminder.
local _, ns = ...
local L, W, K = ns.L, ns.W, ns.PageKit
local FL = ns.FlowLayout
local ML, MP, PL, Kit = ns.MessagePlanLogic, ns.MessagePlan, ns.MessagePlanPageLogic, ns.GuildKit

local P = {}
ns.MessagePlanPage = P

ns.AddLocale("enUS", {
  ["page.messageplan"] = "Message planner",
  ["msgplan.page.intro"] = "Plan chat messages with clickable item and recipe links. Whisper, party, raid and guild messages can run on their own. Channels, say and yell only show a reminder at the planned time, you send them with a click.",
  ["msgplan.page.off"] = "The message planner is switched off (settings). Your messages stay, nothing runs.",
  ["msgplan.page.empty"] = "No messages yet. Pick New, write the text and save it.",
  ["msgplan.page.new"] = "New",
  ["msgplan.page.duplicate"] = "Duplicate",
  ["msgplan.page.delete"] = "Delete",
  ["msgplan.page.sendNow"] = "Send now",
  ["msgplan.page.sendNowTip"] = "Sends the saved message to all its targets right now, as a click of yours.",
  ["msgplan.page.stopAll"] = "Stop all",
  ["msgplan.page.stopAllTip"] = "Switches every message off. The messages stay.",
  ["msgplan.page.stopped"] = "%d messages stopped.",
  ["msgplan.page.copySuffix"] = " (copy)",
  ["msgplan.page.duplicated"] = "Copy is in the editor. Save it to add it to the list.",
  ["msgplan.page.delTitle"] = "Delete message",
  ["msgplan.page.delText"] = 'Delete the message "%s"?',
  ["msgplan.page.active"] = "Active, click to pause",
  ["msgplan.page.paused"] = "Paused, click to switch on",
  ["msgplan.page.every"] = "every %d min",
  ["msgplan.page.manual"] = "manual only",
  ["msgplan.page.noTargets"] = "no target",
  ["msgplan.page.nextNone"] = "no next run",
  ["msgplan.page.nextPaused"] = "paused",
  ["msgplan.page.nextDue"] = "due",
  ["msgplan.page.nextMin"] = "in %d min",
  ["msgplan.page.nextHour"] = "in %d h %d min",
  ["msgplan.page.tabLinks"] = "Insert links",
  ["msgplan.page.skillLevel"] = "Skill %d",
  ["msgplan.page.name"] = "Name (optional)",
  ["msgplan.page.namePh"] = "Shown in the list",
  ["msgplan.page.text"] = "Text",
  ["msgplan.page.textTip"] = "One message, up to 255 bytes. Shift-click an item or a recipe while this box has the focus to insert its link.",
  ["msgplan.page.preview"] = "Sent as: %s",
  ["msgplan.page.previewEmpty"] = "Nothing to send yet.",
  ["msgplan.page.bytes"] = "%d/%d bytes",
  ["msgplan.page.bytesCut"] = "Too long (%d bytes): %d of %d bytes are sent, the rest is cut off.",
  ["msgplan.page.linkHint"] = "Shift-click an item or a recipe in the profession window while the text box has the focus, or pick a recipe from the list.",
  ["msgplan.page.profession"] = "Profession",
  ["msgplan.page.search"] = "Search recipe",
  ["msgplan.page.searchPh"] = "Name of a recipe",
  ["msgplan.page.insertProfession"] = "Insert profession",
  ["msgplan.page.insertProfessionTip"] = "Inserts the profession as a link. The profession window must have been opened once.",
  ["msgplan.page.noProfessions"] = "No professions found yet. Open your profession window once so the addon learns your recipes.",
  ["msgplan.page.noRecipes"] = "No known recipes found for this search.",
  ["msgplan.page.recipeTip"] = "Click: insert the recipe link into the text.",
  ["msgplan.page.noLink"] = "The game gave no link for this entry.",
  ["msgplan.page.inserted"] = "Link inserted.",
  ["msgplan.page.noProfLink"] = "Open the profession window once, then the profession can be linked.",
  ["msgplan.page.itemLoading"] = "Item is loading, please click again.",
  ["msgplan.page.linkMode"] = "Insert as",
  ["msgplan.page.linkModeRecipe"] = "Recipe",
  ["msgplan.page.linkModeItem"] = "Crafted item",
  ["msgplan.page.linkModeTip"] = "Recipe: the recipe link shows the recipe with its materials. Crafted item: the item link shows the item and its stats. Recipes without a product always use the recipe link.",
  ["msgplan.page.lostOne"] = "1 link is sent as plain text.",
  ["msgplan.page.lostMany"] = "%d links are sent as plain text.",
  ["msgplan.page.targetsHeading"] = "Targets",
  ["msgplan.page.kind"] = "Send to",
  ["msgplan.page.whisperName"] = "Player",
  ["msgplan.page.whisperPh"] = "Name of the player",
  ["msgplan.page.channelName"] = "Channel name",
  ["msgplan.page.channelPh"] = "Name of the channel",
  ["msgplan.page.channelPick"] = "Joined channels",
  ["msgplan.page.channelPickNone"] = "Pick a channel",
  ["msgplan.page.fallback"] = "Fallback channel",
  ["msgplan.page.fallbackPh"] = "Used when the first is not joined",
  ["msgplan.page.addTarget"] = "Add target",
  ["msgplan.page.removeTarget"] = "Remove target",
  ["msgplan.page.clickHint"] = "Sent by a button at the planned time.",
  ["msgplan.page.joined"] = "Channel joined (number %d).",
  ["msgplan.page.scheduleHeading"] = "Schedule",
  ["msgplan.page.everyField"] = "Interval (minutes)",
  ["msgplan.page.startField"] = "Start in (minutes)",
  ["msgplan.page.startKeep"] = "unchanged",
  ["msgplan.page.durationField"] = "Duration (minutes)",
  ["msgplan.page.untilStopped"] = "until stopped",
  ["msgplan.page.scheduleHint"] = "Interval: at least 2 minutes, empty means manual only. Start: 0 means now. Duration: 0 means until stopped.",
  ["msgplan.page.activeBox"] = "Active",
  ["msgplan.page.activeTip"] = "Only an active message runs at its planned times.",
  ["msgplan.page.autoBox"] = "Send automatically",
  ["msgplan.page.autoTip"] = "Whisper, party, raid and guild messages are sent without a click. Channels, say and yell always wait for your click.",
  ["msgplan.page.autoNeeds"] = "Needs a target that does not require a click: whisper, party, raid or guild.",
  ["msgplan.page.save"] = "Save",
  ["msgplan.page.saved"] = "Saved.",
  ["msgplan.page.sentCount"] = "Sent to %d of %d targets.",
  ["msgplan.page.sentFail"] = "%s: %s",
  ["msgplan.page.err.every"] = "The interval must be at least 2 minutes.",
  ["msgplan.page.err.text"] = "The message has no text to send.",
  ["msgplan.page.err.targets"] = "Add at least one target with a name where one is needed.",
  ["msgplan.page.err.command"] = "A message must not start with a slash.",
  ["msgplan.page.err.limit"] = "The limit of 50 messages is reached. Delete one first.",
  ["msgplan.page.err.storage"] = "The messages cannot be stored right now.",
  ["msgplan.page.err.unknown"] = "The message could not be saved.",
})
ns.AddLocale("deDE", {
  ["page.messageplan"] = "Nachrichtenplaner",
  ["msgplan.page.intro"] = "Plane Chatnachrichten mit anklickbaren Links auf Items und Rezepte. Flüstern, Gruppe, Schlachtzug und Gilde können von selbst laufen. Kanäle, Sagen und Schreien zeigen zur geplanten Zeit nur eine Erinnerung, gesendet wird mit deinem Klick.",
  ["msgplan.page.off"] = "Der Nachrichtenplaner ist ausgeschaltet (Einstellungen). Deine Nachrichten bleiben erhalten, nichts läuft.",
  ["msgplan.page.empty"] = "Noch keine Nachrichten. Wähle Neu, schreibe den Text und speichere ihn.",
  ["msgplan.page.new"] = "Neu",
  ["msgplan.page.duplicate"] = "Duplizieren",
  ["msgplan.page.delete"] = "Löschen",
  ["msgplan.page.sendNow"] = "Jetzt senden",
  ["msgplan.page.sendNowTip"] = "Sendet die gespeicherte Nachricht sofort an alle Ziele, als Klick von dir.",
  ["msgplan.page.stopAll"] = "Alle stoppen",
  ["msgplan.page.stopAllTip"] = "Schaltet jede Nachricht aus. Die Nachrichten bleiben erhalten.",
  ["msgplan.page.stopped"] = "%d Nachrichten gestoppt.",
  ["msgplan.page.copySuffix"] = " (Kopie)",
  ["msgplan.page.duplicated"] = "Die Kopie steht im Editor. Speichere sie, damit sie in der Liste erscheint.",
  ["msgplan.page.delTitle"] = "Nachricht löschen",
  ["msgplan.page.delText"] = 'Die Nachricht "%s" löschen?',
  ["msgplan.page.active"] = "Aktiv, Klick pausiert",
  ["msgplan.page.paused"] = "Pausiert, Klick schaltet ein",
  ["msgplan.page.every"] = "alle %d Min.",
  ["msgplan.page.manual"] = "nur manuell",
  ["msgplan.page.noTargets"] = "kein Ziel",
  ["msgplan.page.nextNone"] = "kein nächster Lauf",
  ["msgplan.page.nextPaused"] = "pausiert",
  ["msgplan.page.nextDue"] = "fällig",
  ["msgplan.page.nextMin"] = "in %d Min.",
  ["msgplan.page.nextHour"] = "in %d Std. %d Min.",
  ["msgplan.page.tabLinks"] = "Links einfügen",
  ["msgplan.page.skillLevel"] = "Fertigkeit %d",
  ["msgplan.page.name"] = "Name (optional)",
  ["msgplan.page.namePh"] = "Erscheint in der Liste",
  ["msgplan.page.text"] = "Text",
  ["msgplan.page.textTip"] = "Eine Nachricht, bis zu 255 Bytes. Mit Umschalt-Klick auf ein Item oder ein Rezept fügst du den Link ein, solange dieses Feld den Fokus hat.",
  ["msgplan.page.preview"] = "Wird gesendet als: %s",
  ["msgplan.page.previewEmpty"] = "Noch nichts zu senden.",
  ["msgplan.page.bytes"] = "%d/%d Bytes",
  ["msgplan.page.bytesCut"] = "Zu lang (%d Bytes): %d von %d Bytes werden gesendet, der Rest wird abgeschnitten.",
  ["msgplan.page.linkHint"] = "Umschalt-Klick auf ein Item oder ein Rezept im Berufsfenster fügt den Link ein, solange das Textfeld den Fokus hat. Alternativ wählst du ein Rezept aus der Liste.",
  ["msgplan.page.profession"] = "Beruf",
  ["msgplan.page.search"] = "Rezept suchen",
  ["msgplan.page.searchPh"] = "Name eines Rezepts",
  ["msgplan.page.insertProfession"] = "Beruf einfügen",
  ["msgplan.page.insertProfessionTip"] = "Fügt den Beruf als Link ein. Das Berufsfenster muss einmal geöffnet worden sein.",
  ["msgplan.page.noProfessions"] = "Noch keine Berufe erkannt. Öffne einmal dein Berufsfenster, damit das Addon deine Rezepte kennenlernt.",
  ["msgplan.page.noRecipes"] = "Keine bekannten Rezepte für diese Suche gefunden.",
  ["msgplan.page.recipeTip"] = "Klick: fügt den Rezeptlink in den Text ein.",
  ["msgplan.page.noLink"] = "Das Spiel hat für diesen Eintrag keinen Link geliefert.",
  ["msgplan.page.inserted"] = "Link eingefügt.",
  ["msgplan.page.noProfLink"] = "Öffne das Berufsfenster einmal, dann kann der Beruf verlinkt werden.",
  ["msgplan.page.itemLoading"] = "Item wird geladen, bitte nochmal klicken.",
  ["msgplan.page.linkMode"] = "Einfügen als",
  ["msgplan.page.linkModeRecipe"] = "Rezept",
  ["msgplan.page.linkModeItem"] = "Hergestelltes Item",
  ["msgplan.page.linkModeTip"] = "Rezept: der Rezeptlink zeigt das Rezept mit seinen Materialien. Hergestelltes Item: der Itemlink zeigt das Item mit seinen Werten. Rezepte ohne Produkt nutzen immer den Rezeptlink.",
  ["msgplan.page.lostOne"] = "1 Link wird als Text gesendet.",
  ["msgplan.page.lostMany"] = "%d Links werden als Text gesendet.",
  ["msgplan.page.targetsHeading"] = "Ziele",
  ["msgplan.page.kind"] = "Senden an",
  ["msgplan.page.whisperName"] = "Spieler",
  ["msgplan.page.whisperPh"] = "Name des Spielers",
  ["msgplan.page.channelName"] = "Kanalname",
  ["msgplan.page.channelPh"] = "Name des Kanals",
  ["msgplan.page.channelPick"] = "Beigetretene Kanäle",
  ["msgplan.page.channelPickNone"] = "Kanal wählen",
  ["msgplan.page.fallback"] = "Ersatzkanal",
  ["msgplan.page.fallbackPh"] = "Gilt, wenn der erste nicht beigetreten ist",
  ["msgplan.page.addTarget"] = "Ziel hinzufügen",
  ["msgplan.page.removeTarget"] = "Ziel entfernen",
  ["msgplan.page.clickHint"] = "Wird zur Zeit per Knopf gesendet.",
  ["msgplan.page.joined"] = "Kanal beigetreten (Nummer %d).",
  ["msgplan.page.scheduleHeading"] = "Zeitplan",
  ["msgplan.page.everyField"] = "Intervall (Minuten)",
  ["msgplan.page.startField"] = "Start in (Minuten)",
  ["msgplan.page.startKeep"] = "unverändert",
  ["msgplan.page.durationField"] = "Dauer (Minuten)",
  ["msgplan.page.untilStopped"] = "bis gestoppt",
  ["msgplan.page.scheduleHint"] = "Intervall: mindestens 2 Minuten, leer heißt nur manuell. Start: 0 heißt jetzt. Dauer: 0 heißt bis gestoppt.",
  ["msgplan.page.activeBox"] = "Aktiv",
  ["msgplan.page.activeTip"] = "Nur eine aktive Nachricht läuft zu ihren geplanten Zeiten.",
  ["msgplan.page.autoBox"] = "Automatisch senden",
  ["msgplan.page.autoTip"] = "Flüstern, Gruppe, Schlachtzug und Gilde werden ohne Klick gesendet. Kanäle, Sagen und Schreien warten immer auf deinen Klick.",
  ["msgplan.page.autoNeeds"] = "Braucht ein Ziel ohne Klickpflicht: Flüstern, Gruppe, Schlachtzug oder Gilde.",
  ["msgplan.page.save"] = "Speichern",
  ["msgplan.page.saved"] = "Gespeichert.",
  ["msgplan.page.sentCount"] = "An %d von %d Zielen gesendet.",
  ["msgplan.page.sentFail"] = "%s: %s",
  ["msgplan.page.err.every"] = "Das Intervall muss mindestens 2 Minuten betragen.",
  ["msgplan.page.err.text"] = "Die Nachricht hat keinen Text zum Senden.",
  ["msgplan.page.err.targets"] = "Füge mindestens ein Ziel hinzu, mit Namen wo einer nötig ist.",
  ["msgplan.page.err.command"] = "Eine Nachricht darf nicht mit einem Schrägstrich beginnen.",
  ["msgplan.page.err.limit"] = "Das Limit von 50 Nachrichten ist erreicht. Lösche zuerst eine.",
  ["msgplan.page.err.storage"] = "Die Nachrichten lassen sich gerade nicht speichern.",
  ["msgplan.page.err.unknown"] = "Die Nachricht ließ sich nicht speichern.",
})

local LIST_ROW, RECIPE_ROW, RECIPE_MAX = 44, 34, 5
local SPLIT_MIN, WIDE_FROM = 360, 640
-- Question mark icon for a recipe the client knows no texture for.
local UNKNOWN_ICON = 134400
local FIELD_H = W.DROPDOWN_FIELD_Y + 26

local function lang()
  return ns.T({ de = "de", en = "en" })
end

-- Link insertion -----------------------------------------------------------------------------------------

-- The text box of the page that is built; the hook below inserts into it only while it has the focus.
local current

local function onInsertLink(text)
  if current and type(text) == "string" and text ~= "" and current.edit:HasFocus() then
    current.insert(text)
  end
end

-- A hook, not a replacement: the game's own chat box is left alone. The newer client keeps the function in
-- ChatFrameUtil, the older one in the global ChatEdit_InsertLink; only one of them is hooked.
local function installHook()
  local hook = rawget(_G, "hooksecurefunc")
  if type(hook) ~= "function" then
    return
  end
  local wrapped = ns.Wrap("msgplan-link", onInsertLink)
  local util = rawget(_G, "ChatFrameUtil")
  if type(util) == "table" and type(util.InsertLink) == "function" then
    hook(util, "InsertLink", wrapped)
  elseif type(rawget(_G, "ChatEdit_InsertLink")) == "function" then
    hook("ChatEdit_InsertLink", wrapped)
  end
end
installHook()

-- Test access: what the hook does for a link.
P.OnInsertLink = onInsertLink

-- Game links ---------------------------------------------------------------------------------------------

local function call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, a, b = pcall(fn, ...)
  if ok then
    return a, b
  end
end

local function spellLink(idOrName)
  local api = rawget(_G, "C_Spell")
  local link = call(type(api) == "table" and api.GetSpellLink or rawget(_G, "GetSpellLink"), idOrName)
  return type(link) == "string" and link ~= "" and link or nil
end

local function itemLink(id)
  local api = rawget(_G, "C_Item")
  local _, link = call(type(api) == "table" and api.GetItemInfo or rawget(_G, "GetItemInfo"), id)
  return type(link) == "string" and link ~= "" and link or nil
end

-- Asks the client for the item data so the next click finds the link in the cache.
local function requestItem(id)
  local api = rawget(_G, "C_Item")
  call(type(api) == "table" and api.RequestLoadItemDataByID or nil, id)
end

-- True when ChatSafe keeps this link as it is (an allowed type, complete and colored).
local function survivesChat(link)
  local cs = ns.ChatSafe
  return type(link) == "string" and cs ~= nil and cs.Prepare(link, math.huge) == link
end

-- Link of a picked recipe and whether the item data is still loading. "recipe": the spell of the recipe, else
-- the item it makes. "item": the item it makes, the recipe link when there is no product.
local function recipeLink(entry, mode)
  if mode == "item" and entry.item then
    local link = itemLink(entry.item)
    if link then
      return link
    end
    requestItem(entry.item)
    return nil, true
  end
  local trade = rawget(_G, "C_TradeSkillUI")
  local link = call(type(trade) == "table" and trade.GetRecipeLink or nil, entry.spell)
  if type(link) == "string" and survivesChat(link) then
    return link
  end
  return spellLink(entry.spell) or (entry.item and itemLink(entry.item)) or nil
end

-- Persisted choice of the link picker, per character: "recipe" (default) or "item".
local function planStore()
  local db = ns.charDB
  if type(db) ~= "table" then
    return nil
  end
  if type(db.messagePlan) ~= "table" then
    db.messagePlan = { v = 1, messages = {} }
  end
  return db.messagePlan
end

local function linkMode()
  local store = planStore()
  return store and store.linkMode == "item" and "item" or "recipe"
end

local function setLinkMode(mode)
  local store = planStore()
  if store then
    store.linkMode = mode == "item" and "item" or "recipe"
  end
end

local function ownProfessions()
  local list = ns.Professions and ns.Professions.Read()
  local out = {}
  for _, p in ipairs(ns.ProfessionRouteLogic.OwnRoutes(list)) do
    local info = ns.ProfessionRouteLogic.PROFESSIONS[p.slug]
    if info then
      out[#out + 1] = { value = p.slug, text = info[lang()] or info.en }
    end
  end
  return out
end

local function channelNames()
  local fn = rawget(_G, "GetChannelList")
  if type(fn) ~= "function" then
    return {}
  end
  local ok, list = pcall(function()
    return { fn() }
  end)
  return ok and PL.ChannelNames(list) or {}
end

-- Wording ------------------------------------------------------------------------------------------------

local function targetsText(targets)
  if #targets == 0 then
    return L["msgplan.page.noTargets"]
  end
  local parts = {}
  for i, t in ipairs(targets) do
    parts[i] = MP.TargetLabel(t)
  end
  return table.concat(parts, ", ")
end

local function everyText(msg)
  return msg.every and string.format(L["msgplan.page.every"], math.floor(msg.every / 60)) or L["msgplan.page.manual"]
end

local function nextText(msg)
  if not msg.active then
    return L["msgplan.page.nextPaused"]
  end
  local kind, a, b = PL.When(PL.NextRun(msg), MP.Now())
  if kind == "due" then
    return L["msgplan.page.nextDue"]
  elseif kind == "min" then
    return string.format(L["msgplan.page.nextMin"], a)
  elseif kind == "hour" then
    return string.format(L["msgplan.page.nextHour"], a, b)
  end
  return L["msgplan.page.nextNone"]
end
-- Build --------------------------------------------------------------------------------------------------

-- Icon of an item: the instant lookup needs no cache, so it is there before the item data arrives.
local function itemIcon(id)
  local api = rawget(_G, "C_Item")
  local icon = call(type(api) == "table" and api.GetItemIconByID or nil, id)
  if icon ~= nil then
    return icon
  end
  local instant = type(api) == "table" and api.GetItemInfoInstant or rawget(_G, "GetItemInfoInstant")
  if type(instant) == "function" then
    local ok, _, _, _, _, texture = pcall(instant, id)
    return ok and texture or nil
  end
end

local function spellIcon(id)
  local api = rawget(_G, "C_Spell")
  return (call(type(api) == "table" and api.GetSpellTexture or rawget(_G, "GetSpellTexture"), id))
end

-- A caption above an edit box, one item of a flow.
local function field(parent, key, placeholder, onChange, maxLetters)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(FIELD_H)
  f.label = W.Text(f, { key = key, role = "ui", color = "textMuted" })
  f.label:SetPoint("TOPLEFT")
  f.box = W.EditBox(f, { placeholder = placeholder, onChange = onChange, maxLetters = maxLetters or 80 })
  f.box:SetPoint("TOPLEFT", 0, -W.DROPDOWN_FIELD_Y)
  f.box:SetPoint("TOPRIGHT")
  function f.Set(text)
    f.box.edit:SetText(text or "")
  end
  return f
end

local function build(container)
  local view = ns.NewPageView(container)
  local draft = PL.NewDraft()
  local state = { sel = nil, prof = nil, search = "", tab = "links" }
  local ui = { rows = {} }
  local refreshAll, refreshTargets, refreshAuto, refreshCounter, refreshRecipes, loadDraft, relayout
  local textCursor -- last cursor position (characters) of the text box, nil when unknown
  local split, editor, edView

  -- The split keeps one stable token per message: the list rebuilds its message tables on every change.
  local NEW, tokens = {}, {}
  local function token(id)
    if not id then
      return NEW
    end
    tokens[id] = tokens[id] or { id = id }
    return tokens[id]
  end

  local function say(text, color)
    ui.status.fgText = text
    ui.status:SetText(text)
    W.SetColor(ui.status, color or "textSecondary")
  end

  ns.AddIntro(view, "msgplan.page.intro")
  ui.off = ns.AddParagraph(view, "msgplan.page.off", { color = "warning", gap = 8 })

  local function selected()
    return state.sel and MP.Get(state.sel) or nil
  end

  -- Left column: the buttons and the list of all saved messages --------------------------------------------
  ui.left = CreateFrame("Frame", nil, view.content)
  ui.buttons = FL.ButtonRow(ui.left, {
    {
      id = "new",
      key = "msgplan.page.new",
      fgId = "msgplan-new",
      onClick = function()
        state.sel, draft = nil, PL.NewDraft()
        loadDraft()
        split:SetSelected(NEW)
        refreshAll()
      end,
    },
    {
      id = "duplicate",
      key = "msgplan.page.duplicate",
      fgId = "msgplan-duplicate",
      enabled = function()
        return selected() ~= nil
      end,
      onClick = function()
        local msg = selected()
        if msg then
          state.sel, draft = nil, PL.Duplicate(msg, L["msgplan.page.copySuffix"])
          loadDraft()
          split:SetSelected(NEW)
          refreshAll()
          say(L["msgplan.page.duplicated"])
        end
      end,
    },
    {
      id = "delete",
      key = "msgplan.page.delete",
      variant = "danger",
      fgId = "msgplan-delete",
      enabled = function()
        return selected() ~= nil
      end,
      onClick = function()
        local msg = selected()
        if msg then
          ns.Dialogs.Confirm("msgplan.page.delTitle", "msgplan.page.delText", function()
            MP.Delete(msg.id)
            state.sel, draft = nil, PL.NewDraft()
            loadDraft()
            split:SetSelected(nil)
            refreshAll()
          end, nil, { text = string.format(L["msgplan.page.delText"], MP.Label(msg)) })
        end
      end,
    },
    {
      id = "stop",
      key = "msgplan.page.stopAll",
      tooltip = "msgplan.page.stopAll",
      tooltipText = "msgplan.page.stopAllTip",
      fgId = "msgplan-stop",
      onClick = function()
        local n = 0
        for _, m in ipairs(MP.List()) do
          if m.active then
            m.active = false
            if MP.Save(m) then
              n = n + 1
            end
          end
        end
        if state.sel then
          draft.active = false
          ui.activeBox.Refresh()
        end
        say(string.format(L["msgplan.page.stopped"], n))
      end,
    },
  })
  ui.shown = {}
  ui.list = K.NewList(ui.left, {
    look = "flat",
    rowHeight = LIST_ROW,
    bind = function(m)
      return {
        title = MP.Label(m),
        sub = targetsText(m.targets) .. " | " .. everyText(m),
        right = nextText(m),
        selected = state.sel == m.id,
        actions = {
          {
            icon = "check",
            selected = m.active,
            tooltip = L[m.active and "msgplan.page.active" or "msgplan.page.paused"],
            onClick = function()
              local msg = MP.Get(m.id)
              if msg then
                msg.active = not msg.active
                if msg.active then
                  PL.Activate(msg, MP.Now())
                end
                MP.Save(msg)
              end
            end,
          },
        },
      }
    end,
    onClick = function(m)
      state.sel = m.id
      draft = PL.FromMessage(MP.Get(m.id) or m)
      loadDraft()
      split:SetSelected(token(m.id))
      refreshAll()
    end,
  })
  ui.empty = W.Text(ui.left, { key = "msgplan.page.empty", role = "small", color = "textMuted", wrap = true })

  -- The split hands back to the list in narrow mode: the row of the message gets the focus again.
  function ui.left:FocusItem(item)
    for _, m in ipairs(ui.shown) do
      if item and m.id == item.id then
        return ui.list:FocusItem(m)
      end
    end
    return false
  end

  local function layoutLeft()
    local left = ui.left
    local w, h = left:GetWidth(), left:GetHeight()
    if not (w and w > 1 and h and h > 1) then
      return
    end
    local gap = 8
    local bh = ui.buttons:SetWidthAvailable(w)
    ui.buttons:ClearAllPoints()
    ui.buttons:SetPoint("TOPLEFT", left, "TOPLEFT", 0, 0)
    ui.buttons:SetWidth(w)
    local top = bh + gap
    ui.list:ClearAllPoints()
    ui.list:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -top)
    ui.list:SetSize(w, math.max(1, h - top))
    ui.empty:ClearAllPoints()
    ui.empty:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -top)
    ui.empty:SetWidth(w)
    -- The rows fit the height only now; do not wait for the size event.
    if ui.list:IsShown() then
      ui.list.Refresh()
    end
  end

  -- Right column: the editor -------------------------------------------------------------------------------
  split = K.MasterDetail(view.content, {
    list = ui.left,
    detail = function()
      editor:Layout()
      return split.content:GetHeight()
    end,
  })
  local baseLayout = split.fgGridLayout
  -- The help strip keeps its height, the split takes the rest of the view: the page does not scroll, the list
  -- and the editor do.
  function split:fgGridLayout(width, room)
    local result
    if not room or not room.viewHeight then
      result = baseLayout(self, width, room)
    else
      local free = math.floor(room.viewHeight - room.top - room.pad)
      local filled = { top = room.top, viewHeight = room.viewHeight, pad = room.pad, gap = room.gap }
      filled.fill = {
        height = math.max(K.scaledHeight(SPLIT_MIN), free),
        mode = width < WIDE_FROM and "narrow" or "wide",
        listW = math.max(240, math.min(340, math.floor(width * 0.36))),
      }
      result = baseLayout(self, width, filled)
    end
    layoutLeft()
    return result
  end
  view.stack:Add(split, { gap = 8 })

  editor = W.Stack(split.scroll, 4)
  ui.editor = editor
  edView = { content = split.content, stack = editor }
  local function add(item, opts)
    editor:Add(item, opts)
    return item
  end

  -- Name and text -----------------------------------------------------------------------------------------
  ui.name = field(split.content, "msgplan.page.name", "msgplan.page.namePh", function(text)
    draft.name = text
  end)
  ui.name.fgId = "msgplan-name"
  add(ui.name, { height = FIELD_H, width = 320, gap = 6 })
  add(W.Text(split.content, { key = "msgplan.page.text", role = "ui", color = "textMuted" }), { gap = 2 })
  ui.text = W.TextArea(split.content, {
    height = 64,
    onChange = function(text)
      local one = PL.OneLine(text)
      if one ~= text then
        ui.text.edit:SetText(one)
      end
      draft.text = one
      refreshCounter()
    end,
  })
  ui.text.fgId = "msgplan-text"
  add(ui.text, { height = 64, gap = 4 })
  ui.counter = ns.AddParagraph(edView, nil, { role = "micro", gap = 2 })
  ui.preview = ns.AddParagraph(edView, nil, { role = "micro", color = "textSecondary", gap = 4 })
  ui.lost = ns.AddParagraph(edView, nil, { role = "micro", color = "warning", gap = 6 })
  ui.lost:Hide()

  -- A click on a button takes the focus from the box: remember where the cursor was.
  ui.text.edit:HookScript("OnCursorChanged", function(eb)
    if eb:HasFocus() then
      textCursor = eb:GetCursorPosition()
    end
  end)
  ui.text.edit:HookScript("OnEditFocusLost", function(eb)
    textCursor = eb:GetCursorPosition()
  end)

  -- Byte length of the first n characters (UTF-8).
  local function byteLen(s, n)
    local count = 0
    for i = 1, #s do
      local c = s:byte(i)
      if c < 128 or c >= 192 then
        if count == n then
          return i - 1
        end
        count = count + 1
      end
    end
    return #s
  end

  -- Insert at the cursor (live or remembered), else append. Blanks keep the link apart from its neighbors.
  local function insertText(text)
    local eb = ui.text.edit
    local pos = eb:HasFocus() and eb.GetCursorPosition and eb:GetCursorPosition() or textCursor
    if pos and eb.Insert and eb.SetCursorPosition then
      local old = eb:GetText()
      local cut = byteLen(old, pos)
      local before, after = old:sub(cut, cut), old:sub(cut + 1, cut + 1)
      local piece = (before ~= "" and not before:find("%s") and " " or "")
        .. text
        .. (after ~= "" and not after:find("%s") and " " or "")
      if not eb:HasFocus() then
        eb:SetFocus()
        eb:SetCursorPosition(pos)
      end
      eb:Insert(piece)
      textCursor = eb:GetCursorPosition()
    else
      local old = eb:GetText()
      eb:SetText(old .. ((old == "" or old:find("%s$")) and "" or " ") .. text)
    end
    draft.text = PL.OneLine(eb:GetText())
    refreshCounter()
  end
  current = { edit = ui.text.edit, insert = insertText }

  -- Save and send --------------------------------------------------------------------------------------------
  ui.actions = FL.ButtonRow(split.content, {
    {
      id = "save",
      key = "msgplan.page.save",
      variant = "primary",
      width = 120,
      fgId = "msgplan-save",
      onClick = function()
        local problem = PL.Check(draft)
        local id, reason
        if problem then
          reason = problem
        else
          id, reason = MP.Save(PL.ToMessage(draft, MP.Now()))
        end
        if id then
          state.sel = id
          draft = PL.FromMessage(MP.Get(id))
          loadDraft()
          split:SetSelected(token(id))
          say(L["msgplan.page.saved"], "success")
          ns.Notify(L["msgplan.page.saved"], "success")
          refreshAll()
        else
          say(L["msgplan.page.err." .. PL.ReasonKey(reason)], "danger")
        end
      end,
    },
    {
      id = "send",
      key = "msgplan.page.sendNow",
      variant = "primary",
      width = 120,
      tooltip = "msgplan.page.sendNow",
      tooltipText = "msgplan.page.sendNowTip",
      fgId = "msgplan-send",
      enabled = function()
        return selected() ~= nil and MP.Enabled()
      end,
      onClick = function()
        if not state.sel then
          return
        end
        -- Called straight from the click: say, yell and channels need this hardware event.
        local count, results = MP.SendNow(state.sel)
        local failed
        for _, r in ipairs(results) do
          if not r.ok then
            failed = failed
              or string.format(
                L["msgplan.page.sentFail"],
                MP.TargetLabel(r),
                L["msgplan.reason." .. tostring(r.reason)] or ""
              )
          end
        end
        say(
          string.format(L["msgplan.page.sentCount"], count, #results) .. (failed and (" " .. failed) or ""),
          failed and "warning" or "success"
        )
      end,
    },
  })
  ui.save = ui.actions:GetButton("save")
  add(ui.actions, { gap = 4 })
  ui.status = ns.AddParagraph(edView, nil, { role = "ui", gap = 6 })

  -- Tabs: one section open at a time ---------------------------------------------------------------------
  -- A section is a frame with a stack of its own, so the editor stack lays it out like any other item.
  local sections = {}
  local function newSection(id)
    local host = CreateFrame("Frame", nil, split.content)
    local height = 1
    local fake = {
      content = host,
      GetHeight = function()
        return 0
      end,
      SetContentHeight = function(_, h)
        height = h
      end,
    }
    host.stack = W.Stack(fake, 0)
    host.view = { content = host, stack = host.stack }
    function host:fgGridLayout(width)
      host:SetWidth(width)
      host.stack:Layout()
      host:SetHeight(height)
      return height
    end
    sections[id] = host
    return host
  end
  local function showTab()
    for id, host in pairs(sections) do
      host:SetShown(id == state.tab)
    end
    ui.tabs:SetSelected(state.tab)
  end
  ui.tabs = W.Tabs(split.content, {
    wrap = true,
    tabs = {
      { id = "links", key = "msgplan.page.tabLinks" },
      { id = "targets", key = "msgplan.page.targetsHeading" },
      { id = "schedule", key = "msgplan.page.scheduleHeading" },
    },
    onSelect = function(id)
      state.tab = id
      showTab()
      relayout()
    end,
  })
  add(ui.tabs, { gap = 6 })

  -- Link picker ------------------------------------------------------------------------------------------
  local links = newSection("links")
  ui.sections = sections
  ui.profOptions = {}
  local pick = Kit.NewFlow(links)
  ui.prof = W.Dropdown(pick, {
    key = "msgplan.page.profession",
    options = ui.profOptions,
    width = 200,
    get = function()
      return state.prof
    end,
    set = function(v)
      state.prof = v
      refreshRecipes()
    end,
  })
  ui.prof.fgId = "msgplan-profession"
  pick.items = {
    { frame = ui.prof, width = 210, height = 46 },
  }
  ui.linkMode = W.Dropdown(pick, {
    key = "msgplan.page.linkMode",
    tooltipText = "msgplan.page.linkModeTip",
    options = {
      { value = "recipe", key = "msgplan.page.linkModeRecipe" },
      { value = "item", key = "msgplan.page.linkModeItem" },
    },
    width = 190,
    get = linkMode,
    set = function(mode)
      setLinkMode(mode)
      ui.recipes.Refresh()
    end,
  })
  ui.linkMode.fgId = "msgplan-link-mode"
  pick.items[2] = { frame = ui.linkMode, width = 200, height = 46 }
  ui.search = field(pick, "msgplan.page.search", "msgplan.page.searchPh", function(text)
    state.search = text
    refreshRecipes()
  end)
  ui.search.fgId = "msgplan-recipe-search"
  pick.items[3] = { frame = ui.search, width = 210, height = FIELD_H }
  ui.insertProf = W.Action(pick, {
    key = "msgplan.page.insertProfession",
    tooltip = "msgplan.page.insertProfession",
    tooltipText = "msgplan.page.insertProfessionTip",
    width = 160,
    height = 26,
    onClick = function()
      local slug = state.prof
      local link = slug and ns.ProfessionLink and ns.ProfessionLink.Get(slug)
      if link then
        insertText(link)
        say(L["msgplan.page.inserted"], "success")
      else
        say(L["msgplan.page.noProfLink"], "warning")
      end
    end,
  })
  ui.insertProf.fgId = "msgplan-insert-profession"
  pick.items[4] = { frame = ui.insertProf, width = 160, height = 26, top = W.DROPDOWN_FIELD_Y }
  links.stack:Add(pick, { gap = 4 })
  ui.noProf =
    ns.AddParagraph(links.view, "msgplan.page.noProfessions", { role = "micro", color = "textMuted", gap = 4 })
  local recipeOpts = { gap = 4 }
  ui.recipes = K.NewList(links, {
    look = "flat",
    rowHeight = RECIPE_ROW,
    bind = function(r)
      local quality = r.item and ns.ItemInfo.quality(r.item) or nil
      if r.item and quality == nil then
        -- Not cached yet: ask once, GET_ITEM_INFO_RECEIVED repaints the rows.
        requestItem(r.item)
        ui.pending = true
      end
      local spec = linkMode() == "item" and r.item and { link = "item:" .. r.item } or { spell = r.spell }
      spec.title, spec.hint = r.name, L["msgplan.page.recipeTip"]
      return {
        title = r.name,
        titleHex = quality and ns.ItemInfo.qualityHex(quality) or nil,
        icon = (r.item and itemIcon(r.item)) or spellIcon(r.spell) or UNKNOWN_ICON,
        right = r.skill and string.format(L["msgplan.page.skillLevel"], r.skill) or nil,
        tooltipSpec = spec,
      }
    end,
    onClick = function(r)
      local link, loading = recipeLink(r, linkMode())
      if link then
        insertText(link)
        say(L["msgplan.page.inserted"], "success")
      elseif loading then
        say(L["msgplan.page.itemLoading"], "warning")
      else
        say(L["msgplan.page.noLink"], "warning")
      end
    end,
  })
  links.stack:Add(ui.recipes, recipeOpts)
  ui.noRecipes = ns.AddParagraph(links.view, "msgplan.page.noRecipes", { role = "micro", color = "textMuted", gap = 4 })
  ns.AddParagraph(links.view, "msgplan.page.linkHint", { role = "micro", color = "textMuted", gap = 0 })
  add(links, { gap = 6 })

  ns.On("GET_ITEM_INFO_RECEIVED", function()
    if ui.pending and ui.recipes:IsVisible() then
      ns.Debounce(ui.recipes, 0.3, function()
        ui.pending = false
        ui.recipes.Refresh()
      end)
    end
  end)

  -- Targets ----------------------------------------------------------------------------------------------
  local targets = newSection("targets")
  local kindOptions = {}
  for _, kind in ipairs(ML.KINDS) do
    kindOptions[#kindOptions + 1] = { value = kind, text = L["msgplan.kind." .. kind] }
  end
  ui.pickOptions = {}
  -- The rows live in one host that the section lays out; a row is created when the draft first needs it.
  local host = CreateFrame("Frame", nil, targets)
  function host:fgGridLayout(width)
    return K.StackLayout(host, ui.rows, width, 8)
  end
  targets.stack:Add(host, { gap = 8 })

  local function newRow(index)
    local row = Kit.NewFlow(host)
    row.index = index
    local function target()
      return draft.targets[row.index]
    end
    local function changed()
      refreshTargets()
      refreshAuto()
      relayout()
    end
    row.kind = W.Dropdown(row, {
      key = "msgplan.page.kind",
      options = kindOptions,
      width = 150,
      get = function()
        local t = target()
        return t and t.kind or "GUILD"
      end,
      set = function(v)
        local t = target()
        if t then
          t.kind = v
          if not (ML.NeedsName(v)) then
            t.target = nil
          end
          if v ~= "CHANNEL" then
            t.fallback = nil
          end
          changed()
        end
      end,
    })
    row.whisper = field(row, "msgplan.page.whisperName", "msgplan.page.whisperPh", function(text)
      local t = target()
      if t then
        t.target = text
      end
    end)
    row.channel = field(row, "msgplan.page.channelName", "msgplan.page.channelPh", function(text)
      local t = target()
      if t then
        t.target = text
        refreshTargets()
      end
    end)
    row.pick = W.Dropdown(row, {
      key = "msgplan.page.channelPick",
      options = ui.pickOptions,
      width = 170,
      get = function()
        return ""
      end,
      set = function(v)
        local t = target()
        if t and v ~= "" then
          t.target = v
          changed()
        end
      end,
    })
    row.fallback = field(row, "msgplan.page.fallback", "msgplan.page.fallbackPh", function(text)
      local t = target()
      if t then
        t.fallback = text ~= "" and text or nil
      end
    end)
    row.remove = W.Action(row, {
      key = "msgplan.page.removeTarget",
      tooltip = "msgplan.page.removeTarget",
      width = 150,
      height = 26,
      onClick = function()
        table.remove(draft.targets, row.index)
        changed()
      end,
    })
    row.note = W.Text(row, { role = "micro", color = "textMuted", wrap = true })
    local noteItem = { frame = row.note, full = true, height = 14 }
    row.noteItem = noteItem
    return row
  end

  function refreshTargets()
    local names = channelNames()
    for i = #ui.pickOptions, 1, -1 do
      ui.pickOptions[i] = nil
    end
    ui.pickOptions[1] = { value = "", text = L["msgplan.page.channelPickNone"] }
    for _, name in ipairs(names) do
      ui.pickOptions[#ui.pickOptions + 1] = { value = name, text = name }
    end
    for i = 1, PL.MAX_TARGETS do
      local t = draft.targets[i]
      local row = ui.rows[i]
      if t and not row then
        row = newRow(i)
        ui.rows[i] = row
      end
      if row then
        row:SetShown(t ~= nil)
      end
      if t then
        local items = { { frame = row.kind, width = 160, height = 46 } }
        row.whisper:SetShown(t.kind == "WHISPER")
        row.channel:SetShown(t.kind == "CHANNEL")
        row.pick:SetShown(t.kind == "CHANNEL")
        row.fallback:SetShown(t.kind == "CHANNEL")
        if t.kind == "WHISPER" then
          items[#items + 1] = { frame = row.whisper, width = 220, height = FIELD_H }
          row.whisper.Set(t.target)
        elseif t.kind == "CHANNEL" then
          items[#items + 1] = { frame = row.channel, width = 200, height = FIELD_H }
          items[#items + 1] = { frame = row.pick, width = 180, height = 46 }
          items[#items + 1] = { frame = row.fallback, width = 240, height = FIELD_H }
          row.channel.Set(t.target)
          row.fallback.Set(t.fallback)
        end
        items[#items + 1] = { frame = row.remove, width = 150, height = 26, top = W.DROPDOWN_FIELD_Y }
        local hint = {}
        if ML.NeedsClick(t.kind) then
          hint[#hint + 1] = L["msgplan.page.clickHint"]
        end
        if t.kind ~= "WHISPER" and (t.kind ~= "CHANNEL" or (t.target and t.target ~= "")) then
          local ok, reason, number = MP.Available(t)
          if ok and t.kind == "CHANNEL" then
            hint[#hint + 1] = string.format(L["msgplan.page.joined"], number)
          elseif not ok then
            hint[#hint + 1] = L["msgplan.reason." .. reason]
          end
        end
        row.note:SetText(table.concat(hint, " "))
        row.note:SetShown(#hint > 0)
        if #hint > 0 then
          row.noteItem.height = 16
          items[#items + 1] = row.noteItem
        end
        row.items = items
        for _, frame in ipairs({ row.kind, row.whisper, row.channel, row.pick, row.fallback, row.remove }) do
          local used = false
          for _, item in ipairs(items) do
            used = used or item.frame == frame
          end
          frame:SetShown(used)
        end
      end
    end
    ui.addTarget:SetShown(#draft.targets < PL.MAX_TARGETS)
  end

  ui.addTarget = W.Action(targets, {
    key = "msgplan.page.addTarget",
    width = 180,
    height = 26,
    onClick = function()
      if #draft.targets < PL.MAX_TARGETS then
        draft.targets[#draft.targets + 1] = { kind = "GUILD" }
        refreshTargets()
        refreshAuto()
        relayout()
      end
    end,
  })
  ui.addTarget.fgId = "msgplan-add-target"
  targets.stack:Add(ui.addTarget, { height = 26, width = 180, gap = 0 })
  add(targets, { gap = 6 })

  -- Schedule: interval, start and duration in one row, the two switches in a second ---------------------
  local schedule = newSection("schedule")
  local plan = Kit.NewFlow(schedule)
  ui.every = field(plan, "msgplan.page.everyField", "msgplan.page.manual", function(text)
    draft.every = PL.ParseMinutes(text)
  end, 5)
  ui.start = field(plan, "msgplan.page.startField", "msgplan.page.startKeep", function(text)
    local n = PL.ParseMinutes(text)
    if n == nil and draft.id then
      draft.startDirty = false
    else
      draft.startDirty, draft.startIn = true, n or 0
    end
  end, 5)
  ui.duration = field(plan, "msgplan.page.durationField", "msgplan.page.untilStopped", function(text)
    draft.duration = PL.ParseMinutes(text)
  end, 5)
  ui.every.fgId, ui.start.fgId, ui.duration.fgId = "msgplan-every", "msgplan-start", "msgplan-duration"
  plan.items = {
    { frame = ui.every, width = 136, height = FIELD_H },
    { frame = ui.start, width = 136, height = FIELD_H },
    { frame = ui.duration, width = 136, height = FIELD_H },
  }
  schedule.stack:Add(plan, { gap = 4 })
  local switches = Kit.NewFlow(schedule)
  ui.activeBox = W.Checkbox(switches, {
    key = "msgplan.page.activeBox",
    tooltip = "msgplan.page.activeBox",
    tooltipText = "msgplan.page.activeTip",
    get = function()
      return draft.active
    end,
    set = function(v)
      draft.active = v
    end,
  })
  ui.activeBox.fgId = "msgplan-active"
  ui.autoBox = W.Checkbox(switches, {
    key = "msgplan.page.autoBox",
    tooltip = "msgplan.page.autoBox",
    tooltipText = "msgplan.page.autoTip",
    get = function()
      return draft.auto and PL.CanAuto(draft.targets)
    end,
    set = function(v)
      if PL.CanAuto(draft.targets) then
        draft.auto = v
      end
    end,
  })
  ui.autoBox.fgId = "msgplan-auto"
  switches.items = {
    { frame = ui.activeBox, width = 130, height = 22 },
    { frame = ui.autoBox, width = 210, height = 22 },
  }
  schedule.stack:Add(switches, { gap = 4 })
  ui.autoNeeds =
    ns.AddParagraph(schedule.view, "msgplan.page.autoNeeds", { role = "micro", color = "textMuted", gap = 4 })
  ns.AddParagraph(schedule.view, "msgplan.page.scheduleHint", { role = "micro", color = "textMuted", gap = 0 })
  add(schedule, { gap = 6 })

  -- Refresh ----------------------------------------------------------------------------------------------
  function relayout()
    editor:Layout()
    if ui.recipes:IsVisible() then
      ui.recipes.Refresh()
    end
  end

  function refreshCounter()
    local used, limit, cut, full = ML.ByteCount(draft.text)
    if cut then
      ui.counter:SetText(string.format(L["msgplan.page.bytesCut"], full, used, full))
      W.SetColor(ui.counter, "danger")
    else
      ui.counter:SetText(string.format(L["msgplan.page.bytes"], used, limit))
      W.SetColor(ui.counter, "textMuted")
    end
    local kept = ns.ChatSafe and ns.ChatSafe.Prepare(draft.text, math.huge) or draft.text
    local lost = PL.LostLinks(draft.text, kept)
    local wasShown = ui.lost:IsShown()
    ui.lost:SetText(lost == 1 and L["msgplan.page.lostOne"] or string.format(L["msgplan.page.lostMany"], lost))
    ui.lost:SetShown(lost > 0)
    if wasShown ~= (lost > 0) then
      relayout()
    end
    local shown = ML.Preview(draft.text)
    ui.preview:SetText(
      shown == "" and L["msgplan.page.previewEmpty"] or string.format(L["msgplan.page.preview"], shown)
    )
  end

  function refreshAuto()
    local can = PL.CanAuto(draft.targets)
    if not can then
      draft.auto = false
    end
    ui.autoBox.Refresh()
    if can then
      ui.autoBox:Enable()
    else
      ui.autoBox:Disable()
    end
    ui.autoBox:SetAlpha(can and 1 or 0.5)
    ui.autoNeeds:SetShown(not can)
  end

  function refreshRecipes()
    local options = ui.profOptions
    for i = #options, 1, -1 do
      options[i] = nil
    end
    for _, o in ipairs(ownProfessions()) do
      options[#options + 1] = o
    end
    local valid = false
    for _, o in ipairs(options) do
      valid = valid or o.value == state.prof
    end
    if not valid then
      state.prof = options[1] and options[1].value or nil
    end
    ui.prof:SetShown(#options > 0)
    ui.search:SetShown(#options > 0)
    ui.insertProf:SetShown(#options > 0)
    ui.linkMode:SetShown(#options > 0)
    ui.noProf:SetShown(#options == 0)
    local items = {}
    if state.prof then
      local _, list = ns.RecipeAccess.Get(state.prof)
      items = PL.Recipes(list, ns.RecipeKnown.OwnHas, function(r)
        return ns.RecipeLogic.Name(r, lang())
      end, state.search)
    end
    ui.recipes:SetShown(#items > 0)
    ui.noRecipes:SetShown(#options > 0 and #items == 0)
    recipeOpts.height = K.scaledHeight(RECIPE_ROW) * math.min(math.max(#items, 1), RECIPE_MAX)
    ui.recipes:SetData(items)
    if ui.prof.Refresh then
      ui.prof.Refresh()
    end
  end

  function loadDraft()
    ui.name.Set(draft.name)
    ui.text:SetValue(draft.text)
    textCursor = nil
    ui.every.Set(draft.every and tostring(draft.every) or "")
    ui.start.Set(draft.startDirty and tostring(draft.startIn or 0) or "")
    ui.duration.Set(draft.duration and tostring(draft.duration) or "")
    ui.activeBox.Refresh()
    refreshTargets()
    refreshAuto()
    refreshCounter()
  end

  function refreshAll()
    local items = MP.List()
    ui.shown = items
    ui.list:SetShown(#items > 0)
    ui.list:SetData(items)
    ui.empty:SetShown(#items == 0)
    ui.off:SetShown(not MP.Enabled())
    ui.buttons:Refresh()
    ui.actions:Refresh()
    if state.sel then
      split:SetSelected(token(state.sel))
    elseif split.selected ~= NEW then
      split:SetSelected(nil)
    end
    refreshRecipes()
    showTab()
    view:Layout()
  end

  MP.OnChange(function()
    if container:IsVisible() then
      if state.sel and not MP.Get(state.sel) then
        state.sel = nil
      end
      refreshAll()
    end
  end)

  function view:Show()
    if state.sel and not MP.Get(state.sel) then
      state.sel = nil
    end
    loadDraft()
    refreshAll()
  end
  view.state = state
  view.split = split
  -- Test access.
  view.ui = ui
  function view.Draft()
    return draft
  end
  loadDraft()
  return view
end

ns.RegisterPage({
  id = "messageplan",
  order = 270,
  group = "social",
  title = "page.messageplan",
  icon = ns.ICONS.messageplan,
  aliases = { "nachrichtenplaner", "planer", "messageplan", "planner" },
  build = build,
})
