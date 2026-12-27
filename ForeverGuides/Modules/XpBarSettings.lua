-- Settings card "Experience bar" (Modules/XpBarWindow.lua, XpTracker.lua) on the General tab: show and pin
-- the window, choose the layout, open the editor, the chat message at a level up, auto pause, new
-- session at login, hiding in combat and at the maximum level, reset of the session. Every change goes
-- through Store.set, the window follows through FG_SETTING_CHANGED.
local _, ns = ...
local W, Store = ns.W, ns.Store

local S = {}
ns.XpBarSettings = S

ns.AddLocale("enUS", {
  ["xpbar.set.heading"] = "Experience bar",
  ["xpbar.set.hint"] = "A window with your experience as a bar and texts you place yourself: time per level, XP per hour, rested and quest XP. Left click on the bar opens the level statistics, right click a menu.",
  ["xpbar.set.show"] = "Show bar",
  ["xpbar.set.showTip"] = "Opens or closes the window, same as the key binding and /fg xp.",
  ["xpbar.set.pin"] = "Pin bar",
  ["xpbar.set.pinTip"] = "Pinned: the bar cannot be moved and shows no scale grip and no pin button. Unpinned: drag the bar to move it, the grip in the corner scales it.",
  ["xpbar.set.layout"] = "Layout",
  ["xpbar.set.edit"] = "Edit layout",
  ["xpbar.set.new"] = "New",
  ["xpbar.set.dup"] = "Copy",
  ["xpbar.set.rename"] = "Rename",
  ["xpbar.set.delete"] = "Delete",
  ["xpbar.set.newTitle"] = "New layout",
  ["xpbar.set.renameTitle"] = "Rename layout",
  ["xpbar.set.name"] = "Name",
  ["xpbar.set.from"] = "Based on",
  ["xpbar.set.create"] = "Create",
  ["xpbar.set.deleteTitle"] = "Delete layout",
  ["xpbar.set.deleteText"] = "Deletes the chosen layout for good. Export it in the editor first if you want to keep it.",
  ["xpbar.set.chat"] = "Chat at level up",
  ["xpbar.set.chatTip"] = "Sends a chat message at level up with the time the finished level took and the total played time.",
  ["xpbar.set.chatSelf"] = "In my chat window",
  ["xpbar.set.chatSelfTip"] = "Shows the level-up line in your own chat window.",
  ["xpbar.set.chatGroup"] = "Group (if in one)",
  ["xpbar.set.chatGroupTip"] = "Sends the line to your party, raid or instance group. Skipped when you are not in a group.",
  ["xpbar.set.chatGuild"] = "Guild",
  ["xpbar.set.chatGuildTip"] = "Sends the line to the guild chat. Skipped when you are not in a guild.",
  ["xpbar.set.chatSay"] = "Say",
  ["xpbar.set.chatSayTip"] = "Sends the line to Say. The game blocks addons from writing to Say outside instances without a key press, so it usually fails there. You then get one hint and the line in your own window.",
  ["xpbar.set.autoPause"] = "Pause automatically",
  ["xpbar.set.autoPauseTip"] = "Pauses the session while you are marked away: session time and XP per hour stand still. The five minutes before the game marks you away do not count.",
  ["xpbar.set.idlePause"] = "Pause when idle",
  ["xpbar.set.idlePauseTip"] = "Pauses the session when you do nothing for a while (no movement, combat, casting or windows). The idle time does not count, any activity continues the session. Flights count as activity.",
  ["xpbar.set.idleAfter"] = "Idle after",
  ["xpbar.set.idleAfterTip"] = "Seconds without activity before the session counts as idle.",
  ["xpbar.set.newSession"] = "New session after break",
  ["xpbar.set.newSessionTip"] = "Starts a new session at login when the last one ended more than 10 minutes ago. A reload or a short disconnect keeps the current one.",
  ["xpbar.set.combat"] = "Hide in combat",
  ["xpbar.set.maxLevel"] = "Show at max level",
  ["xpbar.set.maxLevelTip"] = "Keeps the bar on screen at the maximum level, where the experience no longer counts.",
  ["xpbar.set.reset"] = "Reset session",
})
ns.AddLocale("deDE", {
  ["xpbar.set.heading"] = "Erfahrungsleiste",
  ["xpbar.set.hint"] = "Ein Fenster mit deiner Erfahrung als Leiste und Texten, die du selbst platzierst: Zeit pro Stufe, EP pro Stunde, Ausgeruht und Quest-EP. Ein Linksklick auf die Leiste öffnet die Level-Statistik, ein Rechtsklick ein Menü.",
  ["xpbar.set.show"] = "Leiste anzeigen",
  ["xpbar.set.showTip"] = "Öffnet oder schließt das Fenster, wie die Tastenbelegung und /fg erfahrung.",
  ["xpbar.set.pin"] = "Leiste anheften",
  ["xpbar.set.pinTip"] = "Angeheftet: Die Leiste lässt sich nicht verschieben und zeigt weder Skalierungsgriff noch Anheften-Knopf. Gelöst: Ziehe die Leiste zum Verschieben, der Griff in der Ecke skaliert sie.",
  ["xpbar.set.layout"] = "Layout",
  ["xpbar.set.edit"] = "Layout bearbeiten",
  ["xpbar.set.new"] = "Neu",
  ["xpbar.set.dup"] = "Kopieren",
  ["xpbar.set.rename"] = "Umbenennen",
  ["xpbar.set.delete"] = "Löschen",
  ["xpbar.set.newTitle"] = "Neues Layout",
  ["xpbar.set.renameTitle"] = "Layout umbenennen",
  ["xpbar.set.name"] = "Name",
  ["xpbar.set.from"] = "Basierend auf",
  ["xpbar.set.create"] = "Anlegen",
  ["xpbar.set.deleteTitle"] = "Layout löschen",
  ["xpbar.set.deleteText"] = "Löscht das gewählte Layout endgültig. Exportiere es vorher im Editor, wenn du es behalten willst.",
  ["xpbar.set.chat"] = "Chat bei Stufenaufstieg",
  ["xpbar.set.chatTip"] = "Schickt beim Stufenaufstieg eine Chatmeldung mit der Zeit der abgeschlossenen Stufe und der gesamten Spielzeit.",
  ["xpbar.set.chatSelf"] = "Im eigenen Chat",
  ["xpbar.set.chatSelfTip"] = "Zeigt die Aufstiegszeile in deinem eigenen Chatfenster.",
  ["xpbar.set.chatGroup"] = "Gruppe (falls da)",
  ["xpbar.set.chatGroupTip"] = "Sendet die Zeile an deine Gruppe, deinen Raid oder deine Instanzgruppe. Entfällt, wenn du in keiner Gruppe bist.",
  ["xpbar.set.chatGuild"] = "Gilde",
  ["xpbar.set.chatGuildTip"] = "Sendet die Zeile in den Gildenchat. Entfällt, wenn du in keiner Gilde bist.",
  ["xpbar.set.chatSay"] = "Sagen",
  ["xpbar.set.chatSayTip"] = "Sendet die Zeile per Sagen. Das Spiel sperrt Addons außerhalb von Instanzen ohne Tastendruck für Sagen, daher scheitert es dort meist. Du bekommst dann einen Hinweis und die Zeile im eigenen Fenster.",
  ["xpbar.set.autoPause"] = "Automatisch pausieren",
  ["xpbar.set.autoPauseTip"] = "Pausiert die Sitzung, solange du als abwesend markiert bist: Sitzungszeit und EP pro Stunde stehen still. Die fünf Minuten vor der Markierung durch das Spiel zählen nicht mit.",
  ["xpbar.set.idlePause"] = "Bei Inaktivität pausieren",
  ["xpbar.set.idlePauseTip"] = "Pausiert die Sitzung, wenn du eine Weile nichts tust (keine Bewegung, kein Kampf, kein Zauber, keine Fenster). Die Leerlaufzeit zählt nicht mit, jede Aktivität setzt die Sitzung fort. Flüge zählen als Aktivität.",
  ["xpbar.set.idleAfter"] = "Inaktiv nach",
  ["xpbar.set.idleAfterTip"] = "Sekunden ohne Aktivität, bis die Sitzung als inaktiv gilt.",
  ["xpbar.set.newSession"] = "Neue Sitzung nach Pause",
  ["xpbar.set.newSessionTip"] = "Startet beim Anmelden eine neue Sitzung, wenn die letzte mehr als 10 Minuten zurückliegt. Ein Neuladen oder eine kurze Trennung behält die laufende Sitzung.",
  ["xpbar.set.combat"] = "Im Kampf ausblenden",
  ["xpbar.set.maxLevel"] = "Bei Maximalstufe anzeigen",
  ["xpbar.set.maxLevelTip"] = "Lässt die Leiste auf der Maximalstufe sichtbar, wo die Erfahrung nicht mehr zählt.",
  ["xpbar.set.reset"] = "Sitzung zurücksetzen",
})

