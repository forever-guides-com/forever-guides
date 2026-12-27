-- Rules of the trinket rotation and of the mount trinket without the game: which item of the bags goes into a
-- slot and when, the per item options, the slot lock and the mount swap decision. Modules/GearRotation.lua
-- reads the game and carries the decisions out.
local _, ns = ...

local GR = {}
ns.GearRotationLogic = GR

GR.TRINKETS = { 13, 14 }
GR.RINGS = { 11, 12 }
GR.MAX_LIST = 12
GR.MAX_DELAY = 60
-- Steps of the per item mode when it is cycled: normal, keep while ready, wait N seconds after a use.
GR.MODES = {
  { keep = false, delay = 0 },
  { keep = true, delay = 0 },
  { keep = false, delay = 5 },
  { keep = false, delay = 10 },
  { keep = false, delay = 20 },
}

local function isId(v)
  return type(v) == "number" and v == math.floor(v) and v > 0
end

function GR.IsRotationSlot(slot, rings)
  if slot == 13 or slot == 14 then
    return true
  end
  return rings == true and (slot == 11 or slot == 12)
end

-- Slots the rotation looks at, ascending.
function GR.Slots(rings)
  local out = {}
  if rings then
    out[1], out[2] = 11, 12
  end
  out[#out + 1], out[#out + 2] = 13, 14
  return out
end

-- Priority lists as { [slot] = { itemId, ... } }: valid slots only, ids once, at most MAX_LIST of them.
function GR.CleanPrio(raw)
  local out = {}
  if type(raw) ~= "table" then
    return out
  end
  for key, list in pairs(raw) do
    local slot = tonumber(key)
    if slot and GR.IsRotationSlot(slot, true) and type(list) == "table" then
      local ids, seen = {}, {}
      for i = 1, #list do
        local id = tonumber(list[i])
        if isId(id) and not seen[id] and #ids < GR.MAX_LIST then
          seen[id] = true
          ids[#ids + 1] = id
        end
      end
      if #ids > 0 then
        out[slot] = ids
      end
    end
  end
  return out
end

-- Per item options as { [itemId] = { keep, delay } }; an entry that equals the default is left out.
function GR.CleanItems(raw)
  local out = {}
  if type(raw) ~= "table" then
    return out
  end
  for key, o in pairs(raw) do
    local id = tonumber(key)
    if isId(id) and type(o) == "table" then
      local keep = o.keep == true
      local delay = tonumber(o.delay)
      delay = (delay and delay == delay) and math.max(0, math.min(GR.MAX_DELAY, math.floor(delay + 0.5))) or 0
      if keep or delay > 0 then
        out[id] = { keep = keep, delay = delay }
      end
    end
  end
  return out
end

function GR.Rank(list, itemId)
  for i, id in ipairs(list or {}) do
    if id == itemId then
      return i
    end
  end
end

-- New list with the item added at the end or removed; the list is returned unchanged when it is full.
function GR.Toggle(list, itemId)
  local out, found = {}, false
  for _, id in ipairs(list or {}) do
    if id == itemId then
      found = true
    else
      out[#out + 1] = id
    end
  end
  if not found then
    if #out >= GR.MAX_LIST then
      return { unpack(list) }
    end
    out[#out + 1] = itemId
  end
  return out
end

-- The mode after `opts` in the cycle of GR.MODES.
function GR.NextMode(opts)
  opts = opts or {}
  for i, m in ipairs(GR.MODES) do
    if m.keep == (opts.keep == true) and m.delay == (opts.delay or 0) then
      return GR.MODES[i % #GR.MODES + 1]
    end
  end
  return GR.MODES[1]
end

-- Cooldown ----------------------------------------------------------------------------------------------------

-- Seconds until the item can be used; nil while the game keeps start or duration secret.
function GR.Remaining(start, duration, now)
  if type(start) ~= "number" or type(duration) ~= "number" then
    return nil
  end
  if start <= 0 or duration <= 0 then
    return 0
  end
  return math.max(start + duration - now, 0)
end

-- True when a cooldown of a use (not just the short global one) runs.
function GR.OnCooldown(start, duration, minimum)
  return type(start) == "number" and type(duration) == "number" and start > 0 and duration >= minimum
end

-- The lock of a slot holds the worn item until it is used or taken off.
function GR.NextLock(lock, wornId, start, duration, minimum)
  if not lock or lock.itemId ~= wornId or GR.OnCooldown(start, duration, minimum) then
    return nil
  end
  return lock
end

-- Rotation ----------------------------------------------------------------------------------------------------

-- in.slot, in.prio (list of ids), in.items (per item options), in.now, in.minimum (seconds of cooldown that make
-- the worn item worth leaving), in.locked, in.worn { itemId, hasUse, start, duration }, in.bag (list of
-- { itemId, hasUse, start, duration }). Returns the chosen bag entry and "cooldown" or "priority", or nil and
-- the reason; a third value is the time at which waiting for a delay ends.
function GR.Pick(inp)
  local worn, prio = inp.worn, inp.prio or {}
  if #prio == 0 then
    return nil, "no_list"
  end
  if inp.locked then
    return nil, "locked"
  end
  if not (worn and worn.hasUse) then
    return nil, "worn_no_use"
  end
  local left = GR.Remaining(worn.start, worn.duration, inp.now)
  if left == nil then
    return nil, "secret"
  end
  local wornOpts = (inp.items or {})[worn.itemId] or {}
  local wornRank = GR.Rank(prio, worn.itemId)
  local ready, soonest = nil, nil
  for _, c in ipairs(inp.bag or {}) do
    local rank = GR.Rank(prio, c.itemId)
    local remaining = c.hasUse and rank and GR.Remaining(c.start, c.duration, inp.now)
    if remaining then
      if remaining == 0 then
        if not ready or rank < ready.rank then
          ready = { item = c, rank = rank }
        end
      elseif not soonest or remaining < soonest.left or (remaining == soonest.left and rank < soonest.rank) then
        soonest = { item = c, left = remaining, rank = rank }
      end
    end
  end
  if left == 0 then
    -- worn item ready: only a better ranked ready one replaces it, never one that is marked to keep
    if wornRank and not wornOpts.keep and ready and ready.rank < wornRank then
      return ready.item, "priority"
    end
    return nil, "worn_ready"
  end
  if left <= inp.minimum then
    return nil, "short"
  end
  local until_ = worn.start + (wornOpts.delay or 0)
  if inp.now < until_ then
    return nil, "delay", until_
  end
  if ready then
    return ready.item, "cooldown"
  end
  if soonest and soonest.left <= left - inp.minimum then
    return soonest.item, "cooldown"
  end
  return nil, "none"
end

-- Mount trinket ----------------------------------------------------------------------------------------------

-- Trinkets that make the mount faster, best first. `biome` limits an item to an area type (BIOMES).
GR.MOUNT_ITEMS = {
  { itemId = 11122 },
  { itemId = 25653 },
  { itemId = 274648, biome = "desert" },
}

-- Open-world maps and instances of an area type (the ids are the same in every language).
GR.BIOMES = {
  desert = {
    maps = {
      [1411] = true,
      [1413] = true,
      [1418] = true,
      [1419] = true,
      [1441] = true,
      [1443] = true,
      [1446] = true,
      [1451] = true,
      [1454] = true,
    },
    instances = { [209] = true, [70] = true, [509] = true, [531] = true },
  },
}

local MOUNT_BY_ID = {}
for _, m in ipairs(GR.MOUNT_ITEMS) do
  MOUNT_BY_ID[m.itemId] = m
end

function GR.IsMountItem(itemId)
  return MOUNT_BY_ID[itemId] ~= nil
end

-- True when the biome of the item (if any) holds here: where = { mapId (and its parents), instanceId }.
function GR.BiomeHolds(itemId, where)
  local m = MOUNT_BY_ID[itemId]
  local biome = m and m.biome and GR.BIOMES[m.biome]
  if not biome then
    return true
  end
  if where.instanceId ~= nil then
    return biome.instances[where.instanceId] == true
  end
  for _, map in ipairs(where.maps or {}) do
    if biome.maps[map] then
      return true
    end
  end
  return false
end

-- The first mount trinket of the list that is owned (in the bags or worn) and works here.
function GR.ChooseMountItem(owned, where)
  for _, m in ipairs(GR.MOUNT_ITEMS) do
    if owned[m.itemId] and GR.BiomeHolds(m.itemId, where) then
      return m.itemId
    end
  end
end

-- True when a condition of the settings forbids the swap. cond: { instance, pvp, hostile } (booleans).
function GR.MountBlocked(cfg, cond)
  return (cfg.mountNoInstance and cond.instance)
    or (cfg.mountNoPvp and cond.pvp)
    or (cfg.mountNoTarget and cond.hostile)
    or false
end

-- What to do on a change of the mount state. st: { mounted, wornId, remembered (item worn before, 0 for an
-- empty slot, nil when nothing is remembered), choice (ChooseMountItem), blocked }.
-- Returns { op = "equip", itemId, remember } to put the mount trinket on, { op = "restore", itemId } to bring
-- the remembered one back, { op = "forget" } when there is nothing to bring back, or nil.
function GR.MountStep(st)
  if st.mounted then
    if st.remembered ~= nil or st.blocked or not st.choice or GR.IsMountItem(st.wornId) then
      return nil
    end
    return { op = "equip", itemId = st.choice, remember = st.wornId or 0 }
  end
  if st.remembered == nil then
    return nil
  end
  if st.remembered > 0 and st.wornId ~= st.remembered then
    return { op = "restore", itemId = st.remembered }
  end
  return { op = "forget" }
end
