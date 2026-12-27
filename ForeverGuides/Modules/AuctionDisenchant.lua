-- "Disenchant" tab of the auction house panel (Modules/AuctionLink.lua): items of the house the player is at
-- that pay off when bought, disenchanted and sold as materials, best profit first. The rows come from
-- DisenchantScan (computed in slices from the saved prices), this file only paints them and holds the
-- filters and the refresh button. A click on a row searches the item; buying stays with the player.
local _, ns = ...
local W, L, K, DS, DSL = ns.W, ns.L, ns.PageKit, ns.DisenchantScan, ns.DisenchantScanLogic

local AD = {}
ns.AuctionDisenchant = AD

ns.AddLocale("enUS", {
  ["descan.tab"] = "Disenchant",
  ["descan.tab.tip"] = "Items worth buying to disenchant and sell the materials.",
  ["descan.hint"] = "Weapons and armor that pay off when you buy them, disenchant them and sell the materials. The cut of the sale is deducted, deposits are not.",
  ["descan.house"] = "Auction house: %s, cut on every sale: %d%%",
  ["descan.house.unknown"] = "Auction house unknown, go to the auctioneer.",
  ["descan.last"] = "Last scan: %s",
  ["descan.lastNone"] = "No scan yet, refresh the prices first.",
  ["descan.scanning"] = "The price scan is running...",
  ["descan.minProfit"] = "Minimum profit (gold)",
  ["descan.maxAge"] = "Hide prices older than (hours)",
  ["descan.quality.2"] = "Green",
  ["descan.quality.3"] = "Blue",
  ["descan.quality.4"] = "Purple",
  ["descan.refresh"] = "Refresh prices",
  ["descan.refreshTip"] = "Starts a price scan of this auction house, within the limits of the game.",
  ["descan.calculating"] = "Calculating... %d%%",
  ["descan.footer"] = "%d of %d items",
  ["descan.empty"] = "No item matches the filters.",
  ["descan.hidden.age"] = "%d items hidden because their prices are older than %d h. Refresh the prices.",
  ["descan.hidden.quality"] = "%d items hidden by the quality filter.",
  ["descan.hidden.profit"] = "%d items below the minimum profit.",
  ["descan.missing"] = "%d items are left out because a material has no price.",
  ["descan.pending"] = "The game is still loading data of %d items.",
  ["descan.row"] = "Buy %s  ·  Value %s  ·  Worst %s  ·  %s",
  ["descan.profit"] = "%s (%d%%)",
  ["descan.age.min"] = "%d min",
  ["descan.age.hour"] = "%d h",
  ["descan.age.day"] = "%d d",
  ["descan.zero"] = "0",
  ["descan.tip.click"] = "Click: search in the auction house. Right click: copy the name.",
  ["descan.tip.buy"] = "Buy price: %s",
  ["descan.tip.value"] = "Expected value after the cut: %s",
  ["descan.tip.worst"] = "Worst outcome after the cut: %s",
  ["descan.tip.profit"] = "Profit: %s",
  ["auctionset.disenchantScan"] = "Disenchant tab at the auction house",
  ["auctionset.disenchantScanTip"] = "Shows the tab that lists items worth buying to disenchant them. Off hides the tab.",
})
ns.AddLocale("deDE", {
  ["descan.tab"] = "Entzaubern",
  ["descan.tab.tip"] = "Items, die sich zum Entzaubern und Verkaufen der Materialien lohnen.",
  ["descan.hint"] = "Waffen und Rüstung, bei denen sich Kaufen, Entzaubern und Verkaufen der Materialien lohnt. Die Gebühr beim Verkauf ist abgezogen, die Hinterlegung nicht.",
  ["descan.house"] = "Auktionshaus: %s, Abzug bei jedem Verkauf: %d %%",
  ["descan.house.unknown"] = "Auktionshaus unbekannt, geh zum Auktionator.",
  ["descan.last"] = "Letzter Scan: %s",
  ["descan.lastNone"] = "Noch kein Scan, aktualisiere zuerst die Preise.",
  ["descan.scanning"] = "Der Preis-Scan läuft...",
  ["descan.minProfit"] = "Mindestgewinn (Gold)",
  ["descan.maxAge"] = "Preise ausblenden, älter als (Stunden)",
  ["descan.quality.2"] = "Grün",
  ["descan.quality.3"] = "Blau",
  ["descan.quality.4"] = "Episch",
  ["descan.refresh"] = "Preise aktualisieren",
  ["descan.refreshTip"] = "Startet einen Preis-Scan dieses Auktionshauses, im Rahmen der Grenzen des Spiels.",
  ["descan.calculating"] = "Berechne... %d %%",
  ["descan.footer"] = "%d von %d Items",
  ["descan.empty"] = "Kein Item passt zu den Filtern.",
  ["descan.hidden.age"] = "%d Items ausgeblendet, weil ihre Preise älter als %d Std. sind. Aktualisiere die Preise.",
  ["descan.hidden.quality"] = "%d Items durch den Qualitätsfilter ausgeblendet.",
  ["descan.hidden.profit"] = "%d Items unter dem Mindestgewinn.",
  ["descan.missing"] = "%d Items fehlen, weil ein Material keinen Preis hat.",
  ["descan.pending"] = "Das Spiel lädt noch Daten von %d Items.",
  ["descan.row"] = "Kauf %s  ·  Wert %s  ·  Schlechtester %s  ·  %s",
  ["descan.profit"] = "%s (%d %%)",
  ["descan.age.min"] = "%d Min.",
  ["descan.age.hour"] = "%d Std.",
  ["descan.age.day"] = "%d T.",
  ["descan.zero"] = "0",
  ["descan.tip.click"] = "Klick: im Auktionshaus suchen. Rechtsklick: Namen kopieren.",
  ["descan.tip.buy"] = "Kaufpreis: %s",
  ["descan.tip.value"] = "Erwarteter Wert nach dem Abzug: %s",
  ["descan.tip.worst"] = "Schlechtester Ausgang nach dem Abzug: %s",
  ["descan.tip.profit"] = "Gewinn: %s",
  ["auctionset.disenchantScan"] = "Reiter Entzaubern im Auktionshaus",
  ["auctionset.disenchantScanTip"] = "Zeigt den Reiter, der Items auflistet, die sich zum Entzaubern lohnen. Aus blendet den Reiter aus.",
})

