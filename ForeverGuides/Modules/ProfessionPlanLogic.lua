-- Cheapest crafting route for one profession from skill `from` to `to`, pure side (no frames, no game
-- calls). The game side fills the input with plain tables and functions.
--
-- PPL.Plan(input) -> result
--   input.recipes      list entries as in ForeverGuides_Recipes (s, i, n, sk={learn,yellow,green,grey},
--                      src "t"|"i", pat, rs, sp, st, rm, g, mats={{id,qty}})
--   input.from, to     skill range, the last point crafted is to-1
--   input.mode         "yellow" (no skill-ups once the green threshold is reached) or "cheapest"
--   input.bonus        factor on the yellow/green chance, capped at 1 (default 1)
--   input.faction      "a" | "h"
--   input.known        { [spell]=true }, input.specs { [specSpell]=true }
--   input.stock        { [itemId]=count }; plans in stock count as owned recipe source, reagents are
--                      only deducted in the shopping list, never in the optimisation
--   input.price(item)            fresh auction price in copper or nil
--   input.vendorPrice(item)      vendor buy price per item or nil
--   input.sellValue(spell, item) vendor sell value per craft, 0 if unknown
--   input.trainerCost(spell)     copper, isEstimate
--   input.produce      { [itemId]={ mats={{id,qty}}, recipe=spell?, skill={slug,min}? } } own production
--   input.skills       { [slug]=level }
--   input.vendorNeeds  { [npcId]=itemId }; the vendor only counts while stock[itemId] > 0
--
-- result.steps    consecutive points with the same recipe merged: spell, name {de,en}, item, from, to,
--                 crafts, variance, p90, p99, unit (material cost), sell, fixed, source {kind, item, npc,
--                 estimate}, bands {learn,yellow,green,grey}, mats {id, qty, unit, how}
--                 tools {id, have, cost, how, unknown}: required tool items, cost only on the first step needing it
-- result.totals   gross, sell, fixed, tools, net (= gross - sell + fixed + tools); a fixed cost counts
--                 once per recipe, a tool once per route (0 when owned)
-- result.shopping raw reagents after expanding produced intermediates: item, need, have, buy, unit, how, total
-- result.excluded recipes without a way to learn them or without a priced reagent: spell, reason, item
-- result.unreachable  lowest skill no recipe can raise (steps and totals are then absent)
local _, ns = ...

local PPL = {}
ns.ProfessionPlanLogic = PPL

local Z90 = 1.2816
local Z99 = 2.3263

-- Chance of a skill-up at skill s for the bands {learn, yellow, green, grey}.
function PPL.Chance(b, s, bonus, mode)
  local learn, yellow, grey = b[1], b[2], b[4]
  if s < learn or s >= grey then
    return 0
  end
  if s < yellow then
    return 1
  end
  if mode == "yellow" and s >= (yellow + grey) / 2 then
    return 0
  end
  return math.min(1, (bonus or 1) * (grey - s) / (grey - yellow))
end

-- Unit price resolver: min of auction, vendor and own production, memoised.
local function newPricer(input)
  local memo, busy = {}, {}
  local produce = input.produce or {}
  local known, skills = input.known or {}, input.skills or {}
  local resolve
  function resolve(id)
    local hit = memo[id]
    if hit then
      return hit[1], hit[2]
    end
    if busy[id] then
      return nil
    end
    busy[id] = true
    local best, how = input.price(id), "auction"
    if best == nil then
      how = nil
    end
    local v = input.vendorPrice and input.vendorPrice(id)
    if v and (best == nil or v < best) then
      best, how = v, "vendor"
    end
    local p = produce[id]
    if p and (not p.recipe or known[p.recipe]) and (not p.skill or (skills[p.skill[1]] or 0) >= p.skill[2]) then
      local sum = 0
      for _, m in ipairs(p.mats) do
        local c = resolve(m[1])
        if c == nil then
          sum = nil
          break
        end
        sum = sum + c * m[2]
      end
      if sum and (best == nil or sum < best) then
        best, how = sum, "produce"
      end
    end
    busy[id] = nil
    memo[id] = { best, how }
    return best, how
  end
  return resolve
end

