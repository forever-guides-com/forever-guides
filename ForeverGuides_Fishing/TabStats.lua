-- Fishing helper, the tab "Statistics" of the fishing page: rates of the session, of all time or of the week, the
-- goals with their progress, the top fish by value and the past sessions. The figures come from StatsLogic and
-- GoalsLogic, the goals are kept by CatchStore (the first goal is the goal of the session). The per hour figures
-- use the time basis that is named under the tiles. This file replaces the temporary tab of Hub.lua.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local W, L, K, Theme = FG.W, FG.L, FG.PageKit, FG.Theme
local Hub, Stats, Goals, Price, Store = fish.Hub, fish.StatsLogic, fish.GoalsLogic, fish.Price, fish.CatchStore

local T = {}
fish.TabStats = T

FG.AddLocale("enUS", {
  ["fish.stats.scope.session"] = "Session",
  ["fish.stats.scope.total"] = "Total",
  ["fish.stats.scope.week"] = "This week",
  ["fish.stats.t.catches"] = "Catches",
  ["fish.stats.t.perHour"] = "Catches/h",
  ["fish.stats.t.rate"] = "Catch rate",
  ["fish.stats.t.vendor"] = "Vendor/h",
  ["fish.stats.t.ah"] = "Auction/h",
  ["fish.stats.noAh"] = "No auction price known. Visit the auction house or scan.",
  ["fish.stats.someAh"] = "The auction price of %d kinds of fish is unknown. Visit the auction house or scan.",
  ["fish.stats.noVendor"] = "No vendor price known yet.",
  ["fish.stats.basis.session"] = "Hourly figures use the session time %s, of which %s fishing.",
  ["fish.stats.basis.week"] = "Hourly figures use the sum of the session times %s, of which %s fishing.",
  ["fish.stats.basis.total"] = "Hourly figures use the fishing time %s.",
  ["fish.stats.none.session"] = "No session running. It starts with your next cast.",
  ["fish.stats.none.total"] = "Nothing caught yet.",
  ["fish.stats.none.week"] = "No session in the last 7 days.",
  ["fish.stats.goals"] = "Goals",
  ["fish.stats.goal.none"] = "No goal set. The first goal is the goal of your session.",
  ["fish.stats.goal.add"] = "+ Goal",
  ["fish.stats.goal.first"] = "Session goal",
  ["fish.stats.goal.full"] = "You can keep up to %d goals.",
  ["fish.stats.goal.up"] = "Move up",
  ["fish.stats.goal.down"] = "Move down",
  ["fish.stats.goal.remove"] = "Remove goal",
  ["fish.stats.goal.done"] = "%s, reached",
  ["fish.stats.g.catches"] = "Catches %d / %d",
  ["fish.stats.g.gold"] = "Value %s / %s",
  ["fish.stats.g.time"] = "Time %s / %s",
  ["fish.stats.g.fish"] = "%s %d / %d",
  ["fish.stats.kind.catches"] = "Catches",
  ["fish.stats.kind.gold"] = "Value",
  ["fish.stats.kind.time"] = "Time",
  ["fish.stats.kind.fish"] = "One fish",
  ["fish.stats.hint.catches"] = "Target number of catches.",
  ["fish.stats.hint.gold"] = "Target value in gold, by the value source you chose.",
  ["fish.stats.hint.time"] = "Target time in minutes.",
  ["fish.stats.hint.fish"] = "Target number of the fish you pick.",
  ["fish.stats.target"] = "Target",
  ["fish.stats.fishSearch"] = "Search fish",
  ["fish.stats.picked"] = "Fish: %s",
  ["fish.stats.err.target"] = "Enter a number above 0.",
  ["fish.stats.err.fish"] = "Pick a fish from the list.",
  ["fish.stats.save"] = "Add goal",
  ["fish.stats.cancel"] = "Cancel",
  ["fish.stats.top"] = "Top fish by value",
  ["fish.stats.top.none"] = "No catches to value yet.",
  ["fish.stats.src.vendor"] = "Vendor",
  ["fish.stats.src.ah"] = "Auction",
  ["fish.stats.col.fish"] = "Fish",
  ["fish.stats.col.count"] = "Count",
  ["fish.stats.col.unit"] = "Each",
  ["fish.stats.col.total"] = "Total",
  ["fish.stats.col.date"] = "Date",
  ["fish.stats.col.place"] = "Area",
  ["fish.stats.col.duration"] = "Duration",
  ["fish.stats.col.catches"] = "Catches",
  ["fish.stats.col.perHour"] = "Per hour",
  ["fish.stats.col.value"] = "Value",
  ["fish.stats.col.goal"] = "Goal",
  ["fish.stats.sessions"] = "Past sessions",
  ["fish.stats.sessions.none"] = "No finished session yet.",
  ["fish.stats.sess.done"] = "Goal reached",
  ["fish.stats.sess.open"] = "Goal open",
  ["fish.stats.dateFmt"] = "%m/%d %H:%M",
})
FG.AddLocale("deDE", {
  ["fish.stats.scope.session"] = "Sitzung",
  ["fish.stats.scope.total"] = "Gesamt",
  ["fish.stats.scope.week"] = "Diese Woche",
  ["fish.stats.t.catches"] = "Fänge",
  ["fish.stats.t.perHour"] = "Fänge/h",
  ["fish.stats.t.rate"] = "Fangquote",
  ["fish.stats.t.vendor"] = "Händler/h",
  ["fish.stats.t.ah"] = "AH/h",
  ["fish.stats.noAh"] = "Kein Auktionspreis bekannt. Besuche das Auktionshaus oder scanne.",
  ["fish.stats.someAh"] = "Der Auktionspreis von %d Fischarten ist unbekannt. Besuche das Auktionshaus oder scanne.",
  ["fish.stats.noVendor"] = "Noch kein Händlerpreis bekannt.",
  ["fish.stats.basis.session"] = "Die Stundenwerte nutzen die Sitzungszeit %s, davon %s geangelt.",
  ["fish.stats.basis.week"] = "Die Stundenwerte nutzen die Summe der Sitzungszeiten %s, davon %s geangelt.",
  ["fish.stats.basis.total"] = "Die Stundenwerte nutzen die Angelzeit %s.",
  ["fish.stats.none.session"] = "Keine Sitzung aktiv. Sie beginnt mit deinem nächsten Wurf.",
  ["fish.stats.none.total"] = "Noch nichts gefangen.",
  ["fish.stats.none.week"] = "Keine Sitzung in den letzten 7 Tagen.",
  ["fish.stats.goals"] = "Ziele",
  ["fish.stats.goal.none"] = "Kein Ziel gesetzt. Das erste Ziel ist das Ziel deiner Sitzung.",
  ["fish.stats.goal.add"] = "+ Ziel",
  ["fish.stats.goal.first"] = "Sitzungsziel",
  ["fish.stats.goal.full"] = "Du kannst bis zu %d Ziele behalten.",
  ["fish.stats.goal.up"] = "Nach oben",
  ["fish.stats.goal.down"] = "Nach unten",
  ["fish.stats.goal.remove"] = "Ziel entfernen",
  ["fish.stats.goal.done"] = "%s, erreicht",
  ["fish.stats.g.catches"] = "Fänge %d / %d",
  ["fish.stats.g.gold"] = "Wert %s / %s",
  ["fish.stats.g.time"] = "Zeit %s / %s",
  ["fish.stats.g.fish"] = "%s %d / %d",
  ["fish.stats.kind.catches"] = "Fänge",
  ["fish.stats.kind.gold"] = "Wert",
  ["fish.stats.kind.time"] = "Zeit",
  ["fish.stats.kind.fish"] = "Bestimmter Fisch",
  ["fish.stats.hint.catches"] = "Ziel für die Zahl der Fänge.",
  ["fish.stats.hint.gold"] = "Zielwert in Gold, nach der gewählten Wertquelle.",
  ["fish.stats.hint.time"] = "Zielzeit in Minuten.",
  ["fish.stats.hint.fish"] = "Ziel für die Zahl des gewählten Fischs.",
  ["fish.stats.target"] = "Ziel",
  ["fish.stats.fishSearch"] = "Fisch suchen",
  ["fish.stats.picked"] = "Fisch: %s",
  ["fish.stats.err.target"] = "Gib eine Zahl über 0 ein.",
  ["fish.stats.err.fish"] = "Wähle einen Fisch aus der Liste.",
  ["fish.stats.save"] = "Ziel hinzufügen",
  ["fish.stats.cancel"] = "Abbrechen",
  ["fish.stats.top"] = "Top-Fische nach Wert",
  ["fish.stats.top.none"] = "Noch keine Fänge zu bewerten.",
  ["fish.stats.src.vendor"] = "Händler",
  ["fish.stats.src.ah"] = "Auktion",
  ["fish.stats.col.fish"] = "Fisch",
  ["fish.stats.col.count"] = "Anzahl",
  ["fish.stats.col.unit"] = "Stückwert",
  ["fish.stats.col.total"] = "Gesamt",
  ["fish.stats.col.date"] = "Datum",
  ["fish.stats.col.place"] = "Gebiet",
  ["fish.stats.col.duration"] = "Dauer",
  ["fish.stats.col.catches"] = "Fänge",
  ["fish.stats.col.perHour"] = "Pro Stunde",
  ["fish.stats.col.value"] = "Wert",
  ["fish.stats.col.goal"] = "Ziel",
  ["fish.stats.sessions"] = "Frühere Sitzungen",
  ["fish.stats.sessions.none"] = "Noch keine beendete Sitzung.",
  ["fish.stats.sess.done"] = "Ziel erreicht",
  ["fish.stats.sess.open"] = "Ziel offen",
  ["fish.stats.dateFmt"] = "%d.%m. %H:%M",
})

