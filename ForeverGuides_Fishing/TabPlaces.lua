-- Fishing helper, the tab "Fish and places" of the fishing page: a list of fish or zones on the left, the chosen one
-- on the right (K.MasterDetail, narrow pages show one panel with a back button). The fish detail names the zones with
-- chance, skill and catch method, the schools and the way to the map; the zone detail lists the fish with the
-- own catch count. Data: fish.PlacesData (open water), fish.PoolsData (schools) through fish.FishLogic.Index.
-- Routes: fishing/places, fishing/places/zone/<areaId>, fishing/places/fish/<itemId>.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local W, L, K, Theme = FG.W, FG.L, FG.PageKit, FG.Theme
local Hub, Logic, Index, Game, Price = fish.Hub, fish.PlacesLogic, fish.FishLogic, fish.Game, fish.Price

local TP = {}
fish.TabPlaces = TP

local ROW_H, LIST_ROW_H, SPLIT_MIN, WIDE_FROM, EMPTY_H = 26, 36, 360, 640, 180
local TILE_MIN, BAR_H = 300, 3
-- Catch method: open water, both, schools. The word always says it, the color only supports it.
local METHOD_TOKEN = { "infoText", "accent2", "statUp" }
local ICON_FALLBACK = "Interface\\Icons\\INV_Misc_QuestionMark"

FG.AddLocale("enUS", {
  ["fish.hub.pl.search"] = "Search",
  ["fish.hub.pl.searchPh"] = "Fish or zone",
  ["fish.hub.pl.mode.fish"] = "Fish",
  ["fish.hub.pl.mode.zone"] = "Zones",
  ["fish.hub.pl.skill"] = "Skill",
  ["fish.hub.pl.skill.all"] = "All",
  ["fish.hub.pl.skill.mine"] = "For me",
  ["fish.hub.pl.show"] = "Show",
  ["fish.hub.pl.countFish"] = "%d fish",
  ["fish.hub.pl.countFish1"] = "1 fish",
  ["fish.hub.pl.countZone"] = "%d zones",
  ["fish.hub.pl.countZone1"] = "1 zone",
  ["fish.hub.pl.emptyFish"] = "No fish matches",
  ["fish.hub.pl.emptyZone"] = "No zone matches",
  ["fish.hub.pl.emptyHint"] = "Change the search or the skill filter.",
  ["fish.hub.pl.choose"] = "Choose a fish or a zone on the list.",
  ["fish.hub.pl.method.1"] = "open water only",
  ["fish.hub.pl.method.2"] = "open water and schools",
  ["fish.hub.pl.method.3"] = "schools only",
  ["fish.hub.pl.methodShort.1"] = "Open water",
  ["fish.hub.pl.methodShort.2"] = "Both",
  ["fish.hub.pl.methodShort.3"] = "Schools",
  ["fish.hub.pl.unknown"] = "unknown",
  ["fish.hub.pl.skillRight"] = "Skill %d",
  ["fish.hub.pl.col.zone"] = "Zone",
  ["fish.hub.pl.col.fish"] = "Fish",
  ["fish.hub.pl.col.chance"] = "Chance",
  ["fish.hub.pl.col.skill"] = "Skill",
  ["fish.hub.pl.col.method"] = "Catch method",
  ["fish.hub.pl.col.caught"] = "Caught",
  ["fish.hub.pl.sec.zones"] = "Zones",
  ["fish.hub.pl.sec.pools"] = "Schools",
  ["fish.hub.pl.sec.fish"] = "Fish",
  ["fish.hub.pl.vendor"] = "Vendor price",
  ["fish.hub.pl.ah"] = "Auction price",
  ["fish.hub.pl.caught"] = "Caught by you",
  ["fish.hub.pl.zoneHero"] = "Cast from skill %d, no failed casts from skill %d",
  ["fish.hub.pl.poolLine"] = "%s, chance in the school %s",
  ["fish.hub.pl.poolZones"] = "Zones: %s",
  ["fish.hub.pl.poolNoZones"] = "No zone is known for this school.",
  ["fish.hub.pl.school"] = "School",
  ["fish.hub.pl.schoolTip"] = "This fish also comes from a school in this zone.",
  ["fish.hub.pl.loading"] = "loading",
  ["fish.hub.pl.item"] = "Item %d",
  ["fish.hub.pl.noZoneData"] = "No fishing data is known for this zone.",
  ["fish.hub.pl.noFishData"] = "No place is known for this fish.",
  ["fish.hub.pl.note"] = "Values of the base game, they can differ in the Forever client. Chance per cast.",
  ["fish.hub.pl.map"] = "On the map",
  ["fish.hub.pl.mapTip"] = "Opens the map at the zone (for a fish the one with the best chance). The map panel lists the fish there (Gather tab, fishing places of the zone). In combat, the map page of the addon opens instead.",
  ["fish.hub.pl.mark"] = "Waypoint",
  ["fish.hub.pl.markTip"] = "Sets a waypoint at a spot where these fish are caught. Without a known spot it goes to the middle of the zone map.",
  ["fish.hub.pl.mapNone"] = "No zone map belongs to this place.",
})
FG.AddLocale("deDE", {
  ["fish.hub.pl.search"] = "Suche",
  ["fish.hub.pl.searchPh"] = "Fisch oder Gebiet",
  ["fish.hub.pl.mode.fish"] = "Fische",
  ["fish.hub.pl.mode.zone"] = "Gebiete",
  ["fish.hub.pl.skill"] = "Skill",
  ["fish.hub.pl.skill.all"] = "Alle",
  ["fish.hub.pl.skill.mine"] = "Für mich",
  ["fish.hub.pl.show"] = "Anzeigen",
  ["fish.hub.pl.countFish"] = "%d Fische",
  ["fish.hub.pl.countFish1"] = "1 Fisch",
  ["fish.hub.pl.countZone"] = "%d Gebiete",
  ["fish.hub.pl.countZone1"] = "1 Gebiet",
  ["fish.hub.pl.emptyFish"] = "Kein Fisch passt",
  ["fish.hub.pl.emptyZone"] = "Kein Gebiet passt",
  ["fish.hub.pl.emptyHint"] = "Ändere die Suche oder den Skill-Filter.",
  ["fish.hub.pl.choose"] = "Wähle einen Fisch oder ein Gebiet in der Liste.",
  ["fish.hub.pl.method.1"] = "nur offenes Wasser",
  ["fish.hub.pl.method.2"] = "offen und Schwärme",
  ["fish.hub.pl.method.3"] = "nur Schwärme",
  ["fish.hub.pl.methodShort.1"] = "Offenes Wasser",
  ["fish.hub.pl.methodShort.2"] = "Beides",
  ["fish.hub.pl.methodShort.3"] = "Schwärme",
  ["fish.hub.pl.unknown"] = "unbekannt",
  ["fish.hub.pl.skillRight"] = "Skill %d",
  ["fish.hub.pl.col.zone"] = "Gebiet",
  ["fish.hub.pl.col.fish"] = "Fisch",
  ["fish.hub.pl.col.chance"] = "Chance",
  ["fish.hub.pl.col.skill"] = "Skill",
  ["fish.hub.pl.col.method"] = "Fangart",
  ["fish.hub.pl.col.caught"] = "Gefangen",
  ["fish.hub.pl.sec.zones"] = "Gebiete",
  ["fish.hub.pl.sec.pools"] = "Schwärme",
  ["fish.hub.pl.sec.fish"] = "Fische",
  ["fish.hub.pl.vendor"] = "Händlerpreis",
  ["fish.hub.pl.ah"] = "Auktionspreis",
  ["fish.hub.pl.caught"] = "Von dir gefangen",
  ["fish.hub.pl.zoneHero"] = "Auswerfen ab Skill %d, ohne Fehlwürfe ab Skill %d",
  ["fish.hub.pl.poolLine"] = "%s, Chance im Schwarm %s",
  ["fish.hub.pl.poolZones"] = "Gebiete: %s",
  ["fish.hub.pl.poolNoZones"] = "Für diesen Schwarm ist kein Gebiet bekannt.",
  ["fish.hub.pl.school"] = "Schwarm",
  ["fish.hub.pl.schoolTip"] = "Dieser Fisch kommt in diesem Gebiet auch aus einem Schwarm.",
  ["fish.hub.pl.loading"] = "lädt",
  ["fish.hub.pl.item"] = "Gegenstand %d",
  ["fish.hub.pl.noZoneData"] = "Für dieses Gebiet sind keine Angeldaten bekannt.",
  ["fish.hub.pl.noFishData"] = "Für diesen Fisch ist kein Platz bekannt.",
  ["fish.hub.pl.note"] = "Werte des Basisspiels, im Forever-Client können sie abweichen. Chance pro Wurf.",
  ["fish.hub.pl.map"] = "Auf der Karte",
  ["fish.hub.pl.mapTip"] = "Öffnet die Karte beim Gebiet (bei einem Fisch dem mit der besten Chance). Das Kartenpanel listet dort die Fische (Reiter Sammeln, Angelplätze des Gebiets). Im Kampf öffnet sich stattdessen die Kartenseite des Addons.",
  ["fish.hub.pl.mark"] = "Wegpunkt",
  ["fish.hub.pl.markTip"] = "Setzt einen Wegpunkt an eine Stelle, an der diese Fische gefangen werden. Ohne bekannte Stelle landet er in der Mitte der Gebietskarte.",
  ["fish.hub.pl.mapNone"] = "Zu diesem Platz gehört keine Gebietskarte.",
})

