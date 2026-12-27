-- The gear bars: any number of bars (settings.gearBar.bars), each with one button per chosen equipment slot
-- (click = use the worn item; an item without a use effect opens the list instead), its own position, size and
-- layout. A flyout shows the items that fit the slot (hover and click open it; click on an entry = equip, queued
-- during a fight, Modules/GearSwap.lua); a ready alert covers items with a use effect.
--
-- Taint: the slot buttons are SecureActionButtonTemplate buttons that carry the macro "/use <slot>", so the
-- bar is protected in a fight. Everything that touches the bar or a button (attributes, size, points, show,
-- hide, state driver) therefore runs out of combat only; a change that arrives in a fight sets `pending` and
-- is applied on PLAYER_REGEN_ENABLED. Visibility by mode runs through a state driver, alpha, textures and
-- texts stay writable in a fight. The flyout is a plain frame on UIParent, placed with absolute coordinates
-- and never anchored to a secure button, so it opens and rebuilds in a fight (a click then queues the swap).
-- The key bindings click hidden secure buttons of their own (ForeverGuidesUse<slot>), see Bindings.xml.
--
-- In a fight the weapon slots open a secure list instead (Modules/GearCombatList.lua).
-- A bar with kind = "sets" carries one button per gear set instead (spec.sets = ordered set ids,
-- Modules/GearSetBar.lua).
--
-- Frames are never destroyed (the client cannot): a removed bar goes to a pool and is reused. Moving and pinning
-- happen on a grip of the bar and, in edit mode, on an outline over the whole bar; both are plain frames on
-- UIParent anchored to the bar, so they work in a fight too (moving itself is refused there).
--
-- API (ns.GearBar): Apply() builds/updates the bars (deferred in combat), Refresh() repaints, OpenFlyout(slot),
-- CloseFlyout(), Button(slot), Frame() (first bar), FrameOf(id), FrameOfSlot(slot), Flyout(), Pending(),
-- UsesItem(slot), UpdateUse(), Check() (the chat diagnosis of /fg gearbar check);
-- for the configuration: Bars() (drawn on this character), Listed() (global and own, for the page), Others() (bars of
-- other characters), Owner(), IsOn(id), SetOn(id, on), CopyHere(id), AddBar(spec), RemoveBar(id), UpdateBar(id, patch),
-- SetEditMode(on), EditMode(), BarName(spec, index). Event FG_GEARBARS_CHANGED (kind, id) after every change of a bar, its position or the
-- edit mode.
local _, ns = ...

local GB, GSW, GS = ns.GearBarLogic, ns.GearSwap, ns.GearSlotLogic
local Bar = {}
ns.GearBar = Bar

local POOL_MAX = 30
local CLOSE_DELAY = 0.3
local DEFAULT_POSITION = { point = "BOTTOM", rel = "BOTTOM", x = 0, y = 150 }
local DEFAULT_STEP = 60
local GRIP_W, GRIP_H = 16, 10
local SCALE_STEP = 10
local HOVER_TICK = 0.1
local TOKENS = {
  "HeadSlot",
  "NeckSlot",
  "ShoulderSlot",
  "ShirtSlot",
  "ChestSlot",
  "WaistSlot",
  "LegsSlot",
  "FeetSlot",
  "WristSlot",
  "HandsSlot",
  "Finger0Slot",
  "Finger1Slot",
  "Trinket0Slot",
  "Trinket1Slot",
  "BackSlot",
  "MainHandSlot",
  "SecondaryHandSlot",
  "RangedSlot",
  "TabardSlot",
}

-- entries[id] = { id, frame, overlay, grip }; order lists the ids as the settings do.
local entries, order, pool = {}, {}, {}
local slotEntry = {}
local created = 0
local editing = false
local highlighted
-- Outside edit mode the outline of the bar picked on the page only flashes briefly, so it does not read
-- as a selected state on screen.
local FLASH_SECONDS = 2
local flashing = false
local flashToken = 0
local flyout
local buttons, useButtons = {}, {}
local queued, alerts, soons, timers = {}, {}, {}, {}
local pending = false

-- Game access -------------------------------------------------------------------------------------------------

local function global(name)
  local f = rawget(_G, name)
  return type(f) == "function" and f or nil
end

local function method(tableName, name)
  local t = rawget(_G, tableName)
  return type(t) == "table" and type(t[name]) == "function" and t[name] or nil
end

local function open(v)
  local guard = global("issecretvalue")
  if guard then
    local ok, secret = pcall(guard, v)
    return ok and not secret
  end
  return true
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

local function now()
  local f = global("GetTime")
  return f and f() or 0
end

local function number(v)
  if type(v) == "number" and v == v and open(v) then
    return v
  end
end

-- The character this addon runs on ("Name-Realm"), nil when the client does not tell yet.
local function charKey()
  return ns.LoadState and ns.LoadState.Character() or nil
end

-- Bars switched off on this character: { [barId] = true } (global bars only; a character bar is simply deleted).
local function offSet()
  local off = ns.charDB and ns.charDB.gearBarsOff
  return type(off) == "table" and off or {}
end

-- Every reader of GB.Clean (the swap, rotation and combat modules too) sees the bars of this character only.
GB.viewProvider = function()
  return { char = charKey(), off = offSet() }
end

-- The bars drawn on this character.
local function settings()
  local s = ns.db and ns.db.settings
  return GB.Clean(s and s.gearBar)
end

-- Every stored bar of the account, for the writers and the page.
local function stored()
  local s = ns.db and ns.db.settings
  return GB.Clean(s and s.gearBar, false).bars
end

-- Bars ---------------------------------------------------------------------------------------------------------------

-- The bar that holds the slot, or the flat view of the first bar (size, columns, direction of the list).
local function specOf(slot)
  local cfg = settings()
  return GB.BarOfSlot(cfg.bars, slot) or cfg
end

local function specById(id)
  for i, b in ipairs(settings().bars) do
    if b.id == id then
      return b, i
    end
  end
end

function Bar.BarName(spec, index)
  if spec.name ~= "" then
    return spec.name
  end
  if table.concat(spec.slots, ",") == table.concat(GB.DEFAULT_SLOTS, ",") then
    return ns.L["gearbar.bar.trinkets"]
  end
  return string.format(ns.L["gearbar.bar.numbered"], index)
end

local function changed(kind, id)
  if ns.Emit then
    ns.Emit("FG_GEARBARS_CHANGED", kind, id)
  end
end

-- Position ----------------------------------------------------------------------------------------------------------

local function savedPosition(id)
  local all = ns.charDB and ns.charDB.gearBars
  local p = type(all) == "table" and all[id] or nil
  return type(p) == "table" and p or nil
end

local function applyPosition(entry, index)
  local p = savedPosition(entry.id)
  local d = DEFAULT_POSITION
  entry.frame:ClearAllPoints()
  if not p then
    entry.frame:SetPoint(d.point, rawget(_G, "UIParent"), d.rel, d.x, d.y + (index - 1) * DEFAULT_STEP)
    return
  end
  entry.frame:SetPoint(
    type(p.point) == "string" and p.point or d.point,
    rawget(_G, "UIParent"),
    type(p.rel) == "string" and p.rel or d.rel,
    number(p.x) or d.x,
    number(p.y) or d.y
  )
end

local function savePosition(entry)
  if not ns.charDB then
    return
  end
  local point, _, rel, x, y = entry.frame:GetPoint(1)
  ns.charDB.gearBars = type(ns.charDB.gearBars) == "table" and ns.charDB.gearBars or {}
  ns.charDB.gearBars[entry.id] = { point = point, rel = rel, x = number(x) or 0, y = number(y) or 0 }
  changed("position", entry.id)
end

-- Forgets the saved position of one bar, or of all bars without an id.
function Bar.ResetPosition(id)
  local all = ns.charDB and ns.charDB.gearBars
  if type(all) == "table" then
    if id then
      all[id] = nil
    else
      ns.charDB.gearBars = nil
    end
  end
  if not ns.InCombat() then
    for i, key in ipairs(order) do
      if entries[key] and (id == nil or id == key) then
        applyPosition(entries[key], i)
      end
    end
  end
