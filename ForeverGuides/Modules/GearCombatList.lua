-- Weapon lists for the fight. The client lets only a secure macro change a weapon in combat
-- (/equipslot <slot> item:<id>) and secure buttons can only be set up out of combat. So every weapon slot on
-- the gear bar (16, 17, 18) keeps a secure list ready, filled out of combat and once more on
-- PLAYER_REGEN_DISABLED, the last moment before the lockdown. In a fight the list opens from the slot button
-- through a restricted snippet (hover, or right click and left click on a weapon without use effect, as the bar's
-- open mode says), closes when the mouse
-- leaves list and slot button, and after a click. Out of combat the plain flyout of Modules/GearBar.lua
-- stays in charge; the snippets open the list only while PlayerInCombat() is true.
--
-- Taint: attributes, points, size, show and hide of header and buttons run out of combat only (Refill refuses
-- in a fight and sets `dirty`, the end of the fight catches up). Icons, cooldowns and the worn marker are
-- cosmetic and stay writable. The list may be one swap behind within a fight; the worn marker is read live.
--
-- API (ns.GearCombatList): Refill() out of combat, Owns(slot), Header(slot), Button(slot, index), Dirty().
local _, ns = ...

local GB, GSW = ns.GearBarLogic, ns.GearSwap
local CL = {}
ns.GearCombatList = CL

local PAD = 2
local THROTTLE = 0.5

-- Runs on the slot button and on the list parts: close unless the mouse is on the list or its slot button.
local CLOSE = [[
  local slotButton = owner:GetFrameRef("slot")
  if not owner:IsUnderMouse(true) and not (slotButton and slotButton:IsUnderMouse(true)) then
    owner:Hide()
  end
]]
local ON_ENTER = [[
  local count = owner:GetAttribute("fg-count") or 0
  if PlayerInCombat() and owner:GetAttribute("fg-hover") and count > 0 then
    owner:Show()
  end
]]
local ON_CLICK = [[
  local count = owner:GetAttribute("fg-count") or 0
  local opens = button == "RightButton" or (button == "LeftButton" and owner:GetAttribute("fg-left"))
  if opens and not down and PlayerInCombat() and not owner:GetAttribute("fg-hover") and count > 0 then
    if owner:IsShown() then
      owner:Hide()
    else
      owner:Show()
    end
  end
]]
local PICK_PRE = [[ return nil, "picked" ]]
local PICK_POST = [[ if not down then owner:Hide() end ]]

local lists = {}
local dirty = false

-- Game access -------------------------------------------------------------------------------------------------

local function global(name)
  local f = rawget(_G, name)
  return type(f) == "function" and f or nil
end

local function call(f, ...)
  if not f then
    return nil
  end
  local r = { pcall(f, ...) }
  if r[1] then
    return unpack(r, 2, 15)
  end
end

local function number(v)
  if type(v) == "number" and v == v and ns.ItemInfo.readable(v) then
    return v
  end
end

local function settings()
  local s = ns.db and ns.db.settings
  return GB.Clean(s and s.gearBar)
end

local function iconOf(itemId)
  local t = rawget(_G, "C_Item")
  local get = type(t) == "table" and t.GetItemIconByID or global("GetItemIcon")
  local icon = call(get, itemId)
  if icon ~= nil and ns.ItemInfo.readable(icon) then
    return icon
  end
end

-- Cosmetics (writable in a fight) ---------------------------------------------------------------------------------

local function paintCooldown(btn)
  local t = rawget(_G, "C_Item")
  local start, duration = call(type(t) == "table" and t.GetItemCooldown or global("GetItemCooldown"), btn.itemId)
  start, duration = number(start), number(duration)
  if start and duration then
    btn.cd:SetCooldown(start > 0 and duration > 0 and start or 0, start > 0 and duration > 0 and duration or 0)
  end
end

local function paintWorn(slot)
  local header = lists[slot]
  if not header then
    return
  end
  local id = call(global("GetInventoryItemID"), "player", slot)
  id = ns.ItemInfo.readable(id) and id or nil
  for _, btn in ipairs(header.items) do
    btn.mark:SetShown(btn.itemId ~= nil and btn.itemId == id)
  end