-- Data and names ----------------------------------------------------------------------------------------------------

local cache = {}

-- The reverse index over the places and the schools, rebuilt when one of the tables was swapped.
local function index()
  if cache.places ~= fish.PlacesData or cache.pools ~= fish.PoolsData then
    cache = { places = fish.PlacesData, pools = fish.PoolsData, maps = {} }
    cache.data = Index.Index(fish.PlacesData, fish.PoolsData)
  end
  return cache.data
end

local function areas()
  return fish.PlacesData and fish.PlacesData.areas or {}
end

-- The word, the color token and the short word of a catch method (1 open water, 2 both, 3 schools).
function TP.Method(method)
  method = METHOD_TOKEN[method] and method or Index.OPEN
  return L["fish.hub.pl.method." .. method], METHOD_TOKEN[method], L["fish.hub.pl.methodShort." .. method]
end

function TP.MethodText(method)
  return (TP.Method(method))
end

-- The short word in the color of its method, for the right side of a list row.
local function methodMeta(method)
  local _, token, short = TP.Method(method)
  return "|cff" .. Theme.hex(token):sub(2) .. short .. "|r"
end

local function methodTag(method)
  local word, token = TP.Method(method)
  return { text = word, color = token }
end

-- The name of a fish and whether the client still loads it: the client name, the English stand-in, else "Item 1234".
local function fishName(id)
  local name = Game.FishName(id)
  if name == L["fishing.fish.unknown"] then
    return string.format(L["fish.hub.pl.item"], id), true
  end
  return name, false
