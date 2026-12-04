-- Access to the recipe database of the load-on-demand add-on "Forever Guides: Rezepte". The add-on
-- fills ns.RecipeData[slug] (docs/REZEPT-FORMAT.md); this module loads it when first asked and tells
-- apart "add-on missing or off" from "no recipes for this profession". The table of the add-on is
-- ns.RecipeData itself, so the module lives under another name.
local _, ns = ...

local D = {}
ns.RecipeAccess = D

D.ADDON = "ForeverGuides_Recipes"
D.STATUS = { ok = "ok", missing = "missing", noData = "noData" }

ns.AddLocale("enUS", {
  ["recipes.missing"] = "Recipe data missing or switched off",
  ["recipes.noData"] = "No recipes for this profession.",
})
ns.AddLocale("deDE", {
  ["recipes.missing"] = "Rezeptdaten fehlen oder sind ausgeschaltet",
  ["recipes.noData"] = "Keine Rezepte für diesen Beruf.",
})

local attempted, loaded = false, false
-- Valid entries per slug, cut once from the data table.
local cache = {}

local function entry(slug)
  local all = rawget(ns, "RecipeData")
  local data = type(all) == "table" and type(slug) == "string" and all[slug] or nil
  if type(data) == "table" and type(data.list) == "table" then
    return data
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
  if loaded then
    ns.Emit("FG_RECIPE_DATA_LOADED")
  end
  return loaded
end

-- Returns data, valid list, "ok" for a profession with recipes, else nil plus "missing" (add-on not
-- loadable) or "noData" (add-on there, no entry for the slug).
function D.Get(slug)
  local data = entry(slug)
  if not data then
    if not load() then
      return nil, nil, D.STATUS.missing
    end
    data = entry(slug)
    if not data then
      return nil, nil, D.STATUS.noData
    end
  end
  local cached = cache[slug]
  if not cached or cached.data ~= data then
    cached = { data = data, list = ns.RecipeLogic.Clean(data.list) }
    cache[slug] = cached
  end
  return data, cached.list, D.STATUS.ok
end

-- Which recipes make an item, over every profession with data: the reverse index is built on the first
-- question and kept until Reset. Returns the entries { slug, recipe, data } in click order (see
-- RecipeLogic.PickProducers), nil when no recipe makes the item.
local producers
function D.Producers(itemId, slug, skipSpell)
  if not producers then
    local sources = {}
    for _, s in ipairs(ns.ProfessionRouteLogic.SLUGS) do
      local data, list = D.Get(s)
      if data then
        sources[#sources + 1] = { slug = s, data = data, list = list }
      end
    end
    producers = ns.RecipeLogic.IndexProducers(sources)
  end
  return ns.RecipeLogic.PickProducers(producers[itemId], slug, skipSpell)
end

-- Like Producers, but only over the professions whose data is already loaded: it never loads the add-on
-- and the index is rebuilt when another profession shows up. Returns the entries or nil.
local seen, seenCount
function D.LoadedProducers(itemId)
  local count = 0
  for _, s in ipairs(ns.ProfessionRouteLogic.SLUGS) do
    count = count + (entry(s) and 1 or 0)
  end
  if count == 0 then
    return nil
  end
  if not seen or seenCount ~= count then
    local sources = {}
    for _, s in ipairs(ns.ProfessionRouteLogic.SLUGS) do
      local data, list
      if entry(s) then
        data, list = D.Get(s)
      end
      if data then
        sources[#sources + 1] = { slug = s, data = data, list = list }
      end
    end
    seen, seenCount = ns.RecipeLogic.IndexProducers(sources), count
  end
  return ns.RecipeLogic.PickProducers(seen[itemId])
end

-- Which recipe a pattern item (plan, pattern, recipe, formula) teaches, over the professions whose data is
-- already loaded (it never loads the add-on). One pattern may teach several recipes: the first one in
-- profession order and list order counts, so the answer is stable. Returns { slug, recipe }, nil without one.
local patterns, patternSlugs
function D.ByPattern(itemId)
  local count = 0
  for _, s in ipairs(ns.ProfessionRouteLogic.SLUGS) do
    count = count + (entry(s) and 1 or 0)
  end
  if count == 0 then
    return nil
  end
  if not patterns or patternSlugs ~= count then
    patterns, patternSlugs = {}, count
    for _, s in ipairs(ns.ProfessionRouteLogic.SLUGS) do
      local data, list
      if entry(s) then
        data, list = D.Get(s)
      end
      for _, r in ipairs(data and list or {}) do
        for _, id in ipairs(type(r.pat) == "table" and r.pat or {}) do
          if type(id) == "number" and not patterns[id] then
            patterns[id] = { slug = s, recipe = r }
          end
        end
      end
    end
  end
  return patterns[itemId]
end

-- The hint text for a status other than "ok".
function D.Hint(status)
  return ns.L[status == D.STATUS.missing and "recipes.missing" or "recipes.noData"]
end

-- Forgets the load attempt and the cut lists (tests).
function D.Reset()
  attempted, loaded = false, false
  cache = {}
  producers = nil
  seen, seenCount = nil, nil
  patterns, patternSlugs = nil, nil
end

-- Opening the auction house loads the data out of combat, so the recipe tooltips are ready by the time the
-- player hovers a pattern. One attempt per session like every other load.
ns.On("AUCTION_HOUSE_SHOW", function()
  if not (type(InCombatLockdown) == "function" and InCombatLockdown() == true) then
    load()
  end
end)

-- The crafting block of item tooltips needs the data without a profession page or auction house visit, so it is
-- loaded a few seconds after login (out of combat, one attempt) and when the block is switched on later.
local LOGIN_DELAY = 5

local function inCombat()
  return type(InCombatLockdown) == "function" and InCombatLockdown() == true
end

local waitingForRegen = false
local function loadForTooltip()
  local tip = ns.InventoryTooltip
  if not (tip and tip.CraftEnabled and tip.CraftEnabled()) then
    return
  end
  if inCombat() then
    waitingForRegen = true
    return
  end
  load()
end

ns.On("PLAYER_LOGIN", function()
  if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
    C_Timer.After(LOGIN_DELAY, loadForTooltip)
  end
end)

ns.On("PLAYER_REGEN_ENABLED", function()
  if waitingForRegen then
    waitingForRegen = false
    loadForTooltip()
  end
end)

ns.On("FG_SETTING_CHANGED", function(_, path)
  if path == "settings.priceDb.craftTip" or path == "settings.priceDb" then
    loadForTooltip()
  end
end)

-- The package banner switched the add-on on: ask again, the old "missing" answer is out of date.
ns.On("FG_PACKAGE_CHANGED", function(_, name)
  if name == D.ADDON then
    D.Reset()
  end
end)
