-- Compact window of the farm session (Modules/FarmSession.lua): active time, kills, looted gold, item value, total
-- and the total per active hour, with the buttons start / pause / resume, stop and reset. Movable by its title
-- bar, lockable, scalable. The cog opens the menu of the value source and the item qualities that count. A left
-- click on the body asks for the overview (message FG_FARM_OVERVIEW). Shown while settings.farmWindow is on.
--
-- API (ns.FarmSessionWindow): Refresh(), Frame() (nil until built), Menu() (nil until first opened).
local _, ns = ...
local L, W = ns.L, ns.W
local FS, WL, XL = ns.FarmSessionLogic, ns.InstanceRunWindowLogic, ns.XpLogic

local M = {}
ns.FarmSessionWindow = M

ns.AddLocale("enUS", {
  ["farm.title"] = "Farm",
  ["farm.row.time"] = "Time",
  ["farm.row.kills"] = "Kills",
  ["farm.row.gold"] = "Gold",
  ["farm.row.items"] = "Items",
  ["farm.row.total"] = "Total",
  ["farm.row.perHour"] = "Per hour",
  ["farm.row.target"] = "Hunted item",
  ["farm.row.targetNone"] = "Choose",
  ["farm.tip.target"] = "Click to open the Hunt tab",
  ["farm.state.paused"] = "paused",
  ["farm.state.idle"] = "idle",
  ["farm.state.afk"] = "away",
  ["farm.btn.start"] = "Start",
  ["farm.btn.pause"] = "Pause",
  ["farm.btn.resume"] = "Resume",
  ["farm.btn.stop"] = "Stop",
  ["farm.btn.reset"] = "Reset",
  ["farm.close"] = "Hide the window",
  ["farm.settings"] = "Window settings",
  ["farm.tip.overview"] = "Click for the overview",
  ["farm.tip.killsTitle"] = "How kills are counted",
  ["farm.tip.kills1"] = "Every corpse you loot counts once.",
  ["farm.tip.kills2"] = "A dead creature without loot counts when you play alone and it was your kill.",
  ["farm.tip.kills3"] = "Kills you do not loot and do not see are not counted.",
  ["farm.menu.value"] = "Value of the items",
  ["farm.menu.auto"] = "Auction price, else vendor price",
  ["farm.menu.vendor"] = "Vendor price",
  ["farm.menu.ah"] = "Auction price only",
  ["farm.menu.counts"] = "Count these item qualities",
  ["farm.menu.q0"] = "Gray",
  ["farm.menu.q1"] = "White",
  ["farm.menu.q2"] = "Green",
  ["farm.menu.q3"] = "Blue",
  ["farm.menu.q4"] = "Purple",
  ["farm.menu.locked"] = "Lock the position",
  ["farm.reset.title"] = "Reset the farm session?",
  ["farm.reset.text"] = "Time, kills, items and gold of the running session are deleted.",
  ["farm.reset.yes"] = "Reset",
  ["farm.reset.no"] = "Keep",
  ["farm.unknown"] = "%d kinds of items not priced yet",
})
ns.AddLocale("deDE", {
  ["farm.title"] = "Farmen",
  ["farm.row.time"] = "Zeit",
  ["farm.row.kills"] = "Kills",
  ["farm.row.gold"] = "Gold",
  ["farm.row.items"] = "Items",
  ["farm.row.total"] = "Gesamt",
  ["farm.row.perHour"] = "Pro Stunde",
  ["farm.row.target"] = "Gesuchtes Item",
  ["farm.row.targetNone"] = "Wählen",
  ["farm.tip.target"] = "Klick: öffnet die Jagd",
  ["farm.state.paused"] = "pausiert",
  ["farm.state.idle"] = "inaktiv",
  ["farm.state.afk"] = "abwesend",
  ["farm.btn.start"] = "Start",
  ["farm.btn.pause"] = "Pause",
  ["farm.btn.resume"] = "Weiter",
  ["farm.btn.stop"] = "Stopp",
  ["farm.btn.reset"] = "Zurücksetzen",
  ["farm.close"] = "Fenster ausblenden",
  ["farm.settings"] = "Fenstereinstellungen",
  ["farm.tip.overview"] = "Klicken für die Übersicht",
  ["farm.tip.killsTitle"] = "So werden Kills gezählt",
  ["farm.tip.kills1"] = "Jede Leiche, die du plünderst, zählt einmal.",
  ["farm.tip.kills2"] = "Eine tote Kreatur ohne Beute zählt, wenn du allein spielst und es dein Kill war.",
  ["farm.tip.kills3"] = "Kills, die du weder plünderst noch siehst, werden nicht gezählt.",
  ["farm.menu.value"] = "Wert der Items",
  ["farm.menu.auto"] = "Auktionspreis, sonst Händlerpreis",
  ["farm.menu.vendor"] = "Händlerpreis",
  ["farm.menu.ah"] = "Nur Auktionspreis",
  ["farm.menu.counts"] = "Diese Item-Qualitäten zählen",
  ["farm.menu.q0"] = "Grau",
  ["farm.menu.q1"] = "Weiß",
  ["farm.menu.q2"] = "Grün",
  ["farm.menu.q3"] = "Blau",
  ["farm.menu.q4"] = "Lila",
  ["farm.menu.locked"] = "Position sperren",
  ["farm.reset.title"] = "Farm-Sitzung zurücksetzen?",
  ["farm.reset.text"] = "Zeit, Kills, Items und Gold der laufenden Sitzung werden gelöscht.",
  ["farm.reset.yes"] = "Zurücksetzen",
  ["farm.reset.no"] = "Behalten",
  ["farm.unknown"] = "%d Item-Arten noch ohne Preis",
})

