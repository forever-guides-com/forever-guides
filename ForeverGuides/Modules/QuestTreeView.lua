-- Quests tab of an instance as a tree: every quest of the instance with the chains around it (Modules/QuestGraph.lua,
-- mode "quests") under one toolbar (title and progress, the switch tree | list, the zoom), the detail of the chosen
-- quest at its left (title, rewards, a zone map, the actions and the panel of Modules/InstanceQuestPanel.lua) and the
-- list of Modules/QuestChainView.lua as the other way to read the same quests. The detail lives in a drawer with a
-- scroll area of its own that only exists while a quest is chosen: left of the tree on a wide page, over the right
-- part of the tree on a narrow one. Nothing here is protected.
local _, ns = ...
local W, L, Theme, K, QC, QV = ns.W, ns.L, ns.Theme, ns.PageKit, ns.QuestChainLogic, ns.QuestGraphView
local V = QV

ns.AddLocale("enUS", {
  ["qtree.hint"] = "Click a quest for details and map. Reachable steps are yellow. Drag to move the chain. Shift+wheel pans sideways.",
  ["qtree.viewTree"] = "Tree",
  ["qtree.viewTreeTip"] = "Shows the quests and chains as a tree.",
  ["qtree.viewList"] = "List",
  ["qtree.viewListTip"] = "Shows the quests as a list.",
  ["qtree.rewards"] = "Rewards",
  ["qtree.close"] = "Close details",
  ["qtree.openWindow"] = "Quest window",
  ["qtree.openWindowTip"] = "Opens the whole chain of this quest in the quest window.",
  ["qtree.empty"] = "Pick a quest in the tree.",
  ["qtree.map.giver"] = "Giver",
  ["qtree.map.finish"] = "Turn-in",
  ["qtree.map.objective"] = "Objective",
  ["qtree.map.none"] = "No place known.",
  ["qtree.map.noArt"] = "Map not available.",
  ["qtree.pin.tip"] = "Click to set a waypoint here.",
})

ns.AddLocale("deDE", {
  ["qtree.hint"] = "Klicke eine Quest für Details und Karte. Erreichbare Schritte sind gelb. Ziehen zum Verschieben der Kette. Umschalt+Mausrad für horizontalen Schwenk.",
  ["qtree.viewTree"] = "Baum",
  ["qtree.viewTreeTip"] = "Zeigt die Quests und Ketten als Baum.",
  ["qtree.viewList"] = "Liste",
  ["qtree.viewListTip"] = "Zeigt die Quests als Liste.",
  ["qtree.rewards"] = "Belohnungen",
  ["qtree.close"] = "Details schließen",
  ["qtree.openWindow"] = "Questfenster",
  ["qtree.openWindowTip"] = "Öffnet die ganze Kette dieser Quest im Questfenster.",
  ["qtree.empty"] = "Wähle eine Quest im Baum.",
  ["qtree.map.giver"] = "Geber",
  ["qtree.map.finish"] = "Abgabe",
  ["qtree.map.objective"] = "Ziel",
  ["qtree.map.none"] = "Kein Ort bekannt.",
  ["qtree.map.noArt"] = "Karte nicht verfügbar.",
  ["qtree.pin.tip"] = "Klick setzt hier einen Wegpunkt.",
})

local QT = {}
ns.QuestTreeView = QT

QT.WIDE_FROM = 760
QT.DETAIL_W = 300
QT.GAP = 12
QT.GUTTER = 12
QT.BAR_H = 28
-- The faction buttons of the page hang a few pixels below their row at a large font: the toolbar stays clear.
QT.BAR_TOP = 8
QT.HINT_H = 18
QT.REWARD_H = 36
QT.ICON = 32
QT.CHECK_H = 22
QT.MAP_MAX_H = 200
QT.NOART_H = 90
QT.PIN = 18
QT.PIN_ICON = { giver = "exclaim", finish = "check", objective = "pin" }
QT.KINDS = { "giver", "finish", "objective" }

local function settings()
  return ns.db and ns.db.settings or {}
end

