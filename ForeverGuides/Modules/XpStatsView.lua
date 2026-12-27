-- Level statistics (ns.XpStats): one table with a row per level, a totals row and a block for the running
-- session, fed by ns.XpTracker.Levels() / Totals() / SessionState(). The same view is built twice: as a
-- section on the page "Experience bar" (Modules/XpBarPage.lua) and in a movable window that a left click on
-- the bar opens (XS.Toggle). Both follow FG_XP_LEVELS_CHANGED and a one second ticker while shown.
-- The window position lives in ns.db.frames.xpstats = { x, y }, nothing here touches protected frames.
local _, ns = ...
local W, L, U, Theme = ns.W, ns.L, ns.U, ns.Theme
local XL, XT = ns.XpLogic, ns.XpTracker

local XS = {}
ns.XpStats = XS

local TICK = 1
local ROW_H, HEAD_H, WIN_HEAD_H, PAD, GAP = 16, 18, 26, 12, 6
local WIN_H, WIN_MARGIN = 420, 80
local NONE = "-"

ns.AddLocale("enUS", {
  ["xpstats.title"] = "Level statistics",
  ["xpstats.section"] = "Level statistics",
  ["xpstats.hint"] = "Time and XP of every level, measured while you play. Hover a column title for its meaning.",
  ["xpstats.empty"] = "No level recorded yet.",
  ["xpstats.total"] = "Total",
  ["xpstats.session"] = "Session: active %s, idle %s, AFK %s, pauses %d, %s XP, %s XP/h",
  ["xpstats.state.running"] = "The session is running.",
  ["xpstats.state.manual"] = "The session is paused.",
  ["xpstats.state.idle"] = "Paused: no input for a while.",
  ["xpstats.state.afk"] = "Paused: marked as away.",
  ["xpstats.estimated"] = "Estimated: you joined this level part way or it was skipped, so the values are not measured.",
  ["xpstats.close"] = "Close",
  ["xpstats.col.level"] = "Level",
  ["xpstats.col.active"] = "Active",
  ["xpstats.col.idle"] = "Idle",
  ["xpstats.col.afk"] = "AFK",
  ["xpstats.col.xp"] = "XP",
  ["xpstats.col.xph"] = "XP/h",
  ["xpstats.col.kills"] = "Kills",
  ["xpstats.col.quest_xp"] = "Quest",
  ["xpstats.col.kill_xp"] = "Kill XP",
  ["xpstats.col.explore_xp"] = "Explore",
  ["xpstats.col.group_xp"] = "Group",
  ["xpstats.col.rested_gained"] = "Rested",
  ["xpstats.col.deaths"] = "Deaths",
  ["xpstats.col.played"] = "/played",
  ["xpstats.col.real"] = "Real",
  ["xpstats.tip.level"] = "The level. A ~ in front marks an estimated level.",
  ["xpstats.tip.active"] = "Active playing time on the level, without idle and AFK time.",
  ["xpstats.tip.idle"] = "Time without input that was left out of the active time.",
  ["xpstats.tip.afk"] = "Time marked as away that was left out of the active time.",
  ["xpstats.tip.xp"] = "XP gained on the level.",
  ["xpstats.tip.xph"] = "XP per active hour.",
  ["xpstats.tip.kills"] = "Kills that gave XP.",
  ["xpstats.tip.quest_xp"] = "XP from quests.",
  ["xpstats.tip.kill_xp"] = "XP from kills.",
  ["xpstats.tip.explore_xp"] = "XP from discovering new areas.",
  ["xpstats.tip.group_xp"] = "Kill XP gained in a group.",
  ["xpstats.tip.rested_gained"] = "Extra XP from the rested bonus.",
  ["xpstats.tip.deaths"] = "Deaths on the level.",
  ["xpstats.tip.played"] = "Time the game counted on the level (/played) from its start to the level up.",
  ["xpstats.tip.real"] = "Real time from the start of the level to the level up, offline time included.",
  ["xpbar.tip.click"] = "Click: level statistics",
  ["xpbar.menu.stats"] = "Level statistics",
})
ns.AddLocale("deDE", {
  ["xpstats.title"] = "Level-Statistik",
  ["xpstats.section"] = "Level-Statistik",
  ["xpstats.hint"] = "Zeit und EP jeder Stufe, gemessen während du spielst. Der Spaltentitel erklärt sich im Tooltip.",
  ["xpstats.empty"] = "Noch keine Stufe erfasst.",
  ["xpstats.total"] = "Gesamt",
  ["xpstats.session"] = "Sitzung: aktiv %s, Leerlauf %s, AFK %s, Pausen %d, %s EP, %s EP/Std",
  ["xpstats.state.running"] = "Die Sitzung läuft.",
  ["xpstats.state.manual"] = "Die Sitzung ist pausiert.",
  ["xpstats.state.idle"] = "Pausiert: länger keine Eingabe.",
  ["xpstats.state.afk"] = "Pausiert: als abwesend markiert.",
  ["xpstats.estimated"] = "Geschätzt: Du bist mitten in der Stufe eingestiegen oder sie wurde übersprungen, die Werte sind nicht gemessen.",
  ["xpstats.close"] = "Schließen",
  ["xpstats.col.level"] = "Stufe",
  ["xpstats.col.active"] = "Aktiv",
  ["xpstats.col.idle"] = "Leerlauf",
  ["xpstats.col.afk"] = "AFK",
  ["xpstats.col.xp"] = "EP",
  ["xpstats.col.xph"] = "EP/Std",
  ["xpstats.col.kills"] = "Kills",
  ["xpstats.col.quest_xp"] = "Quest",
  ["xpstats.col.kill_xp"] = "Kill-EP",
  ["xpstats.col.explore_xp"] = "Erkunden",
  ["xpstats.col.group_xp"] = "Gruppe",
  ["xpstats.col.rested_gained"] = "Ausgeruht",
  ["xpstats.col.deaths"] = "Tode",
  ["xpstats.col.played"] = "/played",
  ["xpstats.col.real"] = "Echtzeit",
  ["xpstats.tip.level"] = "Die Stufe. Eine Tilde davor markiert eine geschätzte Stufe.",
  ["xpstats.tip.active"] = "Aktive Spielzeit auf der Stufe, ohne Leerlauf und AFK.",
  ["xpstats.tip.idle"] = "Zeit ohne Eingabe, die aus der aktiven Zeit herausgerechnet wurde.",
  ["xpstats.tip.afk"] = "Als abwesend markierte Zeit, die aus der aktiven Zeit herausgerechnet wurde.",
  ["xpstats.tip.xp"] = "EP auf der Stufe.",
  ["xpstats.tip.xph"] = "EP pro aktiver Stunde.",
  ["xpstats.tip.kills"] = "Kills, die EP gegeben haben.",
  ["xpstats.tip.quest_xp"] = "EP aus Quests.",
  ["xpstats.tip.kill_xp"] = "EP aus Kills.",
  ["xpstats.tip.explore_xp"] = "EP aus dem Entdecken neuer Gebiete.",
  ["xpstats.tip.group_xp"] = "Kill-EP, die du in einer Gruppe bekommen hast.",
  ["xpstats.tip.rested_gained"] = "Zusätzliche EP durch den Ausgeruht-Bonus.",
  ["xpstats.tip.deaths"] = "Tode auf der Stufe.",
  ["xpstats.tip.played"] = "Vom Spiel gezählte Zeit (/played) vom Start der Stufe bis zum Aufstieg.",
  ["xpstats.tip.real"] = "Echte Zeit vom Start der Stufe bis zum Aufstieg, Offlinezeit inklusive.",
  ["xpbar.tip.click"] = "Klick: Level-Statistik",
  ["xpbar.menu.stats"] = "Level-Statistik",
})

