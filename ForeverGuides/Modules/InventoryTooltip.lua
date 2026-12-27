-- The inventory block under an item in every item tooltip: one line per character that owns it
-- (Modules/InventoryLogic.lua), then the price block (lowest, median and highest auction house price
-- with their dates, ProfessionShop.lua PriceLines). Only a post call (TooltipDataProcessor) or a script hook on the
-- tooltip frames, nothing of Blizzard's is replaced, so no taint. Tooltips are not protected,
-- the block is added in combat as well. The post call reaches every tooltip the client builds from
-- item data (bag, bank, merchant, auction, loot, bars, character and inspect frames, chat links,
-- compare tooltips, tooltips of other addons that use the client's tooltip frames). The addon's own
-- tooltips (W.Tooltip.Show) call T.AddForItem after they are built, so the block ends the tooltip.
local _, ns = ...
local Logic, Inv, Roster = ns.InventoryLogic, ns.Inventory, ns.CharRoster

local T = {}
ns.InventoryTooltip = T

-- Tooltip frames of the script fallback (clients without TooltipDataProcessor).
local FRAMES = {
  "GameTooltip",
  "ItemRefTooltip",
  "ShoppingTooltip1",
  "ShoppingTooltip2",
  "ItemRefShoppingTooltip1",
  "ItemRefShoppingTooltip2",
}

-- tooltip -> the data table (post call) or true (script, AddForItem) of the build that got its block.
local marked = setmetatable({}, { __mode = "k" })
-- Tooltips the addon is still filling: the hooks leave them alone until T.AddForItem adds the block.
local held = setmetatable({}, { __mode = "k" })
-- tooltip -> number of lines right after our block was added. A tooltip that has fewer lines at the
-- next hook call was rebuilt without OnTooltipCleared (another addon wiping and refilling it), so the
-- mark of the old build no longer means the block is there.
local blockLines = setmetatable({}, { __mode = "k" })
local hooked = {}
local cache

-- Lines per item (and per guild, the guild bank row depends on it) for CACHE_SECONDS, valid for one
-- snapshot version.
local CACHE_SECONDS = 30
local CACHE_MAX = 200
local lineCache, lineCount, lineVersion = {}, 0, nil

local function dropLines()
  lineCache, lineCount, lineVersion = {}, 0, nil
end

-- Price blocks per item and stack size, same lifetime rules.
local priceCache, priceCount = {}, 0

local function dropPrices()
  priceCache, priceCount = {}, 0
end

-- Crafting block of pattern items per item, same lifetime rules.
local craftCache, craftCount = {}, 0

local function dropCraft()
  craftCache, craftCount = {}, 0
end

-- All characters with their key, hidden flag and faction; the current one is always in.
local function characters()
  if cache then
    return cache
  end
  local list, current = Roster.List(), Roster.CurrentKey()
  local found = false
  for _, c in ipairs(list) do
    found = found or c.current
  end
  if current and not found then
    local ok, name, surname = pcall(UnitName, "player")
    local _, _, class = pcall(UnitClass, "player")
    list[#list + 1] = {
      key = current,
      display = (ok and Roster.JoinName(name, surname)) or current,
      class = class,
      current = true,
    }
  end
  cache = list
  return list
end

ns.On("FG_ROSTER_CHANGED", function()
  cache = nil
  dropLines()
  dropCraft()
end)

ns.On("FG_PRICES_UPDATED", function()
  dropPrices()
  dropCraft()
end)
ns.On("FG_RECIPES_CHANGED", dropCraft)
-- A negative answer from before the recipe package loaded must not hide the block for the cache time.
ns.On("FG_RECIPE_DATA_LOADED", dropCraft)

-- The options that shape the text and the language.
ns.On("FG_SETTING_CHANGED", function(_, path)
  if type(path) == "string" and (path:find("^settings%.inventory") or path == "settings.locale") then
    dropLines()
  end
  if type(path) == "string" and (path:find("^settings%.priceDb") or path == "settings.locale") then
    dropPrices()
    dropCraft()
  end
end)

-- The characters the tooltip knows (also used by the check command).
T.Characters = characters

-- The current character is read live: a copy of the snapshots whose own entry carries the count of
-- the game for this item (bags, bank, worn). The other characters stay as recorded.
local function withLiveCount(inv, itemId)
  local live = Inv.Live(itemId)
  local current = Roster.CurrentKey()
  if not (live and current) then
    return inv
  end
  local own = inv[current]
  local view = {}
  for key, snap in pairs(inv) do
    view[key] = snap
  end
  view[current] = {
    t = Roster.Now(),
    bags = { [itemId] = live.bags },
    bank = { [itemId] = live.bank },
    equip = { [itemId] = live.equip },
    mail = type(own) == "table" and own.mail or {},
  }
  return view
end

-- The lines for an item id ({ text, kind, old }), nil when nobody owns it. The table is cached,
-- callers must not change it.
function T.Lines(itemId)
  if not Inv.Enabled() then
    return nil
  end
  Inv.Fresh()
  local now = Roster.Now()
  if lineVersion ~= Inv.version then
    dropLines()
    lineVersion = Inv.version
  end
  -- Only the bank of the guild the current character is in gets a row; the banks of other guilds
  -- stay stored and show again when a character of that guild is played.
  local guild
  if Inv.Option("inventoryGuildBank") ~= false then
    local guildKey, guildName = Inv.GuildKey()
    guild = guildKey and { key = guildKey, name = guildName } or nil
  end
  local key = guild and (guild.key .. "#" .. itemId) or itemId
  local hit = lineCache[key]
  if hit and now >= hit.at and now - hit.at < CACHE_SECONDS then
    return hit.lines or nil
  end
  local chars = characters()
  local faction
  if Inv.Option("inventoryFaction") == true then
    for _, c in ipairs(chars) do
      if c.current then
        faction = c.faction
      end
    end
  end
  local stored = ns.db and ns.db.inventory
  stored = withLiveCount(type(stored) == "table" and stored or {}, itemId)
  local rows = Logic.Rows(chars, stored, itemId, {
    faction = faction,
    currentFirst = Inv.Option("inventoryCurrentFirst") ~= false,
    now = now,
    guild = guild,
  })
  local model = Logic.Model(rows, Logic.MAX_LINES)
  local lines = model and Logic.Lines(model, Inv.Option("inventoryColors") ~= false)
  if lineCount >= CACHE_MAX then
    dropLines()
    lineVersion = Inv.version
  end
  if not lineCache[key] then
    lineCount = lineCount + 1
  end
  lineCache[key] = { at = now, lines = lines or false }
  return lines
end

ns.AddLocale("enUS", {
  ["tip.brand"] = "Forever Guides",
  ["tip.block"] = "%s · %s",
  ["tip.crafters"] = "Crafters",
  ["tip.craft"] = "Crafting",
  ["tip.craftMats"] = "Materials (auction/vendor)",
  ["tip.craftSell"] = "Finished at auction",
  ["tip.craftProfit"] = "Profit after fee",
  ["tip.craftPartial"] = "~ A material has no price, the cost is a lower bound.",
  ["tip.craftStale"] = "~ A price is older than the age limit.",
})
ns.AddLocale("deDE", {
  ["tip.brand"] = "Forever Guides",
  ["tip.block"] = "%s · %s",
  ["tip.crafters"] = "Hersteller",
  ["tip.craft"] = "Herstellung",
  ["tip.craftMats"] = "Material (AH/Händler)",
  ["tip.craftSell"] = "Fertig im AH",
  ["tip.craftProfit"] = "Gewinn nach Gebühr",
  ["tip.craftPartial"] = "~ Für ein Material gibt es keinen Preis, die Kosten sind eine Untergrenze.",
  ["tip.craftStale"] = "~ Ein Preis ist älter als die Altersgrenze.",
})

local GOLD = { 1, 0.82, 0 }
local INDENT = "  "
local LABEL = 1 -- left column of a detail row
local NOTE = 0.55 -- notes and the "and n more" row

-- A blank line and the branded gold header of a block.
local function header(tooltip, title)
  tooltip:AddLine(" ")
  tooltip:AddLine(string.format(ns.L["tip.block"], ns.L["tip.brand"], title), GOLD[1], GOLD[2], GOLD[3])
end

-- An indented grey note, wrapped when it is long.
local function note(tooltip, text, v)
  v = v or NOTE
  tooltip:AddLine(INDENT .. text, v, v, v, true)
end

-- An indented row: two columns (label left, value white right) when the line has them and the tooltip
-- can show them, the whole text in one line otherwise.
local function row(tooltip, line, r, g, b)
  if line.right and type(tooltip.AddDoubleLine) == "function" then
    tooltip:AddDoubleLine(INDENT .. line.left, line.right, r, g, b, 1, 1, 1)
  else
    tooltip:AddLine(INDENT .. line.text, r, g, b, false)
  end
end

-- The detail lines of a block whose first line is its header text.
local function titled(tooltip, texts)
  header(tooltip, (texts[1]:gsub(":$", "")))
  for i = 2, #texts do
    note(tooltip, texts[i], 0.8)
  end
end

local function plain(v, kind)
  local secret = rawget(_G, "issecretvalue")
  return type(v) == kind and not (type(secret) == "function" and secret(v))
end

local function try(obj, method)
  if type(obj) ~= "table" or type(obj[method]) ~= "function" then
    return nil
  end
  local ok, a, b = pcall(obj[method], obj)
  return ok and a or nil, ok and b or nil
end

-- Bag and slot of the item button a tooltip hangs on (retail ItemButton, classic container frame), nil
-- for every other owner.
local function slotOf(owner)
  local slot, bag = try(owner, "GetSlotAndBagID")
  if plain(slot, "number") and plain(bag, "number") then
    return bag, slot
  end
  bag, slot = try(owner, "GetBagID"), try(owner, "GetID")
  if not plain(bag, "number") then
    bag = try(try(owner, "GetParent"), "GetID")
  end
  if plain(bag, "number") and plain(slot, "number") then
    return bag, slot
  end
end

-- The number of items in the bag or bank slot the tooltip hangs on, nil when unknown (then only the unit
-- price is shown). Read through T so a test can inject a count. The slot must hold the item of the build.
function T.StackCountOf(tooltip, data)
  local bag, slot = slotOf(try(tooltip, "GetOwner"))
  local api = rawget(_G, "C_Container")
  local get = type(api) == "table" and api.GetContainerItemInfo or rawget(_G, "GetContainerItemInfo")
  if not (bag and type(get) == "function") then
    return nil
  end
  local ok, info = pcall(get, bag, slot)
  if not (ok and type(info) == "table" and plain(info.stackCount, "number")) then
    return nil
  end
  local id = type(data) == "table" and data.id
  if plain(id, "number") and info.itemID ~= id then
    return nil
  end
  return info.stackCount
end

local function priceEnabled()
  local settings = type(ns.db) == "table" and ns.db.settings
  local p = type(settings) == "table" and settings.priceDb
  return not (type(p) == "table" and p.tooltip == false)
end

-- The price lines for an item and stack size ({ key, text }, header first), nil without a price or
-- while the price block is switched off. The table is cached, callers must not change it.
function T.PriceLines(itemId, stack)
  local shop = ns.ProfessionShop
  if not priceEnabled() or not (shop and shop.PriceLines) then
    return nil
  end
  local now = Roster.Now()
  local key = itemId .. "#" .. (stack or "")
  local hit = priceCache[key]
  if hit and now >= hit.at and now - hit.at < CACHE_SECONDS then
    return hit.lines or nil
  end
  local ok, lines = pcall(shop.PriceLines, itemId, stack)
  if not ok then
    ns.Log.warn("price lines failed: %s", tostring(lines))
    lines = nil
  end
  if priceCount >= CACHE_MAX then
    dropPrices()
  end
  if not priceCache[key] then
    priceCount = priceCount + 1
  end
  priceCache[key] = { at = now, lines = lines or false }
  return lines
end

function T.CraftEnabled()
  local settings = type(ns.db) == "table" and ns.db.settings
  local p = type(settings) == "table" and settings.priceDb
  return not (type(p) == "table" and p.craftTip == false)
end

-- What a pattern item (plan, pattern, recipe, formula) teaches or what recipe makes a crafted item:
-- { recipe, profit } with the result of RecipeProfitLogic.Profit, nil for any other item, while the recipe data is not loaded or while the block
-- is switched off. The table is cached, callers must not change it.
function T.CraftInfo(itemId)
  local access = ns.RecipeAccess
  if not T.CraftEnabled() or not (access and access.ByPattern and ns.ProfessionPlan) then
    return nil
  end
  local now = Roster.Now()
  local hit = craftCache[itemId]
  if hit and now >= hit.at and now - hit.at < CACHE_SECONDS then
    return hit.info or nil
  end
  local ok, info = pcall(function()
    local found = access.ByPattern(itemId)
    if not found and access.LoadedProducers then
      local made = access.LoadedProducers(itemId)
      found = made and made[1]
    end
    if not found then
      return nil
    end
    return { recipe = found.recipe, profit = ns.RecipeProfitLogic.Profit(found.recipe, ns.ProfessionPlan.ProfitEnv()) }
  end)
  if not ok then
    ns.Log.warn("craft lines failed: %s", tostring(info))
    info = nil
  end
  if craftCount >= CACHE_MAX then
    dropCraft()
  end
  if not craftCache[itemId] then
    craftCount = craftCount + 1
  end
  craftCache[itemId] = { at = now, info = info or false }
  return info
end

local function craftBlock(tooltip, info)
  local L, CL = ns.L, ns.CostLogic
  local pr = info.profit
  local function money(c)
    return CL.Format(c) or "0"
  end
  local function kv(label, value, r, g, b)
    row(tooltip, { left = label, right = value, text = label .. ": " .. value }, r, g, b)
  end
  header(tooltip, L["tip.craft"])
  kv(L["tip.craftMats"], money(pr.mats) .. (pr.missing > 0 and " ~" or ""), LABEL, LABEL, LABEL)
  if pr.sell then
    kv(L["tip.craftSell"], money(pr.sell), LABEL, LABEL, LABEL)
    local good = pr.profit >= 0
    local signed = ns.RecipeProfitLogic.Signed(pr.profit) .. (pr.confidence == "ok" and "" or " ~")
    kv(L["tip.craftProfit"], signed, good and 0.4 or 1, good and 0.85 or 0.4, 0.4)
  end
  if pr.confidence == "partial" then
    note(tooltip, L["tip.craftPartial"])
  elseif pr.confidence == "stale" then
    note(tooltip, L["tip.craftStale"])
  end
end

local MUTED_PRICE = { hint = true, old = true, neutralOnly = true, legacyOnly = true }

-- Adds a blank line and each block to the tooltip: the owners first, the price below. data is the
-- post call data of the build (for the stack count). Returns true when it added something.
function T.Append(tooltip, itemId, data)
  if type(tooltip.AddLine) ~= "function" then
    return false
  end
  local counted, stack = pcall(T.StackCountOf, tooltip, data)
  stack = counted and tonumber(stack) or nil
  -- Item level, sell price and id lines (settings area Tooltips) come first, right under the item text.
  local added = ns.TooltipTweaks and ns.TooltipTweaks.AddItemLines(tooltip, itemId, stack) or false
  local lines = T.Lines(itemId)
  if lines then
    for _, line in ipairs(lines) do
      if line.kind == "header" then
        header(tooltip, line.text)
      elseif line.kind == "more" then
        note(tooltip, line.text)
      elseif line.kind == "total" then
        row(tooltip, line, GOLD[1], GOLD[2], GOLD[3])
      else
        local v = line.old and 0.6 or 1
        row(tooltip, line, v, v, v)
      end
    end
    added = true
  end
  -- Guild members that can make the item: only while receiving, only from stored data.
  local crafters = ns.CraftersTooltip and ns.CraftersTooltip.Lines(itemId)
  if crafters then
    header(tooltip, ns.L["tip.crafters"])
    for _, text in ipairs(crafters) do
      note(tooltip, text, 0.8)
    end
    added = true
  end
  -- The item is on the wishlist of this character.
  local wish = ns.Wishlist and ns.Wishlist.TooltipLine(itemId)
  if wish then
    header(tooltip, wish)
    added = true
  end
  -- Where the item drops (instance data), only from stored data.
  local source = ns.ItemSource and ns.ItemSource.Enabled() and ns.ItemSource.Lines(itemId)
  if source then
    titled(tooltip, source)
    added = true
  end
  -- Which vendors sell the item (vendor data), only from stored data.
  local vendors = ns.VendorSource and ns.VendorSource.Enabled() and ns.VendorSource.Lines(itemId)
  if vendors then
    header(tooltip, (vendors[1]:gsub(":$", "")))
    for i = 2, #vendors do
      local line = vendors[i]
      if type(line) == "table" then
        row(tooltip, line, LABEL, LABEL, LABEL)
      else
        note(tooltip, line)
      end
    end
    added = true
  end
  local prices = T.PriceLines(itemId, stack)
  if prices then
    for _, line in ipairs(prices) do
      local key = line.key
      if key == "header" or key == "otherHeader" then
        header(tooltip, line.text)
      elseif MUTED_PRICE[key] then
        note(tooltip, line.text)
      elseif line.total then
        row(tooltip, line, GOLD[1], GOLD[2], GOLD[3])
      else
        row(tooltip, line, LABEL, LABEL, LABEL)
      end
    end
    added = true
  end
  local disenchant = ns.DisenchantTooltip and ns.DisenchantTooltip.Lines(itemId)
  if disenchant then
    header(tooltip, disenchant[1])
    for i = 2, #disenchant do
      local line = disenchant[i]
      if line.kind == "verdict" then
        tooltip:AddLine(INDENT .. line.text, 0.4, 0.85, 0.4, false)
      elseif line.kind == "note" then
        note(tooltip, line.text)
      else
        row(tooltip, line, LABEL, LABEL, LABEL)
      end
    end
    added = true
  end
  local craft = T.CraftInfo(itemId)
  if craft then
    craftBlock(tooltip, craft)
    added = true
  end
  return added
end

local function lineTotal(tooltip)
  if type(tooltip.NumLines) ~= "function" then
    return nil
  end
  local ok, n = pcall(tooltip.NumLines, tooltip)
  return ok and plain(n, "number") and n or nil
end

-- Remembers the line count of a tooltip whose block was just added.
local function remember(tooltip)
  blockLines[tooltip] = lineTotal(tooltip)
end

-- Drops the mark when the tooltip lost lines since the block was added.
local function dropStaleMark(tooltip)
  local was, now = blockLines[tooltip], lineTotal(tooltip)
  if marked[tooltip] ~= nil and was and now and now < was then
    marked[tooltip], blockLines[tooltip] = nil, nil
  end
end

local function forbidden(tooltip)
  if type(tooltip.IsForbidden) ~= "function" then
    return false
  end
  local ok, value = pcall(tooltip.IsForbidden, tooltip)
  return ok and value == true
end

-- An item id from a number or link; nil for anything else, secret values and errors included.
local function plainId(v)
  if v == nil then
    return nil
  end
  local guard = rawget(_G, "canaccessvalue")
  if type(guard) == "function" then
    local ok, can = pcall(guard, v)
    if not (ok and can ~= false) then
      return nil
    end
  end
  local ok, id = pcall(Logic.ItemId, v)
  return ok and id or nil
end

-- The item of a tooltip build: the post call data (id, then hyperlink), else what the tooltip
-- itself says (GetItem gives name, link and in some clients the id).
function T.ItemIdOf(tooltip, data)
  local id
  if type(data) == "table" then
    local ok, found = pcall(function()
      return plainId(data.id) or plainId(data.hyperlink)
    end)
    id = ok and found or nil
  end
  if not id and type(tooltip) == "table" and type(tooltip.GetItem) == "function" then
    local ok, _, link, extra = pcall(tooltip.GetItem, tooltip)
    id = ok and (plainId(link) or plainId(extra)) or nil
  end
  return id
end

-- Post call: `data` is a new table for every build of the tooltip.
function T.OnItem(tooltip, data)
  if type(tooltip) ~= "table" or type(data) ~= "table" or held[tooltip] or forbidden(tooltip) then
    return
  end
  dropStaleMark(tooltip)
  local seen = marked[tooltip]
  if seen == true or seen == data then
    return
  end
  local id = T.ItemIdOf(tooltip, data)
  if id then
    marked[tooltip] = data
    T.Append(tooltip, id, data)
    remember(tooltip)
  end
end

-- Script and method hooks: the block once per build, the tooltip says which item it shows.
local function onSetItem(tooltip)
  if type(tooltip) ~= "table" or held[tooltip] or forbidden(tooltip) then
    return
  end
  dropStaleMark(tooltip)
  if marked[tooltip] ~= nil then
    return
  end
  local id = T.ItemIdOf(tooltip)
  if id then
    marked[tooltip] = true
    local added = T.Append(tooltip, id)
    remember(tooltip)
    if added and type(tooltip.Show) == "function" then
      tooltip:Show()
    end
  end
end

-- The addon fills a tooltip itself (W.Tooltip.Show): the hooks skip it while held, so the block can
-- come after the addon's own lines. Holding starts a new build (the mark of the last one goes);
-- AddForItem lets go again, as does hiding the tooltip.
function T.Hold(tooltip, on)
  if type(tooltip) == "table" then
    held[tooltip] = on and true or nil
    if on then
      marked[tooltip] = nil
    end
  end
end

-- The one entry point for the addon's own tooltips: adds the block for an item id or link, once per
-- build of the tooltip (the hooks above share the same mark). Returns true when it added lines.
function T.AddForItem(tooltip, item)
  if type(tooltip) ~= "table" then
    return false
  end
  held[tooltip] = nil
  if marked[tooltip] ~= nil or forbidden(tooltip) then
    return false
  end
  local id = plainId(item)
  if not id then
    return false
  end
  marked[tooltip] = true
  local added = T.Append(tooltip, id)
  remember(tooltip)
  return added
end

-- Methods that fill a tooltip with an item, for clients where neither the post call nor the
-- script fires. The hook runs after the method, so GetItem already knows the item.
local METHODS = {
  "SetBagItem",
  "SetInventoryItem",
  "SetHyperlink",
  "SetMerchantItem",
  "SetLootItem",
  "SetAuctionItem",
  "SetGuildBankItem",
  "SetInboxItem",
  "SetSendMailItem",
  "SetTradePlayerItem",
  "SetTradeTargetItem",
  "SetQuestItem",
  "SetQuestLogItem",
}

-- Which tooltip APIs carry the block: { postcall, script, methods } (booleans).
T.apis = { postcall = false, script = false, methods = false }
local methodHooked = {}

local function hookScripts(name, frame)
  if hooked[name] or type(frame.HookScript) ~= "function" then
    return
  end
  local set = pcall(frame.HookScript, frame, "OnTooltipSetItem", function(tooltip)
    ns.Safe("inventory-tooltip", onSetItem, tooltip)
  end)
  local cleared = pcall(frame.HookScript, frame, "OnTooltipCleared", function(tooltip)
    marked[tooltip] = nil
  end)
  pcall(frame.HookScript, frame, "OnHide", function(tooltip)
    held[tooltip] = nil
  end)
  hooked[name] = set and cleared or nil
  T.apis.script = T.apis.script or hooked[name] == true
end

local function hookMethods(name, frame)
  local hook = rawget(_G, "hooksecurefunc")
  if type(hook) ~= "function" then
    return
  end
  for _, method in ipairs(METHODS) do
    local key = name .. "." .. method
    if not methodHooked[key] and type(frame[method]) == "function" then
      methodHooked[key] = pcall(hook, frame, method, function(tooltip)
        ns.Safe("inventory-tooltip", onSetItem, tooltip)
      end)
      T.apis.methods = T.apis.methods or methodHooked[key] == true
    end
  end
end

-- "postcall", "script", "methods" (the first that works, see T.apis for all) or nil. Every API
-- that exists is hooked, the block is added once per build whichever fires first. Safe to call again.
function T.Install()
  local processor, enum = rawget(_G, "TooltipDataProcessor"), rawget(_G, "Enum")
  local itemType = type(enum) == "table" and type(enum.TooltipDataType) == "table" and enum.TooltipDataType.Item
  if not T.apis.postcall and ns.can.tooltipPostCall and type(processor) == "table" and itemType ~= nil then
    T.apis.postcall = pcall(processor.AddTooltipPostCall, itemType, function(tooltip, data)
      ns.Safe("inventory-tooltip", T.OnItem, tooltip, data)
    end)
  end
  for _, name in ipairs(FRAMES) do
    local frame = rawget(_G, name)
    if type(frame) == "table" then
      hookScripts(name, frame)
      hookMethods(name, frame)
    end
  end
  T.mode = (T.apis.postcall and "postcall") or (T.apis.script and "script") or (T.apis.methods and "methods") or nil
  return T.mode
end

ns.On("PLAYER_LOGIN", T.Install)
ns.On("ADDON_LOADED", T.Install)
