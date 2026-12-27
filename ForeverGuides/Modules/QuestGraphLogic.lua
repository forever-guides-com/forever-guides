-- Quest and step graph of an instance access chain as pure logic (no WoW calls; Modules/QuestGraph.lua reads the
-- game). A step is { id, kind = quest|item|kill|level|rep|interact, quest, phase = accept|turnin (a quest split in two
-- steps), item, npc, level, faction, standing, chain (a step of the access chain), titleKey (quests of one title),
-- pre = {ids, all required}, preAny = {ids, one of}, side = "A"|"H"|nil, inDungeon, optional }.
--   Graph    filters the player's side, drops unknown edges, breaks cycles
--   Layout   layered DAG layout (longest path layers, barycenter sweeps, orthogonal edges, dungeon band last)
--   TreeLayout  sections of chain columns under one root, buses between them (quests tab)
--   Order    topological list order with chains kept together
--   States   done / active / available / locked / ignored / unknown per step
local _, ns = ...

local QL = {}
ns.QuestGraphLogic = QL

local SWEEPS = 4

-- Graph ---------------------------------------------------------------------------------------------------

local function edgesOf(node)
  local list = {}
  for _, p in ipairs(node.pre) do
    list[#list + 1] = { from = p, to = node.id, any = false }
  end
  for _, p in ipairs(node.preAny) do
    list[#list + 1] = { from = p, to = node.id, any = true }
  end
  return list
end

local function keepKnown(ids, byId, self)
  local out, seen = {}, {}
  for _, id in ipairs(type(ids) == "table" and ids or {}) do
    if byId[id] and id ~= self and not seen[id] then
      seen[id] = true
      out[#out + 1] = id
    end
  end
  return out
end

-- opts.side = "A"|"H" (the player's side), opts.showOtherSide keeps steps of the other side.
-- Returns { nodes (input order), byId, succ = { id -> {ids} }, edges, broken = { edges dropped to break cycles } }.
function QL.Graph(steps, opts)
  opts = opts or {}
  local byId, nodes = {}, {}
  for _, s in ipairs(type(steps) == "table" and steps or {}) do
    local hidden = s.side and opts.side and s.side ~= opts.side and not opts.showOtherSide
    if type(s.id) == "string" and not byId[s.id] and not hidden then
      local node = { id = s.id, step = s }
      byId[s.id] = node
      nodes[#nodes + 1] = node
    end
  end
  for _, node in ipairs(nodes) do
    node.pre = keepKnown(node.step.pre, byId, node.id)
    local all = {}
    for _, p in ipairs(node.pre) do
      all[p] = true
    end
    node.preAny = keepKnown(node.step.preAny, byId, node.id)
    -- an id that is required anyway is no alternative
    local alt = {}
    for _, p in ipairs(node.preAny) do
      if not all[p] then
        alt[#alt + 1] = p
      end
    end
    node.preAny = alt
  end

  -- Depth first search; an edge into a node still on the path closes a cycle and is dropped.
  local broken, mark = {}, {}
  local function visit(node)
    mark[node.id] = 1
    for _, key in ipairs({ "pre", "preAny" }) do
      local kept = {}
      for _, p in ipairs(node[key]) do
        local m = mark[p]
        if m == 1 then
          broken[#broken + 1] = { from = p, to = node.id }
        else
          kept[#kept + 1] = p
          if not m then
            visit(byId[p])
            -- visiting may have dropped edges of that node, never of this one
          end
        end
      end
      node[key] = kept
    end
    mark[node.id] = 2
  end
  for _, node in ipairs(nodes) do
    if not mark[node.id] then
      visit(node)
    end
  end

  local succ, edges = {}, {}
  for _, node in ipairs(nodes) do
    succ[node.id] = succ[node.id] or {}
  end
  for _, node in ipairs(nodes) do
    for _, e in ipairs(edgesOf(node)) do
      edges[#edges + 1] = e
      succ[e.from][#succ[e.from] + 1] = node.id
    end
  end
  return {
    nodes = nodes,
    byId = byId,
    succ = succ,
    edges = edges,
    broken = broken,
    order = QL.Order({ nodes = nodes, byId = byId, succ = succ }),
  }
end

-- Topological list order: a chain is kept together (successors that become ready come next), steps of the
-- dungeon band wait for the others.
function QL.Order(graph)
  local waiting, ready, out = {}, {}, {}
  for _, node in ipairs(graph.nodes) do
    waiting[node.id] = #node.pre + #node.preAny
    if waiting[node.id] == 0 then
      ready[#ready + 1] = node.id
    end
  end
  local function band(id)
    return graph.byId[id].step.inDungeon and 1 or 0
  end
  local released = {}
  while #ready > 0 do
    local at = 1
    for i, id in ipairs(ready) do
      if band(id) < band(ready[at]) then
        at = i
      end
    end
    local id = table.remove(ready, at)
    out[#out + 1] = id
    local fresh = {}
    for _, s in ipairs(graph.succ[id]) do
      local node = graph.byId[s]
      -- preAny counts once for the first alternative that is placed
      local anyOnly = false
      for _, p in ipairs(node.preAny) do
        if p == id then
          anyOnly = true
        end
      end
      local all = false
      for _, p in ipairs(node.pre) do
        if p == id then
          all = true
        end
      end
      if all or anyOnly then
        waiting[s] = waiting[s] - 1
        if waiting[s] <= 0 and not released[s] then
          released[s] = true
          fresh[#fresh + 1] = s
        end
      end
    end
    for i = #fresh, 1, -1 do
      table.insert(ready, 1, fresh[i])
    end
  end
  return out
end

-- Layout --------------------------------------------------------------------------------------------------

local function layering(graph)
  local layer, inBand, done = {}, {}, {}
  local function lp(node)
    if done[node.id] then
      return layer[node.id]
    end
    done[node.id] = true
    local l, band = 0, node.step.inDungeon == true
    for _, key in ipairs({ "pre", "preAny" }) do
      for _, p in ipairs(node[key]) do
        local pn = graph.byId[p]
        l = math.max(l, lp(pn) + 1)
        band = band or inBand[p] == true
      end
    end
    layer[node.id], inBand[node.id] = l, band
    return l
  end
  for _, node in ipairs(graph.nodes) do
    lp(node)
  end
  -- The dungeon band follows the last outside layer; inside it the relative depth stays.
  local maxOut, minIn = -1, nil
  for _, node in ipairs(graph.nodes) do
    local l = layer[node.id]
    if inBand[node.id] then
      minIn = math.min(minIn or l, l)
    else
      maxOut = math.max(maxOut, l)
    end
  end
  if minIn then
    for _, node in ipairs(graph.nodes) do
      if inBand[node.id] then
        layer[node.id] = layer[node.id] - minIn + maxOut + 1
      end
    end
  end
  return layer
end

local function barycenter(item, neighbors, pos)
  local sum, n = 0, 0
  for _, id in ipairs(neighbors[item] or {}) do
    sum, n = sum + pos[id], n + 1
  end
  return n > 0 and sum / n or nil
end

local function sweep(layers, neighbors, from, to, step)
  local pos = {}
  for _, l in ipairs(layers) do
    for i, id in ipairs(l) do
      pos[id] = i
    end
  end
  for li = from, to, step do
    local l = layers[li]
    local keyed = {}
    for i, id in ipairs(l) do
      keyed[i] = { id = id, i = i, b = barycenter(id, neighbors, pos) or i }
    end
    table.sort(keyed, function(a, b)
      if a.b ~= b.b then
        return a.b < b.b
      end
      return a.i < b.i
    end)
    for i, k in ipairs(keyed) do
      l[i] = k.id
      pos[k.id] = i
    end
  end
end

-- Counts the crossings between neighbouring layers (for tests and the sweeps' choice of the best order).
local function crossings(layers, down)
  local total = 0
  for li = 1, #layers - 1 do
    local pos = {}
    for i, id in ipairs(layers[li + 1]) do
      pos[id] = i
    end
    local pairsList = {}
    for i, id in ipairs(layers[li]) do
      for _, c in ipairs(down[id] or {}) do
        pairsList[#pairsList + 1] = { i, pos[c] }
      end
    end
    for a = 1, #pairsList do
      for b = a + 1, #pairsList do
        local x, y = pairsList[a], pairsList[b]
        if (x[1] - y[1]) * (x[2] - y[2]) < 0 then
          total = total + 1
        end
      end
    end
  end
  return total
end

-- opts: nodeW, nodeH, gapX, gapY, laneW (width of the lane of an edge that passes a layer).
-- Returns { nodes = { { id, layer, col, x, y } }, edges = { { from, to, any, points = { {x, y} } } },
-- width, height, layers = number of layers, crossings }.
function QL.Layout(graph, opts)
  opts = opts or {}
  local w, h = opts.nodeW or 160, opts.nodeH or 48
  local gx, gy = opts.gapX or 24, opts.gapY or 32
  local lane = opts.laneW or gx

  local layer = layering(graph)
  local layers, count = {}, -1
  for _, node in ipairs(graph.nodes) do
    count = math.max(count, layer[node.id])
  end
  for i = 1, count + 1 do
    layers[i] = {}
  end
  for _, id in ipairs(graph.order) do
    local l = layers[layer[id] + 1]
    l[#l + 1] = id
  end

  -- Edges spanning several layers get one lane element per passed layer (dummy), so no node is crossed.
  local down, up, dummies, paths = {}, {}, {}, {}
  local function link(a, b)
    down[a] = down[a] or {}
    up[b] = up[b] or {}
    down[a][#down[a] + 1] = b
    up[b][#up[b] + 1] = a
  end
  for ei, e in ipairs(graph.edges) do
    local chain, from = { e.from }, layer[e.from]
    for l = from + 1, layer[e.to] - 1 do
      local d = "\0lane" .. ei .. ":" .. l
      dummies[d] = true
      table.insert(layers[l + 1], d)
      chain[#chain + 1] = d
    end
    chain[#chain + 1] = e.to
    for i = 1, #chain - 1 do
      link(chain[i], chain[i + 1])
    end
    paths[ei] = chain
  end

  local best, bestScore
  for pass = 0, SWEEPS do
    if pass > 0 then
      if pass % 2 == 1 then
        sweep(layers, up, 2, #layers, 1)
      else
        sweep(layers, down, #layers - 1, 1, -1)
      end
    end
    local score = crossings(layers, down)
    if not bestScore or score < bestScore then
      bestScore, best = score, {}
      for i, l in ipairs(layers) do
        best[i] = {}
        for j, id in ipairs(l) do
          best[i][j] = id
        end
      end
    end
  end
  layers = best

  -- Coordinates: a layer is centred on the widest one.
  local pos, widthOf = {}, {}
  local total = 0
  for li, l in ipairs(layers) do
    local sum = 0
    for i, id in ipairs(l) do
      sum = sum + (dummies[id] and lane or w) + (i > 1 and gx or 0)
    end
    widthOf[li] = sum
    total = math.max(total, sum)
  end
  local nodes = {}
  for li, l in ipairs(layers) do
    local x = (total - widthOf[li]) / 2
    local y = (li - 1) * (h + gy)
    for i, id in ipairs(l) do
      local width = dummies[id] and lane or w
      pos[id] = { x = x, y = y, w = width, layer = li - 1, col = i - 1 }
      if not dummies[id] then
        nodes[#nodes + 1] = { id = id, layer = li - 1, col = i - 1, x = x, y = y }
      end
      x = x + width + gx
    end
  end

  local out = {}
  for ei, e in ipairs(graph.edges) do
    local chain, pts = paths[ei], {}
    local function add(x, y)
      local n = #pts
      if n > 0 and pts[n][1] == x and pts[n][2] == y then
        return
      end
      -- a point on the line of its two neighbours is redundant
      if n > 1 and ((pts[n][1] == x and pts[n - 1][1] == x) or (pts[n][2] == y and pts[n - 1][2] == y)) then
        pts[n] = { x, y }
        return
      end
      pts[n + 1] = { x, y }
    end
    for i = 1, #chain - 1 do
      local a, b = pos[chain[i]], pos[chain[i + 1]]
      local ax, bx = a.x + a.w / 2, b.x + b.w / 2
      local mid = a.y + h + gy / 2
      add(ax, a.y + (dummies[chain[i]] and 0 or h))
      add(ax, mid)
      add(bx, mid)
      add(bx, b.y)
    end
    local last = pos[e.to]
    add(last.x + last.w / 2, last.y)
    out[ei] = { from = e.from, to = e.to, any = e.any, points = pts }
  end
  return {
    nodes = nodes,
    edges = out,
    width = total,
    height = #layers > 0 and #layers * h + (#layers - 1) * gy or 0,
    layers = #layers,
    crossings = bestScore or 0,
  }
end

-- Tree layout of all quests, built like the quest trees of the game: a section holds one root (the level it asks
-- for), a bus from the root to the top of every chain, the chains as columns side by side (a chain is a connected
-- piece of the graph, laid out top down) and, for the access section, a bus under all chains that ends in one goal
-- row. Two sections stack: the access chains and the other quests of the instance. Connectors are polylines from
-- the bottom of a node to the top of another one, they run in the gap between two rows on tracks of their own; only
-- connectors of one source (fan out) or one target (fan in) share a track, which makes the buses.

-- Connected pieces of a list of ids (in graph order) and the edges between them. rank = position of an id in the graph.
local function chainsOf(ids, edges, rank)
  local parent = {}
  local function find(id)
    while parent[id] ~= id do
      parent[id] = parent[parent[id]]
      id = parent[id]
    end
    return id
  end
  for _, id in ipairs(ids) do
    parent[id] = id
  end
  for _, e in ipairs(edges) do
    parent[find(e.from)] = find(e.to)
  end
  local byRoot, out = {}, {}
  for _, id in ipairs(ids) do
    local root = find(id)
    local comp = byRoot[root]
    if not comp then
      comp = { ids = {}, edges = {}, first = rank[id], virtual = {} }
      byRoot[root] = comp
      out[#out + 1] = comp
    end
    comp.ids[#comp.ids + 1] = id
  end
  for _, e in ipairs(edges) do
    local comp = byRoot[find(e.from)]
    comp.edges[#comp.edges + 1] = e
  end
  return out
end

-- Moves the layer of x centres towards the mean of the wanted ones, never closer than the separation.
local function relax(layers, li, nb, cx, widthOf, gx)
  local l = layers[li]
  local want, n = {}, #l
  for i, id in ipairs(l) do
    local sum, k = 0, 0
    for _, o in ipairs(nb[id] or {}) do
      sum, k = sum + cx[o], k + 1
    end
    want[i] = k > 0 and sum / k or cx[id]
  end
  local prev
  for i, id in ipairs(l) do
    local c = want[i]
    if prev then
      c = math.max(c, prev + (widthOf(l[i - 1]) + widthOf(id)) / 2 + gx)
    end
    cx[id], prev = c, c
  end
  -- Drift: the pushed layer is moved back so that it sits around what it wanted.
  local drift = 0
  for i, id in ipairs(l) do
    drift = drift + (cx[id] - want[i])
  end
  drift = drift / math.max(1, n)
  for _, id in ipairs(l) do
    cx[id] = cx[id] - drift
  end
  -- Moving back may close a gap that the left neighbour needs: push again from the left.
  prev = nil
  for i, id in ipairs(l) do
    if prev then
      cx[id] = math.max(cx[id], prev + (widthOf(l[i - 1]) + widthOf(id)) / 2 + gx)
    end
    prev = cx[id]
  end
end

-- One chain: { layers = { { ids } }, cx = { [id] = centre x }, width, layerOf, paths = { [edge index] = ids from source
-- to target with the lane steps between }, dummies }. comp.virtual ids (the sink) take a lane's width.
local function layoutChain(comp, o)
  local incoming = {}
  for _, e in ipairs(comp.edges) do
    incoming[e.to] = incoming[e.to] or {}
    table.insert(incoming[e.to], e.from)
  end
  local layer = {}
  local function depth(id)
    if layer[id] then
      return layer[id]
    end
    local l = 0
    for _, p in ipairs(incoming[id] or {}) do
      l = math.max(l, depth(p) + 1)
    end
    layer[id] = l
    return l
  end
  local count = 0
  for _, id in ipairs(comp.ids) do
    count = math.max(count, depth(id) + 1)
  end
  local layers = {}
  for i = 1, count do
    layers[i] = {}
  end
  for _, id in ipairs(comp.ids) do
    table.insert(layers[layer[id] + 1], id)
  end
  local down, up, dummies, paths = {}, {}, {}, {}
  local function link(a, b)
    down[a] = down[a] or {}
    up[b] = up[b] or {}
    down[a][#down[a] + 1] = b
    up[b][#up[b] + 1] = a
  end
  for ei, e in ipairs(comp.edges) do
    local chain = { e.from }
    for l = layer[e.from] + 1, layer[e.to] - 1 do
      local d = "\0lane" .. comp.first .. ":" .. ei .. ":" .. l
      dummies[d] = true
      table.insert(layers[l + 1], d)
      chain[#chain + 1] = d
    end
    chain[#chain + 1] = e.to
    for i = 1, #chain - 1 do
      link(chain[i], chain[i + 1])
    end
    paths[ei] = chain
  end
  local best, bestScore
  for pass = 0, SWEEPS do
    if pass > 0 then
      if pass % 2 == 1 then
        sweep(layers, up, 2, #layers, 1)
      else
        sweep(layers, down, #layers - 1, 1, -1)
      end
    end
    local score = crossings(layers, down)
    if not bestScore or score < bestScore then
      bestScore, best = score, {}
      for i, l in ipairs(layers) do
        best[i] = {}
        for j, id in ipairs(l) do
          best[i][j] = id
        end
      end
    end
  end
  layers = best
  local function widthOf(id)
    return (dummies[id] or comp.virtual[id]) and o.lane or o.w
  end
  local cx = {}
  for _, l in ipairs(layers) do
    local x = 0
    for _, id in ipairs(l) do
      cx[id] = x + widthOf(id) / 2
      x = x + widthOf(id) + o.gx
    end
  end
  for _ = 1, 4 do
    for li = 2, #layers do
      relax(layers, li, up, cx, widthOf, o.gx)
    end
    for li = #layers - 1, 1, -1 do
      relax(layers, li, down, cx, widthOf, o.gx)
    end
  end
  for li = 2, #layers do
    relax(layers, li, up, cx, widthOf, o.gx)
  end
  local left, right = math.huge, -math.huge
  for id, c in pairs(cx) do
    left = math.min(left, c - widthOf(id) / 2)
    right = math.max(right, c + widthOf(id) / 2)
  end
  for id in pairs(cx) do
    cx[id] = cx[id] - left
  end
  return {
    layers = layers,
    cx = cx,
    dummies = dummies,
    paths = paths,
    width = right - left,
    widthOf = widthOf,
    crossings = bestScore or 0,
  }
end

-- Track of every non-straight piece of a gap: pieces of one source or one target share a track when they would
-- overlap otherwise, anything else gets its own so that a line never looks joined where it is not.
local function assignTracks(pieces)
  local bySource, byTarget = {}, {}
  for _, p in ipairs(pieces) do
    bySource[p.a] = (bySource[p.a] or 0) + 1
    byTarget[p.b] = (byTarget[p.b] or 0) + 1
  end
  local groups, order = {}, {}
  for i, p in ipairs(pieces) do
    local key = bySource[p.a] > 1 and ("s" .. p.a) or (byTarget[p.b] > 1 and ("t" .. p.b) or ("e" .. i))
    local g = groups[key]
    if not g then
      g = { lo = math.huge, hi = -math.huge, items = {} }
      groups[key] = g
      order[#order + 1] = g
    end
    g.lo, g.hi = math.min(g.lo, p.ax, p.bx), math.max(g.hi, p.ax, p.bx)
    g.items[#g.items + 1] = p
  end
  -- A stub that leaves a node at x and a stub that enters another node at the same x must not overlap, or the two
  -- lines read as one: the entering piece runs on a lower track than the leaving one.
  for _, g in ipairs(order) do
    g.srcX, g.dstX, g.before, g.waits = {}, {}, {}, 0
    for _, p in ipairs(g.items) do
      g.srcX[p.ax], g.dstX[p.bx] = true, true
    end
  end
  for _, g in ipairs(order) do
    for _, h in ipairs(order) do
      if g ~= h then
        for x in pairs(g.srcX) do
          if h.dstX[x] and not g.before[h] then
            g.before[h] = true
            h.waits = h.waits + 1
          end
        end
      end
    end
  end
  local function first(a, b)
    if a.lo ~= b.lo then
      return a.lo < b.lo
    end
    return a.hi < b.hi
  end
  local tracks, pending = {}, {}
  for i, g in ipairs(order) do
    pending[i] = g
    g.min = 1
  end
  while #pending > 0 do
    -- the next group is the leftmost one nothing waits for (a cycle of constraints falls back to the leftmost)
    local pick
    for _, g in ipairs(pending) do
      if
        not pick
        or (g.waits == 0) ~= (pick.waits == 0) and g.waits == 0
        or (g.waits == 0) == (pick.waits == 0) and first(g, pick)
      then
        pick = g
      end
    end
    for i, g in ipairs(pending) do
      if g == pick then
        table.remove(pending, i)
        break
      end
    end
    local t = pick.min
    while true do
      local ok = true
      for _, other in ipairs(tracks[t] or {}) do
        if pick.lo <= other.hi + 6 and other.lo <= pick.hi + 6 then
          ok = false
          break
        end
      end
      if ok then
        break
      end
      t = t + 1
    end
    tracks[t] = tracks[t] or {}
    tracks[t][#tracks[t] + 1] = pick
    for _, p in ipairs(pick.items) do
      p.track = t
    end
    for h in pairs(pick.before) do
      h.waits = h.waits - 1
      h.min = math.max(h.min, t + 1)
    end
  end
  return #tracks
end

-- opts: nodeW, nodeH, gapX, gapY (between two rows), laneW, groupGap (between two chains), sectionGap, goalPad.
-- Returns { nodes = { { id, layer, col, x, y, w, h, section, count, members } },
-- edges = { { from, to, any, points, decor } } (to = "goal" for the connectors into the goal row),
-- goal = { x, y, w, h, ends } or nil, labels = { { id = "more"|"dungeon", x, y } }, width, height, layers, crossings }.
function QL.TreeLayout(graph, opts)
  opts = opts or {}
  local o = {
    w = opts.nodeW or 160,
    h = opts.nodeH or 34,
    gx = opts.gapX or 14,
    gy = opts.gapY or 28,
    lane = opts.laneW or 14,
  }
  local groupGap, sectionGap, goalPad, titleH = opts.groupGap or 28, opts.sectionGap or 48, opts.goalPad or 16, 26
  local sideGap = 2 * o.gx
  local rowH = o.h + o.gy
  local rank = {}
  for i, node in ipairs(graph.nodes) do
    rank[node.id] = i
  end

  -- Quests that repeat (same title, side, level and the same steps around them) are drawn as one node.
  local skip, members = {}, {}
  local groups, gorder = {}, {}
  for _, node in ipairs(graph.nodes) do
    local s = node.step
    if s.kind == "quest" and s.titleKey and not s.chain then
      local around, levels = {}, {}
      for _, key in ipairs({ "pre", "preAny" }) do
        for _, p in ipairs(node[key]) do
          local ps = graph.byId[p].step
          if ps.kind == "level" and #graph.succ[p] == 1 then
            around[#around + 1] = key .. ":level" .. (ps.level or 0)
            levels[#levels + 1] = p
          else
            around[#around + 1] = key .. ":" .. p
          end
        end
      end
      for _, to in ipairs(graph.succ[node.id]) do
        around[#around + 1] = "next:" .. to
      end
      table.sort(around)
      local key = (s.side or "") .. "|" .. s.titleKey .. "|" .. table.concat(around, ",")
      local g = groups[key]
      if not g then
        g = { ids = {}, levels = {} }
        groups[key] = g
        gorder[#gorder + 1] = g
      end
      g.ids[#g.ids + 1] = node.id
      g.levels[#g.levels + 1] = levels
    end
  end
  for _, g in ipairs(gorder) do
    if #g.ids > 1 then
      members[g.ids[1]] = g.ids
      for i = 2, #g.ids do
        skip[g.ids[i]] = true
        for _, l in ipairs(g.levels[i]) do
          skip[l] = true
        end
      end
    end
  end

  -- Sections: access chain steps, the steps of the goal row (optional reminders inside the dungeon) and the rest.
  local kindOf = {}
  local sections = { access = { ids = {}, edges = {} }, more = { ids = {}, edges = {} } }
  local sideIds = {}
  for _, node in ipairs(graph.nodes) do
    if not skip[node.id] then
      local s = node.step
      if s.chain and s.optional and s.inDungeon then
        kindOf[node.id] = "side"
        sideIds[#sideIds + 1] = node.id
      else
        kindOf[node.id] = s.chain and "access" or "more"
        local sec = sections[kindOf[node.id]]
        sec.ids[#sec.ids + 1] = node.id
      end
    end
  end
  -- A connector that leaves its section is not drawn (the state of the step still reads it).
  for _, e in ipairs(graph.edges) do
    local k = kindOf[e.from]
    if k and k == kindOf[e.to] and sections[k] then
      table.insert(sections[k].edges, { from = e.from, to = e.to, any = e.any })
    end
  end

  local function buildSection(ids, edges, sides, withGoal)
    local function step(id)
      return graph.byId[id].step
    end
    local hasIn = {}
    for _, e in ipairs(edges) do
      hasIn[e.to] = true
    end
    -- The root is the lowest level the section asks for; the level steps of the same height are the same node.
    local rootId
    for _, id in ipairs(ids) do
      local s = step(id)
      if s.kind == "level" and not hasIn[id] and (not rootId or (s.level or 0) < (step(rootId).level or 0)) then
        rootId = id
      end
    end
    local list, mapped = {}, {}
    for _, id in ipairs(ids) do
      local s = step(id)
      if rootId and id ~= rootId and s.kind == "level" and not hasIn[id] and (s.level or 0) == step(rootId).level then
        mapped[id] = rootId
      else
        list[#list + 1] = id
      end
    end
    local seen, chainEdges, rootTo = {}, {}, {}
    for _, e in ipairs(edges) do
      local from = mapped[e.from] or e.from
      local key = from .. ">" .. e.to
      if not seen[key] then
        seen[key] = true
        local copy = { from = from, to = e.to, any = e.any }
        if from == rootId then
          rootTo[e.to] = copy
        else
          chainEdges[#chainEdges + 1] = copy
        end
      end
    end
    local chainIn = {}
    for _, e in ipairs(chainEdges) do
      chainIn[e.to] = true
    end
    local nodeIds, rootEdges = {}, {}
    for _, id in ipairs(list) do
      if id ~= rootId then
        nodeIds[#nodeIds + 1] = id
        -- only the start of a chain hangs from the root
        if rootId and not chainIn[id] then
          rootEdges[#rootEdges + 1] = rootTo[id] or { from = rootId, to = id, any = false }
        end
      end
    end

    local comps = chainsOf(nodeIds, chainEdges, rank)
    local rows, crossingsTotal = 0, 0
    for _, comp in ipairs(comps) do
      comp.terminals = {}
      if withGoal then
        local leaves = {}
        for _, e in ipairs(comp.edges) do
          leaves[e.from] = true
        end
        local sink = "\0sink" .. comp.first
        comp.sink = sink
        comp.virtual[sink] = true
        for _, id in ipairs(comp.ids) do
          if not leaves[id] then
            comp.terminals[#comp.terminals + 1] = id
          end
        end
        for _, id in ipairs(comp.terminals) do
          comp.edges[#comp.edges + 1] = { from = id, to = sink, sinkEdge = true }
        end
        comp.ids[#comp.ids + 1] = sink
      end
      comp.layout = layoutChain(comp, o)
      comp.rows = #comp.layout.layers - (comp.sink and 1 or 0)
      rows = math.max(rows, comp.rows)
      crossingsTotal = crossingsTotal + comp.layout.crossings
    end

    -- Rows: the root, the rows of the chains, the goal row.
    local base = rootId and 1 or 0
    local function rowY(r)
      return r * rowH
    end
    local busTop = rowY(base + rows - 1) + o.h
    local busGap = o.gy + goalPad
    local goalY = (rows > 0 or base > 0) and (busTop + busGap) or 0
    local function gapOf(top)
      return (withGoal and top == busTop) and busGap or o.gy
    end

    local pos, nodes, x0 = {}, {}, 0
    for _, comp in ipairs(comps) do
      local lay = comp.layout
      for li, l in ipairs(lay.layers) do
        for i, id in ipairs(l) do
          local w = lay.widthOf(id)
          local real = not (lay.dummies[id] or comp.virtual[id])
          pos[id] = { x = x0 + lay.cx[id] - w / 2, y = rowY(base + li - 1), w = w, h = real and o.h or 0 }
          if real then
            nodes[#nodes + 1] = { id = id, layer = base + li - 1, col = i - 1 }
          end
        end
      end
      x0 = x0 + lay.width + groupGap
    end
    local function centre(p)
      return p.x + p.w / 2
    end
    local rootCx = 0
    if rootId then
      local lo, hi = math.huge, -math.huge
      for _, e in ipairs(rootEdges) do
        lo, hi = math.min(lo, centre(pos[e.to])), math.max(hi, centre(pos[e.to]))
      end
      if lo <= hi then
        rootCx = (lo + hi) / 2
      end
      pos[rootId] = { x = rootCx - o.w / 2, y = rowY(0), w = o.w, h = o.h }
      table.insert(nodes, 1, { id = rootId, layer = 0, col = 0 })
    end
    local goal, goalPt
    if withGoal then
      local lo, hi = math.huge, -math.huge
      for _, comp in ipairs(comps) do
        local c = centre(pos[comp.sink])
        lo, hi = math.min(lo, c), math.max(hi, c)
      end
      local cx = lo <= hi and (lo + hi) / 2 or rootCx
      goal = { x = cx - o.w / 2, y = goalY, w = o.w, h = o.h, ends = {} }
      goalPt = { id = "\0goal", cx = cx, y = goalY, h = o.h, goal = true }
    end

    local function pt(id)
      local p = pos[id]
      return { id = id, cx = centre(p), y = p.y, h = p.h }
    end
    local paths = {}
    local function addPath(rec, chain)
      local pts = {}
      for i, id in ipairs(chain) do
        pts[i] = pt(id)
      end
      paths[#paths + 1] = { rec = rec, pts = pts }
      return pts
    end
    for _, e in ipairs(rootEdges) do
      addPath({ from = e.from, to = e.to, any = e.any }, { rootId, e.to })
    end
    for _, comp in ipairs(comps) do
      for ei, e in ipairs(comp.edges) do
        local chain = comp.layout.paths[ei]
        if e.sinkEdge then
          local pts = addPath({ from = e.from, to = "goal", any = false }, chain)
          if comp.rows == rows then
            pts[#pts] = goalPt
          else
            pts[#pts + 1] = goalPt
          end
          goal.ends[#goal.ends + 1] = e.from
        else
          addPath({ from = e.from, to = e.to, any = e.any }, chain)
        end
      end
    end

    local gapPieces = {}
    for _, p in ipairs(paths) do
      p.pieces = {}
      for i = 1, #p.pts - 1 do
        local a, b = p.pts[i], p.pts[i + 1]
        local top = b.goal and busTop or (a.y + o.h)
        local piece = { a = a.id, b = b.id, ax = a.cx, bx = b.cx, top = top, key = tostring(top) }
        p.pieces[i] = piece
        if math.abs(a.cx - b.cx) > 0.01 then
          gapPieces[piece.key] = gapPieces[piece.key] or {}
          table.insert(gapPieces[piece.key], piece)
        end
      end
    end
    local trackCount = {}
    for key, pieces in pairs(gapPieces) do
      trackCount[key] = assignTracks(pieces)
    end

    local edgesOut = {}
    for _, p in ipairs(paths) do
      local pts = {}
      local function add(px, py)
        local n = #pts
        if n > 0 and pts[n][1] == px and pts[n][2] == py then
          return
        end
        if n > 1 and ((pts[n][1] == px and pts[n - 1][1] == px) or (pts[n][2] == py and pts[n - 1][2] == py)) then
          pts[n] = { px, py }
          return
        end
        pts[n + 1] = { px, py }
      end
      for i, piece in ipairs(p.pieces) do
        local a, b = p.pts[i], p.pts[i + 1]
        add(a.cx, a.y + a.h)
        if piece.track then
          local ty = piece.top + gapOf(piece.top) * piece.track / (trackCount[piece.key] + 1)
          add(a.cx, ty)
          add(b.cx, ty)
        end
        add(b.cx, b.y)
      end
      edgesOut[#edgesOut + 1] = { from = p.rec.from, to = p.rec.to, any = p.rec.any, points = pts }
    end

    -- The reminders inside the dungeon sit left of the goal, each linked to the next one and the last to the goal.
    local labels = {}
    if goal then
      local right = goal.x
      for i = #sides, 1, -1 do
        local x = right - sideGap - o.w
        pos[sides[i]] = { x = x, y = goalY, w = o.w, h = o.h }
        table.insert(nodes, { id = sides[i], layer = base + rows, col = i - 1 })
        local target = i == #sides and "goal" or sides[i + 1]
        edgesOut[#edgesOut + 1] = {
          from = sides[i],
          to = target,
          any = false,
          decor = true,
          points = { { x + o.w, goalY + o.h / 2 }, { right, goalY + o.h / 2 } },
        }
        right = x
      end
      if #sides > 0 then
        labels[1] = { id = "dungeon", x = right, y = goalY - 14 }
      end
    end

    local minX, maxX, maxY = math.huge, -math.huge, 0
    local function see(x, y)
      minX, maxX, maxY = math.min(minX, x), math.max(maxX, x), math.max(maxY, y)
    end
    for _, n in ipairs(nodes) do
      local p = pos[n.id]
      n.x, n.y, n.w, n.h, n.section = p.x, p.y, o.w, o.h, withGoal and "access" or "more"
      n.count, n.members = members[n.id] and #members[n.id] or nil, members[n.id]
      see(p.x, p.y + o.h)
      see(p.x + o.w, p.y + o.h)
    end
    if goal then
      see(goal.x, goal.y + o.h)
      see(goal.x + o.w, goal.y + o.h)
    end
    for _, e in ipairs(edgesOut) do
      for _, q in ipairs(e.points) do
        see(q[1], q[2])
      end
    end
    for _, l in ipairs(labels) do
      see(l.x, l.y)
    end
    if minX == math.huge then
      minX, maxX = 0, 0
    end
    return {
      nodes = nodes,
      edges = edgesOut,
      goal = goal,
      labels = labels,
      shiftX = -minX,
      width = maxX - minX,
      height = maxY,
      rows = base + rows + (goal and 1 or 0),
      crossings = crossingsTotal,
    }
  end

  local built = {}
  if #sections.access.ids + #sideIds > 0 then
    built[#built + 1] = buildSection(sections.access.ids, sections.access.edges, sideIds, true)
  end
  if #sections.more.ids > 0 then
    local res = buildSection(sections.more.ids, sections.more.edges, {}, false)
    res.title = #built > 0
    built[#built + 1] = res
  end

  local out = { nodes = {}, edges = {}, labels = {}, goal = nil, width = 0, height = 0, layers = 0, crossings = 0 }
  for _, res in ipairs(built) do
    out.width = math.max(out.width, res.width)
  end
  local y = 0
  for _, res in ipairs(built) do
    if res.title then
      y = y + sectionGap
      out.labels[#out.labels + 1] = { id = "more", x = 0, y = y }
      y = y + titleH
    end
    local dx, dy = res.shiftX + (out.width - res.width) / 2, y
    for _, n in ipairs(res.nodes) do
      n.x, n.y = n.x + dx, n.y + dy
      out.nodes[#out.nodes + 1] = n
    end
    for _, e in ipairs(res.edges) do
      for _, q in ipairs(e.points) do
        q[1], q[2] = q[1] + dx, q[2] + dy
      end
      out.edges[#out.edges + 1] = e
    end
    for _, l in ipairs(res.labels) do
      l.x, l.y = l.x + dx, l.y + dy
      out.labels[#out.labels + 1] = l
    end
    if res.goal then
      res.goal.x, res.goal.y = res.goal.x + dx, res.goal.y + dy
      out.goal = res.goal
    end
    out.layers = math.max(out.layers, res.rows)
    out.crossings = out.crossings + res.crossings
    y = y + res.height
  end
  out.height = y
  return out
end

-- States --------------------------------------------------------------------------------------------------

QL.DONE, QL.ACTIVE, QL.AVAILABLE, QL.LOCKED = "done", "active", "available", "locked"
QL.IGNORED, QL.UNKNOWN = "ignored", "unknown"

-- The own check of a step: true, false, or nil when the data is not readable.
-- env = { quests = { [questId] = bool|nil }, log = { [questId] = true }, items = { [itemId] = count|nil },
--         kills = { [stepId or npcId] = true }, level = number|nil, standing = { [factionId] = number|nil },
--         ignored = { [stepId] = true }, killsKnown = bool }
local function own(step, env)
  local k = step.kind
  if k == "quest" or (k == "interact" and step.quest) then
    local done = (env.quests or {})[step.quest]
    -- the accept step of a quest is done once the quest is in the log
    if done ~= true and step.phase == "accept" and (env.log or {})[step.quest] then
      return true
    end
    return done
  elseif k == "item" then
    local n = (env.items or {})[step.item]
    if n == nil then
      return nil
    end
    return n > 0
  elseif k == "kill" then
    local kills = env.kills or {}
    if kills[step.id] or (step.npc and kills[step.npc]) then
      return true
    end
    if env.killsKnown == false then
      return nil
    end
    return false
  elseif k == "level" then
    if env.level == nil then
      return nil
    end
    return env.level >= (step.level or 0)
  elseif k == "rep" then
    local v = (env.standing or {})[step.faction]
    if v == nil then
      return nil
    end
    return v >= (step.standing or 0)
  end
  return false
end

-- Returns { [stepId] = state }.
function QL.States(graph, env)
  env = env or {}
  local order = graph.order
  local eff = {}
  -- Later steps done imply earlier quests (not through "one of" edges, those leave open which one).
  for i = #order, 1, -1 do
    local id = order[i]
    local step = graph.byId[id].step
    local v = own(step, env)
    if v ~= true then
      for _, s in ipairs(graph.succ[id]) do
        local sn = graph.byId[s]
        local strict = false
        for _, p in ipairs(sn.pre) do
          strict = strict or p == id
        end
        if strict and sn.step.kind == "quest" and eff[s] == true then
          v = true
          break
        end
      end
    end
    eff[id] = v
  end

  local ignored = env.ignored or {}
  local states = {}
  -- satisfied: true, false or nil (unknown)
  local function satisfied(id)
    if ignored[id] or states[id] == QL.DONE then
      return true
    end
    if states[id] == QL.UNKNOWN then
      return nil
    end
    return false
  end
  for _, id in ipairs(order) do
    local node = graph.byId[id]
    local step = node.step
    local state
    if ignored[id] then
      state = QL.IGNORED
    elseif eff[id] == true then
      state = QL.DONE
    elseif eff[id] == nil then
      state = QL.UNKNOWN
    elseif step.quest and (env.log or {})[step.quest] then
      state = QL.ACTIVE
    else
      local ok = true
      for _, p in ipairs(node.pre) do
        local s = satisfied(p)
        if s == nil then
          ok = nil
        elseif s == false and ok ~= nil then
          ok = false
        end
      end
      if #node.preAny > 0 then
        local any, unk = false, false
        for _, p in ipairs(node.preAny) do
          local s = satisfied(p)
          any = any or s == true
          unk = unk or s == nil
        end
        if not any then
          ok = (unk and ok ~= false) and nil or false
        end
      end
      if ok and step.kind ~= "level" and step.level then
        if env.level == nil then
          ok = nil
        elseif env.level < step.level then
          ok = false
        end
      end
      state = ok == nil and QL.UNKNOWN or (ok and QL.AVAILABLE or QL.LOCKED)
    end
    states[id] = state
  end
  return states
end

-- The steps to do next: available, not optional, in list order. includeActive adds the quests in the log (first).
function QL.NextSteps(graph, states, includeActive)
  local active, avail = {}, {}
  for _, id in ipairs(graph.order) do
    local s, step = states[id], graph.byId[id].step
    if s == QL.AVAILABLE and not step.optional then
      avail[#avail + 1] = id
    elseif includeActive and s == QL.ACTIVE then
      active[#active + 1] = id
    end
  end
  for _, id in ipairs(avail) do
    active[#active + 1] = id
  end
  return active
end

-- { done, total } without ignored and optional steps.
function QL.Progress(graph, states)
  local done, total = 0, 0
  for _, node in ipairs(graph.nodes) do
    local s = states[node.id]
    if s ~= QL.IGNORED and not node.step.optional then
      total = total + 1
      if s == QL.DONE then
        done = done + 1
      end
    end
  end
  return { done = done, total = total }
end

-- Quest steps ----------------------------------------------------------------------------------------------

QL.MAX_QUEST_STEPS = 300

local function idsOf(list)
  local out = {}
  for _, id in ipairs(type(list) == "table" and list or {}) do
    if type(id) == "number" and id >= 1 and id == math.floor(id) then
      out[#out + 1] = id
    end
  end
  return out
end

local function has(list, id)
  for _, v in ipairs(list) do
    if v == id then
      return true
    end
  end
  return false
end

-- Steps of every quest of an instance (its list `q`) and of the chains around them: the prequests (`pre`, `preAny`)
-- and the follow-ups (`nxt`), also when they are listed in another instance. One step per quest, id "q<quest id>".
-- opts.byId = ns.QuestChainLogic.Index(inst), opts.access = set of quest ids that are access quests (marked
-- `access` on the step). A step is in the dungeon when its quest is one of the instance and starts or is done there.
function QL.QuestSteps(inst, opts)
  opts = opts or {}
  local QC = ns.QuestChainLogic
  local byId = opts.byId or QC.Index(inst)
  local access = opts.access or {}
  local listed, included, order = {}, {}, {}
  local function add(id)
    if not included[id] and byId[id] and #order < QL.MAX_QUEST_STEPS then
      included[id] = true
      order[#order + 1] = id
    end
  end
  for _, q in ipairs(inst and inst.q or {}) do
    if type(q) == "table" and type(q.id) == "number" then
      listed[q.id] = true
      add(q.id)
    end
  end
  local at = 1
  while at <= #order do
    local q = byId[order[at]].quest
    at = at + 1
    for _, key in ipairs({ "pre", "preAny", "nxt" }) do
      for _, id in ipairs(idsOf(q[key])) do
        add(id)
      end
    end
  end
  -- A follow-up (`nxt`) that does not name its predecessor itself gets it as a prerequisite.
  local derived = {}
  for _, id in ipairs(order) do
    for _, to in ipairs(idsOf(byId[id].quest.nxt)) do
      local target = included[to] and to ~= id and byId[to].quest or nil
      if target and not has(idsOf(target.pre), id) and not has(idsOf(target.preAny), id) then
        derived[to] = derived[to] or {}
        derived[to][#derived[to] + 1] = id
      end
    end
  end
  table.sort(order, function(a, b)
    local la, lb = byId[a].quest.l or 0, byId[b].quest.l or 0
    return la ~= lb and la < lb or (la == lb and a < b)
  end)
  local function named(list)
    local out = {}
    for _, id in ipairs(list) do
      if included[id] then
        out[#out + 1] = "q" .. id
      end
    end
    return out
  end
  local steps = {}
  for _, id in ipairs(order) do
    local q = byId[id].quest
    local pre, any = named(idsOf(q.pre)), named(idsOf(q.preAny))
    if #pre == 0 and #any == 0 and derived[id] then
      if #derived[id] == 1 then
        pre = named(derived[id])
      else
        any = named(derived[id])
      end
    end
    local inside = listed[id] and (q.ind == true or QC.StartsInside(inst, { quest = q, zone = q.sz }) == true) or nil
    -- The start of a chain shows the level it needs as a step of its own (not counted in the progress).
    local need = QC.MinLevel(q)
    local side = (q.f == "A" or q.f == "H") and q.f or nil
    if #pre == 0 and #any == 0 and need and need > 1 then
      steps[#steps + 1] = {
        id = "l" .. id,
        kind = "level",
        level = need,
        pre = {},
        preAny = {},
        side = side,
        optional = true,
      }
      pre = { "l" .. id }
    end
    steps[#steps + 1] = {
      id = "q" .. id,
      kind = "quest",
      quest = id,
      pre = pre,
      preAny = any,
      side = side,
      inDungeon = inside,
      access = access[id] or nil,
      titleKey = type(q.n) == "table" and q.n.en or nil,
    }
  end
  return steps
end

-- The access steps (AccessLogic.Steps) joined with the quest steps of the instance: a quest the access chain knows
-- takes its place there (the chain also holds the objectives and the quests the instance data lacks), the other
-- quest steps stay and point at the access step of their prerequisite (its turn in step, the one of their side when
-- it is split).
function QL.WithAccess(steps, access)
  if type(access) ~= "table" or #access == 0 then
    return steps
  end
  local byQuest, used, out = {}, {}, {}
  for _, a in ipairs(access) do
    if a.quest and a.phase ~= "accept" then
      byQuest[a.quest] = byQuest[a.quest] or {}
      table.insert(byQuest[a.quest], a)
    end
    used[a.id] = true
  end
  local replaced, inside, quests = {}, {}, {}
  for _, s in ipairs(steps) do
    if s.kind == "quest" and byQuest[s.quest] then
      replaced[s.id] = byQuest[s.quest]
      inside[s.quest] = s.inDungeon
      quests[s.quest] = s
    end
  end
  for _, s in ipairs(steps) do
    local quest = s.kind == "level" and tonumber(string.match(s.id, "^l(%d+)$"))
    if quest and replaced["q" .. quest] then
      replaced[s.id] = {}
    end
  end
  local function rewrite(list, side)
    local mapped, seen = {}, {}
    local function put(id)
      if not seen[id] then
        seen[id] = true
        mapped[#mapped + 1] = id
      end
    end
    for _, p in ipairs(list or {}) do
      local to = replaced[p]
      if not to then
        put(p)
      else
        local before = #mapped
        for _, a in ipairs(to) do
          if not (a.side and side and a.side ~= side) then
            put(a.id)
          end
        end
        if #mapped == before then
          for _, a in ipairs(to) do
            put(a.id)
          end
        end
      end
    end
    return mapped
  end
  for _, a in ipairs(access) do
    local copy = {}
    for k, v in pairs(a) do
      copy[k] = v
    end
    copy.access = a.quest and true or nil
    copy.chain = true
    copy.side = a.side or (a.quest and quests[a.quest] and quests[a.quest].side) or nil
    copy.inDungeon = (a.inDungeon or inside[a.quest]) and true or nil
    local owner = a.quest and quests[a.quest]
    -- The start of an access chain keeps the prerequisites the instance data names for the quest.
    if owner and a.phase ~= "turnin" and not (a.pre and #a.pre > 0) and not (a.preAny and #a.preAny > 0) then
      copy.pre, copy.preAny = rewrite(owner.pre, a.side), rewrite(owner.preAny, a.side)
    end
    out[#out + 1] = copy
  end
  for _, s in ipairs(steps) do
    if not replaced[s.id] and not used[s.id] then
      local copy = {}
      for k, v in pairs(s) do
        copy[k] = v
      end
      copy.pre = rewrite(s.pre, s.side)
      copy.preAny = rewrite(s.preAny, s.side)
      out[#out + 1] = copy
    end
  end
  return out
end