-- id, width in px (before the font ratio), kind: "time" | "int" | "xph" | "played" | "real".
local COLS = {
  { id = "level", w = 50 },
  { id = "active", w = 76, kind = "time" },
  { id = "idle", w = 76, kind = "time" },
  { id = "afk", w = 76, kind = "time" },
  { id = "xp", w = 62, kind = "int" },
  { id = "xph", w = 58, kind = "xph" },
  { id = "kills", w = 50, kind = "int" },
  { id = "quest_xp", w = 62, kind = "int" },
  { id = "kill_xp", w = 62, kind = "int" },
  { id = "explore_xp", w = 62, kind = "int" },
  { id = "group_xp", w = 62, kind = "int" },
  { id = "rested_gained", w = 62, kind = "int" },
  { id = "deaths", w = 44, kind = "int" },
  { id = "played", w = 76, kind = "played" },
  { id = "real", w = 76, kind = "real" },
}
XS.COLUMNS = COLS

local function finite(v)
  return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function span(from, to)
  if finite(from) and finite(to) and to >= from then
    return to - from
  end
end

local function time(seconds)
  return finite(seconds) and XL.Duration(seconds) or NONE
end

-- The /played time between the start and the end of a level, nil while one of them is unknown.
local function playedOf(rec)
  return span(rec.playedStart, rec.playedEnd)