end

local function startMove(entry)
  local spec = specById(entry.id)
  if not spec or spec.locked or ns.InCombat() then
    return
  end
  entry.frame:StartMoving()
  entry.frame.moving = true
end

local function stopMove(entry)
  if entry.frame.moving then
    entry.frame.moving = nil
    pcall(entry.frame.StopMovingOrSizing, entry.frame)
    savePosition(entry)
  end
end

-- Slot data -------------------------------------------------------------------------------------------------------

local function slotTexture(slot)
  local texture = call(global("GetInventoryItemTexture"), "player", slot)
  if texture ~= nil and open(texture) then
    return texture, true
  end
  local _, empty = call(global("GetInventorySlotInfo"), TOKENS[slot])
  return empty, false
end

-- Texture of the worn item, or of the empty slot; used by the bar page too.
function Bar.SlotTexture(slot)
  return (slotTexture(slot))
end

local function itemOf(slot)
  local id = call(global("GetInventoryItemID"), "player", slot)
  return ns.ItemInfo.readable(id) and id or nil
end

ns.AddLocale("enUS", {
  ["gearbar.bar.trinkets"] = "Trinkets",
  ["gearbar.bar.numbered"] = "Bar %d",
  ["gearbar.grip.free"] = "Drag to move. Right click pins the bar.",
  ["gearbar.grip.pinned"] = "The bar is pinned. Right click unpins it.",
  ["gearbar.grip.pin"] = "pinned",
  ["gearbar.edit.combat"] = "The gear bars cannot be edited during a fight.",
  ["gearbar.edit.on"] = "Edit mode of the gear bars is on: drag a bar to move it, right click pins it, the mouse wheel resizes it. Same command again to leave.",
  ["gearbar.edit.off"] = "Edit mode of the gear bars is off.",
  ["gearbar.edit.none"] = "There is no gear bar yet. Turn the gear bar on in the settings first.",
  ["gearbar.empty"] = "No fitting items in your bags",
  ["gearbar.pick.tip"] = "{key:gearPick}: hide it from this list, or take it out of the selection.",
  ["gearbar.pick.hidden"] = "%s is hidden in this list now. You can show it again on the page Gear bars.",
  ["gearbar.pick.removed"] = "%s is no longer selected for this slot. Select items on the page Gear bars.",
  ["gearbar.pick.shown"] = "%s is listed again.",
  ["gearbar.pick.added"] = "%s is selected for this slot.",
  ["gearbar.check.why.profession"] = "profession item (shown by the option for profession items)",
  ["gearbar.check.why.fishing"] = "fishing pole (hidden by the option for fishing poles)",
  ["gearbar.check.why.hidden"] = "hidden by you",
  ["gearbar.check.why.notpicked"] = "not selected",
  ["gearbar.check.filtered"] = "    %s: left out, %s.",
  ["gearbar.check.head"] = "Gear bar check: the gear bar is %s, %d bar(s).",
  ["gearbar.check.on"] = "on",
  ["gearbar.check.off"] = "off",
  ["gearbar.check.bar"] = 'Bar %d "%s": opens by %s, list frame %s.',
  ["gearbar.check.open.both"] = "hover and click",
  ["gearbar.check.open.click"] = "click only",
  ["gearbar.check.frame.none"] = "not built yet",
  ["gearbar.check.frame.hidden"] = "built, hidden",
  ["gearbar.check.frame.shown"] = "built, shown",
  ["gearbar.check.nothing"] = "nothing",
  ["gearbar.check.slot"] = "  %s: worn %s, %d fitting item(s) in the bags.",
  ["gearbar.check.confirm"] = "    %s: fits, the game asks to bind it first.",
  ["gearbar.check.left.use"] = "use the item",
  ["gearbar.check.left.list"] = "open the list",
  ["gearbar.check.state.yes"] = "yes",
  ["gearbar.check.state.no"] = "no",
  ["gearbar.check.state.unknown"] = "unknown",
  ["gearbar.check.left"] = "    %s: left click will %s, use effect: %s (%s).",
  ["gearbar.check.dualwield"] = "    %s: one-hand weapon, needs dual wield.",
  ["gearbar.check.nofit"] = "    %d other gear item(s) in the bags belong to other slots.",
  ["gearbar.check.pending"] = "No equip location known yet (the client still loads the item): %s",
  ["gearbar.check.unreadable"] = "Unreadable item in bag %d, slot %d: the client hides it from the addon.",
})
ns.AddLocale("deDE", {
  ["gearbar.bar.trinkets"] = "Schmuck",
  ["gearbar.bar.numbered"] = "Leiste %d",
  ["gearbar.grip.free"] = "Ziehen verschiebt die Leiste. Rechtsklick sperrt sie.",
  ["gearbar.grip.pinned"] = "Die Leiste ist gesperrt. Rechtsklick gibt sie wieder frei.",
  ["gearbar.grip.pin"] = "gesperrt",
  ["gearbar.edit.combat"] = "Die Ausrüstungsleisten lassen sich im Kampf nicht bearbeiten.",
  ["gearbar.edit.on"] = "Bearbeitungsmodus der Ausrüstungsleisten ist an: Leiste ziehen zum Verschieben, Rechtsklick sperrt sie, das Mausrad ändert die Größe. Derselbe Befehl beendet ihn.",
  ["gearbar.edit.off"] = "Bearbeitungsmodus der Ausrüstungsleisten ist aus.",
  ["gearbar.edit.none"] = "Es gibt noch keine Ausrüstungsleiste. Schalte sie zuerst in den Einstellungen ein.",
  ["gearbar.empty"] = "Keine passenden Items in den Taschen",
  ["gearbar.pick.tip"] = "{key:gearPick}: blendet es in dieser Liste aus oder nimmt es aus der Auswahl.",
  ["gearbar.pick.hidden"] = "%s ist in dieser Liste jetzt ausgeblendet. Auf der Seite Ausrüstungsleisten blendest du es wieder ein.",
  ["gearbar.pick.removed"] = "%s ist für diesen Platz nicht mehr ausgewählt. Items wählst du auf der Seite Ausrüstungsleisten.",
  ["gearbar.pick.shown"] = "%s steht wieder in der Liste.",
  ["gearbar.pick.added"] = "%s ist für diesen Platz ausgewählt.",
  ["gearbar.check.why.profession"] = "Berufsitem (die Option für Berufsitems zeigt es)",
  ["gearbar.check.why.fishing"] = "Angelrute (von der Option für Angelruten ausgeblendet)",
  ["gearbar.check.why.hidden"] = "von dir ausgeblendet",
  ["gearbar.check.why.notpicked"] = "nicht ausgewählt",
  ["gearbar.check.filtered"] = "    %s: nicht in der Liste, %s.",
  ["gearbar.check.head"] = "Leistenprüfung: Die Ausrüstungsleiste ist %s, %d Leiste(n).",
  ["gearbar.check.on"] = "an",
  ["gearbar.check.off"] = "aus",
  ["gearbar.check.bar"] = 'Leiste %d "%s": öffnet per %s, Listenfenster %s.',
  ["gearbar.check.open.both"] = "Darüberfahren und Klick",
  ["gearbar.check.open.click"] = "nur Klick",
  ["gearbar.check.frame.none"] = "noch nicht gebaut",
  ["gearbar.check.frame.hidden"] = "gebaut, versteckt",
  ["gearbar.check.frame.shown"] = "gebaut, sichtbar",
  ["gearbar.check.nothing"] = "nichts",
  ["gearbar.check.slot"] = "  %s: getragen %s, %d passende(s) Item(s) in den Taschen.",
  ["gearbar.check.confirm"] = "    %s: passt, das Spiel fragt vorher nach dem Binden.",
  ["gearbar.check.left.use"] = "das Item benutzen",
  ["gearbar.check.left.list"] = "die Liste öffnen",
  ["gearbar.check.state.yes"] = "ja",
  ["gearbar.check.state.no"] = "nein",
  ["gearbar.check.state.unknown"] = "unbekannt",
  ["gearbar.check.left"] = "    %s: Linksklick wird %s, Benutzen-Effekt: %s (%s).",
  ["gearbar.check.dualwield"] = "    %s: Einhandwaffe, braucht Beidhändigkeit.",
  ["gearbar.check.nofit"] = "    %d andere Ausrüstungsteile in den Taschen gehören zu anderen Plätzen.",
  ["gearbar.check.pending"] = "Noch keine Ausrüstungsart bekannt (der Client lädt das Item noch): %s",
  ["gearbar.check.unreadable"] = "Nicht lesbares Item in Tasche %d, Platz %d: der Client verbirgt es vor dem Addon.",
})

