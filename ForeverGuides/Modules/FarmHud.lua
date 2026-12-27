-- Farm HUD: the real minimap enlarged over the middle of the screen, behind the user interface, without mouse,
-- with the terrain faded or switched off. Only the real minimap draws the blips of the game (ore and herbs of
-- the active tracking), so it is moved and not copied; our pins are its children and grow with it. The logic
-- is Modules/FarmHudLogic.lua.
--
-- Moving a Blizzard frame can touch its layout code, so this is strictly on demand (/fg farmhud, the key
-- binding), never on login, and only outside of combat. Before anything is touched the whole state of the
-- minimap is cached; it is put back step by step (each in its own pcall) when the HUD goes off, in
-- instances, during a loading screen, at logout and when a step fails. Combat only shows or hides our
-- own frames. docs/TAINT-AUDIT.md lists what is touched.
--
-- The HUD, its overlay and our pins take no mouse, so clicks go through to the world (the rare pins take clicks
-- only while the key of farmHudRareClick is held). The tooltips of our spot
-- symbols come from a cursor poll (Modules/FarmHudTip.lua) that runs only while the cursor is over the HUD.
local _, ns = ...
local FH, Layer = ns.FarmHudLogic, ns.MinimapLayer
local Theme = ns.Theme
local readable, call, flag, secret = Layer.Readable, Layer.Call, Layer.Flag, Layer.Secret

local H = {}
ns.FarmHud = H

ns.AddLocale("enUS", {
  ["farmhud.on"] = "Farm HUD on.",
  ["farmhud.off"] = "Farm HUD off.",
  ["farmhud.waitOn"] = "Farm HUD switches on after combat.",
  ["farmhud.waitOff"] = "Farm HUD is hidden. The minimap goes back after combat.",
  ["farmhud.waitInstance"] = "Farm HUD is on and appears again outside of instances.",
  ["farmhud.failed"] = "Farm HUD could not start (%s). The minimap is back in its place.",
  ["farmhud.usage"] = "/fg farmhud [on | off]",
  ["farmhud.dir.N"] = "N",
  ["farmhud.dir.E"] = "E",
  ["farmhud.dir.S"] = "S",
  ["farmhud.dir.W"] = "W",
  ["binding.farmHud"] = "Farm HUD on or off",
  ["binding.farmHudZoomIn"] = "Farm HUD zoom in",
  ["binding.farmHudZoomOut"] = "Farm HUD zoom out",
  ["binding.farmHudBigger"] = "Farm HUD bigger",
  ["binding.farmHudSmaller"] = "Farm HUD smaller",
})
ns.AddLocale("deDE", {
  ["farmhud.on"] = "Farm-HUD an.",
  ["farmhud.off"] = "Farm-HUD aus.",
  ["farmhud.waitOn"] = "Farm-HUD schaltet sich nach dem Kampf ein.",
  ["farmhud.waitOff"] = "Farm-HUD ist ausgeblendet. Die Minimap kehrt nach dem Kampf zurück.",
  ["farmhud.waitInstance"] = "Farm-HUD ist an und erscheint außerhalb von Instanzen wieder.",
  ["farmhud.failed"] = "Farm-HUD konnte nicht starten (%s). Die Minimap ist wieder an ihrem Platz.",
  ["farmhud.usage"] = "/fg farmhud [an | aus]",
  ["farmhud.dir.N"] = "N",
  ["farmhud.dir.E"] = "O",
  ["farmhud.dir.S"] = "S",
  ["farmhud.dir.W"] = "W",
  ["binding.farmHud"] = "Farm-HUD ein oder aus",
  ["binding.farmHudZoomIn"] = "Farm-HUD hineinzoomen",
  ["binding.farmHudZoomOut"] = "Farm-HUD herauszoomen",
  ["binding.farmHudBigger"] = "Farm-HUD größer",
  ["binding.farmHudSmaller"] = "Farm-HUD kleiner",
})