end

-- Real time from start to end of a level, the open level counts up to now.
local function realOf(rec, now)
  return span(rec.startedAt, rec.endedAt or now)
end

local function xphOf(rec)
  if finite(rec.active) and rec.active >= XL.MIN_RATE_SECONDS then
    return rec.xp / rec.active * 3600
  end
end

local function cell(col, value)
  if not finite(value) then
    return NONE
  end
  if col.kind == "time" or col.kind == "played" or col.kind == "real" then
    return time(value)
  end
  return XL.Number(value, 0)
end

-- The texts of one row, keyed by column id. `values` holds the numbers per column id.
local function texts(values, level)
  local out = { level = level }
  for _, col in ipairs(COLS) do
    if col.id ~= "level" then
      out[col.id] = cell(col, values[col.id])
    end
  end
  return out
end

local function valuesOf(rec, now)
  local v = {}
  for _, field in ipairs(XL.LEVEL_FIELDS) do
    v[field] = rec[field]
  end
  v.xph, v.played, v.real = xphOf(rec), playedOf(rec), realOf(rec, now)
  return v
end

-- The rows of the table, the totals and the session lines as plain data:
-- { rows = { { level, current, estimated, cells } }, totals = cells, session = text, state = text }.
function XS.Model()
  local now, list, cur = U.now(), XT.Levels(), XT.CurrentLevelStats()
  local rows, played, real = {}, 0, 0
  for i, rec in ipairs(list) do
    local label = (rec.estimated and "~" or "") .. rec.level
    rows[i] = {
      level = rec.level,
      current = cur ~= nil and rec.level == cur.level,
      estimated = rec.estimated == true,
      cells = texts(valuesOf(rec, now), label),
    }
    played = played + (playedOf(rec) or 0)
    real = real + (realOf(rec, now) or 0)
  end
  local t = XT.Totals()
  local tv = {}
  for _, field in ipairs(XL.LEVEL_FIELDS) do
    tv[field] = t[field]
  end
  tv.xph, tv.played, tv.real = t.xph, played, real
  local s = XT.SessionState()
  local state = s.running and "running" or (s.cause or "manual")
  return {
    rows = rows,
    totals = texts(tv, L["xpstats.total"]),
    session = string.format(
      L["xpstats.session"],
      time(s.active),
      time(s.idle or 0),
      time(s.afk or 0),
      s.pauses or 0,
      XL.Number(s.gained or 0, 0),
      s.xph and XL.Number(s.xph, 0) or NONE
    ),
    state = L["xpstats.state." .. state] or L["xpstats.state.manual"],
  }
end

-- Table widgets ----------------------------------------------------------------------------------------

local function newCells(parent, color)
  local cells = {}
  for i = 1, #COLS do
    cells[i] = W.Text(parent, {
      text = "",
      role = "small",
      color = color,
      justify = i == 1 and "LEFT" or "RIGHT",
    })
  end
  return cells
end

local function placeCells(row, widths)
  local x = 0
  for i, fs in ipairs(row.cells) do
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", row, "TOPLEFT", x, -2)
    fs:SetWidth(widths[i])
    x = x + widths[i] + GAP
  end
end

