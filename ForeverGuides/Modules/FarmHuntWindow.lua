-- Small floating windows of the hunts (Modules/FarmHunt.lua): one window per hunt with the item, the count with a
-- progress bar to the goal, the rate per hour and the active time, and the buttons focus (waypoint and map areas of
-- this hunt) and stop. The cog opens the menu of the hunt: goal steps, all characters, on this character, the window
-- and its lock, delete for all. A window is shown while its hunt runs on this character and its window switch is on;
-- the switch, the lock and the position live with the character (FarmHunt.Ui). Movable by the title bar, scaled
-- like the farm window (settings.farmScale). No secure frames, nothing here touches the game in combat.
--
-- API (ns.FarmHuntWindow): Refresh(), Frame(id) (nil until built), SetShown(id, on), OpenMenu(id, anchor), Menu()
-- (nil until first opened).
local _, ns = ...
local L, W, Theme = ns.L, ns.W, ns.Theme
local WL = ns.InstanceRunWindowLogic

local M = {}
ns.FarmHuntWindow = M

ns.AddLocale("enUS", {
  ["huntwin.focus"] = "Focus this hunt",
  ["huntwin.focus.tip"] = "Points the waypoint at the nearest farm spot and shows the areas on the map.",
  ["huntwin.stop"] = "Stop this hunt",
  ["huntwin.stop.tip"] = "Ends the hunt and keeps it in the history.",
  ["huntwin.hide"] = "Hide the window",
  ["huntwin.settings"] = "Hunt settings",
  ["huntwin.found"] = "%d found",
  ["huntwin.menu.goal"] = "Goal",
  ["huntwin.menu.goalNone"] = "None",
  ["huntwin.menu.all"] = "All characters",
  ["huntwin.menu.here"] = "Active on this character",
  ["huntwin.menu.window"] = "Show the window",
  ["huntwin.menu.locked"] = "Lock the position",
  ["huntwin.menu.delete"] = "Delete for all characters",
  ["huntwin.delete.title"] = "Delete this hunt for all characters?",
  ["huntwin.delete.text"] = "The hunt and its counts disappear on every character. Characters that are logged in lose it on their next login.",
  ["huntwin.delete.yes"] = "Delete",
  ["huntwin.delete.no"] = "Keep",
  ["huntwin.scope.global"] = "All characters",
})
ns.AddLocale("deDE", {
  ["huntwin.focus"] = "Diese Jagd in den Fokus",
  ["huntwin.focus.tip"] = "Setzt den Wegpunkt auf den nächsten Farmplatz und zeigt die Gebiete auf der Karte.",
  ["huntwin.stop"] = "Diese Jagd beenden",
  ["huntwin.stop.tip"] = "Beendet die Jagd und legt sie im Verlauf ab.",
  ["huntwin.hide"] = "Fenster ausblenden",
  ["huntwin.settings"] = "Jagd-Einstellungen",
  ["huntwin.found"] = "%d gefunden",
  ["huntwin.menu.goal"] = "Ziel",
  ["huntwin.menu.goalNone"] = "Keins",
  ["huntwin.menu.all"] = "Alle Charaktere",
  ["huntwin.menu.here"] = "Auf diesem Charakter aktiv",
  ["huntwin.menu.window"] = "Fenster anzeigen",
  ["huntwin.menu.locked"] = "Position sperren",
  ["huntwin.menu.delete"] = "Für alle Charaktere löschen",
  ["huntwin.delete.title"] = "Diese Jagd für alle Charaktere löschen?",
  ["huntwin.delete.text"] = "Die Jagd und ihre Zähler verschwinden auf jedem Charakter. Eingeloggte Charaktere verlieren sie beim nächsten Login.",
  ["huntwin.delete.yes"] = "Löschen",
  ["huntwin.delete.no"] = "Behalten",
  ["huntwin.scope.global"] = "Alle Charaktere",
})

local WIDTH, PAD, HEAD_H, BAR_H, ROW_H, BUTTON_H, TICK = 220, 10, 22, 18, 16, 22, 1
local ICON = 28
local STACK_STEP = 110
local MENU_W, MENU_ROW, MENU_PAD = 260, 24, 8
local GOALS = { 10, 20, 50, 100 }

local frames, menu = {}, nil
local dragging = false

local function settings()
  return ns.db and ns.db.settings or {}
end

local function decimal(n)
  local text = string.format("%.1f", n):gsub("%.0$", "")
  return (text:gsub("%.", L["farmpage.decimal"]))
end

-- Position ---------------------------------------------------------------------------------------------------