-- One-time cost and source of a recipe, or nil and a reason.
local function recipeSource(r, input)
  if input.known and input.known[r.s] then
    return 0, { kind = "known" }
  end
  local stock = input.stock or {}
  local pats = {}
  for _, p in ipairs(r.pat or {}) do
    if p then
      pats[#pats + 1] = p
    end
  end
  for _, p in ipairs(pats) do
    if (stock[p] or 0) > 0 then
      return 0, { kind = "owned", item = p }
    end
  end
  if r.src == "t" then
    local cost, estimate = input.trainerCost(r.s)
    return cost or 0, { kind = "trainer", estimate = estimate and true or false }
  end
  local rs = r.rs or {}
  if rs.k == "vendor" and rs.cost and (rs.cost.c or 0) > 0 then
    for _, npc in ipairs(rs.npcs or {}) do
      local need = input.vendorNeeds and input.vendorNeeds[npc.id]
      if (npc.fa == "b" or npc.fa == input.faction) and not (need and (stock[need] or 0) <= 0) then
        return rs.cost.c, { kind = "vendor", npc = npc.id }
      end
    end
  end
  local best, item
  for _, p in ipairs(pats) do
    local c = input.price(p)
    if c and (best == nil or c < best) then
      best, item = c, p
    end
  end
  if best then
    return best, { kind = "auction", item = item }
  end
  return nil, "source"
end

local function candidates(input, resolve)
  local list, excluded = {}, {}
  local specs = input.specs or {}
  for _, r in ipairs(input.recipes) do
    local sk = r.sk
    if
      sk
      and not r.rm
      and r.g ~= 2593
      and not (r.sp and not specs[r.sp])
      and (r.st == nil or r.st == 1)
      and sk[4] > input.from
      and sk[1] < input.to
    then
      local fixed, source = recipeSource(r, input)
      if not fixed then
        excluded[#excluded + 1] = { spell = r.s, reason = source }
      else
        local mats, cost, missing = {}, 0, nil
        for _, m in ipairs(r.mats or {}) do
          local unit, how = resolve(m[1])
          if unit == nil then
            missing = m[1]
            break
          end
          cost = cost + unit * m[2]
          mats[#mats + 1] = { id = m[1], qty = m[2], unit = unit, how = how }
        end
        if missing then
          excluded[#excluded + 1] = { spell = r.s, reason = "material", item = missing }
        else
          list[#list + 1] = {
            r = r,
            idx = #list + 1,
            spell = r.s,
            bands = { sk[1], sk[2], (sk[2] + sk[4]) / 2, sk[4] },
            fixed = fixed,
            source = source,
            mats = mats,
            cost = cost,
            sell = input.sellValue and input.sellValue(r.s, r.i) or 0,
          }
        end
      end
    end
  end
  return list, excluded
end

-- Per point the candidates ordered by net cost per expected skill-up, computed once for all bans.
local function pointTable(input, cands)
  local bonus, mode = input.bonus or 1, input.mode
  local per = {}
  for s = input.from, input.to - 1 do
    local row = {}
    for _, c in ipairs(cands) do
      local p = PPL.Chance(c.bands, s, bonus, mode)
      if p > 0 then
        row[#row + 1] = { c = c, val = (c.cost - c.sell) / p, p = p }
      end
    end
    table.sort(row, function(a, b)
      if a.val ~= b.val then
        return a.val < b.val
      end
      return a.c.idx < b.c.idx
    end)
    per[s] = row
  end
  return per
end

-- Distinct recipes of a pick in spell order.
local function usedRecipes(input, pick)
  local seen, used = {}, {}
  for s = input.from, input.to - 1 do
    local c = pick[s].c
    if not seen[c] then
      seen[c] = true
      used[#used + 1] = c
    end
  end
  table.sort(used, function(a, b)
    return a.spell < b.spell
  end)
  return used
end

-- DP total including the fixed costs of the recipes used, or nil when a point has no recipe left.
local function solve(input, per, banned)
  local total, pick = 0, {}
  for s = input.to - 1, input.from, -1 do
    local hit
    for _, e in ipairs(per[s]) do
      if not banned[e.c] then
        hit = e
        break
      end
    end
    if not hit then
      return nil
    end
    total = total + hit.val
    pick[s] = hit
  end
  for _, c in ipairs(usedRecipes(input, pick)) do
    total = total + c.fixed
  end
  return total, pick
end

-- Tool category (recipe field tl) to the item that satisfies it; categories without an entry are skipped.
PPL.TOOL_ITEMS = {
  [14] = 6219, -- Arclight Spanner
  [162] = 5956, -- Blacksmith Hammer
  [373] = 6218, -- Runed Copper Rod
  [374] = 6339, -- Runed Silver Rod
  [375] = 11130, -- Runed Golden Rod
  [376] = 11145, -- Runed Truesilver Rod
  [377] = 16207, -- Runed Arcanite Rod
}

-- Tool items of a recipe in category order.
local function toolItems(tl)
  local out = {}
  for _, cat in ipairs(tl or {}) do
    local id = PPL.TOOL_ITEMS[cat]
    if id then
      out[#out + 1] = id
    end
  end
  return out
end

-- Adds st.tools to every step; the cost of a tool sits on the first step that needs it. Returns the sum.
local function attachTools(input, steps, resolve)
  local stock, seen, sum = input.stock or {}, {}, 0
  for _, st in ipairs(steps) do
    st.tools = {}
    for _, id in ipairs(toolItems(st.tl)) do
      local have = (stock[id] or 0) > 0
      local unit, how = resolve(id)
      local cost = (not have and not seen[id] and unit) or 0
      seen[id] = true
      sum = sum + cost
      st.tools[#st.tools + 1] = { id = id, have = have, cost = cost, how = how, unknown = not have and unit == nil }
    end
  end
  return sum
end

local function buildSteps(input, pick)
  local merged = {}
  for s = input.from, input.to - 1 do
    local e = pick[s]
    local last = merged[#merged]
    if not (last and last.c == e.c) then
      last = { c = e.c, from = s, crafts = 0, variance = 0 }
      merged[#merged + 1] = last
    end
    last.to = s + 1
    last.crafts = last.crafts + 1 / e.p
    last.variance = last.variance + (1 - e.p) / (e.p * e.p)
  end
  local out, charged = {}, {}
  for i, st in ipairs(merged) do
    local c = st.c
    local sd = math.sqrt(st.variance)
    local n = c.r.n or {}
    out[i] = {
      spell = c.spell,
      name = { de = n[1], en = n[2] },
      item = c.r.i,
      recipe = c.r,
      tl = c.r.tl,
      from = st.from,
      to = st.to,
      crafts = st.crafts,
      variance = st.variance,
      p90 = st.crafts + Z90 * sd,
      p99 = st.crafts + Z99 * sd,
      unit = c.cost,
      sell = c.sell,
      fixed = charged[c] and 0 or c.fixed,
      source = c.source,
      bands = { learn = c.bands[1], yellow = c.bands[2], green = c.bands[3], grey = c.bands[4] },
      mats = c.mats,
    }
    charged[c] = true
  end
  return out
end

local function shopping(input, steps, resolve)
  local produce, stock = input.produce or {}, input.stock or {}
  local need, left, toolDone = {}, {}, {}
  local function expand(id, qty)
    local _, how = resolve(id)
    if how == "produce" then
      -- owned intermediates are consumed before their reagents are bought
      local used = math.min(left[id] or stock[id] or 0, qty)
      left[id] = (left[id] or stock[id] or 0) - used
      qty = qty - used
      if qty <= 0 then
        return
      end
      for _, m in ipairs(produce[id].mats) do
        expand(m[1], qty * m[2])
      end
    else
      need[id] = (need[id] or 0) + qty
    end
  end
  for _, st in ipairs(steps) do
    local crafts = math.ceil(st.crafts - 1e-9)
    for _, m in ipairs(st.mats) do
      expand(m.id, m.qty * crafts)
    end
  end
  for _, st in ipairs(steps) do
    for _, t in ipairs(st.tools or {}) do
      if t.cost > 0 and not toolDone[t.id] then
        toolDone[t.id] = true
        expand(t.id, 1)
      end
    end
  end
  local list = {}
  for id, q in pairs(need) do
    local have = stock[id] or 0
    local buy = math.max(0, q - have)
    local unit, how = resolve(id)
    list[#list + 1] = { item = id, need = q, have = have, buy = buy, unit = unit, how = how, total = buy * unit }
  end
  table.sort(list, function(a, b)
    if a.need ~= b.need then
      return a.need > b.need
    end
    return a.item < b.item
  end)
  return list
end

function PPL.Plan(input)
  local resolve = newPricer(input)
  local cands, excluded = candidates(input, resolve)
  local per = pointTable(input, cands)
  for s = input.from, input.to - 1 do
    if #per[s] == 0 then
      return { unreachable = s, excluded = excluded }
    end
  end
  local banned = {}
  local total, pick = solve(input, per, banned)
  local improved = true
  while improved do
    improved = false
    for _, c in ipairs(usedRecipes(input, pick)) do
      banned[c] = true
      local t2, p2 = solve(input, per, banned)
      if t2 and t2 < total - 1 then
        total, pick = t2, p2
        improved = true
        break
      end
      banned[c] = nil
    end
  end
  local steps = buildSteps(input, pick)
  local tools = attachTools(input, steps, resolve)
  local gross, sell, fixed = 0, 0, 0
  for _, st in ipairs(steps) do
    gross = gross + st.crafts * st.unit
    sell = sell + st.crafts * st.sell
    fixed = fixed + st.fixed
  end
  return {
    steps = steps,
    totals = { gross = gross, sell = sell, fixed = fixed, tools = tools, net = gross - sell + fixed + tools },
    shopping = shopping(input, steps, resolve),
    excluded = excluded,
  }
end

-- Views of a plan -----------------------------------------------------------------------------------

local function frac(x, from, span)
  return math.max(0, math.min(1, (x - from) / span))
end

-- Colored bands of one step on the shared axis [axisFrom, axisTo] as fractions 0..1, clipped to the axis:
-- a list of { kind = "locked"|"orange"|"yellow"|"green"|"grey", x0, x1 } plus the frame { x0, x1 } of the
-- crafted range. Empty list and no frame when the axis has no width.
function PPL.Timeline(step, axisFrom, axisTo)
  local span = axisTo - axisFrom
  if span <= 0 then
    return {}, nil
  end
  local b = step.bands
  local cuts = {
    { "locked", axisFrom, b.learn },
    { "orange", b.learn, b.yellow },
    { "yellow", b.yellow, b.green },
    { "green", b.green, b.grey },
    { "grey", b.grey, axisTo },
  }
  local out = {}
  for _, c in ipairs(cuts) do
    local x0, x1 = frac(c[2], axisFrom, span), frac(c[3], axisFrom, span)
    if x1 > x0 then
      out[#out + 1] = { kind = c[1], x0 = x0, x1 = x1 }
    end
  end
  return out, { x0 = frac(step.from, axisFrom, span), x1 = frac(step.to, axisFrom, span) }
end

-- Extra material cost to cover bad luck: the 99 % attempts beyond the expected ones, at the unit cost.
function PPL.Buffer(steps)
  local sum = 0
  for _, st in ipairs(steps or {}) do
    sum = sum + math.max(0, (st.p99 or st.crafts) - st.crafts) * st.unit
  end
  return sum
end

-- Auction house fee and the margin the auction house has to beat the vendor by to be worth the effort.
PPL.AH_FEE = 0.05
PPL.AH_MARGIN = 1.15

-- Sale of the crafted pieces: one row per distinct item { item, spell, name, count, vendor (per piece),
-- vendorTotal, ah (fresh lowest price per piece or nil), net (after the fee or nil), toAh }, the sums
-- vendorTotal (all to the vendor) and best (rows that beat the vendor by the margin go to the auction
-- house) plus the rows of both recommendations. freshMin(item) -> copper or nil, yieldOf(spell) ->
-- pieces per craft (default 1).
function PPL.Sales(steps, freshMin, yieldOf)
  local rows, byKey = {}, {}
  for _, st in ipairs(steps or {}) do
    local key = st.item or ("s" .. tostring(st.spell))
    local row = byKey[key]
    if not row then
      row = { item = st.item, spell = st.spell, name = st.name, count = 0, vendorTotal = 0 }
      byKey[key] = row
      rows[#rows + 1] = row
    end
    local crafts = math.ceil(st.crafts - 1e-9)
    row.count = row.count + crafts * math.max(1, yieldOf and yieldOf(st.spell) or 1)
    row.vendorTotal = row.vendorTotal + crafts * (st.sell or 0)
  end
  local out = { rows = rows, vendorTotal = 0, best = 0, toAh = {}, toVendor = {} }
  for _, row in ipairs(rows) do
    row.vendor = row.vendorTotal / row.count
    local price = row.item and freshMin and freshMin(row.item)
    if price and price > 0 then
      row.ah, row.net = price, price * (1 - PPL.AH_FEE)
    end
    row.toAh = row.net ~= nil and row.net > row.vendor * PPL.AH_MARGIN
    out.vendorTotal = out.vendorTotal + row.vendorTotal
    out.best = out.best + (row.toAh and row.net * row.count or row.vendorTotal)
    local list = row.toAh and out.toAh or out.toVendor
    list[#list + 1] = row
  end
  return out
end

-- Multiples of `every` inside [from, to], for the labels of the axis.
function PPL.Ticks(from, to, every)
  local out = {}
  every = every or 10
  for v = math.ceil(from / every) * every, to, every do
    out[#out + 1] = v
  end
  return out
end