-- Tree or list (the tree is the default).
function QT.TreeWanted()
  return settings().questsTree ~= false
end

-- Second line of a reward: "Leather - Feet" for armor, the weapon type, the slot, else the kind of item.
function QT.ItemTypeLine(id)
  local api = rawget(_G, "C_Item")
  local fn = type(api) == "table" and api.GetItemInfoInstant or rawget(_G, "GetItemInfoInstant")
  if type(fn) ~= "function" or type(id) ~= "number" then
    return ""
  end
  local ok, _, kind, sub, loc, _, class, subClass = pcall(fn, id)
  if not ok then
    return ""
  end
  local slot = type(loc) == "string" and loc ~= "" and rawget(_G, loc) or nil
  if type(slot) ~= "string" then
    slot = nil
  end
  if
    class == 4
    and slot
    and type(subClass) == "number"
    and subClass >= 1
    and subClass <= 4
    and type(sub) == "string"
  then
    return sub .. " - " .. slot
  elseif class == 2 and type(sub) == "string" then
    return sub
  end
  return slot or (type(kind) == "string" and kind) or ""
end

-- Places of a quest per kind of the map: { giver = { place }, finish = { place }, objective = { place... } }; a
-- place is { map, x, y, label, kind }.
function QT.Places(q)
  local out = { giver = {}, finish = {}, objective = {} }
  if not q then
    return out
  end
  local title = ns.QuestNames and ns.QuestNames.Name(q) or nil
  if QC.HasPlace(q) then
    out.giver[1] = {
      map = q.m,
      x = q.x,
      y = q.y,
      label = type(q.sn) == "string" and q.sn ~= "" and q.sn or title,
      kind = "giver",
    }
  end
  local fin = QC.FinishPlace(q)
  if fin then
    fin.kind, fin.label = "finish", fin.label or title
    out.finish[1] = fin
  end
  for _, o in ipairs(QC.Objectives(q)) do
    out.objective[#out.objective + 1] = {
      map = o.map,
      x = o.x,
      y = o.y,
      label = o.name or L["questpanel.obj." .. o.kind],
      kind = "objective",
    }
  end
  return out
end

-- Kind to show: the wanted one when it has a place, else the first kind that has one, else the wanted one.
function QT.PickKind(places, wanted)
  if places[wanted] and #places[wanted] > 0 then
    return wanted
  end
  for _, kind in ipairs(QT.KINDS) do
    if #places[kind] > 0 then
      return kind
    end
  end
  return wanted
end

-- Map block ---------------------------------------------------------------------------------------------------

local function makePin(map)
  local pin = CreateFrame("Button", nil, map.frame)
  pin:SetSize(QT.PIN, QT.PIN)
  pin.bg = W.Fill(pin, "surface", 0.85)
  pin.border = W.Border(pin, "accent2", 0.9, 1)
  pin.glyph = W.Glyph(pin, "pin", 12, "text")
  pin.glyph:SetPoint("CENTER")
  pin:SetScript("OnEnter", function(self)
    ns.ShowTooltip(self, self.place.label or "?", L["qtree.map." .. self.place.kind] .. "\n" .. L["qtree.pin.tip"])
  end)
  pin:SetScript("OnLeave", ns.HideTooltip)
  pin:SetScript(
    "OnClick",
    ns.Wrap("questtree-pin", function(self)
      K.PlaceMarker(self.place)
    end)
  )
  pin.fgName = function()
    return pin.place and ((pin.place.label or "?") .. ", " .. L["qtree.map." .. pin.place.kind]) or nil
  end
  ns.Focus.register(pin, function(self)
    self:Click()
  end)
  return pin
end

