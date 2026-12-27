-- Window of the instance progress: shown by itself while the player is inside a dungeon or raid with a run
-- (Modules/InstanceRun.lua). Title with the instance name, clock, mob XP and money, a grid of round portraits
-- (bosses first, optional ones marked, then the rares from the start) and a click on a living one targets it.
-- Targeting runs through secure buttons that lie over the portraits and hang on UIParent, never on the window
-- (Core/SecureOverlay.lua with stay = true, so they keep their macro in combat). They cannot follow the window
-- in combat, so everything that would move a portrait (layout, scale, position, hiding) waits for the end of
-- combat while a button is armed; texts, dead marks and the clock keep updating. What the window shows is
-- decided in Modules/InstanceRunWindowLogic.lua.
--
-- API (ns.InstanceRunWindow):
--   Refresh()   brings the window in line with the run, the settings and the combat state
--   Frame()     the window, nil until built
--   Cells()     the portrait cells in layout order (tests, diagnostics)
--   Targets()   the secure target buttons that are armed (tests, diagnostics)
--   State()     pending, the number of armed buttons
--   Menu()      the settings menu of the cog, nil until first opened
local _, ns = ...
local L, W, WL = ns.L, ns.W, ns.InstanceRunWindowLogic
local RFL, Theme = ns.RareFoundLogic, ns.Theme

local M = {}
ns.InstanceRunWindow = M

ns.AddLocale("enUS", {
  ["instrun.time"] = "Time %s",
  ["instrun.xp"] = "Mob XP %s",
  ["instrun.rares"] = "Rares",
  ["instrun.optionalShort"] = "Opt.",
  ["instrun.close"] = "Hide for this run",
  ["instrun.restart"] = "Restart run",
  ["instrun.tip.boss"] = "Boss",
  ["instrun.tip.optional"] = "Optional boss",
  ["instrun.tip.rare"] = "Rare enemy",
  ["instrun.tip.level"] = "Level %d",
  ["instrun.tip.killed"] = "Defeated after %s",
  ["instrun.tip.alive"] = "Not defeated yet",
  ["instrun.tip.click"] = "Click to target",
  ["instrun.settings"] = "Window settings",
  ["instrun.menu.gold"] = "Gold display",
  ["instrun.menu.looted"] = "Only looted gold",
  ["instrun.menu.total"] = "Total value",
  ["instrun.menu.counts"] = "Count items by vendor price",
  ["instrun.menu.q0"] = "Gray",
  ["instrun.menu.q1"] = "White",
  ["instrun.menu.q2"] = "Green",
  ["instrun.menu.q3"] = "Blue",
  ["instrun.gold.title"] = "Gold of this run",
  ["instrun.gold.looted"] = "Looted gold: %s",
  ["instrun.gold.quality"] = "%s items: %s",
  ["instrun.gold.off"] = "not counted",
  ["instrun.gold.total"] = "Total value: %s",
  ["instrun.gold.items"] = "%d items looted",
  ["instrun.gold.unknown"] = "%d kinds of items not priced yet",
})
ns.AddLocale("deDE", {
  ["instrun.time"] = "Zeit %s",
  ["instrun.xp"] = "Mob-XP %s",
  ["instrun.rares"] = "Selten",
  ["instrun.optionalShort"] = "Opt.",
  ["instrun.close"] = "Für diesen Durchlauf ausblenden",
  ["instrun.restart"] = "Lauf neu starten",
  ["instrun.tip.boss"] = "Boss",
  ["instrun.tip.optional"] = "Optionaler Boss",
  ["instrun.tip.rare"] = "Seltener Gegner",
  ["instrun.tip.level"] = "Stufe %d",
  ["instrun.tip.killed"] = "Besiegt nach %s",
  ["instrun.tip.alive"] = "Noch nicht besiegt",
  ["instrun.tip.click"] = "Klicken zum Anvisieren",
  ["instrun.settings"] = "Fenstereinstellungen",
  ["instrun.menu.gold"] = "Goldanzeige",
  ["instrun.menu.looted"] = "Nur geplündertes Gold",
  ["instrun.menu.total"] = "Gesamtwert",
  ["instrun.menu.counts"] = "Items nach Verkaufspreis zählen",
  ["instrun.menu.q0"] = "Grau",
  ["instrun.menu.q1"] = "Weiß",
  ["instrun.menu.q2"] = "Grün",
  ["instrun.menu.q3"] = "Blau",
  ["instrun.gold.title"] = "Gold dieses Durchlaufs",
  ["instrun.gold.looted"] = "Geplündertes Gold: %s",
  ["instrun.gold.quality"] = "%s-Items: %s",
  ["instrun.gold.off"] = "nicht gezählt",
  ["instrun.gold.total"] = "Gesamtwert: %s",
  ["instrun.gold.items"] = "%d Items geplündert",
  ["instrun.gold.unknown"] = "%d Item-Arten noch ohne Preis",
})

