-- Quest graph of an instance access chain: reads quests, items, level, standing and boss kills of the character
-- (every call guarded, a secret or missing value stays nil = "unknown") and feeds QuestGraphLogic. Ignored steps
-- are stored per character in ns.charDB.questGraphIgnore[slug][stepId] = true. Every entry point takes the instance
-- slug or the instance table.
-- Message FG_QUESTGRAPH_CHANGED (throttled) when quests, bag, level or reputation change.
local _, ns = ...

local QG = {}
ns.QuestGraph = QG

local Logic = ns.QuestGraphLogic
local THROTTLE = 0.5

-- The value, or nil for a secret / unreadable one.
local function safe(v)
  if v == nil then
    return nil
  end
  local secret = rawget(_G, "issecretvalue")
  if type(secret) == "function" then
    local ok, hidden = pcall(secret, v)
    if not ok or hidden then
      return nil
    end
  end
  local access = rawget(_G, "canaccessvalue")
  if type(access) == "function" then
    local ok, allowed = pcall(access, v)
    if not ok or allowed == false then
      return nil
    end
  end
  return v
end

local function call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, v = pcall(fn, ...)
  if not ok then
    return nil
  end
  return safe(v)
end

local function questDone(id)
  local c = rawget(_G, "C_QuestLog")
  local v = call(type(c) == "table" and c.IsQuestFlaggedCompleted or rawget(_G, "IsQuestFlaggedCompleted"), id)
  if type(v) == "boolean" then
    return v
  end
  return nil
end

local function questInLog(id)
  local c = rawget(_G, "C_QuestLog")
  if type(c) == "table" then
    local on = call(c.IsOnQuest, id)
    if type(on) == "boolean" then
      return on
    end
    return type(call(c.GetLogIndexForQuestID, id)) == "number"
  end
  return false
end

local function itemCount(id)
  local c = rawget(_G, "C_Item")
  local n = call(type(c) == "table" and c.GetItemCount or rawget(_G, "GetItemCount"), id, true)
  return type(n) == "number" and n or nil
end

local function standing(id)
  local c = rawget(_G, "C_Reputation")
  if type(c) == "table" and type(c.GetFactionDataByID) == "function" then
    local ok, data = pcall(c.GetFactionDataByID, id)
    local v = ok and type(data) == "table" and safe(data.reaction) or nil
    if type(v) == "number" then
      return v
    end
  end
  return nil
end

-- GetFactionInfoByID returns the standing id as its third value.
local function standingLegacy(id)
  local fn = rawget(_G, "GetFactionInfoByID")
  if type(fn) ~= "function" then
    return nil
  end
  local ok, _, _, v = pcall(fn, id)
  v = ok and safe(v) or nil
  return type(v) == "number" and v or nil
end

local function side()
  local fn = rawget(_G, "UnitFactionGroup")
  local group = call(fn, "player")
  if group == "Alliance" then
    return "A"
  elseif group == "Horde" then
    return "H"
  end
  return nil
end

-- The slug and the instance table of a key (slug or instance table); the table is nil without instance data.
local function resolve(key)
  local R = ns.RefLogic
  if type(key) == "table" then
    return R.InstanceSlug(key), key
  elseif type(key) == "string" and key ~= "" then
    return key, R.FindInstance(key)
  end
  return nil, nil
end
QG.Resolve = resolve

local function ignoreStore(instanceKey, create)
  local db = ns.charDB
  if type(db) ~= "table" then
    return nil
  end
  if type(db.questGraphIgnore) ~= "table" then
    if not create then
      return nil
    end
    db.questGraphIgnore = {}
  end
  local t = db.questGraphIgnore[instanceKey]
  if type(t) ~= "table" and create then
    t = {}
    db.questGraphIgnore[instanceKey] = t
  end
  return type(t) == "table" and t or nil
end

local function kills(instanceId)
  local set, known = {}, false
  local BP, PL = ns.BossProgress, ns.PinLogic
  if BP and PL and type(PL.BossList) == "function" and BP.IsDefeated then
    local ok, list = pcall(PL.BossList, instanceId)
    if ok and type(list) == "table" and #list > 0 then
      known = true
      for _, b in ipairs(list) do
        if b.npc and BP.IsDefeated(instanceId, b.idx) then
          set[b.npc] = true
        end
      end
    end
  end
  return set, known