local GAP, BAR_H = Theme.space.lg, 8
local DASH = "\226\128\147"
local NARROW = 560
local TILE_H, TOP_ROWS, SESSION_ROWS = 54, 8, 20
local TILE_KEYS = { "catches", "perHour", "rate", "vendor", "ah" }
local SCOPES = { "session", "total", "week" }

local function game()
  return fish.Game
end

-- "1:05:09" or "5:09".
function T.Clock(secs)
  secs = math.max(0, math.floor(tonumber(secs) or 0))
  local h, m, s = math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60
  if h > 0 then
    return string.format("%d:%02d:%02d", h, m, s)
  end
  return string.format("%d:%02d", m, s)
end

function T.Money(copper)
  return FG.CostLogic.Format(copper)
end

-- Goal logic -----------------------------------------------------------------------------------------------------

-- The target of a goal as the store keeps it, from what the player typed: catches and fish count pieces, gold is
-- typed in gold (copper kept), time in minutes (seconds kept). nil for anything that is not a number above 0.
function T.ParseTarget(kind, text)
  local raw = tostring(text or ""):gsub(",", ".")
  local number = tonumber(raw:match("^%s*(%d+%.?%d*)%s*$"))
  if not number or number <= 0 then
    return nil
  end
  if kind == "gold" then
    number = number * 10000
  elseif kind == "time" then
    number = number * 60
  end
  number = math.floor(number + 0.5)
  return number >= 1 and number or nil
end

-- The goals of this character, a copy.
function T.Goals()
  local journal = fish.Recorder.Journal()
  local out = {}
  if journal then
    for i, goal in ipairs(Store.Goals(journal, fish.Recorder.CharKey())) do
      out[i] = { kind = goal.kind, target = goal.target, item = goal.item }
    end
  end
  return out
end

