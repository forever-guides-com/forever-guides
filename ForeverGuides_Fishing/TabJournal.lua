-- Fishing helper, the tab "Catch journal" of the fishing page: the fish with count, last catch and places, the places
-- with the fish caught there, figures for the chosen fish or place as tiles and bars (JournalDetail.lua), what a fish is
-- worth and what it is used for. Built from the page kit: one header line (search, view switch, sort, characters, the
-- totals and a help button for keys and bars), a notice while recording is off, a list on the left and the detail on
-- the right (narrow pages show one of them, a back button leads to the list).
--
-- Mouse: every fish shows the item tooltip of the game on hover, a click on a line opens it, Shift+click on a fish puts
-- its link into the chat edit box when one is open.
--
-- Keyboard: Tab walks through the controls and the list, Enter opens the focused line. While the tab has the focus: V
-- changes between fish and places, S changes the sort, C changes between all characters and this one, Backspace
-- leaves a chosen place, / goes to the search, Esc clears the search first and leaves the detail then (narrow pages).
-- Nothing is told by colour alone: the chosen row has a bar and an outline, every figure is also written out.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local W, L, K, Theme = FG.W, FG.L, FG.PageKit, FG.Theme
local Hub, Store, Logic, Uses, Detail, Price = fish.Hub, fish.CatchStore, fish.JournalLogic, fish.Uses, fish.JournalDetail, fish.Price

local T = {}
fish.TabJournal = T

local MAX_FISH, MAX_USES, TOP_PLACES = 12, 8, 3
local SPLIT_MIN, WIDE_FROM, DEFAULT_SPLIT, EMPTY_MIN = 360, 640, 420, 240
local EMPTY_ICON = "Interface\\Icons\\Trade_Fishing"

FG.AddLocale("enUS", {
  ["fishj.title"] = "Catch journal",
  ["fishj.search"] = "Fish or place",
  ["fishj.searchLabel"] = "Search",
  ["fishj.viewLabel"] = "View",
  ["fishj.sortLabel"] = "Sort",
  ["fishj.scopeLabel"] = "Show",
  ["fishj.mode.fish"] = "Fish",
  ["fishj.mode.places"] = "Places",
  ["fishj.sort.name"] = "Name",
  ["fishj.sort.count"] = "Count",
  ["fishj.sort.value"] = "Value",
  ["fishj.sort.last"] = "Last caught",
  ["fishj.sort.places"] = "Places",
  ["fishj.sort.kinds"] = "Kinds of fish",
  ["fishj.scope.account"] = "All characters",
  ["fishj.scope.char"] = "This character",
  ["fishj.n.catches"] = "%d catches",
  ["fishj.n.catches1"] = "1 catch",
  ["fishj.n.kinds"] = "%d kinds of fish",
  ["fishj.n.kinds1"] = "1 kind of fish",
  ["fishj.n.places"] = "%d places",
  ["fishj.n.places1"] = "1 place",
  ["fishj.inPlace"] = "In %s",
  ["fishj.empty.title"] = "No catches yet",
  ["fishj.empty"] = "Cast your line. Every catch lands here on its own, with count, place and value. Fish and places shows where something bites.",
  ["fishj.find"] = "Find fish",
  ["fishj.noMatch"] = "Nothing matches your search.",
  ["fishj.off"] = "Recording is switched off in the settings of the fishing helper. Nothing new is added.",
  ["fishj.on"] = "Switch on",
  ["fishj.newer"] = "The saved catches come from a newer version of the addon. They are not touched and not shown.",
  ["fishj.help"] = "Keys and bars",
  ["fishj.hint.page"] = "Tab walks through the list, Enter opens a line. V view, S sort, C characters, / search, Esc back.",
  ["fishj.row.fish"] = "%s, %d caught, last %s, %s",
  ["fishj.row.place"] = "%s, %d caught, %s",
  ["fishj.row.caught"] = "%d caught",
  ["fishj.row.last"] = "last %s",
  ["fishj.legend.fish"] = "Bar and percent: share of all catches. A full bar is 100 %.",
  ["fishj.legend.fishAt"] = "Bar and percent: share of the catches at this place. A full bar is 100 %.",
  ["fishj.legend.places"] = "Bar and percent: catch rate, the share of casts with a catch. A full bar is 100 %.",
  ["fishj.bar.fish"] = "Bar: %s of all catches (%d of %d). A full bar is 100 %%.",
  ["fishj.bar.fishAt"] = "Bar: %s of the catches at %s (%d of %d). A full bar is 100 %%.",
  ["fishj.bar.place"] = "Bar: catch rate %s, %d of %d casts had a catch. A full bar is 100 %%.",
  ["fishj.bar.placeNone"] = "Bar: no catch rate yet, no casts are recorded for this place.",
  ["fishj.never"] = "never",
  ["fishj.unknown"] = "unknown",
  ["fishj.t.count"] = "Caught",
  ["fishj.t.places"] = "Places",
  ["fishj.t.share"] = "Share",
  ["fishj.t.shareLong"] = "Share of all catches",
  ["fishj.t.first"] = "First",
  ["fishj.t.last"] = "Last",
  ["fishj.t.best"] = "Best session",
  ["fishj.t.kind"] = "Kind",
  ["fishj.t.kind.fish"] = "Fish",
  ["fishj.t.kind.other"] = "Other catch",
  ["fishj.t.casts"] = "Casts",
  ["fishj.t.catches"] = "Catches",
  ["fishj.t.rate"] = "Catch rate",
  ["fishj.t.rateLong"] = "Casts with a catch",
  ["fishj.t.rateValue"] = "%s (%d of %d)",
  ["fishj.t.kinds"] = "Kinds of fish",
  ["fishj.d.topPlaces"] = "Best places",
  ["fishj.d.placeLine"] = "%s: %d (%s of this fish, %s of the catches there), best session %s, last %s",
  ["fishj.d.place"] = "%s: %d (%s), best session %s, last %s",
  ["fishj.d.more"] = "and %d more",
  ["fishj.d.unknownUse"] = "Unknown recipe",
  ["fishj.d.uses"] = "Used for",
  ["fishj.d.use"] = "%s: %s%s",
  ["fishj.d.useFrom"] = " (from skill %d)",
  ["fishj.d.useAmount"] = ", %d needed",
  ["fishj.d.useRemoved"] = " (not in Forever)",
  ["fishj.d.noUses"] = "No recipe uses this fish.",
  ["fishj.d.fish"] = "Fish caught here",
  ["fishj.d.fishLine"] = "%s: %d (%s), best session %s, last %s",
  ["fishj.d.only"] = "Only the fish of this place",
  ["fishj.d.pick"] = "Select a row to see the figures.",
  ["fishj.go.places"] = "Show in Fish and places",
  ["fishj.back"] = "Back",
  ["fishj.backTip"] = "Back to the list",
  ["fishj.prof.cooking"] = "Cooking",
  ["fishj.prof.first-aid"] = "First Aid",
  ["fishj.prof.alchemy"] = "Alchemy",
  ["fishj.prof.fishing"] = "Fishing",
  ["fishj.prof.blacksmithing"] = "Blacksmithing",
  ["fishj.prof.leatherworking"] = "Leatherworking",
  ["fishj.prof.tailoring"] = "Tailoring",
  ["fishj.prof.engineering"] = "Engineering",
  ["fishj.prof.enchanting"] = "Enchanting",
  ["fishj.prof.other"] = "Profession",
  ["fishj.dateFormat"] = "%Y-%m-%d",
  ["fishj.open"] = "Open the catch journal",
  ["fishj.set.heading"] = "Catch journal",
  ["fishj.set.hint"] = "Command: /fg fishing journal",
})