local function newHeader(parent)
  local header = CreateFrame("Frame", nil, parent)
  header.cells, header.hits = newCells(header, "textMuted"), {}
  for i, col in ipairs(COLS) do
    header.cells[i]:SetText(L["xpstats.col." .. col.id])
    -- A plain frame over the title carries the tooltip with the meaning of the column.
    local hit = CreateFrame("Frame", nil, header)
    hit:EnableMouse(true)
    hit:SetScript("OnEnter", function(self)
      ns.ShowTooltip(self, L["xpstats.col." .. col.id], L["xpstats.tip." .. col.id])
    end)
    hit:SetScript("OnLeave", ns.HideTooltip)
    header.hits[i] = hit
  end
  return header
end

local function newRow(parent)
  local row = CreateFrame("Frame", nil, parent)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  ns.Bind(row.bg, function(tex)
    tex:SetColorTexture(Theme.fillColor("hover"))
  end)
  row.cells = newCells(row, "textSecondary")
  -- Over the level column: the tooltip of an estimated level.
  row.hit = CreateFrame("Frame", nil, row)
  row.hit:EnableMouse(true)
  row.hit:SetScript("OnEnter", function(self)
    if row.estimated then
      ns.ShowTooltip(self, L["xpstats.title"], L["xpstats.estimated"])
    end
  end)
  row.hit:SetScript("OnLeave", ns.HideTooltip)
  return row
end

local function paintRow(row, data, color)
  for i, col in ipairs(COLS) do
    local fs = row.cells[i]
    fs:SetText(data.cells[col.id])
    fs.fgColor = color
    fs:SetTextColor(Theme.color(color))
  end
  row.estimated = data.estimated
  row.bg:SetShown(data.current == true)
end

local function widthsOf()
  local ratio = Theme.fontRatio("ui") or 1
  local widths, total = {}, 0
  for i, col in ipairs(COLS) do
    widths[i] = math.floor(col.w * ratio + 0.5)
    total = total + widths[i] + GAP
  end
  return widths, total - GAP
end

local views = {}

-- Builds the view into the stack of `view` (ns.NewPageView): hint, session lines, table. Returns the
-- section { refresh, table, session, rows } and refreshes it from the model.
function XS.Build(view, opts)
  opts = opts or {}
  local section = { rows = {} }
  if opts.hint ~= false then
    ns.AddParagraph(view, "xpstats.hint", { role = "micro", color = "textMuted" })
  end
  section.session = W.Text(view.content, { text = "", role = "ui", color = "text", wrap = true })
  view.stack:Add(section.session, { gap = 2 })
  section.state = W.Text(view.content, { text = "", role = "small", color = "textSecondary", wrap = true })
  view.stack:Add(section.state, { gap = 8 })

  local hs = W.HScrollArea(view.content, { passTo = view.area })
  local header = newHeader(hs.content)
  local totals = newRow(hs.content)
  totals.bg:SetShown(false)
  for _, fs in ipairs(totals.cells) do
    fs.fgColor = "accent2"
  end
  section.table, section.header, section.totals = hs, header, totals
  section.empty = ns.AddParagraph(view, "xpstats.empty", { role = "text", color = "textSecondary" })

  local data = { rows = {} }
  local lastWidth = 1
  function hs:fgGridLayout(width)
    lastWidth = width
    local widths, contentW = widthsOf()
    local n = #data.rows
    header:ClearAllPoints()
    header:SetPoint("TOPLEFT", hs.content, "TOPLEFT", 0, 0)
    header:SetSize(contentW, HEAD_H)
    placeCells(header, widths)
    for i, hit in ipairs(header.hits) do
      hit:SetAllPoints(header.cells[i])
    end
    local y = HEAD_H
    for i = 1, n do
      local row = section.rows[i]
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", hs.content, "TOPLEFT", 0, -y)
      row:SetSize(contentW, ROW_H)
      placeCells(row, widths)
      row.hit:SetPoint("TOPLEFT", row.cells[1], "TOPLEFT", 0, 0)
      row.hit:SetSize(widths[1], ROW_H)
      y = y + ROW_H
    end
    totals:ClearAllPoints()
    totals:SetPoint("TOPLEFT", hs.content, "TOPLEFT", 0, -(y + 4))
    totals:SetSize(contentW, ROW_H)
    placeCells(totals, widths)
    totals.hit:SetSize(1, 1)
    return hs:SetLayout(width, contentW, y + 4 + ROW_H)
  end
  view.stack:Add(hs, { gap = 8 })

  function section.refresh()
    local before = #data.rows
    data = XS.Model()
    section.data = data
    W.SetText(section.session, nil, data.session)
    W.SetText(section.state, nil, data.state)
    for i, d in ipairs(data.rows) do
      local row = section.rows[i]
      if not row then
        row = newRow(hs.content)
        section.rows[i] = row
      end
      paintRow(row, d, d.current and "text" or "textSecondary")
      row:Show()
    end
    for i = #data.rows + 1, #section.rows do
      section.rows[i]:Hide()
    end
    paintRow(totals, { cells = data.totals }, "accent2")
    local has = #data.rows > 0
    hs:SetShown(has)
    section.empty:SetShown(not has)
    if before ~= #data.rows then
      hs:fgGridLayout(lastWidth)
    end
    view:Layout()
  end

  -- A plain frame ticks while the view is shown, the live row and the session lines follow.
  local tick = CreateFrame("Frame", nil, view.content)
  section.tick = tick
  local elapsed = 0
  tick:SetScript(
    "OnUpdate",
    ns.Wrap("xpstats-tick", function(_, dt)
      elapsed = elapsed + dt
      if elapsed >= TICK then
        elapsed = 0
        section.refresh()
      end
    end)
  )
  views[#views + 1] = section
  section.refresh()
  return section
end

ns.On("FG_XP_LEVELS_CHANGED", function()
  for _, section in ipairs(views) do
    if section.table:IsVisible() then
      ns.Safe("xpstats-refresh", section.refresh)
    end
  end
end)

-- Window ------------------------------------------------------------------------------------------------

local frame

local function frameDb()
  local frames = ns.db.frames
  if type(frames.xpstats) ~= "table" then
    frames.xpstats = {}
  end
  return frames.xpstats
end

local function place(f)
  local db = frameDb()
  f:ClearAllPoints()
  if finite(db.x) and finite(db.y) then
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.x, db.y)
  else
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  end
end