-- The stable id of a control: the locale key with dashes, the search and the jumps know it by this.
local function idOf(key)
  return (key:gsub("%.", "-"))
end

local function toggle(view, labelKey, tipKey, get, set)
  local control = W.Toggle(view.content, {
    key = labelKey,
    get = get,
    set = set,
    tooltip = labelKey,
    tooltipText = tipKey,
  })
  control.fgId = idOf(labelKey)
  view.stack:Add(control, { height = 24, gap = 6 })
end

-- A toggle on one flag of settings.xpBar; the window repairs the value through Config().
local function flag(view, key, labelKey, tipKey)
  toggle(view, labelKey, tipKey, function()
    return ns.XpBar.Config()[key] == true
  end, function(v)
    Store.set("settings.xpBar." .. key, v == true)
  end)
end

-- The four targets of the level-up line, indented below the master toggle. They are shown dimmed and
-- do not react while the master toggle is off.
local CHAT_BOXES = {
  { "self", "xpbar.set.chatSelf", "xpbar.set.chatSelfTip" },
  { "group", "xpbar.set.chatGroup", "xpbar.set.chatGroupTip" },
  { "guild", "xpbar.set.chatGuild", "xpbar.set.chatGuildTip" },
  { "say", "xpbar.set.chatSay", "xpbar.set.chatSayTip" },
}

