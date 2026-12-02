-- Personal profession route on the route page: source and mode switches, the numbers of the plan, the
-- overview of the skill colors per step on one shared axis and the step cards. The plan comes from
-- ns.ProfessionPlan (game side), the geometry from ProfessionPlanLogic.lua.
local _, ns = ...
local W, L, Theme, K = ns.W, ns.L, ns.Theme, ns.PageKit
local PPL, DL, S, CL = ns.ProfessionPlanLogic, ns.ProfessionPlanDetailLogic, ns.ProfessionShop, ns.CostLogic

local V = {}
ns.ProfessionPlanView = V

local BAR_H, NUM_H, EDGE = 14, 14, 2
local KPI_MIN, KPI_H, KPI_GAP = 150, 54, 8
local OVER_ROW = 40
local HATCH_STEP, HATCH_MAX = 5, 48
local SIDE = 10
local CARD_GAP = 10
local ICON_FALLBACK = "Interface\\Icons\\INV_Misc_QuestionMark"

ns.AddLocale("enUS", {
  ["profplan.source.personal"] = "Your route",
  ["profplan.source.standard"] = "Standard route",
  ["profplan.mode.yellow"] = "Until yellow only",
  ["profplan.mode.cheapest"] = "Cheapest, green too",
  ["profplan.noscan"] = "Scan the auction house once for your own route.",
  ["profplan.nodata"] = "No recipe data for your own route.",
  ["profplan.unreachable"] = "From skill %d no recipe with a price. Scan the auction house or learn more recipes.",
  ["profplan.kpi.net"] = "Net after vendor sale",
  ["profplan.kpi.spent"] = "Spending",
  ["profplan.kpi.sell"] = "Vendor sale back",
  ["profplan.kpi.buffer"] = "Buffer for bad luck",
  ["profplan.meta.scan"] = "Last full scan %s ago, newer searches included",
  ["profplan.meta.overtime"] = "Overtime %d/5 included",
  ["profplan.meta.estimates"] = "Trainer price estimated (%d), exact at the next visit",
  ["profplan.age.min"] = "%d min",
  ["profplan.age.hour"] = "%d h",
  ["profplan.age.day"] = "%d d",
  ["profplan.colorsHeading"] = "Skill colors",
  ["profplan.stepsHeading"] = "Steps",
  ["profplan.legend"] = "%s, %s, %s, %s. Hatched: not learnable yet. Frame: crafted range.",
  ["profplan.band.orange"] = "orange",
  ["profplan.band.yellow"] = "yellow",
  ["profplan.band.green"] = "green",
  ["profplan.band.gray"] = "grey",
  ["profplan.craftRange"] = "Craft %d-%d, %dx",
  ["profplan.tip"] = "Craft from %d to %d. Learnable at %d, orange until %d, yellow until %d, green until %d, grey after that.",
  ["profplan.status.known"] = "Recipe learned",
  ["profplan.status.trainer"] = "Learn at the trainer",
  ["profplan.status.vendor"] = "Buy at the vendor",
  ["profplan.status.auction"] = "Buy at the auction house",
  ["profplan.status.owned"] = "Recipe in stock",
  ["profplan.status.alt"] = "Recipe in stock on another character",
  ["profplan.status.origin.quest"] = "quest reward",
  ["profplan.status.origin.reputation"] = "reputation reward",
  ["profplan.status.origin.drop"] = "drop",
  ["profplan.status.alts"] = "Known by: %s",
  ["profplan.status.holders"] = "Recipe item: %s",
  ["profplan.reagent.alt"] = "%d with %s",
  ["profplan.reagent.vendor"] = "%d from the vendor",
  ["profplan.reagent.auction"] = "%d from the auction house",
  ["profplan.reagent.produce"] = "%d crafted",
  ["profplan.estimated"] = "estimated",
  ["profplan.cost"] = "Materials %s per craft, %s per step",
  ["profplan.sellValue"] = "Vendor value %s per craft",
  ["profplan.attempts"] = "On average %d attempts, %d with bad luck",
  ["profplan.chipTip"] = "%d per craft, %s each",
  ["profplan.salesHeading"] = "Selling the finished pieces",
  ["profplan.sales.note"] = "Prices per piece. The auction price is the lowest one of the last scan, the net value is after the 5 % fee.",
  ["profplan.sales.item"] = "Piece",
  ["profplan.sales.count"] = "Count",
  ["profplan.sales.vendor"] = "Vendor",
  ["profplan.sales.ah"] = "Auction",
  ["profplan.sales.net"] = "After fee",
  ["profplan.sales.more"] = "%d more",
  ["profplan.sales.toAh"] = "Sell individually at the auction house: %s.",
  ["profplan.sales.toVendor"] = "Sell to the vendor: %s.",
  ["profplan.sales.allVendor"] = "Sell everything to the vendor.",
  ["profplan.sales.thin"] = "The market is thin. Many pieces at once push the price down, so the best case is rarely reached.",
  ["profplan.sales.vendorTotal"] = "Total at the vendor: %s",
  ["profplan.sales.bestTotal"] = "Best case with the auction house: %s",
  ["profplan.shopHeading"] = "Shopping list",
  ["profplan.shop.item"] = "Material",
  ["profplan.shop.need"] = "Need",
  ["profplan.shop.have"] = "Have",
  ["profplan.shop.buy"] = "Buy",
  ["profplan.shop.unit"] = "Each",
  ["profplan.shop.total"] = "Total",
  ["profplan.shop.sum"] = "Total to buy: %s",
  ["profplan.how.auction"] = "auction house",
  ["profplan.how.vendor"] = "vendor",
  ["profplan.take"] = "Use as shopping list",
  ["profplan.takeTip"] = "Puts the materials to buy on your shopping list.",
  ["profplan.take.title"] = "Replace shopping list entries",
  ["profplan.take.text"] = "%s: your own entries for this profession are replaced by %d positions of the route. Entries of other professions stay. The buffer for bad luck is not included in the amounts.",
  ["profplan.tool"] = "Tool: %s (%s)",
  ["profplan.tool.have"] = "owned",
  ["profplan.tool.buy"] = "buy",
  ["profplan.tool.produce"] = "craft",
  ["profplan.tool.above"] = "planned above",
})
ns.AddLocale("deDE", {
  ["profplan.source.personal"] = "Persönliche Route",
  ["profplan.source.standard"] = "Standard-Route",
  ["profplan.mode.yellow"] = "Nur bis Gelb",
  ["profplan.mode.cheapest"] = "Billigste Route, auch Grün",
  ["profplan.noscan"] = "Für deine persönliche Route einmal das Auktionshaus scannen.",
  ["profplan.nodata"] = "Keine Rezeptdaten für deine persönliche Route.",
  ["profplan.unreachable"] = "Ab Skill %d findet die Route kein Rezept mit Preis. Scanne das Auktionshaus oder lerne weitere Rezepte.",
  ["profplan.kpi.net"] = "Netto nach Händlerverkauf",
  ["profplan.kpi.spent"] = "Ausgaben",
  ["profplan.kpi.sell"] = "Händlerverkauf zurück",
  ["profplan.kpi.buffer"] = "Puffer für Pech",
  ["profplan.meta.scan"] = "Letzter Komplett-Scan vor %s, neuere Suchen eingerechnet",
  ["profplan.meta.overtime"] = "Überstunden machen %d/5 eingerechnet",
  ["profplan.meta.estimates"] = "Lehrerpreis geschätzt (%d), beim nächsten Besuch genau",
  ["profplan.age.min"] = "%d Min.",
  ["profplan.age.hour"] = "%d Std.",
  ["profplan.age.day"] = "%d Tg.",
  ["profplan.colorsHeading"] = "Farben im Überblick",
  ["profplan.stepsHeading"] = "Schritte",
  ["profplan.legend"] = "%s, %s, %s, %s. Schraffiert: noch nicht lernbar. Rahmen: hergestellter Bereich.",
  ["profplan.band.orange"] = "orange",
  ["profplan.band.yellow"] = "gelb",
  ["profplan.band.green"] = "grün",
  ["profplan.band.gray"] = "grau",
  ["profplan.craftRange"] = "Herstellen %d-%d, %dx",
  ["profplan.tip"] = "Herstellen von %d bis %d. Lernbar ab %d, orange bis %d, gelb bis %d, grün bis %d, danach grau.",
  ["profplan.status.known"] = "Rezept gelernt",
  ["profplan.status.trainer"] = "Beim Lehrer lernen",
  ["profplan.status.vendor"] = "Beim Händler kaufen",
  ["profplan.status.auction"] = "Im Auktionshaus kaufen",
  ["profplan.status.owned"] = "Rezept im Bestand",
  ["profplan.status.alt"] = "Rezept im Bestand eines anderen Charakters",
  ["profplan.status.origin.quest"] = "Questbelohnung",
  ["profplan.status.origin.reputation"] = "Ruf-Belohnung",
  ["profplan.status.origin.drop"] = "Beute",
  ["profplan.status.alts"] = "Gelernt bei: %s",
  ["profplan.status.holders"] = "Rezeptgegenstand: %s",
  ["profplan.reagent.alt"] = "%d bei %s",
  ["profplan.reagent.vendor"] = "%d vom Händler",
  ["profplan.reagent.auction"] = "%d vom Auktionshaus",
  ["profplan.reagent.produce"] = "%d selbst hergestellt",
  ["profplan.estimated"] = "geschätzt",
  ["profplan.cost"] = "Material %s pro Herstellung, %s pro Schritt",
  ["profplan.sellValue"] = "Händlerwert %s pro Herstellung",
  ["profplan.attempts"] = "Im Schnitt %d Versuche, im Pechfall %d",
  ["profplan.chipTip"] = "%d pro Herstellung, %s pro Stück",
  ["profplan.salesHeading"] = "Verkauf der fertigen Teile",
  ["profplan.sales.note"] = "Preise pro Stück. Der Auktionspreis ist der niedrigste des letzten Scans, der Nettowert gilt nach 5 % Gebühr.",
  ["profplan.sales.item"] = "Teil",
  ["profplan.sales.count"] = "Anzahl",
  ["profplan.sales.vendor"] = "Händler",
  ["profplan.sales.ah"] = "Auktion",
  ["profplan.sales.net"] = "Nach Gebühr",
  ["profplan.sales.more"] = "%d weitere",
  ["profplan.sales.toAh"] = "Einzeln ins Auktionshaus: %s.",
  ["profplan.sales.toVendor"] = "An den Händler: %s.",
  ["profplan.sales.allVendor"] = "Alles an den Händler.",
  ["profplan.sales.thin"] = "Der Markt ist dünn. Viele Teile auf einmal drücken den Preis, der Bestfall wird selten erreicht.",
  ["profplan.sales.vendorTotal"] = "Summe Händler: %s",
  ["profplan.sales.bestTotal"] = "Bestfall mit Auktionshaus: %s",
  ["profplan.shopHeading"] = "Einkaufsliste",
  ["profplan.shop.item"] = "Material",
  ["profplan.shop.need"] = "Bedarf",
  ["profplan.shop.have"] = "Bestand",
  ["profplan.shop.buy"] = "Kaufen",
  ["profplan.shop.unit"] = "Je Stück",
  ["profplan.shop.total"] = "Summe",
  ["profplan.shop.sum"] = "Zu kaufen insgesamt: %s",
  ["profplan.how.auction"] = "Auktionshaus",
  ["profplan.how.vendor"] = "Händler",
  ["profplan.take"] = "Als Einkaufsliste übernehmen",
  ["profplan.takeTip"] = "Legt die Materialien zum Kaufen auf deine Einkaufsliste.",
  ["profplan.take.title"] = "Einträge der Einkaufsliste ersetzen",
  ["profplan.take.text"] = "%s: Deine eigenen Einträge für diesen Beruf werden durch %d Positionen der Route ersetzt. Einträge anderer Berufe bleiben. Der Puffer für Pech steckt nicht in den Mengen.",
  ["profplan.tool"] = "Werkzeug: %s (%s)",
  ["profplan.tool.have"] = "vorhanden",
  ["profplan.tool.buy"] = "kaufen",
  ["profplan.tool.produce"] = "herstellen",
  ["profplan.tool.above"] = "oben eingeplant",
})