FG.AddLocale("deDE", {
  ["fishj.title"] = "Fangjournal",
  ["fishj.search"] = "Fisch oder Fundort",
  ["fishj.searchLabel"] = "Suche",
  ["fishj.viewLabel"] = "Ansicht",
  ["fishj.sortLabel"] = "Sortierung",
  ["fishj.scopeLabel"] = "Zeigt",
  ["fishj.mode.fish"] = "Fische",
  ["fishj.mode.places"] = "Fundorte",
  ["fishj.sort.name"] = "Name",
  ["fishj.sort.count"] = "Anzahl",
  ["fishj.sort.value"] = "Wert",
  ["fishj.sort.last"] = "Zuletzt gefangen",
  ["fishj.sort.places"] = "Fundorte",
  ["fishj.sort.kinds"] = "Fischarten",
  ["fishj.scope.account"] = "Alle Charaktere",
  ["fishj.scope.char"] = "Dieser Charakter",
  ["fishj.n.catches"] = "%d Fänge",
  ["fishj.n.catches1"] = "1 Fang",
  ["fishj.n.kinds"] = "%d Fischarten",
  ["fishj.n.kinds1"] = "1 Fischart",
  ["fishj.n.places"] = "%d Fundorte",
  ["fishj.n.places1"] = "1 Fundort",
  ["fishj.inPlace"] = "In %s",
  ["fishj.empty.title"] = "Noch keine Fänge",
  ["fishj.empty"] = "Wirf die Angel aus. Jeder Fang landet von selbst hier, mit Anzahl, Fundort und Wert. Wo etwas beißt, zeigt dir Fische & Plätze.",
  ["fishj.find"] = "Fisch suchen",
  ["fishj.noMatch"] = "Zu deiner Suche passt nichts.",
  ["fishj.off"] = "Die Aufzeichnung ist in den Einstellungen der Angelhilfe ausgeschaltet. Es kommt nichts Neues dazu.",
  ["fishj.on"] = "Einschalten",
  ["fishj.newer"] = "Die gespeicherten Fänge stammen aus einer neueren Version des Addons. Sie bleiben unberührt und werden nicht angezeigt.",
  ["fishj.help"] = "Tasten und Balken",
  ["fishj.hint.page"] = "Tab geht durch die Liste, Eingabe öffnet eine Zeile. V Ansicht, S Sortierung, C Charaktere, / Suche, Esc zurück.",
  ["fishj.row.fish"] = "%s, %d gefangen, zuletzt %s, %s",
  ["fishj.row.place"] = "%s, %d gefangen, %s",
  ["fishj.row.caught"] = "%d gefangen",
  ["fishj.row.last"] = "zuletzt %s",
  ["fishj.legend.fish"] = "Balken und Prozent: Anteil an allen Fängen. Ein voller Balken sind 100 %.",
  ["fishj.legend.fishAt"] = "Balken und Prozent: Anteil an den Fängen an diesem Fundort. Ein voller Balken sind 100 %.",
  ["fishj.legend.places"] = "Balken und Prozent: Fangquote, der Anteil der Würfe mit einem Fang. Ein voller Balken sind 100 %.",
  ["fishj.bar.fish"] = "Balken: %s aller Fänge (%d von %d). Ein voller Balken sind 100 %%.",
  ["fishj.bar.fishAt"] = "Balken: %s der Fänge in %s (%d von %d). Ein voller Balken sind 100 %%.",
  ["fishj.bar.place"] = "Balken: Fangquote %s, bei %d von %d Würfen gab es einen Fang. Ein voller Balken sind 100 %%.",
  ["fishj.bar.placeNone"] = "Balken: noch keine Fangquote, für diesen Fundort sind keine Würfe gespeichert.",
  ["fishj.never"] = "nie",
  ["fishj.unknown"] = "unbekannt",
  ["fishj.t.count"] = "Gefangen",
  ["fishj.t.places"] = "Fundorte",
  ["fishj.t.share"] = "Anteil",
  ["fishj.t.shareLong"] = "Anteil an allen Fängen",
  ["fishj.t.first"] = "Zuerst",
  ["fishj.t.last"] = "Zuletzt",
  ["fishj.t.best"] = "Beste Sitzung",
  ["fishj.t.kind"] = "Art",
  ["fishj.t.kind.fish"] = "Fisch",
  ["fishj.t.kind.other"] = "Anderer Fang",
  ["fishj.t.casts"] = "Würfe",
  ["fishj.t.catches"] = "Fänge",
  ["fishj.t.rate"] = "Fangquote",
  ["fishj.t.rateLong"] = "Würfe mit Fang",
  ["fishj.t.rateValue"] = "%s (%d von %d)",
  ["fishj.t.kinds"] = "Fischarten",
  ["fishj.d.topPlaces"] = "Beste Fundorte",
  ["fishj.d.placeLine"] = "%s: %d (%s dieses Fischs, %s der Fänge dort), beste Sitzung %s, zuletzt %s",
  ["fishj.d.place"] = "%s: %d (%s), beste Sitzung %s, zuletzt %s",
  ["fishj.d.more"] = "und %d weitere",
  ["fishj.d.unknownUse"] = "Unbekanntes Rezept",
  ["fishj.d.uses"] = "Verwendung",
  ["fishj.d.use"] = "%s: %s%s",
  ["fishj.d.useFrom"] = " (ab Fertigkeit %d)",
  ["fishj.d.useAmount"] = ", %d nötig",
  ["fishj.d.useRemoved"] = " (nicht in Forever)",
  ["fishj.d.noUses"] = "Kein Rezept braucht diesen Fisch.",
  ["fishj.d.fish"] = "Hier gefangene Fische",
  ["fishj.d.fishLine"] = "%s: %d (%s), beste Sitzung %s, zuletzt %s",
  ["fishj.d.only"] = "Nur die Fische dieses Fundorts",
  ["fishj.d.pick"] = "Wähle eine Zeile, um die Zahlen zu sehen.",
  ["fishj.go.places"] = "In Fische & Plätze zeigen",
  ["fishj.back"] = "Zurück",
  ["fishj.backTip"] = "Zurück zur Liste",
  ["fishj.prof.cooking"] = "Kochen",
  ["fishj.prof.first-aid"] = "Erste Hilfe",
  ["fishj.prof.alchemy"] = "Alchemie",
  ["fishj.prof.fishing"] = "Angeln",
  ["fishj.prof.blacksmithing"] = "Schmiedekunst",
  ["fishj.prof.leatherworking"] = "Lederverarbeitung",
  ["fishj.prof.tailoring"] = "Schneiderei",
  ["fishj.prof.engineering"] = "Ingenieurskunst",
  ["fishj.prof.enchanting"] = "Verzauberkunst",
  ["fishj.prof.other"] = "Beruf",
  ["fishj.dateFormat"] = "%d.%m.%Y",
  ["fishj.open"] = "Fangjournal öffnen",
  ["fishj.set.heading"] = "Fangjournal",
  ["fishj.set.hint"] = "Befehl: /fg angeln journal",
})

