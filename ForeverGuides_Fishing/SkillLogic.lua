-- The fishing skill ladder: where the player stands and what the next rank needs. Pure, the skill and the
-- character level come in. The thresholds come from the profession route data when that add-on is loaded,
-- else from the table below (the same values).
local _, fish = ...
if not fish.FG then
  return
end

local L = {}
fish.SkillLogic = L

-- cap = the skill limit while the rank is the current one; minSkill and minLevel are what learning the rank
-- needs. kind is how it is learned: from a trainer, from a book or by a quest.
L.RANKS = {
  { rank = "apprentice", cap = 75 },
  { rank = "journeyman", cap = 150, minSkill = 50, minLevel = 10, kind = "trainer" },
  { rank = "expert", cap = 225, minSkill = 125, minLevel = 20, kind = "book" },
  { rank = "artisan", cap = 300, minSkill = 225, minLevel = 35, kind = "quest" },
}

-- The route data names the ranks but not how they are learned.
local KIND = { journeyman = "trainer", expert = "book", artisan = "quest" }

-- The ladder: the route data when it is there and usable, else the built-in table.
local function ladder()
  local all = rawget(fish.FG, "ProfessionData")
  local route = type(all) == "table" and all.fishing or nil
  if type(route) ~= "table" or type(route.ranks) ~= "table" then
    return L.RANKS
  end
  local out = {}
  for _, entry in ipairs(route.ranks) do
    if type(entry) == "table" and type(entry.rank) == "string" and type(entry.max) == "number" then
      out[#out + 1] = {
        rank = entry.rank,
        cap = entry.max,
        minSkill = entry.minSkill,
        minLevel = entry.minLevel,
        kind = KIND[entry.rank],
        trainers = entry.trainers,
      }
    end
  end
  return #out > 0 and out or L.RANKS
end

-- The step the player is on and the next one. rank, max: the skill and its limit as the game tells them;
-- level: the character level (optional).
-- Returns nil without a skill, else { current, cap, capped, next, kind, nextCap, minSkill, minLevel, trainers,
-- skillReady, levelReady, ready }. The fields from next on are missing on the last step. capped: the skill sits
-- on its limit.
function L.Next(rank, max, level)
  if type(rank) ~= "number" then
    return nil
  end
  local steps = ladder()
  local at = #steps
  -- The current step is the first one whose cap holds the limit of the game (the skill when it reports none).
  local limit = type(max) == "number" and max > 0 and max or rank
  for i, step in ipairs(steps) do
    if step.cap >= limit then
      at = i
      break
    end
  end
  local out = { current = steps[at].rank, cap = steps[at].cap, capped = rank >= steps[at].cap }
  local nxt = steps[at + 1]
  if not nxt then
    return out
  end
  out.next, out.kind, out.nextCap = nxt.rank, nxt.kind, nxt.cap
  out.minSkill, out.minLevel, out.trainers = nxt.minSkill, nxt.minLevel, nxt.trainers
  out.skillReady = rank >= (nxt.minSkill or 0)
  out.levelReady = type(level) ~= "number" or level >= (nxt.minLevel or 0)
  out.ready = out.skillReady and out.levelReady
  return out
end