local CELL, GAP, PAD, HEAD_H, STATS_H = 40, 6, 10, 22, 16
local WIDTH = 2 * PAD + WL.COLUMNS * CELL + (WL.COLUMNS - 1) * GAP
local RING = 3
local TICK = 1
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local SKULL = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"
local RAID_ICONS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
-- Silver elite marks of the game's own art, the first one the client knows is used.
local ELITE_ATLASES = { "nameplates-icon-elite-silver", "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Star" }

local frame, cells = nil, {}
local pending, armed, dragging = false, 0, false
local applied -- signature of the layout on show
local dismissed -- the run the player closed the window for
local eliteAtlas
local infoFor, info, wings = nil, {}, 0
local menu, waiting -- settings menu of the cog; waiting: items of the total still without a price

local function call(name, ...)
  local fn = rawget(_G, name)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, a, b = pcall(fn, ...)
  if ok then
    return a, b
  end
end

local function clock()
  return ns.CharRoster.Now()
end

local function settings()
  return ns.db and ns.db.settings or {}
end

local function savedTable()
  return ns.charDB and ns.charDB.instRunWindow
end

-- Silver is the gray of the text token: the contrast follows the theme and no color is fixed here.
local function silver()
  local r, g, b = Theme.color("text")
  local v = (r + g + b) / 3
  return v, v, v
end

local function nameOf(e)
  return ns.NpcNames.Get(e.npc, e.name)
end

-- Position -----------------------------------------------------------------------------------------------

local function applyPosition()
  local point, rel, x, y = WL.Position(savedTable())
  frame:ClearAllPoints()
  frame:SetPoint(point, UIParent, rel, x, y)
end

local function savePosition()
  if not ns.charDB then
    return
  end
  local point, _, rel, x, y = frame:GetPoint(1)
  ns.charDB.instRunWindow = { point = point, rel = rel, x = tonumber(x) or 0, y = tonumber(y) or 0 }
end

-- Portraits ----------------------------------------------------------------------------------------------

local function round(cell, tex)
  if type(cell.CreateMaskTexture) ~= "function" then
    return
  end
  local mask = cell:CreateMaskTexture()
  mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  mask:SetAllPoints(tex)
  tex:AddMaskTexture(mask)
end

local function pickEliteAtlas()
  if eliteAtlas == nil then
    eliteAtlas = false
    local api = rawget(_G, "C_Texture")
    local fn = type(api) == "table" and api.GetAtlasInfo
    for _, name in ipairs(type(fn) == "function" and ELITE_ATLASES or {}) do
      local ok, found = pcall(fn, name)
      if ok and found then
        eliteAtlas = name
        break
      end
    end
  end
  return eliteAtlas or nil
end