-- The map block: tabs (giver, turn-in, objective), the zone picture and one pin per place of that zone.
local function makeMap(parent, host)
  local map = { host = host, pins = {}, kind = "giver", places = QT.Places(nil) }
  map.root = CreateFrame("Frame", nil, parent)
  map.tabs = W.Tabs(map.root, {
    wrap = true,
    tabs = {
      { id = "giver", key = "qtree.map.giver" },
      { id = "finish", key = "qtree.map.finish" },
      { id = "objective", key = "qtree.map.objective" },
    },
    onSelect = function(id)
      map.kind = id
      map:Paint()
      host.relayout()
    end,
  })
  map.frame = CreateFrame("Frame", nil, map.root)
  map.frame:SetClipsChildren(true)
  W.Fill(map.frame, "surface2", 1)
  W.Border(map.frame, "accentDim", 0.7, 1)
  map.note = W.Text(map.frame, { role = "ui", color = "textMuted", justify = "CENTER", wrap = true })
  map.note:SetPoint("CENTER", map.frame, "CENTER", 0, 0)
  map.zone = W.Text(map.root, { role = "micro", color = "textSecondary" })

  -- Shows the places of a quest; the tab of the kind that has a place is chosen.
  function map:SetQuest(q)
    self.places = QT.Places(q)
    self.kind = QT.PickKind(self.places, self.kind)
    self.tabs:SetSelected(self.kind)
    self:Paint()
  end

  function map:Paint()
    local list = self.places[self.kind]
    local first = list[1]
    local mapId = first and first.map
    local art
    if mapId and ns.DrawingMap then
      art = ns.DrawingMap.Resolve({ kind = "zone", id = mapId, alpha = 100 })
    end
    ns.MapReveal.DrawBase(self.frame, art, { alpha = 1 })
    self.art, self.mapId = art, mapId
    local name = mapId and QV.MapName(mapId) or nil
    self.zone:SetText(name or "")
    self.zone:SetShown(name ~= nil)
    local note = (not first) and L["qtree.map.none"] or (not art and L["qtree.map.noArt"]) or ""
    self.note:SetText(note)
    self.note:SetShown(note ~= "")
    -- Pins: every place of the shown zone, whatever its kind.
    local used = 0
    if mapId then
      for _, kind in ipairs(QT.KINDS) do
        for _, place in ipairs(self.places[kind]) do
          if place.map == mapId then
            used = used + 1
            local pin = self.pins[used]
            if not pin then
              pin = makePin(self)
              self.pins[used] = pin
            end
            pin.place = place
            pin.glyph:SetIcon(QT.PIN_ICON[kind])
            pin:Show()
          end
        end
      end
    end
    for i = used + 1, #self.pins do
      self.pins[i].place = nil
      self.pins[i]:Hide()
    end
    self.pinCount = used
    self:PlacePins()
  end

  -- Pins stand in the coordinate space of the map frame (a fraction of its size) and are clipped by it.
  function map:PlacePins()
    local w, h = self.w or 0, self.h or 0
    for _, pin in ipairs(self.pins) do
      if pin:IsShown() and pin.place then
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", self.frame, "TOPLEFT", pin.place.x * w, -pin.place.y * h)
      end
    end
  end

  -- Places the block for a width and returns its height.
  function map:fgGridLayout(width)
    self.tabs:ClearAllPoints()
    self.tabs:SetPoint("TOPLEFT", self.root, "TOPLEFT", 0, 0)
    self.tabs:SetWidth(width)
    local y = self.tabs:fgGridLayout(width) + 4
    local h = QT.NOART_H
    local layer = self.art and self.art.layer
    if layer then
      h = math.max(QT.NOART_H, math.min(QT.MAP_MAX_H, math.floor(width * layer.layerHeight / layer.layerWidth)))
    end
    self.frame:ClearAllPoints()
    self.frame:SetPoint("TOPLEFT", self.root, "TOPLEFT", 0, -y)
    self.frame:SetSize(width, h)
    self.note:SetWidth(math.max(40, width - 20))
    -- The picture fills the frame: its tiles use the frame size, so draw again at the new size.
    if self.art then
      ns.MapReveal.DrawBase(self.frame, self.art, { alpha = 1 })
    end
    self.w, self.h = width, h
    self:PlacePins()
    y = y + h + 2
    if self.zone:IsShown() then
      self.zone:ClearAllPoints()
      self.zone:SetPoint("TOPLEFT", self.root, "TOPLEFT", 0, -y)
      y = y + 16
    end
    self.root:SetSize(width, y)
    return y
  end

  function map:Release()
    ns.MapReveal.ReleaseTextures(self.frame)
  end
  return map
