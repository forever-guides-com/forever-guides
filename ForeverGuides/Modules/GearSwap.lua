-- Game side of the gear bar: reads bags and worn items, runs the swaps GearSlotLogic plans and holds
-- the requests that cannot run yet (fight, death, cast). Only plain item APIs are used, nothing protected:
-- a swap during a fight waits in the queue and runs when the fight is over.
-- Messages: FG_GEAR_CHANGED(kind, ...) kind "swap" (slot, target), "equipment" (slot), "info" (itemId);
--           FG_GEAR_QUEUE(kind, slot, reason) kind "queued", "done", "failed", "dropped".
local _, ns = ...

local GS = ns.GearSlotLogic
local W = {}
ns.GearSwap = W

local RETRY_DELAY = 1
local NEXT_DELAY = 0.5
local FIRST_SLOT, LAST_SLOT = 1, 19
-- Reasons that will not go away by waiting: the request is dropped.
local FATAL = {
  no_source = true,
  no_fit = true,
  same_slot = true,
  not_partner = true,
  no_swap = true,
  no_space = true,
  missing = true,
  unsupported = true,
}

local queue = GS.NewQueue()
local pendingInfo = {}
local timer = false

local function global(name)
  local f = rawget(_G, name)
  return type(f) == "function" and f or nil
end

local function method(tableName, name)
  local t = rawget(_G, tableName)
  return type(t) == "table" and type(t[name]) == "function" and t[name] or nil
end

-- False for a value the client marks secret. Without the guard function every value is readable.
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

-- Containers ----------------------------------------------------------------------------------------

