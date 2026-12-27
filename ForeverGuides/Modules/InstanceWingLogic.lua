-- Wing detection of the instance progress window as pure logic: dungeons that share one instance id between
-- several wings (Data.Instances entries with the same id, e.g. Dire Maul, Scarlet Monastery) are told apart by
-- the zone text and by the creatures seen. The client gives no position inside instances, so these are the only
-- signals. A wing is the index of its entry among the entries of the id, the order of WL.BossInfo.
local _, ns = ...

local W = {}
ns.InstanceWingLogic = W

-- Zone texts of a wing beyond its own name suffix ("Armory" of "Scarlet Monastery - Armory"). Keyed by instance
-- id, then by the English suffix of the wing name. A phrase matches when the zone text contains it.
-- Texts are the WMO area names of the game data (enUS, deDE).
W.ZONES = {
  [189] = {
    Armory = {
      "hall of champions",
      "halle der helden",
      "footman's armory",
      "waffenkammer des fußsoldaten",
      "training grounds",
      "ausbildungsgelände",
      "crusader's armory",
      "waffenkammer der kreuzzügler",
      "the grand vestibule",
      "das große vestibül",
    },
    Cathedral = { "crusader's chapel", "kapelle des kreuzfahrers", "chapel gardens", "kapellengarten" },
    Graveyard = {
      "chamber of atonement",
      "kammer der buße",
      "honor's tomb",
      "ehrengrabmal",
      "forlorn cloister",
      "unglückseliger kreuzgang",
    },
    Library = {
      "gallery of treasures",
      "galerie der schätze",
      "athenaeum",
      "huntsman's cloister",
      "kreuzgang des jägers",
    },
  },
  [229] = {
    ["Lower Blackrock Spire"] = {
      "hordemar city",
      "skitterweb tunnels",
      "listspinnertunnel",
      "tazz'alor",
      "halycon's lair",
      "halycons hort",
      "mok'doom",
      "spire throne",
      "spitzenthron",
    },
    ["Upper Blackrock Spire"] = {
      "dragonspire hall",
      "drachenspitzhalle",
      "the furnace",
      "der schmelzofen",
      "blackrock stadium",
      "schwarzfelsstadion",
      "the rookery",
      "die brutstätte",
      "hall of blackhand",
      "schwarzfausthalle",
    },
  },
  [429] = {
    East = {
      "dire maul - east",
      "düsterbruch - ost",
      "warpwood quarter",
      "wucherborkenviertel",
      "the hidden reach",
      "der versteckte zugang",
      "the shrine of eldretharr",
      "der schrein von eldretharr",
      "the conservatory",
      "das konservatorium",
    },
    North = {
      "dire maul - north",
      "düsterbruch - nord",
      "gordok's seat",
      "gordoks sitz",
      "halls of destruction",
      "hallen der zerstörung",
    },
    West = {
      "dire maul - west",
      "düsterbruch - west",
      "capital gardens",
      "hauptstadtgärten",
      "court of the highborne",
      "hof der hochgeborenen",
      "prison of immol'thar",
      "das gefängnis von immol'thar",
      "the athenaeum",
      "das athenaeum",
    },
  },
}

-- Creatures that belong to one wing and are not a boss of the data. Keyed by instance id, then by wing suffix.
-- Bosses come from Data.Instances itself.
W.NPCS = {
  [189] = { Graveyard = { 6488, 6489, 6490 } },
  [429] = { East = { 11467 } },
}

local function secret(value)
  local fn = rawget(_G, "issecretvalue")
  return type(fn) == "function" and fn(value) == true
end

local function norm(text)
  if type(text) ~= "string" or secret(text) then
    return nil
  end
  text = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
  return text ~= "" and text or nil
end

local function suffix(name)
  return type(name) == "string" and (name:match("%s%-%s(.+)$") or name) or nil
end

-- The wings of an instance id: { { index, key, en, de, inst } }, empty for an id without wings.
function W.List(instanceId)
  local out = {}
  for _, inst in ipairs(ns.Data.Instances or {}) do
    if inst.id == instanceId then
      local n = inst.n or {}
      out[#out + 1] = { index = #out + 1, key = suffix(n.en), en = suffix(n.en), de = suffix(n.de), inst = inst }
    end
  end
  return #out > 1 and out or {}
end

-- Wing index of a zone text (subzone, minimap zone or instance name), nil when none or more than one wing fits.
function W.FromText(instanceId, text)
  text = norm(text)
  if not text then
    return nil
  end
  local found
  for _, wing in ipairs(W.List(instanceId)) do
    local hit = norm(wing.en) == text or norm(wing.de) == text
    for _, phrase in ipairs((W.ZONES[instanceId] or {})[wing.key] or {}) do
      hit = hit or text:find(phrase, 1, true) ~= nil
    end
    if hit then
      if found then
        return nil
      end
      found = wing.index
    end
  end
  return found
end

-- Wing index of a creature: the boss of one wing or a creature of the NPCS table.
function W.FromNpc(instanceId, npc)
  if type(npc) ~= "number" or secret(npc) then
    return nil
  end
  for _, wing in ipairs(W.List(instanceId)) do
    for _, b in ipairs(wing.inst.bo or {}) do
      if b.npc == npc then
        return wing.index
      end
    end
    for _, id in ipairs((W.NPCS[instanceId] or {})[wing.key] or {}) do
      if id == npc then
        return wing.index
      end
    end
  end
  return nil
end

-- The wing the window follows: the manual choice, else the detected one, nil when unknown.
function W.Active(run)
  return type(run) == "table" and (run.wingManual or run.wing) or nil
end

-- Remembers a detected wing on the run. True when it changed.
function W.Detect(run, index, source)
  if type(run) ~= "table" or type(index) ~= "number" or run.wing == index then
    return false
  end
  run.wing, run.wingSource = index, source
  return true
end

-- Manual choice, nil returns to the detection. True when it changed.
function W.Choose(run, index)
  if type(run) ~= "table" or run.wingManual == index then
    return false
  end
  run.wingManual = index
  return true
end

-- Wing index of a word typed by the user: a number, the wing suffix in English or German, or "auto" (false).
function W.Parse(instanceId, word)
  word = norm(word)
  if not word then
    return nil
  end
  if word == "auto" then
    return false
  end
  local list = W.List(instanceId)
  local n = tonumber(word)
  if n and list[n] then
    return n
  end
  for _, wing in ipairs(list) do
    if norm(wing.en) == word or norm(wing.de) == word then
      return wing.index
    end
  end
end
