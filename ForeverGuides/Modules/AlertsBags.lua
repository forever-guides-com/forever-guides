-- Trigger of the alert "bags.full" (Modules/AlertTypes.lua): watches the free slots of the normal bags and raises
-- the level when they fall to the threshold. The first reading after login or a loading screen only sets the state,
-- so a full bag at login stays quiet. A failed loot ("inventory is full") fires the alert as well.
local _, ns = ...
local BF, Alerts = ns.BagFullLogic, ns.Alerts

local AB = {}
ns.AlertsBags = AB

local ID = "bags.full"
local primed = false
local hooked = false

local function api()
  local c = rawget(_G, "C_Container")
  if ns.can.container and type(c) == "table" then
    return c.GetContainerNumFreeSlots, c.GetContainerNumSlots
  end
  return rawget(_G, "GetContainerNumFreeSlots"), rawget(_G, "GetContainerNumSlots")
end

-- The bags of the player: backpack, the equipped bags and the reagent bag where the client has one.
local function bagIds()
  local list = {}
  for bag = 0, tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4 do
    list[#list + 1] = bag
  end
  local enum = rawget(_G, "Enum")
  local index = type(enum) == "table" and type(enum.BagIndex) == "table" and enum.BagIndex.ReagentBag
  if type(index) == "number" and index > list[#list] then
    list[#list + 1] = index
  end
  return list
end

-- nil without a container API.
function AB.Reader()
  local free, size = api()
  if type(free) ~= "function" then
    return nil
  end
  return {
    bags = bagIds,
    free = function(bag)
      local ok, n, kind = pcall(free, bag)
      return ok and n or nil, ok and kind or nil
    end,
    size = type(size) == "function" and function(bag)
      local ok, n = pcall(size, bag)
      return ok and n or nil
    end or nil,
  }
end

function AB.Evaluate()
  local free, total = BF.Collect(AB.Reader())
  if free == nil then
    return
  end
  local active = BF.IsFull(free, Alerts.Resolve(ID).threshold)
  if not primed then
    primed = true
    Alerts.Prime(ID, active)
  else
    Alerts.Raise(ID, active, { free = free, total = total })
  end
end

local function soon()
  ns.Debounce("alerts-bags", 0.3, AB.Evaluate)
end

local function reprime()
  primed = false
  soon()
end

-- BAG_UPDATE_DELAYED comes once per burst; a client without it falls back to BAG_UPDATE (the debounce coalesces).
-- registered: true when the client delivers BAG_UPDATE_DELAYED.
function AB.Hook(registered)
  if registered or hooked then
    return
  end
  hooked = true
  ns.On("BAG_UPDATE", soon)
end

ns.On("BAG_UPDATE_DELAYED", soon)
AB.Hook(ns.IsEventRegistered("BAG_UPDATE_DELAYED"))
ns.On("PLAYER_LOGIN", reprime)
ns.On("PLAYER_ENTERING_WORLD", reprime)

-- A loot that fails for lack of room is the moment the player needs the warning most.
ns.On("UI_ERROR_MESSAGE", function(_, _, message)
  local full = rawget(_G, "ERR_INV_FULL")
  if full and ns.AutoGuard.Safe(message) == full then
    Alerts.Fire(ID, { free = 0 })
  end
end)
