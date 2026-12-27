-- Spawn areas of creatures on Blizzard's world map (WorldMapFrame): the hunted item of the farm session marks
-- the areas of the open-world creatures that drop it (strongest rate first), "Show on map" in the farm page
-- marks a creature or the creatures of an item. Zone maps show the grid cells merged into rectangles; continent
-- and world maps show the same areas through the rectangle of the zone on that map, never smaller than
-- FarmAreasLogic.MIN_PX on the screen. The textures are one pool in one mouse-free frame on the canvas; they are
-- laid out again only when the map, the zoom or the canvas size changes (messages of WorldMapLinks.lua), the
-- hover text comes from the cursor handler of the map, so there is no OnUpdate. Nothing is drawn in instances.
local _, ns = ...
local L, WML, FA, WL = ns.L, ns.WorldMapLinks, ns.FarmAreasLogic, ns.WorldMapGatherLogic

local M = {}
ns.FarmAreas = M

ns.AddLocale("enUS", {
  ["farmareas.tip"] = "Farm area",
  ["farmareas.show"] = "Show on map",
  ["farmareas.show.tip"] = "Marks the spawn areas on the world map.",
  ["farmareas.show.none"] = "No spawn areas known for this.",
  ["farmareas.shown"] = "Spawn areas of %d creatures are marked on the world map.",
  ["farmareas.off"] = "Farm areas on the map are switched off in the settings.",
  ["farmareas.clear"] = "Remove map marking",
  ["farmareas.cleared"] = "Map marking removed.",
})
ns.AddLocale("deDE", {
  ["farmareas.tip"] = "Farmgebiet",
  ["farmareas.show"] = "Auf Karte zeigen",
  ["farmareas.show.tip"] = "Markiert die Spawngebiete auf der Weltkarte.",
  ["farmareas.show.none"] = "Dafür sind keine Spawngebiete bekannt.",
  ["farmareas.shown"] = "Die Spawngebiete von %d Gegnern sind auf der Weltkarte markiert.",
  ["farmareas.off"] = "Farmgebiete auf der Karte sind in den Einstellungen ausgeschaltet.",
  ["farmareas.clear"] = "Kartenmarkierung entfernen",
  ["farmareas.cleared"] = "Kartenmarkierung entfernt.",
})

local REPAINT = 0.05
local COLOR = { 0.05, 0.55, 0.15, 0.4 }
local EDGE_COLOR = { 0.3, 1, 0.4, 1 }
local EDGE_PX = 2

-- manual: what the player asked for { key, mobs = { { id, rate } }, itemId }; dismissed: the hunted item whose marking
-- was removed; lastTarget: the hunted item seen last.
local manual, dismissed, lastTarget
local selCache, plan, host, hovering, hoverKey
local pool, edgePool = {}, {}

local function enabled()
  return ns.Store.get("settings.farmAreas") ~= false
end
M.Enabled = enabled

local function readable(v)
  return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

local function inInstance()
  local fn = rawget(_G, "IsInInstance")
  if type(fn) ~= "function" then
    return false
  end
  local ok, value = pcall(fn)
  return ok and value == true
end

local function huntedItem()
  return ns.FarmHunt and ns.FarmHunt.Item() or nil
end

-- What is marked now: { key, mobs, itemId } or nil. The creatures of the hunted item are looked up once per item.
local function selection()
  local D = ns.ItemSourcesData
  if not D.Ensure() then
    return nil
  end
  if manual then
    return manual
  end
  local item = huntedItem()
  if not item or item == dismissed then
    return nil
  end
  if not (selCache and selCache.itemId == item) then
    selCache = { key = "i" .. item, itemId = item, mobs = FA.MobsForItem(D, item) }
  end
  return selCache
end

local function marksOf(sel)
  local D, marks = ns.ItemSourcesData, {}
  for _, entry in ipairs(sel.mobs) do
    local mob = D.Mob(entry.id)
    marks[#marks + 1] = {
      id = entry.id,
      name = D.MobName(entry.id) or tostring(entry.id),
      minLevel = mob and mob.minLevel,
      maxLevel = mob and mob.maxLevel,
      rate = entry.rate,
      itemName = sel.itemId and D.ItemName(sel.itemId) or nil,
    }
  end
  return marks
end

-- Rectangle of a zone on a continent or world map: the client's own, the world map also through the continent.
local function rectOf(zone, mapId)
  if mapId == ns.MapWorld.WORLD_ID then
    return ns.MapWorld.WorldRect(zone)
  end
  return ns.MapWorld.Rect(WML.CApi("GetMapRectOnMap", zone, mapId))
