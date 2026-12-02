-- The parts of the catch journal that draw figures: a grid of tiles, a bar for a share, tables of fish or places
-- (icon, name, count, share with bar, best session, last catch) and of recipes, the one action button, and the item
-- tooltip and chat link of a fish. The panel draws blocks that TabJournal hands over and knows no ledger; the same
-- helpers serve other tabs.
--
-- Blocks: { kind = "title", name, id, quality }, { kind = "tiles", tiles = { { label, value, long, tip, share,
-- span } } } (D.Tile builds one, D.ValueTile the worth of an item), { kind = "heading", text }, { kind = "rows",
-- head = "fish" | "place", rows = { { id | key, name, quality, n, pct, share, best, last, line } } },
-- { kind = "uses", rows = { { text, name, profession, skill, qty, result } } }, { kind = "text", text },
-- { kind = "link", key, onClick }.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local W, L, Theme = FG.W, FG.L, FG.Theme
local Logic, Game = fish.JournalLogic, fish.Game

local D = {}
fish.JournalDetail = D

FG.AddLocale("enUS", {
  ["fishj.tip.fish"] = "Click: show this fish. Shift+click: link in chat.",
  ["fishj.tip.place"] = "Click: show this place.",
  ["fishj.tip.link"] = "Shift+click: link in chat.",
  ["fishj.t.value"] = "Value",
  ["fishj.t.valueLong"] = "Value per piece",
  ["fishj.t.valueText"] = "Vendor %s, auction %s",
  ["fishj.t.noAh"] = "No auction price known. Visit the auction house or scan.",
  ["fishj.t.noVendor"] = "No vendor price known yet.",
  ["fishj.col.place"] = "Place",
  ["fishj.col.fish"] = "Fish",
  ["fishj.col.count"] = "Caught",
  ["fishj.col.share"] = "Share",
  ["fishj.col.best"] = "Best session",
  ["fishj.col.last"] = "Last",
  ["fishj.col.recipe"] = "Recipe",
  ["fishj.col.prof"] = "Profession",
  ["fishj.col.skill"] = "Skill",
  ["fishj.col.qty"] = "Needed",
})

FG.AddLocale("deDE", {
  ["fishj.tip.fish"] = "Klick: diesen Fisch zeigen. Umschalt-Klick: Link in den Chat.",
  ["fishj.tip.place"] = "Klick: diesen Fundort zeigen.",
  ["fishj.tip.link"] = "Umschalt-Klick: Link in den Chat.",
  ["fishj.t.value"] = "Wert",
  ["fishj.t.valueLong"] = "Wert pro Stück",
  ["fishj.t.valueText"] = "Händler %s, AH %s",
  ["fishj.t.noAh"] = "Kein Auktionspreis bekannt. Besuche das Auktionshaus oder scanne.",
  ["fishj.t.noVendor"] = "Noch kein Händlerpreis bekannt.",
  ["fishj.col.place"] = "Fundort",
  ["fishj.col.fish"] = "Fisch",
  ["fishj.col.count"] = "Gefangen",
  ["fishj.col.share"] = "Anteil",
  ["fishj.col.best"] = "Beste Sitzung",
  ["fishj.col.last"] = "Zuletzt",
  ["fishj.col.recipe"] = "Rezept",
  ["fishj.col.prof"] = "Beruf",
  ["fishj.col.skill"] = "Skill",
  ["fishj.col.qty"] = "Menge",
})

-- The sign for a figure that is not known; an en dash, never an em dash.
D.UNKNOWN = "\226\128\147"

local TILE_H, TILE_GAP, TILE_PAD, TILE_BAR, TILE_MIN = 44, 6, 6, 4, 100
local ROW_H, HEAD_H, ICON, TITLE_H = 26, 22, 18, 40
local BAR_W, CELL_GAP, NAME_MIN = 48, 12, 110

-- Item helpers ------------------------------------------------------------------------------------------------------

-- The colour code of a quality around a name; the name itself stays the text for the quality (no colour alone).
function D.ColorName(name, quality)
  local info = FG.ItemInfo
  if info and info.ColorName and type(quality) == "number" then
    local ok, text = pcall(info.ColorName, name, quality)
    if ok and type(text) == "string" then
      return text
    end
  end
  return name