local function hasUse(itemId)
  local name = call(method("C_Item", "GetItemSpell") or global("GetItemSpell"), itemId)
  return open(name) and name ~= nil
end

local requested = {}
-- Set while a worn item has no loaded data: only then do item data events matter to the bar.
local waiting = false

local function spellOf(f, ref)
  local name = call(f, ref)
  if name ~= nil and open(name) then
    return true
  end
end

-- true: a "Use:" line on the worn item; false: tooltip read without one; nil: no readable tooltip.
local function tooltipUse(slot)
  local data = call(method("C_TooltipInfo", "GetInventoryItem"), "player", slot)
  if type(data) ~= "table" or type(data.lines) ~= "table" or not open(data) then
    return nil
  end
  local trigger = rawget(_G, "ITEM_SPELL_TRIGGER_ONUSE")
  local seen = false
  for _, line in ipairs(data.lines) do
    local text = type(line) == "table" and line.leftText
    if type(text) == "string" and open(text) then
      seen = true
      if
        text:find("Use:", 1, true) == 1
        or text:find("Benutzen:", 1, true) == 1
        or (type(trigger) == "string" and trigger ~= "" and text:find(trigger, 1, true) == 1)
      then
        return true
      end
    end
  end
  return seen and false or nil
end

local function infoLoaded(id)
  local name = call(method("C_Item", "GetItemInfo") or global("GetItemInfo"), id)
  return type(name) == "string" and open(name)
end

-- Does the worn item have a use effect: "yes" / "no" / "unknown" and the source of the answer. "no" needs the item
-- data to be loaded; until then the answer is "unknown" and the data is requested (GET_ITEM_INFO_RECEIVED and
-- ITEM_DATA_LOAD_RESULT re-evaluate the bar).
function Bar.UseState(slot)
  local id = itemOf(slot)
  if id == nil then
    return "no", "empty"
  end
  local link = call(global("GetInventoryItemLink"), "player", slot)
  if type(link) ~= "string" or not open(link) then
    link = nil
  end
  local api, legacy = method("C_Item", "GetItemSpell"), global("GetItemSpell")
  if spellOf(api, id) or (link and spellOf(api, link)) then
    return "yes", "C_Item.GetItemSpell"
  end
  if spellOf(legacy, id) or (link and spellOf(legacy, link)) then
    return "yes", "GetItemSpell"
  end
  local tip = tooltipUse(slot)
  if tip then
    return "yes", "tooltip"
  end
  if infoLoaded(id) then
    return "no", tip == false and "tooltip" or "item data"
  end
  if not requested[id] then
    requested[id] = true
    call(method("C_Item", "RequestLoadItemDataByID"), id)
  end
  waiting = true
  return "unknown", "not loaded"
end

-- True when a left click on the slot uses the worn item: per the bar option, a trinket, or a use effect that is
-- found or not yet known. Only a worn non-trinket item without a use effect (and an empty slot) opens the list.
function Bar.UsesItem(slot)
  local state = Bar.UseState(slot)
  if state == "no" and itemOf(slot) == nil then
    return false
  end
  return GB.LeftUses(specOf(slot).left, slot, state)
end

local clickFlyout

-- Start and duration of the cooldown of a worn item; nil for a value the game keeps secret.
local function cooldownOf(slot)
  local start, duration = call(global("GetInventoryItemCooldown"), "player", slot)
  return number(start), number(duration), start, duration
end

function Bar.SlotName(slot)
  return ns.L["gearbar.slot." .. slot]
end

-- Buttons -------------------------------------------------------------------------------------------------------------

local function skinned(btn)
  local skins = ns.Skins
  if skins and skins.Apply then
    local want = skins.isForever and skins.isForever() or false
    btn.fgSkin = skins.Apply(btn, "card", want)
  end
  local flat = not btn.fgSkin
  btn.fgBack:SetShown(flat)
  btn.fgEdge.show(flat)
  local inset = flat and 1 or 4
  btn.icon:ClearAllPoints()
  btn.icon:SetPoint("TOPLEFT", btn, "TOPLEFT", inset, -inset)
  btn.icon:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -inset, inset)
end

local function showTip(btn)
  local tip = rawget(_G, "GameTooltip")
  if not tip then
    return
  end
  pcall(function()
    tip:SetOwner(btn, "ANCHOR_RIGHT")
    ns.W.Tooltip.Lift(tip, btn)
    if itemOf(btn.slot) then
      tip:SetInventoryItem("player", btn.slot)
    else
      tip:SetText(Bar.SlotName(btn.slot) or "")
    end
    tip:Show()
  end)
end

local function hideTip()
  local tip = rawget(_G, "GameTooltip")
  if tip then
    pcall(tip.Hide, tip)
  end
end

local function newButton(slot, parent)
  local btn = CreateFrame("Button", "ForeverGuidesGearSlot" .. slot, parent, "SecureActionButtonTemplate")
  btn.slot = slot
  btn:RegisterForClicks("AnyUp")
  btn:RegisterForDrag("LeftButton")
  btn.fgBack = ns.W.Fill(btn, "surface2", 0.9)
  btn.icon = btn:CreateTexture(nil, "ARTWORK")
  btn.fgEdge = ns.W.Border(btn, "line", 0.6)
  btn.cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
  btn.cd:SetAllPoints(btn.icon)
  btn.count = btn:CreateFontString(nil, "OVERLAY")
  ns.Theme.applyFont(btn.count, "micro", nil, "OUTLINE")
  btn.count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
  btn.mark = btn:CreateTexture(nil, "OVERLAY")
  btn.mark:SetSize(8, 8)
  btn.mark:SetPoint("TOPLEFT", btn, "TOPLEFT", 2, -2)
  ns.Bind(btn.mark, function(t)
    t:SetColorTexture(ns.Theme.color("accent2", 1))
  end)
  btn.mark:Hide()
  btn.lock = btn:CreateTexture(nil, "OVERLAY")
  btn.lock:SetSize(8, 8)
  btn.lock:SetPoint("TOPRIGHT", btn, "TOPRIGHT", -2, -2)
  ns.Bind(btn.lock, function(t)
    t:SetColorTexture(ns.Theme.color("danger", 1))
  end)
  btn.lock:Hide()
  btn.flash = btn:CreateTexture(nil, "OVERLAY")
  btn.flash:SetAllPoints(btn.icon)
  btn.flash:SetColorTexture(1, 1, 1, 0.5)
  btn.flash:Hide()
  btn:SetScript("OnEnter", function(self)
    showTip(self)
    if specOf(self.slot).open ~= "click" then
      Bar.OpenFlyout(self.slot)
    end
  end)
  btn:SetScript("OnLeave", hideTip)
  btn:HookScript("OnClick", function(self, button)
    local held = ns.Keys.Matches("gearLock")
    if button == "LeftButton" and held and ns.GearRotation then
      ns.GearRotation.ToggleLock(self.slot)
    elseif button == "RightButton" or (button == "LeftButton" and not held and not Bar.UsesItem(self.slot)) then
      clickFlyout(self.slot)
    end
  end)
  btn:SetScript("OnDragStart", function(self)
    if slotEntry[self.slot] then
      startMove(slotEntry[self.slot])
    end
  end)
  btn:SetScript("OnDragStop", function(self)
    if slotEntry[self.slot] then
      stopMove(slotEntry[self.slot])
    end
  end)
  ns.Bind(btn, skinned)
  return btn
