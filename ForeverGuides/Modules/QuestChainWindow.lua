-- The window of one quest of an instance: its chain in order (prequests first, then the chosen quest and the
-- follow-up steps, branches as labelled groups), per step the faction, the levels, the experience, the giver with the zone and two buttons, "Set marker"
-- (waypoint at the giver) and "Map" (opens the map at the giver). A step without a place keeps both buttons
-- greyed out and says why in its text. The rules are in Modules/QuestChainLogic.lua. Nothing here is protected,
-- the window closes with ns.SafeHide (Esc stack of the shell), so it works in combat.
-- Keys: Up, Down and Tab walk the buttons, Enter and Space press the focused one (without a focus Enter sets
-- the marker of the chosen quest), Esc closes. Other keys reach the game.
local _, ns = ...
local W, L, Theme, QC = ns.W, ns.L, ns.Theme, ns.QuestChainLogic

ns.AddLocale("enUS", {
  ["questchain.title"] = "Quest chain",
  ["questchain.close"] = "Close quest chain",
  ["questchain.steps.one"] = "1 step",
  ["questchain.steps.other"] = "%d steps",
  ["questchain.level"] = "Quest level %s",
  ["questchain.levelUnknown"] = "Quest level not in the data",
  ["questchain.from"] = "Available from level %d",
  ["questchain.fromPartial"] = "Available from level %d or later (not every step has a level)",
  ["questchain.fromUnknown"] = "Minimum level not in the data",
  ["questchain.stepLevel"] = "Level %d",
  ["questchain.stepLevelUnknown"] = "Level ?",
  ["questchain.stepFrom"] = "from level %d",
  ["questchain.stepFromChain"] = "from level %d with its prequests",
  ["questchain.stepFromHint"] = "from about level %d (hint, minimum level not in the data)",
  ["questchain.stepFromUnknown"] = "from level: not in the data",
  ["questchain.xp"] = "%s XP",
  ["questchain.giver"] = "Giver: %s",
  ["questchain.giverZone"] = "Giver: %s in %s",
  ["questchain.giverNone"] = "Giver not recorded",
  ["questchain.placeNone"] = "Place not recorded, so no waypoint and no map",
  ["questchain.tag.chosen"] = "This quest",
  ["questchain.tag.access"] = "Access quest",
  ["questchain.where.inside"] = "Inside",
  ["questchain.where.outside"] = "Outside",
  ["questchain.tag.from"] = "From %s",
  ["questchain.unknown"] = "Quest #%d",
  ["questchain.unknownNamed"] = "%s (#%d)",
  ["questchain.pair"] = "Counterpart of the other faction: %s",
  ["questchain.marker"] = "Set waypoint",
  ["questchain.markerTip"] = "Sets a waypoint at the giver of this step.",
  ["questchain.map"] = "Map",
  ["questchain.mapTip"] = "Shows the giver of this step on the map.",
  ["questchain.next"] = "Next: %s",
  ["questchain.noteTruncated"] = "The chain is long: only the last %d steps are shown.",
  ["questchain.noteCycle"] = "The data has a loop between quests. It was ignored.",
  ["questchain.noteMissing"] = "%d prequests are not in the data.",
  ["questchain.class"] = "Class quest:",
  ["questchain.repeatable"] = "repeatable",
  ["questchain.excl"] = "Excludes: %s",
  ["questchain.lane.faction"] = "%s branch",
  ["questchain.lane.any"] = "One of these is enough",
  ["questchain.lane.var"] = "Variant %d",
  ["questchain.lane.var.sparklematic"] = "Machine %d",
  ["questchain.keys"] = "Up and Down arrows move between the buttons. Enter presses, Esc closes.",
})

