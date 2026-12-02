-- Fishing helper, the two cards of the overview that look beyond the own session: the Stranglethorn Fishing
-- Extravaganza (next window with countdown, short rules, details, the place on the map) and the fishing quests of
-- the character. The window maths and the quest choice live in EventsLogic, the quests in FishingQuests.lua.
-- fish.EventCard.Build(container, width) draws both cards into the container and answers their height.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local W, L, K, Theme = FG.W, FG.L, FG.PageKit, FG.Theme
local E = fish.EventsLogic

FG.AddLocale("enUS", {
  ["fish.event.title"] = "Stranglethorn Fishing Extravaganza",
  ["fish.event.running"] = "Running now, %s left",
  ["fish.event.next"] = "Next start in %s",
  ["fish.event.in.days"] = "%d d %d:%02d:%02d",
  ["fish.event.in.hours"] = "%d:%02d:%02d",
  ["fish.event.when"] = "%s %s to %s, realm time",
  ["fish.event.custom"] = "Your own times are set.",
  ["fish.event.rules"] = "Catch %s in Stranglethorn Vale and turn in %d to Riggle Bassbait in Booty Bay. The first turn-in wins.",
  ["fish.event.details"] = "Details",
  ["fish.event.details.hide"] = "Hide details",
  ["fish.event.map"] = "Map",
  ["fish.event.place"] = "Riggle Bassbait, Booty Bay",
  ["fish.event.unverified"] = "not checked in Forever",
  ["fish.event.unverified.short"] = "unchecked",
  ["fish.event.unverified.tip"] = "This comes from the regular game data and was not checked in Forever.",
  ["fish.event.d.master"] = "Riggle Bassbait in Booty Bay gives the quest Master Angler. The quest is in Forever.",
  ["fish.event.d.apprentice"] = "Jang in Booty Bay gives the quest Apprentice Angler. Not checked in Forever.",
  ["fish.event.d.times"] = "The times follow the schedule of the game, every Sunday 14:00 to 16:00 realm time. Not checked in Forever.",
  ["fish.event.d.rules"] = "The number of fish and the rule of the first turn-in are not checked in Forever.",
  ["fish.event.day.1"] = "Sunday",
  ["fish.event.day.2"] = "Monday",
  ["fish.event.day.3"] = "Tuesday",
  ["fish.event.day.4"] = "Wednesday",
  ["fish.event.day.5"] = "Thursday",
  ["fish.event.day.6"] = "Friday",
  ["fish.event.day.7"] = "Saturday",
  ["fish.event.quests.title"] = "Fishing quests",
  ["fish.event.quests.none"] = "No open fishing quests for this character.",
  ["fish.event.quests.more"] = "%d more fishing quests are not shown.",
  ["fish.event.q.level"] = "Level %d",
  ["fish.event.q.later"] = "Level %d, not reached yet",
  ["fish.event.q.skill"] = "Fishing skill %d",
  ["fish.event.q.giver"] = "from %s",
  ["fish.event.q.goal"] = "Goal: %s",
  ["fish.event.q.place"] = "Place",
  ["fish.event.q.col.quest"] = "Quest",
  ["fish.event.q.col.level"] = "Level",
  ["fish.event.q.col.giver"] = "Giver and place",
  ["fish.event.q.col.goal"] = "Target fish",
  ["fish.event.q.unfold"] = "Show all (%d)",
  ["fish.event.q.fold"] = "Show less",
})
FG.AddLocale("deDE", {
  ["fish.event.title"] = "Anglerwettbewerb im Schlingendorntal",
  ["fish.event.running"] = "Läuft gerade, noch %s",
  ["fish.event.next"] = "Nächster Start in %s",
  ["fish.event.in.days"] = "%d T %d:%02d:%02d",
  ["fish.event.in.hours"] = "%d:%02d:%02d",
  ["fish.event.when"] = "%s %s bis %s Uhr, Realmzeit",
  ["fish.event.custom"] = "Deine eigenen Zeiten sind eingestellt.",
  ["fish.event.rules"] = "Fange %s im Schlingendorntal und gib %d Stück bei Riggle Bassbait in Booty Bay ab. Wer zuerst abgibt, gewinnt.",
  ["fish.event.details"] = "Details",
  ["fish.event.details.hide"] = "Details ausblenden",
  ["fish.event.map"] = "Karte",
  ["fish.event.place"] = "Riggle Bassbait, Booty Bay",
  ["fish.event.unverified"] = "nicht in Forever geprüft",
  ["fish.event.unverified.short"] = "ungeprüft",
  ["fish.event.unverified.tip"] = "Stammt aus den normalen Spieldaten und wurde in Forever nicht geprüft.",
  ["fish.event.d.master"] = "Riggle Bassbait in Booty Bay gibt die Quest Master Angler. Die Quest gibt es in Forever.",
  ["fish.event.d.apprentice"] = "Jang in Booty Bay gibt die Quest Apprentice Angler. In Forever nicht geprüft.",
  ["fish.event.d.times"] = "Die Zeiten folgen dem Plan des Spiels, jeden Sonntag 14:00 bis 16:00 Uhr Realmzeit. In Forever nicht geprüft.",
  ["fish.event.d.rules"] = "Die Anzahl der Fische und die Regel der ersten Abgabe sind in Forever nicht geprüft.",
  ["fish.event.day.1"] = "Sonntag",
  ["fish.event.day.2"] = "Montag",
  ["fish.event.day.3"] = "Dienstag",
  ["fish.event.day.4"] = "Mittwoch",
  ["fish.event.day.5"] = "Donnerstag",
  ["fish.event.day.6"] = "Freitag",
  ["fish.event.day.7"] = "Samstag",
  ["fish.event.quests.title"] = "Angel-Quests",
  ["fish.event.quests.none"] = "Keine offenen Angel-Quests für diesen Charakter.",
  ["fish.event.quests.more"] = "%d weitere Angel-Quests werden nicht gezeigt.",
  ["fish.event.q.level"] = "Stufe %d",
  ["fish.event.q.later"] = "Stufe %d, noch nicht erreicht",
  ["fish.event.q.skill"] = "Angelskill %d",
  ["fish.event.q.giver"] = "von %s",
  ["fish.event.q.goal"] = "Ziel: %s",
  ["fish.event.q.place"] = "Ort",
  ["fish.event.q.col.quest"] = "Quest",
  ["fish.event.q.col.level"] = "Stufe",
  ["fish.event.q.col.giver"] = "Geber & Ort",
  ["fish.event.q.col.goal"] = "Ziel-Fisch",
  ["fish.event.q.unfold"] = "Alle zeigen (%d)",
  ["fish.event.q.fold"] = "Weniger zeigen",
})