end

-- The item tooltip of the game for an item, with extra lines under it. Without an item link the name is the
-- title. The first ask for an uncached item makes the client load it (Game.ItemLink).
function D.ShowItem(owner, id, name, lines, hint)
  local title = name or L["fishing.fish.unknown"]
  local link = type(id) == "number" and Game.ItemLink(id) or nil
  FG.ShowTooltip(owner, title, nil, { link = link, lines = lines, hint = hint })
end

-- Shift+click on an item: its link goes into the chat edit box when one is open. Returns true when it did.
function D.LinkItem(id, name)
  if type(id) ~= "number" then
    return false
  end
  local link = Game.ChatLink(id, name)
  return link ~= nil and Game.InsertLink(link) == true
end

-- A click on something that stands for an item: with Shift the link, else the given action.
function D.Click(id, name, action)
  if Game.ShiftDown() then
    return D.LinkItem(id, name)
  end
  if action then
    action()
  end
  return false
end

-- Figure tiles -----------------------------------------------------------------------------------------------------

-- A figure tile. label is the short name, extra.long the full name of the figure (tooltip and plain text), extra.tip a
-- sentence for the tooltip, extra.share draws a bar, extra.span = 2 takes a whole row.
function D.Tile(label, value, extra)
  extra = extra or {}
  return {
    label = label,
    long = extra.long,
    tip = extra.tip,
    value = value,
    share = extra.share,
    span = extra.span,
    plain = (extra.long or label) .. ": " .. value,
  }
end

-- What one piece of an item is worth: vendor and auction price, a dash where one is unknown (the tooltip says what to
-- do about the auction price). A whole row wide.
function D.ValueTile(id)
  local price = fish.Price and fish.Price.Unit(id) or {}
  local function money(copper)
    return copper and FG.CostLogic.Format(copper) or D.UNKNOWN
  end
  local tip
  if not price.ah then
    tip = L["fishj.t.noAh"]
  elseif not price.vendor then
    tip = L["fishj.t.noVendor"]
  end
  return D.Tile(
    L["fishj.t.value"],
    string.format(L["fishj.t.valueText"], money(price.vendor), money(price.ah)),
    { long = L["fishj.t.valueLong"], tip = tip, span = 2 }
  )
end

-- Bars --------------------------------------------------------------------------------------------------------------

-- A bar for a share in percent: a track and a fill whose width follows the width of the bar. The share is also
-- written next to it by the caller, `alt` is the sentence for it (tooltip of the row, plain detail text).
-- The bar sits above everything its parent draws itself (selection, mark, outline) and takes no mouse, so the
-- tooltip of the parent stays in charge. The track is always drawn, a share of 0 or nil leaves it empty.
function D.NewBar(parent, height)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(height or 6)
  bar:SetFrameLevel(parent:GetFrameLevel() + 2)
  bar.track = bar:CreateTexture(nil, "BACKGROUND")
  bar.track:SetAllPoints()
  bar.fill = bar:CreateTexture(nil, "ARTWORK")
  bar.fill:SetPoint("TOPLEFT")
  bar.fill:SetPoint("BOTTOMLEFT")
  FG.Bind(bar, function(self)
    self.track:SetColorTexture(Theme.color("surface3", 1))
    self.fill:SetColorTexture(Theme.color("accent", 1))
  end)
  -- The client resolves the width of an anchored frame late: right after a re-anchor it can read 0 and fires no size
  -- event when the width ends up unchanged. The last known width carries the fill over that gap, and a frame that
  -- still reads 0 asks again on the next frame until the width is there.
  function bar:Apply()
    local full = self:GetWidth() or 0
    if full > 0 then
      self.fullWidth = full
      if self:GetScript("OnUpdate") then
        self:SetScript("OnUpdate", nil)
      end
    else
      full = self.fullWidth or 0
      if not self:GetScript("OnUpdate") then
        self:SetScript("OnUpdate", function(frame)
          frame:Apply()
        end)
      end
    end
    local width = Logic.BarWidth(self.share, full)
    if width > 0 then
      self.fill:SetWidth(width)
      self.fill:Show()
    else
      self.fill:Hide()
    end
  end
  function bar:SetShare(share, alt)
    self.share, self.alt = share, alt
    self:Apply()
  end
  bar:SetScript("OnSizeChanged", function(self)
    self:Apply()
  end)
  bar:SetScript("OnShow", function(self)
    self:Apply()
  end)
  return bar