ns.AddLocale("deDE", {
  ["questchain.title"] = "Questreihe",
  ["questchain.close"] = "Questreihe schließen",
  ["questchain.steps.one"] = "1 Schritt",
  ["questchain.steps.other"] = "%d Schritte",
  ["questchain.level"] = "Queststufe %s",
  ["questchain.levelUnknown"] = "Queststufe nicht in den Daten",
  ["questchain.from"] = "Verfügbar ab Stufe %d",
  ["questchain.fromPartial"] = "Verfügbar frühestens ab Stufe %d (nicht jeder Schritt hat eine Stufe)",
  ["questchain.fromUnknown"] = "Mindeststufe nicht in den Daten",
  ["questchain.stepLevel"] = "Stufe %d",
  ["questchain.stepLevelUnknown"] = "Stufe ?",
  ["questchain.stepFrom"] = "ab Stufe %d",
  ["questchain.stepFromChain"] = "ab Stufe %d mit den Vorquests",
  ["questchain.stepFromHint"] = "ab etwa Stufe %d (Hinweis, Mindeststufe nicht in den Daten)",
  ["questchain.stepFromUnknown"] = "ab Stufe: nicht in den Daten",
  ["questchain.xp"] = "%s EP",
  ["questchain.giver"] = "Geber: %s",
  ["questchain.giverZone"] = "Geber: %s in %s",
  ["questchain.giverNone"] = "Geber nicht erfasst",
  ["questchain.placeNone"] = "Ort nicht erfasst, daher kein Wegpunkt und keine Karte",
  ["questchain.tag.chosen"] = "Diese Quest",
  ["questchain.tag.access"] = "Zugangsquest",
  ["questchain.where.inside"] = "In der Instanz",
  ["questchain.where.outside"] = "Draußen",
  ["questchain.tag.from"] = "Aus %s",
  ["questchain.unknown"] = "Quest #%d",
  ["questchain.unknownNamed"] = "%s (#%d)",
  ["questchain.pair"] = "Gegenstück der anderen Fraktion: %s",
  ["questchain.marker"] = "Wegpunkt setzen",
  ["questchain.markerTip"] = "Setzt einen Wegpunkt beim Geber dieses Schritts.",
  ["questchain.map"] = "Karte",
  ["questchain.mapTip"] = "Zeigt den Geber dieses Schritts auf der Karte.",
  ["questchain.next"] = "Danach: %s",
  ["questchain.noteTruncated"] = "Die Kette ist lang: Es werden nur die letzten %d Schritte gezeigt.",
  ["questchain.noteCycle"] = "Die Daten enthalten eine Schleife zwischen Quests. Sie wurde ignoriert.",
  ["questchain.noteMissing"] = "%d Vorquests fehlen in den Daten.",
  ["questchain.class"] = "Klassenquest:",
  ["questchain.repeatable"] = "wiederholbar",
  ["questchain.excl"] = "Schließt aus: %s",
  ["questchain.lane.faction"] = "Zweig %s",
  ["questchain.lane.any"] = "Eine davon genügt",
  ["questchain.lane.var"] = "Variante %d",
  ["questchain.lane.var.sparklematic"] = "Maschine %d",
  ["questchain.keys"] = "Die Pfeiltasten hoch und runter wechseln zwischen den Knöpfen. Enter drückt, Esc schließt.",
})

local QW = {}
ns.QuestChainWindow = QW

local WIDTH, HEIGHT, TITLE_H, PAD = 540, 480, 24, 12
local NUMBER_W, BUTTON_W, BUTTON_H, GAP = 34, 112, 24, 6
local FOOT_H = 34
local TREE_W = 130
local CONTENT_W = WIDTH - 2 * PAD - 12

local frame

local function name(q)
  return q and (ns.QuestNames and ns.QuestNames.Name(q) or ns.T(q.n)) or nil
end

local function plural(n, key)
  return string.format(L[key .. (n == 1 and ".one" or ".other")], n)
end

-- Texts ------------------------------------------------------------------------------------------------------

-- The faction as text: the word is the cue, the color only adds to it.
function QW.FactionText(faction)
  local token = faction == "A" and "alliance" or faction == "H" and "horde" or "textMuted"
  return Theme.hexText(token, L["kit.faction." .. (faction == "B" and "all" or faction)])
end

local REPEAT_ICON = "Interface\\Buttons\\UI-RefreshButton"