-- Seconds between two looks at the compass and the ring, and between two checks that the minimap is still
-- where the HUD put it.
local TICK, VERIFY = 0.05, 1
local LEVEL_ABOVE = 4
local MAX_NOTES = 20
local DIRS = { "N", "E", "S", "W" }

local state = { attached = false, shown = false }
-- The player's switch (this session only) and a loading screen that puts the minimap back for a moment.
local wanted, suspended = false, false
-- Settings the dev test overrides without storing them: { terrain, alpha }.
local override
local snapshot
local hud, overlay, border, letters, ring
local notes = {}
local acc, sinceVerify = 0, 0
local needsRefit = false
local movableInCombat
local lettersKey, ringPath
local overlaySeen = {}

-- Helpers -------------------------------------------------------------------------------------------------

local function minimap()
  return rawget(_G, "Minimap")
end

local function note(text)
  notes[#notes + 1] = tostring(text)
  if #notes > MAX_NOTES then
    table.remove(notes, 1)
  end
end

-- Calls fn inside pcall: true plus the results, or false after a note.
local function try(fn, ...)
  if type(fn) ~= "function" then
    note("missing function")
    return false
  end
  local r = { pcall(fn, ...) }
  if not r[1] then
    note(r[2])
    return false
  end
  return true, unpack(r, 2)
end

local function settings()
  local s = FH.Settings(ns.Store.get("settings.farmhud"))
  if override then
    s.terrain = override.terrain or s.terrain
    if override.alpha ~= nil then
      s.alpha = override.alpha
    end
  end
  return s
end

local function boolean(v)
  if v == true or v == false then
    return v
  end
end

-- Snapshot ----------------------------------------------------------------------------------------------

local function groundApi()
  local api = rawget(_G, "C_Minimap")
  if
    type(api) == "table"
    and type(api.GetDrawGroundTextures) == "function"
    and type(api.SetDrawGroundTextures) == "function"
  then
    return api
  end
end

-- The state of the minimap as the cache needs it. A part that cannot be read stays nil, FH.Missing says which
-- required part is absent. A failing anchor read makes the whole anchor list unusable.
function H.ReadSnapshot()
  local mm = minimap()
  if not mm then
    return nil
  end
  local function get(object, method, ...)
    if type(object) ~= "table" then
      return nil
    end
    local ok, v = try(object[method], object, ...)
    if ok and not secret(v) then
      return v
    end
  end
  local snap = {}
  snap.parent = get(mm, "GetParent")
  local count = readable(get(mm, "GetNumPoints"))
  if count and count > 0 then
    local points = {}
    for i = 1, count do
      local ok, point, rel, relPoint, x, y = try(mm.GetPoint, mm, i)
      if not (ok and type(point) == "string") then
        points = nil
        break
      end
      points[#points + 1] =
        { point = point, rel = rel, relPoint = relPoint or point, x = readable(x) or 0, y = readable(y) or 0 }
    end
    snap.points = points
  end
  snap.width, snap.height = readable(get(mm, "GetWidth")), readable(get(mm, "GetHeight"))
  snap.scale, snap.effective = readable(get(mm, "GetScale")), readable(get(mm, "GetEffectiveScale"))
  snap.strata, snap.level = get(mm, "GetFrameStrata"), readable(get(mm, "GetFrameLevel"))
  snap.alpha = readable(get(mm, "GetAlpha"))
  snap.mouse, snap.wheel, snap.shown =
    boolean(get(mm, "IsMouseEnabled")), boolean(get(mm, "IsMouseWheelEnabled")), boolean(get(mm, "IsShown"))
  snap.zoom = readable(get(mm, "GetZoom"))
  local api = groundApi()
  if api then
    local ok, v = try(api.GetDrawGroundTextures)
    snap.ground = ok and not secret(v) and boolean(v) or nil
  end
  local backdrop = rawget(_G, "MinimapBackdrop")
  snap.backdropShown = boolean(get(backdrop, "IsShown"))
  snap.backdropMouse, snap.backdropWheel =
    boolean(get(backdrop, "IsMouseEnabled")), boolean(get(backdrop, "IsMouseWheelEnabled"))
  snap.compassShown = boolean(get(rawget(_G, "MinimapCompassTexture"), "IsShown"))
  return snap
end

-- Rotation ----------------------------------------------------------------------------------------------------

-- The real minimap tiles only turn with the CVar rotateMinimap, so the HUD sets it for its own mode while it is
-- on and puts the player's value back in leave(). The pins and the compass read the same CVar and stay aligned.
local function setRotateCVar(value)
  local api = rawget(_G, "C_CVar")
  local set = type(api) == "table" and api.SetCVar or rawget(_G, "SetCVar")
  if not try(set, "rotateMinimap", value) then
    return
  end
  local update = rawget(_G, "Minimap_UpdateRotationSetting")
  if type(update) == "function" then
    try(update)
  end
end

local function applyRotation(s)
  local before = call(rawget(_G, "GetCVar"), "rotateMinimap")
  if before ~= "0" and before ~= "1" then
    note("rotateMinimap is not readable: the rotation stays as it is")
    return
  end
  state.rotationBefore = before
  local target = FH.RotationCVar(s.rotation)
  if before ~= target then
    setRotateCVar(target)
  end
end

-- Idempotent: also called at logout when the minimap itself cannot be touched (the CVar is not protected).
local function restoreRotation()
  local before = state.rotationBefore
  if not before then
    return
  end
  state.rotationBefore = nil
  if call(rawget(_G, "GetCVar"), "rotateMinimap") ~= before then
    setRotateCVar(before)
  end
end

-- Mouse for the client's blip tooltips ---------------------------------------------------------------------

-- Motion only where the client has it, so a click still reaches the world; the put back is EnableMouse(false).
local function mouseOn(mm)
  if type(mm.SetMouseMotionEnabled) == "function" and type(mm.SetMouseClickEnabled) == "function" then
    return try(mm.SetMouseClickEnabled, mm, false) and try(mm.SetMouseMotionEnabled, mm, true)
  end
  return try(mm.EnableMouse, mm, true)
end

local function mouseOff(mm)
  state.mouseOn = false
  return try(mm.EnableMouse, mm, false)
end

-- The minimap takes the mouse only while the key is held and the HUD is up. In combat with a protected
-- minimap nothing is touched.
local function syncRareClicks()
  local MR = ns.MinimapRareSource
  if MR then
    MR.SetHudClicks(state.attached == true and state.shown == true, ns.Keys.Matches("farmHudRareClick"))
  end
end

local function syncMouse()
  syncRareClicks()
  local mm = minimap()
  if not mm then
    return
  end
  local enabled = not state.settings or state.settings.blipTips ~= false
  local action = FH.MousePlan({
    attached = state.attached,
    shown = state.shown,
    enabled = enabled,
    down = ns.Keys.Matches("farmHudBlipTips"),
    blocked = flag("InCombatLockdown") and not movableInCombat(),
    on = state.mouseOn,
  })
  if action == "on" then
    state.mouseOn = mouseOn(mm) == true
  elseif action == "off" then
    mouseOff(mm)
  end
end

-- Put back --------------------------------------------------------------------------------------------------

local RESTORE = {
  parent = function(mm, snap)
    mm:SetParent(snap.parent)
  end,
  points = function(mm, snap)
    mm:ClearAllPoints()
    for _, p in ipairs(snap.points) do
      mm:SetPoint(p.point, p.rel or snap.parent, p.relPoint, p.x, p.y)
    end
  end,
  size = function(mm, snap)
    mm:SetSize(snap.width, snap.height)
  end,
  scale = function(mm, snap)
    mm:SetScale(snap.scale)
  end,
  strata = function(mm, snap)
    mm:SetFrameStrata(snap.strata)
  end,
  level = function(mm, snap)
    mm:SetFrameLevel(snap.level)
  end,
  alpha = function(mm, snap)
    mm:SetAlpha(snap.alpha)
  end,
  mouse = function(mm, snap)
    mm:EnableMouse(snap.mouse)
  end,
  wheel = function(mm, snap)
    mm:EnableMouseWheel(snap.wheel)
  end,
  zoom = function(mm, snap)
    if readable(call(mm.GetZoom, mm)) ~= snap.zoom then
      mm:SetZoom(snap.zoom)
    end
  end,
  ground = function(_, snap)
    local api = groundApi()
    if api and state.groundChanged then
      api.SetDrawGroundTextures(snap.ground)
    end
  end,
  backdrop = function(_, snap)
    local backdrop = rawget(_G, "MinimapBackdrop")
    if not backdrop then
      return
    end
    backdrop:SetShown(snap.backdropShown)
    if snap.backdropMouse ~= nil then
      backdrop:EnableMouse(snap.backdropMouse)
    end
    if snap.backdropWheel ~= nil then
      backdrop:EnableMouseWheel(snap.backdropWheel)
    end
  end,
  compass = function(_, snap)
    local texture = rawget(_G, "MinimapCompassTexture")
    if texture then
      texture:SetShown(snap.compassShown)
    end
  end,
  shown = function(mm, snap)
    mm:SetShown(snap.shown)
  end,
}

-- Puts every cached part back, each step on its own so one failure does not leave the rest undone. Returns
-- true when every step worked.
local function leave()
  if not state.attached then
    return true
  end
  local mm, snap = minimap(), snapshot
  local ok = true
  if mm and state.mouseOn then
    mouseOff(mm)
  end
  if mm and #FH.Missing(snap) == 0 then
    for _, step in ipairs(FH.RestoreSteps(snap)) do
      if not try(RESTORE[step], mm, snap) then
        ok = false
      end
    end
  else
    note("no whole cache: nothing was written back")
    ok = false
  end
  if hud then
    hud:Hide()
  end
  ns.FarmHudTip.Stop()
  Layer.SetHud(false)
  restoreRotation()
  ns.FarmHudIcons.Restore()
  state.attached, state.shown, state.groundChanged = false, false, nil
  overlaySeen = {}
  snapshot = nil
  if ns.MinimapButton then
    ns.MinimapButton.Suspend(false)
  end
  Layer.SetScale(1)
  Layer.Refit()
  return ok
end

-- Frames -------------------------------------------------------------------------------------------------------

local function compassStyle(s)
  local color = s.compassColor
  local key = string.format("%s %.3f %.3f %.3f", tostring(s.compassSize), color[1], color[2], color[3])
  if key == lettersKey then
    return
  end
  lettersKey = key
  for _, fs in ipairs(letters) do
    local path, _, flags = fs:GetFont()
    fs:SetFont(path or rawget(_G, "STANDARD_TEXT_FONT") or "Fonts\\FRIZQT__.TTF", s.compassSize, flags or "OUTLINE")
    fs:SetTextColor(color[1], color[2], color[3], 1)
  end
end

local function labels()
  for i, key in ipairs(DIRS) do
    letters[i]:SetText(ns.L["farmhud.dir." .. key])
  end
end

-- Compass letters and gather ring, from the facing and the radius of the minimap.
local function updateOverlay(s)
  local half = readable(call(hud.GetWidth, hud))
  half = half and half / 2
  local getCVar = rawget(_G, "GetCVar")
  local rotate = call(getCVar, "rotateMinimap") == "1"
  -- Nothing to lay out again while the inputs stand still (the facing is the only one that moves).
  local facing = s.compass and rotate and ns.Waypoints.Facing() or nil
  local radius = Layer.Radius()
  local seen = overlaySeen
  if
    seen.s == s
    and seen.half == half
    and seen.rotate == rotate
    and seen.facing == facing
    and seen.radius == radius
  then
    return
  end
  seen.s, seen.half, seen.rotate, seen.facing, seen.radius = s, half, rotate, facing, radius
  local points = s.compass and half and FH.CompassPoints(half, rotate, facing) or nil
  if points then
    compassStyle(s)
  end
  for i, fs in ipairs(letters) do
    local p = points and points[i]
    if p then
      fs:ClearAllPoints()
      fs:SetPoint("CENTER", hud, "CENTER", p.x, p.y)
      fs:Show()
    else
      fs:Hide()
    end
  end
  local px = s.ring and half and radius and FH.YardsToPx(s.ringYards, radius, half) or nil
  local size = px and px * 2
  local assets = ns.CursorAssets
  local stem = size and size >= 8 and assets and assets.NearestStroke("circle", 2, size)
  local path = stem and assets.Path(stem)
  if path then
    if path ~= ringPath then
      ringPath = path
      ring:SetTexture(path)
    end
    ring:SetVertexColor(Theme.color("warning", 0.9))
    ring:SetSize(size, size)
    ring:Show()
  else
    ring:Hide()
  end
end

local function onUpdate(_, dt)
  dt = tonumber(dt) or 0
  if state.attached and state.settings and state.settings.hideOtherIcons then
    ns.Safe("farmhud-icons", ns.FarmHudIcons.Tick, dt)
  end
  if state.attached and state.shown then
    ns.FarmHudTip.Tick(dt)
  end
  acc, sinceVerify = acc + dt, sinceVerify + dt
  if acc < TICK or not state.attached then
    return
  end
  acc = 0
  ns.Safe("farmhud-overlay", updateOverlay, state.settings)
  if sinceVerify >= VERIFY then
    sinceVerify = 0
    local mm = minimap()
    if mm and call(mm.GetParent, mm) ~= hud then
      note("the minimap left the HUD parent")
      needsRefit = true
      H.Update()
    end
  end
end

local function ensureFrames()
  if hud then
    return
  end
  local ui = rawget(_G, "UIParent")
  hud = CreateFrame("Frame", nil, ui)
  hud:EnableMouse(false)
  hud:Hide()
  hud:SetScript("OnUpdate", onUpdate)
  ns.FarmHudTip.Bind(hud, function()
    return not state.mouseOn
  end)
  overlay = CreateFrame("Frame", nil, hud)
  overlay:SetAllPoints(hud)
  overlay:EnableMouse(false)
  letters = {}
  for i = 1, #DIRS do
    letters[i] = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    letters[i]:Hide()
  end
  -- Above the minimap and below its pins and the overlay.
  border = CreateFrame("Frame", nil, hud)
  border:SetAllPoints(hud)
  border:EnableMouse(false)
  border.texture = border:CreateTexture(nil, "ARTWORK")
  border.texture:SetAllPoints(border)
  border:Hide()
  ring = overlay:CreateTexture(nil, "ARTWORK")
  ring:SetPoint("CENTER", hud, "CENTER")
  ring:Hide()
end

-- Enter ----------------------------------------------------------------------------------------------------------

local function screenSize()
  local ui = rawget(_G, "UIParent")
  if not ui then
    return nil
  end
  return readable(call(ui.GetWidth, ui)), readable(call(ui.GetHeight, ui))
end

-- Frame, anchors and size of the HUD and of the minimap in it. Also the check that the minimap is still there.
local function place(mm, s)
  local w, h = screenSize()
  local size = FH.Size(w, h, s.scale, 1)
  local mmSize = FH.Size(w, h, s.scale, snapshot.scale)
  if not (size and mmSize) then
    error("the screen size is not readable", 0)
  end
  hud:SetFrameStrata(s.strata)
  hud:SetSize(size, size)
  hud:ClearAllPoints()
  hud:SetPoint("CENTER", rawget(_G, "UIParent"), "CENTER", 0, 0)
  hud:Show()
  mm:SetParent(hud)
  mm:ClearAllPoints()
  mm:SetPoint("CENTER", hud, "CENTER", 0, 0)
  mm:SetSize(mmSize, mmSize)
  mm:SetFrameStrata(s.strata)
  local level = readable(call(hud.GetFrameLevel, hud)) or 1
  mm:SetFrameLevel(level + 1)
  mm:EnableMouse(false)
  state.mouseOn = false
  mm:EnableMouseWheel(false)
  overlay:SetFrameLevel(level + LEVEL_ABOVE + 2)
  border:SetFrameStrata(s.strata)
  border:SetFrameLevel(level + 3)
end

-- The frame around the HUD shape: a baked ring texture of the nearest stroke, colored, shown only when wanted.
local function drawBorder(s)
  local assets = ns.CursorAssets
  local size = readable(call(hud.GetWidth, hud))
  local shape = FH.FrameShape(call(rawget(_G, "GetMinimapShape")))
  local stroke = FH.FrameStroke(s.frameThickness, s.scale)
  local stem = s.frame and size and assets and assets.NearestStroke(shape, stroke, size)
  local path = stem and assets.Path(stem)
  if not path then
    border:Hide()
    return
  end
  local color = s.frameColor
  border.texture:SetTexture(path)
  border.texture:SetVertexColor(color[1], color[2], color[3], 1)
  border:Show()
end

-- The parts that may fail without harm: each on its own, a failure is a note.
local function dress(mm, s)
  local backdrop = rawget(_G, "MinimapBackdrop")
  if backdrop then
    try(function()
      backdrop:Hide()
      backdrop:EnableMouse(false)
      backdrop:EnableMouseWheel(false)
    end)
  end
  local texture = rawget(_G, "MinimapCompassTexture")
  if texture then
    try(texture.Hide, texture)
  end
  local plan = FH.Terrain(s.terrain, { ground = snapshot.ground ~= nil and groundApi() ~= nil }, s.alpha)
  state.terrain = plan
  if plan.mode == "ground" then
    state.groundChanged = true
    try(groundApi().SetDrawGroundTextures, false)
  elseif plan.mode == "alpha" then
    try(mm.SetAlpha, mm, plan.alpha)
  end
  if s.zoom ~= FH.ZOOM_KEEP and snapshot.zoom ~= nil and snapshot.zoom ~= s.zoom then
    try(mm.SetZoom, mm, s.zoom)
  end
end

local function attach(mm, s)
  if ns.MinimapButton then
    ns.MinimapButton.Suspend(true)
  end
  place(mm, s)
  if s.hideOtherIcons then
    try(ns.FarmHudIcons.Sweep)
  end
  dress(mm, s)
  try(drawBorder, s)
  applyRotation(s)
  local effective = readable(call(mm.GetEffectiveScale, mm))
  Layer.SetHud(true)
  Layer.SetScale(FH.PinFactor(s.pinScale, snapshot.effective, effective))
  Layer.Refit()
  lettersKey, ringPath = nil, nil
  overlaySeen = {}
  labels()
  state.settings = s
  state.shown = true
end

-- Moves the minimap into the HUD. Returns true, or false and the reason after the minimap was put back.
local function enter()
  local mm = minimap()
  if not mm then
    return false, "Minimap is missing"
  end
  if state.attached then
    return true
  end
  if not ns.ProtectedAllowed(mm) then
    return false, "the minimap is restricted"
  end
  local snap = H.ReadSnapshot()
  local missing = FH.Missing(snap)
  if #missing > 0 then
    return false, "cache incomplete: " .. table.concat(missing, ", ")
  end
  ensureFrames()
  snapshot, state.attached = snap, true
  local ok, err = pcall(attach, mm, settings())
  if not ok then
    leave()
    return false, tostring(err)
  end
  return true
end

-- Switch -------------------------------------------------------------------------------------------------------

-- In combat the minimap may still move when it is not protected and the client allows it: the HUD then opens
-- and closes at once instead of waiting for the end of the fight.
function movableInCombat()
  local mm = minimap()
  return mm ~= nil and call(mm.IsProtected, mm) ~= true and ns.ProtectedAllowed(mm)
end

-- True while the player's own switch runs: only that moves the minimap in combat, an automatic change (reload,
-- loading screen, instance) still waits for the end of the fight.
local playerSwitch = false

local function context(s)
  local combat = flag("InCombatLockdown")
  return {
    wanted = wanted,
    suspended = suspended,
    combat = combat,
    canMove = combat and playerSwitch and movableInCombat() or false,
    instance = flag("IsInInstance"),
    hideInCombat = s.hideInCombat,
    hideInInstance = s.hideInInstance,
  }
end

-- Does what the plan says: moves the minimap in or back (outside of combat), shows or hides our frames (also in
-- combat), waits (in combat). A change of the settings or of the screen while the HUD is on goes through a
-- put back and a new move, outside of combat.
-- The player's own switch, kept per character so a /reload can bring the HUD back. Automatic leaves (combat,
-- instance, loading screen, logout) never write it.
local function rememberSwitch(on)
  if ns.charDB and ns.charDB.farmhudOn ~= on then
    ns.Store.setChar("farmhudOn", on)
  end