local function savePosition(f)
  local left, top = f:GetLeft(), f:GetTop()
  if left and top then
    local db = frameDb()
    db.x, db.y = left, top
  end
end

local function create()
  local f = CreateFrame("Frame", "FGXpStatsWindow", UIParent)
  f:SetFrameStrata("DIALOG")
  f:SetToplevel(true)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  ns.Bind(f.bg, function(tex)
    tex:SetColorTexture(Theme.fillColor("surface"))
  end)
  -- The shell registers the window for Esc and makes the title strip the drag handle.
  f.shell = ns.WindowShell.Attach(f, { title = "xpstats.title", titleHeight = WIN_HEAD_H, shadow = true })
  f.bar, f.title = f.shell.titleBar, f.shell.titleText
  f.bar:HookScript("OnDragStop", function()
    savePosition(f)
  end)
  f.close = W.Action(f.bar, { icon = "close", size = 18, tooltip = "xpstats.close" })
  f.close:SetPoint("RIGHT", -2, 0)
  f.close:SetScript(
    "OnClick",
    ns.Wrap("xpstats-close", function()
      f:Hide()
    end)
  )
  f.title:SetPoint("RIGHT", f.close, "LEFT", -4, 0)

  local body = CreateFrame("Frame", nil, f)
  body:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(WIN_HEAD_H + 6))
  body:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, PAD)
  f.view = ns.NewPageView(body)
  f.section = XS.Build(f.view, { hint = false })
  local _, contentW = widthsOf()
  local screen = UIParent:GetWidth() or 1920
  f:SetSize(math.max(300, math.min(contentW + 2 * PAD + 40, screen - WIN_MARGIN)), WIN_H)
  f:HookScript("OnShow", function()
    f.section.refresh()
  end)
  f:Hide()
  place(f)
  return f
end

function XS.Frame()
  return frame
end

function XS.IsShown()
  return frame ~= nil and frame:IsShown()
end

function XS.Open()
  if not frame then
    frame = create()
  end
  place(frame)
  frame:Show()
  frame:Raise()
end

function XS.Hide()
  if frame then
    frame:Hide()
  end
end

function XS.Toggle()
  if XS.IsShown() then
    XS.Hide()
  else
    XS.Open()
  end
end