end

-- Pieces -------------------------------------------------------------------------------------------------------------

local function scaled(px)
  local K = FG.PageKit
  return K and K.scaledHeight and K.scaledHeight(px) or px
end

local function textHeight(fs)
  return math.ceil(fs:GetStringHeight() or 0)
end

-- The natural width of a single line of text, whatever width the string had before.
local function textWidth(fs)
  if not fs or not fs:IsShown() then
    return 0
  end
  fs:SetWidth(0)
  return math.ceil(fs:GetStringWidth() or 0)
end

local function newTile(parent)
  local tile = CreateFrame("Frame", nil, parent)
  tile:SetHeight(TILE_H)
  tile:EnableMouse(true)
  tile.bg = tile:CreateTexture(nil, "BACKGROUND")
  tile.bg:SetAllPoints()
  FG.Bind(tile, function(self)
    self.bg:SetColorTexture(Theme.color("surface2", 1))
  end)
  tile.label = W.Text(tile, { role = "small", color = "textSecondary" })
  tile.label:SetPoint("TOPLEFT", TILE_PAD, -TILE_PAD)
  tile.label:SetPoint("TOPRIGHT", -TILE_PAD, -TILE_PAD)
  tile.label:SetWordWrap(false)
  tile.value = W.Text(tile, { role = "ui", color = "text" })
  tile.value:SetPoint("TOPLEFT", tile.label, "BOTTOMLEFT", 0, -2)
  tile.value:SetPoint("RIGHT", tile, "RIGHT", -TILE_PAD, 0)
  tile.value:SetWordWrap(false)
  tile.bar = D.NewBar(tile, TILE_BAR)
  tile.bar:SetPoint("BOTTOMLEFT", TILE_PAD, TILE_PAD)
  tile.bar:SetPoint("BOTTOMRIGHT", -TILE_PAD, TILE_PAD)
  tile:SetScript("OnEnter", function(self)
    local data = self.data
    if data then
      FG.ShowTooltip(self, data.long or data.label, data.tip, { lines = { data.value } })
    end
  end)
  tile:SetScript("OnLeave", FG.HideTooltip)
  return tile
end

local function newHeading(parent)
  return W.Text(parent, { role = "ui", color = "accent2" })
end

local function newNote(parent)
  return W.Text(parent, { role = "ui", color = "textMuted", wrap = true })
end

local function newTitle(parent)
  local title = CreateFrame("Button", nil, parent)
  title:SetHeight(TITLE_H)
  title.icon = title:CreateTexture(nil, "ARTWORK")
  title.icon:SetSize(34, 34)
  title.icon:SetPoint("TOPLEFT", 0, -3)
  title.name = W.Text(title, { role = "h3", color = "text", wrap = true })
  title.name:SetPoint("TOPLEFT", title.icon, "TOPRIGHT", 6, -2)
  title.name:SetPoint("RIGHT", title, "RIGHT", -2, 0)
  if title.name.SetMaxLines then
    title.name:SetMaxLines(2)
  end
  title:SetScript("OnEnter", function(self)
    local data = self.data
    if not data then
      return
    end
    if data.id then
      D.ShowItem(self, data.id, data.name, nil, L["fishj.tip.link"])
    else
      FG.ShowTooltip(self, data.name)
    end
  end)
  title:SetScript("OnLeave", FG.HideTooltip)
  title:SetScript(
    "OnClick",
    FG.Wrap("fishj-title", function(self)
      if self.data and self.data.id then
        D.Click(self.data.id, self.data.name)
      end
    end)
  )
  return title
end

-- Tables -------------------------------------------------------------------------------------------------------------