end

function H.Update()
  local s = settings()
  local ctx = context(s)
  local action = FH.Plan(state, ctx)
  if action == "enter" then
    local ok, reason = enter()
    if not ok then
      wanted = false
      rememberSwitch(false)
      note("start failed: " .. tostring(reason))
      ns.Notify.chat(string.format(ns.L["farmhud.failed"], tostring(reason)))
    end
  elseif action == "leave" then
    leave()
  elseif action == "show" or action == "hide" then
    state.shown = action == "show"
    hud:SetShown(state.shown)
    if not state.shown then
      ns.FarmHudTip.Stop()
    end
  end
  if state.attached and needsRefit and not ctx.combat then
    needsRefit = false
    leave()
    local again = FH.Plan(state, ctx)
    if again == "enter" then
      local ok, reason = enter()
      if not ok then
        wanted = false
        rememberSwitch(false)
        ns.Notify.chat(string.format(ns.L["farmhud.failed"], tostring(reason)))
      end
    end
  end
  syncMouse()
  return action
end

function H.SetWanted(on)
  wanted = on == true
  rememberSwitch(wanted)
  playerSwitch = true
  local ok, action = pcall(H.Update)
  playerSwitch = false
  if not ok then
    error(action, 0)
  end
  return action
end

function H.Toggle()
  H.SetWanted(not wanted)
  return wanted