end

local function buildPlan(sel, id)
  local D = ns.ItemSourcesData
  return FA.Plan(marksOf(sel), id, WML.MapType(id), D.Grid(), function(mobId, zone)
    return D.Areas(mobId, zone)
  end, function(mobId)
    local mob = D.Mob(mobId)
    return mob and mob.zones or {}
  end, rectOf)
end

-- Drawing ------------------------------------------------------------------------------------------------

local function hideFrom(from, list)
  list = list or pool
  for i = from, #list do
    list[i]:Hide()
  end
end

local function release()
  plan = nil
  hideFrom(1)
  hideFrom(1, edgePool)
  if host then
    host:Hide()
  end
  if hovering then
    hovering = nil
    hoverKey = nil
    ns.HideTooltip()
  end
end

local function ensureHost(canvas)
  if not host then
    host = CreateFrame("Frame", nil, canvas)
    host:SetAllPoints(canvas)
    host:EnableMouse(false)
    WML.TrackLevel(host, canvas, "spots")
  end
  return host
end

-- Pool textures laid out for the plan on a canvas of w by h units, kept at the minimum size on the screen.
local function layout(canvas)
  local w, h = canvas:GetWidth(), canvas:GetHeight()
  if not (readable(w) and readable(h) and w > 0 and h > 0) then
    release()
    return
  end
  local unit = WL.Unit(WML.CanvasScale())
  local minW, minH = FA.MinFractions(w, h, unit)
  ensureHost(canvas)
  local drawn = {}
  for i, rect in ipairs(plan.rects) do
    local r = FA.Expand(rect, minW, minH)
    drawn[i] = r
    local tex = pool[i]
    if not tex then
      tex = host:CreateTexture(nil, "ARTWORK")
      tex:SetColorTexture(COLOR[1], COLOR[2], COLOR[3], COLOR[4])
      pool[i] = tex
    end
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", host, "TOPLEFT", r.x0 * w, -r.y0 * h)
    tex:SetPoint("BOTTOMRIGHT", host, "TOPLEFT", r.x1 * w, -r.y1 * h)
    tex:Show()
  end
  -- Outline of the outer edge, EDGE_PX screen px thick whatever the zoom, centered on the edge.
  local half = EDGE_PX * unit / 2
  local edges = FA.Edges(drawn)
  for i, e in ipairs(edges) do
    local tex = edgePool[i]
    if not tex then
      tex = host:CreateTexture(nil, "ARTWORK", nil, 1)
      tex:SetColorTexture(EDGE_COLOR[1], EDGE_COLOR[2], EDGE_COLOR[3], EDGE_COLOR[4])
      edgePool[i] = tex
    end
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", host, "TOPLEFT", e.x0 * w - half, -e.y0 * h + half)
    tex:SetPoint("BOTTOMRIGHT", host, "TOPLEFT", e.x1 * w + half, -e.y1 * h - half)
    tex:Show()
  end
  hideFrom(#edges + 1, edgePool)
  hideFrom(#plan.rects + 1)
  host:SetShown(#plan.rects > 0)
end

local function mapShown(map)
  local ok, value = pcall(map.IsShown, map)
  return ok and value == true
end

-- force: the selection changed, the plan is built again; else only a new map builds one.
function M.Paint(force)
  local map = WML.Map()
  if not map or not ns.ProtectedAllowed(map) then
    return
  end
  local canvas = WML.Canvas()
  local sel = canvas and enabled() and not inInstance() and mapShown(map) and selection()
  local id = sel and WML.MapID()
  if not id then
    release()
    return
  end
  if force or not plan or plan.map ~= id or plan.key ~= sel.key then
    plan = buildPlan(sel, id)
    plan.key = sel.key
  end
  layout(canvas)
end

-- State for the tests and /fg mapdiag: { rects, textures, shown, edges, marks, map }.
function M.State()
  local shown = 0
  for _, tex in ipairs(pool) do
    if tex:IsShown() then
      shown = shown + 1
    end
  end
  local edgeShown = 0
  for _, tex in ipairs(edgePool) do
    if tex:IsShown() then
      edgeShown = edgeShown + 1
    end
  end
  return {
    rects = plan and #plan.rects or 0,
    textures = #pool,
    shown = shown,
    edges = edgeShown,
    marks = plan and #plan.marks or 0,
    map = plan and plan.map,
  }
end

function M.Plan()
  return plan
end

-- Hover ------------------------------------------------------------------------------------------------

local function lineOf(mark)
  local FP = ns.FarmPageLogic
  local parts = { mark.name }
  local level = FP.LevelText(mark.minLevel, mark.maxLevel)
  if level then
    parts[#parts + 1] = string.format(L["farmpage.level"], level)
  end
  local rate = FP.RateText(mark.rate, L["farmpage.decimal"])
  if rate then
    parts[#parts + 1] = (mark.itemName and (mark.itemName .. ": ") or "") .. rate
  end
  return table.concat(parts, ", ")
end

-- Runs for the map's cursor handler: shows the creatures whose area holds the cursor, only when that set changes.
local function onCursor()
  local map, canvas = WML.Map(), WML.Canvas()
  local visible = plan and host and host:IsShown() and #plan.rects > 0 and canvas
  local hits = {}
  if visible then
    local ok, nx, ny = pcall(map.GetNormalizedCursorPosition, map)
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if ok and readable(nx) and readable(ny) and readable(w) and readable(h) and w > 0 and h > 0 then
      local minW, minH = FA.MinFractions(w, h, WL.Unit(WML.CanvasScale()))
      hits = FA.Hit(plan, nx, ny, minW, minH)
    end
  end
  local ids = {}
  for i, mark in ipairs(hits) do
    ids[i] = mark.id
  end
  local key = table.concat(ids, ",")
  if key == hoverKey then
    return
  end
  hoverKey = key
  if #hits == 0 then
    if hovering then
      hovering = nil
      ns.HideTooltip()
    end
    return
  end
  local lines = {}
  for i, mark in ipairs(hits) do
    lines[i] = lineOf(mark)
  end
  hovering = true
  ns.ShowTooltip(canvas, L["farmareas.tip"], table.concat(lines, "\n"))
end

WML.OnCursor(function()
  if plan or hovering then
    onCursor()
  end
end)

-- Control ------------------------------------------------------------------------------------------------

local function changed()
  ns.Emit("FG_FARM_AREAS_CHANGED")
  ns.Safe("farmareas-paint", M.Paint, true)
end

-- Marks the areas of creatures ({ { id, rate } }) for the item itemId (nil: no item in the hover text).
-- Returns the number of creatures with a spawn area, 0 when nothing was marked, false when the switch is off.
function M.Show(mobs, itemId)
  if not enabled() then
    return false
  end
  local D = ns.ItemSourcesData
  local located = {}
  for _, entry in ipairs(mobs) do
    if FA.HasAreas(D, entry.id) then
      located[#located + 1] = entry
    end
  end
  if #located == 0 then
    return 0
  end
  local ids = {}
  for i, entry in ipairs(located) do
    ids[i] = entry.id
  end
  lastTarget = huntedItem()
  manual = { key = "m" .. table.concat(ids, ",") .. ":" .. tostring(itemId), mobs = located, itemId = itemId }
  changed()
  return #located
end

-- All open-world creatures of an item, strongest rate first.
function M.ShowItem(itemId)
  return M.Show(FA.MobsForItem(ns.ItemSourcesData, itemId), itemId)
end

function M.ShowMob(mobId, itemId, rate)
  return M.Show({ { id = mobId, rate = rate } }, itemId)
end

-- Takes the marking away, the hunted item's too (until the hunted item changes).
function M.Clear()
  manual, lastTarget = nil, huntedItem()
  dismissed = lastTarget
  changed()
end

function M.Active()
  return enabled() and selection() ~= nil
end

-- Events ------------------------------------------------------------------------------------------------

ns.On("FG_FARM_CHANGED", function()
  local target = huntedItem()
  if target ~= lastTarget then
    lastTarget, manual, dismissed = target, nil, nil
    changed()
  end
end)

ns.On("FG_WORLDMAP_VIEW", function(_, kind)
  if kind == "map" then
    ns.Safe("farmareas-paint", M.Paint, false)
  elseif kind == "hide" then
    release()
  elseif kind == "scale" or kind == "size" then
    ns.Debounce("farmareas-" .. kind, REPAINT, function()
      M.Paint(false)
    end)
  end
end)

ns.On("FG_SETTING_CHANGED", function(_, path)
  if path == "settings.farmAreas" then
    changed()
  end
end)

ns.On("PLAYER_ENTERING_WORLD", function()
  ns.Safe("farmareas-paint", M.Paint, true)
end)
