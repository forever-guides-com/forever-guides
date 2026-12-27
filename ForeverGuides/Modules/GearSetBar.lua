-- The set bar: a bar of the gear bar (bar spec kind = "sets") with one button per gear set (Modules/GearProfiles.lua).
-- It lives on the bar frames of Modules/GearBar.lua: position, grip, pin, scale, orientation and visibility
-- are the ones of every bar.
--
-- Click: the weapons of a set change through a secure macro ("/equipslot", the only way to swap a weapon in a
-- fight), everything else through GearSwap, which queues in a fight (the button then shows a marker). A set
-- of weapons only needs no second path. The macro attributes are written out of combat (Layout runs from
-- GearBar.Apply, deferred in a fight); until then the whole set goes through GearSwap. Icons, the worn mark
-- and tooltips stay writable in a fight.
--
-- API (ns.GearSetBar): Layout(entry, spec, move) and Hide(frame) (called by GearBar), Paint(), Button(barId,
-- index).
local _, ns = ...

local GB, GSW, P = ns.GearBarLogic, ns.GearSwap, ns.GearProfileLogic
local SB = {}
ns.GearSetBar = SB

local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local CHECK_ICON = "Interface\\Buttons\\UI-CheckBox-Check"

ns.AddLocale("enUS", {
  ["gearset.hint"] = "Click: put on.",
  ["gearset.active"] = "Worn right now.",
  ["gearset.waiting"] = "Waits until the fight is over.",
})
ns.AddLocale("deDE", {
  ["gearset.hint"] = "Klick: anlegen.",
  ["gearset.active"] = "Gerade angelegt.",
  ["gearset.waiting"] = "Wartet, bis der Kampf vorbei ist.",
})

local byFrame = {}

-- Game access -------------------------------------------------------------------------------------------------

local function iconOf(itemId)
  if not itemId then
    return FALLBACK_ICON
  end
  local t = rawget(_G, "C_Item")
  local get = type(t) == "table" and t.GetItemIconByID or rawget(_G, "GetItemIcon")
  if type(get) == "function" then
    local ok, icon = pcall(get, itemId)
    if ok and icon ~= nil and ns.ItemInfo.readable(icon) then
      return icon
    end
  end
  return FALLBACK_ICON
end

local function linkOf(itemId)
  local t = rawget(_G, "C_Item")
  local get = type(t) == "table" and t.GetItemInfo or rawget(_G, "GetItemInfo")
  if type(get) == "function" then
    local ok, _, link = pcall(get, itemId)
    if ok and type(link) == "string" and ns.ItemInfo.readable(link) then
      return link
    end
  end
  return "item:" .. itemId
end

local function hideTip()
  local tip = rawget(_G, "GameTooltip")
  if tip then
    pcall(tip.Hide, tip)
  end
end

local function showTip(btn)
  local tip = rawget(_G, "GameTooltip")
  local set = ns.GearSets.Get(btn.setId)
  if not (tip and set) then
    return
  end
  pcall(function()
    tip:SetOwner(btn, "ANCHOR_RIGHT")
    ns.W.Tooltip.Lift(tip, btn)
    tip:SetText(set.name)
    for _, slot in ipairs(P.ORDER) do
      if set.items[slot] then
        tip:AddLine((ns.GearBar.SlotName(slot) or slot) .. ": " .. linkOf(set.items[slot]), 1, 1, 1)
      end
    end
    if btn.fgActive then
      tip:AddLine(ns.L["gearset.active"], 0.44, 0.68, 0.49)
    elseif btn.fgWaiting then
      tip:AddLine(ns.L["gearset.waiting"], 1, 0.82, 0)
    else
      tip:AddLine(ns.L["gearset.hint"], 0.7, 0.7, 0.7)
    end
    tip:Show()
  end)
end

-- Buttons -------------------------------------------------------------------------------------------------------

local function setAttr(btn, name, value)
  if btn:GetAttribute(name) ~= value then
    btn:SetAttribute(name, value)
  end
end

-- The part of a set that the click hands to GearSwap: everything the macro does not cover.
local function onClick(btn, mouse, down)
  if mouse ~= "LeftButton" or down then
    return
  end
  ns.GearSets.Apply(btn.setId, { skip = btn.fgCovered })
  btn.fgWaiting = ns.InCombat() or nil
  SB.Paint()
end

local function newButton(frame)
  local btn = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate")
  -- Newer clients run a secure action only when the click matches the key-down cvar. Registering both
  -- directions and asking for the release makes the weapon macro run on every setup.
  btn:RegisterForClicks("AnyUp", "AnyDown")
  btn:SetAttribute("useOnKeyDown", false)
  btn:RegisterForDrag("LeftButton")
  btn.fgBack = ns.W.Fill(btn, "surface2", 0.9)
  btn.icon = btn:CreateTexture(nil, "ARTWORK")
  btn.icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
  btn.icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
  btn.fgEdge = ns.W.Border(btn, "line", 0.6)
  -- Worn: a thick border and a check, so the state does not depend on a color alone.
  btn.fgOn = ns.W.Border(btn, "accent2", 1, 2)
  btn.fgOn.show(false)
  btn.check = btn:CreateTexture(nil, "OVERLAY")
  btn.check:SetTexture(CHECK_ICON)
  btn.check:SetSize(14, 14)
  btn.check:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
  btn.check:Hide()
  btn.mark = btn:CreateTexture(nil, "OVERLAY")
  btn.mark:SetSize(8, 8)
  btn.mark:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
  ns.Bind(btn.mark, function(t)
    t:SetColorTexture(ns.Theme.color("accent2", 1))
  end)
  btn.mark:Hide()
  btn:SetScript("OnEnter", showTip)
  btn:SetScript("OnLeave", hideTip)
  btn:HookScript("OnClick", onClick)
  btn:SetScript("OnDragStart", function(self)
    if self.fgMove and self.fgEntry then
      self.fgMove.start(self.fgEntry)
    end
  end)
  btn:SetScript("OnDragStop", function(self)
    if self.fgMove and self.fgEntry then
      self.fgMove.stop(self.fgEntry)
    end
  end)
  return btn