end

local function paintCooldown(btn)
  local start, duration, rawStart, rawDuration = cooldownOf(btn.slot)
  if start and duration then
    btn.cd:SetCooldown(start > 0 and duration > 0 and start or 0, start > 0 and duration > 0 and duration or 0)
  elseif rawStart ~= nil and rawDuration ~= nil then
    pcall(btn.cd.SetCooldown, btn.cd, rawStart, rawDuration)
  end
end

local function paintQuality(btn, slot)
  local quality = number(call(global("GetInventoryItemQuality"), "player", slot))
  local r, g, b
  if quality and quality > 1 then
    r, g, b = call(global("GetItemQualityColor"), quality)
  end
  if type(r) == "number" and type(g) == "number" and type(b) == "number" then
    local hex = string.format("#%02x%02x%02x", r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
    btn.fgEdge.set(hex, 1)
  else
    btn.fgEdge.set("line", 0.6)
  end
end

local function paint(btn)
  local slot = btn.slot
  local texture, worn = slotTexture(slot)
  btn.icon:SetTexture(texture)
  btn.icon:SetAlpha(worn and 1 or 0.35)
  local count = number(call(global("GetInventoryItemCount"), "player", slot))
  btn.count:SetText(worn and count and count > 1 and tostring(count) or "")
  paintQuality(btn, slot)
  paintCooldown(btn)
  btn.mark:SetShown(queued[slot] == true)
  btn.lock:SetShown(ns.GearRotation ~= nil and ns.GearRotation.IsLocked(slot))
end

-- Grip and edit outline ---------------------------------------------------------------------------------------------

local function gripTip(owner, entry)
  local tipFrame = rawget(_G, "GameTooltip")
  local spec, index = specById(entry.id)
  if not (tipFrame and spec) then
    return
  end
  pcall(function()
    tipFrame:SetOwner(owner, "ANCHOR_TOP")
    ns.W.Tooltip.Lift(tipFrame, owner)
    tipFrame:SetText(Bar.BarName(spec, index))
    tipFrame:AddLine(ns.L[spec.locked and "gearbar.grip.pinned" or "gearbar.grip.free"], 1, 1, 1, true)
    tipFrame:Show()
  end)
end

-- Drag moves the bar, right click pins or unpins it, the wheel resizes it in edit mode.
local function wire(entry, region)
  region:RegisterForClicks("RightButtonUp")
  region:RegisterForDrag("LeftButton")
  region:SetScript("OnDragStart", function()
    startMove(entry)
  end)
  region:SetScript("OnDragStop", function()
    stopMove(entry)
  end)
  region:SetScript("OnClick", function(_, button)
    local spec = specById(entry.id)
    if button == "RightButton" and spec then
      Bar.UpdateBar(entry.id, { locked = not spec.locked })
    end
  end)
  region:EnableMouseWheel(true)
  region:SetScript("OnMouseWheel", function(_, delta)
    local spec = specById(entry.id)
    if editing and spec and not ns.InCombat() and type(delta) == "number" and delta ~= 0 then
      Bar.UpdateBar(entry.id, { scale = spec.scale + (delta > 0 and SCALE_STEP or -SCALE_STEP) })
    end
  end)
  region:SetScript("OnEnter", function(self)
    gripTip(self, entry)
  end)
  region:SetScript("OnLeave", hideTip)
end

-- Layer order (strata, then frame level): the bar sits in MEDIUM like the HUD areas and the game's panels, so a panel
-- that opens over it covers it. Grip, outline, badges and the P button follow the bar's strata a few levels above
-- it (never a higher strata, or they would show through a panel). The lists (flyout, combat list) take the bar's
-- strata, or the strata of the highest HUD area, with a level above every area window (an area window and its
-- hit frame reach about 120 levels above its base). The cursor ring may lie in FULLSCREEN by its own setting; a
-- list cannot go there without covering the panels. A panel that opens closes the flyout.
local CHROME_LEVEL = 5
local AREA_SPAN = 120
local STRATA_RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4 }

local function syncChrome(entry)
  local frame = entry.frame
  local strata, level = frame:GetFrameStrata(), frame:GetFrameLevel() + CHROME_LEVEL
  for _, f in ipairs({ entry.overlay, entry.grip }) do
    if f:GetFrameStrata() ~= strata then
      f:SetFrameStrata(strata)
    end
    if f:GetFrameLevel() ~= level then
      f:SetFrameLevel(level)
    end
  end
end

-- Strata and level for a list of the bar `barFrame`.
function Bar.ListLayer(barFrame)
  local strata = barFrame and barFrame:GetFrameStrata() or "MEDIUM"
  local areas = ns.Areas
  local frames = {}
  if areas and areas.Ids then
    for _, id in ipairs(areas.Ids()) do
      local a = areas.Get(id)
      if a and a.frame then
        frames[#frames + 1] = a.frame
        if (STRATA_RANK[a.frame:GetFrameStrata()] or 0) > (STRATA_RANK[strata] or 0) then
          strata = a.frame:GetFrameStrata()
        end
      end
    end
  end
  local level = barFrame and barFrame:GetFrameLevel() or 1
  for _, f in ipairs(frames) do
    if f:GetFrameStrata() == strata then
      level = math.max(level, f:GetFrameLevel() + AREA_SPAN)
    end
  end
  return strata, math.min(level + 1, 9000)
end

local function newChrome(entry)
  local ui = rawget(_G, "UIParent")
  local overlay = CreateFrame("Button", nil, ui)
  overlay:SetAllPoints(entry.frame)
  ns.W.Fill(overlay, "accent2", 0.25)
  overlay.edge = ns.W.Border(overlay, "accent2", 1)
  overlay.label = ns.W.Text(overlay, { role = "micro", justify = "CENTER" })
  overlay.label:SetPoint("CENTER", overlay, "CENTER", 0, 0)
  overlay:Hide()
  local grip = CreateFrame("Button", nil, ui)
  grip:SetSize(GRIP_W, GRIP_H)
  grip:SetPoint("BOTTOMLEFT", entry.frame, "TOPLEFT", 0, 2)
  grip.tint = grip:CreateTexture(nil, "ARTWORK")
  grip.tint:SetAllPoints()
  grip.edge = ns.W.Border(grip, "line", 0.8)
  grip:SetAlpha(0)
  grip:Hide()
  entry.overlay, entry.grip = overlay, grip
  syncChrome(entry)
  wire(entry, overlay)
  wire(entry, grip)
end

-- Colors and texts of the grip and the outline (a pinned bar is red).
local function paintChrome(entry, spec, index)
  local name = Bar.BarName(spec, index)
  if spec.locked then
    name = name .. " (" .. ns.L["gearbar.grip.pin"] .. ")"
  end
  entry.overlay.label:SetText(name)
  entry.grip.tint:SetColorTexture(ns.Theme.color(spec.locked and "danger" or "accent2", 1))
end

-- Edit mode shows every outline; the grip of a bar that is shown appears while the mouse is over the bar.
local function chrome(entry)
  if not entry or not entry.id then
    return
  end
  syncChrome(entry)
  local shown = entry.frame:IsShown()
  local hover = shown and (entry.frame:IsMouseOver() or entry.grip:IsMouseOver())
  entry.overlay:SetShown(editing or (flashing and entry.id == highlighted))
  entry.overlay:EnableMouse(editing)
  entry.grip:SetShown(editing or shown)
  entry.grip:SetAlpha((editing or hover) and 1 or 0)
end

local watcher
local function watch()
  if watcher then
    return
  end
  watcher = CreateFrame("Frame", nil, rawget(_G, "UIParent"))
  local acc = 0
  watcher:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + (elapsed or 0)
    if acc < HOVER_TICK then
      return
    end
    acc = 0
    for _, id in ipairs(order) do
      chrome(entries[id])
    end
  end)
