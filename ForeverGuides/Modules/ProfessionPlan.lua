-- Game side of the dynamic profession plan: fills the input of ProfessionPlanLogic from the recipe data,
-- the price database (fresh data only), the vendor data, the known recipes, the inventory and the
-- legacy talent rank, and caches the result. The calculator itself is Modules/ProfessionPlanLogic.lua.
--
-- ns.charDB.profPlan = { rank, at }   -- last legacy rank of "Working Overtime", used when it cannot be read
local _, ns = ...
local R = ns.ProfessionRouteLogic
local S = ns.ProfessionShop
local PPL = ns.ProfessionPlanLogic

local PP = {}
ns.ProfessionPlan = PP

-- Plan range and cost assumptions.
local DEFAULT_TO = 300
local TRAINER_ESTIMATE = 10000
local BONUS_PER_RANK = 0.04
local LEGACY_NODE = 110290
local READ_INTERVAL = 30
local MAX_CACHE = 24

-- The vendor of this item only shows up for players that hold the given quest item.
local VENDOR_NEEDS = { [11278] = 13544 }

local GATHERING = { mining = true, herbalism = true, skinning = true, fishing = true }

local scratch = {}

local function priceDb(name, ...)
  local db = ns.PriceDb
  if type(db) ~= "table" or type(db[name]) ~= "function" then
    return nil
  end
  local ok, value = pcall(db[name], ...)
  return ok and value or nil
end

-- Legacy rank ---------------------------------------------------------------------------------------

local function store()
  local cdb = ns.charDB
  if type(cdb) ~= "table" then
    return scratch
  end
  if type(cdb.profPlan) ~= "table" then
    cdb.profPlan = {}
  end
  return cdb.profPlan
end

local function clock()
  local get = rawget(_G, "GetTime")
  return type(get) == "function" and get() or nil
end

local lastRead

-- Rank (0..5) of "Working Overtime": read when the client allows it (not in combat), else the stored
-- value of this character, else 0. Second result: "live", "stored" or "none".
function PP.LegacyRank()
  local t = clock()
  local rec = store()
  if t and lastRead and t - lastRead < READ_INTERVAL and type(rec.rank) == "number" then
    return rec.rank, "live"
  end
  local lr = ns.LegacyRead
  local ok, state = pcall(function()
    return lr and lr.read()
  end)
  local node = ok and type(state) == "table" and state.nodes and state.nodes[LEGACY_NODE] or nil
  local rank = node and tonumber(node.rank)
  if rank then
    rec.rank = math.max(0, math.min(5, math.floor(rank)))
    rec.at = ns.U and ns.U.now and ns.U.now() or 0
    lastRead = t
    return rec.rank, "live"
  end
  if type(rec.rank) == "number" then
    return rec.rank, "stored"
  end
  return 0, "none"
end

-- Prices --------------------------------------------------------------------------------------------

local function serverNow()
  local get = rawget(_G, "GetServerTime")
  local ok, t = pcall(get or ns.U.now)
  return ok and type(t) == "number" and t or 0
end