local function contains(list, value)
  for _, entry in ipairs(list) do
    if entry == value then
      return true
    end
  end
  return false
end

-- State -------------------------------------------------------------------------------------------------------------

T.state = { mode = "fish", scope = "account", sort = "name", query = "", place = nil }
local state = T.state
-- The view of the tab that is built (nil before the first visit).
local current

local function names()
  return {
    item = fish.Game.FishName,
  }
end

local function price()
  local options = fish.Controller and fish.Controller.Options() or {}
  return Price.Fn(options.valueSource)
end

-- The ledger the tab reads: nil while the saved data is from a later version.
function T.Ledger()
  local journal = fish.Recorder and fish.Recorder.Journal()
  if not journal then
    return nil
  end
  return Store.Scope(journal, state.scope == "char" and fish.Recorder.CharKey() or nil)
end

-- Text helpers ------------------------------------------------------------------------------------------------------

function T.Date(time)
  if type(time) ~= "number" or time <= 0 then
    return L["fishj.never"]
  end
  local ok, text = pcall(date, L["fishj.dateFormat"], time)
  return ok and text or L["fishj.unknown"]
end

local function percent(value)
  if value == nil then
    return "-"
  end
  local text = string.format("%.1f", value)
  if FG.GetActiveLocale() == "deDE" then
    text = text:gsub("%.", ",")
  end
  return text .. " %"
end
T.Percent = percent

local function number(value)
  return value and tostring(value) or "-"
end

-- "1 catch" and "3 catches": a key per count word, the singular under key .. "1".
local function count(key, n)
  n = n or 0
  return n == 1 and L["fishj.n." .. key .. "1"] or string.format(L["fishj.n." .. key], n)
end
T.Count = count

local function money(copper)
  return FG.CostLogic.Format(copper)
end

local function sorts()
  return state.mode == "places" and Logic.PLACE_SORTS or Logic.FISH_SORTS
end

local function normalizeSort()
  if state.sort ~= "name" and not contains(sorts(), state.sort) then
    state.sort = "name"
  end
end

function T.SortLabel()
  return L["fishj.sort." .. state.sort]
