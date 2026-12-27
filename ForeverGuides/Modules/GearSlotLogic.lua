-- Rules of the gear bar without the game: which items fit which equipment slot, the partner slots
-- (rings, trinkets, weapons), the steps of a swap and the queue of swaps that wait for the fight to end.
-- Modules/GearSwap.lua reads the game and runs the steps. Items are plain tables:
--   { itemId, link, name, ilvl, equipLoc, bindType, bound, bag, bagSlot } for an item in a bag,
--   the same with `from` (inventory slot) instead of bag/bagSlot for an item worn in another slot.
local _, ns = ...

local GS = {}
ns.GearSlotLogic = GS

GS.BIND_ON_EQUIP = 2
GS.MAX_TRIES = 15
GS.BACKOFF = 3

-- Equip location -> inventory slots it can go to (first entry is the default slot).
GS.LOC = {
  INVTYPE_HEAD = { 1 },
  INVTYPE_NECK = { 2 },
  INVTYPE_SHOULDER = { 3 },
  INVTYPE_BODY = { 4 },
  INVTYPE_CHEST = { 5 },
  INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 },
  INVTYPE_LEGS = { 7 },
  INVTYPE_FEET = { 8 },
  INVTYPE_WRIST = { 9 },
  INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 },
  INVTYPE_TRINKET = { 13, 14 },
  INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16, 17 },
  INVTYPE_2HWEAPON = { 16 },
  INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 },
  INVTYPE_SHIELD = { 17 },
  INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 },
  INVTYPE_RANGEDRIGHT = { 18 },
  INVTYPE_THROWN = { 18 },
  INVTYPE_RELIC = { 18 },
  INVTYPE_TABARD = { 19 },
}

-- Slots that take the same kind of item and can swap places.
GS.GROUPS = { { 11, 12 }, { 13, 14 }, { 16, 17 } }

local TWO_HAND = "INVTYPE_2HWEAPON"
local ONE_HAND = "INVTYPE_WEAPON"
local OFF_HAND = 17
local MAIN_HAND = 16

function GS.Slots(equipLoc)
  return GS.LOC[equipLoc]
end

-- The other slot of the group `slot` belongs to, nil for a slot without a partner.
function GS.Partner(slot)
  for _, group in ipairs(GS.GROUPS) do
    if group[1] == slot then
      return group[2]
    elseif group[2] == slot then
      return group[1]
    end
  end
end

-- A one-hand weapon goes into the off hand only for a character that can dual wield.
function GS.FitsSlot(equipLoc, slot, canDualWield)
  local slots = GS.LOC[equipLoc]
  if not slots then
    return false
  end
  for _, s in ipairs(slots) do
    if s == slot then
      return not (equipLoc == ONE_HAND and slot == OFF_HAND and not canDualWield)
    end
  end
  return false
end

-- Profession tools that are worn like gear: Mining Pick, Blacksmith Hammer, Skinning Knife, Arclight Spanner,
-- Gnomish Army Knife. Other profession items are found through their tooltip (item.profession, set by GearSwap).
GS.TOOLS = { [2901] = true, [5956] = true, [7005] = true, [6219] = true, [40772] = true }

-- Weapon class and subclass of a fishing pole (Enum.ItemClass.Weapon, Enum.ItemWeaponSubclass.Fishingpole).
GS.WEAPON_CLASS, GS.FISHING_POLE = 2, 20

function GS.IsFishingPole(classId, subClassId)
  return classId == GS.WEAPON_CLASS and subClassId == GS.FISHING_POLE
end

-- True for a profession tool or an item whose bonus is a profession (never for a fishing pole).
function GS.IsProfession(item)
  return item.fishing ~= true and (item.profession == true or GS.TOOLS[item.itemId] == true)
end