end

local function paintAll()
  for slot, header in pairs(lists) do
    for _, btn in ipairs(header.items) do
      if btn.itemId then
        paintCooldown(btn)
      end
    end
    paintWorn(slot)
  end
end

-- Build (out of combat) -------------------------------------------------------------------------------------------

local function showTip(btn)
  local tip = rawget(_G, "GameTooltip")
  if tip and btn.link then
    pcall(function()
      tip:SetOwner(btn, "ANCHOR_RIGHT")
      ns.W.Tooltip.Lift(tip, btn)
      tip:SetHyperlink(btn.link)
      tip:Show()
    end)
  end
end

local function hideTip()
  local tip = rawget(_G, "GameTooltip")
  if tip then
    pcall(tip.Hide, tip)
  end
end

local function newItem(header, slot, index, wrap)
  local btn =
    CreateFrame("Button", "ForeverGuidesGearCombat" .. slot .. "Item" .. index, header, "SecureActionButtonTemplate")
  btn:RegisterForClicks("AnyUp", "AnyDown")
  btn:SetAttribute("*type1", "macro")
  btn.back = ns.W.Fill(btn, "surface2", 0.95)
  btn.icon = btn:CreateTexture(nil, "ARTWORK")
  btn.icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
  btn.icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
  btn.edge = ns.W.Border(btn, "line", 0.6)
  btn.cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
  btn.cd:SetAllPoints(btn.icon)
  btn.mark = btn:CreateTexture(nil, "OVERLAY")
  btn.mark:SetSize(6, 6)
  btn.mark:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
  ns.Bind(btn.mark, function(t)
    t:SetColorTexture(ns.Theme.color("accent2", 1))
  end)
  btn.mark:Hide()
  btn:SetScript("OnEnter", showTip)
  btn:SetScript("OnLeave", hideTip)
  wrap(btn, "OnLeave", header, CLOSE)
  wrap(btn, "OnClick", header, PICK_PRE, PICK_POST)
  btn:Hide()
  return btn
end

-- One header per weapon slot, parented to the bar that holds the slot, with COMBAT_MAX secure buttons.
local function build(slot)
  local wrap = global("SecureHandlerWrapScript")
  local slotButton = ns.GearBar.Button(slot)
  local bar = ns.GearBar.FrameOfSlot(slot)
  if not (wrap and slotButton and bar) then
    return nil
  end
  local header = CreateFrame("Frame", "ForeverGuidesGearCombat" .. slot, bar, "SecureHandlerBaseTemplate")
  header:EnableMouse(true)
  header:Hide()
  header.slot = slot
  header.items = {}
  header:SetFrameRef("slot", slotButton)
  header:SetAttribute("fg-count", 0)
  header:SetScript("OnLeave", function() end)
  -- The restricted snippets open and close the list; the overlays follow from the plain side (HookScript is untainted).
  header:HookScript("OnShow", function(self)
    if ns.Cursor then
      ns.Cursor.Suppress(self, true, function()
        return self:IsShown()
      end)
    end
  end)
  header:HookScript("OnHide", function(self)
    if ns.Cursor then
      ns.Cursor.Suppress(self, false)
    end
  end)
  wrap(header, "OnLeave", header, CLOSE)
  wrap(slotButton, "OnEnter", header, ON_ENTER)
  wrap(slotButton, "OnLeave", header, CLOSE)
  wrap(slotButton, "OnClick", header, ON_CLICK)
  for i = 1, GB.COMBAT_MAX do
    header.items[i] = newItem(header, slot, i, wrap)
  end
  lists[slot] = header
  return header
end

-- Fill (out of combat) --------------------------------------------------------------------------------------------

local function setAttr(frame, name, value)
  if frame:GetAttribute(name) ~= value then
    frame:SetAttribute(name, value)
  end
end

