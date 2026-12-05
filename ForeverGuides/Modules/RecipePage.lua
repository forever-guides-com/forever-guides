-- Page "Professions" (/fg berufe): the recipe database of one profession. Controls on top (profession,
-- search, source, button of the small shopping list, filters, skill slider with the color bands of the
-- chosen recipe), the recipe list on the left (categories like the game's profession window, or
-- sections per skill color), the detail with source, reagents and who knows the recipe on the right.
-- The list is a virtual W.ScrollList, so 600 recipes only build the visible rows.
-- Data: Modules/RecipeData.lua, logic: RecipeLogic.lua, known recipes: RecipeKnown.lua.
local _, ns = ...
local W, L, Theme, K, U = ns.W, ns.L, ns.Theme, ns.PageKit, ns.U
local R, Data, Known = ns.RecipeLogic, ns.RecipeAccess, ns.RecipeKnown
local RL = ns.RareLogic
local Route, Shop, PL = ns.ProfessionRouteLogic, ns.ProfessionShop, ns.ProfessionListLogic

local P = {}
ns.RecipePage = P

local CONTROL_GAP = 12
local ROW_GAP = 6
local HEAD_TEXT_MIN = 180 -- title column width the head keeps before its buttons wrap below
local DROPDOWN_W, SEARCH_W, SOURCE_W, TOGGLE_W, SKILL_W = 220, 200, 150, 190, 380
local STRIP_H = 10
local PROFESSION_ICON = {
  alchemy = "Trade_Alchemy",
  blacksmithing = "Trade_BlackSmithing",
  cooking = "INV_Misc_Food_15",
  enchanting = "Trade_Engraving",
  engineering = "Trade_Engineering",
  ["first-aid"] = "Spell_Holy_SealOfSacrifice",
  fishing = "Trade_Fishing",
  herbalism = "Trade_Herbalism",
  leatherworking = "Trade_LeatherWorking",
  mining = "Trade_Mining",
  skinning = "INV_Misc_Pelt_Wolf_01",
  tailoring = "Trade_Tailoring",
}
local WIDE = 560
local SHARE_SIZE = 20
local ORIGIN_SIZE = 14
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local ADD_H = 24
local CARDS_MIN = 300 -- narrowest card of the reagent and profit row
local FIN_QTY_W = 44 -- amount field of the add rows
local SMALL_W = 160 -- the button of the small shopping list
local SORT_W = 150
local SPLIT_MIN = 300
local LIST_SHARE = 0.52

-- Profit column of a list row: money text, colour and a sign or word next to it.
local function profitText(pr)
  if not pr or pr.enchant then
    return "", "textMuted"
  end
  if pr.profit == nil then
    return "\226\128\147", "textMuted"
  end
  local mark = pr.confidence == "ok" and "" or " ~"
  return ns.RecipeProfitLogic.Signed(pr.profit, { compact = true }) .. mark, pr.profit >= 0 and "statUp" or "statDown"
end

local function profitColumnWidth()
  local size = Theme.fontSize("small")
  return ns.CostLogic.Width(size, 1009900) + math.ceil(size * 2)
end

ns.AddLocale("enUS", {
  ["recipes.intro"] = "Recipe database per profession",
  ["recipes.profession"] = "Profession",
  ["recipes.search"] = "Search",
  ["recipes.searchPh"] = "Recipe name",
  ["recipes.source"] = "Learned from",
  ["recipes.src.all"] = "All",
  ["recipes.src.t"] = "Trainer",
  ["recipes.src.i"] = "Recipe item",
  ["recipes.src.u"] = "Unknown",
  ["recipes.changed"] = "Classic changes",
  ["recipes.changedTip"] = "Only recipes changed against Classic.",
  ["recipes.learnable"] = "Learnable only",
  ["recipes.learnableTip"] = "Only recipes you can learn at the chosen skill.",
  ["recipes.unknown"] = "Unlearned only",
  ["recipes.unknownTip"] = "Hides recipes this character knows.",
  ["recipes.removed"] = "Show removed",
  ["recipes.removedTip"] = "Also lists recipes removed in Forever.",
  ["recipes.skill"] = "Skill",
  ["recipes.count"] = "%d of %d recipes",
  ["recipes.noneKnown"] = "Open the profession window to record your recipes",
  ["recipes.empty"] = "No recipes match.",
  ["recipes.pick"] = "Pick a recipe.",
  ["recipes.other"] = "Other",
  ["recipes.band.orange"] = "Orange",
  ["recipes.band.yellow"] = "Yellow",
  ["recipes.band.green"] = "Green",
  ["recipes.band.gray"] = "Gray",
  ["recipes.band.locked"] = "Not learnable yet",
  ["recipes.band.none"] = "No skill data",
  ["recipes.bandAt"] = "At skill %d: %s",
  ["recipes.bandsTip"] = "Colors of the chosen recipe",
  ["recipes.srcTrainer"] = "Trainer",
  ["recipes.srcTrainerRank"] = "Trainer (%s)",
  ["recipes.srcItem"] = "Recipe item",
  ["recipes.srcUnknown"] = "Source unknown",
  ["recipes.src.favor"] = "Vendor favor",
  ["recipes.src.rep"] = "Reputation vendor",
  ["recipes.src.vendor"] = "Vendor",
  ["recipes.src.drop"] = "Creature drop",
  ["recipes.src.world"] = "World drop",
  ["recipes.src.quest"] = "Quest reward",
  ["recipes.src.object"] = "World object",
  ["recipes.src.dungeon"] = "Dungeon drop",
  ["recipes.src.unknown"] = "Source unknown",
  ["recipes.tip.a"] = "Alliance",
  ["recipes.tip.h"] = "Horde",
  ["recipes.tip.b"] = "Both factions",
  ["recipes.tip.cost"] = "Cost: %s",
  ["recipes.tip.favor"] = "%d favor",
  ["recipes.tip.item"] = "%dx %s",
  ["recipes.tip.rep"] = "Reputation: %s",
  ["recipes.tip.quest"] = "Quest: %s",
  ["recipes.tip.dungeon"] = "Dungeon: %s",
  ["recipes.tip.boss"] = "Boss: %s",
  ["recipes.tip.object"] = "Object: %s",
  ["recipes.tip.drops"] = "Drops from:",
  ["recipes.tip.level"] = "Enemies of level %d to %d",
  ["recipes.tip.levelOne"] = "Enemies of level %d",
  ["recipes.st.hated"] = "Hated",
  ["recipes.st.hostile"] = "Hostile",
  ["recipes.st.unfriendly"] = "Unfriendly",
  ["recipes.st.neutral"] = "Neutral",
  ["recipes.st.friendly"] = "Friendly",
  ["recipes.st.honored"] = "Honored",
  ["recipes.st.revered"] = "Revered",
  ["recipes.st.exalted"] = "Exalted",
  ["recipes.item"] = "Item %d",
  ["recipes.reagents"] = "Reagents",
  ["recipes.crafts"] = "Craftable: %dx",
  ["recipes.durHours"] = "%d h",
  ["recipes.durMinutes"] = "%d min",
  ["recipes.learned"] = "Learned: %s",
  ["recipes.changedNote"] = "Changed against Classic",
  ["recipes.removedNote"] = "Removed in Forever",
  ["recipes.linkHint"] = "Shift+click: link to chat",
  ["recipes.openHint"] = "Click: open recipe",
  ["recipes.madeFrom"] = "Recipe: %s (%s)",
  ["recipes.alsoMade"] = "Also made by: %s",
  ["recipes.addToList"] = "Add to shopping list",
  ["recipes.addTip"] = "Raises the amount when the item is already on the list.",
  ["recipes.addHint"] = "Click an item to add it to the shopping list.",
  ["recipes.addQty"] = "Amount",
  ["recipes.addInvalid"] = "Enter a whole amount from 1 to 9999.",
  ["recipes.addFinished"] = "Add finished",
  ["recipes.addMats"] = "Add materials",
  ["recipes.addPick"] = "Add",
  ["recipes.addedMats"] = "%s: %d materials added to the shopping list.",
  ["recipes.addFinishedTitle"] = "Add finished item to shopping list",
  ["recipes.card.details"] = "Details",
  ["recipes.sort"] = "Sort by",
  ["recipes.sort.skill"] = "Skill level",
  ["recipes.sort.name"] = "Name",
  ["recipes.sort.profit"] = "Profit",
  ["recipes.sort.margin"] = "Margin",
  ["recipes.card.profit"] = "Auction math",
  ["recipes.profit.sell"] = "Sale",
  ["recipes.profit.fee"] = "Auction fee",
  ["recipes.profit.mats"] = "Materials",
  ["recipes.profit.profit"] = "Profit",
  ["recipes.profit.margin"] = "Margin",
  ["recipes.profit.none"] = "No auction price",
  ["recipes.profit.age"] = "%d d old",
  ["recipes.profit.how.ah"] = "auction",
  ["recipes.profit.how.vendor"] = "vendor",
  ["recipes.profit.how.none"] = "no price",
  ["recipes.profit.hint"] = "Lowest fresh auction price minus the fee. Materials at the cheaper of auction and vendor price. The deposit and materials you craft yourself are not included.",
  ["recipes.profit.partial"] = "~ A material has no price, the cost is a lower bound.",
  ["recipes.profit.stale"] = "~ A price is older than the age limit.",
  ["recipes.profit.noSell"] = "The finished item has no fresh auction price, so no profit is shown.",
  ["recipes.profit.vendorSell"] = "Vendor sell value: %s",
  ["recipes.profit.enchant"] = "Enchantments are not sold, only the material cost is shown.",
  ["recipes.tip.sell"] = "Auction price: %s",
  ["recipes.tip.mats"] = "Materials: %s",
  ["recipes.tip.profit"] = "Profit after fee: %s",
  ["recipes.kv.skill"] = "Skill",
  ["recipes.kv.use"] = "Use",
  ["recipes.kv.spec"] = "Specialization",
  ["recipes.kv.cooldown"] = "Cooldown",
  ["recipes.kv.source"] = "Learned from",
  ["recipes.kv.known"] = "Known by",
  ["recipes.haveNeed"] = "Have / need",
  ["recipes.skillLine"] = "Your skill: %d/%d",
  ["recipes.skillNone"] = "You do not have this profession",
  ["recipes.counts"] = "%d recipes, %d known",
  ["recipes.legend.known"] = "I know it",
  ["recipes.legend.alt"] = "Another character knows it",
  ["recipes.legend.bands"] = "Skill colors:",
  ["recipes.rowSkill"] = "Learn at skill %d",
  ["recipes.vendorTip"] = "Opens the vendor page.",
  ["recipes.addFinishedTip"] = "Adds the item this recipe makes as a position to buy at the auction house. Switch it to Craft in the list to see its materials.",
})
ns.AddLocale("deDE", {
  ["recipes.intro"] = "Rezeptdatenbank je Beruf",
  ["recipes.profession"] = "Beruf",
  ["recipes.search"] = "Suche",
  ["recipes.searchPh"] = "Rezeptname",
  ["recipes.source"] = "Gelernt bei",
  ["recipes.src.all"] = "Alle",
  ["recipes.src.t"] = "Lehrer",
  ["recipes.src.i"] = "Rezeptitem",
  ["recipes.src.u"] = "Unbekannt",
  ["recipes.changed"] = "Classic-Änderungen",
  ["recipes.changedTip"] = "Nur Rezepte, die sich gegenüber Classic ändern.",
  ["recipes.learnable"] = "Nur lernbare",
  ["recipes.learnableTip"] = "Nur Rezepte, die du beim gewählten Skill lernen kannst.",
  ["recipes.unknown"] = "Nur unbekannte",
  ["recipes.unknownTip"] = "Blendet Rezepte aus, die dieser Charakter kennt.",
  ["recipes.removed"] = "Entfernte anzeigen",
  ["recipes.removedTip"] = "Zeigt auch Rezepte, die in Forever entfernt sind.",
  ["recipes.skill"] = "Skill",
  ["recipes.count"] = "%d von %d Rezepten",
  ["recipes.noneKnown"] = "Öffne das Berufsfenster, um deine Rezepte zu erfassen",
  ["recipes.empty"] = "Keine Treffer.",
  ["recipes.pick"] = "Rezept wählen.",
  ["recipes.other"] = "Sonstige",
  ["recipes.band.orange"] = "Orange",
  ["recipes.band.yellow"] = "Gelb",
  ["recipes.band.green"] = "Grün",
  ["recipes.band.gray"] = "Grau",
  ["recipes.band.locked"] = "Noch nicht lernbar",
  ["recipes.band.none"] = "Ohne Skillangabe",
  ["recipes.bandAt"] = "Bei Skill %d: %s",
  ["recipes.bandsTip"] = "Farben des gewählten Rezepts",
  ["recipes.srcTrainer"] = "Lehrer",
  ["recipes.srcTrainerRank"] = "Lehrer (%s)",
  ["recipes.srcItem"] = "Rezeptitem",
  ["recipes.srcUnknown"] = "Quelle unbekannt",
  ["recipes.src.favor"] = "Händlergunst",
  ["recipes.src.rep"] = "Rufhändler",
  ["recipes.src.vendor"] = "Händler",
  ["recipes.src.drop"] = "Gegnerbeute",
  ["recipes.src.world"] = "Weltdrop",
  ["recipes.src.quest"] = "Questbelohnung",
  ["recipes.src.object"] = "Weltobjekt",
  ["recipes.src.dungeon"] = "Dungeonbeute",
  ["recipes.src.unknown"] = "Quelle unbekannt",
  ["recipes.tip.a"] = "Allianz",
  ["recipes.tip.h"] = "Horde",
  ["recipes.tip.b"] = "Beide Fraktionen",
  ["recipes.tip.cost"] = "Kosten: %s",
  ["recipes.tip.favor"] = "%d Gunst",
  ["recipes.tip.item"] = "%dx %s",
  ["recipes.tip.rep"] = "Ruf: %s",
  ["recipes.tip.quest"] = "Quest: %s",
  ["recipes.tip.dungeon"] = "Dungeon: %s",
  ["recipes.tip.boss"] = "Boss: %s",
  ["recipes.tip.object"] = "Objekt: %s",
  ["recipes.tip.drops"] = "Beute von:",
  ["recipes.tip.level"] = "Gegner der Stufe %d bis %d",
  ["recipes.tip.levelOne"] = "Gegner der Stufe %d",
  ["recipes.st.hated"] = "Hasserfüllt",
  ["recipes.st.hostile"] = "Feindselig",
  ["recipes.st.unfriendly"] = "Unfreundlich",
  ["recipes.st.neutral"] = "Neutral",
  ["recipes.st.friendly"] = "Freundlich",
  ["recipes.st.honored"] = "Wohlwollend",
  ["recipes.st.revered"] = "Respektvoll",
  ["recipes.st.exalted"] = "Ehrfürchtig",
  ["recipes.item"] = "Item %d",
  ["recipes.reagents"] = "Reagenzien",
  ["recipes.crafts"] = "Herstellbar: %dx",
  ["recipes.durHours"] = "%d Std.",
  ["recipes.durMinutes"] = "%d Min.",
  ["recipes.learned"] = "Gelernt: %s",
  ["recipes.changedNote"] = "Geändert gegenüber Classic",
  ["recipes.removedNote"] = "In Forever entfernt",
  ["recipes.linkHint"] = "Umschalt+Klick: Link in den Chat",
  ["recipes.openHint"] = "Klicken: Rezept öffnen",
  ["recipes.madeFrom"] = "Rezept: %s (%s)",
  ["recipes.alsoMade"] = "Auch hergestellt von: %s",
  ["recipes.addToList"] = "Zur Einkaufsliste hinzufügen",
  ["recipes.addTip"] = "Erhöht die Menge, wenn das Item schon auf der Liste steht.",
  ["recipes.addHint"] = "Klicke ein Item an, um es zur Einkaufsliste hinzuzufügen.",
  ["recipes.addQty"] = "Menge",
  ["recipes.addInvalid"] = "Gib eine ganze Menge von 1 bis 9999 ein.",
  ["recipes.addFinished"] = "Fertig hinzufügen",
  ["recipes.addMats"] = "Materialien hinzufügen",
  ["recipes.addPick"] = "Hinzufügen",
  ["recipes.addedMats"] = "%s: %d Materialien zur Einkaufsliste hinzugefügt.",
  ["recipes.addFinishedTitle"] = "Fertiges Item zur Einkaufsliste hinzufügen",
  ["recipes.card.details"] = "Details",
  ["recipes.sort"] = "Sortieren nach",
  ["recipes.sort.skill"] = "Fertigkeitsstufe",
  ["recipes.sort.name"] = "Name",
  ["recipes.sort.profit"] = "Gewinn",
  ["recipes.sort.margin"] = "Marge",
  ["recipes.card.profit"] = "AH-Rechnung",
  ["recipes.profit.sell"] = "Verkauf",
  ["recipes.profit.fee"] = "AH-Gebühr",
  ["recipes.profit.mats"] = "Material",
  ["recipes.profit.profit"] = "Gewinn",
  ["recipes.profit.margin"] = "Marge",
  ["recipes.profit.none"] = "Kein Auktionspreis",
  ["recipes.profit.age"] = "%d T. alt",
  ["recipes.profit.how.ah"] = "AH",
  ["recipes.profit.how.vendor"] = "Händler",
  ["recipes.profit.how.none"] = "kein Preis",
  ["recipes.profit.hint"] = "Niedrigster frischer AH-Preis abzüglich Gebühr. Material zum günstigeren von AH- und Händlerpreis. Die Auktionskaution und selbst hergestelltes Material sind nicht enthalten.",
  ["recipes.profit.partial"] = "~ Für ein Material gibt es keinen Preis, die Kosten sind eine Untergrenze.",
  ["recipes.profit.stale"] = "~ Ein Preis ist älter als die Altersgrenze.",
  ["recipes.profit.noSell"] = "Für den fertigen Gegenstand gibt es keinen frischen AH-Preis, daher wird kein Gewinn angezeigt.",
  ["recipes.profit.vendorSell"] = "Händler-Verkaufswert: %s",
  ["recipes.profit.enchant"] = "Verzauberungen werden nicht verkauft, angezeigt werden nur die Materialkosten.",
  ["recipes.tip.sell"] = "AH-Preis: %s",
  ["recipes.tip.mats"] = "Material: %s",
  ["recipes.tip.profit"] = "Gewinn nach Gebühr: %s",
  ["recipes.kv.skill"] = "Skill",
  ["recipes.kv.use"] = "Benutzen",
  ["recipes.kv.spec"] = "Spezialisierung",
  ["recipes.kv.cooldown"] = "Abklingzeit",
  ["recipes.kv.source"] = "Gelernt bei",
  ["recipes.kv.known"] = "Bekannt bei",
  ["recipes.haveNeed"] = "Vorhanden / nötig",
  ["recipes.skillLine"] = "Dein Skill: %d/%d",
  ["recipes.skillNone"] = "Du hast diesen Beruf nicht",
  ["recipes.counts"] = "%d Rezepte, %d bekannt",
  ["recipes.legend.known"] = "Ich kenne es",
  ["recipes.legend.alt"] = "Ein anderer Charakter kennt es",
  ["recipes.legend.bands"] = "Skillfarben:",
  ["recipes.rowSkill"] = "Lernbar ab Skill %d",
  ["recipes.vendorTip"] = "Öffnet die Händlerseite.",
  ["recipes.addFinishedTip"] = "Fügt das Item, das dieses Rezept herstellt, als Position zum Kauf im Auktionshaus hinzu. Stelle es in der Liste auf Herstellen um, um die Materialien zu sehen.",
})