local WIDTH, PAD, HEAD_H, ROW_H, BUTTON_H, TICK = 230, 10, 22, 16, 22, 1
local DEFAULT_POSITION = { point = "TOPLEFT", rel = "TOPLEFT", x = 24, y = -420 }
local MENU_W, MENU_ROW, MENU_PAD = 260, 24, 8

local frame, menu, waiting
local dragging = false

local function settings()
  return ns.db and ns.db.settings or {}
end

local function moneyText(copper)
  return ns.CostLogic.Format(copper) or "0"
end

local function setting(key, value)
  ns.Store.set("settings." .. key, value)
end

-- Position ---------------------------------------------------------------------------------------------------

local function applyPosition()
  local box = ns.charDB and ns.charDB.farm
  local point, rel, x, y = ns.RareFoundLogic.Position(box and box.window, DEFAULT_POSITION)
  frame:ClearAllPoints()
  frame:SetPoint(point, UIParent, rel, x, y)
end

local function savePosition()
  local box = ns.charDB and ns.charDB.farm
  if box then
    local point, _, rel, x, y = frame:GetPoint(1)
    box.window = { point = point, rel = rel, x = tonumber(x) or 0, y = tonumber(y) or 0 }
  end
end

-- Menu -------------------------------------------------------------------------------------------------------

