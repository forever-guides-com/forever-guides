-- Game side of the trinket rotation and the mount trinket (rules in Modules/GearRotationLogic.lua). Both only
-- call GearSwap.Equip, nothing protected: the rotation waits for the end of a fight (the decision then uses
-- fresh cooldowns), the mount swap uses the queue of GearSwap in a fight.
-- API (ns.GearRotation): Evaluate(), MountUpdate(), ToggleLock(slot), IsLocked(slot), InList(slot, id),
-- Rank(slot, id), ToggleItem(slot, id), CycleMode(id), ModeText(id).
local _, ns = ...

local GR, GB, GSW = ns.GearRotationLogic, ns.GearBarLogic, ns.GearSwap
local R = {}
ns.GearRotation = R

local HOLD_OK, HOLD_FAIL = 2, 10
local MOUNT_RETRIES = 3

local locks, holdUntil = {}, {}
local mountTries = 0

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

local function cfg()
  local s = ns.db and ns.db.settings
  return GB.Clean(s and s.gearBar)
end

local function hasUse(itemId)
  local name = call(method("C_Item", "GetItemSpell") or global("GetItemSpell"), itemId)
  return open(name) and name ~= nil
end

local function wornCooldown(slot)
  local start, duration = call(global("GetInventoryItemCooldown"), "player", slot)
  return number(start), number(duration)
end

local function bagCooldown(bag, slot)
  local f = method("C_Container", "GetContainerItemCooldown") or global("GetContainerItemCooldown")
  local start, duration = call(f, bag, slot)
  return number(start), number(duration)
end

local function wornId(slot)
  local id = call(global("GetInventoryItemID"), "player", slot)
  return ns.ItemInfo.readable(id) and id or nil
end

local function after(delay, fn)
  local timer = method("C_Timer", "After")
  if timer then
    timer(delay, function()
      ns.Safe("GearRotation.timer", fn)
    end)
  end
end

local function changed(slot)
  ns.Emit("FG_GEAR_CHANGED", "rotation", slot)
end

-- Priority lists and item options (edited from the flyout) --------------------------------------------------------

local function listOf(slot)
  return cfg().rotationPrio[slot] or {}
end

function R.InList(slot, itemId)
  return GR.Rank(listOf(slot), itemId) ~= nil
end

function R.Rank(slot, itemId)
  return GR.Rank(listOf(slot), itemId)
end

-- Adds the item to the list of the slot or removes it. Returns true when it is in the list now, false when
-- removed, nil when the slot has no rotation, the item no use effect or the list is full.
function R.ToggleItem(slot, itemId)
  local c = cfg()
  if not (GR.IsRotationSlot(slot, c.rotationRings) and ns.ItemInfo.readable(itemId) and hasUse(itemId)) then
    return nil
  end
  local lists = c.rotationPrio
  local list = GR.Toggle(lists[slot], itemId)
  local was = GR.Rank(lists[slot], itemId) ~= nil
  if not was and GR.Rank(list, itemId) == nil then
    return nil
  end
  lists[slot] = #list > 0 and list or nil
  ns.Store.set("settings.gearBar.rotationPrio", lists)
  return not was
end

-- Next mode of an item (normal, keep, wait 5, 10, 20 seconds). Returns the new options.
function R.CycleMode(itemId)
  local items = cfg().rotationItems
  local mode = GR.NextMode(items[itemId])
  items[itemId] = (mode.keep or mode.delay > 0) and { keep = mode.keep, delay = mode.delay } or nil
  ns.Store.set("settings.gearBar.rotationItems", items)
  return mode
end

function R.ModeText(itemId)
  local o = cfg().rotationItems[itemId]
  if not o then
    return nil
  end
  if o.keep then
    return ns.L["gearbar.rot.keep"]
  end
  return string.format(ns.L["gearbar.rot.delay"], o.delay)
end

-- Lock --------------------------------------------------------------------------------------------------------------