end

function Bar.Refresh()
  if #order == 0 then
    return
  end
  for _, btn in pairs(buttons) do
    paint(btn)
  end
  local fight = ns.InCombat()
  for i, spec in ipairs(settings().bars) do
    local entry = entries[spec.id]
    if entry then
      entry.frame:SetAlpha(GB.Alpha(spec, fight))
      paintChrome(entry, spec, i)
      chrome(entry)
    end
  end
end

-- Build and layout (out of combat) -----------------------------------------------------------------------------------

-- Left click on the slot button: the macro "/use <slot>" while the worn item has a use effect, no action
-- otherwise (the click then opens the list, see the OnClick hook). Out of combat only.
function Bar.ApplyUse(btn)
  local use = Bar.UsesItem(btn.slot)
  if btn.fgUse == use then
    return
  end
  btn.fgUse = use
  btn:SetAttribute("*type1", use and "macro" or nil)
  btn:SetAttribute("*macrotext1", use and "/use " .. btn.slot or nil)
end

-- Follows a changed item: out of combat now, in a fight when the end of it comes (the bar is rebuilt then).
function Bar.UpdateUse()
  local fight = ns.InCombat()
  for slot, btn in pairs(buttons) do
    if slotEntry[slot] then
      if not fight then
        Bar.ApplyUse(btn)
      elseif btn.fgUse ~= Bar.UsesItem(slot) then
        pending = true
      end
    end
  end
end

