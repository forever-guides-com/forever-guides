-- Access to the profession route data of the load-on-demand add-on "Forever Guides: Professions".
-- The add-on fills ns.ProfessionData[slug] (docs/BERUFSROUTE-FORMAT.md); this module loads it when
-- first asked and tells apart "add-on missing" from "no route for this profession".
local _, ns = ...

local D = {}
ns.ProfessionRouteData = D

D.ADDON = "ForeverGuides_Professions"
D.STATUS = { ok = "ok", missing = "missing", noRoute = "noRoute" }

ns.AddLocale("enUS", {
  ["profdata.missing"] = "Data addon missing: install Forever Guides: Professions.",
  ["profdata.noRoute"] = "No route for this profession.",
})
ns.AddLocale("deDE", {
  ["profdata.missing"] = "Datenaddon fehlt: Forever Guides: Berufsdaten installieren.",
  ["profdata.noRoute"] = "Keine Route für diesen Beruf.",
})

local attempted, loaded = false, false

-- Set by the shopping list module: the route options that are switched on, { [key] = true }.
D.Flags = function()
  return {}
end

-- The resolved copy of a route is kept per raw route and flag set, so the steps stay the same tables.
local resolved = setmetatable({}, { __mode = "k" })

local function flagKey(flags)
  local keys = {}
  for k, v in pairs(flags) do
    if v == true then
      keys[#keys + 1] = k
    end
  end
  table.sort(keys)
  return table.concat(keys, ",")
end

local function route(slug)
  local all = rawget(ns, "ProfessionData")
  local data = type(all) == "table" and type(slug) == "string" and all[slug] or nil
  if type(data) == "table" and type(data.steps) == "table" then
    local flags = D.Flags()
    local key = flagKey(flags)
    local hit = resolved[data]
    if not hit or hit.key ~= key then
      hit = { key = key, data = ns.ProfessionRouteLogic.Resolve(data, flags) }
      resolved[data] = hit
    end
    return hit.data
  end
end

-- One load attempt per session: a missing add-on does not become present without a reload.
local function load()
  if loaded then
    return true
  end
  if attempted then
    return false
  end
  attempted = true
  loaded = ns.LoadPackage(D.ADDON) == true
  return loaded
end

-- Returns data, "ok" for a profession with a route, else nil plus "missing" (add-on not loadable)
-- or "noRoute" (add-on there, no entry for the slug).
function D.Get(slug)
  local data = route(slug)
  if data then
    return data, D.STATUS.ok
  end
  if not load() then
    return nil, D.STATUS.missing
  end
  data = route(slug)
  if data then
    return data, D.STATUS.ok
  end
  return nil, D.STATUS.noRoute
end

-- Alternative levelling blocks of a loaded route, an empty table without any. They never feed totals.
function D.Alternatives(slug)
  local data = route(slug)
  return data and type(data.alternatives) == "table" and data.alternatives or {}
end

-- The hint text for a status other than "ok".
function D.Hint(status)
  return ns.L[status == D.STATUS.missing and "profdata.missing" or "profdata.noRoute"]
end

-- Forgets the load attempt (tests).
function D.Reset()
  attempted, loaded = false, false
end

-- The package banner switched the add-on on: ask again, the old "missing" answer is out of date.
ns.On("FG_PACKAGE_CHANGED", function(_, name)
  if name == D.ADDON then
    D.Reset()
  end
end)
