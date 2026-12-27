-- The disenchant block in item tooltips: the materials, their worth, the vendor and auction price of the item
-- and which of the three pays most. Rules and table are in DisenchantLogic; prices come from the auction price
-- source of the shopping list. Appended by InventoryTooltip, reads game data only and never asks the server.
local _, ns = ...
local L, DL = ns.L, ns.DisenchantLogic

local DT = {}
ns.DisenchantTooltip = DT

ns.AddLocale("enUS", {
  ["de.head"] = "Disenchant",
  ["de.value"] = "Disenchant value",
  ["de.noPrice"] = "no price",
  ["de.sell"] = "Vendor: %s, auction house: %s",
  ["de.sellVendor"] = "Vendor: %s",
  ["de.sellAuction"] = "Auction house: %s",
  ["de.missing"] = "Not every material price is known.",
  ["de.verdict.disenchant"] = "Disenchanting pays off",
  ["de.verdict.vendor"] = "Sell to a vendor",
  ["de.verdict.auction"] = "Sell on the auction house",
})
ns.AddLocale("deDE", {
  ["de.head"] = "Entzaubern",
  ["de.value"] = "Entzauberwert",
  ["de.noPrice"] = "kein Preis",
  ["de.sell"] = "Händler: %s, Auktionshaus: %s",
  ["de.sellVendor"] = "Händler: %s",
  ["de.sellAuction"] = "Auktionshaus: %s",
  ["de.missing"] = "Nicht jeder Materialpreis ist bekannt.",
  ["de.verdict.disenchant"] = "Entzaubern lohnt sich",
  ["de.verdict.vendor"] = "Beim Händler verkaufen",
  ["de.verdict.auction"] = "Im Auktionshaus verkaufen",
})

function DT.Enabled()
  return ns.TooltipTweaks.Option("disenchantTip") == true
end

local function fn(name)
  local c = rawget(_G, "C_Item")
  local f = type(c) == "table" and c[name] or rawget(_G, name)
  return type(f) == "function" and f or nil
end

local function plain(v, kind)
  local guard = rawget(_G, "canaccessvalue")
  if type(v) ~= kind then
    return false
  end
  if type(guard) == "function" then
    local ok, can = pcall(guard, v)
    return ok and can ~= false
  end
  return true
end

-- quality, item level, sell price and item class of a cached item; nil while the client has no data.
local function facts(link)
  local get = fn("GetItemInfo")
  if not get then
    return nil
  end
  local ok, _, _, quality, level, _, _, _, _, _, _, sell, classId = pcall(get, link)
  if ok and plain(quality, "number") and plain(level, "number") and plain(classId, "number") then
    return quality, level, plain(sell, "number") and sell or 0, classId
  end
  return nil
end

local function auctionPrice(id)
  local shop = ns.ProfessionShop
  if not (shop and shop.AuctionPrice) then
    return nil
  end
  local ok, unit = pcall(shop.AuctionPrice, id)
  return ok and type(unit) == "number" and unit > 0 and unit or nil
end

local function money(copper)
  return ns.CostLogic.Format(copper) or L["de.noPrice"]
end

local function range(m)
  return (m.min == m.max and tostring(m.min) or (m.min .. "-" .. m.max)) .. "x"
end

-- One decimal at most, a trailing ".0" dropped.
local function percent(chance)
  return (string.format("%.1f", chance):gsub("%.0$", "")) .. "%"
end

local function iconOf(id)
  local f = fn("GetItemIconByID")
  local ok, icon = pcall(function()
    return f and f(id)
  end)
  return ok and (type(icon) == "number" or type(icon) == "string") and icon or nil
end

local function materialName(id)
  local name = ns.ItemInfo.ColorName(ns.ItemInfo.name(id, nil, "#" .. id), ns.ItemInfo.quality(id))
  local icon = iconOf(id)
  return icon and string.format("|T%s:0|t %s", icon, name) or name
end

-- Lines for an item (header text first, then { left, right, text, kind }), nil when the block stays out.
-- kind is "material", "verdict" or "note"; unmarked lines are plain rows.
function DT.Lines(itemId, link)
  if not DT.Enabled() then
    return nil
  end
  local quality, level, vendor, classId = facts(link or itemId)
  local materials = quality and DL.Materials(classId, quality, level)
  if not materials then
    return nil
  end
  local lines = { L["de.head"] }
  for _, m in ipairs(materials) do
    local unit = auctionPrice(m.id)
    lines[#lines + 1] = {
      kind = "material",
      left = materialName(m.id),
      right = range(m) .. " " .. percent(m.chance) .. "  " .. (unit and money(unit) or ("|cff9d9d9d" .. L["de.noPrice"] .. "|r")),
    }
  end
  local expected, missing = DL.Expected(materials, auctionPrice)
  local known = missing < #materials
  lines[#lines + 1] = {
    left = L["de.value"],
    right = known and (money(expected) .. (missing > 0 and " ~" or "")) or L["de.noPrice"],
  }
  local auction = auctionPrice(itemId)
  local vendorText, auctionText = vendor > 0 and money(vendor), auction and money(auction)
  if vendorText or auctionText then
    local text = vendorText and auctionText and string.format(L["de.sell"], vendorText, auctionText)
      or string.format(vendorText and L["de.sellVendor"] or L["de.sellAuction"], vendorText or auctionText)
    lines[#lines + 1] = { text = text }
  end
  if missing > 0 then
    lines[#lines + 1] = { kind = "note", text = L["de.missing"] }
  end
  local verdict = DL.Verdict(known and expected or 0, vendor, auction)
  if verdict then
    lines[#lines + 1] = { kind = "verdict", text = L["de.verdict." .. verdict] }
  end
  return lines
end