local function layoutBar(entry, spec, cfg)
  local frame = entry.frame
  local list = {}
  for _, slot in ipairs(spec.slots) do
    buttons[slot] = buttons[slot] or newButton(slot, frame)
    if buttons[slot]:GetParent() ~= frame then
      buttons[slot]:SetParent(frame)
    end
    slotEntry[slot] = entry
    list[#list + 1] = buttons[slot]
  end
  local count = #list
  if spec.kind == "sets" then
    count = ns.GearSetBar.Layout(entry, spec, { start = startMove, stop = stopMove })
  else
    ns.GearSetBar.Hide(frame)
  end
  local positions, w, h = GB.Layout(count, spec.size, spec.vertical)
  frame:SetSize(w, h)
  frame:SetScale(spec.scale / 100)
  syncChrome(entry)
  for i, btn in ipairs(list) do
    btn:ClearAllPoints()
    btn:SetSize(spec.size, spec.size)
    btn:SetPoint("TOPLEFT", frame, "TOPLEFT", positions[i].x, positions[i].y)
    -- The click that holds the item must not use it as well: an empty action for that modifier combination.
    local prefix = GB.ModifierPrefix(ns.Keys.Get("gearLock"))
    if btn.fgLockPrefix and btn.fgLockPrefix ~= prefix then
      btn:SetAttribute(btn.fgLockPrefix .. "type1", nil)
    end
    -- (no prefix = no hold key: "type1" would beat the "*type1" of the use macro)
    if prefix ~= "" then
      btn:SetAttribute(prefix .. "type1", "")
    end
    btn.fgLockPrefix = prefix
    Bar.ApplyUse(btn)
    btn:Show()
  end
  local driver = rawget(_G, "RegisterStateDriver")
  if driver then
    driver(frame, "visibility", GB.Driver(cfg.enabled and spec.show or "hidden"))
  end
end

local function acquire(id)
  local entry = table.remove(pool)
  if not entry then
    created = created + 1
    local frame = CreateFrame(
      "Frame",
      created == 1 and "ForeverGuidesGearBar" or "ForeverGuidesGearBar" .. created,
      rawget(_G, "UIParent")
    )
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(false)
    frame:SetMovable(true)
    entry = { frame = frame }
    newChrome(entry)
  end
  entry.id = id
  entries[id] = entry
  return entry
end

local function release(entry)
  entries[entry.id] = nil
  entry.id = nil
  entry.frame:Hide()
  local driver = rawget(_G, "RegisterStateDriver")
  if driver then
    driver(entry.frame, "visibility", GB.Driver("hidden"))
  end
  entry.overlay:Hide()
  entry.grip:Hide()
  pool[#pool + 1] = entry
end

-- True while a change waits for the end of the fight.
function Bar.Pending()
  return pending
end

function Bar.Apply()
  if ns.InCombat() then
    pending = true
    return false
  end
  pending = false
  local cfg = settings()
  if #order == 0 and not cfg.enabled and not editing then
    return true
  end
  if type(rawget(_G, "CreateFrame")) ~= "function" then
    pending = true
    return false
  end
  slotEntry = {}
  local ids = {}
  for i, spec in ipairs(cfg.bars) do
    local fresh = entries[spec.id] == nil
    local entry = entries[spec.id] or acquire(spec.id)
    if fresh then
      applyPosition(entry, i)
    end
    ids[#ids + 1] = spec.id
    layoutBar(entry, spec, cfg)
  end
  local keep = {}
  for _, id in ipairs(ids) do
    keep[id] = true
  end
  for id, entry in pairs(entries) do
    if not keep[id] then
      release(entry)
    end
  end
  order = ids
  for slot, btn in pairs(buttons) do
    if not slotEntry[slot] then
      btn:Hide()
    end
  end
  -- The cog button of the gear profiles menu hangs on every bar that asks for it (an empty bar has no size to hang on).
  if ns.GearProfiles then
    local list = {}
    for _, spec in ipairs(cfg.bars) do
      local entry = entries[spec.id]
      if spec.menuButton and entry and (#spec.slots > 0 or #spec.sets > 0) then
        list[#list + 1] = { id = spec.id, frame = entry.frame, vertical = spec.vertical }
      end
    end
    ns.GearProfiles.Attach(list)
  end
  watch()
  Bar.Refresh()
  return true
end

-- The frame of the first bar.
function Bar.Frame()
  return order[1] and entries[order[1]].frame or nil
end

function Bar.FrameOf(id)
  return entries[id] and entries[id].frame or nil
end

-- The grip and the outline of the bar that holds `frame` (for tests and layering checks).
function Bar.Chrome(frame)
  for _, entry in pairs(entries) do
    if entry.frame == frame then
      return entry.grip, entry.overlay
    end
  end
end

function Bar.FrameOfSlot(slot)
  return slotEntry[slot] and slotEntry[slot].frame or nil
end

-- The grip and the edit outline of a bar (plain frames on UIParent).
function Bar.Grip(id)
  return entries[id] and entries[id].grip or nil
end

function Bar.Outline(id)
  return entries[id] and entries[id].overlay or nil
end

function Bar.Button(slot)
  return buttons[slot]
end

-- Configuration ------------------------------------------------------------------------------------------------------------

-- The cleaned bars in order, each { id, name, slots, vertical, scale, size, locked, show, alphaCombat, alphaIdle,
-- open, dir, cols }. The tables are copies.
function Bar.Bars()
  return settings().bars
end

-- The bars on the page of this character: the global ones (switched on or off here) and its own.
function Bar.Listed()
  return GB.Listed(stored(), charKey())
end

-- Character bars of the other characters of the account.
function Bar.Others()
  return GB.Others(stored(), charKey())
end

-- The character that owns the bars it creates, nil when unknown.
function Bar.Owner()
  return charKey()
end

-- Whether the bar is drawn on this character.
function Bar.IsOn(id)
  for _, b in ipairs(stored()) do
    if b.id == id then
      return GB.IsActive(b, charKey(), offSet())
    end
  end
  return false
end

-- Switches a global bar on or off for this character only.
function Bar.SetOn(id, on)
  local off = {}
  for k, v in pairs(offSet()) do
    off[k] = v
  end
  off[id] = on ~= true or nil
  if next(off) == nil then
    off = nil
  end
  ns.Store.setChar("gearBarsOff", off)
end

-- A copy of the character bar `id` of another character for this one. Returns the new id, or nil and the reason.
function Bar.CopyHere(id)
  local key = charKey()
  for _, b in ipairs(stored()) do
    if b.id == id and key then
      return Bar.AddBar(GB.CopySpec(b, key))
    end
  end
  return nil, "unknown"
end

local function write(list)
  ns.Store.set("settings.gearBar.bars", list)
end

-- Returns the new id, or nil and "full".
function Bar.AddBar(spec)
  spec = type(spec) == "table" and spec or {}
  if spec.scope == nil then
    spec.scope, spec.owner = "char", charKey()
  end
  local list, id = GB.AddBar(stored(), spec)
  if not list then
    return nil, id
  end
  write(list)
  return id
end

-- Adds a received bar (spec as for AddBar) without changing any existing bar. Returns the new id and the slots dropped
-- because another bar of this character has them, or nil and "full" | "empty". plan = true only checks it, nothing is stored.
function Bar.ImportBar(spec, plan)
  spec = type(spec) == "table" and spec or {}
  if spec.scope == nil then
    spec.scope, spec.owner = "char", charKey()
  end
  local list, id, dropped = GB.ImportBar(stored(), spec)
  if not list then
    return nil, id
  end
  if not plan then
    write(list)
  end
  return id, dropped
end

function Bar.RemoveBar(id)
  local list, why = GB.RemoveBar(stored(), id)
  if not list then
    return nil, why
  end
  local all = ns.charDB and ns.charDB.gearBars
  if type(all) == "table" then
    all[id] = nil
  end
  if offSet()[id] then
    Bar.SetOn(id, true)
  end
  write(list)
  return true
end

-- patch: any of the fields of a bar except the id; a slot taken for this bar leaves the other bars.
function Bar.UpdateBar(id, patch)
  local list, why = GB.PatchBar(stored(), id, type(patch) == "table" and patch or {})
  if not list then
    return nil, why
  end
  write(list)
  return true
end

-- The mode of the item choice of `slot` ("all" or "only") on the bar that holds it.
function Bar.SetPickMode(slot, mode)
  local spec = GB.BarOfSlot(settings().bars, slot)
  if not spec or (mode ~= "all" and mode ~= "only") then
    return nil, "unknown"
  end
  return Bar.UpdateBar(spec.id, { pick = GB.PickMode(spec.pick, slot, mode) })
end

-- Flips an item in the choice of `slot`. Returns whether the item is listed afterwards, nil without a bar.
function Bar.TogglePick(slot, itemId)
  local spec = GB.BarOfSlot(settings().bars, slot)
  if not (spec and type(itemId) == "number") then
    return nil
  end
  local pick, listed = GB.PickToggle(spec.pick, slot, itemId)
  if not Bar.UpdateBar(spec.id, { pick = pick }) then
    return nil
  end
  return listed
end

function Bar.EditMode()
  return editing
end

-- Out of combat only: the bars that are not built yet get their frames first, so empty bars have an outline.
-- Chat command: switches the edit mode and says what happened.
function Bar.ToggleEdit()
  if #settings().bars == 0 then
    ns.Notify(ns.L["gearbar.edit.none"], "info")
    return
  end
  if Bar.SetEditMode(not editing) then
    ns.Notify(ns.L[editing and "gearbar.edit.on" or "gearbar.edit.off"], "info")
  end
end

-- Flashes the outline of the bar whose settings were just opened (nil: none). Edit mode shows all of them.
function Bar.Highlight(id)
  if highlighted == id then
    return
  end
  highlighted = id
  flashToken = flashToken + 1
  flashing = id ~= nil
  local token = flashToken
  local timer = rawget(_G, "C_Timer")
  if flashing and type(timer) == "table" and type(timer.After) == "function" then
    timer.After(FLASH_SECONDS, function()
      if token ~= flashToken then
        return
      end
      flashing = false
      for _, barId in ipairs(order) do
        chrome(entries[barId])
      end
    end)
  end
  for _, barId in ipairs(order) do
    chrome(entries[barId])
  end
end

function Bar.SetEditMode(on)
  on = on == true
  if on == editing then
    return true
  end
  if on and ns.InCombat() then
    ns.Notify(ns.L["gearbar.edit.combat"], "warning")
    return false
  end
  editing = on
  if on then
    Bar.Apply()
    Bar.CloseFlyout()
  end
  for _, id in ipairs(order) do
    chrome(entries[id])
  end
  changed("edit")
  return true
end

-- Hidden buttons for the key bindings ----------------------------------------------------------------------------------

local function buildUse()
  if ns.InCombat() then
    pending = true
    return
  end
  for _, slot in ipairs(GB.USE_SLOTS) do
    if not useButtons[slot] then
      local btn =
        CreateFrame("Button", "ForeverGuidesUse" .. slot, rawget(_G, "UIParent"), "SecureActionButtonTemplate")
      btn:RegisterForClicks("AnyUp", "AnyDown")
      btn:SetAttribute("*type1", "macro")
      btn:SetAttribute("*macrotext1", "/use " .. slot)
      useButtons[slot] = btn
    end
  end
end

function Bar.UseButton(slot)
  return useButtons[slot]
end

-- Flyout ------------------------------------------------------------------------------------------------------------------------

local function iconOf(item)
  local get = method("C_Item", "GetItemIconByID") or global("GetItemIcon")
  local icon = call(get, item.itemId)
  if icon ~= nil and open(icon) then
    return icon
  end
end

local function failText(reason)
  if reason == "locked" or reason == "cursor" or reason == "backoff" then
    return ns.L["gearbar.busy"]
  end
  return ns.L["gearbar.noswap"]
end

local function pick(entry)
  local ok, result, reason = pcall(GSW.Equip, flyout.slot, entry.item)
  if not ok then
    ns.Notify(ns.L["gearbar.noswap"], "warning")
  elseif result == true then
    Bar.CloseFlyout()
  elseif result ~= "queued" then
    ns.Notify(failText(reason), "warning")
  end
end

-- Item choice of the slot: hides the item in the list, or in the mode "only" takes it out of the selection.
local function choose(entry)
  local item = entry.item
  local id = item and item.itemId
  if not id then
    return
  end
  -- The write refills the list, which frees this entry: the name is read first.
  local name = item.link or item.name or ("item:" .. id)
  local listed = Bar.TogglePick(flyout.slot, id)
  if listed == nil then
    return
  end
  ns.Notify(string.format(ns.L[listed and "gearbar.pick.shown" or "gearbar.pick.hidden"], name), "info")
end

-- Rotation list of the slot: click adds or removes the item, right click changes how it is treated.
local function edit(entry, button)
  local rot, slot, id = ns.GearRotation, flyout.slot, entry.item and entry.item.itemId
  if not id then
    return
  end
  local ok, result = pcall(function()
    if button == "RightButton" then
      return rot.InList(slot, id) and rot.CycleMode(id) or nil
    end
    return rot.ToggleItem(slot, id)
  end)
  if not ok or result == nil then
    ns.Notify(ns.L["gearbar.rot.cannot"], "warning")
  end
end

local function newEntry()
  local e = CreateFrame("Button", nil, flyout)
  e:RegisterForClicks("AnyUp")
  e.icon = e:CreateTexture(nil, "ARTWORK")
  e.icon:SetPoint("TOPLEFT", e, "TOPLEFT", 1, -1)
  e.icon:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", -1, 1)
  e.back = ns.W.Fill(e, "surface2", 0.95)
  e.edge = ns.W.Border(e, "line", 0.6)
  e.rank = e:CreateFontString(nil, "OVERLAY")
  ns.Theme.applyFont(e.rank, "micro", nil, "OUTLINE")
  e.rank:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", -2, 2)
  e.mark = e:CreateTexture(nil, "OVERLAY")
  e.mark:SetSize(6, 6)
  e.mark:SetPoint("TOPLEFT", e, "TOPLEFT", 2, -2)
  ns.Bind(e.mark, function(t)
    t:SetColorTexture(ns.Theme.color("accent2", 1))
  end)
  e:SetScript("OnClick", function(self, button)
    if ns.GearRotation and ns.Keys.Matches("gearPriority") then
      edit(self, button)
    elseif ns.Keys.Matches("gearPick") then
      choose(self)
    else
      pick(self)
    end
  end)
  e:SetScript("OnEnter", function(self)
    local tip = rawget(_G, "GameTooltip")
    if tip and self.item then
      pcall(function()
        tip:SetOwner(self, "ANCHOR_RIGHT")
        ns.W.Tooltip.Lift(tip, self)
        if self.item.link then
          tip:SetHyperlink(self.item.link)
        else
          tip:SetText(self.item.name or "")
        end
        local rot = ns.GearRotation
        local rank = rot and rot.Rank(flyout.slot, self.item.itemId)
        if rank then
          tip:AddLine(string.format(ns.L["gearbar.rot.rank"], rank), 1, 1, 1)
          local mode = rot.ModeText(self.item.itemId)
          if mode then
            tip:AddLine(mode, 1, 1, 1)
          end
        end
        tip:AddLine(ns.L["gearbar.pick.tip"], 0.7, 0.7, 0.7, true)
        tip:Show()
      end)
    end
  end)
  e:SetScript("OnLeave", hideTip)
  return e
end

local function buildFlyout()
  if flyout then
    return flyout
  end
  flyout = CreateFrame("Frame", "ForeverGuidesGearFlyout", rawget(_G, "UIParent"))
  flyout:SetClampedToScreen(true)
  flyout.entries = {}
  flyout.idle = 0
  flyout.back = ns.W.Fill(flyout, "surface2", 0.95)
  flyout.edge = ns.W.Border(flyout, "line", 0.6)
  flyout.empty = flyout:CreateFontString(nil, "OVERLAY")
  ns.Theme.applyFont(flyout.empty, "micro")
  flyout.empty:SetPoint("CENTER", flyout, "CENTER", 0, 0)
  flyout.empty:Hide()
  flyout.back:Hide()
  flyout.edge.show(false)
  flyout:Hide()
  -- The overlays (cursor ring, areas) step aside while the list is open, on every way it closes.
  flyout:HookScript("OnShow", function(self)
    if ns.Cursor then
      ns.Cursor.Suppress(self, true, function()
        return self:IsShown()
      end)
    end
  end)
  flyout:HookScript("OnHide", function(self)
    if ns.Cursor then
      ns.Cursor.Suppress(self, false)
    end
  end)
  -- A game panel that opens covers the bar, so the list closes instead of floating over it.
  if type(rawget(_G, "ShowUIPanel")) == "function" and type(rawget(_G, "hooksecurefunc")) == "function" then
    hooksecurefunc("ShowUIPanel", function()
      Bar.CloseFlyout()
    end)
  end
  flyout:SetScript("OnUpdate", function(self, elapsed)
    local btn = buttons[self.slot]
    if not btn then
      return
    end
    if btn:IsMouseOver() or self:IsMouseOver() then
      self.idle = 0
    else
      self.idle = self.idle + (elapsed or 0)
      if self.idle >= CLOSE_DELAY and not self.sticky then
        Bar.CloseFlyout()
      end
    end
  end)
  return flyout
end

local function place(btn, w, h, dir)
  local ui = rawget(_G, "UIParent")
  local left, bottom = btn:GetLeft(), btn:GetBottom()
  if not (left and bottom) then
    return false
  end
  local ratio = (btn:GetEffectiveScale() or 1) / (ui:GetEffectiveScale() or 1)
  local dx, dy = GB.FlyoutOrigin(dir, btn:GetWidth(), btn:GetHeight(), w, h)
  flyout:SetScale(ratio)
  flyout:ClearAllPoints()
  flyout:SetPoint("BOTTOMLEFT", ui, "BOTTOMLEFT", left + dx, bottom + dy)
  return true
end

-- Rebuilds the entries for the slot the flyout shows. Frames come from a pool that only grows out of combat.
local function fill()
  local btn = buttons[flyout.slot]
  local cfg = specOf(flyout.slot)
  local list = GSW.Candidates(flyout.slot, { sort = "name" })
  local limit = #flyout.entries
  if not ns.InCombat() then
    while limit < math.min(#list, POOL_MAX) do
      flyout.entries[#flyout.entries + 1] = newEntry()
      limit = #flyout.entries
    end
  end
  local count = math.min(#list, limit, POOL_MAX)
  local size = cfg.size
  local positions, w, h = GB.FlyoutLayout(count, cfg.cols, size, cfg.dir)
  flyout:SetSize(w, h)
  local strata, level = Bar.ListLayer(ns.GearBar.FrameOfSlot(flyout.slot))
  flyout:SetFrameStrata(strata)
  flyout:SetFrameLevel(level)
  for i, e in ipairs(flyout.entries) do
    local item = list[i]
    if i <= count and item then
      e.item = item
      e:SetSize(size, size)
      e:ClearAllPoints()
      e:SetPoint("TOPLEFT", flyout, "TOPLEFT", positions[i].x, positions[i].y)
      e.icon:SetTexture(iconOf(item))
      e.mark:SetShown(item.elsewhere == true)
      local rank = ns.GearRotation and ns.GearRotation.Rank(flyout.slot, item.itemId)
      e.rank:SetText(rank and tostring(rank) or "")
      e:Show()
    else
      e.item = nil
      e:Hide()
    end
  end
  local none = count == 0
  flyout.back:SetShown(none)
  flyout.edge.show(none)
  flyout.empty:SetShown(none)
  if none then
    flyout.empty:SetText(ns.L["gearbar.empty"])
    w = math.max(flyout.empty:GetStringWidth() + 12, size)
    h = math.max(flyout.empty:GetStringHeight() + 8, GB.GAP * 4)
    flyout:SetSize(w, h)
  end
  if place(btn, w, h, cfg.dir) then
    flyout:Show()
  end
end

function Bar.OpenFlyout(slot)
  local btn = buttons[slot]
  if not (btn and btn:IsShown()) then
    return false
  end
  -- In a fight a weapon slot has its secure list (Modules/GearCombatList.lua); both never show together.
  if ns.InCombat() and ns.GearCombatList and ns.GearCombatList.Owns(slot) then
    return false
  end
  buildFlyout()
  if not (flyout:IsShown() and flyout.slot == slot) then
    flyout.sticky = false
  end
  flyout.slot = slot
  flyout.idle = 0
  fill()
  return flyout:IsShown()
end

-- A click opens the list and keeps it open until the next click, a pick or another slot; a second click
-- closes it. (The list opened by hover closes by itself when the mouse leaves.)
clickFlyout = function(slot)
  if flyout and flyout:IsShown() and flyout.slot == slot and flyout.sticky then
    Bar.CloseFlyout()
    return
  end
  if Bar.OpenFlyout(slot) then
    flyout.sticky = true
  end
end

function Bar.CloseFlyout()
  if flyout then
    flyout:Hide()
  end
end

function Bar.Flyout()
  return flyout
end

local function refillFlyout()
  if flyout and flyout:IsShown() then
    fill()
  end
end

-- Diagnosis (/fg gearbar check) -----------------------------------------------------------------------------------------------

local function itemLabel(r)
  if r.link then
    return r.link
  end
  return r.item and r.item.name or ("item:" .. tostring(r.itemId))
end

local function wornLabel(slot)
  local link = call(global("GetInventoryItemLink"), "player", slot)
  if type(link) == "string" and open(link) then
    return link
  end
  local id = itemOf(slot)
  return id and ("item:" .. id) or ns.L["gearbar.check.nothing"]
end

-- Prints per bar its open mode and the state of the list frame, per slot the worn item, the number of fitting
-- bag items and the bag items the list leaves out with the reason. Items the client does not tell enough
-- about (equip location not loaded, unreadable) are listed once, they are missing from every slot.
function Bar.Check()
  local L, say = ns.L, ns.Notify.chat
  local cfg = settings()
  say(string.format(L["gearbar.check.head"], L[cfg.enabled and "gearbar.check.on" or "gearbar.check.off"], #cfg.bars))
  local inspected = GSW.Inspect()
  local canDual = GSW.CanDualWield()
  for i, spec in ipairs(cfg.bars) do
    local frame = flyout and "shown" or "none"
    if flyout and not flyout:IsShown() then
      frame = "hidden"
    end
    say(
      string.format(
        L["gearbar.check.bar"],
        i,
        Bar.BarName(spec, i),
        L["gearbar.check.open." .. spec.open],
        L["gearbar.check.frame." .. frame]
      )
    )
    for _, slot in ipairs(spec.slots) do
      local ok, list = pcall(GSW.Candidates, slot, { sort = "name" })
      say(string.format(L["gearbar.check.slot"], Bar.SlotName(slot), wornLabel(slot), ok and #list or 0))
      local state, source = Bar.UseState(slot)
      say(
        string.format(
          L["gearbar.check.left"],
          Bar.SlotName(slot),
          L["gearbar.check.left." .. (Bar.UsesItem(slot) and "use" or "list")],
          L["gearbar.check.state." .. state],
          source
        )
      )
      local elsewhere = 0
      local filter = GSW.Filter(slot)
      for _, r in ipairs(inspected) do
        if r.state == "gear" then
          local verdict = GS.Verdict(slot, r.item, canDual)
          local why = (verdict == "fits" or verdict == "confirm") and GS.Reason(GSW.Classify(r.item), filter) or nil
          if why then
            say(string.format(L["gearbar.check.filtered"], itemLabel(r), L["gearbar.check.why." .. why]))
          elseif verdict == "confirm" or verdict == "dualwield" then
            say(string.format(L["gearbar.check." .. verdict], itemLabel(r)))
          elseif verdict == "nofit" then
            elsewhere = elsewhere + 1
          end
        end
      end
      if elsewhere > 0 then
        say(string.format(L["gearbar.check.nofit"], elsewhere))
      end
    end
  end
  for _, r in ipairs(inspected) do
    if r.state == "pending" then
      say(string.format(L["gearbar.check.pending"], itemLabel(r)))
    elseif r.state == "unreadable" then
      say(string.format(L["gearbar.check.unreadable"], r.bag, r.bagSlot))
    end
  end
end

-- Ready alert ---------------------------------------------------------------------------------------------------------------------

local function blink(btn)
  if not btn then
    return
  end
  local after = method("C_Timer", "After")
  local steps = ns.Theme.reduceMotion() and 1 or 5
  for i = 1, steps do
    if after then
      after((i - 1) * 0.25, function()
        btn.flash:SetShown(i % 2 == 1)
      end)
    end
  end
  if after then
    after(steps * 0.25 + 0.25, function()
      btn.flash:Hide()
    end)
  end
end

local function announce(slot, itemId, cfg, soon)
  local link = call(global("GetInventoryItemLink"), "player", slot)
  local name = open(link) and type(link) == "string" and link
    or call(global("GetItemInfo"), itemId)
    or Bar.SlotName(slot)
  local text = soon and string.format(ns.L["gearbar.soon"], tostring(name), soon)
    or string.format(ns.L["gearbar.ready"], tostring(name))
  if cfg.alertChat then
    ns.Notify.chat(text)
  end
  if cfg.alertCenter and ns.Alerts and ns.Alerts.Center then
    ns.Alerts.Center(text)
  end
  if cfg.alertSound then
    local kit = rawget(_G, "SOUNDKIT")
    local play = global("PlaySound")
    if play then
      pcall(play, type(kit) == "table" and kit.READY_CHECK or 8960)
    end
  end
  if cfg.alertFlash and not soon then
    blink(buttons[slot])
  end
end

local function schedule(key, endsAt)
  local after = method("C_Timer", "After")
  if not after or timers[key] == endsAt then
    return
  end
  timers[key] = endsAt
  after(math.max(endsAt - now(), 0) + 0.3, function()
    if timers[key] == endsAt then
      timers[key] = nil
    end
    Bar.CheckAlerts()
  end)
end

function Bar.CheckAlerts()
  local cfg = settings()
  if not cfg.enabled then
    return
  end
  for _, slot in ipairs(cfg.slots) do
    local id = itemOf(slot)
    local start, duration = cooldownOf(slot)
    local entry, fire = GB.NextAlert(alerts[slot], id, id ~= nil and hasUse(id), start, duration, now())
    alerts[slot] = entry
    if entry and entry.endsAt then
      schedule(slot, entry.endsAt)
    end
    if fire then
      ns.Safe("GearBar.announce", announce, slot, id, cfg)
    end
    if cfg.alertSoon then
      local lead = cfg.alertSoonSeconds
      local soon, warn = GB.NextSoon(soons[slot], id, id ~= nil and hasUse(id), start, duration, now(), lead)
      soons[slot] = soon
      if soon and soon.endsAt and not soon.warned then
        schedule("soon" .. slot, soon.endsAt - lead)
      end
      if warn then
        ns.Safe("GearBar.announce", announce, slot, id, cfg, lead)
      end
    end
  end
end

-- Events ---------------------------------------------------------------------------------------------------------------------------

local function repaint()
  Bar.Refresh()
  Bar.CheckAlerts()
end

ns.On("PLAYER_LOGIN", function()
  buildUse()
  Bar.Apply()
end)
ns.On("PLAYER_REGEN_ENABLED", function()
  if pending then
    buildUse()
    Bar.Apply()
  end
  Bar.Refresh()
end)
ns.On("PLAYER_REGEN_DISABLED", function()
  if flyout and flyout:IsShown() and ns.GearCombatList and ns.GearCombatList.Owns(flyout.slot) then
    Bar.CloseFlyout()
  end
  Bar.Refresh()
end)
ns.On("FG_SETTING_CHANGED", function(_, path, _, scope)
  if
    (
      scope == nil
      and type(path) == "string"
      and (path:find("^settings%.gearBar") or path == "settings.modKeys.gearLock")
    ) or (scope == "char" and path == "gearBarsOff")
  then
    Bar.Apply()
    refillFlyout()
    changed("bars")
  end
end)
ns.On("FG_UI_REFRESHED", function()
  Bar.Refresh()
end)
ns.On("FG_GEAR_CHANGED", function()
  Bar.UpdateUse()
  repaint()
  refillFlyout()
end)
ns.On("FG_GEAR_QUEUE", function(_, kind, slot)
  queued[slot] = kind == "queued" or nil
  if buttons[slot] then
    paint(buttons[slot])
  end
  refillFlyout()
end)
for _, event in ipairs({ "BAG_UPDATE_COOLDOWN", "SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_COOLDOWN" }) do
  ns.On(event, function()
    ns.Debounce("gearbar-cooldown", 0.1, repaint)
  end)
end
for _, event in ipairs({ "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do
  ns.On(event, function()
    if not waiting then
      return
    end
    waiting = false
    ns.Debounce("gearbar-itemdata", 0.2, Bar.UpdateUse)
  end)
end
ns.On("BAG_UPDATE", function()
  ns.Debounce("gearbar-bags", 0.2, function()
    Bar.UpdateUse()
    Bar.Refresh()
    refillFlyout()
  end)
end)

-- Key bindings: each clicks the hidden secure button of its slot (the game reads the CLICK name from
-- Bindings.xml); the list entries make Core/Init.lua name them and the settings page show their keys.
for _, slot in ipairs(GB.USE_SLOTS) do
  ns.KeyBindings.list[#ns.KeyBindings.list + 1] = {
    name = "CLICK ForeverGuidesUse" .. slot .. ":LeftButton",
    label = "binding.gearUse" .. slot,
    click = true,
  }
end