local PAD, ROW_H, ICON = 8, 40, 30
local FIELD_W, FIELD_H = 64, 26
local BUTTON_H = 28
local LAYOUT_DELAY = 0.05
local ACTIVE = { waiting = true, reading = true, aggregating = true }

local function money(copper)
  return ns.CostLogic.Format(copper) or L["descan.zero"]
end

local function iconOf(id)
  local c = rawget(_G, "C_Item")
  local f = type(c) == "table" and c.GetItemIconByID or nil
  if type(f) == "function" then
    local ok, icon = pcall(f, id)
    if ok then
      return icon
    end
  end
end

function AD.AgeText(minutes)
  if minutes < 60 then
    return string.format(L["descan.age.min"], minutes)
  elseif minutes < 48 * 60 then
    return string.format(L["descan.age.hour"], math.floor(minutes / 60))
  end
  return string.format(L["descan.age.day"], math.floor(minutes / 1440))
end

local function signed(copper)
  return (copper < 0 and "-" or "+") .. money(math.abs(copper))
end

local function line(row)
  return { id = row.id, qty = 1, name = ns.ItemInfo.name(row.id, nil, "#" .. row.id) }
end

local function newRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:SetHeight(ROW_H)
  row.hover = row:CreateTexture(nil, "BACKGROUND")
  row.hover:SetAllPoints()
  row.hover:SetColorTexture(ns.Theme.fillColor())
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(ICON, ICON)
  row.icon:SetPoint("LEFT", PAD, 0)
  row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  row.profit = W.Text(row, { role = "ui", justify = "RIGHT" })
  row.profit:SetPoint("TOPRIGHT", -PAD, -4)
  row.profit:SetMaxLines(1)
  row.name = W.Text(row, { role = "ui" })
  row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 6, 2)
  row.name:SetPoint("RIGHT", row.profit, "LEFT", -6, 0)
  row.name:SetMaxLines(1)
  row.detail = W.Text(row, { role = "micro", color = "textSecondary" })
  row.detail:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 6, 0)
  row.detail:SetPoint("RIGHT", -PAD, 0)
  row.detail:SetMaxLines(1)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:SetScript("OnEnter", function(self)
    self.hover:SetColorTexture(ns.Theme.fillColor("hover"))
    local r = self.data
    if r then
      local ln = line(r)
      ns.W.Tooltip.Show(self, {
        link = "item:" .. r.id,
        title = ln.name,
        lines = {
          string.format(L["descan.tip.buy"], money(r.buy)),
          string.format(L["descan.tip.value"], money(r.value)),
          string.format(L["descan.tip.worst"], money(r.worst)),
          string.format(L["descan.tip.profit"], signed(r.profit)),
          L["descan.tip.click"],
        },
      })
    end
  end)
  row:SetScript("OnLeave", function(self)
    self.hover:SetColorTexture(ns.Theme.fillColor())
    ns.HideTooltip()
  end)
  row:SetScript(
    "OnClick",
    ns.Wrap("descan-row", function(self, button)
      if self.data then
        ns.ProfessionShop.RowClick(line(self.data), button)
      end
    end)
  )
  function row:fgLayout()
    return ROW_H
  end
  return row
