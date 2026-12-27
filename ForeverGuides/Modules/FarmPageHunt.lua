-- Hunt tab of the farm page (Modules/FarmPage.lua), above the search (Modules/FarmPageSearch.lua, the picker): the
-- list of the hunts of this character (a click gives the focus; buttons: window on or off, share in the chat, menu
-- with goal, scope and switch for this character, stop), the hunt bar of the focus hunt (icon, progress, rates as
-- chips, goal controls, waypoint, map and stop buttons) or a slim hint without a hunt, the list of zones where
-- creatures drop its item (waypoint and map per zone) and, below the search, the history of finished hunts. The
-- hunts themselves live in Modules/FarmHunt.lua; this file only shows them and calls its API.
--
-- Build(ctx) adds the bar and the zone list and returns the api { refresh(layout), AddHistory(), Card, ... };
-- AddHistory() adds the history list (called after the search so it ends the tab).
local _, ns = ...
local W, L, Theme, K = ns.W, ns.L, ns.Theme, ns.PageKit
local FP, WL = ns.FarmPageLogic, ns.InstanceRunWindowLogic

local HP = {}
ns.FarmPageHunt = HP

local ICON, BAR_H, CHIP_H, CTRL = Theme.size.iconFrame.lg, 18, 18, 24
local ZONE_ROW_H, ZONE_ROWS = 44, 4
local HIST_ROW_H, HIST_ROWS = 52, 5
local QUICK_GOALS = { 10, 20, 50, 100 }
-- Card width from which the bar shares a line with the name and the chips with the goal controls.
local WIDE = 580
local NAME_W = 200
local QUICK_W = 36