local function save(list)
  local journal = fish.Recorder.Journal()
  if not journal or not fish.Recorder.CharKey() then
    return false, "readonly"
  end
  Store.SetGoals(journal, fish.Recorder.CharKey(), list)
  FG.Emit("FG_FISHING_JOURNAL")
  return true
end

-- Adds a goal at the end. Returns true, or false and "full", "invalid" or "readonly".
function T.AddGoal(kind, target, item)
  local list = T.Goals()
  if #list >= Store.LIMITS.goals then
    return false, "full"
  end
  local goal = Store.CleanGoal({ kind = kind, target = target, item = item })
  if not goal then
    return false, "invalid"
  end
  list[#list + 1] = { kind = goal.kind, target = goal.target, item = goal.item }
  return save(list)
end

function T.RemoveGoal(index)
  local list = T.Goals()
  if not list[index] then
    return false, "invalid"
  end
  table.remove(list, index)
  return save(list)
end

-- Moves a goal by `step` places (-1 up, 1 down). The goal in first place is the goal of the session.
function T.MoveGoal(index, step)
  local list = T.Goals()
  local to = index + step
  if not (list[index] and list[to]) then
    return false, "invalid"
  end
  list[index], list[to] = list[to], list[index]
  return save(list)
end

-- The figure set of a scope: the running session, the ledger of the character (all time) or the sessions of the
-- last 7 days with the running one. journal may be nil. Returns nil when there is nothing.
function T.Figures(scope, journal, key, live, now)
  if scope == "session" then
    return live
  elseif scope == "total" then
    local entry = journal and key and journal.chars[key]
    return entry and Stats.FromLedger(entry.ledger) or nil
  end
  local list = journal and key and Store.Sessions(journal, key) or {}
  local all = {}
  for i, session in ipairs(list) do
    all[i] = session
  end
  if live then
    all[#all + 1] = live
  end
  local inside = Stats.Window(all, now, 7)
  return #inside > 0 and Stats.Merge(inside, now) or nil
end

-- "Catches 12 / 40" for a goal and its progress.
function T.GoalText(goal, value, target)
  if goal.kind == "gold" then
    return string.format(L["fish.stats.g.gold"], T.Money(value) or "0", T.Money(target) or "0")
  elseif goal.kind == "time" then
    return string.format(L["fish.stats.g.time"], T.Clock(value), T.Clock(target))
  elseif goal.kind == "fish" then
    return string.format(L["fish.stats.g.fish"], game().FishName(goal.item), value, target)
  end
  return string.format(L["fish.stats.g.catches"], value, target)
end

-- The session as the goals see it: the running one or an empty one that starts now.
function T.LiveSet(now)
  return fish.Recorder.Session() or { catches = 0, items = {}, secs = 0, start = now, last = now }
end

-- Layout helpers ---------------------------------------------------------------------------------------------------

-- Lays the parts out under each other inside a card body: text wraps, parts with fgLayout size themselves.
local function flow(body, width, parts)
  local y = 0
  for _, part in ipairs(parts) do
    if part:IsShown() then
      part:ClearAllPoints()
      part:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
      local h
      if part.fgLayout then
        h = part:fgLayout(width)
      elseif part.fgFixed then
        h = part:GetHeight()
      elseif part:GetObjectType() == "FontString" then
        h = W.FitLabel(part, width)
      else
        part:SetWidth(width)
        h = part:GetHeight()
      end
      y = y + h + Theme.space.sm
    end
  end
  return math.max(0, y - Theme.space.sm)
end

local function button(parent, key, onClick, width)
  local b = W.Button(parent, { key = key, width = width, onClick = onClick })
  b.fgFixed = true
  return b
end

local function iconButton(parent, icon, tipKey, onClick)
  local b = W.Action(parent, { icon = icon, size = 24, tooltip = tipKey, onClick = onClick })
  b.fgFixed = true
  return b
end

-- A pool of frames made by make(parent, index): the first n shown.
local function newPool(parent, make)
  local items = {}
  return function(n)
    for i = #items + 1, n do
      items[i] = make(parent, i)
    end
    for i, item in ipairs(items) do
      item:SetShown(i <= n)
    end
    return items
  end
end

-- Tables -----------------------------------------------------------------------------------------------------------

local ROW_H, SORT_W = 20, 14

-- A table: a header row (a sortable column shows a chevron while it is the sorted one), a rule and a pool of rows.
-- cols: { id, key, right, grow, optional, sort, lead }. The widths follow the content, the grow column takes the
-- rest and optional columns drop out on a narrow page. decorate(row) adds what the caller needs to a new row: the
-- lead element of a column with `lead` (its size) goes into row.leads[id], lead.fgOn = false keeps it hidden.
local function newTable(parent, cols, onSort, decorate)
  local t = CreateFrame("Frame", nil, parent)
  t.heads, t.count, t.sort = {}, 0, { id = nil, desc = true }
  for i, col in ipairs(cols) do
    local b = CreateFrame("Button", nil, t)
    b:SetHeight(ROW_H)
    b.label = W.Meta(b, { key = col.key, justify = col.right and "RIGHT" or "LEFT" })
    if col.sort then
      b.mark = W.Glyph(b, "chevron-down", 10, "accent")
      b.mark:Hide()
      b:SetScript("OnClick", function()
        onSort(col.id)
      end)
      FG.Focus.register(b, function(self)
        self:Click()
      end)
    end
    t.heads[i] = b
  end
  t.rule = t:CreateTexture(nil, "ARTWORK")
  t.rule:SetHeight(1)
  FG.Bind(t, function(self)
    self.rule:SetColorTexture(Theme.fillColor("line"))
  end)
  t.pool = newPool(t, function(owner)
    local row = CreateFrame("Frame", nil, owner)
    row:EnableMouse(true)
    K.RowHover(row)
    row.cells, row.leads = {}, {}
    for _, col in ipairs(cols) do
      row.cells[col.id] = W.Text(row, { role = "ui", justify = col.right and "RIGHT" or "LEFT" })
      if col.grow then
        W.TipWhenCut(row, row.cells[col.id])
      end
    end
    if decorate then
      decorate(row)
    end
    return row
  end)

  -- Marks the sorted column; desc = biggest first.
  function t:SetSort(id, desc)
    self.sort.id, self.sort.desc = id, desc
    for i, col in ipairs(cols) do
      local mark = self.heads[i].mark
      if mark then
        mark:SetShown(col.id == id)
        mark.iconName = desc and "chevron-down" or "chevron-up"
        mark:Update()
      end
    end
  end

  function t:fgLayout(width)
    local gap, count = Theme.space.md, self.count
    local rows = self.pool(count)
    local live = {}
    for i, col in ipairs(cols) do
      local show = not (col.optional and width < NARROW)
      self.heads[i]:SetShown(show)
      for _, row in ipairs(rows) do
        row.cells[col.id]:SetShown(show)
        local lead = row.leads[col.id]
        if lead then
          lead:SetShown(show and lead.fgOn ~= false)
        end
      end
      if show then
        live[#live + 1] = i
      end
    end
    local widths, used, grow = {}, gap * (#live - 1), nil
    for _, i in ipairs(live) do
      local col = cols[i]
      if col.grow then
        grow = i
      else
        local head = self.heads[i]
        head.label:SetWidth(0)
        local w = math.ceil(head.label:GetStringWidth() or 0) + (col.sort and SORT_W or 0)
        for r = 1, count do
          local cell = rows[r].cells[col.id]
          cell:SetWidth(0)
          w = math.max(w, math.ceil(cell:GetStringWidth() or 0) + (col.lead and col.lead + Theme.space.xs or 0))
        end
        widths[i], used = w, used + w
      end
    end
    if grow then
      widths[grow] = math.max(60, width - used)
    end
    local x = 0
    for _, i in ipairs(live) do
      local col, w, head = cols[i], widths[i], self.heads[i]
      local edge = col.right and "RIGHT" or "LEFT"
      head:ClearAllPoints()
      head:SetPoint("TOPLEFT", self, "TOPLEFT", x, 0)
      head:SetWidth(w)
      head.label:SetWidth(0)
      local room = w - (col.sort and SORT_W or 0)
      head.label:SetWidth(math.max(1, math.min(math.ceil(head.label:GetStringWidth() or 0), room)))
      head.label:ClearAllPoints()
      head.label:SetPoint(edge, head, edge, 0, 0)
      if head.mark then
        head.mark:ClearAllPoints()
        if col.right then
          head.mark:SetPoint("RIGHT", head.label, "LEFT", -3, 0)
        else
          head.mark:SetPoint("LEFT", head.label, "RIGHT", 3, 0)
        end
      end
      x = x + w + gap
    end
    self.rule:ClearAllPoints()
    self.rule:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(ROW_H + 1))
    self.rule:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -(ROW_H + 1))
    local y = ROW_H + 4
    for r = 1, count do
      local row = rows[r]
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
      row:SetSize(width, ROW_H)
      local cx = 0
      for _, i in ipairs(live) do
        local col, w = cols[i], widths[i]
        local off = 0
        local lead = row.leads[col.id]
        if lead then
          lead:ClearAllPoints()
          lead:SetPoint("LEFT", row, "LEFT", cx, 0)
          off = col.lead + Theme.space.xs
        end
        local cell = row.cells[col.id]
        cell:ClearAllPoints()
        cell:SetPoint("LEFT", row, "LEFT", cx + off, 0)
        cell:SetWidth(math.max(1, w - off))
        cx = cx + w + gap
      end
      y = y + ROW_H + 2
    end
    local h = count > 0 and y - 2 or ROW_H + 1
    self:SetSize(width, h)
    return h
  end
  return t
end

-- Tiles ------------------------------------------------------------------------------------------------------------

local TILE_PAD = 8

local function tilesBlock(host, o)
  local f = CreateFrame("Frame", nil, host)
  o.tiles = {}
  for i, key in ipairs(TILE_KEYS) do
    local tile = W.Panel(f, {})
    tile:EnableMouse(true)
    tile.label = W.Meta(tile, { key = "fish.stats.t." .. key, color = "textSecondary" })
    tile.value = W.Text(tile, { role = "h3", color = "text" })
    tile:SetScript("OnEnter", function(self)
      if self.tip then
        FG.ShowTooltip(self, self.tip.title, self.tip.text)
      end
    end)
    tile:SetScript("OnLeave", FG.HideTooltip)
    o.tiles[i] = tile
  end
  -- Footnotes under the tiles: the time basis of the hourly figures and the unknown auction prices.
  o.basis = W.Text(f, { role = "micro", color = "textMuted", wrap = true })
  o.ahNote = W.Text(f, { role = "micro", color = "textMuted", wrap = true })
  o.none = W.Text(f, { role = "ui", color = "textSecondary", wrap = true })
  function f:fgLayout(width)
    local gap = Theme.space.md
    local cols = width >= NARROW and #o.tiles or 2
    local tw = math.floor((width - gap * (cols - 1)) / cols)
    -- The tile grows with its fonts, so the label is never cut at the top edge.
    local th = TILE_H
    for _, tile in ipairs(o.tiles) do
      local labelH = math.ceil(tile.label:GetStringHeight() or 12)
      local valueH = math.ceil(tile.value:GetStringHeight() or 18)
      th = math.max(th, 2 * TILE_PAD + labelH + Theme.space.xs + valueH)
    end
    for i, tile in ipairs(o.tiles) do
      local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
      tile:ClearAllPoints()
      tile:SetPoint("TOPLEFT", self, "TOPLEFT", c * (tw + gap), -r * (th + gap))
      tile:SetSize(tw, th)
      tile.label:ClearAllPoints()
      tile.label:SetPoint("TOPLEFT", tile, "TOPLEFT", TILE_PAD, -TILE_PAD)
      tile.label:SetPoint("RIGHT", tile, "RIGHT", -TILE_PAD, 0)
      tile.value:ClearAllPoints()
      tile.value:SetPoint("TOPLEFT", tile.label, "BOTTOMLEFT", 0, -Theme.space.xs)
      tile.value:SetPoint("RIGHT", tile, "RIGHT", -TILE_PAD, 0)
    end
    local rows = math.ceil(#o.tiles / cols)
    local y = rows * (th + gap) - gap
    for _, note in ipairs({ o.basis, o.ahNote, o.none }) do
      if note:IsShown() then
        note:ClearAllPoints()
        note:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y + Theme.space.sm))
        y = y + Theme.space.sm + W.FitLabel(note, width)
      end
    end
    self:SetSize(width, y)
    return y
  end
  f.fgGridLayout = f.fgLayout
  return f
end

local function setTile(tile, text, tip)
  tile.value:SetText(text)
  tile.tip = tip
end

local function paintTiles(o, scope, set, now)
  local summary = Stats.Summary(set or { items = {} }, Price.Fn("vendor"), now)
  local ah = Stats.Summary(set or { items = {} }, Price.Fn("ah"), now)
  local vendorTip = summary.valuePerHour == nil
      and { title = L["fish.stats.t.vendor"], text = L["fish.stats.noVendor"] }
    or nil
  local ahTip
  if ah.valuePerHour == nil then
    ahTip = { title = L["fish.stats.t.ah"], text = L["fish.stats.noAh"] }
  elseif ah.unknown > 0 then
    ahTip = { title = L["fish.stats.t.ah"], text = string.format(L["fish.stats.someAh"], ah.unknown) }
  end
  if set == nil then
    -- Nothing to rate: dashes, and no price hint for nothing.
    summary.perHour, summary.rate, summary.valuePerHour, ah.valuePerHour, vendorTip, ahTip = nil, nil, nil, nil, nil, nil
  end
  setTile(o.tiles[1], tostring(summary.catches))
  setTile(o.tiles[2], summary.perHour and string.format("%.1f", summary.perHour) or DASH)
  setTile(o.tiles[3], summary.rate and string.format("%d%%", math.floor(summary.rate * 100 + 0.5)) or DASH)
  setTile(o.tiles[4], summary.valuePerHour and T.Money(summary.valuePerHour) or DASH, vendorTip)
  setTile(o.tiles[5], ah.valuePerHour and T.Money(ah.valuePerHour) or DASH, ahTip)
  o.none:SetShown(set == nil)
  if set == nil then
    o.none:SetText(L["fish.stats.none." .. scope])
  end
  o.ahNote:SetShown(ahTip ~= nil)
  if ahTip then
    o.ahNote:SetText(ahTip.text)
  end
  o.basis:SetShown(set ~= nil and summary.duration > 0)
  if set ~= nil then
    if scope == "total" then
      o.basis:SetText(string.format(L["fish.stats.basis.total"], T.Clock(summary.duration)))
    else
      o.basis:SetText(
        string.format(L["fish.stats.basis." .. scope], T.Clock(summary.duration), T.Clock(summary.secs))
      )
    end
  end
end

-- Goals ------------------------------------------------------------------------------------------------------------

local function goalRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row.text = W.Text(row, { role = "ui", color = "text", wrap = true })
  row.tag = W.Meta(row, { color = "textSecondary" })
  row.bar = fish.JournalDetail.NewBar(row, BAR_H)
  row.up = iconButton(row, "chevron-up", "fish.stats.goal.up")
  row.down = iconButton(row, "chevron-down", "fish.stats.goal.down")
  row.remove = iconButton(row, "trash", "fish.stats.goal.remove")
  function row:fgLayout(width)
    local side = 24
    local buttons = 3 * side + 2 * Theme.space.xs
    self.remove:ClearAllPoints()
    self.remove:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, 0)
    self.down:ClearAllPoints()
    self.down:SetPoint("RIGHT", self.remove, "LEFT", -Theme.space.xs, 0)
    self.up:ClearAllPoints()
    self.up:SetPoint("RIGHT", self.down, "LEFT", -Theme.space.xs, 0)
    local tagW = 0
    self.tag:ClearAllPoints()
    if self.tag:IsShown() then
      tagW = math.ceil(self.tag:GetStringWidth() or 0) + Theme.space.sm
      self.tag:SetPoint("RIGHT", self.up, "LEFT", -Theme.space.sm, 0)
    end
    local textW = math.max(40, width - buttons - tagW - Theme.space.sm)
    local h = W.FitLabel(self.text, textW)
    self.text:ClearAllPoints()
    self.text:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -math.max(0, math.floor((side - h) / 2)))
    local y = math.max(h, side) + Theme.space.xs
    self.bar:ClearAllPoints()
    self.bar:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
    self.bar:SetWidth(width)
    y = y + BAR_H
    self:SetSize(width, y)
    return y
  end
  return row