-- Why the swap list leaves an item out, nil when it is listed. pick = { mode, only, hide } of the slot (nil: all
-- items), filter = { showProfession (default false), showFishing (default true), pick }. In "only" mode the
-- ticked items are listed whatever they are; otherwise the fishing pole rule wins over the profession rule.
-- Reasons: "notpicked", "fishing", "profession", "hidden".
function GS.Reason(item, filter)
  filter = filter or {}
  local pick = filter.pick
  if pick and pick.mode == "only" then
    return not (pick.only and pick.only[item.itemId]) and "notpicked" or nil
  end
  if item.fishing then
    if filter.showFishing == false then
      return "fishing"
    end
  elseif GS.IsProfession(item) and filter.showProfession ~= true then
    return "profession"
  end
  if pick and pick.hide and pick.hide[item.itemId] then
    return "hidden"
  end
end

local function isTwoHand(item)
  return type(item) == "table" and item.equipLoc == TWO_HAND
end

-- Items that can go into `slot`: the bag items that fit, plus the partner slot's item (marked
-- `elsewhere`, `from` is its slot). A two-hand weapon is offered for the off hand too, it takes the
-- main hand then. opts: canDualWield, sort = "name" (default) or "ilvl" (best first), filter (see GS.Reason).
function GS.Candidates(slot, bagItems, equipped, opts)
  opts = opts or {}
  equipped = equipped or {}
  local list = {}
  local function add(item, extra)
    if opts.filter and GS.Reason(item, opts.filter) then
      return
    end
    local entry = {}
    for k, v in pairs(item) do
      entry[k] = v
    end
    for k, v in pairs(extra or {}) do
      entry[k] = v
    end
    entry.twoHand = isTwoHand(item) or nil
    list[#list + 1] = entry
  end
  for _, item in ipairs(bagItems or {}) do
    if GS.FitsSlot(item.equipLoc, slot, opts.canDualWield) or (slot == OFF_HAND and isTwoHand(item)) then
      add(item)
    end
  end
  local partner = GS.Partner(slot)
  local worn = partner and equipped[partner]
  if worn and GS.FitsSlot(worn.equipLoc, slot, opts.canDualWield) then
    add(worn, { from = partner, bag = false, bagSlot = false, elsewhere = true })
  end
  local byIlvl = opts.sort == "ilvl"
  local function key(e)
    return (e.name and e.name:lower()) or "\255"
  end
  local function pos(e)
    return (e.from or 0) * 1000000 + (e.bag or 0) * 1000 + (e.bagSlot or 0)
  end
  table.sort(list, function(a, b)
    if byIlvl and (a.ilvl or 0) ~= (b.ilvl or 0) then
      return (a.ilvl or 0) > (b.ilvl or 0)
    end
    if key(a) ~= key(b) then
      return key(a) < key(b)
    end
    if (a.itemId or 0) ~= (b.itemId or 0) then
      return (a.itemId or 0) < (b.itemId or 0)
    end
    return pos(a) < pos(b)
  end)
  return list
end

-- Why a bag item is or is not on the list of `slot`: "fits", "confirm" (fits, the game asks to bind it first),
-- "dualwield" (a one-hand weapon for the off hand of a character that cannot dual wield) or "nofit".
function GS.Verdict(slot, item, canDualWield)
  if GS.FitsSlot(item.equipLoc, slot, canDualWield) or (slot == OFF_HAND and isTwoHand(item)) then
    return (item.bindType == GS.BIND_ON_EQUIP and item.bound ~= true) and "confirm" or "fits"
  end
  if item.equipLoc == ONE_HAND and slot == OFF_HAND and GS.FitsSlot(item.equipLoc, slot, true) then
    return "dualwield"
  end
  return "nofit"
end

local function refuse(reason)
  return { ok = false, reason = reason }
end

-- Steps to put `source` into `slot`. state: { equipped = { [slot] = item }, freeBagSlots, canDualWield }.
-- Returns { ok = true, target, steps, confirm, needSpace } or { ok = false, reason }. A step is
-- { op = "bag_to_slot", bag, bagSlot, to, byName } or { op = "swap_slots", from, to }. `confirm` is true
-- for a bind-on-equip item that is not bound yet: the game asks, so the step goes by item id (byName).
function GS.Plan(slot, source, state)
  state = state or {}
  local equipped = state.equipped or {}
  if type(source) ~= "table" or not (source.from or (source.bag and source.bagSlot)) then
    return refuse("no_source")
  end
  local dw = state.canDualWield
  local target = slot
  if slot == OFF_HAND and isTwoHand(source) then
    target = MAIN_HAND
  end
  if not GS.FitsSlot(source.equipLoc, target, dw) then
    return refuse("no_fit")
  end
  if source.from then
    if source.from == target then
      return refuse("same_slot")
    end
    if GS.Partner(target) ~= source.from then
      return refuse("not_partner")
    end
    local occupant = equipped[target]
    if occupant and not GS.FitsSlot(occupant.equipLoc, source.from, dw) then
      return refuse("no_swap")
    end
    return {
      ok = true,
      target = target,
      needSpace = 0,
      steps = { { op = "swap_slots", from = source.from, to = target } },
    }
  end
  -- The off hand (or the two-hand weapon the new item replaces) goes into a free bag slot.
  local need = 0
  if target == MAIN_HAND and isTwoHand(source) and equipped[OFF_HAND] then
    need = 1
  elseif target == OFF_HAND and isTwoHand(equipped[MAIN_HAND]) then
    need = 1
  end
  if need > (state.freeBagSlots or 0) then
    return refuse("no_space")
  end
  local confirm = source.bindType == GS.BIND_ON_EQUIP and source.bound ~= true
  return {
    ok = true,
    target = target,
    needSpace = need,
    confirm = confirm,
    steps = { { op = "bag_to_slot", bag = source.bag, bagSlot = source.bagSlot, to = target, byName = confirm } },
  }
end

-- Queue: one waiting request per slot, the latest wins, served in order of arrival. ------------------

function GS.NewQueue()
  return { order = {}, bySlot = {}, blockedUntil = 0 }
end

function GS.Enqueue(q, slot, source)
  local replaced = q.bySlot[slot] ~= nil
  if replaced then
    for i, s in ipairs(q.order) do
      if s == slot then
        table.remove(q.order, i)
        break
      end
    end
  end
  q.bySlot[slot] = { slot = slot, source = source, tries = 0 }
  q.order[#q.order + 1] = slot
  return replaced
end

function GS.Cancel(q, slot)
  if q.bySlot[slot] == nil then
    return false
  end
  q.bySlot[slot] = nil
  for i, s in ipairs(q.order) do
    if s == slot then
      table.remove(q.order, i)
      break
    end
  end
  return true
end

function GS.Next(q)
  local slot = q.order[1]
  return slot and q.bySlot[slot] or nil
end

function GS.Size(q)
  return #q.order
end

-- Counts a failed attempt of a waiting entry. False (and the entry is gone) once MAX_TRIES is reached.
function GS.Retry(q, slot)
  local entry = q.bySlot[slot]
  if not entry then
    return false
  end
  entry.tries = entry.tries + 1
  if entry.tries >= GS.MAX_TRIES then
    GS.Cancel(q, slot)
    return false
  end
  return true
end

-- Can a swap run now? cond: { combat, dead, casting, cursor } booleans. Second value is the first
-- reason that stops it, in the order the engine reacts to it.
function GS.CanRun(cond)
  for _, reason in ipairs({ "combat", "dead", "casting", "cursor" }) do
    if cond[reason] then
      return false, reason
    end
  end
  return true
end

-- Reasons that end by themselves with an event (end of fight, resurrection); the rest is polled.
GS.EVENT_REASONS = { combat = true, dead = true }

-- After a refused swap nothing is tried for GS.BACKOFF seconds.
function GS.Block(q, now)
  q.blockedUntil = now + GS.BACKOFF
end

function GS.Blocked(q, now)
  return now < q.blockedUntil
end