ns.AddLocale("enUS", {
  ["huntcard.none"] = "Pick an item below and click Hunt.",
  ["huntlist.heading"] = "Hunts (%d)",
  ["huntlist.sub"] = "%s, %s active",
  ["huntlist.off"] = "Off on this character",
  ["huntlist.offSub"] = "Switched off here, open the menu to switch it on.",
  ["huntlist.focus"] = "Focus",
  ["huntlist.window"] = "Show or hide the window of this hunt",
  ["huntlist.share"] = "Share this hunt in the chat",
  ["huntlist.shareTip"] = "Others with Forever Guides click the link and add the hunt.",
  ["huntlist.offStop"] = "Switched off on this character, nothing to stop.",
  ["huntcard.found"] = "%d found",
  ["huntcard.count"] = "%d of %d (%s)",
  ["huntcard.reached"] = "Goal reached",
  ["huntcard.perHour"] = "Per hour: %s",
  ["huntcard.perHour.none"] = "Per hour: not enough time yet",
  ["huntcard.kills"] = "Kills: %d",
  ["huntcard.observed"] = "Drop rate seen: %s",
  ["huntcard.active"] = "Active: %s",
  ["huntchip.perHour"] = "%s/h",
  ["huntchip.perHour.none"] = "?/h",
  ["huntchip.kills"] = "%d kills",
  ["huntchip.observed"] = "Rate %s",
  ["huntcard.spot.none"] = "No farm spot set",
  ["huntcard.spot.to"] = "Farm spot: %s",
  ["huntcard.spot.here"] = "On site: %s",
  ["huntcard.stop"] = "Stop hunt",
  ["huntcard.stop.tip"] = "Ends the hunt and keeps it in the history.",
  ["huntcard.way.tip"] = "Points the waypoint at the next farm spot for this item. Each click picks the next zone.",
  ["huntcard.goal"] = "Goal",
  ["huntcard.goal.tip"] = "How many you want. Empty or 0 removes the goal.",
  ["huntcard.goal.dec"] = "One less",
  ["huntcard.goal.inc"] = "One more",
  ["huntcard.goal.clear"] = "Remove the goal",
  ["huntzones.heading"] = "Zones for %s (%d)",
  ["huntzones.sub"] = "%s, level %s",
  ["huntzones.mobs"] = "%s +%d",
  ["huntzones.way.none"] = "No position known for this zone.",
  ["huntzones.empty"] = "No creature in the open world drops this item. The sources are in the list below.",
  ["hunthist.heading"] = "Hunt history (%d)",
  ["hunthist.empty"] = "No finished hunts yet. A hunt is kept once it ran for a minute.",
  ["hunthist.reached"] = "Goal reached",
  ["hunthist.sub"] = "%d of %s, %s active",
  ["hunthist.perHour"] = "%s per hour",
  ["hunthist.noGoal"] = "no goal",
  ["hunthist.again"] = "Hunt again",
  ["hunthist.again.tip"] = "Starts this hunt again with the same goal.",
  ["hunthist.delete"] = "Remove from the history",
})
ns.AddLocale("deDE", {
  ["huntcard.none"] = "Wähl unten ein Item und klick auf Jagen.",
  ["huntlist.heading"] = "Jagden (%d)",
  ["huntlist.sub"] = "%s, %s aktiv",
  ["huntlist.off"] = "Auf diesem Charakter aus",
  ["huntlist.offSub"] = "Hier ausgeschaltet, im Menü schaltest du sie ein.",
  ["huntlist.focus"] = "Fokus",
  ["huntlist.window"] = "Fenster dieser Jagd ein- oder ausblenden",
  ["huntlist.share"] = "Diese Jagd im Chat teilen",
  ["huntlist.shareTip"] = "Andere mit Forever Guides klicken den Link und fügen die Jagd hinzu.",
  ["huntlist.offStop"] = "Auf diesem Charakter ausgeschaltet, nichts zu beenden.",
  ["huntcard.found"] = "%d gefunden",
  ["huntcard.count"] = "%d von %d (%s)",
  ["huntcard.reached"] = "Ziel erreicht",
  ["huntcard.perHour"] = "Pro Stunde: %s",
  ["huntcard.perHour.none"] = "Pro Stunde: noch zu wenig Zeit",
  ["huntcard.kills"] = "Kills: %d",
  ["huntcard.observed"] = "Beobachtete Droprate: %s",
  ["huntcard.active"] = "Aktiv: %s",
  ["huntchip.perHour"] = "%s/h",
  ["huntchip.perHour.none"] = "?/h",
  ["huntchip.kills"] = "%d Kills",
  ["huntchip.observed"] = "Rate %s",
  ["huntcard.spot.none"] = "Kein Farmplatz gesetzt",
  ["huntcard.spot.to"] = "Farmplatz: %s",
  ["huntcard.spot.here"] = "Vor Ort: %s",
  ["huntcard.stop"] = "Jagd beenden",
  ["huntcard.stop.tip"] = "Beendet die Jagd und legt sie im Verlauf ab.",
  ["huntcard.way.tip"] = "Setzt den Wegpunkt auf den nächsten Farmplatz für dieses Item. Jeder Klick wählt das nächste Gebiet.",
  ["huntcard.goal"] = "Ziel",
  ["huntcard.goal.tip"] = "Wie viele du haben willst. Leer oder 0 entfernt das Ziel.",
  ["huntcard.goal.dec"] = "Eins weniger",
  ["huntcard.goal.inc"] = "Eins mehr",
  ["huntcard.goal.clear"] = "Ziel entfernen",
  ["huntzones.heading"] = "Gebiete für %s (%d)",
  ["huntzones.sub"] = "%s, Stufe %s",
  ["huntzones.mobs"] = "%s +%d",
  ["huntzones.way.none"] = "Für dieses Gebiet ist keine Position bekannt.",
  ["huntzones.empty"] = "Kein Gegner in der offenen Welt lässt dieses Item fallen. Die Quellen siehst du in der Liste unten.",
  ["hunthist.heading"] = "Verlauf der Jagden (%d)",
  ["hunthist.empty"] = "Noch keine beendeten Jagden. Eine Jagd wird gespeichert, sobald sie eine Minute lief.",
  ["hunthist.reached"] = "Ziel erreicht",
  ["hunthist.sub"] = "%d von %s, %s aktiv",
  ["hunthist.perHour"] = "%s pro Stunde",
  ["hunthist.noGoal"] = "kein Ziel",
  ["hunthist.again"] = "Nochmal jagen",
  ["hunthist.again.tip"] = "Startet diese Jagd noch einmal mit demselben Ziel.",
  ["hunthist.delete"] = "Aus dem Verlauf entfernen",
})