local MAX_ROWS, FOLDED_ROWS, PLACE_W, ROW_H, INLINE_MIN = 6, 3, 64, 28, 520
local SP = Theme.space

-- Whether the details are open; kept for the session, like the tab.
local expanded = false
-- The quest table shows its first rows only until the player opens it.
local questsOpen = false

local function options()
  return fish.Controller and fish.Controller.Options() or {}
end

local function offset(now)
  local ok, value = pcall(function()
    return FG.RosterTodos.ServerOffset(now)
  end)
  return ok and type(value) == "number" and value or 0
end

local function countdown(secs)
  local d, h, m, s = E.Parts(secs)
  if d > 0 then
    return string.format(L["fish.event.in.days"], d, h, m, s)
  end
  return string.format(L["fish.event.in.hours"], h, m, s)
end

local function level()
  local ok, value = pcall(function()
    return UnitLevel("player")
  end)
  return ok and type(value) == "number" and value or 0
end

local function isDone(id)
  local kit = FG.GuideKit
  return kit ~= nil and kit.Probe ~= nil and kit.Probe.quest(id) == true
end

-- The title the client knows for a quest in the language of the player, else the English name of the data.
local function questTitle(id, quest)
  local log = rawget(_G, "C_QuestLog")
  if type(log) == "table" and type(log.GetTitleForQuestID) == "function" then
    local ok, title = pcall(log.GetTitleForQuestID, id)
    if ok and type(title) == "string" and title ~= "" then
      return title
    end
  end
  return quest.n
