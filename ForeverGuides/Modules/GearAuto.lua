-- Game side of the automatic swaps of the gear bar (rules in Modules/GearAutoLogic.lua): gathering gear while
-- something to gather is under the mouse, crafting gear while a trade skill window is open and the Argent Dawn
-- trinket inside Stratholme and Scholomance. All three only call GearSwap.Equip and never in a fight (no queue:
-- a gather swap that arrives after the fight is useless). What a swap displaced is remembered per owner in
-- ForeverGuidesCharDB.gearHold[owner][slot] = { prev, put } (the mount trinket keeps its own memory,
-- gearMount) so it survives /reload and every owner gets its item back.
-- API (ns.GearAuto): Look(), Holds(), Held(slot), ZoneUpdate(), Tick().
local _, ns = ...

local GA, GB, GS, GSW = ns.GearAutoLogic, ns.GearBarLogic, ns.GearSlotLogic, ns.GearSwap
local Sparkle = ns.GatherSparklesLogic
local A = {}
ns.GearAuto = A

-- Seconds without a sign of gathering before the gear goes back, tries of a swap back, tries of the zone swap.
local LINGER = 3
local RESTORE_TRIES = 8
local ZONE_TRIES = 6
local GATHER = { ore = "gatherMining", herbs = "gatherHerbs", skinning = "gatherSkinning" }
-- The spells whose client name is the profession name (the tooltip says "Mining", not "Find Minerals").
local NAME_SPELLS = { ore = 2575, skinning = 8613 }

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

local function text(v)
  return type(v) == "string" and open(v) and v ~= "" and v or nil
end

local function cfg()
  local s = ns.db and ns.db.settings
  return GB.Clean(s and s.gearBar)
end

local function after(delay, fn)
  local timer = method("C_Timer", "After")
  if timer then
    timer(delay, function()
      ns.Safe("GearAuto.timer", fn)
    end)
  end
end

-- Memory of the owners -------------------------------------------------------------------------------------------------

local function store()
  if not ns.charDB then
    return {}
  end
  if type(ns.charDB.gearHold) ~= "table" then
    ns.charDB.gearHold = {}
  end
  return ns.charDB.gearHold
end

local function held(owner)
  local all = store()
  if type(all[owner]) ~= "table" then
    all[owner] = {}
  end
  return all[owner]
end

-- { [owner] = { [slot] = entry } } of every owner, the mount memory included.
function A.Holds()
  local mount = ns.charDB and ns.charDB.gearMount
  return {
    mount = type(mount) == "table" and mount or {},
    zone = held("zone"),
    gather = held("gather"),
    craft = held("craft"),
  }
end

-- True while any owner holds the slot (the rotation stays away from it).
function A.Held(slot)
  return GA.Holder(A.Holds(), slot) ~= nil
end

local function wornId(slot)
  local id = call(global("GetInventoryItemID"), "player", slot)
  return ns.ItemInfo.readable(id) and id or nil
end

local function bagEntry(itemId)
  for _, item in ipairs(GSW.ScanBags()) do
    if item.itemId == itemId and not item.locked then
      return item
    end
  end
end

local function canSwap()
  return not ns.InCombat() and (GS.CanRun(GSW.Conditions()))
end

-- Puts the bag item into the slot and remembers what was there. A swap that only got queued is withdrawn.
local function take(owner, slot, item)
  local before = wornId(slot)
  local ok, result = pcall(GSW.Equip, slot, item)
  if ok and result == true then
    held(owner)[slot] = { prev = before or false, put = item.itemId }
    return true
  end
  if ok and result == "queued" then
    GSW.Cancel(slot)
  end
  return false
end

local tries = {}