local function fill(header, cfg)
  local slot = header.slot
  -- Size, columns, direction and open mode are the ones of the bar that holds the slot.
  cfg = GB.BarOfSlot(cfg.bars, slot) or cfg
  local bar = ns.GearBar.FrameOfSlot(slot)
  if bar and header:GetParent() ~= bar then
    header:SetParent(bar)
  end
  local ok, candidates, state = pcall(GSW.Candidates, slot, { sort = "name" })
  if not ok then
    candidates, state = {}, { equipped = {} }
  end
  local list = GB.CombatItems(slot, candidates, state.equipped and state.equipped[slot], GB.COMBAT_MAX)
  local count = #list
  local positions, w, h = GB.FlyoutLayout(count, cfg.cols, cfg.size, cfg.dir)
  header:SetSize(w + 2 * PAD, h + 2 * PAD)
  local strata, level = ns.GearBar.ListLayer(bar)
  header:SetFrameStrata(strata)
  header:SetFrameLevel(level)
  local slotButton = ns.GearBar.Button(slot)
  local dx, dy = GB.FlyoutOrigin(cfg.dir, cfg.size, cfg.size, w + 2 * PAD, h + 2 * PAD, 0)
  header:ClearAllPoints()
  header:SetPoint("BOTTOMLEFT", slotButton, "BOTTOMLEFT", dx, dy)
  for i, btn in ipairs(header.items) do
    local item = list[i]
    if item then
      btn:SetSize(cfg.size, cfg.size)
      btn:ClearAllPoints()
      btn:SetPoint("TOPLEFT", header, "TOPLEFT", positions[i].x + PAD, positions[i].y - PAD)
      setAttr(btn, "*macrotext1", item.macro)
      btn.itemId, btn.link = item.itemId, item.link
      btn.icon:SetTexture(iconOf(item.itemId))
      btn:Show()
    else
      setAttr(btn, "*macrotext1", nil)
      btn.itemId, btn.link = nil, nil
      btn:Hide()
    end
  end
  setAttr(header, "fg-hover", cfg.open ~= "click" or nil)
  -- A weapon without a use effect opens the list on a left click too (its slot button has no use action then).
  setAttr(header, "fg-left", not ns.GearBar.UsesItem(slot) or nil)
  setAttr(header, "fg-count", count)
end

local function clear(header)
  setAttr(header, "fg-count", 0)
  if header:IsShown() then
    header:Hide()
  end
end

-- Rebuilds every list. Refused in a fight; the end of the fight runs it again.
function CL.Refill()
  if ns.InCombat() then
    dirty = true
    return false
  end
  dirty = false
  local cfg = settings()
  local active = {}
  for _, slot in ipairs(GB.CombatSlots(cfg)) do
    local header = lists[slot] or build(slot)
    if header and ns.GearBar.Button(slot) and ns.GearBar.Button(slot):IsShown() then
      active[slot] = true
      fill(header, cfg)
      if header:IsShown() then
        header:Hide()
      end
    end
  end
  for slot, header in pairs(lists) do
    if not active[slot] then
      clear(header)
    end
  end
  paintAll()
  return true
end

-- True while the slot has a ready list: the plain flyout stays closed in a fight then.
function CL.Owns(slot)
  local header = lists[slot]
  return header ~= nil and (header:GetAttribute("fg-count") or 0) > 0
end

function CL.Header(slot)
  return lists[slot]
end

function CL.Button(slot, index)
  return lists[slot] and lists[slot].items[index]
end

function CL.Dirty()
  return dirty
end

-- Events ------------------------------------------------------------------------------------------------------------------

local function throttled()
  ns.Debounce("gearcombat-refill", THROTTLE, CL.Refill)
end

ns.On("PLAYER_LOGIN", CL.Refill)
ns.On("PLAYER_REGEN_DISABLED", CL.Refill)
ns.On("PLAYER_REGEN_ENABLED", CL.Refill)
ns.On("BAG_UPDATE", throttled)
ns.On("FG_GEAR_CHANGED", function(_, kind)
  throttled()
  if kind == "equipment" then
    for slot in pairs(lists) do
      paintWorn(slot)
    end
  end
end)
ns.On("FG_SETTING_CHANGED", function(_, path, _, scope)
  if scope == nil and type(path) == "string" and path:find("^settings%.gearBar") then
    CL.Refill()
  end
end)
for _, event in ipairs({ "BAG_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN" }) do
  ns.On(event, function()
    ns.Debounce("gearcombat-cooldown", 0.1, paintAll)
  end)
end