end

-- Forces the minimap back whatever the plan says (logout), still never in a restricted state.
function H.Release()
  wanted = false
  local mm = minimap()
  if state.attached and mm and ns.ProtectedAllowed(mm) then
    leave()
  end
  restoreRotation()
end

function H.IsWanted()
  return wanted
end

-- What is going on, for the tests and the dev test: { wanted, suspended, attached, shown, terrain (the plan),
-- settings, hud, overlay, border, notes, pending (a change waits for the end of the combat) }.
function H.State()
  local pending = false
  if wanted ~= state.attached then
    pending = flag("InCombatLockdown")
  end
  return {
    wanted = wanted,
    suspended = suspended,
    attached = state.attached,
    shown = state.shown,
    terrain = state.terrain,
    settings = state.settings,
    hud = hud,
    overlay = overlay,
    border = border,
    notes = notes,
    pending = pending,
    snapshot = snapshot,
  }
end

-- Settings the dev test sets for this session only (not stored); nil removes them.
function H.SetOverride(t)
  override = t
  needsRefit = state.attached
  return H.Update()
end

local ON, OFF = { on = true, an = true, ["1"] = true }, { off = true, aus = true, ["0"] = true }

-- The chat line for the state after a switch.
local function report()
  local ctx = context(settings())
  if state.attached == wanted then
    ns.Notify.chat(ns.L[wanted and "farmhud.on" or "farmhud.off"])
  elseif ctx.combat then
    ns.Notify.chat(ns.L[wanted and "farmhud.waitOn" or "farmhud.waitOff"])
  elseif wanted then
    ns.Notify.chat(ns.L["farmhud.waitInstance"])
  end