end

local function paintRow(row, r)
  row.data = r
  local name = ns.ItemInfo.name(r.id, nil, "#" .. r.id)
  row.icon:SetTexture(iconOf(r.id))
  row.name:SetText(ns.ItemInfo.ColorName(name, r.quality))
  row.profit:SetText(string.format(L["descan.profit"], signed(r.profit), math.floor(r.pct + 0.5)))
  W.SetColor(row.profit, r.profit > 0 and "success" or "danger")
  local minutes = DSL.AgeMinutes(DS.Now(), r.stamp)
  row.detail:SetText(string.format(L["descan.row"], money(r.buy), money(r.value), money(r.worst), AD.AgeText(minutes)))
end

local function dateText(at)
  local ok, text = pcall(date, L["auctionset.dateFormat"], at)
  return ok and text or tostring(at)
end

-- The plain empty text, plus one line per filter that hid rows when there are rows at all.
local function emptyText(rows)
  local text = L["descan.empty"]
  if not rows or #rows == 0 then
    return text
  end
  local filters = DS.Filters()
  local n = DSL.Hidden(rows, filters, DS.Now())
  local parts = { text }
  if n.age > 0 then
    parts[#parts + 1] = string.format(L["descan.hidden.age"], n.age, filters.maxAgeHours)
  end
  if n.quality > 0 then
    parts[#parts + 1] = string.format(L["descan.hidden.quality"], n.quality)
  end
  if n.profit > 0 then
    parts[#parts + 1] = string.format(L["descan.hidden.profit"], n.profit)
  end
  return table.concat(parts, "\n")
end

local function refresh(page)
  local db = ns.PriceDb
  DS.Request()
  local st = DS.State()
  local h = db.House() or db.OwnHouse()
  page.house:SetText(
    h and string.format(L["descan.house"], db.HouseName(h), math.floor(DSL.FeeRate(h) * 100 + 0.5))
      or L["descan.house.unknown"]
  )
  local scan = h and db.LastScan(h)
  local running = ACTIVE[db.ScanState().phase] == true
  page.last:SetText(
    running and L["descan.scanning"]
      or (scan and string.format(L["descan.last"], dateText(scan.at)) or L["descan.lastNone"])
  )
  page.minProfit.Refresh()
  page.maxAge.Refresh()
  for _, q in ipairs(DSL.QUALITIES) do
    page["quality" .. q].Refresh()
  end
  page.refresh:SetEnabled(not running)
  local shown = DS.Shown()
  local rows = {}
  for i = 1, math.min(#shown, DSL.MAX_ROWS) do
    rows[i] = shown[i]
  end
  page.pool:Sync(rows, paintRow)
  local empty = not st.building and #shown == 0
  if empty then
    page.empty:SetText(emptyText(st.rows))
  end
  page.empty:SetShown(empty)
  local footer
  if st.building then
    footer = string.format(L["descan.calculating"], st.total > 0 and math.floor(st.done / st.total * 100) or 0)
  else
    footer = string.format(L["descan.footer"], #rows, #shown)
    if st.missing > 0 then
      footer = footer .. "  ·  " .. string.format(L["descan.missing"], st.missing)
    end
    if st.pending > 0 then
      footer = footer .. "  ·  " .. string.format(L["descan.pending"], st.pending)
    end
  end
  page.footer:SetText(footer)
  page.view:Layout()
end

-- width: the width of the panel, the controls below the filters span it.
function AD.Build(parent, width)
  local inner = width - 2 * PAD
  local page = CreateFrame("Frame", nil, parent)
  local filters = DS.Filters()
  page.hint = W.Text(page, { key = "descan.hint", role = "micro", color = "textSecondary", wrap = true })
  page.hint:SetPoint("TOPLEFT", PAD, -4)
  page.hint:SetPoint("TOPRIGHT", -PAD, -4)
  page.house = W.Text(page, { role = "ui", color = "accent2", wrap = true })
  page.house:SetPoint("TOPLEFT", page.hint, "BOTTOMLEFT", 0, -6)
  page.house:SetPoint("TOPRIGHT", page.hint, "BOTTOMRIGHT", 0, -6)
  page.last = W.Text(page, { role = "micro", color = "textSecondary", wrap = true })
  page.last:SetPoint("TOPLEFT", page.house, "BOTTOMLEFT", 0, -2)
  page.last:SetPoint("TOPRIGHT", page.house, "BOTTOMRIGHT", 0, -2)

  local function field(key, anchor, get, parse, apply)
    local label = W.Text(page, { key = key, role = "ui", wrap = false })
    -- The left page edge, not the anchor: the anchor of the second field is the narrow box of the first.
    label:SetPoint("LEFT", page.last, "LEFT", 0, 0)
    local edit = W.EditBox(page, {
      height = FIELD_H,
      inset = 6,
      maxLetters = 5,
      get = get,
      set = function(text)
        local n = parse(text)
        if not n then
          return false
        end
        apply(n)
        refresh(page)
      end,
    })
    if edit.edit.SetNumeric then
      edit.edit:SetNumeric(true)
    end
    edit:SetSize(FIELD_W, FIELD_H)
    edit:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -6)
    label:SetPoint("RIGHT", edit, "LEFT", -6, 0)
    label:SetPoint("TOP", edit, "TOP", 0, -5)
    return edit
  end
  page.minProfit = field("descan.minProfit", page.last, function()
    return tostring(math.floor(filters.minProfit / DSL.GOLD))
  end, function(text)
    return DSL.ParseNumber(text, 0, DSL.MAX_GOLD)
  end, function(n)
    filters.minProfit = n * DSL.GOLD
  end)
  page.maxAge = field("descan.maxAge", page.minProfit, function()
    return tostring(filters.maxAgeHours)
  end, function(text)
    return DSL.ParseNumber(text, DSL.HOURS_MIN, DSL.HOURS_MAX)
  end, function(n)
    filters.maxAgeHours = n
  end)

  local third = math.floor(inner / 3)
  local prev
  for _, q in ipairs(DSL.QUALITIES) do
    local box = W.Checkbox(page, {
      key = "descan.quality." .. q,
      get = function()
        return filters.qualities[q] == true
      end,
      set = function(v)
        filters.qualities[q] = v == true
        refresh(page)
      end,
    })
    box:SetSize(third, 22)
    if prev then
      box:SetPoint("LEFT", prev, "RIGHT", 0, 0)
    else
      box:SetPoint("TOPLEFT", page.maxAge, "BOTTOMLEFT", -(inner - FIELD_W), -8)
    end
    page["quality" .. q] = box
    prev = box
  end

  page.refresh = W.Action(page, {
    key = "descan.refresh",
    icon = "refresh",
    tooltip = "descan.refresh",
    tooltipText = "descan.refreshTip",
    height = BUTTON_H,
    width = inner,
    wrap = "descan-refresh",
    onClick = function()
      local ok, reason, seconds = ns.PriceDb.StartDefaultScan()
      if not ok then
        ns.Notify(ns.PriceDb.ReasonText(reason, seconds), "warning")
      end
      refresh(page)
    end,
  })
  page.refresh:SetPoint("BOTTOMLEFT", PAD, PAD)
  page.footer = W.Text(page, { role = "micro", color = "textSecondary", wrap = true })
  page.footer:SetPoint("BOTTOMLEFT", page.refresh, "TOPLEFT", 0, 6)
  page.footer:SetPoint("BOTTOMRIGHT", page.refresh, "TOPRIGHT", 0, 6)

  local host = CreateFrame("Frame", nil, page)
  host:SetPoint("TOPLEFT", page.quality2, "BOTTOMLEFT", 0, -6)
  host:SetPoint("BOTTOMRIGHT", page.footer, "TOPRIGHT", 0, 4)
  local area = W.ScrollArea(host)
  area:SetAllPoints()
  local stack = W.Stack(area, 0)
  page.pool = K.RowPool(area.content, newRow)
  stack:Add(page.pool, { gap = 0 })
  page.view = {
    Layout = function()
      stack:Layout()
    end,
  }
  area:HookScript("OnSizeChanged", function()
    ns.Debounce(page.view, LAYOUT_DELAY, function()
      stack:Layout()
    end)
  end)
  page.empty = W.Text(host, { key = "descan.empty", role = "ui", color = "textMuted", justify = "CENTER", wrap = true })
  page.empty:SetPoint("TOP", 0, -12)
  page.empty:SetPoint("LEFT", 0, 0)
  page.empty:SetPoint("RIGHT", 0, 0)
  page.empty:Hide()

  page.controls = {
    page.minProfit,
    page.maxAge,
    page.quality2,
    page.quality3,
    page.quality4,
    page.refresh,
  }
  page.Refresh = function()
    refresh(page)
  end
  page:SetScript("OnShow", function()
    DS.SetWatching(true)
    ns.Safe("descan-show", refresh, page)
  end)
  page:SetScript("OnHide", function()
    DS.SetWatching(false)
  end)
  ns.On("FG_DESCAN_UPDATED", function()
    if page:IsVisible() then
      ns.Safe("descan-refresh", refresh, page)
    end
  end)
  ns.On("FG_PRICES_SCAN", function()
    if page:IsVisible() then
      ns.Safe("descan-scan", refresh, page)
    end
  end)
  return page
end