-- Icon and class-colored name of one class token (lifted to AA on the panel surface), nil for a token that is no class.
local function classPart(class, surface)
  local K, R = ns.PageKit, ns.RefLogic
  if type(class) ~= "string" or not (K and R and R.className(class) ~= class) then
    return nil
  end
  local hex = Theme.readable(K.ClassColorHex(class), Theme.hex(surface or "surface3"))
  local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
  local icon = ""
  if coords then
    local px = function(v)
      return math.floor(v * 256 + 0.5)
    end
    icon = string.format(
      "|T%s:14:14:0:0:256:256:%d:%d:%d:%d|t ",
      K.CLASS_ICON_SHEET,
      px(coords[1]),
      px(coords[2]),
      px(coords[3]),
      px(coords[4])
    )
  end
  return string.format("%s|cff%s%s|r", icon, hex:sub(2), R.className(class))
end

-- "Class quest: [icon] Warlock" with the class name in its class color. `class` is one token or a list of tokens (a quest
-- of several classes: "Class quest: Mage, Warlock"). The words carry the meaning, the color and the icon only add to
-- them. Nil when no token is a class.
function QW.ClassText(class, surface)
  local parts = {}
  for _, token in ipairs(type(class) == "table" and class or { class }) do
    parts[#parts + 1] = classPart(token, surface)
  end
  return #parts > 0 and L["questchain.class"] .. " " .. table.concat(parts, ", ") or nil
end

-- The same without any markup, for readers and the keyboard name.
function QW.ClassPlain(class)
  local R = ns.RefLogic
  local names = {}
  for _, token in ipairs(type(class) == "table" and class or { class }) do
    if type(token) == "string" and R and R.className(token) ~= token then
      names[#names + 1] = R.className(token)
    end
  end
  return #names > 0 and L["questchain.class"] .. " " .. table.concat(names, ", ") or nil
end

-- "[icon] repeatable".
function QW.RepeatText()
  return string.format("|T%s:12:12|t %s", REPEAT_ICON, L["questchain.repeatable"])
end

-- Header of a branch: "Alliance branch", "Machine 2", "One of these is enough".
function QW.LaneText(lane)
  if lane.kind == "faction" then
    return string.format(L["questchain.lane.faction"], L["kit.faction." .. lane.faction])
  elseif lane.kind == "var" then
    local key = "questchain.lane.var." .. tostring(lane.grp)
    return string.format(L[key] ~= key and L[key] or L["questchain.lane.var"], lane.var)
  end
  return L["questchain.lane.any"]
end

-- "Schließt aus: A, B" for the quests a step rules out, nil without any.
function QW.ExclText(step)
  local names = {}
  for _, q in ipairs(step.exclQuests or {}) do
    names[#names + 1] = name(q) or ("#" .. tostring(q.id))
  end
  return #names > 0 and string.format(L["questchain.excl"], table.concat(names, ", ")) or nil
end

-- "ab Stufe" text of one step (nil for a placeholder step).
function QW.FromText(avail)
  if not avail then
    return L["questchain.stepFromUnknown"]
  end
  local key = avail.kind == "chain" and "questchain.stepFromChain"
    or avail.kind == "hint" and "questchain.stepFromHint"
    or "questchain.stepFrom"
  return string.format(L[key], avail.level)
end

-- The slug of the instance whose access graph holds this quest (the instance of the window first, then any other), nil
-- when no graph does.
function QW.TreeSlug(inst, quest)
  local id = quest and quest.id
  if type(id) ~= "number" or not ns.AccessLogic then
    return nil
  end
  local function holds(slug)
    for _, step in ipairs(ns.AccessLogic.Steps(slug)) do
      if step.quest == id then
        return true
      end
    end
    return false
  end
  local own = inst and ns.RefLogic.InstanceSlug(inst)
  if own and holds(own) then
    return own
  end
  local slugs = {}
  for slug in pairs(type(ns.Data) == "table" and ns.Data.Access or {}) do
    slugs[#slugs + 1] = slug
  end
  table.sort(slugs)
  for _, slug in ipairs(slugs) do
    if holds(slug) then
      return slug
    end
  end
  return nil
end

-- The place of a step for the marker and the map: { map, x, y, label, zone } or nil.
function QW.Place(step)
  if step.missing or not step.place then
    return nil
  end
  local q = step.quest
  return { map = q.m, x = q.x, y = q.y, label = step.giver or name(q), zone = step.zone and ns.T(step.zone) or nil }
end

-- Title of a quest the data has no row for: the name the client knows, else "Quest #id". Never an error sentence.
function QW.MissingTitle(id)
  local known = ns.QuestNames and ns.QuestNames.NameById(id)
  return known and string.format(L["questchain.unknownNamed"], known, id) or string.format(L["questchain.unknown"], id)
end

-- Title, numbers line and giver line of a step, as plain texts: { title, meta, giver }.
-- opts.listRow: the row of the quest list, where the group header already names the faction.
function QW.Describe(step, inst, opts)
  if step.missing then
    return { title = QW.MissingTitle(step.id), meta = "", giver = "" }
  end
  local tags = {}
  if not (opts and opts.listRow) then
    tags[#tags + 1] = QW.FactionText(step.faction)
  end
  if step.chosen then
    tags[#tags + 1] = Theme.hexText("accent2", L["questchain.tag.chosen"])
  end
  if step.access then
    tags[#tags + 1] = Theme.hexText("textSecondary", L["questchain.tag.access"])
  end
  if step.external and step.inst and step.inst ~= inst then
    tags[#tags + 1] = Theme.hexText("textMuted", string.format(L["questchain.tag.from"], name(step.inst) or "?"))
  end
  local bits = {
    step.level and string.format(L["questchain.stepLevel"], step.level) or L["questchain.stepLevelUnknown"],
    QW.FromText(step.avail),
  }
  if step.xp and step.xp > 0 then
    bits[#bits + 1] = string.format(L["questchain.xp"], step.xp)
  end
  if step.gold and step.gold > 0 and ns.CostLogic then
    bits[#bits + 1] = ns.CostLogic.Format(step.gold)
  end
  if step.repeatable then
    bits[#bits + 1] = QW.RepeatText()
  end
  local class = QW.ClassText(step.class)
  if class then
    bits[#bits + 1] = class
  end
  local giver
  if not step.giver then
    giver = L["questchain.giverNone"]
  elseif step.zone and ns.T(step.zone) then
    giver = string.format(L["questchain.giverZone"], step.giver, ns.T(step.zone))
  else
    giver = string.format(L["questchain.giver"], step.giver)
  end
  if not step.place then
    giver = giver .. ". " .. L["questchain.placeNone"]
  end
  local pair = step.pairQuest and name(step.pairQuest)
  if pair then
    giver = giver .. "\n" .. string.format(L["questchain.pair"], pair)
  end
  local excl = QW.ExclText(step)
  if excl then
    giver = giver .. "\n" .. excl
  end
  return {
    title = (name(step.quest) or "?") .. (#tags > 0 and ("  " .. table.concat(tags, "  ")) or ""),
    meta = table.concat(bits, " · "),
    giver = giver,
    lane = step.laneStart and step.lane and QW.LaneText(step.lane) or nil,
  }
end

-- Header lines: the faction and the number of steps, then the levels of the chosen quest.
function QW.HeadLines(chain)
  local last = chain.chosen or chain.steps[#chain.steps]
  local first = QW.FactionText(chain.faction) .. " · " .. plural(#chain.steps, "questchain.steps")
  local level = last and last.level and string.format(L["questchain.level"], last.level) or L["questchain.levelUnknown"]
  local from
  if chain.availableFrom then
    from = string.format(L[chain.partial and "questchain.fromPartial" or "questchain.from"], chain.availableFrom)
  else
    from = L["questchain.fromUnknown"]
  end
  return first, level .. " · " .. from
end

-- Notes under the steps: what comes next and what the data cannot say.
function QW.FootLines(chain)
  local lines = {}
  if #chain.next > 0 then
    local names = {}
    for _, step in ipairs(chain.next) do
      names[#names + 1] = step.missing and ("#" .. step.id) or (name(step.quest) or "?")
    end
    lines[#lines + 1] = string.format(L["questchain.next"], table.concat(names, ", "))
  end
  if chain.truncated then
    lines[#lines + 1] = string.format(L["questchain.noteTruncated"], QC.MAX_STEPS)
  end
  if chain.cycle then
    lines[#lines + 1] = L["questchain.noteCycle"]
  end
  if chain.missing > 0 then
    lines[#lines + 1] = string.format(L["questchain.noteMissing"], chain.missing)
  end
  return lines
end

-- Rows -------------------------------------------------------------------------------------------------------

local function ceil(fs)
  return math.ceil(fs:GetStringHeight())
end

local function makeRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  row.bar = row:CreateTexture(nil, "ARTWORK")
  row.bar:SetPoint("TOPLEFT")
  row.bar:SetPoint("BOTTOMLEFT")
  row.bar:SetWidth(3)
  row.line = row:CreateTexture(nil, "ARTWORK")
  row.line:SetPoint("BOTTOMLEFT")
  row.line:SetPoint("BOTTOMRIGHT")
  row.line:SetHeight(1)
  ns.Bind(row, function()
    row.line:SetColorTexture(Theme.fillColor("line"))
    row.bar:SetColorTexture(Theme.color("accent2"))
    row.bg:SetColorTexture(Theme.color("accent2", row.chosen and 0.14 or 0))
  end)
  row.number = W.Text(row, { role = "h3", family = "heading", color = "accent2", justify = "CENTER" })
  row.lane = W.Text(row, { role = "ui", color = "accent2", wrap = true })
  row.title = W.Text(row, { role = "ui", color = "text", wrap = true })
  row.meta = W.Text(row, { role = "ui", color = "textSecondary", wrap = true })
  row.giver = W.Text(row, { role = "ui", color = "textSecondary", wrap = true })
  row.marker = W.Action(row, {
    key = "questchain.marker",
    tooltip = "questchain.marker",
    tooltipText = "questchain.markerTip",
    width = BUTTON_W,
    height = BUTTON_H,
    onClick = function()
      if row.place then
        ns.PageKit.PlaceMarker(row.place)
      end
    end,
  })
  row.map = W.Action(row, {
    key = "questchain.map",
    tooltip = "questchain.map",
    tooltipText = "questchain.mapTip",
    opens = true,
    width = BUTTON_W,
    height = BUTTON_H,
    onClick = function()
      if row.place then
        ns.PageKit.PlaceOnMap(row.place)
      end
    end,
  })

  function row:fgLayout(width)
    local textX = NUMBER_W + 6
    local textW = math.max(60, width - textX - BUTTON_W - 2 * PAD)
    local y = PAD
    if self.lane:IsShown() then
      self.lane:ClearAllPoints()
      self.lane:SetPoint("TOPLEFT", self, "TOPLEFT", PAD, -y)
      self.lane:SetWidth(math.max(60, width - 2 * PAD - BUTTON_W))
      y = y + ceil(self.lane) + 4
    end
    self.number:ClearAllPoints()
    self.number:SetPoint("TOPLEFT", self, "TOPLEFT", 4, -y)
    self.number:SetWidth(NUMBER_W)
    for _, fs in ipairs({ self.title, self.meta, self.giver }) do
      if fs:IsShown() then
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", self, "TOPLEFT", textX, -y)
        fs:SetWidth(textW)
        y = y + ceil(fs) + 2
      end
    end
    self.marker:ClearAllPoints()
    self.marker:SetPoint("TOPRIGHT", self, "TOPRIGHT", -PAD, -PAD)
    self.map:ClearAllPoints()
    self.map:SetPoint("TOPRIGHT", self.marker, "BOTTOMRIGHT", 0, -GAP)
    local buttons = self.marker:IsShown() and (PAD + 2 * BUTTON_H + GAP) or 0
    return math.max(y + PAD - 2, buttons + PAD)
  end
  return row
end

local function paintRow(row, step, chain, inst)
  local text = QW.Describe(step, inst)
  row.step = step
  row.chosen = step.chosen == true
  row.place = QW.Place(step)
  row.number:SetText(tostring(step.number))
  row.lane:SetText(text.lane or "")
  row.lane:SetShown(text.lane ~= nil)
  row.title:SetText(text.title)
  row.meta:SetText(text.meta)
  row.meta:SetShown(text.meta ~= "")
  row.giver:SetText(text.giver)
  row.giver:SetShown(text.giver ~= "")
  row.bar:SetShown(row.chosen)
  row.bg:SetColorTexture(Theme.color("accent2", row.chosen and 0.14 or 0))
  local usable = row.place ~= nil
  row.marker:SetShown(not step.missing)
  row.map:SetShown(not step.missing)
  row.marker:SetEnabled(usable)
  row.map:SetEnabled(usable)
  row.chain = chain
end

-- Window -----------------------------------------------------------------------------------------------------

local function inside(node, root)
  while node do
    if node == root then
      return true
    end
    node = node:GetParent()
  end
  return false
end

-- The buttons the keys walk: enabled and visible, top to bottom.
local function stops(f)
  local list = {}
  for _, row in ipairs(f.rows) do
    if row:IsShown() then
      for _, b in ipairs({ row.marker, row.map }) do
        if b:IsVisible() and b:IsEnabled() then
          list[#list + 1] = b
        end
      end
    end
  end
  return list
end

local function move(f, step)
  local list = stops(f)
  if #list == 0 then
    return
  end
  local index = 0
  for i, b in ipairs(list) do
    if b == ns.Focus.current then
      index = i
    end
  end
  if index == 0 then
    index = step > 0 and 1 or #list
  else
    index = index + step
    index = index < 1 and #list or index > #list and 1 or index
  end
  ns.Focus.set(list[index])
end

local function handleKey(f, key)
  if key == "ESCAPE" then
    return ns.EscStack.Close(f)
  end
  local current = ns.Focus.current
  local mine = current ~= nil and inside(current, f)
  -- Other keys only with the pointer over the window or the focus in it, so walking keeps working.
  if not mine and not f:IsMouseOver() then
    return false
  end
  if key == "TAB" then
    move(f, IsShiftKeyDown() and -1 or 1)
    return true
  elseif key == "UP" or key == "DOWN" then
    move(f, key == "UP" and -1 or 1)
    return true
  elseif key == "ENTER" or key == "SPACE" then
    if mine then
      return ns.Focus.activate()
    elseif key == "ENTER" and f.chain then
      local last = f.chain.chosen or f.chain.steps[#f.chain.steps]
      local place = last and QW.Place(last)
      if place then
        ns.PageKit.PlaceMarker(place)
        return true
      end
    end
  end
  return false
end

local function layout(f)
  local top = ns.WindowShell.HeadHeight(f) + 8
  f.head:ClearAllPoints()
  f.head:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -top)
  f.head:SetWidth(WIDTH - 2 * PAD)
  local y = top + ceil(f.head) + 2
  f.sub:ClearAllPoints()
  f.sub:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  f.sub:SetWidth(WIDTH - 2 * PAD)
  y = y + ceil(f.sub) + 2
  f.where:ClearAllPoints()
  f.where:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  f.where:SetWidth(WIDTH - 2 * PAD - TREE_W - 8)
  f.tree:ClearAllPoints()
  f.tree:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -(y - 3))
  y = y + math.max(ceil(f.where), f.tree:IsShown() and 16 or 0) + 8
  f.scroll:ClearAllPoints()
  f.scroll:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
  f.scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, PAD + FOOT_H)

  local at = 0
  for _, row in ipairs(f.rows) do
    if row:IsShown() then
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", f.scroll.content, "TOPLEFT", 0, -at)
      row:SetWidth(CONTENT_W)
      local h = row:fgLayout(CONTENT_W)
      row:SetHeight(h)
      at = at + h
    end
  end
  if f.foot:IsShown() then
    f.foot:ClearAllPoints()
    f.foot:SetPoint("TOPLEFT", f.scroll.content, "TOPLEFT", 4, -(at + 10))
    f.foot:SetWidth(CONTENT_W - 8)
    at = at + 10 + ceil(f.foot) + 8
  end
  f.scroll:SetContentHeight(at)
end

local function create()
  local f = CreateFrame("Frame", "FGQuestChainWindow", UIParent)
  f:SetSize(WIDTH, HEIGHT)
  f:SetPoint("CENTER", UIParent, "CENTER", 200, 0)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  W.Fill(f, "bg", 0.97)
  local shell = ns.WindowShell.Attach(f, { title = "questchain.title", titleHeight = TITLE_H, shadow = true })
  local close = W.Action(shell.titleBar, { icon = "close", size = 18, tooltip = "questchain.close" })
  close:SetPoint("RIGHT", -4, 0)
  close:SetScript(
    "OnClick",
    ns.Wrap("questchain-close", function()
      ns.SafeHide(f)
    end)
  )
  shell.titleText:ClearAllPoints()
  shell.titleText:SetPoint("LEFT", 8, 0)
  shell.titleText:SetPoint("RIGHT", close, "LEFT", -4, 0)
  f.close = close

  f.head = W.Text(f, { role = "h3", color = "text", wrap = true })
  f.sub = W.Text(f, { role = "ui", color = "textSecondary", wrap = true })
  f.where = W.Text(f, { role = "micro", color = "textMuted", wrap = true })
  f.tree = W.Action(f, {
    key = "qgraph.tree",
    tooltip = "qgraph.tree",
    tooltipText = "qgraph.treeTip",
    height = 22,
    width = TREE_W,
    opens = true,
    onClick = function()
      if f.treeSlug and f.quest then
        local slug, id = f.treeSlug, f.quest.id
        QW.Close()
        ns.Router:navigate("instances/" .. slug .. "/access/" .. id)
      end
    end,
  })
  f.scroll = W.ScrollArea(f)
  f.foot = W.Text(f.scroll.content, { role = "ui", color = "textSecondary", wrap = true })
  f.keys = W.Text(f, { key = "questchain.keys", role = "micro", color = "textMuted", wrap = true })
  f.keys:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD)
  f.keys:SetWidth(WIDTH - 2 * PAD)
  f.rows = {}

  f:SetScript("OnShow", function()
    f:SetScale(Theme.windowScale())
    f:Raise()
    ns.WindowShell.FitToScreen(f)
  end)
  f:SetScript("OnKeyDown", function(self, key)
    local _, handled = ns.Safe("questchain-key", handleKey, self, key)
    ns.PropagateKeys(self, not handled)
  end)
  ns.On("PLAYER_REGEN_DISABLED", function()
    ns.PropagateKeys(f, true)
  end)
  ns.WindowShell.RegisterEsc(f)
  f:Hide()
  return f
end

function QW.Frame()
  return frame
end

-- The chain model of the open window (see QuestChainLogic.Chain), nil before the first open.
function QW.Chain()
  return frame and frame.chain
end

-- Shows the chain of `quest` (an entry of inst.q, or a merged copy of one) and returns the window.
-- opts.instances: the instances to look prequests up in (default the data).
function QW.Open(inst, quest, opts)
  if not (inst and quest) then
    return nil
  end
  if not frame then
    frame = create()
  end
  local f = frame
  local chain = QC.Chain(inst, quest, opts)
  f.inst, f.quest, f.chain, f.opts = inst, quest, chain, opts
  W.SetText(ns.WindowShell.Of(f).titleText, nil, name(quest) or "?")
  local head, sub = QW.HeadLines(chain)
  f.head:SetText(head)
  f.sub:SetText(sub)
  f.where:SetText(name(inst) or "")
  f.treeSlug = QW.TreeSlug(inst, quest)
  f.tree:SetShown(f.treeSlug ~= nil)
  for i, step in ipairs(chain.steps) do
    local row = f.rows[i]
    if not row then
      row = makeRow(f.scroll.content)
      f.rows[i] = row
    end
    paintRow(row, step, chain, inst)
    row:Show()
  end
  for i = #chain.steps + 1, #f.rows do
    f.rows[i]:Hide()
  end
  local foot = QW.FootLines(chain)
  f.foot:SetText(table.concat(foot, "\n"))
  f.foot:SetShown(#foot > 0)
  f:Show()
  layout(f)
  f.scroll:ScrollTo(0)
  return f
end

function QW.Close()
  if frame then
    ns.SafeHide(frame)
  end
end

-- A client title for a quest arrived: the open window shows it and keeps its scroll position.
ns.On("FG_QUEST_NAMES", function()
  if frame and frame:IsShown() and frame.inst then
    local y = frame.scroll:GetVerticalScroll()
    QW.Open(frame.inst, frame.quest, frame.opts)
    frame.scroll:ScrollTo(y)
  end
end)

-- Re-lays out the open window (after a font or scale change).
function QW.Relayout()
  if frame and frame:IsShown() then
    layout(frame)
  end
end