end

-- /fg farmhud: no word toggles, "on" and "off" (an, aus) set it.
function H.Slash(rest)
  local word = tostring(rest or ""):match("^%s*(%w*)"):lower()
  if word == "" then
    H.Toggle()
  elseif ON[word] then
    H.SetWanted(true)
  elseif OFF[word] then
    H.SetWanted(false)
  else
    ns.Notify.chat(ns.L["farmhud.usage"])
    return
  end
  report()
end

-- Events -------------------------------------------------------------------------------------------------------

ns.On("PLAYER_REGEN_ENABLED", function()
  H.Update()
end)

ns.On("PLAYER_REGEN_DISABLED", function()
  H.Update()
end)

ns.On("MODIFIER_STATE_CHANGED", function()
  if state.attached or state.mouseOn then
    ns.Safe("farmhud-mouse", syncMouse)
  end
end)

-- A loading screen puts the minimap back, the new world takes it again.
ns.On("PLAYER_LEAVING_WORLD", function()
  if state.attached then
    suspended = true
    H.Update()
  end
end)

-- Only a /reload brings the switch back (arg 2 of the event): a login or a zone change does not.
ns.On("PLAYER_ENTERING_WORLD", function(_, _, isReloadingUi)
  if isReloadingUi == true and not wanted and ns.charDB and ns.charDB.farmhudOn == true then
    wanted = true
    H.Update()
  elseif suspended then
    suspended = false
    H.Update()
  elseif wanted then
    H.Update()
  end
end)