end

-- The check environment of the current character for these steps.
local function environment(slug, inst, steps)
  local env = { quests = {}, log = {}, items = {}, standing = {}, ignored = {}, kills = {} }
  env.kills, env.killsKnown = kills(inst and inst.id)
  env.level = (function()
    local n = call(rawget(_G, "UnitLevel"), "player")
    return type(n) == "number" and n or nil
  end)()
  for _, s in ipairs(steps) do
    if s.quest then
      env.quests[s.quest] = questDone(s.quest)
      if questInLog(s.quest) then
        env.log[s.quest] = true
      end
    end
    if s.item then
      env.items[s.item] = itemCount(s.item)
    end
    if s.faction and env.standing[s.faction] == nil then
      env.standing[s.faction] = standing(s.faction) or standingLegacy(s.faction)
    end
  end
  local ign = ignoreStore(slug, false)
  for id, v in pairs(ign or {}) do
    env.ignored[id] = v == true
  end
  return env
end

-- Steps of every quest of the instance and of the chains around them (see QuestGraphLogic.QuestSteps) joined with
-- the access steps (QuestGraphLogic.WithAccess), the quests of the access steps marked.
function QG.QuestSteps(key)
  local slug, inst = resolve(key)
  if not (slug and inst) then
    return {}
  end
  local access = {}
  local AL = ns.AccessLogic
  local chain = AL and type(AL.Steps) == "function" and AL.Steps(slug) or {}
  for _, s in ipairs(chain) do
    if s.quest then
      access[s.quest] = true
    end
  end
  return Logic.WithAccess(Logic.QuestSteps(inst, { byId = ns.QuestChainLogic.Index(inst), access = access }), chain)
end

-- opts.showOtherSide keeps steps of the other faction, opts.mode "quests" builds the graph of all quests of the
-- instance instead of its access steps (opts.faction "A", "H" or nil for both sides). Returns { graph, layout, states, next, progress } or nil when the data has
-- no steps for the instance.
function QG.Build(key, opts)
  local AL = ns.AccessLogic
  local slug, inst = resolve(key)
  opts = opts or {}
  local steps
  if opts.mode == "quests" then
    steps = QG.QuestSteps(key)
  else
    steps = slug and AL and type(AL.Steps) == "function" and AL.Steps(slug) or nil
  end
  if type(steps) ~= "table" or #steps == 0 then
    return nil
  end
  local graph
  if opts.mode == "quests" then
    -- The tree of all quests follows the faction switch of the page: one side, or both (nil).
    graph = Logic.Graph(steps, { side = opts.faction, showOtherSide = opts.faction == nil })
  else
    graph = Logic.Graph(steps, { side = side(), showOtherSide = opts.showOtherSide })
  end
  local states = Logic.States(graph, environment(slug, inst, steps))
  return {
    graph = graph,
    layout = (opts.mode == "quests" and Logic.TreeLayout or Logic.Layout)(graph, opts.layout),
    states = states,
    next = Logic.NextSteps(graph, states),
    progress = Logic.Progress(graph, states),
  }
end

function QG.SetIgnored(key, stepId, flag)
  local slug = resolve(key)
  if type(stepId) ~= "string" or not slug then
    return
  end
  local t = ignoreStore(slug, flag == true)
  if not t then
    return
  end
  t[stepId] = flag == true and true or nil
  ns.Emit("FG_QUESTGRAPH_CHANGED")
end

local function changed()
  ns.Debounce("questgraph", THROTTLE, function()
    ns.Emit("FG_QUESTGRAPH_CHANGED")
  end)
end

for _, event in ipairs({
  "QUEST_TURNED_IN",
  "QUEST_ACCEPTED",
  "QUEST_REMOVED",
  "BAG_UPDATE_DELAYED",
  "PLAYER_LEVEL_UP",
  "UPDATE_FACTION",
}) do
  ns.On(event, changed)
end
ns.On("FG_BOSS_PROGRESS", changed)