local function buildMenu()
  local m = CreateFrame("Frame", "FGFarmSessionMenu", UIParent)
  m:SetFrameStrata("DIALOG")
  m:SetClampedToScreen(true)
  m:EnableMouse(true)
  W.Fill(m, "surface", 1)
  W.Border(m, "accentDim", 1)
  m:Hide()
  m.rows = {}
  local function row(f, indent, gap)
    f.indent, f.gap = indent or 0, gap
    m.rows[#m.rows + 1] = f
    return f
  end
  local function label(key, gap)
    local t = W.Text(m, { role = "micro", color = "textSecondary", key = key })
    t.isLabel = true
    return row(t, 0, gap)
  end
  local function check(key, get, set, indent, gap)
    return row(W.Checkbox(m, { key = key, get = get, set = set }), indent, gap)
  end
  label("farm.menu.value")
  for _, mode in ipairs({ "auto", "vendor", "ah" }) do
    check("farm.menu." .. mode, function()
      return FS.Mode(settings()) == mode
    end, function()
      setting("farmValueMode", mode)
    end)
  end
  label("farm.menu.counts", 8)
  for _, q in ipairs(FS.QUALITIES) do
    check("farm.menu.q" .. q, function()
      return FS.QualityOn(settings(), q)
    end, function(v)
      setting(FS.QUALITY_KEYS[q], v == true)
    end, 16)
  end
  check("farm.menu.locked", function()
    return settings().farmLocked == true
  end, function(v)
    setting("farmLocked", v == true)
  end, 0, 8)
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
  local y = MENU_PAD
  for _, f in ipairs(menu.rows) do
    y = y + (f.gap or 0)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", menu, "TOPLEFT", MENU_PAD + f.indent, -y)
    f:SetWidth(MENU_W - 2 * MENU_PAD - f.indent)
    if f.Refresh then
      f:Refresh()
    end
    y = y + (f.isLabel and 18 or MENU_ROW)
  end
  menu:SetSize(MENU_W, y + MENU_PAD)
end

local function toggleMenu()
  menu = menu or buildMenu()
  if menu:IsShown() then
    menu:Hide()
    return
  end
  menu:ClearAllPoints()
  menu:SetPoint("TOPLEFT", frame.cog, "BOTTOMLEFT", 0, -4)
  menu:Show()
  refreshMenu()
end

-- Content -------------------------------------------------------------------------------------------------------

local function stateKey(s)
  local c = s.clock
  if c.running then
    return nil
  end
  return c.auto and c.cause == "idle" and "farm.state.idle"
    or c.auto and c.cause == "afk" and "farm.state.afk"
    or "farm.state.paused"
end

-- Each button is as wide as its label needs (at least BUTTON_MIN), the window widens when the three do not fit in
-- one row (German "Zurücksetzen"), so no label is cut off.
local BUTTON_MIN, BUTTON_GAP = { start = 66, stop = 56, reset = 80 }, 6
local function fitButtons()
  local total = 0
  for name, min in pairs(BUTTON_MIN) do
    local button = frame[name]
    local width = math.max(min, button:FullWidth())
    if button:GetWidth() ~= width then
      button:SetWidth(width)
    end
    total = total + width
  end
  local width = math.max(WIDTH, total + 2 * BUTTON_GAP + 2 * PAD)
  if frame:GetWidth() ~= width then
    frame:SetWidth(width)
    frame.killsHit:SetWidth(width - 2 * PAD)
    frame.targetHit:SetWidth(width - 2 * PAD)
  end
end

local function paint()
  local s = ns.FarmSession.Current()
  local t = ns.FarmSession.Totals()
  local now = rawget(_G, "GetTime") and GetTime() or 0
  local active = s and XL.ActiveSeconds(s.clock, now) or 0
  frame.values.time:SetText(WL.FormatTime(active))
  local key = s and stateKey(s)
  frame.state:SetText(key and L[key] or "")
  frame.values.kills:SetText(tostring(t and t.kills or 0))
  frame.values.gold:SetText(moneyText(t and t.money or 0))
  frame.values.items:SetText(moneyText(t and t.itemValue or 0))
  frame.values.total:SetText(moneyText(t and t.total or 0))
  frame.values.perHour:SetText(t and t.perHour and moneyText(t.perHour) or "-")
  waiting = t ~= nil and t.unknown > 0
  -- The hunt shows without a session too (then without a value).
  local hunted = t and t.target or ns.FarmHunt.State()
  local progress = hunted and (hunted.goal and hunted.count .. " / " .. hunted.goal or tostring(hunted.count))
  frame.values.target:SetText(
    not hunted and L["farm.row.targetNone"]
      or hunted.copper and string.format("%s (%s)", progress, moneyText(hunted.copper))
      or progress
  )
  local startKey = not s and "farm.btn.start" or s.clock.running and "farm.btn.pause" or "farm.btn.resume"
  W.SetText(frame.start.label, startKey)
  fitButtons()
end

local function onStartClick()
  local fs = ns.FarmSession
  local s = fs.Current()
  if not s then
    fs.Start()
  elseif s.clock.running then
    fs.Pause()
  else
    fs.Resume()
  end
end

local function onResetClick()
  if not ns.FarmSession.Current() then
    return
  end
  ns.Dialogs.Confirm("farm.reset.title", "farm.reset.text", function()
    ns.FarmSession.Reset()
  end, nil, { yesKey = "farm.reset.yes", noKey = "farm.reset.no" })
end

local function overview(_, button)
  if button == "LeftButton" then
    ns.Emit("FG_FARM_OVERVIEW", ns.FarmSession.Current())
  end
end

local function chooseTarget(_, button)
  if button == "LeftButton" then
    ns.Emit("FG_FARM_OVERVIEW", ns.FarmSession.Current(), "hunt")
  end
end

local ROWS = { "time", "kills", "gold", "items", "total", "perHour", "target" }

local function build()
  frame = CreateFrame("Frame", "FGFarmSessionWindow", UIParent)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  local height = HEAD_H + 8 + #ROWS * ROW_H + 8 + BUTTON_H + PAD
  frame:SetSize(WIDTH, height)
  W.Fill(frame, "surface", 0.95)
  -- esc = false: a display window that stays on screen while the player plays, it closes with its button.
  frame.shell = ns.WindowShell.Attach(frame, { text = "", titleHeight = HEAD_H, shadow = true, esc = false })
  W.SetText(frame.shell.titleText, "farm.title")
  local bar = frame.shell.titleBar
  frame.close = W.Action(bar, {
    icon = "close",
    size = 18,
    tooltip = "farm.close",
    onClick = function()
      setting("farmWindow", false)
    end,
  })
  frame.close:SetPoint("RIGHT", -2, 0)
  frame.cog = W.Action(bar, { icon = "gear", size = 18, tooltip = "farm.settings", opens = true, onClick = toggleMenu })
  frame.cog:SetPoint("RIGHT", frame.close, "LEFT", -2, 0)
  frame.shell.titleText:ClearAllPoints()
  frame.shell.titleText:SetPoint("LEFT", 8, 0)
  frame.shell.titleText:SetPoint("RIGHT", frame.cog, "LEFT", -4, 0)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function()
    if settings().farmLocked == true then
      return
    end
    dragging = true
    frame:StartMoving()
  end)
  bar:SetScript(
    "OnDragStop",
    ns.Wrap("farm-move", function()
      if dragging then
        frame:StopMovingOrSizing()
        dragging = false
        savePosition()
      end
    end)
  )

  frame.rows, frame.values = {}, {}
  for i, id in ipairs(ROWS) do
    local y = -(HEAD_H + 8 + (i - 1) * ROW_H)
    local name = W.Text(frame, { role = "small", color = "textSecondary", key = "farm.row." .. id })
    name:SetPoint("TOPLEFT", PAD, y)
    local value =
      W.Text(frame, { role = "small", color = id == "total" and "text" or "textSecondary", justify = "RIGHT" })
    value:SetPoint("TOPRIGHT", -PAD, y)
    frame.rows[id], frame.values[id] = name, value
  end
  frame.state = W.Text(frame, { role = "micro", color = "textMuted", justify = "RIGHT" })
  frame.state:SetPoint("TOPRIGHT", frame.values.time, "TOPLEFT", -6, -2)

  -- The kills line explains how kills are counted.
  frame.killsHit = CreateFrame("Frame", nil, frame)
  frame.killsHit:SetPoint("TOPLEFT", frame.rows.kills, "TOPLEFT")
  frame.killsHit:SetSize(WIDTH - 2 * PAD, ROW_H)
  frame.killsHit:EnableMouse(true)
  frame.killsHit:SetScript("OnEnter", function(self)
    W.Tooltip.Show(self, {
      title = L["farm.tip.killsTitle"],
      lines = {
        { text = L["farm.tip.kills1"], color = "textSecondary" },
        { text = L["farm.tip.kills2"], color = "textSecondary" },
        { text = L["farm.tip.kills3"], color = "textMuted" },
        { text = L["farm.tip.overview"], color = "textMuted" },
      },
    })
  end)
  frame.killsHit:SetScript("OnLeave", ns.HideTooltip)
  frame.killsHit:SetScript("OnMouseUp", overview)

  -- The hunted item row opens the Hunt tab, where the item is chosen.
  frame.targetHit = CreateFrame("Frame", nil, frame)
  frame.targetHit:SetPoint("TOPLEFT", frame.rows.target, "TOPLEFT")
  frame.targetHit:SetSize(WIDTH - 2 * PAD, ROW_H)
  frame.targetHit:EnableMouse(true)
  frame.targetHit:SetScript("OnEnter", function(self)
    W.Tooltip.Show(
      self,
      { title = L["farm.row.target"], lines = { { text = L["farm.tip.target"], color = "textMuted" } } }
    )
  end)
  frame.targetHit:SetScript("OnLeave", ns.HideTooltip)
  frame.targetHit:SetScript("OnMouseUp", chooseTarget)

  local by = -(HEAD_H + 8 + #ROWS * ROW_H + 8)
  frame.start = W.Button(frame, { key = "farm.btn.start", width = 66, height = BUTTON_H, onClick = onStartClick })
  frame.start:SetPoint("TOPLEFT", PAD, by)
  frame.stop = W.Button(frame, {
    key = "farm.btn.stop",
    width = 56,
    height = BUTTON_H,
    onClick = function()
      ns.FarmSession.Stop()
    end,
  })
  frame.stop:SetPoint("LEFT", frame.start, "RIGHT", 6, 0)
  frame.reset = W.Button(frame, { key = "farm.btn.reset", width = 80, height = BUTTON_H, onClick = onResetClick })
  frame.reset:SetPoint("LEFT", frame.stop, "RIGHT", 6, 0)

  frame:SetScript("OnMouseUp", overview)
  local acc = 0
  frame:SetScript("OnUpdate", function(_, dt)
    acc = acc + (tonumber(dt) or 0)
    if acc >= TICK then
      acc = 0
      paint()
    end
  end)
  frame:Hide()
  return frame
end

function M.Refresh()
  if settings().farmWindow ~= true then
    if menu then
      menu:Hide()
    end
    if frame then
      frame:Hide()
    end
    return
  end
  frame = frame or build()
  frame:SetScale(WL.Scale(settings().farmScale))
  applyPosition()
  paint()
  if not frame:IsShown() then
    frame:Show()
  end
  refreshMenu()
end

function M.Frame()
  return frame
end

function M.Menu()
  return menu
end

ns.On("FG_FARM_CHANGED", M.Refresh)
ns.On("PLAYER_LOGIN", M.Refresh)
ns.On("GET_ITEM_INFO_RECEIVED", function()
  if waiting and frame and frame:IsShown() then
    paint()
  end
end)
ns.On("FG_SETTING_CHANGED", function(_, path)
  if type(path) == "string" and path:find("^settings%.farm") then
    M.Refresh()
  end
end)