end

local function areaName(id)
  local name = Game.AreaName(id)
  if name then
    return name
  end
  local entry = areas()[id]
  return entry and entry[3] or tostring(id)
end

local function mapName(mapId)
  local ok, info = pcall(function()
    return C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapId)
  end)
  local name = ok and type(info) == "table" and info.name
  return type(name) == "string" and name ~= "" and name or nil
end

-- The zone map of an area through the lookup of the world map module, nil without one.
local function mapOf(areaId)
  local maps = (index() and cache.maps) or {}
  if maps[areaId] == nil then
    local entry = areas()[areaId]
    local shower = rawget(FG, "WorldMapFishing")
    local ok, id = false, nil
    if entry and shower and shower.MapFor then
      ok, id = pcall(shower.MapFor, { entry[3], Game.AreaName(areaId) })
    end
    maps[areaId] = ok and type(id) == "number" and id or false
  end
  return maps[areaId] or nil
end
TP.MapOf = mapOf

local function skillNow()
  local rank, _, bonus = Game.SkillDetail()
  return rank and (rank + (bonus or 0)) or nil
end

local function clientName(id)
  local name, loading = fishName(id)
  return not loading and name or nil
end

local function trim(text)
  return type(text) == "string" and text:lower():match("^%s*(.-)%s*$") or ""
end