-- Brings the remembered items of the owner back. Returns true while something is left to do (a higher owner
-- has the slot, the item is locked or the swap failed for now).
local function restore(owner)
  local mine = held(owner)
  local holds = A.Holds()
  local pending = false
  for slot, entry in pairs(mine) do
    local step = GA.RestoreStep(holds, owner, slot, entry, wornId(slot))
    if step == "wait" then
      pending = true
    elseif step == "forget" or not entry.prev then
      mine[slot] = nil
    else
      local item = bagEntry(entry.prev)
      local ok, result
      if item then
        ok, result = pcall(GSW.Equip, slot, item)
      end
      if ok and (result == true or result == "queued") then
        mine[slot] = nil
      else
        local key = owner .. slot
        tries[key] = (tries[key] or 0) + 1
        if tries[key] > RESTORE_TRIES then
          mine[slot] = nil
          tries[key] = nil
        else
          pending = true
        end
      end
    end
  end
  return pending
end

-- Bonus from the tooltip ---------------------------------------------------------------------------------------------

local bonusCache = {}

local function linesOf(data)
  local lines = {}
  if type(data) == "table" and type(data.lines) == "table" then
    for _, line in ipairs(data.lines) do
      lines[#lines + 1] = type(line) == "table" and text(line.leftText) or ""
    end
  end
  return lines
end

local scanning = false

-- Bonus of an item with the tooltip of `reader`; nil while the client has not loaded the item yet.
local function bonusOf(tag, ref, words, skip, reader)
  local key = tag .. "|" .. tostring(ref)
  if bonusCache[key] ~= nil then
    return bonusCache[key]
  end
  scanning = true
  local data = call(reader)
  scanning = false
  local lines = linesOf(data)
  if #lines < 2 or lines[1] == text(rawget(_G, "RETRIEVING_ITEM_INFO")) then
    return nil
  end
  bonusCache[key] = GA.Bonus(lines, words, skip)
  return bonusCache[key]
end

local function skipPrefixes()
  local out = {}
  local req = text(rawget(_G, "ITEM_MIN_SKILL")) or "Requires %s"
  out[#out + 1] = GA.Fold(req:match("^(.-)%%") or "")
  local use = text(rawget(_G, "ITEM_SPELL_TRIGGER_ONUSE")) or "Use:"
  out[#out + 1] = GA.Fold(use)
  return out
end

-- Wears the best items for the profession. words: folded names of it, tag: cache key of that word list.
local function equipBest(owner, tag, words)
  if not canSwap() then
    return 0
  end
  local api = rawget(_G, "C_TooltipInfo")
  if type(api) ~= "table" then
    return 0
  end
  local skip = skipPrefixes()
  local cands = {}
  for _, item in ipairs(GSW.ScanBags()) do
    if not item.locked then
      local reader = function()
        return api.GetBagItem(item.bag, item.bagSlot)
      end
      item.bonus = bonusOf(tag, item.link or item.itemId, words, skip, reader) or 0
      if item.bonus > 0 then
        cands[#cands + 1] = item
      end
    end
  end
  if #cands == 0 then
    return 0
  end
  local state = GSW.State()
  for slot, worn in pairs(state.equipped) do
    worn.bonus = bonusOf(tag, worn.link or worn.itemId, words, skip, function()
      return api.GetInventoryItem("player", slot)
    end) or 0
  end
  local holds, blocked = A.Holds(), {}
  for slot = 1, 19 do
    blocked[slot] = not GA.MayTake(holds, owner, slot) or nil
  end
  local done = 0
  for _, pick in ipairs(GA.Picks(cands, state.equipped, { canDualWield = state.canDualWield, blocked = blocked })) do
    if take(owner, pick.slot, pick.item) then
      done = done + 1
    end
  end
  return done
end

-- Sessions: when the gear of gather and craft goes back --------------------------------------------------------------

-- session[owner] = { last = time of the last sign } or { open = true } while a window keeps the gear on.
local session = {}
local looting = false
local ticking = false

local function busy()
  local casting = call(global("UnitCastingInfo"), "player")
  local channel = call(global("UnitChannelInfo"), "player")
  return looting or casting ~= nil or channel ~= nil
end

local function due(owner)
  local s = session[owner]
  if s == nil then
    return true
  end
  return not s.open and now() - s.last >= LINGER and not busy()
end

function A.Tick()
  ticking = false
  local again = false
  for _, owner in ipairs({ "gather", "craft" }) do
    if next(held(owner)) ~= nil then
      if ns.InCombat() then
        again = true
      elseif due(owner) then
        if restore(owner) then
          again = true
        else
          session[owner] = nil
        end
      else
        again = true
      end
    end
  end
  if again and not ticking then
    ticking = true
    after(1, A.Tick)
  end
end

local function watch()
  if not ticking then
    ticking = true
    after(1, A.Tick)
  end
end

-- Gathering ------------------------------------------------------------------------------------------------------------

local TYPES = type(rawget(_G, "Enum")) == "table" and rawget(_G, "Enum").TooltipDataType or {}
local TYPE_UNIT, TYPE_CORPSE, TYPE_OBJECT = TYPES.Unit or 2, TYPES.Corpse or 3, TYPES.Object or 4

local function skinnableTexts()
  local word = text(rawget(_G, "UNIT_SKINNABLE_LEATHER"))
  return word and { word:lower() } or nil
end

local function deadUnit(unit)
  local exists, dead = call(global("UnitExists"), unit), call(global("UnitIsDead"), unit)
  return open(exists) and exists and open(dead) and dead == true
end

local function categoryOfLines(lines, creature)
  local category = Sparkle.ClassifyTooltip(lines, skinnableTexts())
  if not category and not creature then
    category = GA.NodeCategory(lines[1])
  end
  return GATHER[category or ""] and category or nil
end

-- "ore", "herbs", "skinning" or nil for what is under the mouse or the soft interact target.
local function categoryUnder()
  local api = rawget(_G, "C_TooltipInfo")
  if type(api) ~= "table" then
    return nil
  end
  scanning = true
  local cursor = type(api.GetWorldCursor) == "function" and call(api.GetWorldCursor) or nil
  local soft = type(api.GetUnit) == "function" and call(api.GetUnit, "softinteract") or nil
  scanning = false
  if type(cursor) == "table" and open(cursor.type) then
    if cursor.type == TYPE_OBJECT then
      return categoryOfLines(linesOf(cursor), false)
    elseif (cursor.type == TYPE_UNIT or cursor.type == TYPE_CORPSE) and deadUnit("mouseover") then
      return categoryOfLines(linesOf(cursor), true)
    end
  end
  if type(soft) == "table" then
    local category = categoryOfLines(linesOf(soft), deadUnit("softinteract"))
    if category then
      return category
    end
  end
  -- A herb has no word in its tooltip: the cursor icon of the soft target says what it is.
  local sparkles = ns.GatherSparkles
  local kind = sparkles and sparkles.TargetCategory and sparkles.TargetCategory() or nil
  return GATHER[kind or ""] and kind or nil
end

local function nameWords(category)
  local extra = {}
  local spell = NAME_SPELLS[category]
  if spell then
    local name = call(method("C_Spell", "GetSpellName") or global("GetSpellInfo"), spell)
    extra[1] = text(name)
  end
  return GA.Words(category, extra)
end

local scanned = { category = nil, at = -100 }

-- Something to gather is under the mouse (or was a moment ago): the gear goes on once per object, the clock of
-- the way back restarts.
function A.Look()
  if scanning then
    return
  end
  local c = cfg()
  if not c.gatherGear then
    return
  end
  local category = categoryUnder()
  if not category or not c[GATHER[category]] or ns.InCombat() then
    return
  end
  session.gather = { last = now() }
  if scanned.category ~= category or now() - scanned.at > 5 then
    scanned.category, scanned.at = category, now()
    equipBest("gather", category, nameWords(category))
  end
  if next(held("gather")) ~= nil then
    watch()
  end
end

-- Crafting --------------------------------------------------------------------------------------------------------------

local function tradeSkillName()
  local info = call(method("C_TradeSkillUI", "GetBaseProfessionInfo"))
  if type(info) == "table" and text(info.professionName) then
    return info.professionName
  end
  return text((call(global("GetTradeSkillLine"))))
end

function A.CraftOpen()
  if not cfg().craftGear then
    return
  end
  local name = tradeSkillName()
  local key = name and GA.ProfessionKey(name)
  if not name or GATHER[key or ""] then
    return
  end
  session.craft = { open = true }
  equipBest("craft", key or name, GA.Words(key, { name }))
  if next(held("craft")) ~= nil then
    watch()
  end
end

function A.CraftClose()
  if session.craft then
    session.craft = nil
    A.Tick()
  end
end

-- Argent Dawn trinket ---------------------------------------------------------------------------------------------------

local zoneTries = 0

local function playerClass()
  local _, token = call(global("UnitClass"), "player")
  return text(token)
end

local function insideZone()
  local _, _, _, _, _, _, _, id = call(global("GetInstanceInfo"))
  return ns.ItemInfo.readable(id) and GA.ZONE_INSTANCES[id] == true
end

function A.ZoneUpdate()
  local c = cfg()
  local mine = held("zone")
  local slot = next(mine) or c.argentSlot
  if not c.argentSwap and next(mine) == nil then
    return
  end
  local owned = {}
  for _, item in ipairs(GSW.ScanBags()) do
    if GA.IsArgent(item.itemId) and not item.locked then
      owned[item.itemId] = true
    end
  end
  local step = GA.ZoneStep({
    inside = c.argentSwap and insideZone(),
    hold = mine[slot],
    wornId = wornId(slot),
    otherId = wornId(slot == 13 and 14 or 13),
    owned = owned,
    order = GA.ArgentOrder(playerClass()),
    blocked = not GA.MayTake(A.Holds(), "zone", slot),
  })
  if not step then
    zoneTries = 0
    return
  end
  if step.op == "forget" then
    mine[slot] = nil
    zoneTries = 0
    return
  end
  local done = false
  if canSwap() then
    if step.op == "equip" then
      local item = bagEntry(step.itemId)
      done = item ~= nil and take("zone", slot, item)
    else
      done = not restore("zone")
    end
  end
  if done then
    zoneTries = 0
  else
    zoneTries = zoneTries + 1
    if zoneTries <= ZONE_TRIES then
      after(2, A.ZoneUpdate)
    end
  end
end

-- Events ------------------------------------------------------------------------------------------------------------------

local function look()
  ns.Debounce("geargather", 0.15, A.Look)
end

for _, event in ipairs({ "UPDATE_MOUSEOVER_UNIT", "WORLD_CURSOR_TOOLTIP_UPDATE", "PLAYER_SOFT_INTERACT_CHANGED" }) do
  ns.On(event, look)
end
ns.On("LOOT_OPENED", function()
  looting = true
  if session.gather then
    session.gather.last = now()
  end
end)
ns.On("LOOT_CLOSED", function()
  looting = false
  if session.gather then
    session.gather.last = now()
  end
  -- A corpse says "Skinnable" only after it was looted, with the mouse still on it.
  look()
  watch()
end)
for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" }) do
  ns.On(event, function(_, unit)
    if open(unit) and unit == "player" and session.gather then
      session.gather.last = now()
    end
  end)
end
ns.On("TRADE_SKILL_SHOW", A.CraftOpen)
ns.On("TRADE_SKILL_CLOSE", A.CraftClose)
ns.On("PLAYER_REGEN_ENABLED", function()
  watch()
  A.ZoneUpdate()
end)
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_MOUNT_DISPLAY_CHANGED" }) do
  ns.On(event, function()
    zoneTries = 0
    ns.Debounce("gearzone", 0.3, A.ZoneUpdate)
    watch()
  end)
end
ns.On("BAG_UPDATE", function()
  ns.Debounce("gearzone", 0.5, A.ZoneUpdate)
end)
ns.On("FG_SETTING_CHANGED", function(_, path, _, scope)
  if scope == nil and type(path) == "string" and path:find("^settings%.gearBar") then
    zoneTries = 0
    ns.Debounce("gearzone", 0.3, A.ZoneUpdate)
    watch()
  end
end)