end

local function clearButton(btn)
  setAttr(btn, "*type1", nil)
  setAttr(btn, "*macrotext1", nil)
  btn.setId, btn.fgCovered = nil, nil
  btn:Hide()
end

-- Repaints icons, the worn mark and the waiting marker of every shown set button. Safe in a fight.
function SB.Paint()
  if next(byFrame) == nil then
    return
  end
  local sets, byId = ns.GearSets.List(), {}
  for _, set in ipairs(sets) do
    byId[set.id] = set
  end
  local worn = GSW.Equipped()
  local queue = GSW.QueueSize()
  for _, buttons in pairs(byFrame) do
    for _, btn in ipairs(buttons) do
      local set = btn.setId and byId[btn.setId]
      if set and btn:IsShown() then
        btn.icon:SetTexture(set.icon or iconOf(P.IconItem(set)))
        btn.fgActive = P.IsActive(set, worn)
        if btn.fgActive or queue == 0 then
          btn.fgWaiting = nil
        end
        btn.fgOn.show(btn.fgActive)
        btn.check:SetShown(btn.fgActive)
        btn.mark:SetShown(btn.fgWaiting == true)
      end
    end
  end
end

-- Build (out of combat, from GearBar.Apply) --------------------------------------------------------------------

-- Hides the set buttons of a bar frame (the bar is a slot bar now, or gone).
function SB.Hide(frame)
  for _, btn in ipairs(byFrame[frame] or {}) do
    if btn:IsShown() or btn.setId then
      clearButton(btn)
    end
  end
end

-- Places one button per set of the bar and writes their macros. Returns the number of buttons.
-- move: { start = fn(entry), stop = fn(entry) } of the bar (dragging a button moves the bar).
function SB.Layout(entry, spec, move)
  local frame = entry.frame
  local buttons = byFrame[frame] or {}
  byFrame[frame] = buttons
  local byId = {}
  for _, set in ipairs(ns.GearSets.List()) do
    byId[set.id] = set
  end
  local list = {}
  for _, id in ipairs(spec.sets) do
    if byId[id] then
      list[#list + 1] = byId[id]
    end
  end
  local bag
  for _, set in ipairs(list) do
    if #P.WeaponSlots(set) > 0 then
      bag = bag or GSW.ScanBags()
    end
  end
  local positions = GB.Layout(#list, spec.size, spec.vertical)
  for i, set in ipairs(list) do
    buttons[i] = buttons[i] or newButton(frame)
    local btn = buttons[i]
    btn.fgEntry, btn.fgMove = entry, move
    btn.setId = set.id
    local macro, covered = P.WeaponMacro(set, bag)
    btn.fgCovered = macro and covered or nil
    setAttr(btn, "*type1", macro and "macro" or nil)
    setAttr(btn, "*macrotext1", macro)
    btn:ClearAllPoints()
    btn:SetSize(spec.size, spec.size)
    btn:SetPoint("TOPLEFT", frame, "TOPLEFT", positions[i].x, positions[i].y)
    btn:Show()
  end
  for i = #list + 1, #buttons do
    clearButton(buttons[i])
  end
  SB.Paint()
  return #list
end

function SB.Button(barId, index)
  local frame = ns.GearBar.FrameOf(barId)
  return frame and byFrame[frame] and byFrame[frame][index] or nil
end

-- Events --------------------------------------------------------------------------------------------------------

-- A deleted set leaves the bars that list it.
local function prune()
  local known = {}
  for _, set in ipairs(ns.GearSets.List()) do
    known[set.id] = true
  end
  for _, spec in ipairs(ns.GearBar.Bars()) do
    if spec.kind == "sets" then
      local keep = {}
      for _, id in ipairs(spec.sets) do
        if known[id] then
          keep[#keep + 1] = id
        end
      end
      if #keep ~= #spec.sets then
        ns.GearBar.UpdateBar(spec.id, { sets = keep })
      end
    end
  end
end

ns.On("FG_GEARSETS_CHANGED", function()
  prune()
  ns.GearBar.Apply()
end)
for _, event in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "FG_GEAR_CHANGED", "FG_GEAR_QUEUE", "PLAYER_REGEN_ENABLED" }) do
  ns.On(event, SB.Paint)
end
ns.On("BAG_UPDATE", function()
  ns.Debounce("gearsetbar-bags", 0.2, SB.Paint)
end)
