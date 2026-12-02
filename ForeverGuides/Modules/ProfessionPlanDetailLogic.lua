-- Detail of a step of the personal profession route: where its recipe comes from and where the reagents
-- are. Pure: the game side (ProfessionPlan.lua, PP.StatusCtx) injects the lookups.
local _, ns = ...

local D = {}
ns.ProfessionPlanDetailLogic = D

-- Recipe source field rs.k to the kind shown next to an auction price.
local ORIGIN = { quest = "quest", favor = "reputation", drop = "drop" }
local OWN_AREAS = { "bags", "bank", "mail", "equip" }

local function call(fn, ...)
  if type(fn) == "function" then
    local ok, value = pcall(fn, ...)
    return ok and value or nil
  end
end

-- Rows of InventoryLogic.Rows as a flat list { char, area, count, current}. The account and guild bank
-- have no character.
function D.Holders(rows)
  local out = {}
  for _, row in ipairs(type(rows) == "table" and rows or {}) do
    if row.account or row.shared then
      out[#out + 1] =
        { area = row.account and "accountBank" or "guildBank", label = row.name, count = row.sum, current = false }
    else
      for _, area in ipairs(OWN_AREAS) do
        local n = row.parts and row.parts[area] or 0
        if n > 0 then
          out[#out + 1] = { char = row.name, area = area, count = n, current = row.current == true }
        end
      end
    end
  end
  return out
end

-- Seller record of the recipe data (rs.npcs: n name, z zone, fa faction "a"/"h"/"b") for the vendor npc, else
-- the first one that sells to the player's faction.
local function recordNpc(recipe, npcId, faction)
  local list = recipe.rs and recipe.rs.npcs
  local fallback
  for _, npc in ipairs(type(list) == "table" and list or {}) do
    if type(npc.n) == "string" and npc.n ~= "" then
      if npc.id == npcId then
        return npc
      end
      if not fallback and (npc.fa == nil or npc.fa == "b" or npc.fa == faction) then
        fallback = npc
      end
    end
  end
  return fallback
end

-- How a tool line reads: "have" (owned), "above" (a step before already counts it), else "produce" or "buy".
function D.ToolState(tool, first)
  if tool.have then
    return "have"
  end
  if not first then
    return "above"
  end
  return tool.how == "produce" and "produce" or "buy"
end

-- Status of the recipe of a step. step: source, fixed, recipe (the data record), spell. ctx (all optional):
-- owners(spell) -> { { name, current } }, stockRows(itemId) -> InventoryLogic rows, trainer(spell) ->
-- { name, zone }, vendor(npc) -> { name, zone }, faction ("a" or "h"). The vendor falls back to the seller
-- records of the recipe when the vendor data does not know the npc.
-- Result: kind ("known", "trainer", "vendor", "auction", "owned", "alt"), price, estimate, npcName, zone,
-- item (auction item), origin ("quest", "reputation", "drop" for a recipe bought at the auction house),
-- holders (recipe items in stock) and alts (names of other characters that know the recipe).
function D.Status(step, ctx)
  ctx = ctx or {}
  local src, recipe = step.source or {}, step.recipe or {}
  local spell = recipe.s or step.spell
  local out = {
    kind = src.kind,
    price = step.fixed or 0,
    estimate = src.estimate == true,
    holders = {},
    alts = {},
  }
  if src.kind == "trainer" then
    local t = call(ctx.trainer, spell)
    out.npcName, out.zone = t and t.name, t and t.zone
  elseif src.kind == "vendor" then
    local v = call(ctx.vendor, src.npc)
    out.npcName, out.zone = v and v.name, v and v.zone
    if not out.npcName then
      local npc = recordNpc(recipe, src.npc, ctx.faction)
      out.npcName, out.zone = npc and npc.n, npc and npc.z
    end
  elseif src.kind == "auction" then
    out.item = src.item
    out.origin = ORIGIN[recipe.rs and recipe.rs.k]
  end
  if src.kind == "known" then
    return out
  end
  local own = false
  for _, pat in ipairs(recipe.pat or {}) do
    for _, h in ipairs(D.Holders(call(ctx.stockRows, pat))) do
      h.item = pat
      out.holders[#out.holders + 1] = h
      own = own or h.current
    end
  end
  if src.kind == "owned" and #out.holders > 0 and not own then
    out.kind = "alt"
  end
  for _, o in ipairs(call(ctx.owners, spell) or {}) do
    if not o.current then
      out.alts[#out.alts + 1] = o.name
    end
  end
  return out
end

-- Need and stock of one reagent line m ({ id, qty, how }) for `crafts` crafts. rows: InventoryLogic rows of
-- the item. places: { kind ("bags", "bank", "mail", "equip", "accountBank", "guildBank", "alt"), count,
-- char } in that order, every character shown. have counts all places, covered tells whether they reach
-- the need. how: where the missing part comes from ("vendor", "auction", "produce").
function D.Reagent(m, crafts, rows)
  local need = math.ceil(m.qty * crafts - 1e-9)
  local sums, alts, altAt, shared = {}, {}, {}, {}
  local have = 0
  for _, h in ipairs(D.Holders(rows)) do
    have = have + h.count
    if h.char and not h.current then
      local p = altAt[h.char]
      if not p then
        p = { kind = "alt", count = 0, char = h.char }
        altAt[h.char] = p
        alts[#alts + 1] = p
      end
      p.count = p.count + h.count
    elseif h.char then
      sums[h.area] = (sums[h.area] or 0) + h.count
    else
      shared[#shared + 1] = { kind = h.area, count = h.count, label = h.label }
    end
  end
  local places = {}
  for _, area in ipairs(OWN_AREAS) do
    if sums[area] then
      places[#places + 1] = { kind = area, count = sums[area] }
    end
  end
  for _, p in ipairs(alts) do
    places[#places + 1] = p
  end
  for _, p in ipairs(shared) do
    places[#places + 1] = p
  end
  return { need = need, have = have, covered = have >= need, places = places, how = m.how }
end
