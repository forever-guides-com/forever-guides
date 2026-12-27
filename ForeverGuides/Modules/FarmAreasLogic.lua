-- Spawn areas of creatures on the world map, pure side (no frames, no client calls): which creatures an item
-- marks, the grid cells merged into few rectangles, the projection of a zone rectangle onto a continent or world
-- map, the minimum size on the screen and the hit test for the hover text. The frames are Modules/FarmAreas.lua.
local _, ns = ...

local FA = {}
ns.FarmAreasLogic = FA

-- Creatures one item marks at most, and the edge a rectangle keeps on the screen in px (zoomed far out).
FA.MAX_MOBS = 8
FA.MIN_PX = 6

-- Enum.UIMapType values of the maps that show zones as parts: cosmic, world, continent.
local WIDE = { [0] = true, [1] = true, [2] = true }

function FA.IsWide(mapType)
  return WIDE[mapType] == true
end

-- True when the data has spawn cells for the creature on some map.
function FA.HasAreas(D, mobId)
  local mob = D.Mob(mobId)
  for _, packed in pairs(mob and mob.areas or {}) do
    if packed ~= "" then
      return true
    end
  end
  return false
end

-- The mobs of an item that stand in the open world and have spawn cells, in the order of D.Sources (known rate
-- first, then the higher one): { { id, rate } }, at most cap.
function FA.MobsForItem(D, itemId, cap)
  local out = {}
  for _, source in ipairs(D.Sources(itemId)) do
    if source.kind == "mob" and not source.dungeon and FA.HasAreas(D, source.id) then
      out[#out + 1] = { id = source.id, rate = source.rate }
      if #out >= (cap or FA.MAX_MOBS) then
        break
      end
    end
  end
  return out
end

-- Zones where creatures drop the item, the best rate first: { { map, mobId, rate, mobs = { { id, rate } },
-- minLevel, maxLevel, spot = { map, x, y } } }. mobId and rate are those of the best creature of the zone, spot
-- is its strongest cell (the nearest strong one when here = { map, x, y } stands on that zone). Empty for items
-- that only come from vendors, quests, objects or dungeons.
FA.MAX_ZONES = 64

function FA.ZonesForItem(D, itemId, here)
  local out, byZone = {}, {}
  for _, entry in ipairs(FA.MobsForItem(D, itemId, FA.MAX_ZONES)) do
    local mob = D.Mob(entry.id)
    for _, zone in ipairs(mob and mob.zones or {}) do
      local row = byZone[zone]
      if not row then
        local spot = ns.FarmPageLogic.SpotIn(D, entry.id, zone, here)
        if spot then
          row = { map = zone, mobId = entry.id, rate = entry.rate, mobs = {}, spot = spot }
          byZone[zone] = row
          out[#out + 1] = row
        end
      end
      if row then
        row.mobs[#row.mobs + 1] = { id = entry.id, rate = entry.rate }
        local low, high = mob.minLevel or 0, mob.maxLevel or 0
        row.minLevel = row.minLevel and math.min(row.minLevel, low) or low
        row.maxLevel = row.maxLevel and math.max(row.maxLevel, high) or high
      end
    end
  end
  return out
end

-- Grid cells ({ col, row }) merged into rectangles in fractions { x0, y0, x1, y1 }: runs of a row first, a run
-- that repeats the columns of the run above grows that rectangle downwards. Duplicates count once.
function FA.Merge(cells, grid)
  grid = grid or 20
  local byRow, seen = {}, {}
  for _, cell in ipairs(cells) do
    local key = cell.row * grid + cell.col
    if not seen[key] then
      seen[key] = true
      local list = byRow[cell.row]
      if not list then
        list = {}
        byRow[cell.row] = list
      end
      list[#list + 1] = cell.col
    end
  end
  local rows = {}
  for row in pairs(byRow) do
    rows[#rows + 1] = row
  end
  table.sort(rows)
  local out, open, last = {}, {}, nil
  for _, row in ipairs(rows) do
    local cols = byRow[row]
    table.sort(cols)
    local nextOpen = {}
    local from, prev
    local function close()
      if from then
        local key = from .. ":" .. prev
        local rect = last == row - 1 and open[key]
        if not rect then
          rect = { c0 = from, c1 = prev, r0 = row }
          out[#out + 1] = rect
        end
        rect.r1 = row
        nextOpen[key] = rect
      end
    end
    for _, col in ipairs(cols) do
      if from and col == prev + 1 then
        prev = col
      else
        close()
        from, prev = col, col
      end
    end
    close()
    open, last = nextOpen, row
  end
  for i, r in ipairs(out) do
    out[i] = { x0 = r.c0 / grid, y0 = r.r0 / grid, x1 = (r.c1 + 1) / grid, y1 = (r.r1 + 1) / grid }
  end
  return out
end

-- A rectangle of a zone map placed on another map: onto = { left, right, top, bottom } of the zone on it.
function FA.Project(rect, onto)
  if not onto then
    return rect
  end
  local w, h = onto.right - onto.left, onto.bottom - onto.top
  return {
    x0 = onto.left + rect.x0 * w,
    y0 = onto.top + rect.y0 * h,
    x1 = onto.left + rect.x1 * w,
    y1 = onto.top + rect.y1 * h,
  }
end

-- At least minW by minH (fractions of the canvas), grown around the middle.
function FA.Expand(rect, minW, minH)
  local x0, y0, x1, y1 = rect.x0, rect.y0, rect.x1, rect.y1
  if x1 - x0 < minW then
    local mid = (x0 + x1) / 2
    x0, x1 = mid - minW / 2, mid + minW / 2
  end
  if y1 - y0 < minH then
    local mid = (y0 + y1) / 2
    y0, y1 = mid - minH / 2, mid + minH / 2
  end
  return { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
end

-- The minimum size as fractions of a canvas of w by h units that shows `unit` canvas units per screen px.
function FA.MinFractions(w, h, unit)
  return FA.MIN_PX * unit / w, FA.MIN_PX * unit / h
end

-- Outer outline of the union of rectangles ({ x0, y0, x1, y1 } fractions): straight segments { x0, y0, x1, y1 }
-- (horizontal: y0 == y1, vertical: x0 == x1) where covered and uncovered area meet. Touching and overlapping
-- rectangles leave no inner lines; collinear pieces are merged into runs.
local function snap(v)
  return math.floor(v * 1e6 + 0.5) / 1e6
end

function FA.Edges(rects)
  local xs, ys, seenX, seenY = {}, {}, {}, {}
  local function add(list, seen, v)
    if not seen[v] then
      seen[v] = true
      list[#list + 1] = v
    end
  end
  local boxes = {}
  for _, r in ipairs(rects) do
    local b = { snap(r.x0), snap(r.y0), snap(r.x1), snap(r.y1) }
    if b[3] > b[1] and b[4] > b[2] then
      boxes[#boxes + 1] = b
      add(xs, seenX, b[1])
      add(xs, seenX, b[3])
      add(ys, seenY, b[2])
      add(ys, seenY, b[4])
    end
  end
  table.sort(xs)
  table.sort(ys)
  local ix, iy = {}, {}
  for i, v in ipairs(xs) do
    ix[v] = i
  end
  for j, v in ipairs(ys) do
    iy[v] = j
  end
  -- cover[j][i]: the cell between xs[i], xs[i + 1] and ys[j], ys[j + 1] lies in some rectangle
  local cover = {}
  for j = 0, #ys + 1 do
    cover[j] = {}
  end
  for _, b in ipairs(boxes) do
    for j = iy[b[2]], iy[b[4]] - 1 do
      for i = ix[b[1]], ix[b[3]] - 1 do
        cover[j][i] = true
      end
    end
  end
  local out = {}
  -- Horizontal lines at ys[j] between the rows j - 1 and j, one run per stretch of columns.
  for j = 1, #ys do
    local from
    for i = 1, #xs do
      local edge = i < #xs and (cover[j - 1][i] == true) ~= (cover[j][i] == true)
      if edge and not from then
        from = i
      elseif not edge and from then
        out[#out + 1] = { x0 = xs[from], y0 = ys[j], x1 = xs[i], y1 = ys[j] }
        from = nil
      end
    end
  end
  for i = 1, #xs do
    local from
    for j = 1, #ys do
      local edge = j < #ys and (cover[j][i - 1] == true) ~= (cover[j][i] == true)
      if edge and not from then
        from = j
      elseif not edge and from then
        out[#out + 1] = { x0 = xs[i], y0 = ys[from], x1 = xs[i], y1 = ys[j] }
        from = nil
      end
    end
  end
  return out
end

-- What to draw for the map `mapId` (of the type mapType): marks = { { id, ... } } with `cells` as a function
-- (mobId, zoneId) -> cells and `zones` (mobId) -> { zoneId }; rectOf(zoneId, mapId) is the rectangle of a zone on
-- a wide map or nil. Result: { map, rects = { drawn rectangles of all creatures together },
-- marks = { { mark, rects } } for the hover text }. A zone map shows its own cells only.
function FA.Plan(marks, mapId, mapType, grid, cells, zones, rectOf)
  local wide = FA.IsWide(mapType)
  local plan = { map = mapId, rects = {}, marks = {} }
  local onto = {}
  local function target(zone)
    if not wide then
      return zone == mapId and { identity = true } or nil
    end
    if onto[zone] == nil then
      onto[zone] = rectOf(zone, mapId) or false
    end
    return onto[zone] or nil
  end
  local union, order = {}, {}
  for _, mark in ipairs(marks) do
    local entry = { mark = mark, rects = {} }
    plan.marks[#plan.marks + 1] = entry
    for _, zone in ipairs(zones(mark.id)) do
      local place = target(zone)
      local list = place and cells(mark.id, zone) or {}
      if #list > 0 then
        local rect = not place.identity and place or nil
        for _, r in ipairs(FA.Merge(list, grid)) do
          entry.rects[#entry.rects + 1] = FA.Project(r, rect)
        end
        if not union[zone] then
          union[zone], order[#order + 1] = {}, zone
        end
        for _, cell in ipairs(list) do
          table.insert(union[zone], cell)
        end
      end
    end
  end
  for _, zone in ipairs(order) do
    local place = target(zone)
    local rect = place and not place.identity and place or nil
    for _, r in ipairs(FA.Merge(union[zone], grid)) do
      plan.rects[#plan.rects + 1] = FA.Project(r, rect)
    end
  end
  return plan
end

-- The marks whose rectangles hold the point (fractions of the canvas), with the size the drawing keeps.
function FA.Hit(plan, nx, ny, minW, minH)
  local out = {}
  if type(nx) ~= "number" or type(ny) ~= "number" then
    return out
  end
  for _, entry in ipairs(plan and plan.marks or {}) do
    for _, rect in ipairs(entry.rects) do
      local r = FA.Expand(rect, minW or 0, minH or 0)
      if nx >= r.x0 and nx <= r.x1 and ny >= r.y0 and ny <= r.y1 then
        out[#out + 1] = entry.mark
        break
      end
    end
  end
  return out
end
