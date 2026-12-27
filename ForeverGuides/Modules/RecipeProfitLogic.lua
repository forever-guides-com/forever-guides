-- Crafting profit of a recipe, pure side (no frames, no game calls): auction price of the crafted item,
-- material cost, fee and profit. The game side fills the env (Modules/ProfessionPlan.lua, RecipePage.lua).
--
-- env.price(itemId)       -> unit copper, age (whole days), old   reagent price at the auction house
-- env.sellPrice(itemId)   -> unit copper, age, old                lowest fresh price of the crafted item
-- env.vendorPrice(itemId) -> unit copper                          cheapest unlimited, unconditional vendor price
-- env.yieldOf(spell)      -> pieces one craft makes (default 1)
-- env.vendorSellOf(spell) -> vendor sell value of one craft in copper
local _, ns = ...

local P = {}
ns.RecipeProfitLogic = P

P.FEE = 0.05
P.SORTS = { "skill", "name", "profit", "margin" }

local function fee()
  local pl = rawget(ns, "ProfessionPlanLogic")
  return pl and tonumber(pl.AH_FEE) or P.FEE
end

local function pick(env, id)
  local ap, age, old = env.price(id)
  local vp = env.vendorPrice and env.vendorPrice(id)
  if vp and (not ap or vp < ap) then
    return vp, "vendor"
  elseif ap then
    return ap, "ah", age, old
  end
  return nil, "none"
end

-- { sell, net, fee, mats, profit, margin, yield, confidence, missing, lines, enchant, vendorSell }.
-- sell, net, fee, profit and margin are nil without a price of the crafted item (and for enchants).
-- confidence: "ok", "stale" (a used price is older than the age limit), "partial" (a reagent has no
-- price, the cost is a lower bound) or "none" (no price of the crafted item).
function P.Profit(recipe, env)
  local out = { lines = {}, missing = 0, mats = 0, enchant = recipe.i == nil }
  local stale = false
  local y = env.yieldOf and tonumber(env.yieldOf(recipe.s)) or 1
  out.yield = y >= 1 and y or 1
  for _, m in ipairs(recipe.mats or {}) do
    local qty = m[2] or 1
    local unit, how, age, old = pick(env, m[1])
    local line = { id = m[1], qty = qty, unit = unit, how = how, age = age, total = unit and unit * qty or 0 }
    out.lines[#out.lines + 1] = line
    if unit then
      out.mats = out.mats + line.total
      stale = stale or (how == "ah" and old == true)
    else
      out.missing = out.missing + 1
    end
  end
  if not out.enchant then
    local unit, age, old = env.sellPrice(recipe.i)
    if unit then
      out.sell = unit * out.yield
      out.sellUnit, out.sellAge = unit, age
      out.fee = math.floor(out.sell * fee() + 0.5)
      out.net = out.sell - out.fee
      out.profit = out.net - out.mats
      out.margin = out.mats > 0 and out.profit / out.mats or nil
      stale = stale or old == true
    elseif env.vendorSellOf then
      local v = tonumber(env.vendorSellOf(recipe.s))
      out.vendorSell = v and v > 0 and v or nil
    end
  end
  if not out.enchant and not out.sell then
    out.confidence = "none"
  elseif out.missing > 0 then
    out.confidence = "partial"
  else
    out.confidence = stale and "stale" or "ok"
  end
  return out
end

-- Comparator for the profit sorts over a map recipe -> Profit result: higher value first, recipes
-- without a value last, then name and spell id. key: "profit" or "margin".
function P.Comparator(key, results, nameOf)
  local function value(r)
    local p = results[r]
    return p and p[key] or nil
  end
  return function(a, b)
    local va, vb = value(a), value(b)
    if va ~= vb then
      if va == nil then
        return false
      elseif vb == nil then
        return true
      end
      return va > vb
    end
    local na, nb = nameOf(a), nameOf(b)
    if na ~= nb then
      return na < nb
    end
    return a.s < b.s
  end
end

-- Money text with a sign ("+1g 20s", "-3s", "0"): the sign carries the loss without a colour. o.compact
-- drops the copper once the amount reaches one gold. nil for a missing amount.
function P.Signed(copper, o)
  if type(copper) ~= "number" or copper ~= copper then
    return nil
  end
  local abs = math.floor(math.abs(copper) + 0.5)
  if o and o.compact and abs >= 10000 then
    abs = abs - abs % 100
  end
  local text = ns.CostLogic.Format(abs)
  if not text then
    return "0"
  end
  return (copper < 0 and "-" or "+") .. text
end