-- Game helpers ---------------------------------------------------------------------------------------

-- "de" or "en" by the addon language.
local function lang()
  return ns.T({ de = "de", en = "en" })
end

local function itemApi(name)
  local c = rawget(_G, "C_Item")
  local fn = type(c) == "table" and c[name] or nil
  return type(fn) == "function" and fn or nil
end

local function call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, a, b = pcall(fn, ...)
  if ok then
    return a, b
  end
end

-- Item name from the client, nil while it is not cached (ItemInfo.name asks for the data once).
local function clientItemName(id)
  return ns.ItemInfo.name(id)
end

local function itemIcon(id)
  local icon = call(itemApi("GetItemIconByID") or rawget(_G, "GetItemIcon"), id)
  return (type(icon) == "number" or type(icon) == "string") and icon or nil
end

local function spellTexture(id)
  local api = rawget(_G, "C_Spell")
  local icon = call(type(api) == "table" and api.GetSpellTexture or rawget(_G, "GetSpellTexture"), id)
  return (type(icon) == "number" or type(icon) == "string") and icon or nil
end

local function iconPath(name)
  return type(name) == "string" and name ~= "" and ("Interface\\Icons\\" .. name) or nil
end

-- The icon of a recipe: the data icon, else the item or the spell icon from the client.
local function recipeIcon(r)
  return iconPath(r.ico) or (r.i and itemIcon(r.i)) or spellTexture(r.s) or FALLBACK_ICON
end

-- A clickable link for the chat: the client's own link when it has one, else a plain hyperlink.
local function chatLink(r, name)
  if r.i then
    local _, link = call(itemApi("GetItemInfo") or rawget(_G, "GetItemInfo"), r.i)
    return type(link) == "string" and link ~= "" and link or ("[" .. name .. "]")
  end
  local api = rawget(_G, "C_Spell")
  local link = call(type(api) == "table" and api.GetSpellLink or rawget(_G, "GetSpellLink"), r.s)
  return type(link) == "string" and link ~= "" and link or ("[" .. name .. "]")
end

-- Into the open chat edit box, else opens the chat with the link in it.
local function insertChatLink(link)
  local util = rawget(_G, "ChatFrameUtil")
  util = type(util) == "table" and util or {}
  local insert = util.InsertLink or rawget(_G, "ChatEdit_InsertLink")
  if type(insert) ~= "function" then
    return
  end
  local ok, done = pcall(insert, link)
  local open = util.OpenChat or rawget(_G, "ChatFrame_OpenChat")
  if not (ok and done) and type(open) == "function" then
    pcall(open, link)
  end
end

local function shiftDown()
  return type(IsShiftKeyDown) == "function" and IsShiftKeyDown() == true
end

-- Color of a skill band: the AA-checked difficulty palette, else the logic's own colors (locked, none).
local function bandColor(band)
  local hexColor = Theme.difficulty[band]
  if hexColor then
    return hexColor
  end
  return band == "locked" and "statDown" or "textMuted"
end

local function hex(band)
  local c = R.COLORS[band] or R.COLORS.none
  local own = Theme.difficulty[band]
  if own then
    return "|cff" .. own:sub(2)
  end
  return string.format(
    "|cff%02x%02x%02x",
    math.floor(c[1] * 255 + 0.5),
    math.floor(c[2] * 255 + 0.5),
    math.floor(c[3] * 255 + 0.5)
  )
end

local function bandName(band)
  return L["recipes.band." .. band]
end

