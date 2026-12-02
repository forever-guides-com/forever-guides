-- Free slots for the "bags full" alert, pure: counts the normal bags by bag type. A special bag (quiver,
-- herb, enchanting, reagent and the like) takes only its own items, so it does not count as room for loot.
-- The reader (Modules/AlertsBags.lua) gives the bag ids, the free slots with the bag type and the size.
local _, ns = ...

local B = {}
ns.BagFullLogic = B

-- reader.bags() -> list of bag ids, reader.free(bag) -> free, bagType (nil type = normal bag),
-- reader.size(bag) -> number of slots (optional). opts.includeSpecial counts every bag.
-- Returns free, total, or nil when no bag could be read.
function B.Collect(reader, opts)
  if type(reader) ~= "table" or type(reader.bags) ~= "function" or type(reader.free) ~= "function" then
    return nil
  end
  local all = type(opts) == "table" and opts.includeSpecial == true
  local free, total, read = 0, 0, 0
  for _, bag in ipairs(reader.bags()) do
    local n, kind = reader.free(bag)
    n = tonumber(n)
    if n and (all or kind == nil or kind == 0) then
      free, read = free + n, read + 1
      local size = type(reader.size) == "function" and tonumber(reader.size(bag)) or nil
      total = total + (size or 0)
    end
  end
  if read == 0 or (type(reader.size) == "function" and total == 0) then
    return nil
  end
  return free, total
end

-- Full means: free slots at or below the threshold (0 = no slot left).
function B.IsFull(free, threshold)
  return type(free) == "number" and free <= (tonumber(threshold) or 0)
end