end

local function zoneName(map)
  local api = rawget(_G, "C_Map")
  if type(api) == "table" and type(api.GetMapInfo) == "function" then
    local ok, info = pcall(api.GetMapInfo, map)
    if ok and type(info) == "table" and type(info.name) == "string" then
      return info.name
    end
  end
  return nil
end

local function refreshPage()
  if fish.Hub and fish.Hub.Refresh then
    fish.Hub.Refresh()
  end
end

-- Extravaganza card -----------------------------------------------------------------------------------------------

local function newEventCard(host, o)
  local card = K.SectionCard(host, { key = "fish.event.title", caps = false })
  local body = card.body
  -- The note about the data sits in the header as a small tag, the tooltip carries the reason.
  o.tag = K.Tag(card, { key = "fish.event.unverified.short", tip = L["fish.event.unverified.tip"], color = "textMuted" })
  card:SetActions(o.tag)
  o.state = W.Text(body, { role = "h3", color = "text", wrap = true })
  o.when = W.Text(body, { role = "ui", color = "textSecondary", wrap = true })
  o.rules = W.Text(body, { role = "ui", color = "text", wrap = true })
  o.details = W.Text(body, { role = "ui", color = "textSecondary", wrap = true })
  o.toggle = W.Button(body, {
    key = "fish.event.details",
    width = 110,
    variant = "primary",
    onClick = function()
      expanded = not expanded
      refreshPage()
    end,
  })
  o.map = W.Button(body, {
    key = "fish.event.map",
    width = 90,
    onClick = function()
      local f = E.FACTS
      K.PlaceOnMap({ map = f.map, x = f.x, y = f.y, label = L["fish.event.place"] })
    end,
  })
  card:SetBody(function(width)
    o.tag:Fit(160)
    local btnW = o.toggle:GetWidth() + SP.sm + o.map:GetWidth()
    local inline = width >= INLINE_MIN
    local textW = inline and (width - btnW - SP.lg) or width
    o.state:ClearAllPoints()
    o.state:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    local y = W.FitLabel(o.state, textW) + SP.xs
    o.when:ClearAllPoints()
    o.when:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
    y = y + W.FitLabel(o.when, textW)
    o.toggle:ClearAllPoints()
    o.map:ClearAllPoints()
    if inline then
      o.map:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, 0)
      o.toggle:SetPoint("TOPRIGHT", o.map, "TOPLEFT", -SP.sm, 0)
      y = math.max(y, o.toggle:GetHeight())
    else
      y = y + SP.sm
      o.toggle:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
      o.map:SetPoint("LEFT", o.toggle, "RIGHT", SP.sm, 0)
      y = y + o.toggle:GetHeight()
    end
    y = y + SP.sm
    o.rules:ClearAllPoints()
    o.rules:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
    y = y + W.FitLabel(o.rules, width)
    if o.details:IsShown() then
      y = y + SP.sm
      o.details:ClearAllPoints()
      o.details:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
      y = y + W.FitLabel(o.details, width)
    end
    return y
  end)
  return card
end

local function paintEvent(o, now)
  local spec = E.Spec(options())
  local off = offset(now)
  local win = E.Window(now, off, spec)
  local key = win.running and "fish.event.running" or "fish.event.next"
  o.state:SetText(string.format(L[key], countdown(win.running and win.secsToEnd or win.secsToStart)))
  local day = L["fish.event.day." .. spec.weekday]
  o.when:SetText(string.format(L["fish.event.when"], day, E.Clock(win.start, off), E.Clock(win.stop, off)))
  o.rules:SetText(string.format(L["fish.event.rules"], fish.Game.FishName(E.FACTS.item), E.FACTS.count))
  o.details:SetText(table.concat({
    L["fish.event.d.master"],
    L["fish.event.d.apprentice"],
    E.IsDefault(spec) and L["fish.event.d.times"] or L["fish.event.custom"],
    L["fish.event.d.rules"],
  }, "\n"))
  o.details:SetShown(expanded)
  W.SetText(o.toggle.label, expanded and "fish.event.details.hide" or "fish.event.details")