function R.IsLocked(slot)
  return locks[slot] ~= nil
end

-- Holds the worn item of the slot against the rotation until it is used; a second call lifts the hold.
function R.ToggleLock(slot)
  if not GR.IsRotationSlot(slot, true) then
    return false
  end
  if locks[slot] then
    locks[slot] = nil
  else
    local id = wornId(slot)
    if not id then
      return false
    end
    locks[slot] = { itemId = id }
  end
  changed(slot)
  return locks[slot] ~= nil
end

local function refreshLocks()
  for slot, lock in pairs(locks) do
    local start, duration = wornCooldown(slot)
    if not GR.NextLock(lock, wornId(slot), start, duration, GB.MIN_COOLDOWN) then
      locks[slot] = nil
      changed(slot)
    end
  end
end

-- Rotation ------------------------------------------------------------------------------------------------------------

-- A slot another owner holds (mount, zone, gather, craft: GearAutoLogic) is left alone.
local function mountOwnsSlot(c, slot)
  if ns.GearAuto and ns.GearAuto.Held(slot) then
    return true
  end
  if not c.mountSwap or slot ~= c.mountSlot then
    return false
  end
  local saved = ns.charDB and ns.charDB.gearMount
  return type(saved) == "table" and saved[slot] ~= nil
end

local function candidates(prio)
  local wanted = {}
  for _, ids in pairs(prio) do
    for _, id in ipairs(ids) do
      wanted[id] = true
    end
  end
  local out = {}
  for _, item in ipairs(GSW.ScanBags()) do
    if wanted[item.itemId] and not item.locked then
      local start, duration = bagCooldown(item.bag, item.bagSlot)
      out[#out + 1] = {
        itemId = item.itemId,
        hasUse = hasUse(item.itemId),
        start = start,
        duration = duration,
        item = item,
      }
    end
  end
  return out
end