-- Columns of the detail tables. Every column is as wide as its widest text, `grow` takes the rest, `lead` is room
-- before the text (the bar of the share), `drop` columns leave, lowest first, while the grow column is too narrow.
local ROW_COLS = {
  { id = "name", grow = true },
  { id = "count", key = "fishj.col.count", right = true },
  { id = "share", key = "fishj.col.share", right = true, lead = BAR_W },
  { id = "best", key = "fishj.col.best", right = true, drop = 1 },
  { id = "last", key = "fishj.col.last", right = true, drop = 2 },
}
local USE_COLS = {
  { id = "name", key = "fishj.col.recipe", grow = true },
  { id = "prof", key = "fishj.col.prof", drop = 2 },
  { id = "skill", key = "fishj.col.skill", right = true, drop = 1 },
  { id = "qty", key = "fishj.col.qty", right = true },
}

-- The x and width of every shown column for a table `width` wide. head and rows have cells = { [id] = text }.
local function columnLayout(cols, head, rows, width)
  local natural, shown = {}, {}
  for _, col in ipairs(cols) do
    shown[col.id] = true
    if not col.grow then
      local w = textWidth(head.cells[col.id])
      for _, row in ipairs(rows) do
        local lead = col.lead and col.lead + CELL_GAP / 2 or 0
        w = math.max(w, textWidth(row.cells[col.id]) + lead)
      end
      natural[col.id] = w
    end
  end
  local function rest()
    local used, n = 0, 0
    for _, col in ipairs(cols) do
      if shown[col.id] then
        n = n + 1
        used = used + (natural[col.id] or 0)
      end
    end
    return width - used - CELL_GAP * (n - 1)
  end
  local droppable = {}
  for _, col in ipairs(cols) do
    if col.drop then
      droppable[#droppable + 1] = col
    end
  end
  table.sort(droppable, function(a, b)
    return a.drop < b.drop
  end)
  for _, col in ipairs(droppable) do
    if rest() >= scaled(NAME_MIN) then
      break
    end
    shown[col.id] = false
  end
  local lay, x = {}, 0
  for _, col in ipairs(cols) do
    if shown[col.id] then
      local w = col.grow and math.max(40, rest()) or natural[col.id]
      lay[col.id] = { x = x, w = w }
      x = x + w + CELL_GAP
    end
  end
  return lay
end

-- Puts every cell of a row (or the header) into its column; hidden columns hide their cell. `leads` gives the room
-- a cell keeps free on its left (an icon).
local function placeCells(frame, cols, lay, leads)
  for _, col in ipairs(cols) do
    local fs, slot = frame.cells[col.id], lay[col.id]
    if fs then
      fs:SetShown(slot ~= nil)
      if slot then
        local lead = (leads and leads[col.id]) or 0
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", frame, "LEFT", slot.x + lead, 0)
        fs:SetWidth(math.max(1, slot.w - lead))
      end
    end
  end
end

-- The header of a table: one caption per column and a rule under it.
local function newHead(parent)
  local head = CreateFrame("Frame", nil, parent)
  head.cells = {}
  head.rule = head:CreateTexture(nil, "ARTWORK")
  head.rule:SetHeight(1)
  head.rule:SetPoint("BOTTOMLEFT")
  head.rule:SetPoint("BOTTOMRIGHT")
  FG.Bind(head, function(self)
    self.rule:SetColorTexture(Theme.fillColor("line"))
  end)
  -- Captions are made on first use, the two tables share the pool.
  function head:Set(cols, keys)
    for _, fs in pairs(self.cells) do
      fs:Hide()
    end
    for _, col in ipairs(cols) do
      local fs = self.cells[col.id]
      if not fs then
        fs = W.Meta(self, {})
        fs:SetWordWrap(false)
        self.cells[col.id] = fs
      end
      fs:SetJustifyH(col.right and "RIGHT" or "LEFT")
      fs:SetText(L[keys[col.id] or col.key])
      fs:Show()
    end
  end
  return head
end

-- A line of a detail table: icon (fish only) and name, count, the share as bar and number, best session, last catch.
local function newRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:SetHeight(ROW_H)
  row.hover = row:CreateTexture(nil, "BACKGROUND")
  row.hover:SetAllPoints()
  row.hover:Hide()
  FG.Bind(row, function(self)
    self.hover:SetColorTexture(Theme.fillColor("hover"))
  end)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(ICON, ICON)
  row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  row.name = W.Text(row, { role = "ui", color = "text" })
  row.count = W.Text(row, { role = "ui", color = "text", justify = "RIGHT" })
  row.pct = W.Text(row, { role = "ui", color = "textSecondary", justify = "RIGHT" })
  row.best = W.Text(row, { role = "ui", color = "textSecondary", justify = "RIGHT" })
  row.last = W.Text(row, { role = "ui", color = "textSecondary", justify = "RIGHT" })
  for _, fs in ipairs({ row.name, row.count, row.pct, row.best, row.last }) do
    fs:SetWordWrap(false)
  end
  row.cells = { name = row.name, count = row.count, share = row.pct, best = row.best, last = row.last }
  row.bar = D.NewBar(row, 6)
  row:SetScript("OnEnter", function(self)
    self.hover:Show()
    local data = self.data
    if not data then
      return
    end
    local lines = { data.line }
    if data.id then
      D.ShowItem(self, data.id, data.name, lines, L["fishj.tip.fish"])
    else
      FG.ShowTooltip(self, data.name, nil, { lines = lines, hint = L["fishj.tip.place"] })
    end
  end)
  row:SetScript("OnLeave", function(self)
    self.hover:Hide()
    FG.HideTooltip()
  end)
  row:SetScript(
    "OnClick",
    FG.Wrap("fishj-detail-row", function(self)
      local data, panel = self.data, self.panel
      if not (data and panel) then
        return
      end
      if data.id then
        D.Click(data.id, data.name, function()
          panel.hooks.onFish(data.id)
        end)
      elseif data.key ~= nil then
        panel.hooks.onPlace(data.key)
      end
    end)
  )
  return row
end

-- A recipe line: the result icon and the recipe name, profession, the skill it needs and how many fish.
local function newUse(parent)
  local use = CreateFrame("Button", nil, parent)
  use:SetHeight(ROW_H)
  use.hover = use:CreateTexture(nil, "BACKGROUND")
  use.hover:SetAllPoints()
  use.hover:Hide()
  FG.Bind(use, function(self)
    self.hover:SetColorTexture(Theme.fillColor("hover"))
  end)
  use.icon = use:CreateTexture(nil, "ARTWORK")
  use.icon:SetSize(ICON, ICON)
  use.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  use.text = W.Text(use, { role = "ui", color = "text" })
  use.prof = W.Text(use, { role = "ui", color = "textSecondary" })
  use.skill = W.Text(use, { role = "ui", color = "textSecondary", justify = "RIGHT" })
  use.qty = W.Text(use, { role = "ui", color = "text", justify = "RIGHT" })
  for _, fs in ipairs({ use.text, use.prof, use.skill, use.qty }) do
    fs:SetWordWrap(false)
  end
  use.cells = { name = use.text, prof = use.prof, skill = use.skill, qty = use.qty }
  use:SetScript("OnEnter", function(self)
    self.hover:Show()
    local data = self.data
    if not data then
      return
    end
    if data.result then
      D.ShowItem(self, data.result, data.resultName, { data.text }, L["fishj.tip.link"])
    else
      FG.ShowTooltip(self, data.text)
    end
  end)
  use:SetScript("OnLeave", function(self)
    self.hover:Hide()
    FG.HideTooltip()
  end)
  use:SetScript(
    "OnClick",
    FG.Wrap("fishj-use", function(self)
      if self.data and self.data.result then
        D.Click(self.data.result, self.data.resultName)
      end
    end)
  )
  return use
end

-- The panel -----------------------------------------------------------------------------------------------------------

-- hooks: onFish(id) and onPlace(key) for a click on a line. opts.content: draw into this frame (the content of a
-- scroll area of the caller, whose width the caller sets) instead of a scroll area of the panel; Render then answers the
-- height and wants the width.
function D.Create(parent, hooks, opts)
  local panel = { hooks = hooks, pools = {} }
  local area
  local content = opts and opts.content
  if not content then
    area = W.ScrollArea(parent)
    content = area.content
    panel.area = area
  end

  local function take(kind, make)
    local pool = panel.pools[kind]
    if not pool then
      pool = { n = 0 }
      panel.pools[kind] = pool
    end
    pool.n = pool.n + 1
    local item = pool[pool.n]
    if not item then
      item = make(content)
      item.panel = panel
      pool[pool.n] = item
    end
    item:Show()
    return item
  end

  local function place(item, y, height)
    item:ClearAllPoints()
    item:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    item:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -y)
    if height then
      item:SetHeight(height)
    end
  end

  local function width()
    return math.max(1, math.floor(panel.width or content:GetWidth() or 1))
  end

  -- A table under y: the header with `keys` captions, then the lines; answers the height.
  local function drawTable(cols, keys, lines, y, leads)
    local head = take("head", newHead)
    head:Set(cols, keys)
    local lay = columnLayout(cols, head, lines, width())
    local headH = scaled(HEAD_H)
    for _, col in ipairs(cols) do
      headH = math.max(headH, textHeight(head.cells[col.id]) + 6)
    end
    place(head, y, headH)
    placeCells(head, cols, lay)
    local top = y + headH + 2
    for _, line in ipairs(lines) do
      local rowH = math.max(scaled(ROW_H), textHeight(line.cells.name) + 8)
      place(line, top, rowH)
      placeCells(line, cols, lay, leads(line))
      if line.icon then
        line.icon:ClearAllPoints()
        line.icon:SetPoint("LEFT", line, "LEFT", 0, 0)
      end
      if line.bar then
        local slot = lay.share
        line.bar:SetShown(slot ~= nil)
        if slot then
          line.bar:ClearAllPoints()
          line.bar:SetPoint("LEFT", line, "LEFT", slot.x, 0)
          line.bar:SetWidth(BAR_W)
          line.pct:SetWidth(math.max(1, slot.w - BAR_W - CELL_GAP / 2))
          line.pct:ClearAllPoints()
          line.pct:SetPoint("RIGHT", line, "LEFT", slot.x + slot.w, 0)
          line.bar:SetShare(line.data.share, line.data.line)
        end
      end
      top = top + rowH
    end
    return top - y + 6
  end

  local builders = {}

  function builders.title(block, y)
    local title = take("title", newTitle)
    place(title, y)
    title.data = block
    if block.id then
      title.icon:SetTexture(Game.ItemIcon(block.id))
      title.icon:Show()
      title.name:SetText(D.ColorName(block.name, block.quality))
    else
      title.icon:Hide()
      title.name:SetText(block.name)
    end
    title.name:ClearAllPoints()
    title.name:SetPoint(
      "TOPLEFT",
      block.id and title.icon or title,
      block.id and "TOPRIGHT" or "TOPLEFT",
      block.id and 6 or 2,
      -2
    )
    title.name:SetPoint("RIGHT", title, "RIGHT", -4, 0)
    local nameW = width() - (block.id and 40 or 2) - 4
    local height = math.max(TITLE_H, W.FitLabel(title.name, nameW) + 6)
    title:SetHeight(height)
    return height + 6
  end

  -- Tiles fill a grid of four columns (two on a narrow pane); a tile with span 2 takes two of them. All tiles of the
  -- grid share the height of the tallest, which follows the fonts so no label is cut at the top.
  function builders.tiles(block, y)
    local full = width()
    local cols = full >= 4 * TILE_MIN + 3 * TILE_GAP and 4 or 2
    local cell = (full - (cols - 1) * TILE_GAP) / cols
    local made = {}
    local height = scaled(TILE_H)
    for _, data in ipairs(block.tiles) do
      local tile = take("tile", newTile)
      tile.data = data
      tile.label:SetText(data.label)
      tile.value:SetText(data.value)
      if data.share ~= nil then
        tile.bar:SetShare(data.share, data.plain)
        tile.bar:Show()
      else
        tile.bar:Hide()
      end
      local need = 2 * TILE_PAD + textHeight(tile.label) + 2 + textHeight(tile.value)
      if data.share ~= nil then
        need = need + TILE_BAR + 4
      end
      height = math.max(height, need)
      made[#made + 1] = tile
    end
    local col, line = 0, 0
    for _, tile in ipairs(made) do
      local span = math.min(cols, tile.data.span or 1)
      if col + span > cols then
        col, line = 0, line + 1
      end
      tile:ClearAllPoints()
      tile:SetPoint("TOPLEFT", content, "TOPLEFT", math.floor(col * (cell + TILE_GAP)), -(y + line * (height + TILE_GAP)))
      tile:SetSize(math.floor(span * cell + (span - 1) * TILE_GAP), height)
      col = col + span
    end
    return (line + 1) * (height + TILE_GAP) - TILE_GAP + 10
  end

  function builders.heading(block, y)
    local heading = take("heading", newHeading)
    heading:ClearAllPoints()
    heading:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(y + 4))
    heading:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(y + 4))
    heading:SetText(block.text)
    return math.max(24, textHeight(heading) + 10)
  end

  function builders.rows(block, y)
    local lines = {}
    for _, data in ipairs(block.rows) do
      local row = take("row", newRow)
      row.data = data
      row.count:SetText(tostring(data.n))
      row.pct:SetText(data.pct or "")
      row.best:SetText(data.best or "")
      row.last:SetText(data.last or "")
      if data.id then
        row.icon:SetTexture(Game.ItemIcon(data.id))
        row.icon:Show()
        row.name:SetText(D.ColorName(data.name, data.quality))
      else
        row.icon:Hide()
        row.name:SetText(data.name)
      end
      lines[#lines + 1] = row
    end
    local keys = { name = block.head == "fish" and "fishj.col.fish" or "fishj.col.place" }
    return drawTable(ROW_COLS, keys, lines, y, function(row)
      return { name = row.data.id and ICON + 6 or 0 }
    end)
  end

  function builders.uses(block, y)
    local lines = {}
    for _, data in ipairs(block.rows) do
      local use = take("use", newUse)
      use.data = data
      use.text:SetText(data.name or data.text)
      use.prof:SetText(data.profession or "")
      use.skill:SetText(data.skill and tostring(data.skill) or "")
      use.qty:SetText(data.qty and tostring(data.qty) or "")
      if data.result then
        use.icon:SetTexture(Game.ItemIcon(data.result))
        use.icon:Show()
      else
        use.icon:Hide()
      end
      lines[#lines + 1] = use
    end
    return drawTable(USE_COLS, {}, lines, y, function(use)
      return { name = use.data.result and ICON + 6 or 0 }
    end)
  end

  function builders.text(block, y)
    local note = take("note", newNote)
    note:ClearAllPoints()
    note:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(y + 2))
    note:SetText(block.text)
    return math.max(16, W.FitLabel(note, width())) + 8
  end

  -- The one action of the detail: block.key is its locale key, block.onClick what it does.
  function builders.link(block, y)
    local link = take("link", function(holder)
      local button
      button = W.Button(holder, {
        key = block.key,
        opens = true,
        variant = "primary",
        width = 200,
        onClick = function()
          if button.action then
            button.action()
          end
        end,
      })
      return button
    end)
    link.action = block.onClick
    W.SetText(link.label, block.key)
    link:ClearAllPoints()
    link:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(y + 2))
    link:SetWidth(link:Fit(width()))
    return link:GetHeight() + 12
  end

  -- Draws the blocks, in order, from the top. An empty list leaves the panel empty. Returns the height of the content.
  -- width: the width of the content, for the wrapped notes and the table columns (needed with opts.content).
  function panel:Render(blocks, w)
    self.blocks = blocks
    self.width = w
    for _, pool in pairs(self.pools) do
      for index = 1, #pool do
        pool[index]:Hide()
      end
      pool.n = 0
    end
    local y = 2
    for _, block in ipairs(blocks or {}) do
      local build = builders[block.kind]
      if build then
        y = y + (build(block, y))
      end
    end
    if area then
      area:SetContentHeight(y + 4)
      area:ScrollTo(0)
    end
    return y + 4
  end

  -- Wrapped notes and columns need the final width: draw again when it changed.
  if area then
    local seen = 0
    area:HookScript("OnSizeChanged", function(_, w)
      if w and math.abs(w - seen) > 1 and panel.blocks then
        seen = w
        local scroll = area:GetVerticalScroll()
        panel:Render(panel.blocks)
        area:ScrollTo(scroll)
      end
    end)
  end
  return panel
end
