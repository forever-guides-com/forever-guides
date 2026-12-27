-- Rules of the automatic swaps of the gear bar without the game: which item of the bags raises a profession
-- (read from its tooltip lines), which items go on for a gather or a crafting window, the Argent Dawn trinket
-- in the two undead instances and who may touch a slot (the arbiter). Modules/GearAuto.lua reads the game and
-- carries the decisions out.
--
-- Arbiter: a slot is held by an owner while the item it displaced is remembered for the way back. The higher
-- priority wins: manual > mount > zone > gather = craft > rotation. A manual swap is no owner, it simply makes
-- every remembered item of that slot obsolete (the worn item is no longer the one the owner put on).
local _, ns = ...
local GS = ns.GearSlotLogic

local GA = {}
ns.GearAutoLogic = GA

GA.PRIORITY = { mount = 4, zone = 3, gather = 2, craft = 2, rotation = 1 }

-- GetInstanceInfo ids of Stratholme and Scholomance.
GA.ZONE_INSTANCES = { [329] = true, [289] = true }
GA.ARGENT_SEAL, GA.ARGENT_RUNE, GA.ARGENT_COMMISSION = 13209, 19812, 12846
local ARGENT = { [13209] = true, [19812] = true, [12846] = true }
local CASTERS = { MAGE = true, WARLOCK = true, PRIEST = true }

-- Text ----------------------------------------------------------------------------------------------------

-- Lower case without umlauts and accents, so "Kräuterkunde", "KRÄUTERKUNDE" and "krauterkunde" are one word.
local FOLD = {
  ["\195\164"] = "a",
  ["\195\132"] = "a",
  ["\195\182"] = "o",
  ["\195\150"] = "o",
  ["\195\188"] = "u",
  ["\195\156"] = "u",
  ["\195\159"] = "ss",
  ["\195\169"] = "e",
  ["\195\137"] = "e",
  ["\195\168"] = "e",
  ["\195\161"] = "a",
  ["\195\173"] = "i",
  ["\195\179"] = "o",
  ["\195\186"] = "u",
  ["\195\177"] = "n",
}

function GA.Fold(text)
  return (tostring(text):lower():gsub("\195[\128-\191]", FOLD))
end

-- Names of the professions as tooltips write them, English and German; the game side adds the names the
-- client itself reports (other languages).
GA.WORDS = {
  herbs = { "herbalism", "krauterkunde" },
  ore = { "mining", "bergbau" },
  skinning = { "skinning", "kurschnerei" },
  alchemy = { "alchemy", "alchemie" },
  blacksmithing = { "blacksmithing", "schmiedekunst" },
  enchanting = { "enchanting", "verzauberkunst" },
  engineering = { "engineering", "ingenieurskunst" },
  leatherworking = { "leatherworking", "lederverarbeitung" },
  tailoring = { "tailoring", "schneiderei" },
  cooking = { "cooking", "kochkunst" },
  firstaid = { "first aid", "erste hilfe" },
}

-- The profession key whose name is `name` (a trade skill window title or profession name), nil when unknown.
-- The gathering ones (herbs, ore, skinning) answer too: Mining in a trade skill window is smelting.
function GA.ProfessionKey(name)
  if type(name) ~= "string" then
    return nil
  end
  local folded = GA.Fold(name)
  for key, words in pairs(GA.WORDS) do
    for _, w in ipairs(words) do
      if folded == w or folded:find(w, 1, true) then
        return key
      end
    end
  end
end