local function chatEnabled()
  return ns.XpBar.Config().chatLevelUp == true
end

-- The card and the page of the bar build the same controls, so every built set is kept and repainted.
S.chatBoxes, S.layoutChoices = {}, {}

local function paintChatBoxes()
  local on = chatEnabled()
  for _, box in ipairs(S.chatBoxes) do
    box:SetEnabled(on)
    box:SetAlpha(on and 1 or 0.5)
    box.Refresh()
  end
end

local function addChatTargets(view)
  for _, def in ipairs(CHAT_BOXES) do
    local key = def[1]
    local box = W.Checkbox(view.content, {
      key = def[2],
      tooltip = def[2],
      tooltipText = def[3],
      get = function()
        return ns.XpTracker.ChatChannels()[key]
      end,
      set = function(v)
        if chatEnabled() then
          Store.set("settings.xpBar.chat." .. key, v == true)
        end
      end,
    })
    box.fgId = idOf(def[2])
    view.stack:Add(box, { height = 22, gap = 4, indent = 24 })
    S.chatBoxes[#S.chatBoxes + 1] = box
  end
  paintChatBoxes()
end

-- Builds the controls into a page view. opts.page: the page of the bar has its own title and intro, so
-- the heading and the hint of the card are left out.
function S.Add(view, opts)
  local XW = ns.XpBar
  if not (opts and opts.page) then
    ns.AddHeading(view, "xpbar.set.heading")
    ns.AddParagraph(view, "xpbar.set.hint", { role = "micro", color = "textMuted" })
  end
  toggle(view, "xpbar.set.show", "xpbar.set.showTip", XW.IsWanted, XW.SetWanted)

  -- The list is refilled in place on every read: layouts come and go while the card is open.
  local options = {}
  local function fillOptions()
    for i = #options, 1, -1 do
      options[i] = nil
    end
    for _, entry in ipairs(XW.Layouts()) do
      options[#options + 1] = { value = entry.id, text = entry.name }
    end
  end
  local layout = W.Dropdown(view.content, {
    key = "xpbar.set.layout",
    width = 240,
    options = options,
    get = function()
      fillOptions()
      return XW.Config().layoutId
    end,
    set = XW.SetLayout,
  })
  layout.fgId = "xpbar-set-layout"
  view.stack:Add(layout, { height = 46, width = 240 })
  S.layoutChoices[#S.layoutChoices + 1] = layout
  local edit = W.Button(view.content, {
    key = "xpbar.set.edit",
    width = 190,
    opens = true,
    onClick = XW.Edit,
  })
  edit.fgId = "xpbar-set-edit"
  view.stack:Add(edit, { height = 26, width = 190, gap = 8 })

  -- The page of the bar has room for everything, the card keeps the rest behind "More settings".
  local more = opts and opts.page and view or W.Accordion(view, { id = view.id or "xpbar.main" })
  toggle(more, "xpbar.set.pin", "xpbar.set.pinTip", function()
    return XW.Config().pinned
  end, XW.SetPinned)
  local buttons = ns.LayoutSet.BuildButtons(more.content, XW.LayoutSet)
  buttons.fgId = "xpbar-set-layoutButtons"
  more.stack:Add(buttons, { height = ns.LayoutSet.BUTTONS_H, width = ns.LayoutSet.BUTTONS_W, gap = 8 })
  flag(more, "chatLevelUp", "xpbar.set.chat", "xpbar.set.chatTip")
  addChatTargets(more)
  flag(more, "autoPause", "xpbar.set.autoPause", "xpbar.set.autoPauseTip")
  flag(more, "idlePause", "xpbar.set.idlePause", "xpbar.set.idlePauseTip")
  local after = W.Slider(more.content, {
    key = "xpbar.set.idleAfter",
    tooltipText = "xpbar.set.idleAfterTip",
    min = ns.XpLogic.IDLE_MIN,
    max = ns.XpLogic.IDLE_MAX,
    step = 10,
    get = function()
      return ns.XpBar.Config().idleAfter
    end,
    set = function(v)
      Store.set("settings.xpBar.idleAfter", ns.XpLogic.IdleAfter(v))
    end,
    format = function(v)
      return string.format("%d s", math.floor(v + 0.5))
    end,
  })
  after.fgId = "xpbar-set-idleAfter"
  more.stack:Add(after, { height = 42, width = 240, gap = 6 })
  flag(more, "sessionResetOnLogin", "xpbar.set.newSession", "xpbar.set.newSessionTip")
  flag(more, "hideInCombat", "xpbar.set.combat")
  flag(more, "showAtMax", "xpbar.set.maxLevel", "xpbar.set.maxLevelTip")
  local reset = W.Button(more.content, {
    key = "xpbar.set.reset",
    width = 240,
    onClick = ns.XpTracker.ResetSession,
  })
  reset.fgId = "xpbar-set-reset"
  more.stack:Add(reset, { height = 26, width = 240 })
end

-- The layout list follows every change of the layouts, whoever made it.
ns.On("FG_SETTING_CHANGED", function(_, path)
  if path == "settings.xpBar.chatLevelUp" then
    paintChatBoxes()
  end
  if type(path) == "string" and path:find("^settings%.xpBar%.layout") then
    for _, choice in ipairs(S.layoutChoices) do
      choice.Refresh()
    end
  end
end)

ns.SettingsPage.Add(S.Add, "general", "xpbar.main")