-- The fish rows of the list: { key = id, name, loading, method, minSkill }, sorted by name. A query matches the
-- fish names (client and English) and the names of the zones a fish is caught in.
function TP.FishRows(state)
  local idx = index()
  local needle = trim(state.query)
  local hits = {}
  if needle ~= "" then
    for _, found in ipairs(Index.Search(idx, needle, clientName, fish.FishNames and fish.FishNames.names)) do
      hits[found.id] = true
    end
  end
  local skill = state.skill == "mine" and (skillNow() or 0) or nil
  local rows = {}
  for id, entry in pairs(idx.byId) do
    local lowest = entry.areas[1] and entry.areas[1].minSkill
    for _, a in ipairs(entry.areas) do
      lowest = math.min(lowest, a.minSkill)
    end
    local match = needle == "" or hits[id]
    if not match then
      for _, a in ipairs(entry.areas) do
        if areaName(a.area):lower():find(needle, 1, true) then
          match = true
          break
        end
      end
    end
    -- A fish without a zone (schools only) has no skill to compare, it stays.
    if match and (not skill or not lowest or lowest <= skill) then
      local name, loading = fishName(id)
      rows[#rows + 1] = { key = id, name = name, loading = loading, method = entry.method, minSkill = lowest }
    end
  end
  table.sort(rows, function(a, b)
    if a.name:lower() ~= b.name:lower() then
      return a.name:lower() < b.name:lower()
    end
    return a.key < b.key
  end)
  return rows
end

-- The zone rows: PlacesLogic.Rows (skill, then name), narrowed by the query (zone name or a fish of the zone) and
-- the skill filter.
function TP.ZoneRows(state)
  local needle = trim(state.query)
  local hits = {}
  if needle ~= "" then
    for _, found in ipairs(Index.Search(index(), needle, clientName, fish.FishNames and fish.FishNames.names)) do
      hits[found.id] = true
    end
  end
  local skill = state.skill == "mine" and (skillNow() or 0) or nil
  local rows = {}
  for _, row in ipairs(Logic.Rows(fish.PlacesData, Game.AreaName, "")) do
    local match = needle == "" or row.name:lower():find(needle, 1, true) ~= nil
    if not match then
      local list = areas()[row.key][4]
      for i = 1, #list - 1, 2 do
        if hits[list[i]] then
          match = true
          break
        end
      end
    end
    if match and (not skill or row.cast <= skill) then
      rows[#rows + 1] = row
    end
  end
  return rows
end

local function contains(list, value)
  for _, v in ipairs(list or {}) do
    if v == value then
      return true
    end
  end
  return false
end

-- The fish of a zone: the open water fish in the order of the data, then the fish that only schools of the zone
-- give. { id, chance (1/100 percent), method, school (also caught from a school here) }.
function TP.ZoneFish(areaId)
  local idx = index()
  local rows, seen = {}, {}
  for _, item in ipairs(Logic.Fish(fish.PlacesData, areaId, nil)) do
    local entry = idx.byId[item.id]
    rows[#rows + 1] = { id = item.id, chance = item.chance, method = entry and entry.method or Index.OPEN }
    seen[item.id] = rows[#rows]
  end
  local mapId = mapOf(areaId)
  local extra = {}
  if mapId and fish.PoolsData then
    for _, pool in pairs(fish.PoolsData.pools or {}) do
      if pool[2] == 1 and contains(pool[4], mapId) then
        for i = 1, #pool[3] - 1, 2 do
          local id, chance = pool[3][i], pool[3][i + 1]
          if seen[id] then
            seen[id].school = true
          else
            local entry = idx.byId[id]
            extra[#extra + 1] = { id = id, chance = chance, method = entry and entry.method or Index.POOL, school = true }
            seen[id] = extra[#extra]
          end
        end
      end
    end
  end
  table.sort(extra, function(a, b)
    if a.chance ~= b.chance then
      return a.chance > b.chance
    end
    return a.id < b.id
  end)
  for _, row in ipairs(extra) do
    rows[#rows + 1] = row
  end
  return rows
end

-- Own catches ---------------------------------------------------------------------------------------------------------

local function ledger()
  local journal = fish.Recorder.Journal()
  return journal and fish.CatchStore.Scope(journal, nil) or nil
end

-- How many of a fish this account caught.
function TP.Caught(id)
  local led = ledger()
  local item = led and led.items[id]
  return item and item.n or 0
end

-- How many of a fish were caught in one area: the journal keys its zones by map id, else by name.
function TP.CaughtIn(id, areaId)
  local led = ledger()
  local item = led and led.items[id]
  local entry = areas()[areaId]
  if not (item and entry) then
    return 0
  end
  local keys, total = {}, 0
  local mapId = mapOf(areaId)
  for _, key in ipairs({ mapId and ("m" .. mapId) or false, "n" .. entry[3], "n" .. (Game.AreaName(areaId) or "") }) do
    if key and not keys[key] then
      keys[key] = true
      local at = item.zones[key]
      total = total + (at and at.n or 0)
    end
  end
  return total
end

local function money(copper)
  return copper and FG.CostLogic.Format(copper) or L["fish.hub.pl.unknown"]
end

-- Table -----------------------------------------------------------------------------------------------------------------

-- A row of a detail table: one text per column, a bar under the chance, the whole row a button that follows item.go.
-- item = { cells = { [column id] = text }, colors = { [column id] = token }, frac (chance against the best row),
-- go, loading, school, muted }.
local function newRow(parent, cols, spec)
  local row = CreateFrame("Button", nil, parent)
  row.hover = row:CreateTexture(nil, "HIGHLIGHT")
  row.hover:SetAllPoints()
  row.bar = row:CreateTexture(nil, "ARTWORK")
  row.bar:SetHeight(BAR_H)
  FG.Bind(row, function()
    row.hover:SetColorTexture(Theme.fillColor("hover"))
    row.bar:SetColorTexture(Theme.color("accent2", 0.85))
  end)
  row.cells = {}
  for _, c in ipairs(spec) do
    local cell = W.Text(row, {
      role = "ui",
      color = "text",
      justify = c.align == "right" and "RIGHT" or c.align == "center" and "CENTER" or "LEFT",
    })
    cell:SetWordWrap(false)
    row.cells[c.id] = cell
  end
  row.tag = K.Tag(row, { key = "fish.hub.pl.loading", color = "textMuted" })
  local function activate()
    if row.item and row.item.go then
      row.item.go()
    end
  end
  row:SetScript("OnClick", activate)
  FG.Focus.register(row, activate)

  function row:Set(item)
    self.item = item
    for _, c in ipairs(spec) do
      local cell = self.cells[c.id]
      W.SetText(cell, nil, item.cells[c.id] or "")
      W.SetColor(cell, item.colors and item.colors[c.id] or item.muted and "textMuted" or "text")
    end
    local tag = item.loading and { key = "fish.hub.pl.loading", color = "textMuted" }
      or item.school and { key = "fish.hub.pl.school", color = "accent2", tip = L["fish.hub.pl.schoolTip"] }
      or nil
    self.tagColumn = tag and (item.loading and "name" or "method") or nil
    if tag then
      self.tag:SetTag(tag)
    end
    self.tag:SetShown(tag ~= nil)
  end

  function row:fgLayout(width)
    local lay = cols:Layout(width)
    local frac = self.item and self.item.frac
    self.bar:Hide()
    for _, c in ipairs(spec) do
      local slot, cell = lay.cols[c.id], self.cells[c.id]
      cell:SetShown(slot.shown)
      if slot.shown then
        local w = slot.w
        local tagHere = self.tag:IsShown() and c.tagFor == self.tagColumn
        if tagHere then
          local tagW = self.tag:Fit(math.floor(slot.w / 2))
          w = math.max(20, slot.w - tagW - Theme.space.xs)
          self.tag:ClearAllPoints()
          self.tag:SetPoint("LEFT", self, "LEFT", slot.x + w + Theme.space.xs, 0)
        end
        cell:ClearAllPoints()
        cell:SetPoint("LEFT", self, "LEFT", slot.x, 0)
        cell:SetWidth(w)
        if c.bar and frac then
          self.bar:ClearAllPoints()
          self.bar:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", slot.x, 2)
          self.bar:SetWidth(math.max(2, math.floor(slot.w * frac)))
          self.bar:Show()
        end
      end
    end
    local h = K.scaledHeight(ROW_H)
    self:SetSize(width, h)
    return h
  end
  return row
end

-- The table of a detail: the header strip over the pooled rows. t:SetData(items), t:fgLayout(width).
local function newTable(parent, spec)
  local cols = K.Columns(spec)
  local t = CreateFrame("Frame", nil, parent)
  t.header = K.ColumnHeader(t, { columns = cols })
  t.pool = K.RowPool(t, function(p)
    return newRow(p, cols, spec)
  end)
  function t:SetData(items)
    self.items = items
    self.pool:Sync(items, function(row, item)
      row:Set(item)
    end)
  end
  function t:fgLayout(width)
    local h = self.header:Layout(width)
    self.header:ClearAllPoints()
    self.header:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
    self.header:SetWidth(width)
    self.pool:ClearAllPoints()
    self.pool:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -h)
    -- A frame without a width has no rect: the rows anchored to it would not be drawn.
    self.pool:SetWidth(width)
    local rows = self.pool:fgGridLayout(width)
    self:SetSize(width, h + rows)
    return h + rows
  end
  return t
end

local function stack(host, parts, width, gap)
  local y = 0
  for _, part in ipairs(parts) do
    if part:IsShown() then
      part:ClearAllPoints()
      part:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -y)
      local h = part.fgLayout and part:fgLayout(width) or W.FitLabel(part, width)
      y = y + h + gap
    end
  end
  return math.max(0, y - gap)
end

-- Tab -----------------------------------------------------------------------------------------------------------------

local current

local function build(host)
  local o = { host = host, rows = {} }
  local state = { query = "", mode = "fish", skill = "all", sel = {}, detail = false }
  o.state = state
  local lg = Theme.space.lg
  local refresh, paintDetail, layoutDetail

  local function clear()
    state.query, state.skill = "", "all"
    o.search.edit:SetText("")
    o.skillBox.Refresh()
    refresh()
  end

  o.filters = K.FilterBar(host, {
    count = function()
      return (state.query ~= "" and 1 or 0) + (state.skill ~= "all" and 1 or 0)
    end,
    reset = clear,
  })
  o.search = o.filters:AddSearch({
    key = "fish.hub.pl.search",
    text = state.query,
    placeholder = "fish.hub.pl.searchPh",
    width = 240,
    onChange = function(text)
      state.query = text
      refresh()
      Hub.Refresh()
    end,
  })
  o.toggle = K.ViewToggle(o.filters, {
    views = { "fish", "zone" },
    keyPrefix = "fish.hub.pl.mode.",
    get = function()
      return state.mode
    end,
    set = function(mode)
      state.mode = mode
      state.detail = false
      refresh()
      Hub.Refresh()
    end,
  })
  -- Captioned like the search and the skill field so the three controls share one baseline.
  o.toggleBox = CreateFrame("Frame", nil, o.filters)
  W.Text(o.toggleBox, { key = "fish.hub.pl.show", role = "ui", color = "textMuted" }):SetPoint("TOPLEFT")
  o.toggle:SetParent(o.toggleBox)
  o.toggle:ClearAllPoints()
  o.toggle:SetPoint("TOPLEFT", o.toggleBox, "TOPLEFT", 0, -W.DROPDOWN_FIELD_Y)
  o.filters:Add(o.toggleBox, {
    measure = function()
      local w = o.toggle:GetWidth()
      o.toggleBox:SetSize(w, Theme.size.control)
      return w, Theme.size.control
    end,
  })
  o.skillBox = o.filters:AddDropdown({
    key = "fish.hub.pl.skill",
    width = 150,
    options = {
      { value = "all", key = "fish.hub.pl.skill.all" },
      { value = "mine", key = "fish.hub.pl.skill.mine" },
    },
    get = function()
      return state.skill
    end,
    set = function(value)
      state.skill = value
      refresh()
      Hub.Refresh()
    end,
  })
  -- The result count sits on the same line, level with the fields.
  o.countBox = CreateFrame("Frame", nil, o.filters)
  o.summary = W.Text(o.countBox, { role = "ui", color = "textSecondary" })
  o.summary:SetPoint("LEFT", o.countBox, "TOPLEFT", 0, -(W.DROPDOWN_FIELD_Y + 14))
  o.filters:Add(o.countBox, {
    measure = function()
      local w = math.ceil(o.summary:GetStringWidth()) + 2
      o.countBox:SetSize(w, Theme.size.control)
      return w, Theme.size.control
    end,
  })

  local selected
  o.list = K.NewList(host, {
    look = "boxed",
    rowHeight = LIST_ROW_H,
    bind = function(item)
      local mine = selected ~= nil and selected.key == item.key
      if state.mode == "fish" then
        return {
          title = item.name,
          right = item.loading and L["fish.hub.pl.loading"] or methodMeta(item.method),
          titleHex = item.loading and Theme.hex("textMuted"):sub(2) or nil,
          icon = Game.ItemIcon(item.key) or ICON_FALLBACK,
          iconFrame = true,
          leftBar = mine and "accent2" or nil,
          selected = mine,
          cursor = mine,
        }
      end
      return {
        title = item.name,
        right = string.format(L["fish.hub.pl.skillRight"], item.cast),
        leftBar = mine and "accent2" or nil,
        selected = mine,
        cursor = mine,
      }
    end,
    onClick = function(item)
      state.sel[state.mode], state.detail = item.key, true
      selected = item
      o.list:SetData(o.rows)
      paintDetail()
      o.split:SetSelected(item)
      o.split:ShowDetail(true)
      Hub.Refresh()
    end,
  })

  local syncing = false
  o.split = K.MasterDetail(host, {
    list = o.list,
    minHeight = SPLIT_MIN,
    wideFrom = WIDE_FROM,
    onToggle = function(on)
      if not syncing then
        state.detail = on
      end
    end,
    detail = function(width)
      return layoutDetail(width)
    end,
  })
  local content = o.split.content

  o.empty = CreateFrame("Frame", nil, host)
  o.emptyState = W.EmptyState(o.empty, { text = "fish.hub.pl.emptyFish", hint = "fish.hub.pl.emptyHint", icon = "search", compact = true })
  o.emptyState:Fill()

  -- Detail parts. The hero carries icon, name, prices and the own count; the buttons act on the target below.
  o.hero = K.Hero(content, {})
  o.buttons = CreateFrame("Frame", nil, content)

  -- Value tiles of a fish: vendor price, auction price, own catches.
  o.tiles = CreateFrame("Frame", nil, content)
  o.tile = {}
  local tileKeys = { vendor = "fish.hub.pl.vendor", ah = "fish.hub.pl.ah", caught = "fish.hub.pl.caught" }
  local tileOrder = { "vendor", "ah", "caught" }
  for _, id in ipairs(tileOrder) do
    local tile = CreateFrame("Frame", nil, o.tiles)
    tile.bg = tile:CreateTexture(nil, "BACKGROUND")
    tile.bg:SetAllPoints()
    FG.Bind(tile, function(self)
      self.bg:SetColorTexture(Theme.color("surface2", 1))
    end)
    tile.label = W.Text(tile, { key = tileKeys[id], role = "small", color = "textSecondary" })
    tile.label:SetPoint("TOPLEFT", 8, -6)
    tile.label:SetPoint("RIGHT", tile, "RIGHT", -8, 0)
    tile.value = W.Text(tile, { role = "ui", color = "text" })
    tile.value:SetPoint("TOPLEFT", tile.label, "BOTTOMLEFT", 0, -3)
    tile.value:SetPoint("RIGHT", tile, "RIGHT", -8, 0)
    o.tile[id] = tile
  end
  function o.tiles:fgLayout(width)
    local gap = Theme.space.sm
    local cols = width >= TILE_MIN and #tileOrder or 1
    local tw = math.floor((width - (cols - 1) * gap) / cols)
    local th = 0
    for _, id in ipairs(tileOrder) do
      local tile = o.tile[id]
      th = math.max(th, 6 + math.ceil(tile.label:GetStringHeight()) + 3 + math.ceil(tile.value:GetStringHeight()) + 6)
    end
    th = math.max(th, K.scaledHeight(44))
    for i, id in ipairs(tileOrder) do
      local tile = o.tile[id]
      local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
      tile:ClearAllPoints()
      tile:SetPoint("TOPLEFT", self, "TOPLEFT", col * (tw + gap), -row * (th + gap))
      tile:SetSize(tw, th)
    end
    local rows = math.ceil(#tileOrder / cols)
    local total = rows * th + (rows - 1) * gap
    self:SetSize(width, total)
    return total
  end
  o.mapButton = W.Button(o.buttons, {
    key = "fish.hub.pl.map",
    tooltip = "fish.hub.pl.map",
    tooltipText = "fish.hub.pl.mapTip",
    opens = true,
    variant = "primary",
    width = 150,
    onClick = FG.Wrap("fish-places-map", function()
      TP.ShowOnMap(o)
    end),
  })
  o.markButton = W.Button(o.buttons, {
    key = "fish.hub.pl.mark",
    tooltip = "fish.hub.pl.mark",
    tooltipText = "fish.hub.pl.markTip",
    width = 130,
    onClick = FG.Wrap("fish-places-mark", function()
      TP.SetWaypoint(o)
    end),
  })
  function o.buttons:fgLayout(width)
    local x, y, rowH = 0, 0, 0
    for _, b in ipairs({ o.mapButton, o.markButton }) do
      local w = b:GetWidth()
      if x > 0 and x + w > width then
        x, y, rowH = 0, y + rowH + Theme.space.sm, 0
      end
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
      x = x + w + Theme.space.sm
      rowH = math.max(rowH, b:GetHeight())
    end
    self:SetSize(width, y + rowH)
    return y + rowH
  end

  local areaSpec = {
    { id = "area", key = "fish.hub.pl.col.zone", flex = 2, min = 120, priority = 4, tagFor = "name" },
    { id = "chance", key = "fish.hub.pl.col.chance", width = 100, align = "right", priority = 3, bar = true },
    { id = "skill", key = "fish.hub.pl.col.skill", width = 60, align = "right", priority = 1 },
    { id = "method", key = "fish.hub.pl.col.method", flex = 2, min = 130, priority = 2 },
  }
  local fishSpec = {
    { id = "fish", key = "fish.hub.pl.col.fish", flex = 2, min = 130, priority = 4, tagFor = "name" },
    { id = "chance", key = "fish.hub.pl.col.chance", width = 100, align = "right", priority = 3, bar = true },
    { id = "method", key = "fish.hub.pl.col.method", flex = 2, min = 130, priority = 2, tagFor = "method" },
    { id = "caught", key = "fish.hub.pl.col.caught", width = 80, align = "right", priority = 3 },
  }
  local function tableCard(key, spec)
    local card = K.SectionCard(content, { key = key })
    local tbl = newTable(card.body, spec)
    card:SetBody(function(width)
      tbl:ClearAllPoints()
      tbl:SetPoint("TOPLEFT", card.body, "TOPLEFT", 0, 0)
      return tbl:fgLayout(width)
    end)
    return card, tbl
  end
  o.areaCard, o.areaTable = tableCard("fish.hub.pl.sec.zones", areaSpec)
  o.fishCard, o.fishTable = tableCard("fish.hub.pl.sec.fish", fishSpec)

  -- Schools: one text per school, the name with the chance in the school and the zones below.
  o.poolTexts = {}
  o.poolCard = K.SectionCard(content, { key = "fish.hub.pl.sec.pools" })
  o.poolCard:SetBody(function(width)
    local y = 0
    for _, text in ipairs(o.poolTexts) do
      if text:IsShown() then
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", o.poolCard.body, "TOPLEFT", 0, -y)
        y = y + W.FitLabel(text, width) + Theme.space.md
      end
    end
    return math.max(0, y - Theme.space.md)
  end)
  o.noData = W.Text(content, { role = "ui", color = "textMuted", wrap = true })
  o.note = W.Text(content, { key = "fish.hub.pl.note", role = "micro", color = "textMuted", wrap = true })
  o.choose = W.Text(content, { key = "fish.hub.pl.choose", role = "ui", color = "textMuted", wrap = true })

  local function go(path)
    return function()
      FG.Router:navigate("fishing/places/" .. path)
    end
  end

  -- A zone row opens that zone on the map.
  local function mapGo(areaId)
    return FG.Wrap("fish-places-row-map", function()
      return TP.ShowOnMap({ target = { mapId = mapOf(areaId) } })
    end)
  end

  local function setPools(entry)
    local used = 0
    for _, pool in ipairs(entry and entry.pools or {}) do
      used = used + 1
      local text = o.poolTexts[used]
      if not text then
        text = W.Text(o.poolCard.body, { role = "ui", color = "text", wrap = true })
        o.poolTexts[used] = text
      end
      local names = {}
      for _, mapId in ipairs(pool.zones) do
        names[#names + 1] = mapName(mapId)
      end
      local zones = #names > 0 and string.format(L["fish.hub.pl.poolZones"], table.concat(names, ", "))
        or L["fish.hub.pl.poolNoZones"]
      W.SetText(
        text,
        nil,
        string.format(L["fish.hub.pl.poolLine"], pool.name, Logic.Percent(pool.chance)) .. "\n" .. zones
      )
      text:Show()
    end
    for i = used + 1, #o.poolTexts do
      o.poolTexts[i]:Hide()
    end
    o.poolCard:SetShown(used > 0)
    return used
  end

  local function paintFish(id)
    local entry = index().byId[id]
    local name, loading = fishName(id)
    local prices = Price.Unit(id)
    o.hero:SetPortrait({ texture = Game.ItemIcon(id) or ICON_FALLBACK, name = name })
    o.hero:SetTitle(name)
    o.hero:SetSubtitle("")
    o.hero:SetAttrs({})
    o.hero:SetTags({ methodTag(entry.method), loading and { key = "fish.hub.pl.loading", color = "textMuted" } or nil })
    W.SetText(o.tile.vendor.value, nil, money(prices.vendor))
    W.SetText(o.tile.ah.value, nil, money(prices.ah))
    W.SetText(o.tile.caught.value, nil, tostring(TP.Caught(id)))
    o.tiles:Show()
    local _, token = TP.Method(entry.method)
    local best = entry.areas[1] and entry.areas[1].chance or 1
    local items = {}
    for _, a in ipairs(entry.areas) do
      items[#items + 1] = {
        cells = {
          area = areaName(a.area),
          chance = Logic.Percent(a.chance),
          skill = tostring(a.minSkill),
          method = TP.MethodText(entry.method),
        },
        colors = { method = token },
        frac = a.chance / best,
        go = mapGo(a.area),
      }
    end
    o.areaTable:SetData(items)
    o.areaCard:SetShown(#items > 0)
    o.areaCard:SetCount(#items > 0 and #items or nil)
    local pools = setPools(entry)
    o.noData:SetShown(#items == 0 and pools == 0)
    W.SetText(o.noData, "fish.hub.pl.noFishData")
    o.fishCard:Hide()
    o.buttons:Show()
    local target = entry.areas[1] and entry.areas[1].area
    o.target = {
      area = target,
      mapId = target and mapOf(target) or (entry.pools[1] and entry.pools[1].zones[1]) or nil,
      spot = target and areas()[target] and areas()[target][5],
      label = name,
    }
  end

  local function paintZone(areaId)
    local entry = areas()[areaId]
    local name = areaName(areaId)
    o.hero:SetPortrait(nil)
    o.hero:SetTitle(name)
    o.hero:SetSubtitle(string.format(L["fish.hub.pl.zoneHero"], entry[1], entry[2]))
    o.hero:SetAttrs({})
    o.hero:SetTags({})
    o.tiles:Hide()
    local rows, best = TP.ZoneFish(areaId), 1
    for _, row in ipairs(rows) do
      best = math.max(best, row.chance)
    end
    local items = {}
    for _, row in ipairs(rows) do
      local fishLabel, loading = fishName(row.id)
      local _, token = TP.Method(row.method)
      items[#items + 1] = {
        cells = {
          fish = fishLabel,
          chance = Logic.Percent(row.chance),
          method = TP.MethodText(row.method),
          caught = tostring(TP.CaughtIn(row.id, areaId)),
        },
        colors = { method = token },
        frac = row.chance / best,
        loading = loading,
        school = row.school,
        go = go("fish/" .. row.id),
      }
    end
    o.fishTable:SetData(items)
    o.fishCard:SetShown(#items > 0)
    o.fishCard:SetCount(#items > 0 and #items or nil)
    setPools(nil)
    o.areaCard:Hide()
    o.noData:SetShown(#items == 0)
    W.SetText(o.noData, "fish.hub.pl.noZoneData")
    o.buttons:Show()
    o.target = { area = areaId, mapId = mapOf(areaId), spot = entry and entry[5], label = name }
  end

  function paintDetail()
    local key = selected and selected.key
    local on = key ~= nil
    o.hero:SetShown(on)
    o.note:SetShown(on)
    o.choose:SetShown(not on)
    if not on then
      for _, part in ipairs({ o.tiles, o.buttons, o.areaCard, o.fishCard, o.poolCard, o.noData }) do
        part:Hide()
      end
      o.target = nil
      return
    end
    if state.mode == "fish" then
      paintFish(key)
    else
      paintZone(key)
    end
  end

  function layoutDetail(width)
    if not selected then
      return stack(content, { o.choose }, width, lg)
    end
    return stack(content, { o.hero, o.tiles, o.buttons, o.areaCard, o.fishCard, o.poolCard, o.noData, o.note }, width, lg)
  end

  function refresh()
    o.filters:Refresh()
    o.toggle.Refresh()
    o.skillBox.Refresh()
    local fishMode = state.mode == "fish"
    o.rows = fishMode and TP.FishRows(state) or TP.ZoneRows(state)
    local countKey = fishMode and "fish.hub.pl.countFish" or "fish.hub.pl.countZone"
    W.SetText(o.summary, nil, #o.rows == 1 and L[countKey .. "1"] or string.format(L[countKey], #o.rows))
    W.SetText(o.emptyState.text, fishMode and "fish.hub.pl.emptyFish" or "fish.hub.pl.emptyZone")
    selected = nil
    for _, item in ipairs(o.rows) do
      if item.key == state.sel[state.mode] then
        selected = item
      end
    end
    -- Wide pages open with the first entry, narrow ones on the list until an entry is asked for.
    selected = selected or (not o.split.fgNarrow and o.rows[1]) or nil
    state.sel[state.mode] = selected and selected.key or nil
    state.detail = state.detail and selected ~= nil
    o.list:SetData(o.rows)
    paintDetail()
    syncing = true
    o.split:SetSelected(selected)
    o.split:ShowDetail(state.detail)
    syncing = false
  end
  o.Refresh = refresh

  function o.Layout(width, ctx)
    o.width = width
    o.filters:ClearAllPoints()
    o.filters:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    o.filters:SetWidth(width)
    local y = o.filters:fgGridLayout(width) + Theme.space.md
    if #o.rows == 0 then
      o.split:Hide()
      o.empty:Show()
      o.empty:ClearAllPoints()
      o.empty:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -y)
      local h = K.scaledHeight(EMPTY_H)
      o.empty:SetSize(width, h)
      return y + h
    end
    o.empty:Hide()
    o.split:Show()
    o.split:ClearAllPoints()
    o.split:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -y)
    o.split:SetWidth(width)
    local top = ctx and ctx.top or 0
    local free = ctx and ctx.viewHeight and math.floor(ctx.viewHeight - top - ctx.pad - y) or 0
    local height = math.max(K.scaledHeight(SPLIT_MIN), free)
    o.split:fgGridLayout(width, {
      top = top,
      viewHeight = ctx and ctx.viewHeight,
      pad = ctx and ctx.pad,
      gap = ctx and ctx.gap,
      fill = {
        height = height,
        mode = width < WIDE_FROM and "narrow" or "wide",
        listW = math.max(240, math.min(340, math.floor(width * 0.36))),
      },
    })
    return y + height
  end

  -- Esc and the back key: a narrow detail goes back to the list, then a search is cleared.
  function o.HandleBack()
    if o.split:CloseDetail() then
      return true
    end
    if state.query ~= "" then
      state.query = ""
      o.search.edit:SetText("")
      refresh()
      Hub.Refresh()
      return true
    end
    return false
  end

  -- A route behind the tab: "zone/<areaId>" or "fish/<itemId>" opens that entry, a bare route keeps the state.
  function o.Show(params)
    local kind, id = params and params[1], tonumber(params and params[2])
    local mode
    if kind == "zone" and id and areas()[id] then
      mode = "zone"
    elseif kind == "fish" and id and index().byId[id] then
      mode = "fish"
    end
    if mode then
      state.mode, state.detail = mode, true
      state.sel[mode] = id
      -- The entry must be on the list: the filters step aside.
      if state.query ~= "" or state.skill ~= "all" then
        state.query, state.skill = "", "all"
        o.search.edit:SetText("")
      end
    end
    refresh()
  end

  host:SetScript("OnHide", Game.StopNameWatch)
  current = o
  return o
end

-- Buttons -----------------------------------------------------------------------------------------------------------------

-- "On the map": the map shows the zone and its panel lists the fish there. The main add-on does the work.
function TP.ShowOnMap(o)
  local target = o.target
  local shower = rawget(FG, "WorldMapFishing")
  if not (target and target.mapId and shower and shower.ShowZone) then
    FG.Notify(L["fish.hub.pl.mapNone"], "warning")
    return "nomap"
  end
  return shower.ShowZone(target.mapId)
end

-- "Waypoint": the marker of the page kit on the reported fishing spot of the area ({ map, x, y in 1/10 percent }),
-- in the middle of the zone map when the data knows no spot.
function TP.SetWaypoint(o)
  local target = o.target
  local spot = target and target.spot
  if type(spot) == "table" and spot[1] and spot[2] and spot[3] then
    return K.PlaceMarker({ map = spot[1], x = spot[2] / 1000, y = spot[3] / 1000, label = target.label })
  end
  if not (target and target.mapId) then
    FG.Notify(L["fish.hub.pl.mapNone"], "warning")
    return nil
  end
  return K.PlaceMarker({ map = target.mapId, x = 0.5, y = 0.5, label = target.label })
end

Hub.AddTab({
  id = "places",
  order = 20,
  build = build,
  show = function(handle, params)
    if handle then
      handle.Show(params or {})
    end
  end,
})

-- The client delivered names that were missing, the own counts changed, the language changed: the open tab draws it.
local function repaint()
  if current and current.host:IsVisible() then
    current.Refresh()
    Hub.Refresh()
  end
end
FG.On("FG_FISHING_NAMES", repaint)
FG.On("FG_FISHING_JOURNAL", repaint)
FG.On("FG_LOCALE_CHANGED", repaint)