local function money(copper)
  return CL.Format(copper) or "0"
end

local function bandColor(kind)
  return kind == "locked" and "surface3" or Theme.difficulty[kind == "grey" and "gray" or kind]
end

-- Age of the scan as a short text ("5 min", "3 h", "2 d").
function V.AgeText(seconds)
  local minutes = math.max(1, math.floor((seconds or 0) / 60))
  if minutes < 60 then
    return string.format(L["profplan.age.min"], minutes)
  end
  if minutes < 1440 then
    return string.format(L["profplan.age.hour"], math.floor(minutes / 60))
  end
  return string.format(L["profplan.age.day"], math.floor(minutes / 1440))
end

local function now()
  local get = rawget(_G, "time")
  return type(get) == "function" and get() or os.time()
end

-- Timeline ------------------------------------------------------------------------------------------

-- Bar of one step on the shared axis: colored bands, a hatched area before the learnable point and a frame
-- around the crafted range. `numbers` puts the range above the frame.
local function newTimeline(parent, numbers)
  local t = CreateFrame("Frame", nil, parent)
  t.numbers = numbers
  t.segs, t.hatch, t.edges, t.live = {}, {}, {}, {}
  for i = 1, 4 do
    t.edges[i] = t:CreateTexture(nil, "OVERLAY")
  end
  if numbers then
    t.num = W.Text(t, { role = "micro", color = "text" })
  end
  t.top = numbers and NUM_H or 0
  t.fgHeight = t.top + BAR_H + EDGE * 2

  function t:Set(step, from, to)
    self.step, self.from, self.to = step, from, to
    if self.num then
      self.num:SetText(string.format("%d-%d", step.from, step.to))
    end
  end

  function t:Paint()
    for _, seg in ipairs(self.live) do
      seg.tex:SetColorTexture(Theme.color(bandColor(seg.kind)))
    end
    for _, tex in ipairs(self.hatch) do
      tex:SetColorTexture(Theme.color("textMuted", 0.8))
    end
    for _, tex in ipairs(self.edges) do
      tex:SetColorTexture(Theme.color("text"))
    end
  end

  function t:Layout(width)
    self:SetSize(width, self.fgHeight)
    local segs, frame = PPL.Timeline(self.step, self.from, self.to)
    local y = -(self.top + EDGE)
    for i = 1, math.max(#segs, #self.segs) do
      local tex = self.segs[i]
      if not tex then
        tex = self:CreateTexture(nil, "ARTWORK")
        self.segs[i] = tex
      end
      local seg = segs[i]
      tex:SetShown(seg ~= nil)
      if seg then
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", self, "TOPLEFT", math.floor(seg.x0 * width), y)
        tex:SetSize(math.max(1, math.ceil((seg.x1 - seg.x0) * width)), BAR_H)
      end
      self.live[i] = seg and { tex = tex, kind = seg.kind } or nil
    end
    -- Thin vertical lines over the locked area, so the state does not rest on color.
    local lines = 0
    local locked = segs[1] and segs[1].kind == "locked" and segs[1] or nil
    if locked then
      local x0, w = locked.x0 * width, (locked.x1 - locked.x0) * width
      local step = math.max(HATCH_STEP, w / HATCH_MAX)
      for x = 0, w - 1, step do
        lines = lines + 1
        local tex = self.hatch[lines]
        if not tex then
          tex = self:CreateTexture(nil, "ARTWORK", nil, 1)
          self.hatch[lines] = tex
        end
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", self, "TOPLEFT", math.floor(x0 + x), y)
        tex:SetSize(1, BAR_H)
        tex:Show()
      end
    end
    for i = lines + 1, #self.hatch do
      self.hatch[i]:Hide()
    end
    local e = self.edges
    if frame then
      local x0 = math.floor(frame.x0 * width)
      local fw = math.max(EDGE * 2 + 1, math.ceil((frame.x1 - frame.x0) * width))
      x0 = math.min(x0, math.max(0, width - fw))
      local top, h = self.top, BAR_H + EDGE * 2
      local spec = {
        { x0, -top, fw, EDGE },
        { x0, -(top + h - EDGE), fw, EDGE },
        { x0, -top, EDGE, h },
        { x0 + fw - EDGE, -top, EDGE, h },
      }
      for i, s in ipairs(spec) do
        e[i]:ClearAllPoints()
        e[i]:SetPoint("TOPLEFT", self, "TOPLEFT", s[1], s[2])
        e[i]:SetSize(s[3], s[4])
        e[i]:Show()
      end
      if self.num then
        local sw = self.num:GetStringWidth() or 0
        self.num:SetWidth(math.ceil(sw) + 2)
        self.num:ClearAllPoints()
        self.num:SetPoint("TOPLEFT", self, "TOPLEFT", math.max(0, math.min(x0 + fw / 2 - sw / 2, width - sw - 2)), 0)
        self.num:Show()
      end
    else
      for i = 1, 4 do
        e[i]:Hide()
      end
      if self.num then
        self.num:Hide()
      end
    end
    self:Paint()
  end

  ns.Bind(t, function()
    t:Paint()
  end)
  return t
end

local function tipText(step)
  local b = step.bands
  return string.format(L["profplan.tip"], step.from, step.to, b.learn, b.yellow, b.green, b.grey)
end

local function stepName(step)
  return ns.T(step.name) or tostring(step.spell)
end

local function showTip(row)
  if row.step then
    ns.ShowTooltip(row, stepName(row.step), tipText(row.step))
  end
end

-- Overview rows ---------------------------------------------------------------------------------------

-- Width of the name column of the overview, the timelines and the axis start behind it.
local function leftWidth(width)
  return math.max(140, math.min(320, math.floor(width * 0.45)))
end

local function newOverviewRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row:EnableMouse(true)
  row.name = W.Text(row, { role = "ui", wrap = true })
  row.sub = W.Text(row, { role = "micro", color = "textSecondary", wrap = true })
  row.line = newTimeline(row, true)
  row:SetScript("OnEnter", showTip)
  row:SetScript("OnLeave", ns.HideTooltip)
  function row:fgLayout(width)
    local leftW = leftWidth(width)
    self.name:ClearAllPoints()
    self.name:SetPoint("TOPLEFT", 0, -2)
    self.name:SetWidth(leftW - 8)
    local y = -2 - math.max(self.name:GetStringHeight() or 0, 14) - 2
    self.sub:ClearAllPoints()
    self.sub:SetPoint("TOPLEFT", 0, y)
    self.sub:SetWidth(leftW - 8)
    y = y - math.max(self.sub:GetStringHeight() or 0, 12) - 4
    self.line:ClearAllPoints()
    self.line:SetPoint("TOPLEFT", leftW, 0)
    self.line:Layout(math.max(40, width - leftW))
    return math.max(OVER_ROW, -y)
  end
  return row
end

local function paintOverviewRow(row, item)
  local step = item.step
  row.step = step
  row.name:SetText(stepName(step))
  row.sub:SetText(string.format(L["profplan.craftRange"], step.from, step.to, math.ceil(step.crafts - 1e-9)))
  row.line:Set(step, item.from, item.to)
end

-- Axis labels under the last row, the shared scale of every timeline.
local function newAxis(parent)
  local axis = CreateFrame("Frame", nil, parent)
  axis.labels = {}
  function axis:fgLayout(width, leftW)
    local span = (self.to or 0) - (self.from or 0)
    local inner = math.max(40, width - leftW)
    local every = 10
    if span > 0 then
      while inner / (span / every) < 30 do
        every = every * 2
      end
    end
    local ticks = span > 0 and PPL.Ticks(self.from, self.to, every) or {}
    for i = 1, math.max(#ticks, #self.labels) do
      local fs = self.labels[i]
      if not fs then
        fs = W.Text(self, { role = "micro", color = "textMuted" })
        self.labels[i] = fs
      end
      local v = ticks[i]
      fs:SetShown(v ~= nil)
      if v then
        fs:SetText(tostring(v))
        local w = math.ceil(fs:GetStringWidth() or 0) + 2
        fs:SetWidth(w)
        fs:ClearAllPoints()
        local x = leftW + (v - self.from) / span * inner - w / 2
        fs:SetPoint("TOPLEFT", self, "TOPLEFT", math.max(0, math.min(x, width - w)), 0)
      end
    end
    return 16
  end
  return axis
end

-- Step cards ------------------------------------------------------------------------------------------

local ICON = 26
local NOTE_SEP = "  ·  "

-- Text color of the recipe status; the words carry the meaning, the color only supports them.
local STATUS_COLOR = {
  known = Theme.status.ok,
  trainer = "accent2",
  vendor = Theme.status.warn,
  auction = "textSecondary",
  owned = Theme.status.info,
  alt = Theme.status.info,
}

-- Square icon with a hover tooltip; the owner sets `show` per paint.
local function newIcon(parent)
  local b = CreateFrame("Frame", nil, parent)
  b:EnableMouse(true)
  b:SetSize(ICON, ICON)
  b.tex = b:CreateTexture(nil, "ARTWORK")
  b.tex:SetAllPoints()
  b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local function show(self)
    if self.show then
      self.show(self)
    end
  end
  b:SetScript("OnEnter", show)
  b:SetScript("OnLeave", ns.HideTooltip)
  ns.Focus.register(b, show)
  return b
end

-- One FontString per line, stacked by measured height: text joined with line breaks is measured wrong by the client
-- and the lines would overlap. make(parent) creates the FontString of a line.
local function newLines(parent, make)
  local box = CreateFrame("Frame", nil, parent)
  box.lines, box.shown = {}, 0
  function box:SetLines(list)
    for i, text in ipairs(list) do
      local fs = self.lines[i]
      if not fs then
        fs = make(self)
        self.lines[i] = fs
      end
      fs:SetText(text)
      fs:Show()
    end
    for i = #list + 1, #self.lines do
      self.lines[i]:Hide()
    end
    self.shown = #list
    self:SetShown(#list > 0)
  end
  function box:fgGridLayout(width)
    local y = 0
    for i = 1, self.shown do
      local fs = self.lines[i]
      fs:SetWidth(width)
      fs:ClearAllPoints()
      fs:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
      y = y + math.max(fs:GetStringHeight() or 0, 12) + 4
    end
    local h = math.max(1, y - 4)
    self:SetHeight(h)
    return h
  end
  return box
end

local function metaLine(parent)
  return W.Meta(parent, { wrap = true })
end

local function newPlanStep(parent)
  local row = W.Panel(parent, {})
  row.recipeIcon = newIcon(row)
  row.itemIcon = newIcon(row)
  row.name = W.Text(row, { role = "ui", wrap = true })
  row.range = W.Text(row, { role = "ui", family = "heading", color = "accent2" })
  row.status = W.Text(row, { role = "ui", wrap = true })
  row.note = W.Meta(row, { color = Theme.status.info, wrap = true })
  row.line = newTimeline(row, false)
  row.line:EnableMouse(true)
  row.line:SetScript("OnEnter", showTip)
  row.line:SetScript("OnLeave", ns.HideTooltip)
  row.chips = K.ChipRow(row)
  row.info = newLines(row, function(box)
    return W.Text(box, { role = "micro", color = "textMuted", wrap = true })
  end)
  function row:fgLayout(width)
    local textW = math.max(40, width - SIDE * 2)
    local y, x = -SIDE, SIDE
    self.recipeIcon:ClearAllPoints()
    self.recipeIcon:SetPoint("TOPLEFT", x, y)
    x = x + ICON + 4
    if self.itemIcon:IsShown() then
      self.itemIcon:ClearAllPoints()
      self.itemIcon:SetPoint("TOPLEFT", x, y)
      x = x + ICON + 4
    end
    x = x + 4
    local rangeW = math.ceil(self.range:GetStringWidth() or 0) + 2
    local rangeH = math.max(self.range:GetStringHeight() or 0, 14)
    self.range:SetWidth(rangeW)
    self.range:ClearAllPoints()
    self.range:SetPoint("TOPRIGHT", self, "TOPRIGHT", -SIDE, y - math.floor(math.max(0, ICON - rangeH) / 2))
    self.name:SetWidth(math.max(40, width - x - SIDE - rangeW - 8))
    local nameH = math.max(self.name:GetStringHeight() or 0, 14)
    self.name:ClearAllPoints()
    self.name:SetPoint("TOPLEFT", x, y - math.floor(math.max(0, ICON - nameH) / 2))
    y = y - math.max(ICON, nameH) - 8
    for _, fs in ipairs({ self.status, self.note }) do
      fs:SetWidth(textW)
      fs:ClearAllPoints()
      fs:SetPoint("TOPLEFT", SIDE, y)
      if (fs:GetText() or "") ~= "" then
        y = y - (fs:GetStringHeight() or 0) - 4
      end
    end
    y = y - 4
    self.line:ClearAllPoints()
    self.line:SetPoint("TOPLEFT", SIDE, y)
    self.line:Layout(textW)
    y = y - self.line.fgHeight - 8
    local chipsH = self.chips:Layout(textW)
    self.chips:ClearAllPoints()
    self.chips:SetPoint("TOPLEFT", SIDE, y)
    self.chips:SetWidth(textW)
    y = y - chipsH - (chipsH > 0 and 6 or 0)
    local infoH = self.info.shown > 0 and self.info:fgGridLayout(textW) or 0
    self.info:ClearAllPoints()
    self.info:SetPoint("TOPLEFT", SIDE, y)
    self.info:SetWidth(textW)
    y = y - infoH
    return -y + SIDE
  end
  return row
end

-- "Bags, Bank, Twink" for the places a recipe item lies in: own areas by name, other characters by their name.
local function holderText(holders)
  local parts, seen = {}, {}
  for _, h in ipairs(holders) do
    local label = h.label or (h.char and not h.current and h.char) or L["inv.part." .. h.area]
    if not seen[label] then
      seen[label] = true
      parts[#parts + 1] = label
    end
  end
  return table.concat(parts, ", ")
end

-- The status line of the recipe: what to do (learn, buy) with the details that are known.
local function statusText(st)
  local head = st.kind and L["profplan.status." .. st.kind]
  if not head then
    return ""
  end
  local detail = {}
  if (st.kind == "trainer" or st.kind == "vendor" or st.kind == "auction") and st.price > 0 then
    local price = money(st.price)
    detail[#detail + 1] = st.estimate and (price .. " (" .. L["profplan.estimated"] .. ")") or price
  end
  if st.npcName then
    detail[#detail + 1] = st.zone and (st.npcName .. " (" .. st.zone .. ")") or st.npcName
  end
  if st.origin then
    detail[#detail + 1] = L["profplan.status.origin." .. st.origin]
  end
  if st.kind == "owned" or st.kind == "alt" then
    detail[#detail + 1] = holderText(st.holders)
  end
  detail = table.concat(detail, ", ")
  return detail ~= "" and (head .. ": " .. detail) or head
end

-- Extra facts under the status: other characters that know the recipe, recipe items lying elsewhere.
local function noteTexts(st)
  local out = {}
  if #st.alts > 0 then
    out[#out + 1] = string.format(L["profplan.status.alts"], table.concat(st.alts, ", "))
  end
  if st.kind ~= "owned" and st.kind ~= "alt" and #st.holders > 0 then
    out[#out + 1] = string.format(L["profplan.status.holders"], holderText(st.holders))
  end
  return out
end

-- Short where-text of a reagent: stock per place, then what is still missing and how it is obtained.
local function reagentMeta(info)
  local parts = { info.need .. "x" }
  local places = {}
  for _, p in ipairs(info.places) do
    if p.kind == "alt" then
      places[#places + 1] = string.format(L["profplan.reagent.alt"], p.count, p.char)
    else
      places[#places + 1] = string.format("%d %s", p.count, p.label or L["inv.part." .. p.kind])
    end
  end
  if #places > 0 then
    parts[#parts + 1] = table.concat(places, ", ")
  end
  local key = info.how and L["profplan.reagent." .. info.how]
  if not info.covered and key then
    parts[#parts + 1] = string.format(key, info.need - info.have)
  end
  return table.concat(parts, NOTE_SEP)
end

-- One line per tool the step needs: item name, then owned, bought or crafted with its cost on the first step
-- that needs it; later steps only point upward.
local function toolLines(step, first)
  local out = {}
  for _, t in ipairs(step.tools or {}) do
    local state = DL.ToolState(t, first and first[t.id])
    local word = L["profplan.tool." .. state]
    if state ~= "have" and state ~= "above" and (t.cost or 0) > 0 then
      word = word .. ", " .. money(t.cost)
    end
    out[#out + 1] = string.format(L["profplan.tool"], ns.ItemInfo.name(t.id, nil, "item:" .. tostring(t.id)), word)
  end
  return out
end

local function firstPattern(step)
  for _, id in ipairs(step.recipe and step.recipe.pat or {}) do
    if id then
      return id
    end
  end
end

local function setIcon(button, itemId, spellId)
  local icon = itemId and S.ItemIcon(itemId) or nil
  button.tex:SetTexture(icon or (spellId and S.SpellIcon(spellId)) or ICON_FALLBACK)
end

local function paintPlanStep(row, item)
  local step, ctx = item.step, item.ctx
  row.fgGap = item.gap
  local n = math.ceil(step.crafts - 1e-9)
  row.step = step
  -- The name call asks the client for item data that is not cached; the page repaints on its arrival.
  if step.item then
    ns.ItemInfo.name(step.item, nil, "item:" .. tostring(step.item))
  end
  row.name:SetText(ns.ItemInfo.ColorName(stepName(step), step.item and ns.ItemInfo.quality(step.item) or nil))
  row.range:SetText(string.format(L["profplan.craftRange"], step.from, step.to, n))

  local st = DL.Status(step, ctx)
  local text, notes = statusText(st), noteTexts(st)
  local color = STATUS_COLOR[st.kind] or "textSecondary"
  row.status:SetText(text)
  W.SetColor(row.status, color)
  row.note:SetText(table.concat(notes, NOTE_SEP))
  local pattern = firstPattern(step)
  if pattern then
    ns.ItemInfo.name(pattern, nil, "item:" .. tostring(pattern))
  end
  setIcon(row.recipeIcon, pattern, step.spell)
  local lines = { { text = text, color = color } }
  for _, note in ipairs(notes) do
    lines[#lines + 1] = { text = note, color = Theme.status.info }
  end
  row.recipeIcon.show = function(button)
    if pattern then
      S.ShowItemTooltip(button, pattern, lines)
    else
      ns.W.Tooltip.Show(button, { spell = step.spell, title = stepName(step), lines = lines })
    end
  end
  row.itemIcon:SetShown(step.item ~= nil)
  if step.item then
    setIcon(row.itemIcon, step.item)
    row.itemIcon.show = function(button)
      S.ShowItemTooltip(button, step.item)
    end
  end
  row.line:Set(step, item.from, item.to)

  local chips = {}
  for _, m in ipairs(step.mats or {}) do
    chips[#chips + 1] = {
      icon = S.ItemIcon(m.id) or ICON_FALLBACK,
      name = ns.ItemInfo.ColorName(ns.ItemInfo.name(m.id, nil, "item:" .. tostring(m.id)), ns.ItemInfo.quality(m.id)),
      meta = reagentMeta(DL.Reagent(m, n, ctx and ctx.stockRows and ctx.stockRows(m.id))),
      tip = string.format(L["profplan.chipTip"], m.qty, money(m.unit)),
      itemId = m.id,
    }
  end
  row.chips:SetChips(chips)
  local info = {
    string.format(L["profplan.cost"], money(step.unit), money(step.unit * step.crafts)),
  }
  if (step.sell or 0) > 0 then
    info[#info + 1] = string.format(L["profplan.sellValue"], money(step.sell))
  end
  info[#info + 1] = string.format(L["profplan.attempts"], n, math.ceil(step.p99 or step.crafts))
  for _, line in ipairs(toolLines(step, item.toolFirst)) do
    info[#info + 1] = line
  end
  row.info:SetLines(info)
end

-- Numbers ---------------------------------------------------------------------------------------------

local function newKpi(parent)
  local kpi = CreateFrame("Frame", nil, parent)
  kpi.tiles = {}
  for i, key in ipairs({ "net", "spent", "sell", "buffer" }) do
    local tile = CreateFrame("Frame", nil, kpi)
    W.Fill(tile, "surface2")
    W.Border(tile, "accentDim", 0.7)
    tile.label = W.Meta(tile, { key = "profplan.kpi." .. key })
    tile.label:SetPoint("TOPLEFT", 8, -7)
    tile.value = W.Text(tile, { role = "h3", family = "heading", color = key == "net" and "accent2" or "text" })
    tile.value:SetPoint("TOPLEFT", 8, -26)
    kpi.tiles[i] = tile
  end
  function kpi:fgGridLayout(width)
    local cols = math.max(1, math.min(4, math.floor((width + KPI_GAP) / (KPI_MIN + KPI_GAP))))
    local w = (width - KPI_GAP * (cols - 1)) / cols
    local height = K.scaledHeight and K.scaledHeight(KPI_H) or KPI_H
    for i, tile in ipairs(self.tiles) do
      local col, line = (i - 1) % cols, math.floor((i - 1) / cols)
      tile:ClearAllPoints()
      tile:SetPoint("TOPLEFT", self, "TOPLEFT", col * (w + KPI_GAP), -line * (height + KPI_GAP))
      tile:SetSize(w, height)
      tile.label:SetWidth(math.max(20, w - 16))
      tile.value:SetWidth(math.max(20, w - 16))
    end
    local lines = math.ceil(#self.tiles / cols)
    local h = lines * height + (lines - 1) * KPI_GAP
    self:SetHeight(h)
    return h
  end
  return kpi
end

-- Tables ----------------------------------------------------------------------------------------------

local COL_GAP = 8

-- Row of a compact table: item = { cells = { text, ... }, widths = { [column] = width }, header }. The first
-- column takes the width the others leave and wraps.
local function newTableRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row.cells = {}
  function row:fgLayout(width)
    local item = self.item
    local n, fixed = #item.cells, 0
    for i = 2, n do
      fixed = fixed + item.widths[i] + COL_GAP
    end
    local first = math.max(80, width - fixed)
    local x, h = 0, 0
    for i = 1, math.max(n, #self.cells) do
      local cell = self.cells[i]
      if not cell then
        cell = W.Text(self, { role = "small", wrap = i == 1, justify = i == 1 and "LEFT" or "RIGHT" })
        self.cells[i] = cell
      end
      cell:SetShown(i <= n)
      if i <= n then
        local w = i == 1 and first or item.widths[i]
        cell.fgColor = item.header and "textMuted" or "text"
        cell:SetTextColor(Theme.color(cell.fgColor))
        cell:SetText(item.cells[i])
        cell:SetWidth(w)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", self, "TOPLEFT", x, -2)
        h = math.max(h, math.ceil(cell:GetStringHeight() or 0))
        x = x + w + COL_GAP
      end
    end
    return h + 6
  end
  return row
end

local function paintTableRow(row, item)
  row.item = item
end

local function itemLabel(id, name)
  return name and ns.T(name) or ns.ItemInfo.name(id, nil, "item:" .. tostring(id))
end

local MAX_NAMES = 8

local function nameList(rows)
  local names = {}
  for i, r in ipairs(rows) do
    if i > MAX_NAMES then
      names[#names + 1] = string.format(L["profplan.sales.more"], #rows - MAX_NAMES)
      break
    end
    names[#names + 1] = itemLabel(r.item, r.name)
  end
  return table.concat(names, ", ")
end

local function salesItems(sales)
  local widths = { false, 48, 92, 92, 92 }
  local items = {
    {
      header = true,
      widths = widths,
      cells = {
        L["profplan.sales.item"],
        L["profplan.sales.count"],
        L["profplan.sales.vendor"],
        L["profplan.sales.ah"],
        L["profplan.sales.net"],
      },
    },
  }
  for _, r in ipairs(sales.rows) do
    items[#items + 1] = {
      widths = widths,
      cells = {
        itemLabel(r.item, r.name),
        tostring(r.count),
        money(math.floor(r.vendor)),
        r.ah and money(r.ah) or "-",
        r.net and money(math.floor(r.net)) or "-",
      },
    }
  end
  return items
end

local function salesAdvice(sales)
  local lines = {}
  if #sales.toAh == 0 then
    lines[1] = L["profplan.sales.allVendor"]
  else
    lines[1] = string.format(L["profplan.sales.toAh"], nameList(sales.toAh))
    if #sales.toVendor > 0 then
      lines[2] = string.format(L["profplan.sales.toVendor"], nameList(sales.toVendor))
    end
  end
  lines[#lines + 1] = L["profplan.sales.thin"]
  return lines
end

-- Shopping lines that are still to buy or already owned, never the intermediates the plan crafts itself.
local function shopLines(result)
  local out = {}
  for _, line in ipairs(result.shopping or {}) do
    if line.how ~= "produce" then
      out[#out + 1] = line
    end
  end
  return out
end

local function shopItems(lines)
  local widths = { false, 48, 48, 48, 92, 92 }
  local items = {
    {
      header = true,
      widths = widths,
      cells = {
        L["profplan.shop.item"],
        L["profplan.shop.need"],
        L["profplan.shop.have"],
        L["profplan.shop.buy"],
        L["profplan.shop.unit"],
        L["profplan.shop.total"],
      },
    },
  }
  local sum = 0
  for _, line in ipairs(lines) do
    local name = ns.ItemInfo.name(line.item, nil, "item:" .. tostring(line.item))
    local how = line.how and L["profplan.how." .. line.how]
    items[#items + 1] = {
      widths = widths,
      cells = {
        how and (name .. " (" .. how .. ")") or name,
        tostring(line.need),
        tostring(line.have),
        tostring(line.buy),
        money(math.floor(line.unit or 0)),
        money(math.floor(line.total or 0)),
      },
    }
    sum = sum + (line.total or 0)
  end
  return items, sum
end

-- Own list entries for the lines still to buy.
local function takeEntries(lines, slug)
  local entries = {}
  for _, line in ipairs(lines) do
    if line.buy > 0 then
      entries[#entries + 1] = { { id = line.item, slug = slug }, line.buy }
    end
  end
  return entries
end

V.TakeEntries = takeEntries

-- Asks, then replaces the own entries of this profession on the shopping list of the character.
local function takeOver(slug, entries)
  local List = ns.ProfessionList
  if not List then
    return
  end
  local name = ns.ProfessionRouteLogic.Name(slug)
  ns.Dialogs.Confirm("profplan.take.title", "profplan.take.text", function()
    local count, status = List.ReplaceOwn(slug, entries)
    ns.Notify(string.format(L["proflist.routeAdded"], name, count), "success")
    if status == "limit" then
      ns.Notify(string.format(L["proflist.limit"], ns.ProfessionListLogic.MAX_ITEMS), "warning")
    end
    if ns.ProfessionShopWindow then
      ns.ProfessionShopWindow.Open()
    end
  end, nil, { text = string.format(L["profplan.take.text"], name, #entries) })
end

-- Page part -------------------------------------------------------------------------------------------

-- Adds the switches, the hint, the numbers, the overview and the step cards to the page stack. Returns the
-- object whose :Update(slug) is called by every page refresh: it returns true while the personal route
-- fills the page instead of the standard route.
function V.Build(view, onChange)
  local s = view.stack
  local plan = { standard = false }

  local bar = CreateFrame("Frame", nil, view.content)
  plan.source = W.Tabs(bar, {
    tabs = {
      { id = "personal", key = "profplan.source.personal" },
      { id = "standard", key = "profplan.source.standard" },
    },
    onSelect = function(id)
      plan.standard = id == "standard"
      onChange()
    end,
  })
  plan.mode = W.Tabs(bar, {
    tabs = { { id = "yellow", key = "profplan.mode.yellow" }, { id = "cheapest", key = "profplan.mode.cheapest" } },
    onSelect = function(id)
      S.SetOption("planMode", id)
    end,
  })
  function bar.fgGridLayout(frame, width)
    local x, y = 0, 0
    for _, tabs in ipairs({ plan.source, plan.mode }) do
      local w = 0
      for _, b in pairs(tabs.buttons) do
        w = w + b:GetWidth() + 4
      end
      if tabs:IsShown() then
        if x > 0 and x + w > width then
          x, y = 0, y + 32
        end
        tabs:ClearAllPoints()
        tabs:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
        tabs:SetWidth(w)
        x = x + w + 12
      end
    end
    local h = y + 28
    frame:SetHeight(h)
    return h
  end
  s:Add(bar, { gap = 8 })

  plan.hint = ns.AddParagraph(view, nil, { role = "ui", color = "warning", gap = 8 })
  plan.kpi = newKpi(view.content)
  s:Add(plan.kpi, { gap = 8 })
  plan.meta = newLines(view.content, metaLine)
  s:Add(plan.meta, { gap = 12 })
  plan.colorsHead = ns.AddHeading(view, "profplan.colorsHeading")
  plan.legend = ns.AddParagraph(view, nil, { role = "small", gap = 8 })
  plan.overview = K.RowPool(view.content, newOverviewRow)
  s:Add(plan.overview, { gap = 0 })
  plan.axis = newAxis(view.content)
  s:Add(plan.axis, { gap = 12 })
  plan.stepsHead = ns.AddHeading(view, "profplan.stepsHeading")
  plan.steps = K.RowPool(view.content, newPlanStep)
  s:Add(plan.steps, { gap = 12 })

  plan.salesHead = ns.AddHeading(view, "profplan.salesHeading")
  plan.salesNote = ns.AddParagraph(view, "profplan.sales.note", { role = "small", gap = 8 })
  plan.sales = K.RowPool(view.content, newTableRow)
  s:Add(plan.sales, { gap = 8 })
  plan.advice = newLines(view.content, function(box)
    return W.Text(box, { role = "small", color = "textSecondary", wrap = true })
  end)
  s:Add(plan.advice, { gap = 8 })
  plan.totals = newLines(view.content, function(box)
    return W.Text(box, { role = "ui", color = "textSecondary", wrap = true })
  end)
  s:Add(plan.totals, { gap = 12 })

  plan.shopHead = ns.AddHeading(view, "profplan.shopHeading")
  plan.shop = K.RowPool(view.content, newTableRow)
  s:Add(plan.shop, { gap = 8 })
  plan.shopSum = ns.AddParagraph(view, nil, { role = "ui", gap = 8 })
  plan.takeBox = CreateFrame("Frame", nil, view.content)
  plan.take = W.Button(plan.takeBox, {
    key = "profplan.take",
    variant = "primary",
    width = 260,
    tooltip = "profplan.take",
    tooltipText = "profplan.takeTip",
    onClick = function()
      if plan.entries and #plan.entries > 0 then
        takeOver(plan.slug, plan.entries)
      end
    end,
  })
  plan.take:SetPoint("TOPLEFT", 0, 0)
  function plan.takeBox.fgGridLayout(frame)
    frame:SetHeight(28)
    return 28
  end
  s:Add(plan.takeBox, { gap = 8 })

  local parts = {
    plan.kpi,
    plan.meta,
    plan.colorsHead,
    plan.legend,
    plan.overview,
    plan.axis,
    plan.stepsHead,
    plan.steps,
    plan.salesHead,
    plan.salesNote,
    plan.sales,
    plan.advice,
    plan.totals,
    plan.shopHead,
    plan.shop,
    plan.shopSum,
    plan.takeBox,
  }

  local function showPlan(on)
    for _, p in ipairs(parts) do
      p:SetShown(on)
    end
  end

  local function bandLegend()
    local names = {}
    for i, key in ipairs({ "orange", "yellow", "green", "gray" }) do
      names[i] = Theme.hexText(Theme.difficulty[key], L["profplan.band." .. key])
    end
    return string.format(L["profplan.legend"], names[1], names[2], names[3], names[4])
  end

  local function paintMeta(result)
    local meta, lines = result.meta or {}, {}
    if (meta.scanAt or 0) > 0 then
      lines[#lines + 1] = string.format(L["profplan.meta.scan"], V.AgeText(now() - meta.scanAt))
    end
    if (meta.bonusRank or 0) > 0 then
      lines[#lines + 1] = string.format(L["profplan.meta.overtime"], meta.bonusRank)
    end
    if (meta.estimates or 0) > 0 then
      lines[#lines + 1] = string.format(L["profplan.meta.estimates"], meta.estimates)
    end
    plan.meta:SetLines(lines)
  end

  local function paintSales(result)
    local PP = ns.ProfessionPlan
    local sales = PPL.Sales(result.steps, PP and PP.FreshMin, PP and PP.Yield)
    plan.sales:Sync(salesItems(sales), paintTableRow)
    plan.advice:SetLines(salesAdvice(sales))
    plan.totals:SetLines({
      string.format(L["profplan.sales.vendorTotal"], money(math.floor(sales.vendorTotal))),
      string.format(L["profplan.sales.bestTotal"], money(math.floor(sales.best))),
    })
  end

  local function paintShop(result, slug)
    local lines = shopLines(result)
    local items, sum = shopItems(lines)
    plan.shop:Sync(items, paintTableRow)
    plan.shopSum:SetText(string.format(L["profplan.shop.sum"], money(math.floor(sum))))
    plan.slug, plan.entries = slug, takeEntries(lines, slug)
    plan.take:SetShown(#plan.entries > 0)
  end

  local function paintPlan(result, slug)
    local steps, t = result.steps, result.totals
    local from, to = steps[1].from, steps[#steps].to
    plan.kpi.tiles[1].value:SetText(money(t.net))
    plan.kpi.tiles[2].value:SetText(money(t.gross + t.fixed + (t.tools or 0)))
    plan.kpi.tiles[3].value:SetText(money(t.sell))
    plan.kpi.tiles[4].value:SetText(money(PPL.Buffer(steps)))
    paintMeta(result)
    plan.legend:SetText(bandLegend())
    local items = {}
    local PP = ns.ProfessionPlan
    local ctx = PP and PP.StatusCtx and PP.StatusCtx() or {}
    local seenTools = {}
    for i, step in ipairs(steps) do
      local first = {}
      for _, tool in ipairs(step.tools or {}) do
        first[tool.id] = not seenTools[tool.id]
        seenTools[tool.id] = true
      end
      items[i] = { step = step, from = from, to = to, ctx = ctx, toolFirst = first, gap = i > 1 and CARD_GAP or nil }
    end
    plan.overview:Sync(items, paintOverviewRow)
    plan.steps:Sync(items, paintPlanStep)
    plan.axis.from, plan.axis.to = from, to
    paintSales(result)
    paintShop(result, slug)
  end

  function plan.axis.fgGridLayout(axis, width)
    return axis:fgLayout(width, leftWidth(width))
  end

  -- Shows the personal route when the plan exists; returns true then. Otherwise hides every part and
  -- explains why the standard route stays. Without route data nothing is asked: Available would load the
  -- recipe package once per session before the banner was used.
  function plan:Update(slug, hasRoute)
    local PP = ns.ProfessionPlan
    local ok, why = false, "nodata"
    plan.hint:SetShown(false)
    if not hasRoute then
      showPlan(false)
      bar:SetShown(false)
      return false
    end
    if PP then
      ok, why = PP.Available(slug)
    end
    if not ok then
      showPlan(false)
      if why == "noscan" or why == "nodata" then
        plan.hint:SetText(L["profplan." .. why])
        plan.hint:SetShown(true)
      end
      bar:SetShown(false)
      return false
    end
    bar:Show()
    plan.source:Show()
    plan.source:SetSelected(plan.standard and "standard" or "personal")
    plan.mode:SetShown(not plan.standard)
    plan.mode:SetSelected(S.Option("planMode"))
    if plan.standard then
      showPlan(false)
      return false
    end
    local result = PP.Plan(slug)
    if not result then
      showPlan(false)
      return false
    end
    if result.unreachable then
      plan.hint:SetText(string.format(L["profplan.unreachable"], result.unreachable))
      plan.hint:SetShown(true)
      showPlan(false)
      return false
    end
    if not result.steps or #result.steps == 0 then
      showPlan(false)
      return false
    end
    showPlan(true)
    paintPlan(result, slug)
    return true
  end

  showPlan(false)
  bar:Hide()
  plan.bar = bar
  return plan
end
