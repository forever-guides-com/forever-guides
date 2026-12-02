-- What a fish is worth: the vendor price from the game and the auction price from the price database of the
-- main add-on, else from the price add-on the player runs. No frames and no state; every source is optional
-- and a missing one gives nil, never an error.
local _, fish = ...
if not fish.FG then
  return
end

local P = {}
fish.Price = P

-- One source call that can fail or be absent: a positive number or nil.
local function ask(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, price = pcall(fn, ...)
  return ok and type(price) == "number" and price > 0 and price or nil
end

-- { vendor, ah, src } in copper per piece. vendor is nil until the client knows the item. ah is nil without a
-- known price; src says where it came from: "db" (own price database), "ext" (price add-on) or nil.
function P.Unit(itemId)
  local out = {}
  local game = fish.Game
  out.vendor = game and ask(game.SellPrice, itemId) or nil
  local db = rawget(fish.FG, "PriceDb")
  local ah = db and ask(db.Unit, itemId)
  if ah then
    out.ah, out.src = ah, "db"
  else
    local ext = rawget(fish.FG, "PriceSourceAddon")
    ah = ext and ask(ext.Unit, itemId)
    if ah then
      out.ah, out.src = ah, "ext"
    end
  end
  return out
end

-- A price function for the stats: price(itemId) -> copper or nil, for the source "vendor" or "ah".
function P.Fn(source)
  local field = source == "ah" and "ah" or "vendor"
  return function(itemId)
    return P.Unit(itemId)[field]
  end
end