local function decimal(n)
  local text = string.format("%.1f", n):gsub("%.0$", "")
  return (text:gsub("%.", L["farmpage.decimal"]))
end

local function itemTitle(id, name)
  local info = ns.FarmSession.Lookup(id)
  return ns.ItemInfo.ColorName(name or ns.ItemSourcesData.ItemName(id) or tostring(id), info and info.quality)
end

local function percentText(fraction)
  return FP.RateText(fraction * 100, L["farmpage.decimal"])
end

-- Feedback of the waypoint button. FarmHunt itself says "set", "kept" and "none"; the rest is said here.
local function retarget()
  local ok, reason = ns.FarmHunt.Retarget()
  if ok then
    return
  elseif reason == "off" then
    ns.Notify(L["farm.hunt.noHunt"], "warning")
  elseif reason == "nodata" then
    ns.Notify(L["farmpage.search.nodata"], "warning")
  end
end

-- One-line text of the creatures of a zone ("Wolf, Bear +2").
local function mobsText(zone)
  local D = ns.ItemSourcesData
  local names = {}
  for i = 1, math.min(2, #zone.mobs) do
    names[i] = D.MobName(zone.mobs[i].id) or tostring(zone.mobs[i].id)
  end
  local text = table.concat(names, ", ")
  return #zone.mobs > 2 and string.format(L["huntzones.mobs"], text, #zone.mobs - 2) or text
end

-- A muted one-line note with a small icon: a state that needs a sentence but no card.
local function slimLine(parent, key)
  local f = CreateFrame("Frame", nil, parent)
  local mark = W.Glyph(f, "info", 14, "textMuted")
  mark:SetPoint("TOPLEFT", 0, -1)
  f.text = W.Text(f, { key = key, role = "small", color = "textMuted", wrap = true })
  f.text:SetPoint("TOPLEFT", 20, 0)
  function f:fgGridLayout(width)
    f.text:SetWidth(math.max(1, width - 20))
    local h = math.max(16, math.ceil(f.text:GetStringHeight()))
    f:SetHeight(h)
    return h
  end
  return f
end
HP.SlimLine = slimLine

-- A small read-only chip of the hunt bar: text on a tinted field, the long wording in the tooltip.
local function newChip(parent)
  local chip = CreateFrame("Frame", nil, parent)
  chip:EnableMouse(true)
  chip.bg = chip:CreateTexture(nil, "BACKGROUND")
  chip.bg:SetAllPoints()
  chip.label = W.Text(chip, { role = "small", color = "text", justify = "CENTER" })
  chip.label:SetPoint("CENTER")
  ns.Bind(chip, function(c)
    c.bg:SetColorTexture(Theme.color("surface3"))
  end)
  chip:SetScript("OnEnter", function(self)
    if self.tip then
      ns.ShowTooltip(self, self.tip)
    end
  end)
  chip:SetScript("OnLeave", ns.HideTooltip)
  function chip:Set(text, tip)
    self.tip = tip
    self.label:SetText(text)
    self:SetSize(math.ceil(self.label:GetStringWidth()) + 14, K.scaledHeight(CHIP_H))
  end
  return chip
end

function HP.Build(ctx)
  local view, add = ctx.view, ctx.add
  local content = view.content
  local gap = Theme.space
  local api = {}
  local hunt

  -- Hunt list -------------------------------------------------------------------------------------------------
  local listHead = W.Text(content, { role = "ui", color = "accent2" })
  add("hunt", listHead, { gap = gap.sm })
  local listOpts = { gap = gap.md }
  local huntList = K.NewList(content, {
    rowHeight = HIST_ROW_H,
    bind = function(h)
      local ui = ns.FarmHunt.Ui(h.id) or {}
      local progress = h.goal and string.format("%d / %d", h.count, h.goal)
        or string.format(L["huntcard.found"], h.count)
      local rate = h.perHour and string.format(L["huntchip.perHour"], decimal(h.perHour)) or L["huntchip.perHour.none"]
      return {
        title = itemTitle(h.itemId, h.name),
        sub = h.off and L["huntlist.offSub"] or string.format(L["huntlist.sub"], rate, WL.FormatTime(h.active)),
        meta = progress,
        icon = ns.LootCapture.ItemIcon(h.itemId),
        selected = h.focus,
        badge = h.off and { text = L["huntlist.off"], color = "textMuted" }
          or h.scope == "global" and { text = L["huntwin.scope.global"], color = "accent2" }
          or nil,
        tooltipSpec = { link = "item:" .. h.itemId, title = h.name },
        actions = {
          {
            icon = "eye",
            tooltip = L["huntlist.window"],
            selected = ui.shown == true,
            dim = h.off,
            onClick = function()
              ns.FarmHuntWindow.SetShown(h.id, ui.shown ~= true)
            end,
          },
          {
            icon = "share",
            tooltip = L["huntlist.share"],
            tooltipText = L["huntlist.shareTip"],
            opens = true,
            onClick = function()
              ns.HuntLink.Share(h.id)
            end,
          },
          {
            icon = "gear",
            tooltip = L["huntwin.settings"],
            opens = true,
            onClick = function()
              ns.FarmHuntWindow.OpenMenu(h.id)
            end,
          },
          {
            icon = "close",
            tooltip = L["huntwin.stop"],
            tooltipText = h.off and L["huntlist.offStop"] or L["huntwin.stop.tip"],
            dim = h.off,
            onClick = function()
              ns.FarmHunt.Stop(h.id)
            end,
          },
        },
      }
    end,
    onClick = function(h)
      if h.off then
        ns.FarmHuntWindow.OpenMenu(h.id)
      else
        ns.FarmHunt.Focus(h.id)
      end
    end,
    onRightClick = function(h, row)
      ns.FarmHuntWindow.OpenMenu(h.id, row)
    end,
  })
  add("hunt", huntList, listOpts)

  -- Hunt bar --------------------------------------------------------------------------------------------------
  local card = W.Panel(content, {})
  card.fgId = "farm-hunt-card"
  local iconFrame = K.IconFrame(card, { size = ICON })
  local iconHit = CreateFrame("Frame", nil, card)
  iconHit:SetAllPoints(iconFrame)
  iconHit:EnableMouse(true)
  iconHit:SetScript("OnEnter", function(self)
    if hunt then
      ns.ShowTooltip(self, hunt.name or "", nil, { link = "item:" .. hunt.itemId })
    end
  end)
  iconHit:SetScript("OnLeave", ns.HideTooltip)
  local name = W.Text(card, { role = "h3", family = "heading" })
  name:SetWordWrap(false)
  local spotText = W.Text(card, { role = "small", color = "textMuted" })
  spotText:SetWordWrap(false)

  -- Progress: track and fill are regions of the bar frame, so the count text lies over both.
  local bar = CreateFrame("Frame", nil, card)
  bar:EnableMouse(true)
  bar.track = bar:CreateTexture(nil, "BACKGROUND")
  bar.track:SetAllPoints()
  bar.fill = bar:CreateTexture(nil, "ARTWORK")
  bar.fill:SetPoint("TOPLEFT")
  bar.fill:SetPoint("BOTTOMLEFT")
  bar.fraction = 0
  local countText = W.Text(bar, { role = "ui", color = "text", justify = "CENTER" })
  countText:SetPoint("CENTER")
  local check = W.CheckMark(bar, 12, "text")
  check:SetPoint("RIGHT", countText, "LEFT", -4, 0)
  ns.Bind(bar, function(b)
    b.track:SetColorTexture(Theme.color("surface3"))
    b.fill:SetColorTexture(Theme.color(b.done and "confirm" or "action"))
  end)
  bar:SetScript("OnEnter", function(self)
    if hunt and hunt.goal then
      local text = string.format(L["huntcard.count"], hunt.count, hunt.goal, percentText(hunt.fraction or 0))
      ns.ShowTooltip(self, text, hunt.done and L["huntcard.reached"] or nil)
    end
  end)
  bar:SetScript("OnLeave", ns.HideTooltip)
  local function paintFill()
    local width = bar:GetWidth() or 0
    bar.fill:SetWidth(math.max(1, math.floor(width * math.min(1, bar.fraction))))
    bar.fill:SetShown(hunt ~= nil and hunt.goal ~= nil and bar.fraction > 0)
  end

  local chips = { perHour = newChip(card), kills = newChip(card), observed = newChip(card), time = newChip(card) }
  local chipList = { chips.perHour, chips.kills, chips.observed, chips.time }

  -- Goal controls: stepper, quick goals, remove.
  local function setGoal(n)
    if hunt then
      ns.FarmHunt.SetGoal(n)
    end
  end
  local goalItems = {}
  local function control(frame)
    goalItems[#goalItems + 1] = frame
    return frame
  end
  local dec = control(W.Action(card, {
    icon = "minus",
    variant = "boxed",
    size = CTRL,
    tooltip = "huntcard.goal.dec",
    onClick = function()
      setGoal(math.max(0, ((hunt and hunt.goal) or 0) - 1))
    end,
  }))
  local goalEdit = W.EditBox(card, {
    maxLetters = 4,
    height = CTRL,
    tooltip = "huntcard.goal",
    tooltipText = "huntcard.goal.tip",
    get = function()
      return hunt and hunt.goal and tostring(hunt.goal) or ""
    end,
    set = function(text)
      text = text:match("^%s*(.-)%s*$")
      local n = text == "" and 0 or tonumber(text)
      if n and hunt then
        setGoal(n)
      end
    end,
  })
  goalEdit:SetWidth(44)
  goalEdit.edit.fgId = "farm-hunt-goal"
  control(goalEdit)
  local inc = control(W.Action(card, {
    icon = "plus",
    variant = "boxed",
    size = CTRL,
    tooltip = "huntcard.goal.inc",
    onClick = function()
      setGoal(((hunt and hunt.goal) or 0) + 1)
    end,
  }))
  local quick = {}
  for _, n in ipairs(QUICK_GOALS) do
    local b = control(W.Action(card, {
      text = tostring(n),
      variant = "tab",
      width = QUICK_W,
      height = CTRL,
      onClick = function()
        setGoal(n)
      end,
    }))
    b.goal = n
    quick[#quick + 1] = b
  end
  local clear = control(W.Action(card, {
    icon = "reset",
    variant = "icon",
    size = CTRL,
    tooltip = "huntcard.goal.clear",
    onClick = function()
      setGoal(0)
    end,
  }))

  local way = W.Action(card, {
    icon = "map",
    variant = "boxed",
    size = CTRL,
    tooltip = "farmpage.way",
    tooltipText = "huntcard.way.tip",
    onClick = retarget,
  })
  local map = W.Action(card, {
    icon = "eye",
    variant = "boxed",
    size = CTRL,
    tooltip = "farmareas.show",
    tooltipText = "farmareas.show.tip",
    onClick = function()
      if hunt then
        ctx.showOnMap(function()
          return ns.FarmAreas.ShowItem(hunt.itemId)
        end)
      end
    end,
  })
  local stop = W.Action(card, {
    icon = "close",
    variant = "danger",
    size = CTRL,
    tooltip = "huntcard.stop",
    tooltipText = "huntcard.stop.tip",
    onClick = function()
      ns.FarmHunt.Stop()
    end,
  })
  stop.fgId, way.fgId, map.fgId = "farm-hunt-stop", "farm-hunt-way", "farm-hunt-map"
  local actions = { way, map, stop }

  -- Places frames left to right from x0, wrapping at width; returns the height used (0 without frames).
  local function flow(items, x0, y0, width)
    local x, y, rowH = 0, 0, 0
    for _, item in ipairs(items) do
      if item:IsShown() then
        local w, h = item:GetWidth(), item:GetHeight()
        if x > 0 and x + w > width then
          x, y, rowH = 0, y + rowH + gap.sm, 0
        end
        item:ClearAllPoints()
        item:SetPoint("TOPLEFT", card, "TOPLEFT", x0 + x, -(y0 + y))
        x = x + w + gap.xs
        rowH = math.max(rowH, h)
      end
    end
    return y + rowH
  end

  -- Width of frames in one line.
  local function lineWidth(items)
    local total, n = 0, 0
    for _, item in ipairs(items) do
      if item:IsShown() then
        total = total + item:GetWidth() + (n > 0 and gap.xs or 0)
        n = n + 1
      end
    end
    return total
  end

  -- Two lines from WIDE up: name, bar and buttons, then chips and goal controls. Narrower: one column.
  function card:fgGridLayout(width)
    local m = gap.md
    local inner = width - 2 * m
    local barH = K.scaledHeight(BAR_H)
    for _, b in ipairs(quick) do
      b:SetWidth(math.max(QUICK_W, b:FullWidth()))
    end
    local actionsW = lineWidth(actions)
    local goalW = lineWidth(goalItems)
    local wide = inner >= WIDE
    local top = m
    local nameW = wide and NAME_W or math.max(60, inner - actionsW - gap.sm - ICON - gap.sm)

    iconFrame:ClearAllPoints()
    iconFrame:SetPoint("TOPLEFT", card, "TOPLEFT", m, -top)
    name:ClearAllPoints()
    name:SetPoint("TOPLEFT", card, "TOPLEFT", m + ICON + gap.sm, -(top + 2))
    name:SetWidth(nameW)
    spotText:ClearAllPoints()
    spotText:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
    spotText:SetWidth(nameW)
    local actionY = top + math.floor((ICON - CTRL) / 2)
    flow(actions, width - m - actionsW, actionY, actionsW)

    local y = top + ICON + gap.sm
    bar:ClearAllPoints()
    if wide then
      local barX = m + NAME_W + ICON + gap.sm + gap.md
      local barW = math.max(60, width - m - actionsW - gap.md - barX)
      bar:SetPoint("TOPLEFT", card, "TOPLEFT", barX, -(top + math.floor((ICON - barH) / 2)))
      bar:SetSize(barW, barH)
      -- Chips on the left, the goal controls on the right edge of the same line.
      local chipsH = flow(chipList, m, y, inner - goalW - gap.md)
      local goalH = flow(goalItems, width - m - goalW, y, goalW)
      y = y + math.max(chipsH, goalH)
    else
      bar:SetPoint("TOPLEFT", card, "TOPLEFT", m, -y)
      bar:SetSize(inner, barH)
      y = y + barH + gap.sm
      y = y + flow(chipList, m, y, inner) + gap.sm
      y = y + flow(goalItems, m, y, inner)
    end
    paintFill()
    card:SetHeight(y + m)
    return y + m
  end
  add("hunt", card, { gap = gap.md })
  local none = slimLine(content, "huntcard.none")
  add("hunt", none, { gap = gap.md })

  -- Zone list ---------------------------------------------------------------------------------------------------
  local zonesHead = W.Text(content, { role = "ui", color = "accent2" })
  add("hunt", zonesHead, { gap = gap.sm })
  local zoneOpts = { gap = gap.lg }
  local zoneList = K.NewList(content, {
    rowHeight = ZONE_ROW_H,
    bind = function(zone)
      local level = FP.LevelText(zone.minLevel, zone.maxLevel)
      local rate = FP.RateText(zone.rate, L["farmpage.decimal"])
      local sub = mobsText(zone)
      return {
        title = ns.Waypoints.MapName(zone.map),
        sub = level and string.format(L["huntzones.sub"], sub, level) or sub,
        meta = rate and string.format(L["farmpage.rate"], rate) or L["farmpage.rate.unknown"],
        actions = {
          {
            icon = "map",
            tooltip = L["farmpage.way"],
            tooltipText = zone.spot and L["farmpage.way.tip"] or L["huntzones.way.none"],
            dim = zone.spot == nil,
            onClick = function()
              ns.Waypoints.Command({
                map = zone.spot.map,
                x = zone.spot.x,
                y = zone.spot.y,
                title = ns.ItemSourcesData.MobName(zone.mobId),
              })
            end,
          },
          ctx.mapAction(function()
            return ns.FarmAreas.ShowMob(zone.mobId, hunt and hunt.itemId, zone.rate)
          end),
        },
      }
    end,
  })
  add("hunt", zoneList, zoneOpts)
  local zonesEmpty = slimLine(content, "huntzones.empty")
  add("hunt", zonesEmpty, { gap = gap.lg })

  -- Painting ----------------------------------------------------------------------------------------------------
  local function paintChips(h)
    chips.perHour:Set(
      h.perHour and string.format(L["huntchip.perHour"], decimal(h.perHour)) or L["huntchip.perHour.none"],
      h.perHour and string.format(L["huntcard.perHour"], decimal(h.perHour)) or L["huntcard.perHour.none"]
    )
    chips.kills:Set(string.format(L["huntchip.kills"], h.kills), string.format(L["huntcard.kills"], h.kills))
    chips.observed:SetShown(h.observed ~= nil)
    if h.observed then
      local text = percentText(h.observed)
      chips.observed:Set(string.format(L["huntchip.observed"], text), string.format(L["huntcard.observed"], text))
    end
    local active = WL.FormatTime(h.active)
    chips.time:Set(active, string.format(L["huntcard.active"], active))
  end

  local function paintList()
    local hunts = ns.FarmHunt.List()
    listHead:SetShown(#hunts > 0)
    listHead:SetText(string.format(L["huntlist.heading"], #hunts))
    huntList:SetShown(#hunts > 0)
    listOpts.height = K.scaledHeight(HIST_ROW_H) * math.min(math.max(#hunts, 1), ZONE_ROWS)
    huntList:SetData(hunts)
  end

  local function paintCard()
    local h = hunt
    card:SetShown(h ~= nil)
    none:SetShown(h == nil)
    if not h then
      return
    end
    local info = ns.FarmSession.Lookup(h.itemId)
    local hex = info and ns.ItemInfo.qualityHex(info.quality)
    iconFrame:SetTexture(ns.LootCapture.ItemIcon(h.itemId))
    iconFrame:SetEdge(hex and ("#" .. hex) or nil)
    name:SetText(itemTitle(h.itemId, h.name))
    if h.spot then
      local zone = ns.Waypoints.MapName(h.spot.map)
      spotText:SetText(string.format(L[h.onSite and "huntcard.spot.here" or "huntcard.spot.to"], zone))
    else
      spotText:SetText(L["huntcard.spot.none"])
    end
    bar.done, bar.fraction = h.done == true, h.fraction or 0
    bar.track:SetShown(h.goal ~= nil)
    check:SetShown(h.done == true)
    countText:ClearAllPoints()
    if h.goal then
      countText:SetPoint("CENTER")
      countText:SetText(string.format("%d / %d", h.count, h.goal))
    else
      countText:SetPoint("LEFT")
      countText:SetText(string.format(L["huntcard.found"], h.count))
    end
    bar.fill:SetColorTexture(Theme.color(bar.done and "confirm" or "action"))
    paintFill()
    paintChips(h)
    for _, b in ipairs(quick) do
      b:SetSelected(h.goal == b.goal)
    end
    clear:SetShown(h.goal ~= nil)
    goalEdit:Refresh()
  end

  local function paintZones()
    local zones = hunt and ns.FarmHunt.ZonesForItem(hunt.itemId) or {}
    zonesHead:SetShown(#zones > 0)
    zonesHead:SetText(hunt and string.format(L["huntzones.heading"], hunt.name or tostring(hunt.itemId), #zones) or "")
    zoneList:SetShown(#zones > 0)
    zoneOpts.height = K.scaledHeight(ZONE_ROW_H) * math.min(math.max(#zones, 1), ZONE_ROWS)
    zoneList:SetData(zones)
    zonesEmpty:SetShown(hunt ~= nil and #zones == 0)
  end

  -- The 5 s tick: only the chips and the bar of the card change with time. The page is laid out again when a chip
  -- changed its width (the chips wrap by width).
  local chipWidths
  function api.tick()
    hunt = ns.FarmHunt.State()
    paintList()
    paintCard()
    local sig = hunt
      and table.concat(
        {
          chips.perHour:GetWidth(),
          chips.kills:GetWidth(),
          chips.observed:IsShown() and chips.observed:GetWidth() or 0,
          chips.time:GetWidth(),
        },
        ","
      )
    if sig ~= chipWidths then
      chipWidths = sig
      view:Layout()
    end
  end

  -- layout: lay the page out afterwards (a refresh from a message); the page's own refresh lays out once.
  function api.refresh(layout)
    hunt = ns.FarmHunt.State()
    paintList()
    paintCard()
    paintZones()
    if api.paintHistory then
      api.paintHistory()
    end
    if layout then
      view:Layout()
    end
  end

  -- History ----------------------------------------------------------------------------------------------------
  function api.AddHistory()
    local head = W.Text(content, { role = "ui", color = "accent2" })
    add("hunt", head, { gap = gap.sm })
    local opts = { gap = gap.lg }
    local list = K.NewList(content, {
      rowHeight = HIST_ROW_H,
      bind = function(entry)
        local h = entry.h
        local sub = string.format(
          L["hunthist.sub"],
          h.count,
          h.goal and tostring(h.goal) or L["hunthist.noGoal"],
          WL.FormatTime(h.active or 0)
        )
        if h.perHour then
          sub = sub .. ", " .. string.format(L["hunthist.perHour"], decimal(h.perHour))
        end
        return {
          title = itemTitle(h.itemId, h.name),
          sub = sub,
          meta = ns.FarmPageSession.DateText(h.endedAt or h.startedAt),
          badge = h.reached and { text = L["hunthist.reached"], color = "success" } or nil,
          tooltipSpec = { link = "item:" .. h.itemId, title = h.name },
          actions = {
            {
              icon = "play",
              tooltip = L["hunthist.again"],
              tooltipText = L["hunthist.again.tip"],
              onClick = function()
                ns.FarmSession.Hunt(h.itemId, h.name, h.goal)
              end,
            },
            {
              icon = "trash",
              tooltip = L["hunthist.delete"],
              onClick = function()
                ns.FarmHunt.RemoveHistory(entry.index)
              end,
            },
          },
        }
      end,
    })
    add("hunt", list, opts)
    local empty = slimLine(content, "hunthist.empty")
    add("hunt", empty, { gap = gap.lg })
    function api.paintHistory()
      local entries, history = {}, ns.FarmHunt.History()
      for i = #history, 1, -1 do
        entries[#entries + 1] = { index = i, h = history[i] }
      end
      head:SetText(string.format(L["hunthist.heading"], #entries))
      list:SetShown(#entries > 0)
      opts.height = K.scaledHeight(HIST_ROW_H) * math.min(math.max(#entries, 1), HIST_ROWS)
      list:SetData(entries)
      empty:SetShown(#entries == 0)
    end
    api.History = list
  end

  api.HuntList = huntList
  api.Card, api.Stop, api.Way, api.Map = card, stop, way, map
  api.GoalBox, api.ZoneList, api.Empty, api.ZoneEmpty = goalEdit, zoneList, none, zonesEmpty
  api.Count, api.Bar, api.Chips, api.Dec, api.Inc, api.Quick, api.Clear = countText, bar, chips, dec, inc, quick, clear
  return api
end
