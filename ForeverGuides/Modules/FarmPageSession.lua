-- Tab "Session" of the farm page (Modules/FarmPage.lua): the header numbers of the running session with its buttons,
-- the switch of the compact window, a short line on the hunted item (the Hunt tab owns the choice), the table of looted items (sortable columns), the creatures killed and the history of finished
-- sessions. A click on a finished session shows its details in the same tables; "Back to the running session"
-- returns. The lists are virtual (W.ScrollList), so a long loot table costs only the rows in view.
local _, ns = ...
local W, L, Theme, K = ns.W, ns.L, ns.Theme, ns.PageKit
local FS, FP, WL = ns.FarmSessionLogic, ns.FarmPageLogic, ns.InstanceRunWindowLogic

local SS = {}
ns.FarmPageSession = SS

local ITEM_ROW_H, ITEM_ROWS = 26, 10
local SIDE_ROW_H, SIDE_ROWS = 44, 6
local BAR_W = 10

ns.AddLocale("enUS", {
  ["farmpage.state.none"] = "No session running. Start one with the button below or loot something while it runs.",
  ["farmpage.state.running"] = "Running",
  ["farmpage.state.paused"] = "Paused",
  ["farmpage.state.idle"] = "Paused (no input)",
  ["farmpage.state.afk"] = "Paused (away)",
  ["farmpage.head.time"] = "Active time",
  ["farmpage.head.away"] = "Idle and away",
  ["farmpage.head.kills"] = "Kills",
  ["farmpage.head.gold"] = "Gold",
  ["farmpage.head.items"] = "Item value",
  ["farmpage.head.total"] = "Total",
  ["farmpage.head.perHour"] = "Per hour",
  ["farmpage.btn.start"] = "Start",
  ["farmpage.btn.pause"] = "Pause",
  ["farmpage.btn.resume"] = "Resume",
  ["farmpage.btn.stop"] = "Stop",
  ["farmpage.btn.reset"] = "Reset",
  ["farmpage.btn.back"] = "Back to the running session",
  ["farmpage.viewing"] = "Finished session of %s",
  ["farmpage.target.none"] = "No hunted item.",
  ["farmpage.target.set"] = "Hunted item: %s, %d looted, worth %s.",
  ["farmpage.target.setGoal"] = "Hunted item: %s, %d of %d, worth %s.",
  ["farmpage.target.open"] = "Open Hunt",
  ["farmpage.btn.window"] = "Show window",
  ["farmpage.btn.windowHide"] = "Hide window",
  ["farmpage.target.clear"] = "Clear",
  ["farmpage.items.heading"] = "Loot of the session (%d items)",
  ["farmpage.items.empty"] = "Nothing looted yet.",
  ["farmpage.items.unknown"] = "%d items are not known to the game yet and count as soon as they are.",
  ["farmpage.col.name"] = "Item",
  ["farmpage.col.count"] = "Count",
  ["farmpage.col.unit"] = "Each",
  ["farmpage.col.total"] = "Value",
  ["farmpage.col.source"] = "Price from",
  ["farmpage.col.share"] = "Share",
  ["farmpage.src.ah"] = "AH",
  ["farmpage.src.vendor"] = "Vendor",
  ["farmpage.src.off"] = "off",
  ["farmpage.src.none"] = "none",
  ["farmpage.row.offTip"] = "This quality does not count in the value (setting of the farm window).",
  ["farmpage.item.unknown"] = "Item %d",
  ["farmpage.mobs.heading"] = "Creatures killed (%d kinds)",
  ["farmpage.mobs.empty"] = "No kill with a known creature yet.",
  ["farmpage.mobs.kills"] = "%d kills",
  ["farmpage.mobs.drops"] = "Loot: %s",
  ["farmpage.mob.unknown"] = "Creature %d",
  ["farmpage.history.heading"] = "Finished sessions (%d)",
  ["farmpage.history.empty"] = "No finished session yet. Stop a session to keep it here.",
  ["farmpage.history.sub"] = "%s, %d kills, %d items",
  ["farmpage.history.perHour"] = "%s per hour",
  ["farmpage.history.delete"] = "Delete this session",
  ["farmpage.history.view"] = "Show the details",
  ["farmpage.zone.unknown"] = "Unknown zone",
  ["farmpage.dateFormat"] = "%Y-%m-%d %H:%M",
  ["farmpage.delete.title"] = "Delete session?",
  ["farmpage.delete.text"] = "The finished session is removed from the history. This cannot be undone.",
  ["farmpage.delete.yes"] = "Delete",
  ["farmpage.delete.no"] = "Keep",
  ["farmpage.noRate"] = "no rate yet",
})
ns.AddLocale("deDE", {
  ["farmpage.state.none"] = "Keine Sitzung aktiv. Starte eine mit dem Knopf unten.",
  ["farmpage.state.running"] = "Läuft",
  ["farmpage.state.paused"] = "Pausiert",
  ["farmpage.state.idle"] = "Pausiert (keine Eingabe)",
  ["farmpage.state.afk"] = "Pausiert (abwesend)",
  ["farmpage.head.time"] = "Aktive Zeit",
  ["farmpage.head.away"] = "Leerlauf und abwesend",
  ["farmpage.head.kills"] = "Kills",
  ["farmpage.head.gold"] = "Gold",
  ["farmpage.head.items"] = "Wert der Gegenstände",
  ["farmpage.head.total"] = "Gesamt",
  ["farmpage.head.perHour"] = "Pro Stunde",
  ["farmpage.btn.start"] = "Start",
  ["farmpage.btn.pause"] = "Pause",
  ["farmpage.btn.resume"] = "Weiter",
  ["farmpage.btn.stop"] = "Beenden",
  ["farmpage.btn.reset"] = "Zurücksetzen",
  ["farmpage.btn.back"] = "Zurück zur laufenden Sitzung",
  ["farmpage.viewing"] = "Beendete Sitzung vom %s",
  ["farmpage.target.none"] = "Kein gesuchter Gegenstand.",
  ["farmpage.target.set"] = "Gesucht: %s, %d gelootet, Wert %s.",
  ["farmpage.target.setGoal"] = "Gesucht: %s, %d von %d, Wert %s.",
  ["farmpage.target.open"] = "Zur Jagd",
  ["farmpage.btn.window"] = "Fenster zeigen",
  ["farmpage.btn.windowHide"] = "Fenster ausblenden",
  ["farmpage.target.clear"] = "Entfernen",
  ["farmpage.items.heading"] = "Beute der Sitzung (%d Gegenstände)",
  ["farmpage.items.empty"] = "Noch nichts gelootet.",
  ["farmpage.items.unknown"] = "%d Gegenstände kennt das Spiel noch nicht, sie zählen sobald es sie kennt.",
  ["farmpage.col.name"] = "Gegenstand",
  ["farmpage.col.count"] = "Anzahl",
  ["farmpage.col.unit"] = "Einzeln",
  ["farmpage.col.total"] = "Wert",
  ["farmpage.col.source"] = "Preis aus",
  ["farmpage.col.share"] = "Anteil",
  ["farmpage.src.ah"] = "AH",
  ["farmpage.src.vendor"] = "Händler",
  ["farmpage.src.off"] = "aus",
  ["farmpage.src.none"] = "kein",
  ["farmpage.row.offTip"] = "Diese Qualität zählt nicht zum Wert (Einstellung im Farm-Fenster).",
  ["farmpage.item.unknown"] = "Gegenstand %d",
  ["farmpage.mobs.heading"] = "Getötete Gegner (%d Arten)",
  ["farmpage.mobs.empty"] = "Noch kein Kill mit bekanntem Gegner.",
  ["farmpage.mobs.kills"] = "%d Kills",
  ["farmpage.mobs.drops"] = "Beute: %s",
  ["farmpage.mob.unknown"] = "Gegner %d",
  ["farmpage.history.heading"] = "Beendete Sitzungen (%d)",
  ["farmpage.history.empty"] = "Noch keine beendete Sitzung. Beende eine Sitzung, damit sie hier bleibt.",
  ["farmpage.history.sub"] = "%s, %d Kills, %d Gegenstände",
  ["farmpage.history.perHour"] = "%s pro Stunde",
  ["farmpage.history.delete"] = "Diese Sitzung löschen",
  ["farmpage.history.view"] = "Details anzeigen",
  ["farmpage.zone.unknown"] = "Unbekanntes Gebiet",
  ["farmpage.dateFormat"] = "%d.%m.%Y %H:%M",
  ["farmpage.delete.title"] = "Sitzung löschen?",
  ["farmpage.delete.text"] = "Die beendete Sitzung wird aus dem Verlauf entfernt. Das lässt sich nicht rückgängig machen.",
  ["farmpage.delete.yes"] = "Löschen",
  ["farmpage.delete.no"] = "Behalten",
  ["farmpage.noRate"] = "noch keine Rate",
})

