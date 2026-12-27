-- Gear sets without the game: a set is a name, an icon and any subset of the equipment slots with item ids
-- (per character, at most MAX), and the plan that turns a set into swaps. Modules/GearProfiles.lua stores
-- them and carries the plan out. The older "profiles" are sets that hold every slot they had.
local _, ns = ...
local GS = ns.GearSlotLogic

local P = {}
ns.GearProfileLogic = P

P.MAX = 20
P.NAME_MAX = 24

-- Slots in the order they are put on: a two-hand weapon before the off hand, trinkets and rings before them.
P.ORDER = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 18, 11, 12, 13, 14, 16, 17, 4, 19 }
-- The first item in this order gives a set without an icon of its own its picture: weapons, trinkets, the rest.
P.ICON_ORDER = { 16, 17, 18, 13, 14, 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 11, 12, 4, 19 }
-- Slots a secure macro may change in a fight.
P.WEAPONS = { [16] = true, [17] = true, [18] = true }
-- Slots whose two places may swap their items (rings and trinkets).
local SWAPPABLE = { { 11, 12 }, { 13, 14 } }

-- A name without control characters and pipes (they break escape codes), single spaces, at most NAME_MAX
-- characters. nil for an empty name.
function P.CleanName(text)
  if type(text) ~= "string" then
    return nil
  end
  text = text:gsub("[%c|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  local n, cut = 0, #text
  for pos in text:gmatch("()[%z\1-\127\194-\244]") do
    n = n + 1
    if n > P.NAME_MAX then
      cut = pos - 1
      break
    end
  end
  text = text:sub(1, cut):gsub(" $", "")
  return text ~= "" and text or nil
end

local function same(a, b)
  return a:lower() == b:lower()
end

local function cleanId(v)
  if type(v) == "number" then
    v = tostring(v)
  end
  if type(v) == "string" and v:match("^[%w_%-]+$") and #v <= 16 then
    return v
  end
end

local function cleanIcon(v)
  v = tonumber(v)
  if v and v > 0 and v < 2 ^ 31 and v == math.floor(v) then
    return v
  end
end

local function cleanItems(raw)
  local items = {}
  for key, id in pairs(type(raw) == "table" and raw or {}) do
    key, id = tonumber(key), tonumber(id)
    if
      key
      and key == math.floor(key)
      and key >= 1
      and key <= 19
      and id
      and id > 0
      and id < 2 ^ 31
      and id == math.floor(id)
    then
      items[key] = id
    end
  end
  return items
end

-- The smallest "s1", "s2", ... that no set of the list uses.
function P.NextId(list)
  local used = {}
  for _, p in ipairs(list) do
    used[p.id] = true
  end
  local n = 1
  while used["s" .. n] do
    n = n + 1
  end
  return "s" .. n
end

-- A linked talent group: 1 (primary) or 2 (secondary), nil for none.
function P.CleanSpec(value)
  if value == 1 or value == 2 then
    return value
  end
  return nil
end

-- The first set linked to `group`, nil when there is none.
function P.ForGroup(list, group)
  for _, set in ipairs(list) do
    if set.spec ~= nil and set.spec == group then
      return set
    end
  end
  return nil
end

-- Sets as { { id, name, icon = fileId or nil, spec = 1 or 2 or nil, items = { [slot] = itemId } } }: valid slots and ids, unique names
-- and ids, at most MAX. An entry without an id (a profile of the first version) gets one. The second result is
-- true when an id had to be made up (the caller stores the list once).
function P.Clean(raw)
  local out, made = {}, false
  if type(raw) ~= "table" then
    return out, made
  end
  local used = {}
  for _, entry in ipairs(raw) do
    local id = type(entry) == "table" and cleanId(entry.id) or nil
    if id then
      used[id] = true
    end
  end
  local taken = {}
  for _, entry in ipairs(raw) do
    local name = type(entry) == "table" and P.CleanName(entry.name) or nil
    if name and #out < P.MAX and not P.Find(out, name) then
      local items = cleanItems(entry.items)
      if next(items) then
        local id = cleanId(entry.id)
        if id and taken[id] then
          id = nil
        end
        if not id then
          local n = 1
          while used["s" .. n] or taken["s" .. n] do
            n = n + 1
          end
          id, made = "s" .. n, true
        end
        taken[id] = true
        out[#out + 1] =
          { id = id, name = name, icon = cleanIcon(entry.icon), spec = P.CleanSpec(entry.spec), items = items }
      end
    end
  end
  return out, made
end

-- The profile called `name` (case does not matter), else the only one that starts with it.
function P.Find(list, name)
  if type(name) ~= "string" or name == "" then
    return nil
  end
  for i, p in ipairs(list) do
    if same(p.name, name) then
      return p, i
    end
  end
  local found, at
  for i, p in ipairs(list) do
    if p.name:lower():sub(1, #name) == name:lower() then
      if found then
        return nil
      end
      found, at = p, i
    end
  end
  return found, at
end

function P.ById(list, id)
  for i, p in ipairs(list) do
    if p.id == id then
      return p, i
    end
  end
end

-- By id first, then by name.
function P.Resolve(list, key)
  return P.ById(list, key) or P.Find(list, key)
end

-- { [slot] = itemId } of the worn items in `slots` (nil = all slots).
function P.Snapshot(equipped, slots)
  local items = {}
  for _, slot in ipairs(slots or P.ORDER) do
    local worn = equipped[slot]
    if worn and worn.itemId then
      items[slot] = worn.itemId
    end
  end
  return items
end

-- A copy of `items` with the item of `slot` set (itemId nil: the slot is left out, "do not change").
function P.SetSlot(items, slot, itemId)
  local out = {}
  for s, id in pairs(items or {}) do
    out[s] = id
  end
  local id = tonumber(itemId)
  out[slot] = id and id > 0 and id == math.floor(id) and id or nil
  return out
end

-- A copy of `items` where every slot of `slots` (default: the slots the set holds) that wears an item now takes
-- that item. A slot with nothing worn keeps what the set had, a slot outside `slots` stays out.
function P.TakeOver(items, equipped, slots)
  local out = {}
  for s, id in pairs(items or {}) do
    out[s] = id
  end
  if not slots then
    slots = {}
    for _, s in ipairs(P.ORDER) do
      if out[s] then
        slots[#slots + 1] = s
      end
    end
  end
  for _, s in ipairs(slots) do
    local worn = equipped and equipped[s]
    if worn and worn.itemId then
      out[s] = worn.itemId
    end
  end
  return out
end

-- The item whose picture a set without an icon of its own shows.
function P.IconItem(set)
  for _, slot in ipairs(P.ICON_ORDER) do
    if set.items[slot] then
      return set.items[slot]
    end
  end
end

-- True when every slot of the set holds its item. equipped: { [slot] = { itemId } }.
function P.IsActive(set, equipped)
  local any = false
  for slot, id in pairs(set.items) do
    any = true
    local worn = equipped and equipped[slot]
    if not (worn and worn.itemId == id) then
      return false
    end
  end
  return any
end

-- The slots of the set a secure macro can change in a fight, in the order of ORDER; and whether there are no
-- other slots.
function P.WeaponSlots(set)
  local out, only = {}, true
  for _, slot in ipairs(P.ORDER) do
    if set.items[slot] then
      if P.WEAPONS[slot] then
        out[#out + 1] = slot
      else
        only = false
      end
    end
  end
  return out, only and #out > 0
end

-- A copy of the set without the slots in `skip` ({ [slot] = true }).
function P.Without(set, skip)
  local items = {}
  for slot, id in pairs(set.items) do
    if not (skip and skip[slot]) then
      items[slot] = id
    end
  end
  return { id = set.id, name = set.name, icon = set.icon, items = items }
end

-- A new list with the set saved (an existing name is overwritten and keeps id and icon), or nil and "name",
-- "empty", "full". The second result is the id of the set.
function P.Save(list, name, items)
  name = P.CleanName(name)
  if not name then
    return nil, "name"
  end
  items = cleanItems(items)
  if not next(items) then
    return nil, "empty"
  end
  local out, id = {}, nil
  for _, p in ipairs(list) do
    if same(p.name, name) then
      out[#out + 1] = { id = p.id, name = p.name, icon = p.icon, items = items }
      id = p.id
    else
      out[#out + 1] = p
    end
  end
  if not id then
    if #out >= P.MAX then
      return nil, "full"
    end
    id = P.NextId(out)
    out[#out + 1] = { id = id, name = name, items = items }
  end
  return out, id
end

function P.Delete(list, name)
  local out, found = {}, false
  for _, p in ipairs(list) do
    if same(p.name, name) then
      found = true
    else
      out[#out + 1] = p
    end
  end
  return found and out or nil, not found and "missing" or nil
end

-- Changes of the set `id`: patch = { name, icon (false = back to the automatic one), items }. Returns the new
-- list, or nil and "missing", "name", "exists", "empty".
function P.Update(list, id, patch)
  local _, at = P.ById(list, id)
  if not at then
    return nil, "missing"
  end
  patch = type(patch) == "table" and patch or {}
  local set = { id = id, name = list[at].name, icon = list[at].icon, spec = list[at].spec, items = list[at].items }
  if patch.name ~= nil then
    local name = P.CleanName(patch.name)
    if not name then
      return nil, "name"
    end
    for i, p in ipairs(list) do
      if i ~= at and same(p.name, name) then
        return nil, "exists"
      end
    end
    set.name = name
  end
  if patch.icon ~= nil then
    set.icon = cleanIcon(patch.icon)
  end
  if patch.spec ~= nil then
    set.spec = P.CleanSpec(patch.spec)
  end
  if patch.items ~= nil then
    set.items = cleanItems(patch.items)
    if not next(set.items) then
      return nil, "empty"
    end
  end
  local out = {}
  for i, p in ipairs(list) do
    out[i] = i == at and set or p
  end
  return out
end

function P.SetIcon(list, id, icon)
  return P.Update(list, id, { icon = icon or false })
end

-- Returns the new list, or nil and "name", "missing", "exists".
function P.Rename(list, old, new)
  local set = P.Find(list, old)
  if not set then
    return nil, P.CleanName(new) and "missing" or "name"
  end
  return P.Update(list, set.id, { name = new })
end

-- The pair (target, from) of a swap that gives `slot` its wanted item, nil when the item is not in the other
-- place of the pair. The swap always runs from the second place into the first one (GearSlotLogic.Plan).
local function swapOf(worn, profile, slot)
  local want = profile.items[slot]
  for _, pair in ipairs(SWAPPABLE) do
    local a, b = pair[1], pair[2]
    if worn[b] and slot == a and worn[b].itemId == want then
      return a, b
    end
    -- the wanted item sits in the first place and the profile does not care about it
    if worn[b] and worn[a] and slot == b and worn[a].itemId == want and profile.items[a] == nil then
      return a, b
    end
  end
end

-- Steps to put the profile on. state: { equipped = { [slot] = { itemId, equipLoc } }, bag = list of bag items
-- { itemId, equipLoc, bag, bagSlot, locked }, canDualWield }. Returns { steps = { { slot, source } }, missing =
-- { itemId }, same = number of slots that are right already }. A slot the profile does not name is left alone.
-- The plan is meant to be made again after every step (the first step is the one to run): items move while it
-- runs.
function P.Plan(profile, state)
  local worn = {}
  for slot, item in pairs(state.equipped or {}) do
    worn[slot] = item
  end
  local pool = {}
  for _, item in ipairs(state.bag or {}) do
    pool[#pool + 1] = item
  end
  local steps, missing, right = {}, {}, 0
  for _, slot in ipairs(P.ORDER) do
    local want = profile.items[slot]
    if want and worn[slot] and worn[slot].itemId == want then
      right = right + 1
    elseif want then
      local target, from = swapOf(worn, profile, slot)
      if target then
        local moved = worn[from]
        steps[#steps + 1] =
          { slot = target, source = { from = from, itemId = moved.itemId, equipLoc = moved.equipLoc } }
        worn[target], worn[from] = worn[from], worn[target]
      else
        local at
        for i, item in ipairs(pool) do
          if item.itemId == want and not item.locked and GS.FitsSlot(item.equipLoc, slot, state.canDualWield) then
            at = i
            break
          end
        end
        if at then
          local item = table.remove(pool, at)
          steps[#steps + 1] = { slot = slot, source = item }
          local old = worn[slot]
          worn[slot] = { itemId = item.itemId, equipLoc = item.equipLoc }
          if old then
            pool[#pool + 1] = { itemId = old.itemId, equipLoc = old.equipLoc, bag = item.bag, bagSlot = item.bagSlot }
          end
        else
          missing[#missing + 1] = want
        end
      end
    end
  end
  return { steps = steps, missing = missing, same = right }
end

-- The secure macro that puts on the weapons of the set ("/equipslot <slot> item:<id>" per slot) and the slots
-- it covers. An item in the bags that asks to bind first is left out (a macro cannot answer the dialog).
-- bag: the items of GearSwap.ScanBags. Returns nil and {} when no slot is left.
function P.WeaponMacro(set, bag)
  local lines, covered = {}, {}
  for _, slot in ipairs(P.WeaponSlots(set)) do
    local id = set.items[slot]
    local asks = false
    for _, item in ipairs(bag or {}) do
      if item.itemId == id then
        asks = item.bindType == GS.BIND_ON_EQUIP and item.bound ~= true
        break
      end
    end
    if not asks then
      lines[#lines + 1] = "/equipslot " .. slot .. " item:" .. id
      covered[slot] = true
    end
  end
  return #lines > 0 and table.concat(lines, "\n") or nil, covered
end
