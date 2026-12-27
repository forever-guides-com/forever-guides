-- What disenchanting an item yields, as our own table and pure rules (no game API): the materials of an item
-- by quality and item level, the expected value for known prices and the choice between disenchanting,
-- vendor and auction house. Shown in item tooltips by DisenchantTooltip.
local _, ns = ...

local DL = {}
ns.DisenchantLogic = DL

local GREEN, BLUE, PURPLE = 2, 3, 4

-- Entry: { id, min, max, chance in percent, kind }. kind "dust" and "essence" swap their chances on weapons.
local function dust(id, min, max, chance)
  return { id = id, min = min, max = max, chance = chance, kind = "dust" }
end

local function essence(id, min, max, chance)
  return { id = id, min = min, max = max, chance = chance, kind = "essence" }
end

local function shard(id, chance)
  return { id = id, min = 1, max = 1, chance = chance }
end

local function band(lo, hi, ...)
  return { lo = lo, hi = hi, ... }
end

DL.BANDS = {
  [GREEN] = {
    band(5, 15, dust(10940, 1, 2, 80), essence(10938, 1, 2, 20)),
    band(16, 20, dust(10940, 2, 3, 75), essence(10939, 1, 2, 20), shard(10978, 5)),
    band(21, 25, dust(10940, 4, 6, 75), essence(10998, 1, 2, 15), shard(10978, 10)),
    band(26, 30, dust(11083, 1, 2, 75), essence(11082, 1, 2, 20), shard(11084, 5)),
    band(31, 35, dust(11083, 2, 5, 75), essence(11134, 1, 2, 20), shard(11138, 5)),
    band(36, 40, dust(11137, 1, 2, 75), essence(11135, 1, 2, 20), shard(11139, 5)),
    band(41, 45, dust(11137, 2, 5, 75), essence(11174, 1, 2, 20), shard(11177, 5)),
    band(46, 50, dust(11176, 1, 2, 75), essence(11175, 1, 2, 20), shard(11178, 5)),
    band(51, 55, dust(11176, 2, 5, 75), essence(16202, 1, 2, 20), shard(14343, 5)),
    band(56, 60, dust(16204, 1, 2, 75), essence(16203, 1, 2, 20), shard(14344, 5)),
    band(61, 65, dust(16204, 2, 5, 75), essence(16203, 2, 3, 20), shard(14344, 5)),
  },
  [BLUE] = {
    band(11, 25, shard(10978, 100)),
    band(26, 30, shard(11084, 100)),
    band(31, 35, shard(11138, 100)),
    band(36, 40, shard(11139, 100)),
    band(41, 45, shard(11177, 100)),
    band(46, 50, shard(11178, 100)),
    band(51, 55, shard(14343, 100)),
    band(56, 65, shard(14344, 99.5), { id = 20725, min = 1, max = 1, chance = 0.5 }),
  },
  [PURPLE] = {
    band(40, 45, { id = 11177, min = 2, max = 4, chance = 100 }),
    band(46, 50, { id = 11178, min = 2, max = 4, chance = 100 }),
    band(51, 55, { id = 14343, min = 2, max = 4, chance = 100 }),
    band(56, 60, { id = 20725, min = 1, max = 1, chance = 100 }),
    band(61, 80, { id = 20725, min = 1, max = 2, chance = 100 }),
  },
}

-- The materials { id, min, max, chance } of a weapon (class 2) or armor (class 4), nil when the item cannot be
-- disenchanted. A new table per call.
function DL.Materials(classId, quality, itemLevel)
  local bands = DL.BANDS[quality]
  if (classId ~= 2 and classId ~= 4) or not bands or type(itemLevel) ~= "number" then
    return nil
  end
  for _, b in ipairs(bands) do
    if itemLevel >= b.lo and itemLevel <= b.hi then
      local weapon = classId == 2
      local dustChance, essenceChance
      for _, e in ipairs(b) do
        if e.kind == "dust" then
          dustChance = e.chance
        elseif e.kind == "essence" then
          essenceChance = e.chance
        end
      end
      local out = {}
      for i, e in ipairs(b) do
        local chance = e.chance
        if weapon and e.kind == "dust" then
          chance = essenceChance
        elseif weapon and e.kind == "essence" then
          chance = dustChance
        end
        out[i] = { id = e.id, min = e.min, max = e.max, chance = chance }
      end
      return out
    end
  end
  return nil
end

-- Expected value in copper of the materials with known prices (price(id) returns copper or nil), and how many
-- materials had no price. A material without a price adds nothing.
function DL.Expected(materials, price)
  local total, missing = 0, 0
  for _, m in ipairs(materials) do
    local unit = price(m.id)
    if type(unit) == "number" and unit > 0 then
      total = total + m.chance / 100 * (m.min + m.max) / 2 * unit
    else
      missing = missing + 1
    end
  end
  return total, missing
end

-- "disenchant", "auction" or "vendor": whichever pays most among the values that are known (above 0);
-- nil when none is known. A tie keeps the order disenchant, auction, vendor.
function DL.Verdict(expected, vendor, auction)
  local best, bestValue = nil, 0
  for _, option in ipairs({ { "disenchant", expected }, { "auction", auction }, { "vendor", vendor } }) do
    local value = option[2]
    if type(value) == "number" and value > bestValue then
      best, bestValue = option[1], value
    end
  end
  return best
end
