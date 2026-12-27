-- Link of gear sets to the talent groups (1 primary, 2 secondary): the link is stored on the set
-- (set.spec, Modules/GearProfileLogic.lua). Two directions, each behind its own setting of the gear bars:
-- a linked set put on by a click also switches the talent group (BeforeApply, called by GearSets.Apply inside
-- the click, the switch needs the hardware event), and a changed talent group puts on the linked set (waits
-- for the end of a fight). The client has no single known setter for the group, so the known names are tried
-- in turn; without one the click only shows a hint and the other direction keeps working.
-- API (ns.GearSpec): Count(), Setter(), Switch(group), BeforeApply(set), Probe().
local _, ns = ...
local GB, GSW, P, TA = ns.GearBarLogic, ns.GearSwap, ns.GearProfileLogic, ns.TalentActive

local GS = {}
ns.GearSpec = GS

local EXPECT_SECONDS = 30

ns.AddLocale("enUS", {
  ["gearspec.combat"] = "The talent group cannot change in a fight.",
  ["gearspec.manual"] = "Change the talent group in the talent window.",
  ["gearspec.probe.head"] = "Talent group probe:",
})
ns.AddLocale("deDE", {
  ["gearspec.combat"] = "Die Skillung lässt sich im Kampf nicht wechseln.",
  ["gearspec.manual"] = "Skillung im Talentfenster wechseln.",
  ["gearspec.probe.head"] = "Prüfung der Talentgruppen:",
})

local COUNTERS = {
  { "C_SpecializationInfo", "GetNumSpecGroups" },
  { nil, "GetNumSpecGroups" },
  { nil, "GetNumTalentGroups" },
}
local GETTERS = {
  { "C_SpecializationInfo", "GetActiveSpecGroup" },
  { nil, "GetActiveSpecGroup" },
  { nil, "GetActiveTalentGroup" },
}
local SETTERS = {
  { "C_SpecializationInfo", "SetActiveSpecGroup" },
  { nil, "SetActiveSpecGroup" },
  { nil, "SetActiveTalentGroup" },
}

local function label(source)
  return (source[1] and (source[1] .. ".") or "") .. source[2]
end

local function find(source)
  local owner = _G
  if source[1] then
    owner = rawget(_G, source[1])
  end
  local fn = type(owner) == "table" and rawget(owner, source[2]) or nil
  return type(fn) == "function" and fn or nil
end

local function readable(value)
  local guard = rawget(_G, "issecretvalue")
  if type(guard) ~= "function" then
    return true
  end
  local ok, secret = pcall(guard, value)
  return ok and not secret
end

-- Number of talent groups of the character, nil when the client does not tell (then a second one is assumed).
function GS.Count()
  for _, source in ipairs(COUNTERS) do
    local fn = find(source)
    if fn then
      local ok, value = pcall(fn)
      if ok and readable(value) and type(value) == "number" and value >= 1 then
        return value
      end
    end
  end
  return nil
end

-- The function that switches the talent group and its name, nil when the client has none.
function GS.Setter()
  for _, source in ipairs(SETTERS) do
    local fn = find(source)
    if fn then
      return fn, label(source)
    end
  end
  return nil
end

-- Switches to `group`. Returns true, or false and "combat", "nosetter", "blocked".
function GS.Switch(group)
  if ns.InCombat() then
    return false, "combat"
  end
  local fn = GS.Setter()
  if not fn then
    return false, "nosetter"
  end
  if not pcall(fn, group) then
    return false, "blocked"
  end
  return true
end

local function cfg()
  return GB.Clean(ns.db and ns.db.settings and ns.db.settings.gearBar)
end

local function now()
  local fn = rawget(_G, "GetTime")
  return type(fn) == "function" and fn() or 0
end

-- The group a click switched to: its change event must not put the set on a second time.
local expect, expectUntil
local lastGroup, queued

-- Called by GearSets.Apply before a set goes on (inside the click).
function GS.BeforeApply(set)
  local group = set and set.spec
  if not group or not cfg().setSwitchSpec or group == TA.Group() then
    return
  end
  local count = GS.Count()
  if count and count < 2 then
    return
  end
  local ok, reason = GS.Switch(group)
  if ok then
    expect, expectUntil = group, now() + EXPECT_SECONDS
  else
    ns.Notify(ns.L[reason == "combat" and "gearspec.combat" or "gearspec.manual"], "info")
  end
end

local function putOn(group)
  local set = P.ForGroup(ns.GearSets.List(), group)
  if set and not P.IsActive(set, GSW.Equipped()) then
    ns.GearSets.Apply(set.id, { noSpec = true })
  end
end

local function changed()
  local group = TA.Group()
  if group == lastGroup then
    return
  end
  lastGroup = group
  if expect == group and now() <= expectUntil then
    expect = nil
    return
  end
  expect = nil
  if not cfg().specSwitchSet then
    return
  end
  if ns.InCombat() then
    queued = true
    return
  end
  putOn(group)
end

ns.On("PLAYER_ENTERING_WORLD", function()
  lastGroup = lastGroup or TA.Group()
end)
ns.On("ACTIVE_TALENT_GROUP_CHANGED", function()
  ns.Debounce("gearspec", 0.3, changed)
end)
ns.On("PLAYER_SPECIALIZATION_CHANGED", function(unit)
  if unit == nil or unit == "player" then
    ns.Debounce("gearspec", 0.3, changed)
  end
end)
ns.On("PLAYER_REGEN_ENABLED", function()
  if queued then
    queued = nil
    if cfg().specSwitchSet then
      putOn(TA.Group())
    end
  end
end)

-- /fg gearset spec: which calls the client has and what they answer.
function GS.Probe()
  ns.Notify(ns.L["gearspec.probe.head"], "info")
  for _, list in ipairs({ COUNTERS, GETTERS, SETTERS }) do
    for _, source in ipairs(list) do
      local fn = find(source)
      local text = "missing"
      if fn and list == SETTERS then
        text = "present"
      elseif fn then
        local ok, value = pcall(fn)
        text = not ok and "error" or readable(value) and tostring(value) or "secret"
      end
      ns.Notify(label(source) .. ": " .. text, "info")
    end
  end
  ns.Notify("TalentActive.Group = " .. TA.Group(), "info")
end