end

-- The editor of a new goal, one frame below the list.
local function editor(host, o)
  local ed = CreateFrame("Frame", nil, host)
  ed.state = { kind = "catches", item = nil }
  local tabs = {}
  for _, kind in ipairs(Goals.KINDS) do
    tabs[#tabs + 1] = { id = kind, key = "fish.stats.kind." .. kind }
  end
  ed.kinds = W.Tabs(ed, {
    tabs = tabs,
    wrap = true,
    onSelect = function(id)
      ed.state.kind = id
      ed.state.item = nil
      ed:Paint()
      o.relayout()
    end,
  })
  ed.kinds:SetSelected("catches")
  ed.hint = W.Text(ed, { role = "ui", color = "textSecondary", wrap = true })
  ed.target = W.EditBox(ed, { placeholder = "fish.stats.target", maxLetters = 9, onEnter = function() end })
  ed.target:SetWidth(140)
  ed.target.fgFixed = true
  ed.search = W.EditBox(ed, {
    placeholder = "fish.stats.fishSearch",
    clear = true,
    maxLetters = 40,
    onChange = function()
      ed:Search()
    end,
  })
  ed.search:SetWidth(240)
  ed.search.fgFixed = true
  ed.picked = W.Text(ed, { role = "ui", color = "text", wrap = true })
  ed.err = W.Text(ed, { role = "ui", color = "textSecondary", wrap = true })
  ed.results = newPool(ed, function(parent)
    local b = W.Button(parent, { text = " ", width = 240, onClick = function() end })
    b.fgFixed = true
    return b
  end)
  ed.found = {}
  ed.save = button(ed, "fish.stats.save", function()
    ed:Submit()
  end, 150)
  ed.cancel = button(ed, "fish.stats.cancel", function()
    ed:Close()
  end, 120)
  ed.buttons = CreateFrame("Frame", nil, ed)
  ed.buttons.fgFixed = true
  ed.buttons:SetHeight(26)
  ed.save:SetParent(ed.buttons)
  ed.cancel:SetParent(ed.buttons)
  ed.save:SetPoint("TOPLEFT", ed.buttons, "TOPLEFT", 0, 0)
  ed.cancel:SetPoint("LEFT", ed.save, "RIGHT", Theme.space.sm, 0)
  ed.buttons:SetWidth(150 + Theme.space.sm + 120)

  local index
  local function fishIndex()
    index = index or fish.FishLogic.Index(fish.PlacesData, fish.PoolsData)
    return index
  end

  -- The fish whose name holds the typed text (at most five).
  function ed:Search()
    local g = game()
    local found = fish.FishLogic.Search(fishIndex(), self.search.edit:GetText(), g.ItemName, fish.FishNames.names)
    local shown = {}
    for i = 1, math.min(5, #found) do
      shown[i] = found[i]
    end
    self.found = shown
    local buttons = self.results(#shown)
    for i, entry in ipairs(shown) do
      buttons[i].label:SetText(entry.name)
      buttons[i]:SetScript("OnClick", function()
        self.state.item = entry.id
        self.search.edit:SetText("")
        self.found = {}
        self:Paint()
        o.relayout()
      end)
    end
    o.relayout()
  end

  function ed:Paint()
    local kind = self.state.kind
    self.hint:SetText(L["fish.stats.hint." .. kind])
    local fishKind = kind == "fish"
    self.search:SetShown(fishKind)
    self.picked:SetShown(fishKind and self.state.item ~= nil)
    if self.state.item then
      self.picked:SetText(string.format(L["fish.stats.picked"], game().FishName(self.state.item)))
    end
    self.results(fishKind and #self.found or 0)
    self.kinds:SetSelected(kind)
  end

  function ed:Open()
    self.state = { kind = "catches", item = nil }
    self.found = {}
    self.target.edit:SetText("")
    self.search.edit:SetText("")
    self.err:SetText("")
    self.err:Hide()
    self:Show()
    self:Paint()
  end

  function ed:Close()
    self:Hide()
    o.relayout()
  end

  function ed:Submit()
    local kind = self.state.kind
    local target = T.ParseTarget(kind, self.target.edit:GetText())
    local message
    if not target then
      message = L["fish.stats.err.target"]
    elseif kind == "fish" and not self.state.item then
      message = L["fish.stats.err.fish"]
    end
    if message then
      self.err:SetText(message)
      self.err:Show()
      o.relayout()
      return false
    end
    local ok = T.AddGoal(kind, target, kind == "fish" and self.state.item or nil)
    if ok then
      self:Close()
    end
    return ok
  end

  function ed:fgLayout(width)
    local y = 0
    local function put(part, h)
      part:ClearAllPoints()
      part:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
      y = y + h + Theme.space.sm
    end
    put(self.kinds, self.kinds:fgGridLayout(width))
    put(self.hint, W.FitLabel(self.hint, width))
    put(self.target, self.target:GetHeight())
    if self.search:IsShown() then
      put(self.search, self.search:GetHeight())
      if self.picked:IsShown() then
        put(self.picked, W.FitLabel(self.picked, width))
      end
      for _, b in ipairs(self.results(#self.found)) do
        if b:IsShown() then
          put(b, b:GetHeight())
        end
      end
    end
    if self.err:IsShown() then
      put(self.err, W.FitLabel(self.err, width))
    end
    put(self.buttons, self.buttons:GetHeight())
    local h = math.max(0, y - Theme.space.sm)
    self:SetSize(width, h)
    return h
  end
  ed:Hide()
  return ed
end

local function goalsCard(host, o)
  local card = K.SectionCard(host, { key = "fish.stats.goals" })
  local body = card.body
  o.relayout = function()
    o.Relayout()
  end
  o.goalNote = W.Text(body, { role = "ui", color = "textSecondary", wrap = true })
  o.goalList = CreateFrame("Frame", nil, body)
  o.goalRows = newPool(o.goalList, goalRow)
  function o.goalList:fgLayout(width)
    local y = 0
    local rows = o.goalRows(#o.goals)
    for _, row in ipairs(rows) do
      if row:IsShown() then
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
        y = y + row:fgLayout(width) + Theme.space.md
      end
    end
    local h = math.max(0, y - Theme.space.md)
    self:SetSize(width, math.max(1, h))
    return h
  end
  -- The one action of the section sits in its header.
  o.goalAdd = W.Button(card, {
    key = "fish.stats.goal.add",
    variant = "primary",
    width = 96,
    onClick = function()
      o.editor:Open()
      o.relayout()
    end,
  })
  o.goalAdd.fgFixed = true
  card:SetActions(o.goalAdd)
  o.editor = editor(body, o)
  card:SetBody(function(width)
    return flow(body, width, { o.goalNote, o.goalList, o.editor })
  end)
  return card
end

local function paintGoals(o, now)
  o.goals = T.Goals()
  local readonly = fish.Recorder.Journal() == nil
  local note
  if readonly then
    note = L["fishj.newer"]
  elseif #o.goals == 0 then
    note = L["fish.stats.goal.none"]
  elseif #o.goals >= Store.LIMITS.goals then
    note = string.format(L["fish.stats.goal.full"], Store.LIMITS.goals)
  end
  o.goalNote:SetShown(note ~= nil)
  if note then
    o.goalNote:SetText(note)
  end
  o.goalAdd:SetShown(not readonly and #o.goals < Store.LIMITS.goals and not o.editor:IsShown())
  if readonly and o.editor:IsShown() then
    o.editor:Hide()
  end
  o.goalList:SetShown(#o.goals > 0)
  local live = T.LiveSet(now)
  local price = Price.Fn(fish.Controller.Options().valueSource)
  local rows = o.goalRows(#o.goals)
  for i, goal in ipairs(o.goals) do
    local row = rows[i]
    local value, target, fraction, done = Goals.Progress(goal, live, price, now)
    local text = T.GoalText(goal, math.floor(value), target)
    row.text:SetText(done and string.format(L["fish.stats.goal.done"], text) or text)
    row.bar:SetShare(fraction * 100)
    row.tag:SetShown(i == 1)
    row.tag:SetText(L["fish.stats.goal.first"])
    row.up:SetShown(i > 1)
    row.down:SetShown(i < #o.goals)
    row.remove:SetScript("OnClick", function()
      T.RemoveGoal(i)
    end)
    row.up:SetScript("OnClick", function()
      T.MoveGoal(i, -1)
    end)
    row.down:SetScript("OnClick", function()
      T.MoveGoal(i, 1)
    end)
  end
end

-- Top fish ----------------------------------------------------------------------------------------------------------

local ICON_FALLBACK = "Interface\\Icons\\INV_Misc_QuestionMark"
local ICON_SIZE = 16

-- The two value sources as a switch in the card header. The buttons are lower than the default tabs so they fit
-- the header band, and the frame takes the width of its buttons because the card anchors it by its right edge.
local function sourceSwitch(card, o)
  local tabs = W.Tabs(card, {
    wrap = true,
    tabs = {
      { id = "vendor", key = "fish.stats.src.vendor" },
      { id = "ah", key = "fish.stats.src.ah" },
    },
    onSelect = function(id)
      o.source = id
      o.Relayout()
    end,
  })
  function tabs:fgFit()
    self:fgGridLayout(10000)
    local w = 0
    for _, b in ipairs(self.order) do
      b:SetHeight(22)
      w = w + b:GetWidth() + 4
    end
    self:SetSize(math.max(1, w - 4), 22)
  end
  card:SetActions(tabs)
  return tabs
end

local function topCard(host, o)
  local card = K.SectionCard(host, { key = "fish.stats.top" })
  local body = card.body
  o.sourceTabs = sourceSwitch(card, o)
  o.topNote = W.Text(body, { role = "ui", color = "textSecondary", wrap = true })
  o.topTable = newTable(body, {
    { id = "name", key = "fish.stats.col.fish", grow = true, sort = true, lead = ICON_SIZE },
    { id = "n", key = "fish.stats.col.count", right = true, sort = true },
    { id = "unit", key = "fish.stats.col.unit", right = true, sort = true, optional = true },
    { id = "total", key = "fish.stats.col.total", right = true, sort = true },
  }, function(id)
    local sort = o.topSort
    o.topSort = { id = id, desc = sort.id == id and not sort.desc or (sort.id ~= id and id ~= "name") }
    o.Relayout()
  end, function(row)
    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ICON_SIZE, ICON_SIZE)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.icon = icon
    row.leads.name = icon
  end)
  card:SetBody(function(width)
    o.sourceTabs:fgFit()
    return flow(body, width, { o.topTable, o.topNote })
  end)
  return card
end

local function sortTop(list, id, desc)
  local function key(e)
    if id == "name" then
      return e.name:lower()
    elseif id == "n" then
      return e.n
    elseif id == "unit" then
      return type(e.unit) == "number" and e.unit or -1
    end
    return e.value or -1
  end
  table.sort(list, function(a, b)
    local ka, kb = key(a), key(b)
    if ka ~= kb then
      if desc then
        return ka > kb
      end
      return ka < kb
    end
    return a.id < b.id
  end)
end

local function money(copper)
  return copper and T.Money(copper) or DASH
end

-- The dearest fish of the figure set in the order the player picked; the cut comes first so a sort by name still
-- shows the top fish.
local function paintTop(o, set)
  o.top = set and Stats.TopFish(set.items, Price.Fn(o.source), TOP_ROWS) or {}
  for _, entry in ipairs(o.top) do
    entry.name = game().FishName(entry.id)
  end
  sortTop(o.top, o.topSort.id, o.topSort.desc)
  o.topTable.count = #o.top
  o.topTable:SetSort(o.topSort.id, o.topSort.desc)
  local rows = o.topTable.pool(#o.top)
  for i, entry in ipairs(o.top) do
    local cells = rows[i].cells
    rows[i].icon:SetTexture(game().ItemIcon(entry.id) or ICON_FALLBACK)
    cells.name:SetText(entry.name)
    cells.n:SetText(tostring(entry.n))
    cells.unit:SetText(money(type(entry.unit) == "number" and entry.unit or nil))
    cells.total:SetText(money(entry.value))
  end
  o.topTable:SetShown(#o.top > 0)
  o.topNote:SetShown(#o.top == 0)
  o.topNote:SetText(L["fish.stats.top.none"])
end

-- Past sessions -----------------------------------------------------------------------------------------------------

local function sessionsCard(host, o)
  local card = K.SectionCard(host, { key = "fish.stats.sessions" })
  local body = card.body
  o.sessNote = W.Text(body, { role = "ui", color = "textSecondary", wrap = true })
  o.sessTable = newTable(body, {
    { id = "date", key = "fish.stats.col.date" },
    { id = "place", key = "fish.stats.col.place", grow = true },
    { id = "duration", key = "fish.stats.col.duration", right = true },
    { id = "catches", key = "fish.stats.col.catches", right = true },
    { id = "perHour", key = "fish.stats.col.perHour", right = true, optional = true },
    { id = "value", key = "fish.stats.col.value", right = true },
    { id = "goal", key = "fish.stats.col.goal", lead = 12 },
  }, nil, function(row)
    row.goal = row.cells.goal
    row.check = W.CheckMark(row, 12, "statUp")
    row.leads.goal = row.check
  end)
  o.sessRows = o.sessTable.pool
  card:SetBody(function(width)
    return flow(body, width, { o.sessNote, o.sessTable })
  end)
  return card
end

local function stamp(time)
  local format = rawget(_G, "date")
  return type(format) == "function" and format(L["fish.stats.dateFmt"], time) or tostring(time)
end

-- The name of the place of a session from the zone ledger of the character.
local function placeName(journal, key, zoneKey)
  local entry = journal and key and journal.chars[key]
  local zone = entry and entry.ledger.zones[zoneKey]
  if zone and zone.nm then
    return zone.nm
  end
  if type(zoneKey) == "string" and zoneKey:sub(1, 1) == "n" and #zoneKey > 1 then
    return zoneKey:sub(2)
  end
  return DASH
end

local function paintSessions(o, now)
  local journal, key = fish.Recorder.Journal(), fish.Recorder.CharKey()
  local list = journal and key and Store.Sessions(journal, key) or {}
  o.sessions = {}
  for i = #list, math.max(1, #list - SESSION_ROWS + 1), -1 do
    o.sessions[#o.sessions + 1] = list[i]
  end
  o.sessTable.count = #o.sessions
  local rows = o.sessTable.pool(#o.sessions)
  local price = Price.Fn(o.source)
  for i, session in ipairs(o.sessions) do
    local row = rows[i]
    local summary = Stats.Summary(session, price, now)
    local cells, goal = row.cells, session.goal
    cells.date:SetText(stamp(session.start))
    cells.place:SetText(placeName(journal, key, session.zone))
    cells.duration:SetText(T.Clock(summary.duration))
    cells.catches:SetText(tostring(summary.catches))
    cells.perHour:SetText(summary.perHour and string.format("%.1f", summary.perHour) or DASH)
    cells.value:SetText(summary.value > 0 and money(summary.value) or DASH)
    cells.goal:SetText(goal and (goal.done and L["fish.stats.sess.done"] or L["fish.stats.sess.open"]) or "")
    row.check.fgOn = goal ~= nil and goal.done == true
    row.check:SetShown(row.check.fgOn)
  end
  o.sessTable:SetShown(#o.sessions > 0)
  o.sessNote:SetShown(#o.sessions == 0)
  o.sessNote:SetText(L["fish.stats.sessions.none"])
end

-- Tab --------------------------------------------------------------------------------------------------------------

local current

local function paint(o)
  local g = game()
  local now = g.Epoch()
  local journal, key = fish.Recorder.Journal(), fish.Recorder.CharKey()
  local set = T.Figures(o.scope, journal, key, fish.Recorder.Session(), now)
  o.source = o.source or (fish.Controller.Options().valueSource == "ah" and "ah" or "vendor")
  o.sourceTabs:SetSelected(o.source)
  paintTiles(o, o.scope, set, now)
  paintGoals(o, now)
  paintTop(o, set)
  paintSessions(o, now)
end

local function build(host)
  local o = { host = host, scope = "session", goals = {}, top = {}, sessions = {}, topSort = { id = "total", desc = true } }
  local defs = {}
  for _, scope in ipairs(SCOPES) do
    defs[#defs + 1] = { id = scope, key = "fish.stats.scope." .. scope }
  end
  o.switch = W.Tabs(host, {
    tabs = defs,
    wrap = true,
    onSelect = function(id)
      o.scope = id
      o.Relayout()
    end,
  })
  o.switch:SetSelected(o.scope)
  o.tilesBlock = tilesBlock(host, o)
  o.goalsCard = goalsCard(host, o)
  o.topCard = topCard(host, o)
  o.sessionsCard = sessionsCard(host, o)
  local parts = { o.switch, o.tilesBlock, o.goalsCard, o.topCard, o.sessionsCard }

  function o.Layout(width)
    o.width = width
    o.switch:SetSelected(o.scope)
    paint(o)
    return K.StackLayout(host, parts, width, GAP)
  end

  function o.Relayout()
    if o.width then
      local before = host:GetHeight()
      if o.Layout(o.width) ~= before then
        Hub.Refresh()
      end
    end
  end

  -- The running session moves with the clock: one repaint per second while this scope is on screen.
  local waited = 0
  host:SetScript("OnUpdate", function(_, elapsed)
    waited = waited + elapsed
    if waited >= 1 then
      waited = 0
      if o.scope == "session" then
        o.Relayout()
      end
    end
  end)
  current = o
  return o
end

Hub.AddTab({ id = "stats", order = 40, build = build })

local function repaint()
  if current and current.host:IsVisible() and current.width then
    current.Relayout()
  end
end
FG.On("FG_FISHING_JOURNAL", repaint)
FG.On("FG_FISHING_CATCH", repaint)
FG.On("FG_FISHING_CHANGED", repaint)
FG.On("FG_LOCALE_CHANGED", repaint)