ns.On("PLAYER_LOGOUT", function()
  H.Release()
end)

local function refit()
  if state.attached then
    needsRefit = true
  end
  if state.attached or wanted then
    ns.Debounce("farmhud-refit", 0.15, H.Update)
  end
end

ns.On("DISPLAY_SIZE_CHANGED", refit)
ns.On("UI_SCALE_CHANGED", refit)

ns.On("FG_SETTING_CHANGED", function(_, path)
  if type(path) == "string" and path:find("^settings%.farmhud") then
    refit()
  end
end)

-- Zoom and size from the keys: only the stored setting changes, the HUD follows through FG_SETTING_CHANGED
-- (a new move of the minimap, outside of combat), so a press in combat touches nothing of Blizzard's.
function H.Zoom(dir)
  local mm = minimap()
  local live = mm and readable(call(mm.GetZoom, mm))
  ns.Store.set("settings.farmhud.zoom", FH.StepZoom(settings().zoom, dir, live))
end

function H.Resize(dir)
  ns.Store.set("settings.farmhud.scale", FH.StepScale(settings().scale, dir))
end

-- Key bindings, appended to the list of Modules/KeyBindings.lua (Bindings.xml calls it).
ns.KeyBindings.list[#ns.KeyBindings.list + 1] =
  { name = "FOREVERGUIDES_FARMHUD", label = "binding.farmHud", fn = "FarmHud" }
ns.KeyBindings.FarmHud = function()
  ns.Safe("binding:FarmHud", H.Slash, "")
end
for _, b in ipairs({
  { "FOREVERGUIDES_FARMHUD_ZOOM_IN", "binding.farmHudZoomIn", "FarmHudZoomIn", H.Zoom, 1 },
  { "FOREVERGUIDES_FARMHUD_ZOOM_OUT", "binding.farmHudZoomOut", "FarmHudZoomOut", H.Zoom, -1 },
  { "FOREVERGUIDES_FARMHUD_BIGGER", "binding.farmHudBigger", "FarmHudBigger", H.Resize, 1 },
  { "FOREVERGUIDES_FARMHUD_SMALLER", "binding.farmHudSmaller", "FarmHudSmaller", H.Resize, -1 },
}) do
  ns.KeyBindings.list[#ns.KeyBindings.list + 1] = { name = b[1], label = b[2], fn = b[3] }
  ns.KeyBindings[b[3]] = function()
    ns.Safe("binding:" .. b[3], b[4], b[5])
  end
end
