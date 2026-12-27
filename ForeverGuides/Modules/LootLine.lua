-- Our own loot and money lines of the chat, read with the client's own format strings so every language works.
-- Shared by the instance run (Modules/InstanceRun.lua) and the farm session (Modules/FarmSession.lua).
local _, ns = ...
local XL = ns.XpLogic

local LL = {}
ns.LootLine = LL

local ITEM_STRINGS = { "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF" }
-- The guild variant first: its plain sibling would swallow the tail.
local MONEY_STRINGS = { "YOU_LOOT_MONEY_GUILD", "LOOT_MONEY_SPLIT", "YOU_LOOT_MONEY" }
local COIN_STRINGS = { { "GOLD_AMOUNT", 10000 }, { "SILVER_AMOUNT", 100 }, { "COPPER_AMOUNT", 1 } }

local itemRows, moneyRows, coinRows

local function global(name)
  return rawget(_G, name)
end

-- { pattern, item capture, count capture or nil } per string the client has.
local function itemPatterns()
  if not itemRows then
    itemRows = {}
    for _, key in ipairs(ITEM_STRINGS) do
      local pattern, _, kinds = XL.FormatPattern(global(key))
      if pattern then
        local row = { pattern = pattern }
        for at, kind in ipairs(kinds) do
          if kind == "s" and not row.item then
            row.item = at
          elseif kind == "d" then
            row.count = at
          end
        end
        if row.item then
          itemRows[#itemRows + 1] = row
        end
      end
    end
  end
  return itemRows
end

-- The item id and the count of an own loot line, nil for any other line.
function LL.Item(line)
  if type(line) ~= "string" then
    return nil
  end
  for _, p in ipairs(itemPatterns()) do
    local found = { line:match(p.pattern) }
    if found[1] ~= nil then
      local id = tonumber(tostring(found[p.item]):match("item:(%d+)"))
      return id, p.count and tonumber(found[p.count]) or 1
    end
  end
end

local function moneyPatterns()
  if not moneyRows then
    moneyRows = {}
    for _, key in ipairs(MONEY_STRINGS) do
      local pattern = XL.FormatPattern(global(key))
      if pattern then
        moneyRows[#moneyRows + 1] = pattern
      end
    end
    coinRows = {}
    for _, coin in ipairs(COIN_STRINGS) do
      local pattern = XL.FormatPattern(global(coin[1]))
      if pattern then
        -- Unanchored: the amount sits inside the money text.
        coinRows[#coinRows + 1] = { pattern = pattern:sub(2, -2), unit = coin[2] }
      end
    end
  end
  return moneyRows
end

-- Copper of an own money loot line ("You loot 1 Gold, 20 Silver."), nil for any other line.
function LL.Money(line)
  if type(line) ~= "string" then
    return nil
  end
  for _, pattern in ipairs(moneyPatterns()) do
    local text = line:match(pattern)
    if text then
      local copper = 0
      for _, coin in ipairs(coinRows) do
        copper = copper + (tonumber(text:match(coin.pattern)) or 0) * coin.unit
      end
      return copper > 0 and copper or nil
    end
  end
end