end

-- Quest card ------------------------------------------------------------------------------------------------------

local COLUMNS = K.Columns({
  { id = "name", key = "fish.event.q.col.quest", flex = 3, min = 150, priority = 5 },
  { id = "level", key = "fish.event.q.col.level", width = 56, align = "right", priority = 4 },
  { id = "giver", key = "fish.event.q.col.giver", flex = 3, min = 130, priority = 2 },
  { id = "goal", key = "fish.event.q.col.goal", flex = 2, min = 110, priority = 3 },
  { id = "place", width = PLACE_W, priority = 5 },
})
local CELLS = { "name", "level", "giver", "goal", "place" }

local function cell(row, id, color, justify)
  local fs = W.Text(row, { role = "ui", color = color, justify = justify })
  fs:SetWordWrap(false)
  row[id] = fs
end

local function layoutRow(row, width)
  local lay = COLUMNS:Layout(width)
  for _, id in ipairs(CELLS) do
    local slot = lay.cols[id]
    local part = row[id]
    part:SetShown(slot.shown and (id ~= "place" or row.spot ~= nil))
    if slot.shown then
      part:ClearAllPoints()
      local slotW = slot.w
      if id == "name" and row.tag:IsShown() then
        local tagW = row.tag:Fit(math.min(110, slotW / 2))
        slotW = math.max(40, slotW - tagW - SP.xs)
        row.tag:ClearAllPoints()
        row.tag:SetPoint("LEFT", row, "LEFT", slot.x + slotW + SP.xs, 0)
      end
      if id == "place" then
        part:SetPoint("RIGHT", row, "LEFT", slot.x + slot.w, 0)
      else
        part:SetPoint("LEFT", row, "LEFT", slot.x, 0)
        part:SetWidth(slotW)
      end
    end
  end
  row:SetSize(width, ROW_H)
  return ROW_H
end

local function newRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:EnableMouse(true)
  K.RowHover(row)
  cell(row, "name", "text")
  cell(row, "level", "textSecondary", "RIGHT")
  cell(row, "giver", "textSecondary")
  cell(row, "goal", "textSecondary")
  row.tag = K.Tag(row, { key = "fish.event.unverified.short", tip = L["fish.event.unverified.tip"], color = "textMuted" })
  row.place = W.Button(row, {
    key = "fish.event.q.place",
    width = PLACE_W,
    height = ROW_H - 4,
    onClick = function()
      if row.spot then
        K.PlaceMarker(row.spot)
      end
    end,
  })
  -- A cut cell or a dropped column stays readable: the row names everything in its tooltip.
  row:HookScript("OnEnter", function(self)
    if self.tipTitle then
      FG.ShowTooltip(self, self.tipTitle, self.tipText)
    end
  end)
  row:HookScript("OnLeave", FG.HideTooltip)
  row.fgLayout = layoutRow
  return row
end