local function order(id)
  for i, h in ipairs(ns.FarmHunt.List()) do
    if h.id == id then
      return i
    end
  end
  return 1
end

local function applyPosition(f)
  local ui = ns.FarmHunt.Ui(f.id)
  local default = { point = "TOPLEFT", rel = "TOPLEFT", x = 24, y = -150 - STACK_STEP * (order(f.id) - 1) }
  local point, rel, x, y = ns.RareFoundLogic.Position(ui, default)
  f:ClearAllPoints()
  f:SetPoint(point, UIParent, rel, x, y)
end

local function savePosition(f)
  local ui = ns.FarmHunt.Ui(f.id)
  if ui then
    local point, _, rel, x, y = f:GetPoint(1)
    ui.point, ui.rel, ui.x, ui.y = point, rel, tonumber(x) or 0, tonumber(y) or 0
  end
end

-- Menu -------------------------------------------------------------------------------------------------------

-- The hunt of the menu. A change of scope gives the hunt a new id: the menu finds it again by its item.
local function state()
  local h = menu and menu.id and ns.FarmHunt.State(menu.id)
  if not h and menu and menu.itemId then
    for _, other in ipairs(ns.FarmHunt.List()) do
      if other.itemId == menu.itemId then
        menu.id, h = other.id, other
      end
    end
  end
  return h
end

-- Saved window state of the hunt of the menu (nil while no menu is open).
local function menuUi()
  return menu and menu.id and ns.FarmHunt.Ui(menu.id) or nil
end