local HEAD = { "time", "away", "kills", "gold", "items", "total", "perHour" }

local function moneyText(copper)
  return ns.CostLogic.Format(copper) or "0"
end

local function itemName(id)
  return ns.ItemSourcesData.ItemName(id) or string.format(L["farmpage.item.unknown"], id)
end

local function mobName(id)
  return ns.ItemSourcesData.MobName(id)
end

local function dateText(wall)
  local fmt = rawget(_G, "date")
  if type(fmt) ~= "function" or type(wall) ~= "number" then
    return "?"
  end
  local ok, text = pcall(fmt, L["farmpage.dateFormat"], wall)
  return ok and text or "?"
end

SS.DateText = dateText

local function zoneText(map)
  return map and ns.Waypoints.MapName(map) or L["farmpage.zone.unknown"]
end

local function stateKey(clock)
  if clock.running then
    return "farmpage.state.running"
  end
  return clock.auto and clock.cause == "idle" and "farmpage.state.idle"
    or clock.auto and clock.cause == "afk" and "farmpage.state.afk"
    or "farmpage.state.paused"
end

-- The numbers shown: the running session, or a finished one while the player looks at its details.
local function readData(state)
  local h = state.viewing
  if h then
    local rows = {}
    for i, row in ipairs(h.loot or {}) do
      rows[i] = {}
      for k, v in pairs(row) do
        rows[i][k] = v
      end
    end
    local counts = {}
    for _, m in ipairs(h.mobs or {}) do
      counts[m.id] = m.kills
    end
    return {
      active = h.active,
      kills = h.kills,
      money = h.money,
      itemValue = h.itemValue,
      total = h.total,
      perHour = h.perHour,
      rows = rows,
      counts = counts,
      target = h.target and h.target.id,
      targetCount = h.target and h.target.count or 0,
    }
  end
  local cur = ns.FarmSession.Current()
  if not cur then
    return nil
  end
  local t = ns.FarmSession.Totals()
  return {
    live = true,
    clock = cur.clock,
    active = t.active,
    away = (cur.clock.idle or 0) + (cur.clock.afk or 0),
    kills = t.kills,
    money = t.money,
    itemValue = t.itemValue,
    total = t.total,
    perHour = t.perHour,
    unknown = t.unknown,
    rows = FS.ItemRows(cur, ns.db.settings, ns.FarmSession.Lookup),
    counts = cur.byNpc,
    target = t.target and t.target.id,
    targetGoal = t.target and t.target.goal,
    targetCount = t.target and t.target.count or 0,
    targetCopper = t.target and t.target.copper or 0,
  }