end

-- Rows ---------------------------------------------------------------------------------------------------------------

-- The rows of the list in the current view, search and sort.
function T.Rows()
  local ledger = T.Ledger()
  if not ledger then
    return {}
  end
  if state.mode == "places" then
    return Logic.Places(ledger, { query = state.query, sort = state.sort, names = names(), price = price() })
  end
  return Logic.Fish(
    ledger,
    { query = state.query, sort = state.sort, place = state.place, names = names(), price = price() }
  )
end

local function rowKey(row)
  return state.mode == "places" and row.key or row.id
end

-- The row text a screen reader or a plain read gets: all figures in words, no colour needed.
function T.RowText(row)
  if state.mode == "places" then
    return string.format(L["fishj.row.place"], row.name, row.n, count("kinds", row.kinds))
  end
  return string.format(L["fishj.row.fish"], row.name, row.n, T.Date(row.last), count("places", row.places))
end

-- What the bar of a row stands for, with the exact figures: the tooltip of the row and the plain read.
function T.BarText(row)
  if state.mode == "places" then
    if row.rate == nil then
      return L["fishj.bar.placeNone"]
    end
    return string.format(L["fishj.bar.place"], percent(row.rate), row.hits or 0, row.casts or 0)
  end
  if row.placeName then
    return string.format(L["fishj.bar.fishAt"], percent(row.share), row.placeName, row.n, row.whole or 0)
  end
  return string.format(L["fishj.bar.fish"], percent(row.share), row.n, row.whole or 0)
end

-- The text over the list that says what the bar and the percent column of the current view stand for.
function T.LegendText()
  if state.mode == "places" then
    return L["fishj.legend.places"]
  end
  return L[state.place and "fishj.legend.fishAt" or "fishj.legend.fish"]
end

-- Detail ----------------------------------------------------------------------------------------------------------------

local function recipeOf(slug)
  local access = FG.RecipeAccess
  if not access then
    return nil
  end
  local ok, _, list = pcall(access.Get, slug)
  return ok and list or nil
end