local function buildMenu()
  local m = CreateFrame("Frame", "FGFarmHuntMenu", UIParent)
  m:SetFrameStrata("DIALOG")
  m:SetClampedToScreen(true)
  m:EnableMouse(true)
  W.Fill(m, "surface", 1)
  W.Border(m, "accentDim", 1)
  m:Hide()
  m.rows = {}
  local function row(f, show, gap)
    f.show, f.gap = show, gap
    m.rows[#m.rows + 1] = f
    return f
  end
  local label = W.Text(m, { role = "micro", color = "textSecondary", key = "huntwin.menu.goal" })
  label.isLabel = true
  row(label)
  -- The goal steps share one line.
  m.goals = CreateFrame("Frame", nil, m)
  m.goals:SetHeight(MENU_ROW)
  local x = 0
  local function step(text, goal)
    local b = W.Action(m.goals, {
      text = text,
      variant = "tab",
      width = 44,
      height = 22,
      onClick = function()
        if menu.id then
          ns.FarmHunt.SetGoal(goal, menu.id)
        end
      end,
    })
    b:SetPoint("LEFT", m.goals, "LEFT", x, 0)
    b.goal = goal
    x = x + 48
    return b
  end
  m.steps = {}
  for _, goal in ipairs(GOALS) do
    m.steps[#m.steps + 1] = step(tostring(goal), goal)
  end
  m.steps[#m.steps + 1] = step(L["huntwin.menu.goalNone"], 0)
  row(m.goals)
  local function check(key, get, set, show, gap)
    return row(W.Checkbox(m, { key = key, get = get, set = set }), show, gap)
  end
  check("huntwin.menu.all", function()
    local h = state()
    return h ~= nil and h.scope == "global"
  end, function(on)
    if on and menu.id then
      ns.FarmHunt.SetScope(menu.id, "global")
    end
  end, function(h)
    return h.scope == "char"
  end, 8)
  check("huntwin.menu.here", function()
    local h = state()
    return h ~= nil and not h.off
  end, function(on)
    if menu.id then
      ns.FarmHunt.SetEnabled(menu.id, on == true)
    end
  end, function(h)
    return h.scope == "global"
  end, 8)
  check("huntwin.menu.window", function()
    local ui = menuUi()
    return ui ~= nil and ui.shown == true
  end, function(on)
    if menu.id then
      M.SetShown(menu.id, on == true)
    end
  end, nil, 0)
  check("huntwin.menu.locked", function()
    local ui = menuUi()
    return ui ~= nil and ui.locked == true
  end, function(on)
    local ui = menuUi()
    if ui then
      ui.locked = on == true
    end
  end, nil, 0)
  local del = W.Button(m, {
    key = "huntwin.menu.delete",
    variant = "danger",
    width = MENU_W - 2 * MENU_PAD,
    height = 22,
    onClick = function()
      local id = menu.id
      ns.Dialogs.Confirm("huntwin.delete.title", "huntwin.delete.text", function()
        ns.FarmHunt.DeleteGlobal(id)
      end, nil, { yesKey = "huntwin.delete.yes", noKey = "huntwin.delete.no" })
    end,
  })
  row(del, function(h)
    return h.scope == "global"
  end, 8)
  -- Esc closes the menu and every other key goes on to the game.
  m:EnableKeyboard(true)
  m:SetScript("OnKeyDown", function(self, key)
    local close = key == "ESCAPE"
    ns.PropagateKeys(self, not close)
    if close then
      self:Hide()
    end
  end)
  return m
end

local function refreshMenu()
  if not (menu and menu:IsShown()) then
    return
  end
  local h = state()
  if not h then
    menu:Hide()
    return
  end
  local y = MENU_PAD
  for _, f in ipairs(menu.rows) do
    local visible = not f.show or f.show(h)
    f:SetShown(visible)
    if visible then
      y = y + (f.gap or 0)
      f:ClearAllPoints()
      f:SetPoint("TOPLEFT", menu, "TOPLEFT", MENU_PAD, -y)
      f:SetWidth(MENU_W - 2 * MENU_PAD)
      if f.Refresh then
        f:Refresh()
      end
      y = y + (f.isLabel and 18 or MENU_ROW)
    end
  end
  for _, b in ipairs(menu.steps) do
    b:SetSelected(h.goal == b.goal or (h.goal == nil and b.goal == 0))
  end
  menu:SetSize(MENU_W, y + MENU_PAD)
end

-- Opens (or, on the same hunt, closes) the menu of a hunt below `anchor` (without one: at the mouse).
function M.OpenMenu(id, anchor)
  menu = menu or buildMenu()
  if menu:IsShown() and menu.id == id then
    menu:Hide()
    return
  end
  menu.id = id
  local h = ns.FarmHunt.State(id)
  menu.itemId = h and h.itemId
  menu:ClearAllPoints()
  local cursor = rawget(_G, "GetCursorPosition")
  if anchor then
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
  elseif cursor then
    local x, y = cursor()
    local scale = UIParent:GetEffectiveScale()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale - 4)
  else
    menu:SetPoint("CENTER", UIParent, "CENTER")
  end
  menu:Show()
  refreshMenu()
end

-- Content -------------------------------------------------------------------------------------------------------

local function paint(f)
  local h = ns.FarmHunt.State(f.id)
  if not h then
    return
  end
  f.shell.titleText:SetText(h.name or ns.ItemSourcesData.ItemName(h.itemId) or tostring(h.itemId))
  f.shell.titleText:SetTextColor(Theme.rgb(h.focus and "accent2" or "text"))
  f.icon:SetTexture(ns.LootCapture.ItemIcon(h.itemId))
  f.bar.fraction, f.bar.done = h.fraction or 0, h.done == true
  f.bar.track:SetShown(h.goal ~= nil)
  f.bar.fill:SetColorTexture(Theme.color(h.done and "confirm" or "action"))
  f.bar.fill:SetWidth(math.max(1, math.floor((f.bar:GetWidth() or 0) * math.min(1, f.bar.fraction))))
  f.bar.fill:SetShown(h.goal ~= nil and f.bar.fraction > 0)
  f.count:SetText(h.goal and string.format("%d / %d", h.count, h.goal) or string.format(L["huntwin.found"], h.count))
  local rate = h.perHour and string.format(L["huntchip.perHour"], decimal(h.perHour)) or L["huntchip.perHour.none"]
  f.rate:SetText(rate .. "  ·  " .. WL.FormatTime(h.active))
  f.scope:SetShown(h.scope == "global")
end

local function build(id)
  local f = CreateFrame("Frame", "FGFarmHuntWindow" .. id, UIParent)
  f.id = id
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetSize(WIDTH, HEAD_H + 8 + ICON + 6 + ROW_H + 6 + BUTTON_H + PAD)
  W.Fill(f, "surface", 0.95)
  -- esc = false: a display window that stays on screen while the player plays, it closes with its button.
  f.shell = ns.WindowShell.Attach(f, { text = "", titleHeight = HEAD_H, shadow = true, esc = false })
  local bar = f.shell.titleBar
  f.close = W.Action(bar, {
    icon = "close",
    size = 18,
    tooltip = "huntwin.hide",
    onClick = function()
      M.SetShown(f.id, false)
    end,
  })
  f.close:SetPoint("RIGHT", -2, 0)
  f.cog = W.Action(bar, {
    icon = "gear",
    size = 18,
    tooltip = "huntwin.settings",
    opens = true,
    onClick = function()
      M.OpenMenu(f.id, f.cog)
    end,
  })
  f.cog:SetPoint("RIGHT", f.close, "LEFT", -2, 0)
  f.shell.titleText:ClearAllPoints()
  f.shell.titleText:SetPoint("LEFT", 8, 0)
  f.shell.titleText:SetPoint("RIGHT", f.cog, "LEFT", -4, 0)
  f.shell.titleText:SetWordWrap(false)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function()
    local ui = ns.FarmHunt.Ui(f.id)
    if ui and ui.locked == true then
      return
    end
    dragging = true
    f:StartMoving()
  end)
  bar:SetScript(
    "OnDragStop",
    ns.Wrap("farm-hunt-move", function()
      if dragging then
        f:StopMovingOrSizing()
        dragging = false
        savePosition(f)
      end
    end)
  )

  local top = HEAD_H + 8
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(ICON, ICON)
  f.icon:SetPoint("TOPLEFT", PAD, -top)
  f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.bar = CreateFrame("Frame", nil, f)
  f.bar:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, -(ICON - BAR_H) / 2)
  f.bar:SetPoint("RIGHT", -PAD, 0)
  f.bar:SetHeight(BAR_H)
  f.bar.track = f.bar:CreateTexture(nil, "BACKGROUND")
  f.bar.track:SetAllPoints()
  f.bar.fill = f.bar:CreateTexture(nil, "ARTWORK")
  f.bar.fill:SetPoint("TOPLEFT")
  f.bar.fill:SetPoint("BOTTOMLEFT")
  f.bar.fraction = 0
  ns.Bind(f.bar, function(b)
    b.track:SetColorTexture(Theme.color("surface3"))
    b.fill:SetColorTexture(Theme.color(b.done and "confirm" or "action"))
  end)
  f.count = W.Text(f.bar, { role = "ui", color = "text", justify = "CENTER" })
  f.count:SetPoint("CENTER")
  f.rate = W.Text(f, { role = "small", color = "textSecondary" })
  f.rate:SetPoint("TOPLEFT", f.icon, "BOTTOMLEFT", 0, -6)
  f.scope = W.Text(f, { role = "micro", color = "textMuted", key = "huntwin.scope.global", justify = "RIGHT" })
  f.scope:SetPoint("TOPRIGHT", -PAD, -(top + ICON + 8))

  local by = -(top + ICON + 6 + ROW_H + 6)
  f.focus = W.Button(f, {
    key = "huntwin.focus",
    width = 150,
    height = BUTTON_H,
    tooltip = "huntwin.focus",
    tooltipText = "huntwin.focus.tip",
    onClick = function()
      ns.FarmHunt.Focus(f.id)
    end,
  })
  f.focus:SetPoint("TOPLEFT", PAD, by)
  f.stop = W.Action(f, {
    icon = "close",
    variant = "danger",
    size = BUTTON_H,
    tooltip = "huntwin.stop",
    tooltipText = "huntwin.stop.tip",
    onClick = function()
      ns.FarmHunt.Stop(f.id)
    end,
  })
  f.stop:SetPoint("TOPRIGHT", -PAD, by)

  local acc = 0
  f:SetScript("OnUpdate", function(_, dt)
    acc = acc + (tonumber(dt) or 0)
    if acc >= TICK then
      acc = 0
      paint(f)
    end
  end)
  f:Hide()
  return f
end

-- Shows the window of every running hunt whose switch is on, hides the others.
function M.Refresh()
  local live = {}
  for _, h in ipairs(ns.FarmHunt.List()) do
    live[h.id] = true
    local ui = ns.FarmHunt.Ui(h.id)
    local f = frames[h.id]
    if not h.off and ui and ui.shown == true then
      f = f or build(h.id)
      frames[h.id] = f
      f:SetScale(WL.Scale(settings().farmScale))
      applyPosition(f)
      paint(f)
      f:Show()
    elseif f then
      f:Hide()
    end
  end
  for id, f in pairs(frames) do
    if not live[id] then
      f:Hide()
      frames[id] = nil
    end
  end
  refreshMenu()
end

function M.SetShown(id, on)
  local ui = ns.FarmHunt.Ui(id)
  if ui then
    ui.shown = on == true
    M.Refresh()
  end
end

function M.Frame(id)
  return frames[id]
end

function M.Menu()
  return menu
end

ns.On("FG_FARM_CHANGED", M.Refresh)
ns.On("PLAYER_LOGIN", M.Refresh)
ns.On("FG_SETTING_CHANGED", function(_, path)
  if path == "settings.farmScale" then
    M.Refresh()
  end
end)