-- Folded words of a profession: the built in ones plus `extra` (names from the client).
function GA.Words(key, extra)
  local out = {}
  for _, w in ipairs(GA.WORDS[key] or {}) do
    out[#out + 1] = w
  end
  for _, w in ipairs(extra or {}) do
    if type(w) == "string" and w ~= "" then
      out[#out + 1] = GA.Fold(w)
    end
  end
  return out
end

local function hasWord(text, word)
  return text:find("%f[%w\128-\255]" .. word:gsub("%p", "%%%0") .. "%f[^%w\128-\255]") ~= nil
end

-- The bonus an item gives to a profession: the largest number on a tooltip line (not the name line) that
-- names the profession. Requirement lines ("Requires Mining (75)"), "Use:" lines and flavor text in quotes do
-- not count. skip: folded line prefixes of the client (requirement, use).
function GA.Bonus(lines, words, skip)
  local best = 0
  for i = 2, #(lines or {}) do
    local line = lines[i]
    if type(line) == "string" then
      local text = GA.Fold(line)
      local skipped = text:sub(1, 1) == '"'
      for _, prefix in ipairs(skip or {}) do
        if prefix ~= "" and text:sub(1, #prefix) == prefix then
          skipped = true
        end
      end
      if not skipped then
        for _, word in ipairs(words) do
          if hasWord(text, word) then
            local n = tonumber(text:match("%d+"))
            if n and n > best then
              best = n
            end
            break
          end
        end
      end
    end
  end
  return best
end

-- Fishing has gear bonuses too, but no gathering or crafting window: only the swap list filter reads it.
local FISHING_WORDS = { "fishing", "angeln" }

-- True when an "Equip:" line of the tooltip gives a bonus to a profession ("Equip: Mining +5"): the item is worn
-- for that bonus. lines: tooltip lines (the first is the name), equip: the client's own "Equip:" prefix (or nil),
-- extra: profession names of the client.
function GA.HasProfessionBonus(lines, equip, extra)
  local prefixes = { "equip:", "anlegen:" }
  if type(equip) == "string" and equip ~= "" then
    prefixes[#prefixes + 1] = GA.Fold(equip)
  end
  local words = {}
  for _, list in pairs(GA.WORDS) do
    for _, w in ipairs(list) do
      words[#words + 1] = w
    end
  end
  for _, w in ipairs(FISHING_WORDS) do
    words[#words + 1] = w
  end
  for _, w in ipairs(extra or {}) do
    if type(w) == "string" and w ~= "" then
      words[#words + 1] = GA.Fold(w)
    end
  end
  local only = { "" }
  for i = 2, #(lines or {}) do
    local line = lines[i]
    if type(line) == "string" then
      local text = GA.Fold(line)
      for _, prefix in ipairs(prefixes) do
        if text:sub(1, #prefix) == prefix then
          only[#only + 1] = line
          break
        end
      end
    end
  end
  return GA.Bonus(only, words, {}) > 0
end

-- "ore" for a node named like a vein ("Tin Vein", "Mithril Deposit", "Zinnader", "Mithrilvorkommen"), nil for
-- any other name. Herbs have no common ending, they are found through the tooltip or the soft target.
function GA.NodeCategory(name)
  if type(name) ~= "string" then
    return nil
  end
  local folded = GA.Fold(name):gsub("%s+$", "")
  if folded:find(" vein$") or folded:find(" deposit$") or folded:find("ader$") or folded:find("vorkommen$") then
    return "ore"
  end
end

-- Picks -----------------------------------------------------------------------------------------------------

local TWO_HAND = "INVTYPE_2HWEAPON"

-- Items for slots where they beat the worn one. cands: bag items { equipLoc, bonus, bindType, bound, locked }
-- (a candidate is used once), equipped: { [slot] = { equipLoc, bonus } }, opts: canDualWield and blocked =
-- { [slot] = true } for slots another owner holds. Never an item that binds when worn, a two-hand weapon
-- while an off hand is worn, an off hand while a two-hand weapon is (or would be) worn. Returns a list of
-- { slot, item }, ascending by slot.
function GA.Picks(cands, equipped, opts)
  opts = opts or {}
  equipped = equipped or {}
  local picks, taken = {}, {}
  local main = equipped[16]
  local twoHandMain = main ~= nil and main.equipLoc == TWO_HAND
  for slot = 1, 19 do
    if not (opts.blocked and opts.blocked[slot]) then
      local have = equipped[slot] and equipped[slot].bonus or 0
      local best
      for _, c in ipairs(cands or {}) do
        local bonus = c.bonus or 0
        local ok = not taken[c] and not c.locked and bonus > have and (not best or bonus > best.bonus)
        ok = ok and not (c.bindType == GS.BIND_ON_EQUIP and c.bound ~= true)
        ok = ok and GS.FitsSlot(c.equipLoc, slot, opts.canDualWield)
        if ok and c.equipLoc == TWO_HAND and equipped[17] then
          ok = false
        end
        if ok and slot == 17 and twoHandMain then
          ok = false
        end
        if ok then
          best = c
        end
      end
      if best then
        taken[best] = true
        picks[#picks + 1] = { slot = slot, item = best }
        if slot == 16 then
          twoHandMain = best.equipLoc == TWO_HAND
        end
      end
    end
  end
  return picks
end

-- Arbiter -----------------------------------------------------------------------------------------------------

-- holds: { [owner] = { [slot] = entry } }. The owner of the highest priority that holds `slot` (other than
-- `except`), with its priority.
function GA.Holder(holds, slot, except)
  local best, rank
  for owner, slots in pairs(holds or {}) do
    local p = GA.PRIORITY[owner]
    if owner ~= except and p and slots[slot] ~= nil and (not rank or p > rank) then
      best, rank = owner, p
    end
  end
  return best, rank
end

-- True when `owner` may take the slot: nobody of the same or a higher priority holds it.
function GA.MayTake(holds, owner, slot)
  local _, rank = GA.Holder(holds, slot, owner)
  return rank == nil or rank < GA.PRIORITY[owner]
end

-- What `owner` does with its remembered item of `slot`: "wait" while a higher owner holds the slot, "restore"
-- while the item it put on is still worn, "forget" when the slot changed by hand (or was restored already).
function GA.RestoreStep(holds, owner, slot, entry, wornId)
  local _, rank = GA.Holder(holds, slot, owner)
  if rank and rank > GA.PRIORITY[owner] then
    return "wait"
  end
  if type(entry) == "table" and wornId ~= nil and wornId == entry.put then
    return "restore"
  end
  return "forget"
end

-- Argent Dawn trinket ------------------------------------------------------------------------------------------

function GA.IsArgent(itemId)
  return ARGENT[itemId] == true
end

-- The Rune (spell damage) first for casters, the Seal first for the rest.
function GA.ArgentOrder(class)
  if CASTERS[class] then
    return { GA.ARGENT_RUNE, GA.ARGENT_SEAL, GA.ARGENT_COMMISSION }
  end
  return { GA.ARGENT_SEAL, GA.ARGENT_RUNE, GA.ARGENT_COMMISSION }
end

-- s: inside (in Stratholme or Scholomance), hold (entry { prev, put } or nil), wornId (item in the chosen
-- slot), otherId (item in the other trinket slot), owned (set of ids in the bags), order, blocked (a higher
-- owner holds the slot). Returns nil or { op = "equip", itemId } / { op = "restore" } / { op = "forget" }.
function GA.ZoneStep(s)
  if s.blocked then
    return nil
  end
  if s.hold then
    if s.wornId ~= s.hold.put then
      return { op = "forget" }
    end
    return not s.inside and { op = "restore" } or nil
  end
  if not s.inside or GA.IsArgent(s.wornId) or GA.IsArgent(s.otherId) then
    return nil
  end
  for _, id in ipairs(s.order or {}) do
    if s.owned and s.owned[id] then
      return { op = "equip", itemId = id }
    end
  end
end