-- The portrait of a creature display id as a flat picture, a skull when the client cannot draw it.
local function setPortrait(tex, dp)
  local fn = rawget(_G, "SetPortraitTextureFromCreatureDisplayID")
  if type(fn) == "function" and type(dp) == "number" and dp > 0 and pcall(fn, tex, dp) then
    tex:SetTexCoord(0, 1, 0, 1)
    return
  end
  tex:SetTexture(SKULL)
  tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

local function showTip(cell)
  local e = cell.entry
  if not e then
    return
  end
  local kind = e.kind == "rare" and "instrun.tip.rare" or e.opt and "instrun.tip.optional" or "instrun.tip.boss"
  local lines = { { text = L[kind], color = "textSecondary" } }
  if e.lvl then
    lines[#lines + 1] = { text = string.format(L["instrun.tip.level"], e.lvl), color = "textSecondary" }
  end
  local run = ns.InstanceRun.Current()
  if e.killed then
    local from = run and run.started or e.killed
    lines[#lines + 1] =
      { text = string.format(L["instrun.tip.killed"], WL.FormatTime(e.killed - from)), color = "success" }
  else
    lines[#lines + 1] = { text = L["instrun.tip.alive"], color = "textMuted" }
    if cell.overlay and cell.overlay.macro then
      lines[#lines + 1] = { text = L["instrun.tip.click"], color = "textMuted" }
    end
  end
  W.Tooltip.Show(cell, { title = nameOf(e) or "?", lines = lines })
end

-- Colors and marks of one cell from its entry; follows the theme through ns.Bind.
local function paintCell(cell)
  local e = cell.entry
  if not e then
    return
  end
  local rare, dead = e.kind == "rare", e.killed ~= nil
  local r, g, b, a
  if rare then
    r, g, b = silver()
    a = 1
  elseif e.opt then
    r, g, b, a = Theme.color("textMuted", 0.75)
  else
    r, g, b, a = Theme.color("accent2")
  end
  cell.ring:SetColorTexture(r, g, b, dead and a * 0.6 or a)
  -- A rare in sight and still alive gets a faint glow in the color of interaction.
  cell.glow:SetShown(rare and e.seen ~= nil and not dead)
  cell.glow:SetColorTexture(Theme.color("accent2", 0.35))
  cell.icon:SetDesaturated(dead)
  cell.icon:SetAlpha(dead and 0.7 or 1)
  cell.mark:SetShown(dead)
  cell.badge:SetShown(rare)
  cell.optBg:SetShown(e.opt == true and not rare)
  cell.optText:SetShown(e.opt == true and not rare)
end

local function moneyText(copper)
  return ns.CostLogic.Format(copper) or "0"
end

-- Gold line -----------------------------------------------------------------------------------------------

local function showGoldTip()
  local run = ns.InstanceRun.Current()
  if not run then
    return
  end
  local cfg = settings()
  local loot = WL.Loot(run, cfg, ns.InstanceRun.ItemValue)
  local lines = { { text = string.format(L["instrun.gold.looted"], moneyText(loot.looted)), color = "textSecondary" } }
  for _, q in ipairs(WL.QUALITIES) do
    local on = WL.QualityOn(cfg, q)
    local value = moneyText(loot.byQuality[q])
    lines[#lines + 1] = {
      text = string.format(
        L["instrun.gold.quality"],
        L["instrun.menu.q" .. q],
        on and value or (value .. ", " .. L["instrun.gold.off"])
      ),
      color = on and "textSecondary" or "textMuted",
    }
  end
  lines[#lines + 1] = { text = string.format(L["instrun.gold.total"], moneyText(loot.total)), color = "text" }
  lines[#lines + 1] = { text = string.format(L["instrun.gold.items"], loot.items), color = "textMuted" }
  if loot.unknown > 0 then
    lines[#lines + 1] = { text = string.format(L["instrun.gold.unknown"], loot.unknown), color = "textMuted" }
  end
  W.Tooltip.Show(frame.goldHit, { title = L["instrun.gold.title"], lines = lines })
end

-- Settings menu of the cog ----------------------------------------------------------------------------------

local MENU_W, MENU_ROW, MENU_PAD = 300, 24, 8

local function setting(key, value)
  ns.Store.set("settings." .. key, value)
end

local function buildMenu()
  local m = CreateFrame("Frame", "FGInstanceRunMenu", UIParent)
  m:SetFrameStrata("DIALOG")
  m:SetClampedToScreen(true)
  m:EnableMouse(true)
  W.Fill(m, "surface", 1)
  W.Border(m, "accentDim", 1)
  m:Hide()
  m.rows = {}
  local function row(f, extra)
    f.indent, f.quality = extra and extra.indent or 0, extra and extra.quality
    m.rows[#m.rows + 1] = f
    return f
  end
  local function check(key, get, set, extra)
    return row(W.Checkbox(m, { key = key, get = get, set = set }), extra)
  end
  local function label(key)
    local t = W.Text(m, { role = "micro", color = "textSecondary", key = key })
    t.isLabel = true
    return row(t)
  end
  label("instrun.menu.gold")
  m.looted = check("instrun.menu.looted", function()
    return WL.GoldMode(settings()) == "looted"
  end, function()
    setting("instRunGoldMode", "looted")
  end)
  m.total = check("instrun.menu.total", function()
    return WL.GoldMode(settings()) == "total"
  end, function()
    setting("instRunGoldMode", "total")
  end)
  label("instrun.menu.counts").quality = -1
  for _, q in ipairs(WL.QUALITIES) do
    check("instrun.menu.q" .. q, function()
      return WL.QualityOn(settings(), q)
    end, function(v)
      setting(WL.QUALITY_KEYS[q], v == true)
    end, { indent = 16, quality = q })
  end
  m.ask = check("instrun.set.askReset", function()
    return settings().instRunAskReset ~= false
  end, function(v)
    setting("instRunAskReset", v == true)
  end)
  m.ask.gap = 8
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

-- Repaints the boxes and lays out the rows; the item qualities only show with the total value.
local function refreshMenu()
  if not (menu and menu:IsShown()) then
    return
  end
  local total = WL.GoldMode(settings()) == "total"
  local y = MENU_PAD
  for _, f in ipairs(menu.rows) do
    local hidden = f.quality ~= nil and not total
    f:SetShown(not hidden)
    if not hidden then
      y = y + (f.gap or 0)
      f:ClearAllPoints()
      f:SetPoint("TOPLEFT", menu, "TOPLEFT", MENU_PAD + f.indent, -y)
      f:SetWidth(MENU_W - 2 * MENU_PAD - f.indent)
      if f.Refresh then
        f:Refresh()
      end
      y = y + (f.isLabel and 18 or MENU_ROW)
    end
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

local function newCell()
  local cell = CreateFrame("Frame", nil, frame)
  cell:SetSize(CELL, CELL)
  cell:EnableMouse(true)
  cell.glow = cell:CreateTexture(nil, "BACKGROUND", nil, 0)
  cell.glow:SetPoint("CENTER")
  cell.glow:SetSize(CELL + 8, CELL + 8)
  cell.ring = cell:CreateTexture(nil, "BACKGROUND", nil, 1)
  cell.ring:SetAllPoints()
  cell.icon = cell:CreateTexture(nil, "ARTWORK")
  cell.icon:SetPoint("CENTER")
  cell.icon:SetSize(CELL - 2 * RING, CELL - 2 * RING)
  round(cell, cell.glow)
  round(cell, cell.ring)
  round(cell, cell.icon)
  cell.mark = W.Glyph(cell, "close", 28, "danger")
  cell.mark:SetPoint("CENTER")
  cell.badge = cell:CreateTexture(nil, "OVERLAY")
  cell.badge:SetSize(16, 16)
  cell.badge:SetPoint("TOPRIGHT", 4, 4)
  local atlas = pickEliteAtlas()
  if atlas then
    cell.badge:SetAtlas(atlas)
  else
    -- No silver elite art on this client: the star of the raid marks, drained of its color.
    cell.badge:SetTexture(RAID_ICONS)
    cell.badge:SetTexCoord(0, 0.25, 0, 0.25)
    cell.badge:SetDesaturated(true)
  end
  cell.optBg = cell:CreateTexture(nil, "OVERLAY")
  cell.optBg:SetPoint("BOTTOM", 0, 2)
  cell.optBg:SetSize(CELL - 10, 12)
  cell.optText = W.Text(cell, { role = "micro", color = "text", key = "instrun.optionalShort", justify = "CENTER" })
  cell.optText:SetPoint("CENTER", cell.optBg, "CENTER")
  ns.Bind(cell, function(c)
    c.optBg:SetColorTexture(Theme.color("surface2", 0.92))
    paintCell(c)
  end)
  cell:SetScript("OnEnter", showTip)
  cell:SetScript("OnLeave", ns.HideTooltip)
  return cell
end

-- Secure buttons -----------------------------------------------------------------------------------------

local function makeOverlay(cell)
  if cell.overlay then
    return cell.overlay
  end
  local overlay = ns.SecureOverlay.New(nil, { stay = true })
  if not overlay then
    return nil
  end
  overlay.frame:HookScript("OnEnter", function()
    showTip(cell)
  end)
  overlay.frame:HookScript("OnLeave", ns.HideTooltip)
  cell.overlay = overlay
  return overlay
end

-- Arms the buttons of the living entries and takes the others off. Out of combat only, in combat the buttons
-- keep what they had and the work waits for PLAYER_REGEN_ENABLED.
local function syncOverlays()
  if ns.InCombat() then
    pending = true
    return
  end
  armed = 0
  for _, cell in ipairs(cells) do
    local e = cell.entry
    local macro
    if e and not e.killed and not dragging and frame and frame:IsShown() and cell:IsShown() then
      macro = RFL.Macro(nameOf(e))
    end
    local overlay = cell.overlay or (macro and makeOverlay(cell))
    if overlay and overlay:Sync(cell, macro) then
      armed = armed + 1
    end
  end
end

-- Content ------------------------------------------------------------------------------------------------

local function signature(view)
  local ids = {}
  for _, list in ipairs({ view.bosses, view.rares }) do
    for _, e in ipairs(list) do
      ids[#ids + 1] = e.idx
    end
    ids[#ids + 1] = "|"
  end
  return table.concat(ids, ",") .. ":" .. WL.Scale(settings().instRunScale)
end

local function placeGrid(list, y, used)
  for i, e in ipairs(list) do
    used = used + 1
    local cell = cells[used] or newCell()
    cells[used] = cell
    cell.entry = e
    local col, row = (i - 1) % WL.COLUMNS, math.floor((i - 1) / WL.COLUMNS)
    cell:ClearAllPoints()
    cell:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + col * (CELL + GAP), -(y + row * (CELL + GAP)))
    setPortrait(cell.icon, e.dp)
    cell:Show()
  end
  return y + WL.Rows(#list) * (CELL + GAP), used
end

-- Cells, positions, scale and height. Moves portraits, so it waits while a button is armed in combat.
local function layout(view, sig)
  local scale = WL.Scale(settings().instRunScale)
  frame:SetScale(scale)
  local y = HEAD_H + 6 + 2 * STATS_H + 8
  local used
  y, used = placeGrid(view.bosses, y, 0)
  frame.rareLabel:SetShown(#view.rares > 0)
  if #view.rares > 0 then
    frame.rareLabel:ClearAllPoints()
    frame.rareLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
    y = y + 18
    y, used = placeGrid(view.rares, y, used)
  end
  for i = used + 1, #cells do
    cells[i].entry = nil
    cells[i]:Hide()
  end
  frame:SetHeight(y - GAP + PAD)
  applyPosition()
  applied = sig
end

local function numberText(n)
  local fn = rawget(_G, "BreakUpLargeNumbers")
  if type(fn) == "function" then
    local ok, text = pcall(fn, n)
    if ok and type(text) == "string" then
      return text
    end
  end
  return tostring(n)
end

local function updateClock(run, finalDead)
  frame.time:SetText(string.format(L["instrun.time"], WL.FormatTime(ns.InstanceRunLogic.Elapsed(run, clock()))))
  W.SetColor(frame.time, finalDead and "success" or "textSecondary")
end

-- Clock, XP and money, the entries' dead marks, the title.
local function paint(run, view)
  local byIdx = {}
  for _, list in ipairs({ view.bosses, view.rares }) do
    for _, e in ipairs(list) do
      byIdx[e.idx] = e
    end
  end
  for _, cell in ipairs(cells) do
    local fresh = cell.entry and byIdx[cell.entry.idx]
    if fresh then
      cell.entry.killed, cell.entry.seen = fresh.killed, fresh.seen
      paintCell(cell)
    end
  end
  updateClock(run, view.final ~= nil and run.killed[view.final] ~= nil)
  local atMax = call("IsPlayerAtEffectiveMaxLevel") == true
  frame.xp:SetShown(not atMax)
  frame.xp:SetText(string.format(L["instrun.xp"], numberText(run.xp or 0)))
  local cfg = settings()
  waiting = false
  if WL.GoldMode(cfg) == "total" then
    local loot = WL.Loot(run, cfg, ns.InstanceRun.ItemValue)
    frame.gold:SetText(moneyText(loot.copper))
    waiting = loot.unknown > 0
  else
    frame.gold:SetText(moneyText(run.money or 0))
  end
  W.SetText(frame.shell.titleText, nil, run.name or "")
end

local function build()
  frame = CreateFrame("Frame", "FGInstanceRunWindow", UIParent)
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:SetSize(WIDTH, 100)
  W.Fill(frame, "surface", 0.95)
  -- esc = false: a display window that stays on screen while the player fights, it closes with its button.
  frame.shell = ns.WindowShell.Attach(frame, { text = "", titleHeight = HEAD_H, shadow = true, esc = false })
  local bar = frame.shell.titleBar

  frame.close = W.Action(bar, {
    icon = "close",
    size = 18,
    tooltip = "instrun.close",
    onClick = function()
      dismissed = ns.InstanceRun.Current()
      M.Refresh()
    end,
  })
  frame.close:SetPoint("RIGHT", -2, 0)
  -- Data reset only (the overlays refresh out of combat through M.Refresh).
  frame.restart = W.Action(bar, {
    icon = "reset",
    size = 18,
    tooltip = "instrun.restart",
    onClick = function()
      ns.InstanceRun.Restart()
    end,
  })
  frame.restart:SetPoint("RIGHT", frame.close, "LEFT", -2, 0)
  frame.cog = W.Action(bar, {
    icon = "gear",
    size = 18,
    tooltip = "instrun.settings",
    opens = true,
    onClick = toggleMenu,
  })
  frame.cog:SetPoint("RIGHT", frame.restart, "LEFT", -2, 0)
  frame.shell.titleText:ClearAllPoints()
  frame.shell.titleText:SetPoint("LEFT", 8, 0)
  frame.shell.titleText:SetPoint("RIGHT", frame.cog, "LEFT", -4, 0)

  -- The buttons over the portraits cannot follow in combat, so the window does not move then or when locked.
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function()
    if ns.InCombat() or settings().instRunLocked == true then
      return
    end
    dragging = true
    syncOverlays()
    frame:StartMoving()
  end)
  bar:SetScript(
    "OnDragStop",
    ns.Wrap("instrun-move", function()
      if not dragging then
        return
      end
      frame:StopMovingOrSizing()
      dragging = false
      savePosition()
      syncOverlays()
    end)
  )

  frame.time = W.Text(frame, { role = "small", color = "textSecondary" })
  frame.time:SetPoint("TOPLEFT", PAD, -(HEAD_H + 6))
  frame.xp = W.Text(frame, { role = "small", color = "textSecondary", justify = "RIGHT" })
  frame.xp:SetPoint("TOPRIGHT", -PAD, -(HEAD_H + 6))
  frame.gold = W.Text(frame, { role = "small", color = "textSecondary" })
  frame.gold:SetPoint("TOPLEFT", PAD, -(HEAD_H + 6 + STATS_H))
  frame.goldHit = CreateFrame("Frame", nil, frame)
  frame.goldHit:SetPoint("TOPLEFT", frame.gold, "TOPLEFT")
  frame.goldHit:SetSize(WIDTH - 2 * PAD, STATS_H)
  frame.goldHit:EnableMouse(true)
  frame.goldHit:SetScript("OnEnter", showGoldTip)
  frame.goldHit:SetScript("OnLeave", ns.HideTooltip)
  frame.rareLabel = W.Text(frame, { role = "small", color = "textSecondary", key = "instrun.rares" })

  local acc = 0
  frame:SetScript("OnUpdate", function(_, dt)
    acc = acc + (tonumber(dt) or 0)
    if acc < TICK then
      return
    end
    acc = 0
    local run = ns.InstanceRun.Current()
    if run then
      local final = ns.InstanceRunLogic.FinalIdx(ns.InstanceRun.Roster())
      updateClock(run, final ~= nil and run.killed[final] ~= nil)
    end
  end)
  frame:Hide()
  return frame
end

-- The run the window shows now, nil when it must not show.
local function wanted()
  local run = ns.InstanceRun.Current()
  if not run or run == dismissed then
    return nil
  end
  local inside, kind = call("IsInInstance")
  if inside ~= true then
    return nil
  end
  if not WL.Allowed(settings(), kind, call("IsInGroup") == true) then
    return nil
  end
  return run
end

local function hide()
  if not (frame and frame:IsShown()) then
    return
  end
  if ns.InCombat() and armed > 0 then
    pending = true
    return
  end
  frame:Hide()
  syncOverlays()
end

function M.Refresh()
  local run = wanted()
  if not run then
    if menu then
      menu:Hide()
    end
    hide()
    return
  end
  if infoFor ~= run.instanceId then
    info, wings = WL.BossInfo(run.instanceId)
    infoFor = run.instanceId
  end
  local view = WL.View(ns.InstanceRun.Roster(), run, info, wings, { rares = settings().instRunRares ~= false })
  frame = frame or build()
  local sig = signature(view)
  if sig ~= applied then
    if ns.InCombat() and armed > 0 then
      pending = true
    else
      layout(view, sig)
    end
  end
  paint(run, view)
  if not frame:IsShown() then
    frame:Show()
  end
  syncOverlays()
  refreshMenu()
  if not ns.InCombat() then
    pending = false
  end
end

function M.Frame()
  return frame
end

function M.Cells()
  return cells
end

function M.Targets()
  local out = {}
  for _, cell in ipairs(cells) do
    if cell.overlay and cell.overlay.macro then
      out[#out + 1] = cell.overlay.frame
    end
  end
  return out
end

function M.Menu()
  return menu
end

function M.State()
  return pending, armed
end

ns.On("FG_INSTRUN_CHANGED", M.Refresh)
ns.On("FG_NPCNAME_LEARNED", function()
  if frame and frame:IsShown() then
    M.Refresh()
  end
end)
ns.On("GET_ITEM_INFO_RECEIVED", function()
  if waiting and frame and frame:IsShown() then
    M.Refresh()
  end
end)
ns.On("GROUP_ROSTER_UPDATE", M.Refresh)
ns.On("FG_SETTING_CHANGED", function(_, path)
  if type(path) == "string" and path:find("^settings%.instRun") then
    M.Refresh()
  end
end)
ns.On("PLAYER_REGEN_ENABLED", function()
  if pending then
    M.Refresh()
  end
end)