-- The use rows of a fish: { text, result, resultName } per recipe. Empty when no recipe uses the fish.
local function useRows(id)
  local data = fish.UsesData
  local out = {}
  if not data or not Uses.Has(data, id) then
    return out
  end
  -- The recipe data is loaded only for a fish that has a use.
  local rows = Uses.Rows(data, id, recipeOf, FG.GetActiveLocale())
  for index, row in ipairs(rows) do
    if index > MAX_USES then
      out[#out + 1] = { text = string.format(L["fishj.d.more"], #rows - MAX_USES) }
      break
    end
    local profession = L["fishj.prof." .. (row.slug or "other")]
    local resultName = row.result and fish.Game.ItemName(row.result) or nil
    local name = row.name or fish.Game.RecipeName(row.spell) or resultName or L["fishj.d.unknownUse"]
    local extra = (row.skill and string.format(L["fishj.d.useFrom"], row.skill) or "")
      .. (row.qty > 1 and string.format(L["fishj.d.useAmount"], row.qty) or "")
      .. (row.removed and L["fishj.d.useRemoved"] or "")
    out[#out + 1] = {
      text = string.format(L["fishj.d.use"], profession, name, extra),
      name = name .. (row.removed and L["fishj.d.useRemoved"] or ""),
      profession = profession,
      skill = row.skill,
      qty = row.qty,
      result = row.result,
      resultName = resultName,
    }
  end
  return out
end

local function tile(key, value, extra)
  extra = extra or {}
  local long = extra.longKey and L["fishj.t." .. extra.longKey] or nil
  return Detail.Tile(L["fishj.t." .. key], value, { long = long, share = extra.share, span = extra.span })
end

-- A table block; head says what the first column holds ("fish" or "place").
local function rowsBlock(head, rows, make)
  local out = {}
  for _, row in ipairs(rows) do
    out[#out + 1] = make(row)
  end
  return { kind = "rows", head = head, rows = out }
end

-- The blocks of the detail of a fish: the title, tiles, its best places, the way to the place search and its uses.
local function fishBlocks(ledger, key)
  local detail = Logic.FishPlaces(ledger, key, names())
  if not detail then
    return nil
  end
  local isFish = fish.Uses.FishSet(fish.UsesData)[key]
  local blocks = {
    { kind = "title", id = key, name = detail.name, quality = fish.Game.ItemQuality(key) },
    {
      kind = "tiles",
      tiles = {
        tile("count", string.format("%d", detail.n)),
        tile("places", string.format("%d", detail.kinds)),
        tile("share", percent(detail.share), { longKey = "shareLong", share = detail.share or 0, span = 2 }),
        tile("first", T.Date(detail.first)),
        tile("last", T.Date(detail.last)),
        tile("best", number(detail.best)),
        tile("kind", L[isFish and "fishj.t.kind.fish" or "fishj.t.kind.other"]),
        Detail.ValueTile(key),
      },
    },
    {
      kind = "link",
      key = "fishj.go.places",
      opens = true,
      onClick = function()
        FG.Router:navigate("fishing/places/fish/" .. tostring(key))
      end,
    },
  }
  if #detail.places > 0 then
    blocks[#blocks + 1] = { kind = "heading", text = L["fishj.d.topPlaces"] }
    blocks[#blocks + 1] = rowsBlock("place", Logic.Top(detail.places, TOP_PLACES), function(row)
      return {
        key = row.key,
        name = row.name,
        n = row.n,
        pct = percent(row.ofFish),
        share = row.ofFish,
        best = number(row.best),
        last = T.Date(row.last),
        line = string.format(
          L["fishj.d.placeLine"],
          row.name,
          row.n,
          percent(row.ofFish),
          percent(row.share),
          number(row.best),
          T.Date(row.last)
        ),
      }
    end)
    if #detail.places > TOP_PLACES then
      blocks[#blocks + 1] = { kind = "text", text = string.format(L["fishj.d.more"], #detail.places - TOP_PLACES) }
    end
  end
  blocks[#blocks + 1] = { kind = "heading", text = L["fishj.d.uses"] }
  local uses = useRows(key)
  if #uses == 0 then
    blocks[#blocks + 1] = { kind = "text", text = L["fishj.d.noUses"] }
  else
    blocks[#blocks + 1] = { kind = "uses", rows = uses }
  end
  return blocks
end

-- The blocks of the detail of a place: the title, tiles, the button for its fish and the fish caught there.
local function placeBlocks(ledger, key)
  local detail = Logic.PlaceFish(ledger, key, names())
  if not detail then
    return nil
  end
  local rate = string.format(L["fishj.t.rateValue"], percent(detail.rate), detail.hits, detail.casts)
  local blocks = {
    { kind = "title", name = detail.name },
    {
      kind = "tiles",
      tiles = {
        tile("casts", string.format("%d", detail.casts)),
        tile("catches", string.format("%d", detail.n)),
        tile("rate", rate, { longKey = "rateLong", share = detail.rate or 0, span = 2 }),
        tile("kinds", string.format("%d", detail.kinds)),
        tile("last", T.Date(detail.last)),
      },
    },
    {
      kind = "link",
      key = "fishj.d.only",
      opens = true,
      onClick = function()
        T.OpenPlaceFish(key)
      end,
    },
    { kind = "heading", text = L["fishj.d.fish"] },
  }
  local shown = {}
  for index, row in ipairs(detail.fish) do
    if index > MAX_FISH then
      break
    end
    shown[index] = row
  end
  blocks[#blocks + 1] = rowsBlock("fish", shown, function(row)
    return {
      id = row.id,
      name = row.name,
      quality = fish.Game.ItemQuality(row.id),
      n = row.n,
      pct = percent(row.share),
      share = row.share,
      best = number(row.best),
      last = T.Date(row.last),
      line = string.format(
        L["fishj.d.fishLine"],
        row.name,
        row.n,
        percent(row.share),
        number(row.best),
        T.Date(row.last)
      ),
    }
  end)
  if #detail.fish > MAX_FISH then
    blocks[#blocks + 1] = { kind = "text", text = string.format(L["fishj.d.more"], #detail.fish - MAX_FISH) }
  end
  return blocks
end

-- The blocks the detail pane draws for a row key in the current view, nil when there is nothing to show.
function T.DetailBlocks(key)
  local ledger = T.Ledger()
  if not ledger or key == nil then
    return nil
  end
  if state.mode == "places" then
    return placeBlocks(ledger, key)
  end
  return fishBlocks(ledger, key)
end

-- The detail as plain lines, every figure in words: what a plain read of the pane says, no bar and no colour needed.
function T.DetailText(key)
  local blocks = T.DetailBlocks(key)
  if not blocks then
    return L["fishj.d.pick"]
  end
  local lines = {}
  for _, block in ipairs(blocks) do
    if block.kind == "title" then
      lines[#lines + 1] = block.name
    elseif block.kind == "tiles" then
      for _, entry in ipairs(block.tiles) do
        lines[#lines + 1] = entry.plain
      end
    elseif block.kind == "link" then
      lines[#lines + 1] = L[block.key]
    elseif block.kind == "heading" or block.kind == "text" then
      lines[#lines + 1] = block.text
    else
      for _, row in ipairs(block.rows) do
        lines[#lines + 1] = row.line or row.text
      end
    end
  end
  return table.concat(lines, "\n")
end

-- Selection and refresh ---------------------------------------------------------------------------------------------

-- Narrow pages show the detail after a click only.
local wantDetail, syncing = false, false

local function setText(fs, text)
  fs:SetText(text or "")
  fs:SetShown(text ~= nil and text ~= "")
end

-- Reads the journal again and paints list, notes and detail. Cheap enough to run on every catch.
local function refresh()
  local o = current
  if not o then
    return
  end
  local ledger = T.Ledger()
  local rows = T.Rows()
  o.rows = rows
  local item, index
  for i, row in ipairs(rows) do
    if rowKey(row) == o.selected then
      item, index = row, i
    end
  end
  if not item then
    item, index = rows[1], 1
  end
  local key = item and rowKey(item) or nil
  local moved = key ~= o.selected
  o.selected = key
  o.list:SetData(rows)
  if index then
    o.list:Reveal(index)
  end
  o.blocks = key ~= nil and T.DetailBlocks(key) or nil

  o.filters:Refresh()
  o.view:Refresh()
  o.sort:Refresh()
  o.scope:Refresh()

  local totals = ledger and Store.Totals(ledger)
  local summary = ""
  if totals then
    summary = table.concat({ count("catches", totals.catches), count("kinds", totals.kinds), count("places", totals.places) }, ", ")
    if state.place then
      summary = string.format(L["fishj.inPlace"], Logic.PlaceName(ledger, state.place, nil) or "?") .. ". " .. summary
    end
  end
  o.summary:SetText(summary)
  o.untouched = totals ~= nil and totals.catches == 0 and totals.places == 0
  o.filters:SetShown(ledger ~= nil and not o.untouched)

  local recording = fish.Controller.Options().recordCatches == true
  setText(o.note, not ledger and L["fishj.newer"] or (not recording and L["fishj.off"] or nil))
  o.recordOn:SetShown(ledger ~= nil and not recording)
  o.notice:SetShown(o.note:IsShown())

  o.empty:SetShown(ledger ~= nil and #rows == 0)
  if ledger and #rows == 0 then
    if o.untouched or (state.query == "" and not state.place) then
      o.empty:SetTexts("fishj.empty.title", "fishj.empty")
      o.empty:SetAction("fishj.find", function()
        FG.Router:navigate("fishing/places")
      end)
      o.empty.actionBtn:SetVariant("primary")
    else
      o.empty:SetTexts("fishj.noMatch")
      o.empty:SetAction(W.EMPTY_RESET, function()
        o.filters:Reset()
      end)
    end
  end
  o.split:SetShown(ledger ~= nil and #rows > 0)

  syncing = true
  if moved then
    o.split:SetSelected(item)
  else
    o.split.selected = item
  end
  o.split:ShowDetail(wantDetail)
  syncing = false
  Hub.Refresh()
end

local function choose(key, open)
  if current then
    current.selected = key
  end
  wantDetail = open == true
  refresh()
end

function T.Refresh()
  refresh()
end

function T.SetMode(mode)
  state.mode = mode == "places" and "places" or "fish"
  state.place = nil
  normalizeSort()
  if current then
    current.selected = nil
    current.syncSorts()
    refresh()
  end
end

function T.SetSort(sort)
  state.sort = contains(sorts(), sort) and sort or "name"
  refresh()
end

function T.SetScope(scope)
  state.scope = scope == "char" and "char" or "account"
  if current then
    current.selected = nil
  end
  refresh()
end

function T.SetQuery(text)
  state.query = type(text) == "string" and text or ""
  if current and current.search.edit:GetText() ~= state.query then
    current.search.edit:SetText(state.query)
  end
  refresh()
end

-- Only the fish of one place: the fish list with the counts of that place.
function T.OpenPlaceFish(key)
  state.place, state.mode, state.sort = key, "fish", "count"
  if current then
    current.selected = nil
    current.syncSorts()
  end
  wantDetail = false
  refresh()
end

-- Shows one view row by its key. A search that hides it is cleared, so the click never leads to an empty list.
local function reveal(mode, key)
  state.mode, state.place = mode, nil
  normalizeSort()
  if current then
    current.syncSorts()
  end
  local found = false
  for _, row in ipairs(T.Rows()) do
    found = found or rowKey(row) == key
  end
  if not found and state.query ~= "" then
    T.SetQuery("")
  end
  choose(key, true)
end

-- A click on a fish line: the fish list with this fish selected.
function T.OpenFish(id)
  reveal("fish", id)
end

-- A click on a place line: the place list with this place selected.
function T.OpenPlace(key)
  reveal("places", key)
end

function T.Select(key)
  choose(key, true)
end

-- A key of the tab. Returns true when it was one of ours.
function T.Key(key)
  if not current or not current.host:IsVisible() then
    return false
  end
  if key == "V" then
    T.SetMode(state.mode == "places" and "fish" or "places")
  elseif key == "S" then
    T.SetSort(Logic.Next(sorts(), state.sort))
  elseif key == "C" then
    T.SetScope(state.scope == "char" and "account" or "char")
  elseif key == "/" then
    current.search.edit:SetFocus()
  elseif key == "BACKSPACE" and state.place then
    state.place, current.selected = nil, nil
    refresh()
  elseif key == "ESCAPE" then
    if state.query ~= "" then
      T.SetQuery("")
    elseif not current.split:CloseDetail() then
      return false
    end
  else
    return false
  end
  return true
end

-- The list --------------------------------------------------------------------------------------------------------------

-- The second line of a row: the count, then the last catch while the list is sorted by it, else the places of a
-- fish or the kinds of fish of a place.
local function rowSub(item, places)
  local last = state.sort == "last" and string.format(L["fishj.row.last"], T.Date(item.last))
  local extra = last or (places and count("kinds", item.kinds) or count("places", item.places))
  return string.format(L["fishj.row.caught"], item.n) .. ", " .. extra
end

-- One row of the list: icon, name, a line of facts, the percent of the bar (and the value) at the right, the bar under it.
local function bindRow(item)
  local o = current
  local places = state.mode == "places"
  local on = o ~= nil and rowKey(item) == o.selected
  local value = item.value and money(item.value) or nil
  local meta = percent(places and item.rate or item.share)
  if value then
    meta = meta .. "\n" .. value
  end
  local spec
  if places then
    spec = { title = item.name, text = T.RowText(item), lines = { T.BarText(item) }, hint = L["fishj.tip.place"] }
  else
    spec = {
      title = item.name,
      link = fish.Game.ItemLink(item.id),
      lines = { T.RowText(item), T.BarText(item) },
      hint = L["fishj.tip.link"],
    }
  end
  return {
    title = places and item.name or Detail.ColorName(item.name, fish.Game.ItemQuality(item.id)),
    sub = rowSub(item, places),
    icon = not places and fish.Game.ItemIcon(item.id) or nil,
    iconFrame = not places or nil,
    meta = meta,
    leftBar = on and "accent2" or nil,
    bar = (item.bar or 0) / 100,
    tooltipSpec = spec,
    selected = on,
    cursor = on,
  }
end

local function onRowClick(item)
  if state.mode == "fish" and fish.Game.ShiftDown() then
    Detail.LinkItem(item.id, item.name)
    return
  end
  choose(rowKey(item), true)
end

-- Layout --------------------------------------------------------------------------------------------------------------

local function layout(width, ctx)
  local o = current
  o.width = width
  local y = 0
  local gap = Theme.space.md
  local function put(frame, height)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", o.host, "TOPLEFT", 0, -y)
    y = y + height + gap
  end
  if o.filters:IsShown() then
    o.filters:SetWidth(width)
    put(o.filters, o.filters:fgGridLayout(width))
  end
  if o.notice:IsShown() then
    o.notice:SetWidth(width)
    put(o.notice, o.notice:fgLayout(width))
  end
  if o.empty:IsShown() then
    o.empty:SetWidth(width)
    local height = math.max(o.empty:fgGridLayout(width), K.scaledHeight and K.scaledHeight(EMPTY_MIN) or EMPTY_MIN)
    o.empty:SetHeight(height)
    put(o.empty, height)
  end
  if o.split:IsShown() then
    local free = ctx and ctx.viewHeight and (ctx.viewHeight - ctx.top - ctx.pad - y) or DEFAULT_SPLIT
    local height = math.max(K.scaledHeight and K.scaledHeight(SPLIT_MIN) or SPLIT_MIN, math.floor(free))
    local narrow = width < WIDE_FROM
    local room = {
      top = 0,
      viewHeight = height,
      pad = 0,
      gap = Theme.space.lg,
      fill = {
        height = height,
        mode = narrow and "narrow" or "wide",
        listW = math.max(240, math.min(340, math.floor(width * 0.36))),
      },
    }
    o.split:ClearAllPoints()
    o.split:SetPoint("TOPLEFT", o.host, "TOPLEFT", 0, -y)
    o.split:SetWidth(width)
    y = y + o.split:fgGridLayout(width, room)
  else
    y = math.max(0, y - gap)
  end
  o.host:SetHeight(math.max(1, y))
  return math.max(1, y)
end

-- The detail of the chosen row inside the scroll area of the shell: draws the blocks, or the line that asks for a pick.
local function layoutDetail(width)
  local o = current
  o.pick:ClearAllPoints()
  o.pick:SetPoint("TOPLEFT", o.split.content, "TOPLEFT", 4, -4)
  o.pick:SetShown(o.blocks == nil)
  local height = o.panel:Render(o.blocks or {}, width)
  if o.blocks == nil then
    return W.FitLabel(o.pick, width - 8) + 8
  end
  return height
end

-- Build ---------------------------------------------------------------------------------------------------------------

local function build(host)
  local o = { host = host, rows = {} }
  current = o

  local function clear()
    state.query, state.place = "", nil
    o.search.edit:SetText("")
    o.selected = nil
    refresh()
  end
  o.filters = K.FilterBar(host, {
    count = function()
      return (state.query ~= "" and 1 or 0) + (state.place and 1 or 0)
    end,
    reset = clear,
  })
  o.search = o.filters:AddSearch({
    key = "fishj.searchLabel",
    placeholder = "fishj.search",
    width = 220,
    onChange = function(text)
      if text ~= state.query then
        T.SetQuery(text)
      end
    end,
  })
  local edit = o.search.edit
  edit:SetScript("OnTabPressed", function(self)
    self:ClearFocus()
  end)
  edit:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
  end)
  edit:SetScript("OnEscapePressed", function(self)
    if self:GetText() ~= "" then
      T.SetQuery("")
    else
      self:ClearFocus()
    end
  end)
  o.view = K.ViewToggle(o.filters, {
    views = { "fish", "places" },
    keyPrefix = "fishj.mode.",
    get = function()
      return state.mode
    end,
    set = T.SetMode,
  })
  -- Captioned like the fields beside it, so all controls of the bar share one baseline.
  o.viewBox = CreateFrame("Frame", nil, o.filters)
  W.Text(o.viewBox, { key = "fishj.viewLabel", role = "ui", color = "textMuted" }):SetPoint("TOPLEFT")
  o.view:SetParent(o.viewBox)
  o.view:ClearAllPoints()
  o.view:SetPoint("TOPLEFT", o.viewBox, "TOPLEFT", 0, -W.DROPDOWN_FIELD_Y)
  o.filters:Add(o.viewBox, {
    measure = function()
      local w = o.view:GetWidth()
      o.viewBox:SetSize(w, Theme.size.control)
      return w, Theme.size.control
    end,
  })
  local sortOptions = {}
  function o.syncSorts()
    for i = #sortOptions, 1, -1 do
      sortOptions[i] = nil
    end
    for _, sort in ipairs(sorts()) do
      sortOptions[#sortOptions + 1] = { value = sort, key = "fishj.sort." .. sort }
    end
  end
  o.syncSorts()
  o.sort = o.filters:AddDropdown({
    key = "fishj.sortLabel",
    width = 170,
    options = sortOptions,
    get = function()
      return state.sort
    end,
    set = T.SetSort,
  })
  o.scope = o.filters:AddDropdown({
    key = "fishj.scopeLabel",
    width = 170,
    options = {
      { value = "account", key = "fishj.scope.account" },
      { value = "char", key = "fishj.scope.char" },
    },
    get = function()
      return state.scope
    end,
    set = T.SetScope,
  })

  -- The totals sit on the line of the fields, level with them.
  o.countBox = CreateFrame("Frame", nil, o.filters)
  o.summary = W.Text(o.countBox, { role = "ui", color = "textSecondary" })
  o.summary:SetPoint("LEFT", o.countBox, "TOPLEFT", 0, -(W.DROPDOWN_FIELD_Y + 14))
  o.filters:Add(o.countBox, {
    measure = function(width)
      o.summary:SetWidth(0)
      local w = math.min(width, math.ceil(o.summary:GetStringWidth()) + 2)
      o.summary:SetWidth(w)
      o.countBox:SetSize(w, Theme.size.control)
      return w, Theme.size.control
    end,
  })
  -- The keys and what the bars mean, closed behind a help button instead of lines over the list.
  local function showHelp()
    FG.ShowTooltip(o.help, L["fishj.help"], L["fishj.hint.page"] .. "\n\n" .. T.LegendText())
  end
  o.help = W.Action(o.filters, {
    icon = "help",
    variant = "ghost",
    size = 24,
    manual = true,
    onClick = showHelp,
  })
  o.help.fgName = function()
    return L["fishj.help"]
  end
  o.help.fgDescription = function()
    return L["fishj.hint.page"] .. " " .. T.LegendText()
  end
  o.help:HookScript("OnEnter", showHelp)
  o.help:HookScript("OnLeave", FG.HideTooltip)
  o.help.fgOnFocus, o.help.fgOnBlur = showHelp, FG.HideTooltip
  o.filters:Add(o.help, {
    measure = function()
      return 24, 24
    end,
  })

  -- A notice above the list: recording switched off (with the switch) or data of a newer version.
  o.notice = CreateFrame("Frame", nil, host)
  W.Fill(o.notice, "surface2")
  o.note = W.Text(o.notice, { role = "ui", color = "text", wrap = true })
  o.recordOn = W.Button(o.notice, {
    key = "fishj.on",
    variant = "primary",
    width = 150,
    onClick = function()
      fish.Controller.Set("recordCatches", true)
    end,
  })
  o.recordOn.fgFixed = true
  function o.notice:fgLayout(width)
    local pad, room = Theme.space.md, width - 2 * Theme.space.md
    local button = o.recordOn:IsShown() and o.recordOn:Fit(room) or 0
    if o.recordOn:IsShown() then
      o.recordOn:SetWidth(button)
    end
    -- The button stays beside the text while the text keeps a readable width, else it goes under it.
    local beside = button > 0 and room - button - pad >= 220
    local textW = beside and room - button - pad or room
    local textH = W.FitLabel(o.note, textW)
    local height = textH
    o.note:ClearAllPoints()
    o.recordOn:ClearAllPoints()
    if beside then
      height = math.max(textH, o.recordOn:GetHeight())
      o.note:SetPoint("LEFT", self, "TOPLEFT", pad, -(pad + height / 2))
      o.recordOn:SetPoint("RIGHT", self, "TOPRIGHT", -pad, -(pad + height / 2))
    else
      o.note:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -pad)
      if button > 0 then
        o.recordOn:SetPoint("TOPLEFT", self, "TOPLEFT", pad, -(pad + textH + Theme.space.sm))
        height = textH + Theme.space.sm + o.recordOn:GetHeight()
      end
    end
    local total = height + 2 * pad
    self:SetHeight(total)
    return total
  end

  o.empty = W.EmptyState(host, { text = "fishj.empty.title", hint = "fishj.empty", compact = true })
  W.Fill(o.empty, "surface2")
  -- The fishing icon of the game instead of a symbol: the empty journal reads as the start, not as an error.
  o.empty.icon = o.empty.group:CreateTexture(nil, "ARTWORK")
  o.empty.icon:SetSize(W.EMPTY_ICON_SIZE, W.EMPTY_ICON_SIZE)
  o.empty.icon:SetTexture(EMPTY_ICON)
  o.empty.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

  -- The list is made before the shell so the keyboard reaches it before the detail.
  o.list = K.NewList(host, { look = "boxed", bind = bindRow, onClick = onRowClick })
  o.split = K.MasterDetail(host, {
    list = o.list,
    backKey = "fishj.back",
    backTip = "fishj.backTip",
    onToggle = function(on)
      if not syncing then
        wantDetail = on
      end
    end,
    detail = layoutDetail,
  })
  o.pick = W.Text(o.split.content, { key = "fishj.d.pick", role = "ui", color = "textMuted", wrap = true })
  o.panel = Detail.Create(o.split.content, { onFish = T.OpenFish, onPlace = T.OpenPlace }, { content = o.split.content })

  -- The keys of the tab work while it is on screen and no text field has the focus; everything else goes on.
  o.keys = CreateFrame("Frame", nil, host)
  o.keys:SetAllPoints(host)
  o.keys:EnableKeyboard(true)
  o.keys:SetScript("OnKeyDown", function(self, key)
    local handled = false
    local typing = edit.HasFocus and edit:HasFocus()
    local modified = (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown())
    if not typing and not modified then
      handled = T.Key(key)
    end
    -- Blocked in combat: a blocked call would switch the fishing helper off (Blockade).
    FG.PropagateKeys(self, not handled)
  end)
  host:SetScript("OnHide", fish.Game.StopNameWatch)

  return {
    Layout = layout,
    Show = function(params)
      local kind, key = params and params[1], params and params[2]
      if kind == "fish" and tonumber(key) then
        reveal("fish", tonumber(key))
      elseif kind == "place" and key then
        reveal("places", key)
      else
        refresh()
      end
    end,
  }
end

Hub.AddTab({
  id = "journal",
  order = 30,
  build = build,
  show = function(handle, params)
    if handle then
      handle.Show(params)
    end
  end,
})

-- The frames of the open tab, for the tests of the page.
function T.View()
  return current
end

-- A catch was recorded, a name arrived or the player switched the recording: the open tab follows.
local function follow()
  if current and current.host:IsVisible() then
    refresh()
  end
end
FG.On("FG_FISHING_JOURNAL", follow)
FG.On("FG_FISHING_NAMES", follow)
FG.On("FG_FISHING_CHANGED", function(_, id)
  if id == "recordCatches" then
    follow()
  end
end)
FG.On("FG_LOCALE_CHANGED", follow)