end

-- Toolbar -------------------------------------------------------------------------------------------------------

-- Small pictograms of the two views, drawn from textures (no file): boxes joined by lines, or bars.
local PICTO = {
  tree = {
    { 0, 5, 6, 4 },
    { 0, 0, 1, 4 },
    { -5, -5, 4, 3 },
    { 5, -5, 4, 3 },
    { 0, -2, 11, 1 },
    { -5, -3, 1, 2 },
    { 5, -3, 1, 2 },
  },
  list = { { -4, 4, 2, 2 }, { 2, 4, 9, 2 }, { -4, 0, 2, 2 }, { 2, 0, 9, 2 }, { -4, -4, 2, 2 }, { 2, -4, 9, 2 } },
}

-- One half of the switch: a boxed button with a pictogram, the selected one is filled and carries the bar mark.
local function makeViewButton(parent, kind, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(QT.BAR_H, QT.BAR_H - 4)
  b.kind = kind
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.border = W.Border(b, "accentDim", 0.7, 1)
  b.mark = W.ActiveMark(b)
  b.bits = {}
  for i, r in ipairs(PICTO[kind]) do
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetSize(r[3], r[4])
    t:SetPoint("CENTER", b, "CENTER", r[1], r[2])
    b.bits[i] = t
  end
  function b:Paint()
    local on = self.selected == true
    self.bg:SetColorTexture(Theme.color(on and "surface3" or "surface", 1))
    for _, t in ipairs(self.bits) do
      t:SetColorTexture(Theme.color(on and "accent2" or "textSecondary"))
    end
    self.mark.show(on)
  end
  ns.Bind(b, function()
    b:Paint()
  end)
  b:SetScript("OnEnter", function(self)
    ns.ShowTooltip(
      self,
      L["qtree.view" .. self.kind:gsub("^%l", string.upper)],
      L["qtree.view" .. self.kind:gsub("^%l", string.upper) .. "Tip"]
    )
  end)
  b:SetScript("OnLeave", ns.HideTooltip)
  b:SetScript("OnClick", ns.Wrap("questtree-view", onClick))
  b.fgName = function()
    return L["qtree.view" .. kind:gsub("^%l", string.upper)]
  end
  ns.Focus.register(b, function(self)
    self:Click()
  end)
  return b
end

-- Reward rows of the detail: icon, name in the quality color and the kind of item below, the item tooltip on hover.
local function makeRewardRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:EnableMouse(true)
  row:SetHeight(QT.REWARD_H)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(QT.ICON, QT.ICON)
  row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
  row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  row.name = W.Text(row, { role = "ui", color = "text" })
  row.name:SetPoint("TOPLEFT", row, "TOPLEFT", QT.ICON + 6, -3)
  row.name:SetWordWrap(false)
  row.kind = W.Text(row, { role = "micro", color = "textSecondary" })
  row.kind:SetPoint("TOPLEFT", row, "TOPLEFT", QT.ICON + 6, -19)
  row.kind:SetWordWrap(false)
  local function show()
    if row.reward then
      W.Tooltip.Show(row, { link = row.reward.id and ("item:" .. row.reward.id) or nil, title = row.itemName })
    end
  end
  row:SetScript("OnEnter", show)
  row:SetScript("OnLeave", ns.HideTooltip)
  row.fgOnFocus, row.fgOnBlur = show, ns.HideTooltip
  row.fgName = function()
    return row.itemName
  end
  ns.Focus.register(row, function()
    ns.ItemActions.Preview(row.reward and row.reward.id)
  end)
  ns.ItemActions.Bind(row, function()
    return row.reward and row.reward.id
  end)
  return row
end

local function paintRewardRow(row, tile, width)
  local IV = ns.InstanceView
  row.reward = tile
  row.itemName = tile.name
  local label = tile.count and (tile.count .. "x " .. tile.name) or tile.name
  row.name:SetText(ns.ItemInfo.ColorName(label, tile.id and IV.ItemQuality(tile.id) or nil))
  row.name:SetWidth(math.max(40, width - QT.ICON - 6))
  row.kind:SetText(QT.ItemTypeLine(tile.id))
  row.kind:SetWidth(math.max(40, width - QT.ICON - 6))
  row.icon:SetTexture(IV.ItemIcon(tile.id))
  row:SetWidth(width)
end

-- The view -----------------------------------------------------------------------------------------------------

-- list = the QuestChainView of the tab (the other way to read the quests). The result takes the place of that list
-- in the page: SetInstance, SelectId, CloseDetail, count, onChange and fgGridLayout(width, room) work like on it.
function QT.Create(parent, list)
  local f = CreateFrame("Frame", nil, parent)
  f.list = list
  list:SetParent(f)
  f.count = 0
  f.rewardCount = 0
  local function relayout()
    if f.onChange then
      f.onChange()
    end
  end
  list.onChange = relayout

  -- Toolbar: title and progress at the left, the switch and the zoom at the right.
  f.title = W.Text(f, { key = "qgraph.quests.title", role = "h3", family = "heading", color = "text" })
  f.progress = W.Text(f, { role = "ui", color = "textSecondary" })
  f.switch = CreateFrame("Frame", nil, f)
  f.treeBtn = makeViewButton(f.switch, "tree", function()
    settings().questsTree = true
    f:Sync()
    relayout()
  end)
  f.listBtn = makeViewButton(f.switch, "list", function()
    settings().questsTree = false
    f:Sync()
    relayout()
  end)
  f.zoomText = W.Text(f, { role = "ui", color = "textSecondary", justify = "RIGHT" })
  f.zoom = W.CompactSlider(f, {
    min = V.QUEST_ZOOM_MIN,
    max = V.QUEST_ZOOM_MAX,
    step = 10,
    width = 110,
    tooltip = "qgraph.zoomName",
    tooltipText = "qgraph.zoomTip",
    set = function(v)
      V.SetZoom(v, "quests")
      f:SyncZoom()
      f.graph:Refresh()
    end,
  })
  f.hint = W.Text(f, { key = "qtree.hint", role = "micro", color = "textMuted" })

  f.graph = V.Create(f, {
    mode = "quests",
    onSelect = function()
      f:PaintDetail()
      relayout()
    end,
  })
  f.graph.onZoom = function()
    f:SyncZoom()
  end
  f.graph.onChange = function()
    f:PaintDetail()
    relayout()
  end

  -- Drawer: the detail column in a scroll area, so nothing of it reaches outside.
  f.drawer = CreateFrame("Frame", nil, f)
  f.drawer:EnableMouse(true)
  f.drawer:Hide()
  W.Fill(f.drawer, "surface", 1)
  W.Border(f.drawer, "accentDim", 0.8, 1)
  f.colScroll = W.ScrollArea(f.drawer, { gutter = QT.GUTTER })
  f.column = f.colScroll.content
  f.close = W.CloseButton(f.drawer, {
    onClick = function()
      f:CloseDrawer()
    end,
  })
  f.heading = W.Text(f.column, { role = "h3", family = "heading", color = "accent2", wrap = true })
  f.meta = W.Text(f.column, { role = "micro", color = "textSecondary", wrap = true })
  f.rewardLabel = W.Text(f.column, { key = "qtree.rewards", role = "micro", color = "textSecondary" })
  f.rewardRows = {}
  f.pay = W.Text(f.column, { role = "micro", color = "textSecondary", wrap = true })
  f.map = makeMap(f.column, { relayout = relayout })
  f.actions = ns.FlowLayout.ButtonRow(f.column, {
    {
      id = "waypoint",
      key = "qgraph.menu.waypoint",
      tooltip = "qgraph.waypoint",
      tooltipText = "qgraph.waypointTip",
      shown = function()
        return f.info ~= nil and f.info.place ~= nil
      end,
      onClick = function()
        if f.info and f.info.place then
          K.PlaceMarker(f.info.place)
        end
      end,
    },
    {
      id = "window",
      key = "qtree.openWindow",
      tooltip = "qtree.openWindow",
      tooltipText = "qtree.openWindowTip",
      opens = true,
      shown = function()
        return f.info ~= nil and f.info.quest ~= nil
      end,
      onClick = function()
        if f.info and f.info.quest then
          ns.QuestChainWindow.Open(f.info.inst or f.inst, f.info.quest, { byId = f.graph.ctx and f.graph.ctx.byId })
        end
      end,
    },
  })
  f.skip = W.Checkbox(f.column, {
    key = "qgraph.skip",
    tooltip = "qgraph.skip",
    tooltipText = "qgraph.skipTip",
    get = function()
      return f.info ~= nil and f.info.state == "ignored"
    end,
    set = function(on)
      if f.info then
        ns.QuestGraph.SetIgnored(f.graph.slug, f.info.id, on)
      end
    end,
  })
  -- The panel anchors itself to the top left of its parent, so it gets a holder of its own in the stack.
  f.panelHost = CreateFrame("Frame", nil, f.column)
  f.panel = ns.InstanceQuestPanel.Create(f.panelHost)
  f.panel.compact = true
  f.panel.onChange = relayout

  -- True while the tree (not the list) is on screen.
  function f:TreeOn()
    return QT.TreeWanted() and self.graph.has == true
  end

  function f:SyncZoom()
    local z = V.Zoom("quests")
    self.zoom:Sync(z)
    self.zoomText:SetText(z .. "%")
  end

  function f:Sync()
    local tree = self:TreeOn()
    self.graph:SetShown(tree)
    self.list:SetShown(not tree)
    local has = self.graph.has == true
    for _, w in ipairs({ self.title, self.progress, self.switch }) do
      w:SetShown(has)
    end
    self.zoom:SetShown(tree)
    self.zoomText:SetShown(tree)
    self.hint:SetShown(tree)
    self.treeBtn.selected, self.listBtn.selected = tree, not tree
    self.treeBtn:Paint()
    self.listBtn:Paint()
    if has then
      local p = self.graph.model.progress
      self.progress:SetText(string.format(L["qgraph.quests.progress"], p.done, p.total))
      self:SyncZoom()
    end
    if tree then
      self.graph:Refresh(true)
      self:PaintDetail()
    else
      self.drawer:Hide()
    end
  end

  -- True while a quest is chosen: the drawer shows it.
  function f:IsOpen()
    return self:TreeOn() and self.info ~= nil
  end

  local function paintRewards(q)
    local model = ns.QuestListLogic.Rewards(q, function(id, stored)
      return ns.InstanceView.ItemName({ id = id, name = stored })
    end)
    local tiles = {}
    for _, group in ipairs({ model.choice, model.fixed }) do
      for _, tile in ipairs(group) do
        tiles[#tiles + 1] = tile
      end
    end
    for i, tile in ipairs(tiles) do
      local row = f.rewardRows[i]
      if not row then
        row = makeRewardRow(f.column)
        f.rewardRows[i] = row
      end
      row.tile = tile
      row:Show()
    end
    for i = #tiles + 1, #f.rewardRows do
      f.rewardRows[i].reward, f.rewardRows[i].tile = nil, nil
      f.rewardRows[i]:Hide()
    end
    f.rewardCount = #tiles
  end

  -- Paints the detail of the chosen node; without a choice the drawer is closed.
  function f:PaintDetail()
    local graph = self.graph
    local id = graph.highlight
    if not (graph.has and graph.ctx and type(id) == "string" and graph.model.graph.byId[id]) then
      self.info = nil
      return
    end
    local info = QV.Describe(graph.ctx, id)
    self.info = info
    local q = info.quest
    self.heading:SetText(info.title)
    local entry = q and QC.Entries(self.inst, { q })[1]
    local level = entry and entry.level and string.format(L["questchain.level"], entry.level) or nil
    self.meta:SetText(level and (level .. " · " .. info.stateText) or info.stateText)
    self.map.root:SetShown(q ~= nil)
    self.panel:SetShown(q ~= nil)
    self.actions:Refresh()
    self.skip:SetShown(info.state ~= "done")
    self.skip.Refresh()
    local inst = self.inst
    local byId = graph.ctx.byId
    if not q then
      self.panel:SetQuest(nil, { inst = inst })
      self.map:SetQuest(nil)
      paintRewards({})
      self.pay:SetText("")
      return
    end
    self.map:SetQuest(q)
    self.panel:SetQuest(entry, {
      inst = inst,
      chain = QC.Chain(inst, q, { byId = byId }),
      resolve = function(refId)
        local ref = QC.Reference(inst, byId, refId)
        if ref and graph.model.graph.byId["q" .. refId] then
          ref.kind = "select"
        end
        return ref
      end,
      go = function(ref)
        if ref.kind == "select" and graph.model.graph.byId["q" .. ref.id] then
          graph:Select("q" .. ref.id, true)
        else
          ns.QuestChainWindow.Open(ref.inst, ref.quest, { byId = byId })
        end
      end,
      openChain = function()
        ns.QuestChainWindow.Open(inst, q, { byId = byId })
      end,
      also = ns.QuestListLogic.OtherInstances(inst, q.id, ns.Data and ns.Data.Instances),
    })
    paintRewards(q)
    self.pay:SetText(self.panel.payText:GetText() or "")
  end

  function f:SetInstance(inst, faction)
    if self.inst ~= inst then
      self.graph.highlight = nil
    end
    self.inst = inst
    self.list:SetInstance(inst, faction)
    self.graph:SetInstance(inst, nil, faction)
    self.count = self.list.count
    self:Sync()
  end

  -- Chooses a quest by its id (a page link); false when the instance has no such quest.
  function f:SelectId(id)
    if self:TreeOn() then
      if self.graph.model and self.graph.model.graph.byId["q" .. tostring(id)] then
        self.graph:Select("q" .. id, true)
        return true
      end
      return false
    end
    return self.list:SelectId(id)
  end

  -- Closes the detail: the choice is cleared, the tree takes the whole width again.
  function f:CloseDrawer()
    self.graph.highlight = nil
    self.graph:Refresh(true)
    self.info = nil
    relayout()
  end

  -- Escape: true when it closed something.
  function f:CloseDetail()
    if self:TreeOn() then
      if self:IsOpen() then
        self:CloseDrawer()
        return true
      end
      return false
    end
    return self.list:CloseDetail()
  end

  -- Places the toolbar; returns its height.
  local function layoutBar(self, width, tree)
    local has = self.graph.has == true
    local top = QT.BAR_TOP
    local h = QT.BAR_H
    if not has then
      return 0
    end
    self.title:ClearAllPoints()
    self.title:SetPoint("LEFT", self, "TOPLEFT", 0, -(top + h / 2))
    self.progress:ClearAllPoints()
    self.progress:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    self.switch:ClearAllPoints()
    self.switch:SetSize(QT.BAR_H * 2, QT.BAR_H - 4)
    self.switch:SetPoint("RIGHT", self, "TOPRIGHT", 0, -(top + h / 2))
    self.treeBtn:ClearAllPoints()
    self.treeBtn:SetPoint("LEFT", self.switch, "LEFT", 0, 0)
    self.listBtn:ClearAllPoints()
    self.listBtn:SetPoint("LEFT", self.treeBtn, "RIGHT", 0, 0)
    if tree then
      self.zoomText:ClearAllPoints()
      self.zoomText:SetWidth(40)
      self.zoomText:SetPoint("RIGHT", self.switch, "LEFT", -14, -1)
      self.zoom:ClearAllPoints()
      self.zoom:SetPoint("RIGHT", self.zoomText, "LEFT", -8, 1)
      self.hint:ClearAllPoints()
      self.hint:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(top + h + 2))
      self.hint:SetWidth(width)
      h = h + QT.HINT_H + 4
    else
      h = h + 6
    end
    return top + h
  end

  -- room: what the page tells; the list fills the height, the tree flows at its natural height.
  function f:fgGridLayout(width, room)
    local tree = self:TreeOn()
    local y = layoutBar(self, width, tree)
    if not tree then
      self.list:ClearAllPoints()
      self.list:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
      self.list:SetWidth(width)
      local below = room
      if room and room.fill then
        below = {
          top = room.top + y,
          viewHeight = room.viewHeight,
          pad = room.pad,
          gap = room.gap,
          fill = { height = math.max(1, room.fill.height - y), mode = room.fill.mode, listW = room.fill.listW },
        }
      end
      local h = y + self.list:fgGridLayout(width, below)
      self:SetHeight(math.max(1, h))
      self.drawer:Hide()
      return h
    end
    local open = self:IsOpen()
    local wide = width >= QT.WIDE_FROM
    local drawerW = wide and QT.DETAIL_W or math.min(QT.DETAIL_W, math.max(220, width - 60))
    self.isDrawer = open and not wide
    -- The graph (canvas) gets what the page has left; it scrolls inside.
    local avail = room and room.viewHeight and (room.viewHeight - room.top - room.pad) or 0
    self.graph.fillHeight = avail - y
    self.graph:ClearAllPoints()
    self.graph:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
    self.graph:SetWidth(width)
    self.graph.inset = (open and wide) and (drawerW + QT.GAP) or 0
    local gh = self.graph:fgGridLayout(width)
    self.drawer:SetShown(open)
    if open then
      self.drawer:ClearAllPoints()
      local side = wide and "TOPLEFT" or "TOPRIGHT"
      self.drawer:SetPoint(side, self, side, 0, -y)
      self.drawer:SetSize(drawerW, self.graph.viewH or gh)
      self.drawer:SetFrameLevel(self.graph:GetFrameLevel() + 40)
      self.colScroll:ClearAllPoints()
      self.colScroll:SetPoint("TOPLEFT", self.drawer, "TOPLEFT", 6, -6)
      self.colScroll:SetPoint("BOTTOMRIGHT", self.drawer, "BOTTOMRIGHT", -4, 4)
      local inner = drawerW - 10 - QT.GUTTER
      local cy = self:LayoutColumn(inner)
      self.column:SetSize(inner, math.max(1, cy))
      self.colScroll:SetContentHeight(cy)
    end
    y = y + gh
    self:SetHeight(math.max(1, y))
    return y
  end

  -- The column of the drawer as a strict stack; every block sits under the measured end of the one before.
  function f:LayoutColumn(inner)
    local function put(frame, y)
      frame:ClearAllPoints()
      frame:SetPoint("TOPLEFT", self.column, "TOPLEFT", 0, -y)
    end
    -- the close button sits at the top right of the drawer
    local top = inner - 28
    put(self.heading, 0)
    local y = W.FitLabel(self.heading, top) + 2
    put(self.meta, y)
    y = y + W.FitLabel(self.meta, top) + 8
    if self.rewardCount > 0 then
      put(self.rewardLabel, y)
      y = y + 16
      for i = 1, self.rewardCount do
        local row = self.rewardRows[i]
        paintRewardRow(row, row.tile, inner)
        put(row, y)
        y = y + QT.REWARD_H
      end
      self.rewardLabel:Show()
      y = y + 2
    else
      self.rewardLabel:Hide()
    end
    local pay = self.pay:GetText() or ""
    self.pay:SetShown(pay ~= "")
    if pay ~= "" then
      put(self.pay, y)
      y = y + W.FitLabel(self.pay, inner) + 6
    end
    y = y + 4
    if self.map.root:IsShown() then
      put(self.map.root, y)
      y = y + self.map:fgGridLayout(inner) + 8
    end
    put(self.actions, y)
    self.actions:SetWidth(inner)
    y = y + self.actions:fgGridLayout(inner) + 6
    if self.skip:IsShown() then
      put(self.skip, y)
      self.skip:SetWidth(inner)
      y = y + QT.CHECK_H + 6
    end
    put(self.panelHost, y)
    local ph = self.panel:fgGridLayout(inner)
    self.panelHost:SetSize(inner, math.max(1, ph))
    return y + ph
  end

  f:SetScript("OnHide", function()
    f.map:Release()
  end)
  K.Anchor("FG.Instances.QuestTree", f)
  return f
end