local function bagIds()
  local top = rawget(_G, "NUM_BAG_SLOTS")
  local list = {}
  for bag = 0, ns.ItemInfo.readable(top) and top or 4 do
    list[#list + 1] = bag
  end
  return list
end

local function numSlots(bag)
  local n = call(method("C_Container", "GetContainerNumSlots") or global("GetContainerNumSlots"), bag)
  return ns.ItemInfo.readable(n) and n or 0
end

-- { itemId, link, locked, bound } of a bag slot; nil and "empty" for no item, nil and "unreadable" for an
-- item the client hands out in a form the addon cannot read.
local function itemAt(bag, slot)
  local modern = method("C_Container", "GetContainerItemInfo")
  local id, link, locked, bound
  if modern then
    local info = call(modern, bag, slot)
    if type(info) ~= "table" then
      return nil, "empty"
    end
    id, link, locked, bound = info.itemID, info.hyperlink, info.isLocked, info.isBound
  else
    local legacy = global("GetContainerItemInfo")
    if not legacy then
      return nil, "empty"
    end
    local _, _, isLocked, _, _, _, hyperlink, _, _, itemID, isBound = call(legacy, bag, slot)
    id, link, locked, bound = itemID, hyperlink, isLocked, isBound
    if id == nil then
      return nil, "empty"
    end
  end
  if not (ns.ItemInfo.readable(id) and open(link) and open(locked) and open(bound)) then
    return nil, "unreadable"
  end
  return { itemId = id, link = type(link) == "string" and link or nil, locked = locked == true, bound = bound == true }
end

-- Free slots of the normal bags (a quiver or herb bag cannot take gear).
local function freeBagSlots()
  local free = method("C_Container", "GetContainerNumFreeSlots") or global("GetContainerNumFreeSlots")
  local total = 0
  for _, bag in ipairs(bagIds()) do
    local n, kind = call(free, bag)
    if ns.ItemInfo.readable(n) and (kind == nil or kind == 0) then
      total = total + n
    end
  end
  return total
end

local function pickupContainer(bag, slot)
  local f = method("C_Container", "PickupContainerItem") or global("PickupContainerItem")
  if not f then
    error("no PickupContainerItem")
  end
  f(bag, slot)
end

-- Item data -----------------------------------------------------------------------------------------

-- equipLoc, name, ilvl, bindType of an item id or link; equipLoc is nil while the client does not know the
-- item (a load is requested, GET_ITEM_INFO_RECEIVED reports it).
local function itemFacts(ref, id)
  local equipLoc
  local instant = method("C_Item", "GetItemInfoInstant") or global("GetItemInfoInstant")
  if instant then
    local _, _, _, loc = call(instant, ref)
    if type(loc) == "string" and open(loc) then
      equipLoc = loc
    end
  end
  local name, _, _, ilvl, _, _, _, _, loc9, _, _, _, _, bindType =
    call(method("C_Item", "GetItemInfo") or global("GetItemInfo"), ref)
  if equipLoc == nil and type(loc9) == "string" and open(loc9) then
    equipLoc = loc9
  end
  if not (type(name) == "string" and open(name)) then
    name = nil
  end
  if not ns.ItemInfo.readable(ilvl) then
    ilvl = nil
  end
  if not ns.ItemInfo.readable(bindType) then
    bindType = nil
  end
  if equipLoc == nil or name == nil then
    local request = method("C_Item", "RequestLoadItemDataByID")
    if id and request and not pendingInfo[id] then
      pendingInfo[id] = true
      call(request, id)
    end
  end
  return equipLoc, name, ilvl, bindType
end

-- The gear entry of an item; nil and "pending" while the client does not know the equip location yet, nil and
-- "other" for an item that is no gear.
local function gearItem(id, link)
  local equipLoc, name, ilvl, bindType = itemFacts(link or id, id)
  if equipLoc == nil then
    return nil, "pending"
  end
  if not GS.LOC[equipLoc] then
    return nil, "other"
  end
  return { itemId = id, link = link, name = name, ilvl = ilvl, equipLoc = equipLoc, bindType = bindType }
end

-- Gear in the bags, in bag order.
function W.ScanBags()
  local list = {}
  for _, bag in ipairs(bagIds()) do
    for slot = 1, numSlots(bag) do
      local at = itemAt(bag, slot)
      local item = at and gearItem(at.itemId, at.link)
      if item then
        item.bag, item.bagSlot, item.bound, item.locked = bag, slot, at.bound, at.locked
        list[#list + 1] = item
      end
    end
  end
  return list
end

-- Every item in the bags with what the scan made of it, for the diagnosis: { bag, bagSlot, itemId, link, state,
-- item } where state is "gear" (item is the entry of ScanBags), "pending", "other" or "unreadable".
function W.Inspect()
  local out = {}
  for _, bag in ipairs(bagIds()) do
    for slot = 1, numSlots(bag) do
      local at, why = itemAt(bag, slot)
      if at then
        local item, kind = gearItem(at.itemId, at.link)
        if item then
          item.bag, item.bagSlot, item.bound, item.locked = bag, slot, at.bound, at.locked
        end
        out[#out + 1] = {
          bag = bag,
          bagSlot = slot,
          itemId = at.itemId,
          link = at.link,
          state = item and "gear" or kind,
          item = item,
        }
      elseif why == "unreadable" then
        out[#out + 1] = { bag = bag, bagSlot = slot, state = "unreadable" }
      end
    end
  end
  return out
end

-- Worn gear by inventory slot.
function W.Equipped()
  local worn = {}
  local idOf = global("GetInventoryItemID")
  local linkOf = global("GetInventoryItemLink")
  for slot = FIRST_SLOT, LAST_SLOT do
    local id = call(idOf, "player", slot)
    if ns.ItemInfo.readable(id) then
      local link = call(linkOf, "player", slot)
      worn[slot] = gearItem(id, open(link) and type(link) == "string" and link or nil)
    end
  end
  return worn
end

function W.CanDualWield()
  local can = call(global("CanDualWield"))
  if can == nil then
    can = call(method("C_SpellBook", "IsSpellKnown") or global("IsSpellKnown"), 674)
  end
  return open(can) and can == true
end

function W.State()
  return { equipped = W.Equipped(), freeBagSlots = freeBagSlots(), canDualWield = W.CanDualWield() }
end

-- Fishing pole and profession items -----------------------------------------------------------------------------

local professionCache = {}

local function isFishingPole(ref)
  local enum = rawget(_G, "Enum")
  local weapon = type(enum) == "table" and type(enum.ItemClass) == "table" and enum.ItemClass.Weapon or GS.WEAPON_CLASS
  local pole = type(enum) == "table"
      and type(enum.ItemWeaponSubclass) == "table"
      and enum.ItemWeaponSubclass.Fishingpole
    or GS.FISHING_POLE
  local _, _, _, _, _, classId, subClassId =
    call(method("C_Item", "GetItemInfoInstant") or global("GetItemInfoInstant"), ref)
  if not (ns.ItemInfo.readable(classId) and ns.ItemInfo.readable(subClassId)) then
    local info = { call(method("C_Item", "GetItemInfo") or global("GetItemInfo"), ref) }
    classId, subClassId = info[12], info[13]
  end
  return classId == weapon and subClassId == pole
end

local function text(v)
  return type(v) == "string" and open(v) and v ~= "" and v or nil
end

-- Tooltip lines of the item (bag slot, worn slot or link); nil while the client has not loaded the tooltip.
local function tooltipLines(item, invSlot)
  local api = rawget(_G, "C_TooltipInfo")
  if type(api) ~= "table" then
    return nil
  end
  local data
  if invSlot and type(api.GetInventoryItem) == "function" then
    data = call(api.GetInventoryItem, "player", invSlot)
  elseif item.bag and item.bagSlot and type(api.GetBagItem) == "function" then
    data = call(api.GetBagItem, item.bag, item.bagSlot)
  elseif item.link and type(api.GetHyperlink) == "function" then
    data = call(api.GetHyperlink, item.link)
  end
  local lines = {}
  for _, line in ipairs(type(data) == "table" and type(data.lines) == "table" and data.lines or {}) do
    lines[#lines + 1] = type(line) == "table" and text(line.leftText) or ""
  end
  if #lines < 2 or lines[1] == text(rawget(_G, "RETRIEVING_ITEM_INFO")) then
    return nil
  end
  return lines
end

-- Marks the item: `fishing` for a fishing pole (by item class, a pole with a fishing bonus stays a pole),
-- `profession` for an item worn for a profession bonus. Known tools are in GearSlotLogic.TOOLS. invSlot: the
-- worn slot of the item (its tooltip is read there). Returns the item.
function W.Classify(item, invSlot)
  if item.fishing or item.profession then
    return item
  end
  if isFishingPole(item.link or item.itemId) then
    item.fishing = true
  elseif not GS.TOOLS[item.itemId] then
    local known = professionCache[item.itemId]
    if known == nil then
      local lines = tooltipLines(item, invSlot)
      if lines then
        local ok, found =
          pcall(ns.GearAutoLogic.HasProfessionBonus, lines, text(rawget(_G, "ITEM_SPELL_TRIGGER_ONEQUIP")))
        known = ok and found or false
        professionCache[item.itemId] = known
      end
    end
    item.profession = known or nil
  end
  return item
end

-- The filter of the swap list of `slot`: the global options and the item choice of the bar that holds it.
function W.Filter(slot)
  local GB = ns.GearBarLogic
  local s = ns.db and ns.db.settings
  local cfg = GB.Clean(s and s.gearBar)
  local bar = GB.BarOfSlot(cfg.bars, slot)
  return {
    showProfession = cfg.showProfessionItems,
    showFishing = cfg.showFishingPoles,
    pick = bar and bar.pick[slot] or nil,
  }
end

-- Items for the flyout of `slot`; opts as GearSlotLogic.Candidates. The filter is the one of the settings
-- (opts.filter = false lists every fitting item).
function W.Candidates(slot, opts)
  local state = W.State()
  opts = opts or {}
  opts.canDualWield = state.canDualWield
  local bag = W.ScanBags()
  for _, item in ipairs(bag) do
    W.Classify(item)
  end
  for inv, item in pairs(state.equipped) do
    W.Classify(item, inv)
  end
  if opts.filter == nil then
    opts.filter = W.Filter(slot)
  elseif opts.filter == false then
    opts.filter = nil
  end
  return GS.Candidates(slot, bag, state.equipped, opts), state
end

-- Everything that fits `slot` for the item choice on the page: the unfiltered list plus the item worn there.
function W.PickList(slot)
  local list, state = W.Candidates(slot, { sort = "name", filter = false })
  local worn = state.equipped[slot]
  if worn then
    local seen = false
    for _, item in ipairs(list) do
      seen = seen or item.itemId == worn.itemId
    end
    if not seen then
      list[#list + 1] = worn
    end
  end
  return list
end

-- Everything that can go into `slot` for the set editor, no bar filter: every gear item in the bags and the
-- worn items of the slot and of its partner slot. Returns list, report. list: { itemId, link, name, ilvl,
-- equipLoc, worn, bag, bagSlot, from } with the worn items first, then by quality, item level, name.
-- report: { left = { { itemId, link, why } }, pending = number of items the client has not described yet }.
function W.SetPickList(slot)
  local dual = W.CanDualWield()
  local list, left, pending = {}, {}, 0
  for _, e in ipairs(W.Inspect()) do
    if e.state == "gear" then
      local verdict = GS.Verdict(slot, e.item, dual)
      if verdict == "nofit" or verdict == "dualwield" then
        left[#left + 1] = { itemId = e.itemId, link = e.link, why = verdict }
      else
        e.item.worn = false
        list[#list + 1] = e.item
      end
    else
      pending = pending + (e.state == "pending" and 1 or 0)
      left[#left + 1] = { itemId = e.itemId, link = e.link, why = e.state }
    end
  end
  local partner = GS.Partner(slot)
  for inv, item in pairs(W.Equipped()) do
    if inv == slot or (inv == partner and GS.FitsSlot(item.equipLoc, slot, dual)) then
      item.worn, item.from = true, inv
      list[#list + 1] = item
    elseif inv ~= slot then
      left[#left + 1] = { itemId = item.itemId, link = item.link, why = "worn_elsewhere" }
    end
  end
  local function rank(e)
    return ns.ItemInfo.quality(e.link or e.itemId) or 0
  end
  local keys = {}
  for _, e in ipairs(list) do
    keys[e] = rank(e)
  end
  table.sort(list, function(a, b)
    if a.worn ~= b.worn then
      return a.worn
    end
    if keys[a] ~= keys[b] then
      return keys[a] > keys[b]
    end
    if (a.ilvl or 0) ~= (b.ilvl or 0) then
      return (a.ilvl or 0) > (b.ilvl or 0)
    end
    local an, bn = (a.name or "~"):lower(), (b.name or "~"):lower()
    if an ~= bn then
      return an < bn
    end
    return (a.itemId or 0) < (b.itemId or 0)
  end)
  return list, { left = left, pending = pending }
end

-- Conditions -----------------------------------------------------------------------------------------

local function flag(f, ...)
  local v = call(f, ...)
  if not open(v) then
    return true
  end
  return v and true or false
end

-- A secret answer counts as "yes" for dead; a cast or item on the cursor is only tested for existing.
function W.Conditions()
  local casting = call(global("UnitCastingInfo"), "player")
  local channel = call(global("UnitChannelInfo"), "player")
  local cursor = call(global("GetCursorInfo"))
  return {
    combat = ns.InCombat(),
    dead = flag(global("UnitIsDeadOrGhost"), "player"),
    casting = casting ~= nil or channel ~= nil,
    cursor = cursor ~= nil,
  }
end

-- Swap ------------------------------------------------------------------------------------------------

-- The source as it is now. A moved bag item is looked up again by id, a worn one must still be there.
local function resolve(source)
  if source.from then
    local id = call(global("GetInventoryItemID"), "player", source.from)
    if id ~= source.itemId then
      return nil
    end
    return source
  end
  local at = itemAt(source.bag, source.bagSlot)
  if at and at.itemId == source.itemId then
    source.bound, source.locked = at.bound, at.locked
    return source
  end
  for _, item in ipairs(W.ScanBags()) do
    if item.itemId == source.itemId and not item.locked then
      return item
    end
  end
end

local function slotLocked(slot)
  return flag(global("IsInventoryItemLocked"), slot)
end

-- True when the cursor holds an item other than the one just picked up: the game has swapped and the
-- displaced item waits to be put away. The picked-up item itself still on the cursor means a refusal.
local function displacedOnCursor(source)
  local _, id = call(global("GetCursorInfo"))
  return ns.ItemInfo.readable(id) and id ~= source.itemId
end

local function run(step, source)
  local pickInv = global("PickupInventoryItem")
  if not pickInv then
    error("no PickupInventoryItem")
  end
  if step.op == "swap_slots" then
    pickInv(step.from)
    pickInv(step.to)
    if displacedOnCursor(source) then
      pickInv(step.from)
    end
  else
    pickupContainer(step.bag, step.bagSlot)
    pickInv(step.to)
    if displacedOnCursor(source) then
      pickupContainer(source.bag, source.bagSlot)
    end
  end
end

-- Puts `source` (an entry of Candidates) into `slot` right now. Returns true, or false and a reason:
-- the ones of GearSlotLogic.Plan, "missing", "locked", "backoff", "error", "unsupported" and the ones of
-- Conditions. true, "confirm" means the game asks to bind the item first.
function W.Swap(slot, source)
  if GS.Blocked(queue, now()) then
    return false, "backoff"
  end
  local can, why = GS.CanRun(W.Conditions())
  if not can then
    return false, why
  end
  source = resolve(source)
  if not source then
    return false, "missing"
  end
  local plan = GS.Plan(slot, source, W.State())
  if not plan.ok then
    return false, plan.reason
  end
  local step = plan.steps[1]
  if slotLocked(step.to) or (step.from and slotLocked(step.from)) or source.locked then
    return false, "locked"
  end
  if step.byName then
    local equip = global("EquipItemByName")
    if not equip then
      return false, "unsupported"
    end
    if not pcall(equip, source.itemId, step.to) then
      return false, "error"
    end
    ns.Emit("FG_GEAR_CHANGED", "swap", slot, plan.target)
    return true, "confirm"
  end
  local ok = pcall(run, step, source)
  if not ok or call(global("GetCursorInfo")) ~= nil then
    -- an item stuck on the cursor goes back to where it came from; nothing is tried again for a moment
    call(global("ClearCursor"))
    GS.Block(queue, now())
    return false, ok and "cursor" or "error"
  end
  ns.Emit("FG_GEAR_CHANGED", "swap", slot, plan.target)
  return true
end

-- Queue ------------------------------------------------------------------------------------------------

local function after(delay, fn)
  local after_ = method("C_Timer", "After")
  if after_ and not timer then
    timer = true
    after_(delay, function()
      timer = false
      ns.Safe("GearSwap.flush", fn)
    end)
  end
end

function W.QueueSize()
  return GS.Size(queue)
end

function W.Cancel(slot)
  return GS.Cancel(queue, slot)
end

local function finish(entry, kind, reason)
  GS.Cancel(queue, entry.slot)
  ns.Emit("FG_GEAR_QUEUE", kind, entry.slot, reason)
end

-- Runs the oldest waiting request. Waits for the event on a fight or death, polls for the rest.
function W.Flush()
  local entry = GS.Next(queue)
  if not entry then
    return
  end
  local can, why = GS.CanRun(W.Conditions())
  if not can and GS.EVENT_REASONS[why] then
    return
  end
  local ok, reason = false, why
  if can then
    ok, reason = W.Swap(entry.slot, entry.source)
  end
  if ok then
    finish(entry, "done")
    if GS.Size(queue) > 0 then
      after(NEXT_DELAY, W.Flush)
    end
  elseif FATAL[reason] then
    finish(entry, "failed", reason)
    after(NEXT_DELAY, W.Flush)
  elseif GS.Retry(queue, entry.slot) then
    after(RETRY_DELAY, W.Flush)
  else
    ns.Emit("FG_GEAR_QUEUE", "dropped", entry.slot, reason)
    after(NEXT_DELAY, W.Flush)
  end
end

-- The public entry: runs the swap now, or queues it while the fight, a cast or death forbid it. Returns
-- true (done), "queued", or false and the reason.
function W.Equip(slot, source)
  if type(slot) ~= "number" or slot ~= math.floor(slot) or slot < FIRST_SLOT or slot > LAST_SLOT then
    return false, "no_fit"
  end
  local can, why = GS.CanRun(W.Conditions())
  if can and not GS.Blocked(queue, now()) then
    return W.Swap(slot, source)
  end
  if why == "cursor" then
    return false, why
  end
  local plan = GS.Plan(slot, source, W.State())
  if not plan.ok and plan.reason ~= "no_space" then
    return false, plan.reason
  end
  GS.Enqueue(queue, slot, source)
  ns.Emit("FG_GEAR_QUEUE", "queued", slot, why or "backoff")
  if not (why and GS.EVENT_REASONS[why]) then
    after(RETRY_DELAY, W.Flush)
  end
  return "queued"
end

ns.On("PLAYER_REGEN_ENABLED", W.Flush)
ns.On("PLAYER_ALIVE", W.Flush)
ns.On("PLAYER_UNGHOST", W.Flush)

ns.On("PLAYER_EQUIPMENT_CHANGED", function(_, slot)
  if open(slot) then
    ns.Emit("FG_GEAR_CHANGED", "equipment", slot)
  end
end)

local function infoLoaded(_, id)
  if ns.ItemInfo.readable(id) and pendingInfo[id] then
    pendingInfo[id] = nil
    ns.Emit("FG_GEAR_CHANGED", "info", id)
  end
end
ns.On("GET_ITEM_INFO_RECEIVED", infoLoaded)
ns.On("ITEM_DATA_LOAD_RESULT", infoLoaded)