-- "Orange 1  Yellow 55  Green 75  Gray 95": color and word and number, never color alone.
local function bandsText(sk)
  local parts = {}
  for i, band in ipairs(R.BANDS) do
    if (tonumber(sk[i]) or 0) > 0 then
      parts[#parts + 1] = string.format("%s%s %d|r", hex(band), bandName(band), sk[i])
    end
  end
  return table.concat(parts, "  ")
end

-- Rows of the Use, Specialization and Cooldown facts as { key, value }.
local function needRows(r, data)
  local needs = R.Needs(r, data, lang())
  local rows, what = {}, {}
  for _, name in ipairs(needs.tools or {}) do
    what[#what + 1] = name
  end
  what[#what + 1] = needs.station
  if #what > 0 then
    rows[#rows + 1] = { key = "recipes.kv.use", value = table.concat(what, ", ") }
  end
  if needs.spec then
    rows[#rows + 1] = { key = "recipes.kv.spec", value = needs.spec }
  end
  if needs.cooldown then
    local value, unit = R.Duration(needs.cooldown)
    rows[#rows + 1] = {
      key = "recipes.kv.cooldown",
      value = string.format(L[unit == "h" and "recipes.durHours" or "recipes.durMinutes"], value),
    }
  end
  return rows
end

-- Stock of the current character { [itemId] = n }, empty without a snapshot.
local function stock()
  local Inv = ns.Inventory
  if Inv and Inv.Fresh then
    pcall(Inv.Fresh)
  end
  local inventory = type(ns.db) == "table" and ns.db.inventory or {}
  local key = ns.CharRoster.CurrentKey()
  return key and Route.Stock(inventory, { key }, false) or {}
end

-- Item lines (patterns, reagents) -----------------------------------------------------------------

-- Name of a reagent from the data table of its profession, else the client, else the id.
local function itemLabel(items, id)
  local info = type(items) == "table" and items[id] or {}
  return ns.T({ de = info.de, en = info.en }) or clientItemName(id) or string.format(L["recipes.item"], id)
end

-- Tooltip of a reagent line: the item tooltip, and for a craftable reagent the reagents of the recipe
-- that makes it (one level) plus the click hint.
local function showItemLine(b)
  local shop = ns.ProfessionShop
  local spec = { link = "item:" .. b.id, title = b.label, icon = shop.ItemIcon(b.id) }
  local made = b.producers
  if made then
    local first = made[1]
    local lines = { { separator = true } }
    lines[#lines + 1] = {
      text = string.format(L["recipes.madeFrom"], R.Name(first.recipe, lang()), Route.Name(first.slug)),
      color = "accent2",
    }
    for _, m in ipairs(R.Reagents(first.recipe.mats)) do
      lines[#lines + 1] = { left = itemLabel(first.data.items, m.id), right = m.need .. "x", color = "text" }
    end
    if #made > 1 then
      local others = {}
      for i = 2, #made do
        others[#others + 1] = string.format("%s (%s)", R.Name(made[i].recipe, lang()), Route.Name(made[i].slug))
      end
      lines[#lines + 1] =
        { text = string.format(L["recipes.alsoMade"], table.concat(others, ", ")), color = "textSecondary" }
    end
    spec.lines, spec.hint = lines, L["recipes.openHint"]
  end
  -- Crafting cost and vendor price after the recipe lines; prices and vendors follow with the item block.
  spec.lines = shop.ItemLines(b.id, spec.lines)
  W.Tooltip.Show(b, spec)
end

-- Opens the recipe that makes a reagent. The recipe on show goes into the history first, so Back
-- returns to it.
local function openRecipe(d, made)
  local here = d.slug and d.recipe and ("professions/" .. d.slug .. "/" .. d.recipe.s)
  if here and ns.Router.current ~= here then
    ns.Router:navigate(here)
  end
  ns.Router:navigate("professions/" .. made.slug .. "/" .. made.recipe.s)
end

local function newItemLine(parent, host)
  local b = CreateFrame("Button", nil, host or parent)
  b.icon = K.IconFrame(b, { size = Theme.size.iconFrame.sm })
  b.icon:SetPoint("LEFT", 0, 0)
  b.right = W.Meta(b, { justify = "RIGHT" })
  b.right:SetPoint("RIGHT", -4, 0)
  b.vendorLink = ns.VendorsPage.Link(b, b.right)
  -- Next to the have / need numbers: a check mark once the stock covers the need (the numbers stay the cue).
  b.check = W.CheckMark(b, 12, "statUp")
  b.check:SetPoint("RIGHT", b.right, "LEFT", -4, 0)
  b.check:Hide()
  -- Marks a reagent that a recipe makes: a click opens that recipe.
  b.go = b:CreateTexture(nil, "ARTWORK")
  b.go:SetSize(12, 12)
  b.go:SetPoint("RIGHT", b.right, "LEFT", -4, 0)
  b.go:SetTexture(ns.UI_ICONS["chevron-right"])
  b.go:SetVertexColor(Theme.color("accent2"))
  b.go:Hide()
  b.name = W.Text(b, { role = "ui" })
  b.name:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
  b.name:SetPoint("RIGHT", b.go, "LEFT", -2, 0)
  b:SetScript("OnEnter", function(self)
    if self.id then
      showItemLine(self)
    end
  end)
  b:SetScript("OnLeave", ns.HideTooltip)
  b.sel = b:CreateTexture(nil, "BACKGROUND")
  b.sel:SetAllPoints()
  b.sel:SetColorTexture(Theme.fillColor("hover"))
  b.sel:Hide()
  b:SetScript(
    "OnClick",
    ns.Wrap("recipes-item-line", function(self, button)
      -- Shift+click links the item (a name known from the data stands in while it is not cached), Ctrl+click
      -- previews it.
      if shiftDown() and self.id then
        insertChatLink(self.link or ("[" .. (self.label or tostring(self.id)) .. "]"))
      elseif ns.ItemActions.Click(self.id, button) then
        return
      elseif self.producers then
        openRecipe(parent, self.producers[1])
      elseif self.id then
        parent:Select(self.id)
      end
    end)
  )
  ns.Focus.register(b, function() end)
  return b
end

-- Detail ------------------------------------------------------------------------------------------------

-- The amount field of an add bar; Enter adds.
local function newAmountField(parent, width, onEnter)
  local box = W.EditBox(parent, { height = ADD_H, onEnter = onEnter })
  box:SetWidth(width)
  box.edit:SetText("1")
  box.edit:SetScript("OnEnter", function(self)
    ns.ShowTooltip(self, L["recipes.addQty"])
  end)
  box.edit:SetScript("OnLeave", ns.HideTooltip)
  return box
end

-- The amount in a field (empty means 1), nil with a notification for anything but a whole number 1..MAX.
local function amountOf(box)
  local text = U.trim(box.edit:GetText() or "")
  local n = text == "" and 1 or tonumber(text)
  local qty = PL.Qty(n)
  if not qty or qty ~= n then
    ns.Notify(L["recipes.addInvalid"], "warning")
    return nil
  end
  return qty
end

-- The list entry of the item a recipe makes.
local function madeEntry(r)
  return { id = r.i, de = type(r.n) == "table" and r.n[1] or nil, en = type(r.n) == "table" and r.n[2] or nil }
end

local layoutDetails, layoutReagents, layoutProfit

local function newDetail(parent)
  local d = CreateFrame("Frame", nil, parent)
  d.pick = W.Text(d, { role = "ui", color = "textMuted", wrap = true })
  -- Hero: square item portrait with its quality edge, name, band at the chosen skill, who knows it, tags and the
  -- star and share icon at the top right.
  d.hero = K.Hero(d, {})
  d.name = d.hero.title
  d.actions = CreateFrame("Frame", nil, d.hero)
  d.star = ns.WishlistStar.Create(d.actions, function()
    return d.recipe and d.recipe.i or nil
  end)
  d.star:SetPoint("LEFT", 0, 0)
  -- Page link of this recipe (professions/<slug>/<spell ID>).
  d.share = ns.PageShare.Button(d.actions, {})
  d.share:SetPoint("LEFT", d.star, "RIGHT", 6, 0)
  d.actions:SetSize(ns.WishlistStar.SIZE + 6 + d.share:GetWidth(), math.max(ns.WishlistStar.SIZE, d.share:GetHeight()))
  d.hero:SetActions(d.actions)
  -- The hit area over portrait and name: tooltip, shift+click links, click picks the item the recipe makes.
  d.nameButton = CreateFrame("Button", nil, d)
  d.nameButton:SetScript("OnEnter", function(self)
    if d.recipe then
      P.ShowTooltip(self, d.recipe, d.skill, d.profit)
    end
  end)
  d.nameButton:SetScript("OnLeave", ns.HideTooltip)
  d.nameButton:SetScript(
    "OnClick",
    ns.Wrap("recipes-name", function(_, button)
      if shiftDown() and d.recipe then
        insertChatLink(chatLink(d.recipe, R.Name(d.recipe, lang())))
      elseif d.recipe and ns.ItemActions.Click(d.recipe.i, button) then
        return
      elseif d.recipe and d.recipe.i then
        d:Select(d.recipe.i)
      end
    end)
  )
  ns.Focus.register(d.nameButton, function() end)
  d.hint = W.Text(d, { key = "recipes.linkHint", role = "micro", color = "textMuted", wrap = true })
  -- Next to the name of the item the recipe makes: buy it finished instead of crafting it.
  d.finished = CreateFrame("Frame", nil, d)
  d.finished.qty = newAmountField(d.finished, FIN_QTY_W, function()
    d:AddFinished()
  end)
  d.finished.qty:SetPoint("TOPLEFT", 0, 0)
  d.finished.button = W.Action(d.finished, {
    label = "recipes.addFinished",
    icon = "plus",
    tooltip = "recipes.addFinishedTitle",
    tooltipText = "recipes.addFinishedTip",
    height = ADD_H,
    onClick = function()
      d:AddFinished()
    end,
  })
  d.finished.button:SetPoint("TOPLEFT", d.finished.qty, "TOPRIGHT", 6, 0)
  d.finished:SetHeight(ADD_H)
  d.finished:Hide()
  -- The item picked by a click (a reagent, a recipe item or the item the recipe makes) and the row that
  -- adds it to the shopping list: amount, button and, for any other item than the recipe's own, its name.
  d.addHint = W.Text(d, { key = "recipes.addHint", role = "micro", color = "textMuted", wrap = true })
  d.add = CreateFrame("Frame", nil, d)
  d.add.qty = newAmountField(d.add, FIN_QTY_W, function()
    d:AddTarget()
  end)
  d.add.qty:SetPoint("TOPLEFT", 0, 0)
  d.add.button = W.Action(d.add, {
    label = "recipes.addMats",
    icon = "plus",
    variant = "primary",
    tooltip = "recipes.addToList",
    tooltipText = "recipes.addTip",
    height = ADD_H,
    onClick = function()
      d:AddTarget()
    end,
  })
  d.add.button:SetPoint("TOPLEFT", d.add.qty, "TOPRIGHT", 6, 0)
  d.add.name = W.Text(d.add, { role = "ui" })
  d.add.name:SetPoint("LEFT", d.add.button, "RIGHT", 8, 0)
  d.add:SetHeight(ADD_H)
  d.add:Hide()
  d.addHint:Hide()
  d.lines = {}
  -- DETAILS card: skill colors, use, learned from (with the pattern items and vendor links), crafters.
  d.detailsCard = K.SectionCard(d, {
    key = "recipes.card.details",
    body = function(width)
      return layoutDetails(d, width)
    end,
  })
  d.kv = K.KeyValue(d.detailsCard.body, {})
  -- Opens the list of the guild members that can make the recipe (CraftersView).
  d.crafters = ns.CraftersView.Action(d.detailsCard.body, { key = "cv.button", id = "recipes-crafters" })
  d.crafters:Hide()
  -- REAGENTS card: have / need per reagent, what the stock allows.
  d.reagentCard = K.SectionCard(d, {
    key = "recipes.reagents",
    body = function(width)
      return layoutReagents(d, width)
    end,
  })
  d.crafts = W.Text(d.reagentCard.body, { role = "ui", color = "textSecondary", wrap = true })
  -- AUCTION MATH card: sale, fee, materials, profit and margin, the price of every reagent and the caveats.
  d.profitCard = K.SectionCard(d, {
    key = "recipes.card.profit",
    body = function(width)
      return layoutProfit(d, width)
    end,
  })
  d.profitKv = K.KeyValue(d.profitCard.body, {})
  d.profitLines = W.Text(d.profitCard.body, { role = "small", color = "textSecondary", wrap = true })
  d.profitHint = W.Text(d.profitCard.body, { role = "micro", color = "textMuted", wrap = true })
  d.cards = K.CardRow(d, { cards = { d.reagentCard, d.profitCard }, minWidth = CARDS_MIN, gap = Theme.space.sm })
  function d:Select(id)
    self.target = id
    self:ShowTarget()
    if self.relayout then
      self.relayout()
    end
  end
  -- Marks the picked line, fills the bar. The entry of the target comes from the line that carries
  -- it (reagents have data names) or from the recipe itself (the item it makes).
  function d:ShowTarget()
    local entry
    for i = 1, #self.lines do
      local b = self.lines[i]
      local on = b:IsShown() and b.id == self.target
      b.sel:SetShown(on)
      entry = on and b.entry or entry
    end
    local r = self.recipe
    if not entry and r and r.i and r.i == self.target then
      entry = madeEntry(r)
    end
    self.entry = entry
    if entry then
      entry.slug = self.slug
      local label =
        ns.ItemInfo.name(entry.id, { de = entry.de, en = entry.en }, string.format(L["recipes.item"], entry.id))
      W.SetText(self.add.name, nil, ns.ItemInfo.ColorName(label, ns.ItemInfo.quality(entry.id)))
    end
    -- The recipe's own item is named by the hero and adds its materials; any other pick is named in the row.
    local own = r ~= nil and r.i ~= nil and self.target == r.i
    self.add.name:SetShown(entry ~= nil and not own)
    local adds = own and type(r.mats) == "table" and #r.mats > 0
    W.SetText(self.add.button.label, adds and "recipes.addMats" or "recipes.addPick")
    self.add:SetShown(entry ~= nil and r ~= nil)
    self.addHint:SetShown(entry == nil and r ~= nil and #self.layout.reagents + #self.layout.patterns > 0)
  end
  -- The amount of the field (empty means 1) goes onto the list, anything but a whole number 1..MAX is
  -- refused.
  function d:AddTarget()
    if not self.entry then
      return
    end
    local qty = amountOf(self.add.qty)
    if not qty then
      return
    end
    local r = self.recipe
    -- The item the recipe makes puts its reagents on the list, each as its own position. The finished item
    -- has its own button, so both can stand on the list next to each other.
    if r and r.i and self.entry.id == r.i and type(r.mats) == "table" and #r.mats > 0 then
      local items, entries = self.items or {}, {}
      for _, m in ipairs(R.Reagents(r.mats)) do
        local info = items[m.id] or {}
        local entry = { id = m.id, slug = self.slug, de = info.de, en = info.en, icon = info.ico }
        entries[#entries + 1] = { entry, m.need * qty }
      end
      local count, status = ns.ProfessionList.AddOwn(entries)
      if status == "limit" then
        ns.Notify(string.format(L["proflist.limit"], PL.MAX_ITEMS), "warning")
      end
      if count > 0 then
        ns.Notify(string.format(L["recipes.addedMats"], R.Name(r, lang()), count), "success")
        self.add.qty.edit:SetText("1")
      end
      return
    end
    if ns.ProfessionList.AddFromPage(self.entry, qty) then
      self.add.qty.edit:SetText("1")
    end
  end
  -- The item the recipe makes goes onto the list as a position to buy at the auction house.
  function d:AddFinished()
    local r = self.recipe
    local qty = r and r.i and amountOf(self.finished.qty)
    if not qty then
      return
    end
    local entry = madeEntry(r)
    entry.slug = self.slug
    if ns.ProfessionList.AddFromPage(entry, qty, true) then
      self.finished.qty.edit:SetText("1")
    end
  end
  return d
end

local function line(d, i, host)
  local b = d.lines[i]
  if not b then
    b = newItemLine(d, host)
    d.lines[i] = b
  end
  b:SetParent(host)
  b.producers = nil
  b.go:Hide()
  b.check:Hide()
  return b
end

-- Quality edge of the portrait: the quality color of the item the recipe makes, nil when it is not cached.
local function qualityEdge(r)
  local q = r.i and ns.ItemInfo.quality(r.i)
  local hexColor = q and ns.ItemInfo.qualityHex(q)
  return hexColor and ("#" .. hexColor) or nil
end

-- Fills the detail for one recipe; ctx: { data, own (skill), known (set of the character), skill }.
local function paintDetail(d, r, ctx)
  d.recipe = r
  d.skill = ctx.skill
  d.share:SetTarget(r and ctx.slug and ("professions/" .. ctx.slug .. "/" .. r.s) or nil)
  d.star:Refresh()
  d.pick:SetShown(r == nil)
  for _, w in ipairs({ d.hero, d.nameButton, d.detailsCard, d.reagentCard, d.cards, d.hint }) do
    w:SetShown(r ~= nil)
  end
  d.profit = r and ctx.profit or nil
  d.profitCard:SetShown(d.profit ~= nil)
  -- Only a recipe that makes an item can be bought finished (spell-only recipes make none).
  d.finished:SetShown(r ~= nil and r.i ~= nil)
  d.layout = { used = 0, reagents = {}, patterns = {} }
  if not r then
    for _, b in ipairs(d.lines) do
      b:Hide()
    end
    d.add:Hide()
    d.addHint:Hide()
    d.crafters:SetSpell(nil)
    return
  end
  d.crafters:SetSpell(r.s)
  d.slug = ctx.slug
  -- A new recipe starts with the item it makes picked, a repaint of the same recipe keeps the pick.
  if d.targetFor ~= r.s then
    d.targetFor, d.target = r.s, r.i
  end
  local name = ns.ItemInfo.spellName(r.s, R.Name(r, lang()))
  local band = R.Band(r.sk, ctx.skill)
  d.hero:SetPortrait({ texture = recipeIcon(r), shape = "square", edge = qualityEdge(r), name = name })
  -- The quality color of the made item; the plain heading color when the item or its quality is unknown.
  local quality = r.i and ns.ItemInfo.quality(r.i)
  d.hero:SetTitle(quality and ns.ItemInfo.ColorName(name, quality) or name)
  d.hero:SetSubtitle(string.format(L["recipes.bandAt"], ctx.skill, hex(band) .. bandName(band) .. "|r"))
  local names = {}
  for _, o in ipairs(Known.Owners(r.s)) do
    names[#names + 1] = o.name
  end
  d.hero:SetAttrs(#names > 0 and { { label = L["recipes.kv.known"], value = table.concat(names, ", ") } } or nil)
  local tags = {}
  if r.ch then
    tags[#tags + 1] = { text = L["recipes.changedNote"], color = "accent2" }
  end
  if r.rm then
    tags[#tags + 1] = { text = L["recipes.removedNote"], color = "warning" }
  end
  d.hero:SetTags(tags)
  -- DETAILS rows: skill colors with word and number, what the recipe needs, where it is learned.
  local rows = { { key = "recipes.kv.skill", value = bandsText(r.sk) } }
  for _, row in ipairs(needRows(r, ctx.data)) do
    rows[#rows + 1] = row
  end
  for _, row in ipairs(P.SourceRows(r)) do
    rows[#rows + 1] = row
  end
  d.kv:SetRows(rows)
  local used = 0
  if R.SourceKind(r) == "i" then
    for _, id in ipairs(type(r.pat) == "table" and r.pat or {}) do
      if type(id) == "number" then
        used = used + 1
        local b = line(d, used, d.detailsCard.body)
        local label = clientItemName(id) or string.format(L["recipes.item"], id)
        b.id, b.label, b.link, b.entry = id, label, nil, { id = id }
        b.icon:SetTexture(itemIcon(id) or FALLBACK_ICON)
        b.name:SetText(ns.ItemInfo.ColorName(label, ns.ItemInfo.quality(id)))
        local best = ns.VendorSource and ns.VendorSource.Best(id)
        b.right:SetText(best and ns.VendorLogic.Name(best.seller.vendor) or "")
        W.SetColor(b.right, "textSecondary")
        b.vendorLink:SetNpc(best and best.seller.vendor.npc or nil)
        b:Show()
        d.layout.patterns[#d.layout.patterns + 1] = b
      end
    end
  end
  -- Reagents with the stock of this character.
  local reagents, crafts = R.Reagents(r.mats, ctx.stock)
  d.crafts:SetText(crafts and crafts > 0 and string.format(L["recipes.crafts"], crafts) or "")
  local items = type(ctx.data.items) == "table" and ctx.data.items or {}
  d.items = items
  for _, m in ipairs(reagents) do
    used = used + 1
    local b = line(d, used, d.reagentCard.body)
    local info = items[m.id] or {}
    local label = ns.ItemInfo.name(m.id, { de = info.de, en = info.en }, string.format(L["recipes.item"], m.id))
    b.id, b.label, b.link = m.id, label, nil
    b.producers = Data.Producers(m.id, ctx.slug, r.s)
    b.go:SetShown(b.producers ~= nil)
    b.entry = { id = m.id, de = info.de, en = info.en, icon = info.ico }
    b.icon:SetTexture(iconPath(info.ico) or itemIcon(m.id) or FALLBACK_ICON)
    b.name:SetText(ns.ItemInfo.ColorName(label, ns.ItemInfo.quality(m.id)))
    -- Have / need: green with a check mark once the stock covers the need, else the lighter red.
    local enough = m.have >= m.need
    b.right:SetText(string.format("%d / %d", m.have, m.need))
    W.SetColor(b.right, enough and "statUp" or "statDown")
    b.check:SetShown(enough)
    b.vendorLink:SetNpc(nil)
    b:Show()
    d.layout.reagents[#d.layout.reagents + 1] = b
  end
  d.reagentCard:SetShown(#reagents > 0)
  d.reagentCard:SetSub(L["recipes.haveNeed"])
  if d.profit then
    P.PaintProfit(d, d.profit, items)
  end
  for i = used + 1, #d.lines do
    d.lines[i]:Hide()
  end
  d.layout.used = used
  d:ShowTarget()
end

local function lineRowH()
  return K.scaledHeight(26)
end

-- Places an item line and anchors its chevron left of what sits at its right.
local function layoutLine(b, y, width, rowH)
  b:ClearAllPoints()
  b:SetPoint("TOPLEFT", 0, -y)
  b:SetSize(math.max(40, width), rowH)
  local last = b.check:IsShown() and b.check or b.right
  b.go:ClearAllPoints()
  b.go:SetPoint("RIGHT", last, "LEFT", -4, 0)
end

-- Body of the DETAILS card: the facts, then the pattern items of a recipe item, then the crafters button.
function layoutDetails(d, width)
  d.kv:ClearAllPoints()
  d.kv:SetPoint("TOPLEFT", d.detailsCard.body, "TOPLEFT", 0, 0)
  local y = d.kv:fgLayout(width)
  local rowH = lineRowH()
  if #d.layout.patterns > 0 then
    y = y + 6
    for _, b in ipairs(d.layout.patterns) do
      layoutLine(b, y, width, rowH)
      y = y + rowH
    end
  end
  if d.crafters:IsShown() then
    y = y + 8
    d.crafters:ClearAllPoints()
    d.crafters:SetPoint("TOPLEFT", d.detailsCard.body, "TOPLEFT", 0, -y)
    d.crafters:SetWidth(math.min(width, d.crafters:Fit(width)))
    y = y + d.crafters:GetHeight()
  end
  return y
end

-- Body of the REAGENTS card: one line per reagent, then what the stock allows.
function layoutReagents(d, width)
  local rowH = lineRowH()
  local y = 0
  for _, b in ipairs(d.layout.reagents) do
    layoutLine(b, y, width, rowH)
    y = y + rowH
  end
  local text = d.crafts:GetText()
  local h = text ~= nil and text ~= "" and W.FitLabel(d.crafts, width) or 0
  d.crafts:SetShown(h > 0)
  if h > 0 then
    d.crafts:ClearAllPoints()
    d.crafts:SetPoint("TOPLEFT", d.reagentCard.body, "TOPLEFT", 0, -(y + 6))
    y = y + 6 + h
  end
  return y
end

-- Fills the AUCTION MATH card from a RecipeProfitLogic.Profit result.
function P.PaintProfit(d, pr, items)
  local CL = ns.CostLogic
  local function money(c)
    return CL.Format(c) or "0"
  end
  local rows = {}
  local mark = pr.confidence == "ok" and "" or " ~"
  if not pr.enchant then
    if pr.sell then
      local text = pr.yield > 1 and string.format("%d x %s = %s", pr.yield, money(pr.sellUnit), money(pr.sell))
        or money(pr.sell)
      if pr.sellAge then
        text = text .. " (" .. string.format(L["recipes.profit.age"], pr.sellAge) .. ")"
      end
      rows[#rows + 1] = { key = "recipes.profit.sell", value = text }
      rows[#rows + 1] = { key = "recipes.profit.fee", value = "-" .. money(pr.fee) }
    else
      rows[#rows + 1] = { key = "recipes.profit.sell", value = L["recipes.profit.none"], color = "textMuted" }
    end
  end
  rows[#rows + 1] = { key = "recipes.profit.mats", value = money(pr.mats) .. (pr.missing > 0 and " ~" or "") }
  if pr.profit ~= nil then
    rows[#rows + 1] = {
      key = "recipes.profit.profit",
      value = ns.RecipeProfitLogic.Signed(pr.profit) .. mark,
      color = pr.profit >= 0 and "statUp" or "statDown",
    }
    if pr.margin then
      rows[#rows + 1] = {
        key = "recipes.profit.margin",
        value = string.format("%+d%%", math.floor(pr.margin * 100 + 0.5)) .. mark,
        color = pr.margin >= 0 and "statUp" or "statDown",
      }
    end
  end
  d.profitKv:SetRows(rows)
  local lines = {}
  for _, l in ipairs(pr.lines) do
    local info = items[l.id] or {}
    local name = ns.ItemInfo.name(l.id, { de = info.de, en = info.en }, string.format(L["recipes.item"], l.id))
    local how = L["recipes.profit.how." .. l.how]
    if l.unit then
      lines[#lines + 1] = string.format("%s: %d x %s = %s (%s)", name, l.qty, money(l.unit), money(l.total), how)
    else
      lines[#lines + 1] = string.format("%s: %d x (%s)", name, l.qty, how)
    end
  end
  d.profitLines:SetText(table.concat(lines, "\n"))
  local hint = { pr.enchant and L["recipes.profit.enchant"] or L["recipes.profit.hint"] }
  if not pr.enchant and not pr.sell then
    hint[#hint + 1] = L["recipes.profit.noSell"]
    if pr.vendorSell then
      hint[#hint + 1] = string.format(L["recipes.profit.vendorSell"], money(pr.vendorSell))
    end
  end
  if pr.confidence == "partial" then
    hint[#hint + 1] = L["recipes.profit.partial"]
  elseif pr.confidence == "stale" then
    hint[#hint + 1] = L["recipes.profit.stale"]
  end
  d.profitHint:SetText(table.concat(hint, " "))
end

-- Body of the AUCTION MATH card.
function layoutProfit(d, width)
  d.profitKv:ClearAllPoints()
  d.profitKv:SetPoint("TOPLEFT", d.profitCard.body, "TOPLEFT", 0, 0)
  local y = d.profitKv:fgLayout(width)
  local linesH = W.FitLabel(d.profitLines, width)
  d.profitLines:ClearAllPoints()
  d.profitLines:SetPoint("TOPLEFT", d.profitCard.body, "TOPLEFT", 0, -(y + 8))
  y = y + 8 + linesH
  local hintH = W.FitLabel(d.profitHint, width)
  d.profitHint:ClearAllPoints()
  d.profitHint:SetPoint("TOPLEFT", d.profitCard.body, "TOPLEFT", 0, -(y + 8))
  return y + 8 + hintH
end

-- Places the detail widgets from the top and returns the height; the wrapped texts get their width
-- before their height is read.
local function layoutDetail(d, width)
  d:SetWidth(width)
  d.pick:ClearAllPoints()
  d.pick:SetPoint("TOPLEFT", 0, 0)
  d.pick:SetWidth(width)
  if not d.recipe then
    return math.max(d.pick:GetStringHeight(), 16)
  end
  local gap = Theme.space.sm
  d.hero:ClearAllPoints()
  d.hero:SetPoint("TOPLEFT", d, "TOPLEFT", 0, 0)
  local heroH = d.hero:fgLayout(width)
  local actionsW = d.actions:GetWidth() + Theme.space.sm
  d.nameButton:ClearAllPoints()
  d.nameButton:SetPoint("TOPLEFT", d, "TOPLEFT", 0, 0)
  d.nameButton:SetSize(math.max(20, width - actionsW), math.max(20, heroH))
  local y = heroH + gap
  local fin = d.finished
  if fin:IsShown() then
    local button = fin.button
    button:SetWidth(button:Fit(math.max(60, width - FIN_QTY_W - 6)))
    fin:SetSize(FIN_QTY_W + 6 + button:GetWidth(), ADD_H)
    fin:ClearAllPoints()
    fin:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -y)
    y = y + ADD_H + gap
  end
  -- The add row follows the finished row (same grid) so it needs no scrolling.
  local add = d.add
  if add:IsShown() then
    local button = add.button
    button:SetWidth(button:Fit(math.max(60, width - FIN_QTY_W - 6)))
    add:SetSize(width, ADD_H)
    add:ClearAllPoints()
    add:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -y)
    add.name:ClearAllPoints()
    add.name:SetPoint("LEFT", button, "RIGHT", 8, 0)
    add.name:SetPoint("RIGHT", add, "RIGHT", 0, 0)
    y = y + ADD_H + gap
  elseif d.addHint:IsShown() then
    d.addHint:ClearAllPoints()
    d.addHint:SetPoint("TOPLEFT", 0, -y)
    y = y + W.FitLabel(d.addHint, width) + gap
  end
  d.detailsCard:ClearAllPoints()
  d.detailsCard:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -y)
  y = y + d.detailsCard:fgLayout(width) + gap
  -- Reagents and auction math side by side where the pane is wide enough.
  d.cards:ClearAllPoints()
  d.cards:SetPoint("TOPLEFT", d, "TOPLEFT", 0, -y)
  local cardsH = d.cards:fgLayout(width)
  if cardsH > 0 then
    y = y + cardsH + gap
  end
  d.hint:ClearAllPoints()
  d.hint:SetPoint("TOPLEFT", 0, -y)
  d.hint:SetWidth(width)
  y = y + d.hint:GetStringHeight()
  return y
end

-- Source marker of a recipe not taught by a trainer ------------------------------------------------------

local RAID_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local ORIGIN_ICONS = {
  favor = "Interface\\Icons\\INV_Misc_Coin_17",
  rep = "Interface\\Icons\\INV_Banner_01",
  vendor = "Interface\\Icons\\INV_Misc_Coin_01",
  drop = "Interface\\Icons\\INV_Misc_Bag_08",
  world = "Interface\\Icons\\INV_Misc_Map_01",
  quest = "Interface\\GossipFrame\\AvailableQuestIcon",
  object = "Interface\\Icons\\INV_Misc_Gear_01",
  dungeon = RAID_ICON .. "8",
  unknown = FALLBACK_ICON,
}
local FACTION_ORDER = { a = { "a", "h", "b" }, h = { "h", "a", "b" } }
local STANDINGS = {
  hated = true,
  hostile = true,
  unfriendly = true,
  neutral = true,
  friendly = true,
  honored = true,
  revered = true,
  exalted = true,
}

-- Marker texture of a recipe, nil for a trainer recipe and for item recipes without source data: a question
-- mark on every undocumented pattern would drown the markers that carry information (filter still lists them).
function P.OriginIcon(r)
  if not r.rs then
    return nil
  end
  return ns.ResolveIcon(ORIGIN_ICONS[R.Origin(r)], FALLBACK_ICON)
end

local function str(v)
  return type(v) == "string" and v ~= "" and v or nil
end

-- Joins the non-empty parts; parts may hold nil holes, so the count is passed.
local function placeText(...)
  local out = {}
  for i = 1, select("#", ...) do
    local v = str((select(i, ...)))
    if v then
      out[#out + 1] = v
    end
  end
  return table.concat(out, ", ")
end

local function costLine(cost)
  local parts = {}
  if type(cost.c) == "number" and cost.c > 0 then
    parts[#parts + 1] = ns.CostLogic.Format(cost.c)
  end
  if type(cost.fv) == "number" and cost.fv > 0 then
    parts[#parts + 1] = string.format(L["recipes.tip.favor"], cost.fv)
  end
  -- it is { item id (0 = unknown), count, name } as exported; named fields are accepted too.
  local it = type(cost.it) == "table" and cost.it or nil
  local itName = it and str(it.name or it[3])
  if itName then
    parts[#parts + 1] = string.format(L["recipes.tip.item"], tonumber(it.count or it[2]) or 1, itName)
  end
  if #parts == 0 then
    return nil
  end
  return { text = string.format(L["recipes.tip.cost"], table.concat(parts, ", ")) }
end

local function repLine(rep)
  if type(rep) ~= "table" or not str(rep.n) then
    return nil
  end
  local st = STANDINGS[rep.st] and L["recipes.st." .. rep.st] or str(rep.st)
  return { text = string.format(L["recipes.tip.rep"], st and (rep.n .. ", " .. st) or rep.n) }
end

-- Tooltip content of the marker: title (type of the source) and the lines of what the data knows. Every
-- field but rs.k is optional. faction is "a", "h" or nil; the own faction's NPCs come first.
function P.SourceSpec(r, faction)
  local k = R.Origin(r)
  local rs = type(r.rs) == "table" and r.rs or {}
  local lines = {}
  local byFaction = { a = {}, h = {}, b = {} }
  local drops = {}
  for _, npc in ipairs(type(rs.npcs) == "table" and rs.npcs or {}) do
    -- Drop sources are creatures of no faction: one list under the drop header.
    local list = k == "drop" and drops or byFaction[npc.fa] or byFaction.b
    if str(npc.n) then
      local text = placeText(npc.n, npc.pl, npc.z)
      if type(npc.dr) == "number" and npc.dr > 0 then
        text = text .. " (" .. RL.ChanceText(npc.dr, ns.GetActiveLocale()) .. ")"
      end
      list[#list + 1] = { text = text }
      -- Sellers of one recipe can ask different standings and prices: those sit on the NPC.
      local npcRep = repLine(npc.rep)
      if npcRep then
        npcRep.text = "  " .. npcRep.text
        list[#list + 1] = npcRep
      end
      local npcCost = type(npc.cost) == "table" and costLine(npc.cost) or nil
      if npcCost then
        npcCost.text = "  " .. npcCost.text
        list[#list + 1] = npcCost
      end
    end
  end
  if #drops > 0 then
    lines[#lines + 1] = { text = L["recipes.tip.drops"], color = "accent2" }
    for _, entry in ipairs(drops) do
      lines[#lines + 1] = entry
    end
  end
  for _, f in ipairs(FACTION_ORDER[faction] or FACTION_ORDER.a) do
    if #byFaction[f] > 0 then
      lines[#lines + 1] = { text = L["recipes.tip." .. f], color = "accent2" }
      for _, entry in ipairs(byFaction[f]) do
        lines[#lines + 1] = entry
      end
    end
  end
  local lv = type(rs.lv) == "table" and rs.lv or {}
  local lo = type(lv[1]) == "number" and math.floor(lv[1]) or 0
  if lo > 0 then
    local hi = type(lv[2]) == "number" and math.floor(lv[2]) or 0
    lines[#lines + 1] = {
      text = hi > lo and string.format(L["recipes.tip.level"], lo, hi) or string.format(L["recipes.tip.levelOne"], lo),
    }
  end
  local cost = type(rs.cost) == "table" and costLine(rs.cost) or nil
  if cost then
    lines[#lines + 1] = cost
  end
  local rep = repLine(rs.rep)
  if rep then
    lines[#lines + 1] = rep
  end
  if type(rs.quest) == "table" and str(rs.quest.n) then
    lines[#lines + 1] = { text = string.format(L["recipes.tip.quest"], rs.quest.n) }
  end
  local dun = type(rs.dun) == "table" and rs.dun or nil
  if dun and str(dun.n) then
    lines[#lines + 1] = { text = string.format(L["recipes.tip.dungeon"], dun.n) }
  end
  if dun and str(dun.boss) then
    lines[#lines + 1] = { text = string.format(L["recipes.tip.boss"], dun.boss) }
  end
  local obj = type(rs.obj) == "table" and rs.obj or nil
  if obj and str(obj.n) then
    lines[#lines + 1] = { text = string.format(L["recipes.tip.object"], placeText(obj.n, obj.z)) }
  end
  -- Known drop places, unless the dungeon block already names the boss.
  if not dun and #drops == 0 and type(r.bd) == "table" and #r.bd > 0 then
    lines[#lines + 1] = { text = L["recipes.tip.drops"], color = "accent2" }
    for _, d in ipairs(r.bd) do
      local zone = type(d.zone) == "table" and (d.zone[lang()] or d.zone.en or d.zone.de) or nil
      if str(d.n) then
        lines[#lines + 1] = { text = placeText(d.n, zone) }
      end
    end
  end
  return { title = L["recipes.src." .. k], lines = lines }
end

local function ownFaction()
  local group = rawget(_G, "UnitFactionGroup") and UnitFactionGroup("player")
  return group == "Alliance" and "a" or group == "Horde" and "h" or nil
end

local MAX_SELLERS = 5

-- Rows of the "Learned from" fact for K.KeyValue: the kind of source first, then every seller or drop NPC (own
-- faction first) with a link to its vendor page and a map place where the vendor data knows one, then quest,
-- dungeon, object, price and standing as far as the data has them.
function P.SourceRows(r)
  local rs = type(r.rs) == "table" and r.rs or {}
  local kind = R.SourceKind(r)
  local text = L["recipes.srcUnknown"]
  if kind == "t" then
    local rank = r.rank and L["profroute.rank." .. r.rank]
    text = rank and rank ~= "profroute.rank." .. r.rank and string.format(L["recipes.srcTrainerRank"], rank)
      or L["recipes.srcTrainer"]
  elseif kind == "i" then
    local origin = R.Origin(r)
    text = origin ~= "unknown" and L["recipes.src." .. origin] or L["recipes.srcItem"]
  end
  local rows = { { key = "recipes.kv.source", value = text } }
  local npcs = {}
  for _, f in ipairs(FACTION_ORDER[ownFaction()] or FACTION_ORDER.a) do
    for _, npc in ipairs(type(rs.npcs) == "table" and rs.npcs or {}) do
      if (npc.fa or "b") == f and str(npc.n) then
        npcs[#npcs + 1] = npc
      end
    end
  end
  local index = #npcs > 0 and ns.VendorSource.Index() or nil
  for i = 1, math.min(#npcs, MAX_SELLERS) do
    local npc = npcs[i]
    local entry = index and type(npc.id) == "number" and index.byNpc[npc.id] or nil
    local value = placeText(npc.n, npc.pl, npc.z)
    if type(npc.dr) == "number" and npc.dr > 0 then
      value = value .. " (" .. RL.ChanceText(npc.dr, ns.GetActiveLocale()) .. ")"
    end
    rows[#rows + 1] = {
      value = value,
      color = entry and "accent2" or nil,
      tip = entry and L["recipes.vendorTip"] or nil,
      onClick = entry and function()
        ns.VendorsPage.OpenVendor(npc.id)
      end or nil,
      place = entry and ns.VendorLogic.Place(entry, ns.VendorSource.ZoneName(entry)) or nil,
    }
  end
  local function add(value)
    if value then
      rows[#rows + 1] = { value = value }
    end
  end
  add(type(rs.quest) == "table" and str(rs.quest.n) and string.format(L["recipes.tip.quest"], rs.quest.n) or nil)
  local dun = type(rs.dun) == "table" and rs.dun or nil
  add(dun and str(dun.n) and string.format(L["recipes.tip.dungeon"], dun.n) or nil)
  add(dun and str(dun.boss) and string.format(L["recipes.tip.boss"], dun.boss) or nil)
  local obj = type(rs.obj) == "table" and rs.obj or nil
  add(obj and str(obj.n) and string.format(L["recipes.tip.object"], placeText(obj.n, obj.z)) or nil)
  local cost = type(rs.cost) == "table" and costLine(rs.cost) or nil
  add(cost and cost.text)
  local rep = repLine(rs.rep)
  add(rep and rep.text)
  return rows
end

function P.ShowSourceTooltip(owner, r)
  local spec = P.SourceSpec(r, ownFaction())
  spec.anchor = "ANCHOR_RIGHT"
  W.Tooltip.Show(owner, spec)
end

-- Tooltip of a recipe: the item (else the spell) tooltip, then who knows it and what changed.
function P.ShowTooltip(owner, r, skill, pr)
  local lines = {}
  if skill then
    -- The difficulty in words next to its color.
    local band = R.Band(r.sk, skill)
    lines[#lines + 1] = { text = string.format(L["recipes.bandAt"], skill, bandName(band)), color = bandColor(band) }
    local level = R.Level(r)
    if level ~= math.huge then
      lines[#lines + 1] = { text = string.format(L["recipes.rowSkill"], level), color = "textSecondary" }
    end
  end
  local owners = Known.Owners(r.s)
  if #owners > 0 then
    local names = {}
    for _, o in ipairs(owners) do
      names[#names + 1] = o.name
    end
    lines[#lines + 1] = { text = string.format(L["recipes.learned"], table.concat(names, ", ")), color = "success" }
  end
  if r.ch then
    lines[#lines + 1] = { text = L["recipes.changedNote"], color = "accent2" }
  end
  if r.rm then
    lines[#lines + 1] = { text = L["recipes.removedNote"], color = "warning" }
  end
  if pr then
    local function money(c)
      return ns.CostLogic.Format(c) or "0"
    end
    if pr.sell then
      lines[#lines + 1] = { text = string.format(L["recipes.tip.sell"], money(pr.sell)), color = "textSecondary" }
    end
    if pr.mats > 0 then
      lines[#lines + 1] = { text = string.format(L["recipes.tip.mats"], money(pr.mats)), color = "textSecondary" }
    end
    if pr.profit ~= nil then
      lines[#lines + 1] = {
        text = string.format(L["recipes.tip.profit"], ns.RecipeProfitLogic.Signed(pr.profit))
          .. (pr.confidence == "ok" and "" or " ~"),
        color = pr.profit >= 0 and "statUp" or "statDown",
      }
    end
  end
  W.Tooltip.Show(owner, {
    link = r.i and ("item:" .. r.i) or nil,
    spell = not r.i and r.s or nil,
    title = R.Name(r, lang()),
    lines = lines,
  })
end

-- Skill strip and list rows -----------------------------------------------------------------------------

local function newStrip(parent)
  local strip = CreateFrame("Frame", nil, parent)
  strip:SetHeight(STRIP_H)
  strip.back = strip:CreateTexture(nil, "BACKGROUND")
  strip.back:SetAllPoints()
  ns.Bind(strip, function()
    strip.back:SetColorTexture(Theme.color("surface3"))
  end)
  strip.segments = {}
  strip.marker = strip:CreateTexture(nil, "OVERLAY")
  strip.marker:SetWidth(2)
  strip.marker:SetColorTexture(1, 1, 1, 1)
  strip:EnableMouse(true)
  strip:SetScript("OnEnter", function(self)
    if self.sk then
      W.Tooltip.Show(self, { title = L["recipes.bandsTip"], text = bandsText(self.sk), anchor = "ANCHOR_TOP" })
    end
  end)
  strip:SetScript("OnLeave", ns.HideTooltip)
  -- Draws the bands of `sk` (nil: bare track) over the slider range 1..max and the skill marker.
  function strip:Draw(width)
    local max, skill = self.max or 1, self.skill or 1
    width = width or self:GetWidth()
    if not width or width < 1 then
      return
    end
    local segs = self.sk and R.Segments(self.sk, max) or {}
    for i, s in ipairs(segs) do
      local t = self.segments[i]
      if not t then
        t = self:CreateTexture(nil, "ARTWORK")
        self.segments[i] = t
      end
      t:SetColorTexture(Theme.color(bandColor(s.band)))
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", self, "TOPLEFT", math.floor((s.from - 1) / max * width), 0)
      t:SetSize(math.max(1, math.floor((s.to - s.from + 1) / max * width)), STRIP_H)
      t:Show()
    end
    for i = #segs + 1, #self.segments do
      self.segments[i]:Hide()
    end
    self.marker:ClearAllPoints()
    self.marker:SetPoint("TOPLEFT", self, "TOPLEFT", math.min(width - 2, math.floor((skill - 1) / max * width)), 2)
    self.marker:SetHeight(STRIP_H + 4)
  end
  function strip:Paint(sk, max, skill)
    self.sk, self.max, self.skill = sk, max, skill
    self:Draw()
  end
  strip:SetScript("OnSizeChanged", function(self, width)
    self:Draw(width)
  end)
  return strip
end

local BAR_W = 3

local function newRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  -- Gold edge of the selected row.
  row.edge = W.Border(row, "selected", 1, 1)
  row.edge.show(false)
  -- Difficulty bar at the left edge; the name color and the tooltip carry the same band in words.
  row.bar = row:CreateTexture(nil, "ARTWORK")
  row.bar:SetWidth(BAR_W)
  row.bar:SetPoint("TOPLEFT", 0, 0)
  row.bar:SetPoint("BOTTOMLEFT", 0, 0)
  row.level = W.Meta(row, { justify = "RIGHT" })
  -- Leaves room for the wishlist star and the share icon at the right edge.
  row.level:SetPoint("RIGHT", -(8 + ns.WishlistStar.SIZE + SHARE_SIZE + 6), 0)
  row.level:SetWidth(34)
  row.dot = row:CreateTexture(nil, "ARTWORK")
  row.dot:SetSize(8, 8)
  row.dot:SetPoint("RIGHT", row.level, "LEFT", -6, 0)
  -- Known dot: filled for this character, ring for another character of the roster (legend under the list).
  row.check = K.StatusDot(row, { state = "ok" })
  row.check:EnableMouse(false)
  row.check:SetPoint("RIGHT", row.level, "LEFT", -6, 0)
  row.changed = W.Text(row, { text = "*", role = "ui", color = "accent2", justify = "CENTER" })
  row.changed:SetPoint("RIGHT", row.check, "LEFT", -4, 0)
  row.changed:SetWidth(10)
  row.arrow = W.Glyph(row, "chevron-right", 12, "textSecondary")
  row.icon = K.IconFrame(row, { size = Theme.size.iconFrame.sm })
  -- Crafting profit at auction prices, right aligned in a column of fixed width.
  row.profit = W.Text(row, { role = "small", justify = "RIGHT" })
  row.profit:SetPoint("RIGHT", row.changed, "LEFT", -4, 0)
  row.profit:SetWidth(profitColumnWidth())
  row.origin = CreateFrame("Button", nil, row)
  row.origin:SetSize(ORIGIN_SIZE, ORIGIN_SIZE)
  row.origin:SetPoint("RIGHT", row.profit, "LEFT", -4, 0)
  row.origin.tex = row.origin:CreateTexture(nil, "ARTWORK")
  row.origin.tex:SetAllPoints()
  row.origin:SetScript("OnEnter", function(self)
    if self.recipe then
      P.ShowSourceTooltip(self, self.recipe)
    end
  end)
  row.origin:SetScript("OnLeave", ns.HideTooltip)
  row.origin:SetScript("OnClick", function(self)
    self:GetParent():Click()
  end)
  ns.Focus.register(row.origin, function(self)
    self:GetParent():Click()
  end)
  row.origin:Hide()
  row.title = W.Text(row, { role = "ui" })
  row.title:SetPoint("RIGHT", row.profit, "LEFT", -6, 0)
  row.hover = false
  function row:paint()
    local head = self.item and self.item.kind == "head"
    if self.selected then
      self.bg:SetColorTexture(Theme.fillColor("selected"))
    elseif self.hover then
      self.bg:SetColorTexture(Theme.fillColor("hover"))
    elseif head then
      self.bg:SetColorTexture(Theme.color("surface2"))
    else
      self.bg:SetColorTexture(Theme.fillColor())
    end
    self.edge.show(self.selected == true)
  end
  row:SetScript("OnEnter", function(self)
    self.hover = true
    self:paint()
    if self.recipe then
      P.ShowTooltip(self, self.recipe, self.skill, self.profitResult)
    end
  end)
  row:SetScript("OnLeave", function(self)
    self.hover = false
    self:paint()
    ns.HideTooltip()
  end)
  -- After the row's own OnEnter and OnLeave: a later SetScript would drop the hooks of the icon.
  row.share = ns.PageShare.RowButton(row, { size = SHARE_SIZE })
  row.share:SetPoint("RIGHT", row, "RIGHT", -(2 + ns.WishlistStar.SIZE + 2), 0)
  ns.Focus.register(row, function(self)
    self:Click()
  end)
  -- Spoken name: the recipe with its difficulty word (the bar and the name color alone would be color only).
  function row.fgName()
    local item = row.item
    if not item then
      return nil
    end
    if item.kind == "head" then
      return item.band and bandName(item.band) or item.name
    end
    return string.format("%s, %s", R.Name(item.recipe, lang()), bandName(R.Band(item.recipe.sk, row.skill or 1)))
  end
  return row
end

-- Paints one display row (head or recipe) of R.Rows.
local function bindRow(row, item, ctx)
  row.item = item
  row.skill = ctx.skill
  local indent = 6 + item.depth * 12
  local isHead = item.kind == "head"
  row.recipe = not isHead and item.recipe or nil
  row.selected = row.recipe ~= nil and row.recipe.s == ctx.selected
  row.share:SetTarget(
    not isHead and ctx.slug and item.recipe.s and ("professions/" .. ctx.slug .. "/" .. item.recipe.s) or nil
  )
  row.arrow:SetShown(isHead)
  row.icon:SetShown(not isHead)
  row.bar:SetShown(not isHead)
  row.check:SetShown(false)
  row.changed:SetShown(false)
  row.origin.recipe = nil
  row.origin:Hide()
  row.check:ClearAllPoints()
  row.check:SetPoint("RIGHT", isHead and row.dot or row.level, "LEFT", -6, 0)
  row.title:ClearAllPoints()
  row.title:SetPoint("RIGHT", row.profit, "LEFT", -6, 0)
  row.profit:SetShown(not isHead)
  row.profitResult = nil
  if isHead then
    row.arrow:ClearAllPoints()
    row.arrow:SetPoint("LEFT", indent, 0)
    row.arrow:SetIcon(item.open and "chevron-down" or "chevron-right")
    row.title:SetPoint("LEFT", indent + 18, 0)
    row.title:SetText(item.band and bandName(item.band) or item.name)
    W.SetColor(row.title, "heading")
    row.level:SetText(tostring(item.count))
    if item.band then
      row.dot:SetColorTexture(Theme.color(bandColor(item.band)))
    end
    row.dot:SetShown(item.band ~= nil)
  else
    local r = item.recipe
    local band = R.Band(r.sk, ctx.skill)
    row.dot:Hide()
    row.bar:SetColorTexture(Theme.color(bandColor(band)))
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", indent + BAR_W + 2, 0)
    row.icon:SetTexture(recipeIcon(r))
    row.title:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    local origin = P.OriginIcon(r)
    if origin then
      row.origin.recipe = r
      row.origin.tex:SetTexture(origin)
      row.origin:Show()
      row.title:ClearAllPoints()
      row.title:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
      row.title:SetPoint("RIGHT", row.origin, "LEFT", -4, 0)
    end
    row.profitResult = ctx.profits and ctx.profits[r]
    local pText, pColor = profitText(row.profitResult)
    row.profit:SetText(pText)
    W.SetColor(row.profit, pColor)
    row.title:SetText(R.Name(r, lang()))
    W.SetColor(row.title, r.rm and "textMuted" or bandColor(band))
    local level = R.Level(r)
    row.level:SetText(level == math.huge and "-" or tostring(level))
    local mine = ctx.known[r.s] == true
    local alt = not mine and ctx.altKnown and ctx.altKnown[r.s] == true
    row.check:SetShown(mine or alt)
    row.check:SetState(mine and "ok" or "info", mine and L["recipes.legend.known"] or L["recipes.legend.alt"])
    row.changed:SetShown(r.ch == true or r.rm == true)
  end
  if isHead then
    ns.WishlistStar.Bind(row, nil)
  else
    ns.WishlistStar.Bind(row, item.recipe.i)
    row.star:ClearAllPoints()
    row.star:SetPoint("RIGHT", row, "RIGHT", -2, 0)
  end
  row:paint()
end

-- Page --------------------------------------------------------------------------------------------------------

local function build(container)
  local view = ns.NewPageView(container)
  local s = view.stack
  -- The profession, skill and selected recipe come back from the last visit.
  local saved = Shop.RecipeView()
  local state = {
    slug = saved.slug,
    skill = saved.skill,
    query = "",
    source = nil,
    changed = false,
    learnable = false,
    unknown = false,
    removed = false,
    collapsed = {},
    selected = saved.selected,
  }
  -- What refresh() worked out for the shown profession; update() reuses it while the user filters.
  local ctx = { slug = Route.SLUGS[1], skill = 1, known = {} }
  local profitRev = 0
  local refresh, update, computeProfits

  ns.AddIntro(view, "recipes.intro")

  -- Header: profession icon, name and the skill line of the character.
  local header = CreateFrame("Frame", nil, view.content)
  header.icon = K.IconFrame(header, { size = Theme.size.iconFrame.lg })
  header.title = W.Text(header, { role = "h2", family = "heading", color = "heading", wrap = true })
  header.line = W.Text(header, { role = "ui", color = "textSecondary", wrap = true })
  -- The share and shopping-list buttons: right of the title when it fits, else in a row below.
  function header:fgGridLayout(width)
    local iconW = Theme.size.iconFrame.lg
    local textX = iconW + Theme.space.md
    local actW, actH = 0, 0
    for i, w in ipairs(self.actions) do
      actW = actW + w:GetWidth() + (i > 1 and CONTROL_GAP or 0)
      actH = math.max(actH, w:GetHeight())
    end
    local beside = width - textX - actW - CONTROL_GAP >= HEAD_TEXT_MIN
    local textW = math.max(20, width - textX - (beside and (actW + CONTROL_GAP) or 0))
    self.icon:ClearAllPoints()
    self.icon:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
    local titleH = W.FitLabel(self.title, textW)
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", self, "TOPLEFT", textX, 0)
    local lineH = W.FitLabel(self.line, textW)
    self.line:ClearAllPoints()
    self.line:SetPoint("TOPLEFT", self, "TOPLEFT", textX, -(titleH + Theme.space.xs))
    local h = math.max(K.scaledHeight(iconW), titleH + Theme.space.xs + lineH)
    local x, y, rowH = 0, h + Theme.space.sm, 0
    if beside then
      x, y = width - actW, math.floor((h - actH) / 2)
    end
    for _, w in ipairs(self.actions) do
      if not beside and x > 0 and x + w:GetWidth() > width then
        x, y, rowH = 0, y + rowH + Theme.space.sm, 0
      end
      w:ClearAllPoints()
      w:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
      x = x + w:GetWidth() + CONTROL_GAP
      rowH = math.max(rowH, w:GetHeight())
    end
    if not beside then
      h = y + rowH
    end
    self:SetSize(width, h)
    return h
  end
  s:Add(header, { gap = Theme.space.sm })

  -- Controls -----------------------------------------------------------------------------------------
  local controls = CreateFrame("Frame", nil, view.content)
  local options = {}
  local professions = W.Dropdown(controls, {
    key = "recipes.profession",
    width = DROPDOWN_W,
    options = options,
    get = function()
      return ctx.slug
    end,
    set = function(slug)
      state.slug, state.skill, state.selected, state.collapsed = slug, nil, nil, {}
      Shop.SetRecipeView(state.slug, state.skill, state.selected)
      refresh()
    end,
  })
  professions:SetWidth(DROPDOWN_W)

  local search = CreateFrame("Frame", nil, controls)
  search:SetSize(SEARCH_W, 46)
  local searchLabel = W.Text(search, { key = "recipes.search", role = "ui" })
  searchLabel:SetPoint("TOPLEFT")
  search.edit = W.EditBox(search, {
    placeholder = "recipes.searchPh",
    clear = true,
    onChange = function(text)
      state.query = text
      update()
    end,
  })
  search.edit:SetPoint("TOPLEFT", 0, -18)
  search.edit:SetWidth(SEARCH_W)

  local sourceOptions = {}
  for _, v in ipairs({ "all", "t", "i" }) do
    sourceOptions[#sourceOptions + 1] = { value = v, key = "recipes.src." .. v }
  end
  for _, v in ipairs(R.ORIGINS) do
    sourceOptions[#sourceOptions + 1] = { value = v, key = "recipes.src." .. v }
  end
  local source = W.Dropdown(controls, {
    key = "recipes.source",
    width = SOURCE_W,
    options = sourceOptions,
    get = function()
      return state.source or "all"
    end,
    set = function(v)
      state.source = v ~= "all" and v or nil
      update()
    end,
  })
  source:SetWidth(SOURCE_W)

  local sortOptions = {}
  for _, v in ipairs(ns.RecipeProfitLogic.SORTS) do
    sortOptions[#sortOptions + 1] = { value = v, key = "recipes.sort." .. v }
  end
  local sortBy = W.Dropdown(controls, {
    key = "recipes.sort",
    width = SORT_W,
    options = sortOptions,
    get = function()
      return Shop.Option("recipeSort")
    end,
    set = function(v)
      Shop.SetOption("recipeSort", v)
      update()
    end,
  })
  sortBy:SetWidth(SORT_W)

  local function toggle(field)
    local t = W.Toggle(controls, {
      key = "recipes." .. field,
      tooltip = "recipes." .. field,
      tooltipText = "recipes." .. field .. "Tip",
      get = function()
        return state[field]
      end,
      set = function(on)
        state[field] = on
        update()
      end,
    })
    t:SetWidth(TOGGLE_W)
    return t
  end
  local by = {
    changed = toggle("changed"),
    learnable = toggle("learnable"),
    unknown = toggle("unknown"),
    removed = toggle("removed"),
  }

  local skillBox = CreateFrame("Frame", nil, controls)
  skillBox:SetSize(SKILL_W, 44 + STRIP_H + 2)
  local sliderOpts = {
    key = "recipes.skill",
    min = 1,
    max = R.DEFAULT_MAX_SKILL,
    step = 1,
    get = function()
      return ctx.skill
    end,
    set = function(v)
      state.skill = v
      Shop.SetRecipeView(state.slug, state.skill, state.selected)
      update()
    end,
  }
  local slider = W.Slider(skillBox, sliderOpts)
  slider:SetPoint("TOPLEFT")
  slider:SetPoint("TOPRIGHT")
  local strip = newStrip(skillBox)
  strip:SetPoint("TOPLEFT", 0, -44)
  strip:SetPoint("TOPRIGHT", 0, -44)
  skillBox.strip = strip

  -- The small shopping list, in the title row.
  local small = CreateFrame("Frame", nil, header)
  small:SetSize(SMALL_W, 28)
  small.button = ns.ProfessionTracker.NewOpenButton(small, "recipes-small", { width = SMALL_W, height = 28 })
  small.button:SetPoint("TOPLEFT", 0, 0)
  small:SetWidth(small.button:GetWidth())
  -- The big shopping list, opened on the profession this page shows.
  local shop = CreateFrame("Frame", nil, header)
  shop:SetSize(SMALL_W, 28)
  shop.button = W.Action(shop, {
    label = "profroute.shop",
    icon = "open",
    width = SMALL_W,
    height = 28,
    tooltip = "profroute.shop",
    tooltipText = "profroute.shopTip",
    opens = true,
    onClick = function()
      if ctx.slug then
        Shop.SetOption("slug", ctx.slug)
      end
      ns.ProfessionShopWindow.Open()
    end,
  })
  shop.button.fgId = "recipes-shop"
  shop.button:SetPoint("TOPLEFT", 0, 0)
  shop:SetWidth(shop.button:GetWidth())

  -- Page link of the shown profession (professions/<slug>).
  local profShare = CreateFrame("Frame", nil, header)
  profShare:SetSize(W.MAP_ACTION_SIZE, 28)
  profShare.button = ns.PageShare.Button(profShare, {})
  profShare.button:SetPoint("TOPLEFT", 0, 0)

  header.actions = { profShare, shop, small }

  -- "n of m recipes", level with the filters.
  local summary = W.Text(controls, { role = "ui", color = "textSecondary" })
  summary.fgCenter = true

  -- Fields first, then filters, count and skill slider in one flow so the head stays low.
  local groups = {
    { professions, search, source, sortBy },
    { by.changed, by.learnable, by.unknown, by.removed, summary, skillBox },
  }
  function controls:fgGridLayout(width)
    skillBox:SetWidth(math.min(SKILL_W, width))
    summary:SetWidth(math.ceil(summary:GetStringWidth()) + 2)
    summary:SetHeight(math.max(1, math.ceil(summary:GetStringHeight())))
    local y = 0
    for _, group in ipairs(groups) do
      local x, row, rowH = 0, {}, 0
      local function flush()
        for _, e in ipairs(row) do
          e.item:SetPoint("TOPLEFT", self, "TOPLEFT", e.x, -(y + (e.item.fgCenter and (rowH - e.h) / 2 or 0)))
        end
        y, x, row, rowH = y + rowH + ROW_GAP, 0, {}, 0
      end
      for _, item in ipairs(group) do
        if item:IsShown() then
          local w, h = item:GetWidth(), item:GetHeight()
          if x > 0 and x + w > width then
            flush()
          end
          item:ClearAllPoints()
          row[#row + 1] = { item = item, x = x, h = h }
          x = x + w + CONTROL_GAP
          rowH = math.max(rowH, h)
        end
      end
      flush()
    end
    y = y - ROW_GAP
    self:SetHeight(y)
    return y
  end
  s:Add(controls, { gap = Theme.space.sm })

  local hint = ns.AddParagraph(view, nil, { role = "ui", color = "warning", gap = Theme.space.sm })
  -- Instead of the hint while the recipe add-on is off or missing: the button that switches it on.
  local banner = ns.PackageUI.Banner(view.content, Data.ADDON, {
    onLoaded = function()
      refresh()
    end,
    onResize = function()
      view:Layout()
    end,
  })
  s:Add(banner, { gap = Theme.space.sm })
  local note = ns.AddParagraph(view, nil, { role = "ui", color = "textMuted", gap = Theme.space.sm })

  -- List and detail -------------------------------------------------------------------------------------
  -- The head above stays fixed: the split takes the rest of the view, only the list and the detail scroll.
  local left = CreateFrame("Frame", nil, view.content)
  local rowH = K.scaledHeight(26)
  local list = W.ScrollList(left, {
    rowHeight = rowH,
    createRow = function(parent)
      local row = newRow(parent)
      row:SetScript(
        "OnClick",
        ns.Wrap("recipes-row", function(self, button)
          local item = self.item
          if not item then
            return
          end
          if item.kind == "head" then
            state.collapsed[item.id] = item.open or nil
            update()
          elseif shiftDown() then
            insertChatLink(chatLink(item.recipe, R.Name(item.recipe, lang())))
          elseif ns.ItemActions.Click(item.recipe.i, button) then
            return
          else
            state.slug, state.selected = ctx.slug, item.recipe.s
            Shop.SetRecipeView(state.slug, state.skill, state.selected)
            update()
            P.split:SetSelected(item.recipe.s)
            P.split:ShowDetail(true)
          end
        end)
      )
      return row
    end,
    bindRow = function(row, item)
      bindRow(row, item, {
        slug = ctx.slug,
        skill = ctx.skill,
        known = ctx.known,
        altKnown = ctx.altKnown,
        selected = state.selected,
        profits = ctx.profits,
      })
    end,
  })
  -- Under the list: what the known dots and the difficulty colors mean, in words.
  local legend = K.StatusLegend(left, {
    states = {
      { state = "ok", key = "recipes.legend.known" },
      { state = "info", key = "recipes.legend.alt" },
    },
  })
  local bandLegend = W.Text(left, { role = "small", color = "textSecondary", wrap = true })
  local detail
  local split = K.MasterDetail(view.content, {
    list = left,
    detail = function(width)
      -- The detail needs a real height: a zero-height frame inside the scroll child draws none of its widgets.
      local h = math.max(1, layoutDetail(detail, width))
      detail:SetHeight(h)
      return h
    end,
  })
  detail = newDetail(split.content)
  detail:SetPoint("TOPLEFT", split.content, "TOPLEFT", 0, 0)
  detail.relayout = function()
    view:Layout()
  end
  paintDetail(detail, nil, ctx)

  -- List, then the legend rows below it, in the pane the shell gives the left side.
  local function layoutLeft(width, height)
    local gap = Theme.space.sm
    local legendH = legend:fgGridLayout(width)
    local bandH = W.FitLabel(bandLegend, width)
    local listH = math.max(rowH * 3, height - legendH - bandH - 2 * gap)
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", left, "TOPLEFT", 0, 0)
    list:SetSize(width, listH)
    legend:ClearAllPoints()
    legend:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -(listH + gap))
    bandLegend:ClearAllPoints()
    bandLegend:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -(listH + gap + legendH + gap))
  end
  local baseLayout = split.fgGridLayout
  function split:fgGridLayout(width, room)
    if room and room.viewHeight then
      local free = math.floor(room.viewHeight - room.top - room.pad)
      room = {
        top = room.top,
        viewHeight = room.viewHeight,
        pad = room.pad,
        gap = room.gap,
        fill = {
          height = math.max(K.scaledHeight(SPLIT_MIN), free),
          mode = width < WIDE and "narrow" or "wide",
          listW = math.floor(width * LIST_SHARE),
        },
      }
    end
    local h = baseLayout(self, width, room)
    layoutLeft(left:GetWidth(), left:GetHeight())
    return h
  end
  s:Add(split, { gap = 0 })

  -- Refresh ------------------------------------------------------------------------------------------------

  local function fillOptions(own)
    for i = #options, 1, -1 do
      options[i] = nil
    end
    local mine = {}
    for _, p in ipairs(own) do
      mine[p.slug] = true
      options[#options + 1] = { value = p.slug, text = string.format("%s (%d/%d)", Route.Name(p.slug), p.skill, p.max) }
    end
    for _, slug in ipairs(Route.SLUGS) do
      if not mine[slug] then
        options[#options + 1] = { value = slug, text = Route.Name(slug) }
      end
    end
  end

  -- Profit of every recipe of the shown profession, once per profession and price update (never per
  -- keystroke). A failing price source leaves the column empty.
  function computeProfits()
    local key = ctx.slug .. ":" .. profitRev
    if ctx.profitKey == key and ctx.profitFirst == ctx.list[1] and ctx.profits then
      return
    end
    ctx.profitKey, ctx.profitFirst, ctx.profits = key, ctx.list[1], {}
    local plan = ns.ProfessionPlan
    local ok, env = pcall(plan and plan.ProfitEnv or function() end)
    if not (ok and env) then
      return
    end
    for _, r in ipairs(ctx.list) do
      local good, result = pcall(ns.RecipeProfitLogic.Profit, r, env)
      if good then
        ctx.profits[r] = result
      end
    end
  end

  -- Filter, rows, list, strip and detail from what refresh() collected.
  function update()
    if not ctx.data then
      return
    end
    ctx.skill = math.max(1, math.min(state.skill or ctx.ownSkill or 1, ctx.max))
    slider.Refresh()
    local filtered = R.Filter(ctx.list, {
      query = state.query,
      changed = state.changed,
      source = state.source,
      learnable = state.learnable,
      skill = ctx.skill,
      unknown = state.unknown,
      known = ctx.known,
      removed = state.removed,
    })
    local mode = Shop.Option("recipeSort")
    local flat = mode == "profit" or mode == "margin"
    local rows = R.Rows(ctx.data, mode == "skill" and filtered or R.SortBy(filtered, mode, lang(), ctx.profits), {
      lang = lang(),
      skill = ctx.skill,
      collapsed = state.collapsed,
      forceOpen = state.query ~= "",
      otherName = L["recipes.other"],
      presorted = true,
      flat = flat,
    })
    list:SetData(rows)
    local words = {}
    for _, band in ipairs(R.BANDS) do
      words[#words + 1] = hex(band) .. bandName(band) .. "|r"
    end
    bandLegend:SetText(L["recipes.legend.bands"] .. " " .. table.concat(words, "  "))
    summary:SetText(string.format(L["recipes.count"], #filtered, #ctx.list))
    local current = ctx.byId[state.selected]
    strip:Paint(current and current.sk or nil, ctx.max, ctx.skill)
    paintDetail(detail, current, {
      data = ctx.data,
      skill = ctx.skill,
      stock = current and stock() or {},
      slug = ctx.slug,
      profit = current and ctx.profits and ctx.profits[current] or nil,
    })
    if split.selected ~= current then
      split.selected = current
      split.scroll:ScrollTo(0)
    end
    view:Layout()
  end

  function refresh()
    local own = Shop.Own()
    fillOptions(own)
    ctx.slug = state.slug or (own[1] and own[1].slug) or Route.SLUGS[1]
    ctx.ownSkill, ctx.ownMax = nil, nil
    for _, p in ipairs(own) do
      if p.slug == ctx.slug then
        ctx.ownSkill, ctx.ownMax = p.skill, p.max
      end
    end
    professions.Refresh()
    profShare.button:SetTarget("professions/" .. ctx.slug)
    local data, recipes, status = Data.Get(ctx.slug)
    ctx.data = data
    local key = ns.CharRoster.CurrentKey()
    ctx.known = key and Known.Set(key) or {}
    ctx.altKnown = {}
    for other, set in pairs(Known.Sets()) do
      if other ~= key then
        for id in pairs(set) do
          ctx.altKnown[id] = true
        end
      end
    end
    local offered = banner:Update(data == nil and status == Data.STATUS.missing)
    hint:SetShown(data == nil and not offered)
    note:SetShown(false)
    split:SetShown(data ~= nil)
    summary:SetShown(data ~= nil)
    if not data then
      hint:SetText(Data.Hint(status))
      list:SetData({})
      view:Layout()
      return
    end
    ctx.list = R.Sort(recipes, lang())
    ctx.byId = {}
    for _, r in ipairs(ctx.list) do
      ctx.byId[r.s] = r
    end
    computeProfits()
    ctx.max = math.min(R.MaxSkill(ctx.list), R.MAX_SKILL)
    local knownCount = 0
    for _, r in ipairs(ctx.list) do
      if ctx.known[r.s] then
        knownCount = knownCount + 1
      end
    end
    header.icon:SetTexture(iconPath(PROFESSION_ICON[ctx.slug]) or FALLBACK_ICON)
    header.title:SetText(Route.Name(ctx.slug))
    local ownLine = ctx.ownSkill and string.format(L["recipes.skillLine"], ctx.ownSkill, ctx.ownMax or ctx.max)
      or L["recipes.skillNone"]
    header.line:SetText(ownLine .. " | " .. string.format(L["recipes.counts"], #ctx.list, knownCount))
    sliderOpts.max = ctx.max
    slider.slider:SetMinMaxValues(1, ctx.max)
    local noKnown = key == nil or #Known.Ids(key) == 0
    note:SetShown(noKnown)
    note:SetText(noKnown and L["recipes.noneKnown"] or "")
    update()
  end

  -- Page link of the header: the profession. A recipe has its own share button.
  function view:ShareState()
    return { ctx.slug }
  end

  -- Deep link professions/<slug>/<spell id> (from the search): that profession with the recipe
  -- selected and the list filtered by its name, every other filter off. Without params the page
  -- stays as the user left it.
  function view:Show(params)
    local slug = params and params[1]
    if slug and Route.PROFESSIONS[slug] then
      state.slug, state.skill, state.selected, state.collapsed = slug, nil, tonumber(params[2]), {}
      Shop.SetRecipeView(state.slug, state.skill, state.selected)
      state.query, state.source = "", nil
      state.changed, state.learnable, state.unknown, state.removed = false, false, false, false
      refresh()
      local found = ctx.data and ctx.byId[state.selected]
      if found then
        state.query = R.Name(found, lang())
      end
      search.edit.edit:SetText(state.query)
      source.Refresh()
      sortBy.Refresh()
      for _, t in pairs(by) do
        t.Refresh()
      end
      update()
      if found then
        split:ShowDetail(true)
      end
      return
    end
    sortBy.Refresh()
    refresh()
  end
  local function whenVisible()
    if container:IsVisible() then
      refresh()
    end
  end
  ns.On("FG_RECIPES_CHANGED", whenVisible)
  ns.On("FG_ROSTER_CHANGED", whenVisible)
  ns.On("FG_UI_REFRESHED", whenVisible)
  ns.On("FG_PRICES_UPDATED", function()
    profitRev = profitRev + 1
    ns.Debounce("recipes-prices", 0.5, function()
      if container:IsVisible() and ctx.data then
        computeProfits()
        update()
      end
    end)
  end)
  ns.On("SKILL_LINES_CHANGED", function()
    ns.Debounce("recipes-skill", 0.5, whenVisible)
  end)
  ns.On("GET_ITEM_INFO_RECEIVED", function()
    ns.Debounce("recipes-items", 0.5, whenVisible)
  end)
  P.view, P.options, P.state, P.list, P.detail, P.split = view, options, state, list, detail, split
  P.controls = {
    professions = professions,
    search = search,
    source = source,
    sort = sortBy,
    small = small.button,
    toggles = by,
    slider = slider,
    strip = strip,
    share = profShare.button,
  }
  return view
end

ns.RegisterPage({
  id = "professions",
  order = 410,
  group = "professions",
  title = "page.professions",
  icon = ns.ICONS.professions,
  aliases = { "berufe", "professions", "rezepte", "recipes" },
  crumbLabel = function(param, index)
    if index == 1 and Route.PROFESSIONS[param] then
      return Route.Name(param)
    end
    return index == 2 and "#" .. param or param
  end,
  build = build,
})