local function paintRow(row, entry)
  local q = entry.quest
  local title = questTitle(entry.id, q)
  row.name:SetText(title)
  row.level:SetText(tostring(q.l))
  W.SetColor(row.level, entry.ready and "textSecondary" or "warning")
  local place = {}
  if q.gn and q.gn ~= "" then
    place[#place + 1] = q.gn
  end
  local zone = q.m and zoneName(q.m)
  if zone then
    place[#place + 1] = zone
  end
  row.giver:SetText(table.concat(place, ", "))
  local names = {}
  for _, item in ipairs(q.o or {}) do
    names[#names + 1] = fish.Game.FishName(item)
  end
  row.goal:SetText(table.concat(names, ", "))
  local facts = { string.format(L[entry.ready and "fish.event.q.level" or "fish.event.q.later"], q.l) }
  if q.s > 1 then
    facts[#facts + 1] = string.format(L["fish.event.q.skill"], q.s)
  end
  if #place > 0 then
    facts[#facts + 1] = string.format(L["fish.event.q.giver"], table.concat(place, ", "))
  end
  if #names > 0 then
    facts[#facts + 1] = string.format(L["fish.event.q.goal"], table.concat(names, ", "))
  end
  row.tipTitle, row.tipText = title, table.concat(facts, "\n")
  row.tag:SetShown(not q.v)
  row.spot = q.m and q.x and { map = q.m, x = q.x / 1000, y = q.y / 1000, label = title } or nil
end

local function newQuestCard(host, o)
  local card = K.SectionCard(host, { key = "fish.event.quests.title", caps = false })
  local body = card.body
  o.empty = W.Text(body, { role = "ui", color = "textSecondary", wrap = true })
  o.more = W.Text(body, { role = "small", color = "textMuted", wrap = true })
  o.header = K.ColumnHeader(body, { columns = COLUMNS })
  o.rows = {}
  for i = 1, MAX_ROWS do
    o.rows[i] = newRow(body)
  end
  o.expand = W.Button(card, {
    text = " ",
    width = 130,
    variant = "ghost",
    onClick = function()
      questsOpen = not questsOpen
      refreshPage()
    end,
  })
  card:SetActions(o.expand)
  card:SetBody(function(width)
    o.empty:ClearAllPoints()
    o.empty:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    if o.empty:IsShown() then
      return W.FitLabel(o.empty, width)
    end
    o.header:ClearAllPoints()
    o.header:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    o.header:SetWidth(width)
    local y = o.header:Layout(width)
    for _, row in ipairs(o.rows) do
      if row:IsShown() then
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
        y = y + row:fgLayout(width)
      end
    end
    if o.more:IsShown() then
      o.more:ClearAllPoints()
      o.more:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(y + SP.sm))
      y = y + SP.sm + W.FitLabel(o.more, width)
    end
    return y
  end)
  return card
end

local function paintQuests(o)
  local data = fish.QuestData and fish.QuestData.quests or {}
  local list = E.OpenQuests(data, { faction = K.PlayerFaction(), level = level(), done = isDone })
  local total = math.min(#list, MAX_ROWS)
  local limit = (questsOpen or total <= FOLDED_ROWS) and total or FOLDED_ROWS
  for i, row in ipairs(o.rows) do
    local entry = list[i]
    row:SetShown(entry ~= nil and i <= limit)
    if entry then
      paintRow(row, entry)
    end
  end
  o.empty:SetShown(#list == 0)
  o.empty:SetText(L["fish.event.quests.none"])
  o.header:SetShown(#list > 0)
  o.more:SetShown(#list > MAX_ROWS)
  if #list > MAX_ROWS then
    o.more:SetText(string.format(L["fish.event.quests.more"], #list - MAX_ROWS))
  end
  o.expand:SetShown(total > FOLDED_ROWS)
  if total > FOLDED_ROWS then
    local text = questsOpen and L["fish.event.q.fold"] or string.format(L["fish.event.q.unfold"], total)
    W.SetText(o.expand.label, nil, text)
    o.expand:SetWidth(o.expand:Fit(200))
  end
end

-- Build -----------------------------------------------------------------------------------------------------------

local EventCard = {}
fish.EventCard = EventCard

-- Draws both cards into the container at the given width and answers the height. The first call creates them, every
-- later call refreshes the texts and the countdown.
function EventCard.Build(container, width)
  local o = container.fgEventCards
  if not o then
    o = {}
    container.fgEventCards = o
    o.eventCard = newEventCard(container, o)
    o.questCard = newQuestCard(container, o)
  end
  paintEvent(o, fish.Game.Epoch())
  paintQuests(o)
  o.eventCard:ClearAllPoints()
  o.eventCard:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
  local height = o.eventCard:fgLayout(width)
  o.questCard:ClearAllPoints()
  o.questCard:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -(height + SP.lg))
  height = height + SP.lg + o.questCard:fgLayout(width)
  container:SetSize(width, height)
  return height
end