end

-- A row of buttons that wrap into more lines when the width is short.
local function flow(parent)
  local f = CreateFrame("Frame", nil, parent)
  f.buttons = {}
  function f:fgGridLayout(width)
    local x, y, lineH = 0, 0, 0
    for _, b in ipairs(self.buttons) do
      if b:IsShown() then
        local w = b:GetWidth()
        if x > 0 and x + w > width then
          x, y, lineH = 0, y + lineH + Theme.space.sm, 0
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
        x = x + w + Theme.space.sm
        lineH = math.max(lineH, b:GetHeight())
      end
    end
    f:SetHeight(y + lineH)
    return y + lineH
  end
  return f
end

local function itemColumns(withPad)
  local spec = {
    { id = "name", key = "farmpage.col.name", flex = 1, min = 140, sortable = true, priority = 5 },
    { id = "count", key = "farmpage.col.count", width = 56, align = "right", sortable = true, priority = 3 },
    { id = "unit", key = "farmpage.col.unit", width = 96, align = "right", sortable = true, priority = 2 },
    { id = "total", key = "farmpage.col.total", width = 96, align = "right", sortable = true, priority = 4 },
    { id = "source", key = "farmpage.col.source", width = 64, align = "center", priority = 1 },
    { id = "share", key = "farmpage.col.share", width = 56, align = "right", sortable = true, priority = 2 },
  }
  if withPad then
    spec[#spec + 1] = { id = "pad", text = "", width = BAR_W, priority = 6 }
  end
  return K.Columns(spec)
end

function SS.Build(ctx)
  local view, state, add = ctx.view, ctx.state, ctx.add
  local content = view.content
  local gap = Theme.space
  state.sort = { id = "total", dir = "desc" }
  state.viewing = nil
  local data, refresh
  local colsRow = itemColumns(false)

  -- Finished session on show ------------------------------------------------------------------------------
  local viewText = W.Text(content, { role = "ui", color = "accent2", wrap = true })
  add("session", viewText, { gap = gap.xs })
  local back = W.Button(content, {
    key = "farmpage.btn.back",
    width = 240,
    height = 26,
    onClick = function()
      state.viewing = nil
      refresh()
    end,
  })
  back.fgId = "farm-back"
  add("session", back, { height = 26, width = 240, gap = gap.md })

  -- Header numbers ----------------------------------------------------------------------------------------
  local head = CreateFrame("Frame", nil, content)
  local cells = {}
  for _, id in ipairs(HEAD) do
    local cell = CreateFrame("Frame", nil, head)
    cell.label = W.Text(cell, { key = "farmpage.head." .. id, role = "small", color = "textMuted" })
    cell.label:SetPoint("TOPLEFT")
    cell.label:SetPoint("TOPRIGHT")
    cell.label:SetWordWrap(false)
    cell.label.fgEllipsis = true
    cell.value = W.Text(cell, { role = "h3", family = "heading" })
    cell.value:SetPoint("TOPLEFT", cell.label, "BOTTOMLEFT", 0, -2)
    cell.value:SetPoint("TOPRIGHT", cell.label, "BOTTOMRIGHT", 0, -2)
    cell.value:SetWordWrap(false)
    cell.value.fgEllipsis = true
    cells[id] = cell
  end
  local CELL_H = 44
  function head:fgGridLayout(width)
    local cols = width >= 700 and 4 or width >= 440 and 3 or 2
    local cw = width / cols
    for i, id in ipairs(HEAD) do
      local cell = cells[id]
      cell:ClearAllPoints()
      cell:SetPoint("TOPLEFT", head, "TOPLEFT", ((i - 1) % cols) * cw, -math.floor((i - 1) / cols) * CELL_H)
      cell:SetSize(cw - 4, CELL_H)
    end
    local h = math.ceil(#HEAD / cols) * CELL_H
    head:SetHeight(h)
    return h
  end
  add("session", head, { gap = gap.sm })
  local stateText = W.Text(content, { role = "small", color = "textSecondary", wrap = true })
  add("session", stateText, { gap = gap.md })

  -- Buttons -------------------------------------------------------------------------------------------------
  local buttons = flow(content)
  local start = W.Button(buttons, {
    key = "farmpage.btn.start",
    width = 110,
    height = 28,
    onClick = function()
      local fs, cur = ns.FarmSession, ns.FarmSession.Current()
      if not cur then
        fs.Start()
      elseif cur.clock.running then
        fs.Pause()
      else
        fs.Resume()
      end
    end,
  })
  local stop = W.Button(buttons, {
    key = "farmpage.btn.stop",
    width = 110,
    height = 28,
    onClick = function()
      ns.FarmSession.Stop()
    end,
  })
  local reset = W.Button(buttons, {
    key = "farmpage.btn.reset",
    width = 130,
    height = 28,
    onClick = function()
      if ns.FarmSession.Current() then
        ns.Dialogs.Confirm("farm.reset.title", "farm.reset.text", function()
          ns.FarmSession.Reset()
        end, nil, { yesKey = "farm.reset.yes", noKey = "farm.reset.no" })
      end
    end,
  })
  -- The compact window is a setting; the label follows it.
  local windowBtn = W.Button(buttons, {
    key = "farmpage.btn.window",
    width = 170,
    height = 28,
    onClick = function()
      ns.Store.set("settings.farmWindow", ns.db.settings.farmWindow ~= true)
      refresh()
    end,
  })
  start.fgId, stop.fgId, reset.fgId, windowBtn.fgId = "farm-start", "farm-stop", "farm-reset", "farm-window"
  buttons.buttons = { start, stop, reset, windowBtn }
  add("session", buttons, { gap = gap.md })

  -- Hunted item ---------------------------------------------------------------------------------------------
  local targetText = W.Text(content, { role = "ui", color = "textSecondary", wrap = true })
  add("session", targetText, { gap = gap.xs })
  local targetButtons = flow(content)
  local choose = W.Button(targetButtons, {
    key = "farmpage.target.open",
    width = 170,
    height = 26,
    onClick = function()
      ctx.select("hunt")
    end,
  })
  local clear = W.Button(targetButtons, {
    key = "farmpage.target.clear",
    width = 110,
    height = 26,
    onClick = function()
      ns.FarmSession.SetTarget(nil)
    end,
  })
  choose.fgId, clear.fgId = "farm-target-choose", "farm-target-clear"
  targetButtons.buttons = { choose, clear }
  add("session", targetButtons, { gap = gap.lg })

  -- Items ---------------------------------------------------------------------------------------------------
  local itemsHead = W.Text(content, { role = "ui", color = "accent2" })
  add("session", itemsHead, { gap = gap.sm })
  local unknown = W.Text(content, { role = "micro", color = "textMuted", wrap = true })
  add("session", unknown, { gap = gap.xs })
  local header = K.ColumnHeader(content, {
    columns = itemColumns(true),
    sort = {
      get = function()
        return state.sort.id, state.sort.dir
      end,
      set = function(id, dir)
        state.sort = { id = id, dir = dir }
        refresh()
      end,
    },
  })
  add("session", header, { gap = 0 })
  local function layoutRow(row)
    local w = row:GetWidth()
    local lay = colsRow:Layout(w > 100 and w or 560)
    for id, cell in pairs(row.cells) do
      local slot = lay.cols[id]
      cell:SetShown(slot.shown)
      if slot.shown then
        local x = slot.x + (id == "name" and 22 or 0)
        cell:ClearAllPoints()
        cell:SetPoint("LEFT", row, "LEFT", x, 0)
        cell:SetWidth(math.max(1, slot.w - (id == "name" and 22 or 0)))
      end
    end
    local name = lay.cols.name
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", row, "LEFT", name.x, 0)
  end
  local function createRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    ns.Bind(row, function()
      row.bg:SetColorTexture(Theme.color("surface2", 0.5))
    end)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.cells = {}
    for _, col in ipairs(colsRow.list) do
      local text = W.Text(row, {
        role = "small",
        justify = col.align == "right" and "RIGHT" or col.align == "center" and "CENTER" or "LEFT",
      })
      text:SetWordWrap(false)
      row.cells[col.id] = text
    end
    row:SetScript("OnSizeChanged", function()
      layoutRow(row)
    end)
    row:SetScript("OnEnter", function(self)
      local r = self.fgRow
      if r then
        W.Tooltip.Show(self, {
          link = "item:" .. r.id,
          title = r.name,
          lines = not r.counts and { { text = L["farmpage.row.offTip"], color = "textMuted" } } or nil,
        })
      end
    end)
    row:SetScript("OnLeave", ns.HideTooltip)
    return row
  end
  local function bindRow(row, r, index)
    row.fgRow = r
    row.bg:SetShown(index % 2 == 0)
    row.icon:SetTexture(ns.LootCapture.ItemIcon(r.id))
    row.cells.name:SetText(ns.ItemInfo.ColorName(r.name, r.quality))
    row.cells.count:SetText(tostring(r.count))
    row.cells.unit:SetText(r.unit > 0 and moneyText(r.unit) or "-")
    row.cells.total:SetText(r.total > 0 and moneyText(r.total) or "-")
    row.cells.source:SetText(
      not r.counts and L["farmpage.src.off"] or r.source and L["farmpage.src." .. r.source] or L["farmpage.src.none"]
    )
    row.cells.share:SetText(r.counts and r.total > 0 and string.format("%d %%", math.floor(r.share * 100 + 0.5)) or "-")
    layoutRow(row)
  end
  local itemList = W.ScrollList(content, { rowHeight = ITEM_ROW_H, createRow = createRow, bindRow = bindRow })
  local itemOpts = { gap = gap.sm }
  add("session", itemList, itemOpts)
  local itemsEmpty = ns.FarmPageHunt.SlimLine(content, "farmpage.items.empty")
  add("session", itemsEmpty, { gap = gap.lg })

  -- Creatures -----------------------------------------------------------------------------------------------
  local mobsHead = W.Text(content, { role = "ui", color = "accent2" })
  add("session", mobsHead, { gap = gap.sm })
  local mobList
  local mobOpts = { gap = gap.lg }
  local function mobDrops(mobId, rows)
    local owned = {}
    for _, r in ipairs(rows) do
      owned[r.id] = r.name
    end
    local names = {}
    for _, drop in ipairs(ns.ItemSourcesData.ItemsFrom(mobId)) do
      if owned[drop.itemId] and #names < 3 then
        names[#names + 1] = owned[drop.itemId]
      end
    end
    return #names > 0 and string.format(L["farmpage.mobs.drops"], table.concat(names, ", ")) or ""
  end
  mobList = K.NewList(content, {
    rowHeight = SIDE_ROW_H,
    bind = function(m)
      return {
        title = m.name,
        sub = m.drops,
        right = string.format(L["farmpage.mobs.kills"], m.kills),
      }
    end,
    onClick = function(m)
      ctx.openMob(m.id)
    end,
  })
  add("session", mobList, mobOpts)
  local mobsEmpty = ns.FarmPageHunt.SlimLine(content, "farmpage.mobs.empty")
  add("session", mobsEmpty, { gap = gap.lg })

  -- History -------------------------------------------------------------------------------------------------
  local historyHead = W.Text(content, { role = "ui", color = "accent2" })
  add("session", historyHead, { gap = gap.sm })
  local historyOpts = { gap = gap.lg }
  local function confirmDelete(entry)
    ns.Dialogs.Confirm("farmpage.delete.title", "farmpage.delete.text", function()
      if state.viewing == entry.h then
        state.viewing = nil
      end
      ns.FarmSession.RemoveHistory(entry.index)
    end, nil, { yesKey = "farmpage.delete.yes", noKey = "farmpage.delete.no" })
  end
  local historyList = K.NewList(content, {
    rowHeight = SIDE_ROW_H,
    bind = function(entry)
      local h = entry.h
      local perHour = h.perHour and string.format(L["farmpage.history.perHour"], moneyText(h.perHour)) or ""
      return {
        title = dateText(h.startedAt or h.endedAt) .. ", " .. zoneText(h.zone),
        sub = string.format(L["farmpage.history.sub"], WL.FormatTime(h.active), h.kills or 0, h.items or 0),
        right = moneyText(h.total) .. (perHour ~= "" and "\n" .. perHour or ""),
        selected = state.viewing == h,
        actions = {
          {
            icon = "trash",
            tooltip = L["farmpage.history.delete"],
            onClick = function()
              confirmDelete(entry)
            end,
          },
        },
      }
    end,
    onClick = function(entry)
      state.viewing = entry.h
      refresh()
    end,
  })
  add("session", historyList, historyOpts)
  local historyEmpty = ns.FarmPageHunt.SlimLine(content, "farmpage.history.empty")
  add("session", historyEmpty, { gap = gap.lg })

  -- Painting ------------------------------------------------------------------------------------------------
  local function paintHead()
    local d = data
    local live = d and d.live
    cells.time.value:SetText(d and WL.FormatTime(d.active) or "-")
    cells.away.value:SetText(live and WL.FormatTime(d.away) or "-")
    cells.kills.value:SetText(d and tostring(d.kills) or "-")
    cells.gold.value:SetText(d and moneyText(d.money) or "-")
    cells.items.value:SetText(d and moneyText(d.itemValue) or "-")
    cells.total.value:SetText(d and moneyText(d.total) or "-")
    cells.perHour.value:SetText(d and d.perHour and moneyText(d.perHour) or L["farmpage.noRate"])
    local viewing = state.viewing ~= nil
    viewText:SetShown(viewing)
    back:SetShown(viewing)
    if viewing then
      viewText:SetText(string.format(L["farmpage.viewing"], dateText(state.viewing.startedAt or state.viewing.endedAt)))
    end
    stateText:SetText(viewing and "" or d and d.clock and L[stateKey(d.clock)] or L["farmpage.state.none"])
    stateText:SetShown(not viewing)
    local cur = not viewing and ns.FarmSession.Current()
    W.SetText(
      start.label,
      not cur and "farmpage.btn.start" or cur.clock.running and "farmpage.btn.pause" or "farmpage.btn.resume"
    )
    start:SetShown(not viewing)
    W.SetText(windowBtn.label, ns.db.settings.farmWindow and "farmpage.btn.windowHide" or "farmpage.btn.window")
    stop:SetShown(cur ~= nil)
    reset:SetShown(cur ~= nil)
    stop:SetEnabled(cur ~= nil)
    reset:SetEnabled(cur ~= nil)
  end

  local function paintTarget()
    local id = data and data.target
    if id then
      local count, worth = data.targetCount or 0, moneyText(data.targetCopper or 0)
      targetText:SetText(
        data.targetGoal and string.format(L["farmpage.target.setGoal"], itemName(id), count, data.targetGoal, worth)
          or string.format(L["farmpage.target.set"], itemName(id), count, worth)
      )
    else
      targetText:SetText(L["farmpage.target.none"])
    end
    local editable = data ~= nil and data.live == true
    targetText:SetShown(data ~= nil)
    choose:SetShown(data ~= nil and data.live == true)
    clear:SetShown(editable and id ~= nil)
  end

  function refresh()
    data = readData(state)
    paintHead()
    paintTarget()
    local rows = data and data.rows or {}
    FP.Name(rows, itemName)
    FP.SortRows(rows, state.sort.id, state.sort.dir)
    header:Refresh()
    itemsHead:SetText(string.format(L["farmpage.items.heading"], #rows))
    itemsHead:SetShown(data ~= nil)
    local unknownCount = data and data.unknown or 0
    unknown:SetText(unknownCount > 0 and string.format(L["farmpage.items.unknown"], unknownCount) or "")
    unknown:SetShown(unknownCount > 0)
    header:SetShown(#rows > 0)
    itemList:SetShown(#rows > 0)
    itemOpts.height = ITEM_ROW_H * math.min(math.max(#rows, 1), ITEM_ROWS)
    itemList:SetData(rows)
    itemsEmpty:SetShown(data ~= nil and #rows == 0)

    local mobs = FP.Mobs(data and data.counts or {}, function(id)
      return mobName(id) or string.format(L["farmpage.mob.unknown"], id)
    end)
    for _, m in ipairs(mobs) do
      m.drops = #rows > 0 and mobDrops(m.id, rows) or ""
    end
    mobsHead:SetText(string.format(L["farmpage.mobs.heading"], #mobs))
    mobsHead:SetShown(data ~= nil)
    mobList:SetShown(#mobs > 0)
    mobOpts.height = K.scaledHeight(SIDE_ROW_H) * math.min(math.max(#mobs, 1), SIDE_ROWS)
    mobList:SetData(mobs)
    mobsEmpty:SetShown(data ~= nil and #mobs == 0)

    local entries = {}
    local history = ns.FarmSession.History()
    for i = #history, 1, -1 do
      entries[#entries + 1] = { index = i, h = history[i] }
    end
    historyHead:SetText(string.format(L["farmpage.history.heading"], #entries))
    historyList:SetShown(#entries > 0)
    historyOpts.height = K.scaledHeight(SIDE_ROW_H) * math.min(math.max(#entries, 1), SIDE_ROWS)
    historyList:SetData(entries)
    historyEmpty:SetShown(#entries == 0)
    view:Layout()
  end

  -- Whether it paints at all is the page's decision: only the tab that is shown refreshes.
  ctx.openMob = ctx.openMob or function() end
  return {
    refresh = function()
      refresh()
    end,
    -- Rows as the table shows them (tests and the page share the same data).
    Data = function()
      return data
    end,
    Header = header,
    ItemList = itemList,
    MobList = mobList,
    HistoryList = historyList,
    Start = start,
    Stop = stop,
    Reset = reset,
    Window = windowBtn,
    Back = back,
    Choose = choose,
    Clear = clear,
  }
end