-- The own house first, then the neutral ones, each with the time of its last full scan (0 without
-- one, then PriceDbLogic.FRESH_NO_SCAN applies): { own = { house, at }, neutral = { { house, at } } }.
local function scans()
  local out = { neutral = {} }
  local own = priceDb("OwnHouse")
  if own then
    local last = priceDb("LastScan", own)
    out.own = { house = own, at = last and last.at or 0 }
  end
  for _, key in ipairs(priceDb("NeutralHouses") or {}) do
    local l = priceDb("LastScan", key)
    out.neutral[#out.neutral + 1] = { house = key, at = l and l.at or 0 }
  end
  return out
end

-- Own house first, then the neutral ones. The freshness rule is PriceDbLogic.FreshPrice, so a search
-- after the scan counts and data older than the scan does not.
local function auctionPrice(sc, item, median)
  local PL, t = ns.PriceDbLogic, serverNow()
  local houses = {}
  if sc.own then
    houses[1] = sc.own
  end
  for _, h in ipairs(sc.neutral) do
    houses[#houses + 1] = h
  end
  for _, h in ipairs(houses) do
    local p = PL.FreshPrice(priceDb("Get", item, h.house), h.at, t, median)
    if p then
      return p
    end
  end
end

-- Lowest price per piece under the same freshness rule, nil when stale.
function PP.FreshMin(item)
  return auctionPrice(scans(), item, false)
end

-- Cheapest vendor price per single item for the player's faction, from offers without a condition and
-- without limited stock: a limited offer (a few pieces per restock) is no price one can craft from.
local function vendorPrice(item, noLoad)
  local vs, vl = ns.VendorSource, ns.VendorLogic
  if not (vs and vl) then
    return nil
  end
  local ok, sellers = pcall(vs.Sellers, item, not noLoad)
  if not ok then
    return nil
  end
  local best
  for _, seller in ipairs(sellers) do
    local o = seller.offer
    if o and not vl.Restricted(o.flags) and not vl.Limited(o.flags) and (o.price or 0) > 0 then
      local unit = o.price / math.max(1, o.count or 1)
      if not best or unit < best then
        best = unit
      end
    end
  end
  return best
end

local function extrasOf(spell)
  local ex = rawget(ns, "RecipeExtras")
  return type(ex) == "table" and type(ex.spells) == "table" and ex.spells[spell] or nil
end

local function yieldOf(spell)
  local e = extrasOf(spell)
  return e and tonumber(e.y) or 1
end

-- Pieces one craft of the recipe makes.
PP.Yield = yieldOf

-- Price functions of the recipe profit (RecipeProfitLogic): the same rules as the route (fresh prices,
-- own house first, the cheaper of auction and vendor), plus the age of the entry that was used. The
-- snapshot of the scans is taken once per call, so build a new env after prices changed.
function PP.ProfitEnv()
  local sc = scans()
  local memo = {}
  -- The vendor data is a load-on-demand package: not loaded in combat.
  local combat = type(InCombatLockdown) == "function" and InCombatLockdown() == true
  local function priced(item, median)
    local key = median and item or -item
    local hit = memo[key]
    if hit == nil then
      local unit = auctionPrice(sc, item, median)
      if unit then
        local info = S.PriceInfo(item)
        hit = { unit, info and info.age, info and info.old == true }
      else
        hit = false
      end
      memo[key] = hit
    end
    if hit then
      return hit[1], hit[2], hit[3]
    end
  end
  return {
    price = function(item)
      return priced(item, true)
    end,
    sellPrice = function(item)
      return priced(item, false)
    end,
    vendorPrice = function(item)
      return vendorPrice(item, combat)
    end,
    yieldOf = yieldOf,
    vendorSellOf = PP.VendorSell,
  }
end

-- Vendor sell value of one craft in copper: the extras (per item times yield), else the client item info.
local function sellValue(spell, item)
  local e = extrasOf(spell)
  if e and tonumber(e.vp) then
    return e.vp * (tonumber(e.y) or 1)
  end
  local api = rawget(_G, "C_Item")
  local fn = type(api) == "table" and api.GetItemInfo or rawget(_G, "GetItemInfo")
  if type(fn) == "function" and item then
    local ok, v = pcall(function()
      return select(11, fn(item))
    end)
    if ok and type(v) == "number" then
      return v * yieldOf(spell)
    end
  end
  return 0
end

-- Vendor sell value of one craft in copper (0 without data).
PP.VendorSell = function(spell)
  return sellValue(spell, nil)
end

-- Trainer cost of a profession recipe: the captured price, else an estimate.
local function trainerCost(spell)
  local tc = type(ns.db) == "table" and ns.db.trainerCosts
  local item = type(tc) == "table" and type(tc.items) == "table" and tc.items["PROF:" .. spell]
  local cost = type(item) == "table" and tonumber(item.cost)
  if cost and cost >= 0 then
    return cost, false
  end
  return TRAINER_ESTIMATE, true
end

local function factionKey()
  local kit = rawget(ns, "PageKit")
  local f = kit and kit.PlayerFaction and kit.PlayerFaction()
  return f and f:lower() or nil
end

-- Lookups for ProfessionPlanDetailLogic.Status: who knows a recipe, where an item lies, who trains it and
-- who sells it. Every lookup answers nil or an empty list while its data is missing.
function PP.StatusCtx()
  return {
    faction = factionKey(),
    owners = function(spell)
      local kn = rawget(ns, "RecipeKnown")
      return kn and kn.Owners(spell)
    end,
    stockRows = function(item)
      local tip, logic = rawget(ns, "InventoryTooltip"), ns.InventoryLogic
      local inv = type(ns.db) == "table" and ns.db.inventory
      if not (tip and inv) then
        return nil
      end
      return logic.Rows(tip.Characters(), inv, item, { currentFirst = true })
    end,
    trainer = function(spell)
      local cc = rawget(ns, "CostCapture")
      if not cc then
        return nil
      end
      local _, entry = cc.ProfessionCost(spell)
      return entry and { name = entry.n }
    end,
    vendor = function(npc)
      local vs = rawget(ns, "VendorSource")
      local index = vs and vs.Index(false)
      local entry = index and index.byNpc and index.byNpc[npc]
      return entry and { name = ns.VendorLogic.Name(entry), zone = vs.ZoneName(entry) }
    end,
  }
end

-- Own production -------------------------------------------------------------------------------------

-- Mats of one item of a recipe, divided by its yield.
local function perItem(r)
  local y, mats = yieldOf(r.s), {}
  for i, m in ipairs(r.mats) do
    mats[i] = { m[1], m[2] / y }
  end
  return mats
end

-- Intermediates of known recipes of the same profession, and smelting (recipes of the mining data
-- that need a forge station, learnable at the trainer) for characters that have Mining.
local function produceRules(list, known, skills)
  local produce = {}
  for _, r in ipairs(list) do
    if known[r.s] and r.i and r.mats and #r.mats > 0 and not produce[r.i] then
      produce[r.i] = { mats = perItem(r), recipe = r.s }
    end
  end
  if skills.mining then
    local _, mining = ns.RecipeAccess.Get("mining")
    for _, r in ipairs(mining or {}) do
      if r.src == "t" and r.st and r.i and r.sk and r.mats and #r.mats > 0 and not produce[r.i] then
        produce[r.i] = { mats = perItem(r), skill = { "mining", r.sk[1] } }
      end
    end
  end
  return produce
end

-- Input ---------------------------------------------------------------------------------------------

-- Whether the character has learned a spell (specialization), guarded because the API differs per client.
local function knowsSpell(spell)
  for _, name in ipairs({ "IsPlayerSpell", "IsSpellKnown" }) do
    local fn = rawget(_G, name)
    if type(fn) == "function" then
      local ok, known = pcall(fn, spell)
      if ok and known then
        return true
      end
    end
  end
  return false
end

local function mode(opts)
  return opts and opts.mode == "cheapest" and "cheapest"
    or (opts and opts.mode == "yellow" and "yellow" or S.Option("planMode"))
end

-- The calculator input for the current character and a meta table that fills while the plan runs
-- ({ scanAt, house, priced, missingScan, bonusRank }). nil plus a reason without recipe data.
function PP.Input(slug, opts)
  opts = opts or {}
  local data, list = ns.RecipeAccess.Get(slug)
  if not data then
    return nil, "nodata"
  end
  local skill, max = S.Skill(slug)
  local skills = {}
  for _, p in ipairs(S.Own()) do
    skills[p.slug] = p.skill
  end
  local known, specs = {}, {}
  local kn = ns.RecipeKnown
  for _, r in ipairs(list) do
    if kn and kn.OwnHas(r.s) then
      known[r.s] = true
    end
  end
  for spec in pairs(type(data.specs) == "table" and data.specs or {}) do
    if knowsSpell(spec) or (kn and kn.OwnHas(spec)) then
      specs[spec] = true
      known[spec] = true
    end
  end
  local sc = scans()
  local rank = opts.rank or PP.LegacyRank()
  local meta = {
    scanAt = sc.own and sc.own.at or 0,
    house = sc.own and sc.own.house or nil,
    priced = 0,
    missingScan = not (sc.own and sc.own.at > 0),
    bonusRank = rank,
  }
  local counted = {}
  return {
    recipes = list,
    from = opts.from or skill or 1,
    to = opts.to or (max and max > 0 and max) or DEFAULT_TO,
    mode = mode(opts),
    bonus = 1 + BONUS_PER_RANK * rank,
    faction = factionKey(),
    known = known,
    specs = specs,
    stock = S.Stock(),
    skills = skills,
    produce = produceRules(list, known, skills),
    vendorNeeds = VENDOR_NEEDS,
    price = function(item)
      local p = auctionPrice(sc, item, true)
      if p and not counted[item] then
        counted[item] = true
        meta.priced = meta.priced + 1
      end
      return p
    end,
    vendorPrice = vendorPrice,
    sellValue = sellValue,
    trainerCost = trainerCost,
  },
    meta
end

-- Availability ---------------------------------------------------------------------------------------

-- Whether any house has a full scan or at least saved prices (the 24 hour rule then applies).
local function hasPrices(sc)
  local houses = { sc.own }
  for _, h in ipairs(sc.neutral) do
    houses[#houses + 1] = h
  end
  for _, h in pairs(houses) do
    if h.at > 0 or (priceDb("Count", h.house) or 0) > 0 then
      return true
    end
  end
  return false
end

-- true, or false plus "gathering", "nodata" or "noscan".
function PP.Available(slug)
  if GATHERING[slug] then
    return false, "gathering"
  end
  if not R.PROFESSIONS[slug] then
    return false, "nodata"
  end
  if not ns.RecipeAccess.Get(slug) then
    return false, "nodata"
  end
  local sc = scans()
  if not hasPrices(sc) then
    return false, "noscan"
  end
  return true
end

-- Plan -----------------------------------------------------------------------------------------------

local cache, cacheSize = {}, 0

function PP.Reset()
  cache, cacheSize = {}, 0
end

local function scanKey(sc)
  local parts = { sc.own and sc.own.at or 0 }
  for _, h in ipairs(sc.neutral) do
    parts[#parts + 1] = h.at
  end
  return table.concat(parts, ",")
end

-- PPL.Plan result plus .meta = { scanAt, house, priced, missingScan, estimates, bonusRank, mode }, cached
-- per character, profession, range, mode, scan, bonus and inventory. nil plus a reason when unavailable.
function PP.Plan(slug, opts)
  opts = opts or {}
  local ok, why = PP.Available(slug)
  if not ok then
    return nil, why
  end
  local inv = ns.Inventory
  if inv and inv.Fresh then
    inv.Fresh()
  end
  local skill, max = S.Skill(slug)
  local from, to = opts.from or skill or 1, opts.to or (max and max > 0 and max) or DEFAULT_TO
  local rank = PP.LegacyRank()
  local key = table.concat({
    S.CharacterKey(),
    slug,
    from,
    to,
    mode(opts),
    scanKey(scans()),
    rank,
    S.Option("all") and 1 or 0,
    inv and inv.version or 0,
  }, "|")
  local hit = cache[key]
  if hit then
    return hit
  end
  local input, meta = PP.Input(slug, { from = from, to = to, mode = mode(opts), rank = rank })
  if not input then
    return nil, meta
  end
  local result = PPL.Plan(input)
  local estimates = 0
  for _, st in ipairs(result.steps or {}) do
    if st.source and st.source.estimate then
      estimates = estimates + 1
    end
  end
  meta.estimates, meta.mode = estimates, input.mode
  result.meta = meta
  if cacheSize >= MAX_CACHE then
    PP.Reset()
  end
  cache[key] = result
  cacheSize = cacheSize + 1
  return result
end

ns.On("FG_RECIPES_CHANGED", PP.Reset)
ns.On("FG_PRICES_UPDATED", PP.Reset)
ns.On("SKILL_LINES_CHANGED", PP.Reset)
ns.On("FG_PROFROUTE_CHANGED", function(_, key)
  if key == "all" then
    PP.Reset()
  end
end)