function R.Evaluate()
  local c = cfg()
  refreshLocks()
  if not c.rotation or ns.InCombat() then
    return
  end
  local prio = c.rotationPrio
  if next(prio) == nil then
    return
  end
  local bag, taken = nil, {}
  local time = now()
  for _, slot in ipairs(GR.Slots(c.rotationRings)) do
    local id = wornId(slot)
    if prio[slot] and (holdUntil[slot] or 0) <= time and not mountOwnsSlot(c, slot) then
      bag = bag or candidates(prio)
      local start, duration = wornCooldown(slot)
      local free = {}
      for _, entry in ipairs(bag) do
        if not taken[entry.itemId] then
          free[#free + 1] = entry
        end
      end
      local pick, _, wait = GR.Pick({
        slot = slot,
        prio = prio[slot],
        items = c.rotationItems,
        now = time,
        minimum = c.rotationMin,
        locked = locks[slot] ~= nil,
        worn = id and { itemId = id, hasUse = hasUse(id), start = start, duration = duration } or nil,
        bag = free,
      })
      if pick then
        taken[pick.itemId] = true
        local ok, result = pcall(GSW.Equip, slot, pick.item)
        holdUntil[slot] = time + ((ok and result ~= false) and HOLD_OK or HOLD_FAIL)
      elseif wait then
        after(math.max(wait - time, 0) + 0.3, R.Evaluate)
      end
    end
  end
end

-- Mount trinket -------------------------------------------------------------------------------------------------------

local function instanceFacts()
  local _, kind, _, _, _, _, _, id = call(global("GetInstanceInfo"))
  if not (type(kind) == "string" and open(kind)) then
    return "none", nil
  end
  return kind, open(id) and id or nil
end

local function mapChain()
  local out = {}
  local map = call(method("C_Map", "GetBestMapForUnit"), "player")
  for _ = 1, 8 do
    if not (number(map) and map > 0) then
      break
    end
    out[#out + 1] = map
    local info = call(method("C_Map", "GetMapInfo"), map)
    map = type(info) == "table" and info.parentMapID or nil
  end
  return out
end

local function flag(f, ...)
  local v = call(f, ...)
  return (not open(v) or v) and true or false
end

local function conditions()
  local kind = instanceFacts()
  return {
    instance = kind == "party" or kind == "raid" or kind == "scenario",
    pvp = kind == "pvp" or kind == "arena",
    hostile = flag(global("UnitExists"), "target") and flag(global("UnitCanAttack"), "player", "target"),
  }
end

local function remembered(slot)
  local saved = ns.charDB and ns.charDB.gearMount
  return type(saved) == "table" and saved[slot] or nil
end

local function remember(slot, id)
  if not ns.charDB then
    return
  end
  ns.charDB.gearMount = type(ns.charDB.gearMount) == "table" and ns.charDB.gearMount or {}
  ns.charDB.gearMount[slot] = id
end

local function bagEntry(itemId)
  for _, item in ipairs(GSW.ScanBags()) do
    if item.itemId == itemId and not item.locked then
      return item
    end
  end
end

local function ownedMountItems(slot)
  local owned = {}
  for _, m in ipairs(GR.MOUNT_ITEMS) do
    if bagEntry(m.itemId) then
      owned[m.itemId] = true
    end
  end
  local id = wornId(slot)
  if id then
    owned[id] = true
  end
  return owned
end

local function retry()
  mountTries = mountTries + 1
  if mountTries <= MOUNT_RETRIES then
    after(1, R.MountUpdate)
  end
end

function R.MountUpdate()
  local c = cfg()
  if not c.mountSwap then
    return
  end
  local slot = c.mountSlot
  local mounted = flag(global("IsMounted"))
  local other = wornId(slot == 13 and 14 or 13)
  local where = { maps = mapChain() }
  local kind, instanceId = instanceFacts()
  if kind ~= "none" then
    where.instanceId = instanceId or false
  end
  local choice = not GR.IsMountItem(other) and GR.ChooseMountItem(ownedMountItems(slot), where) or nil
  local step = GR.MountStep({
    mounted = mounted,
    wornId = wornId(slot),
    remembered = remembered(slot),
    choice = choice,
    blocked = GR.MountBlocked(c, conditions()),
  })
  if not step then
    mountTries = 0
    return
  end
  if step.op == "forget" then
    remember(slot, nil)
    mountTries = 0
    return
  end
  local entry = bagEntry(step.itemId)
  if not entry then
    if step.op == "restore" then
      remember(slot, nil)
    end
    return
  end
  local ok, result = pcall(GSW.Equip, slot, entry)
  if ok and (result == true or result == "queued") then
    mountTries = 0
    remember(slot, step.op == "equip" and step.remember or nil)
    return
  end
  retry()
end

-- Events ---------------------------------------------------------------------------------------------------------------

local function later()
  ns.Debounce("gearrotation", 0.3, R.Evaluate)
end

for _, event in ipairs({
  "BAG_UPDATE_COOLDOWN",
  "SPELL_UPDATE_COOLDOWN",
  "PLAYER_EQUIPMENT_CHANGED",
  "BAG_UPDATE",
  "PLAYER_REGEN_ENABLED",
  "PLAYER_ENTERING_WORLD",
}) do
  ns.On(event, later)
end
ns.On("PLAYER_REGEN_ENABLED", function()
  R.MountUpdate()
end)
for _, event in ipairs({ "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
  ns.On(event, function()
    mountTries = 0
    ns.Debounce("gearmount", 0.2, R.MountUpdate)
  end)
end
ns.On("FG_SETTING_CHANGED", function(_, path, _, scope)
  if scope == nil and type(path) == "string" and path:find("^settings%.gearBar") then
    later()
    ns.Debounce("gearmount", 0.2, R.MountUpdate)
  end
end)
ns.On("FG_GEAR_QUEUE", function(_, kind, slot)
  if kind ~= "queued" then
    holdUntil[slot] = nil
  end
end)
