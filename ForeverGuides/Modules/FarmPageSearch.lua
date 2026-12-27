-- Picker of the Hunt tab of the farm page (Modules/FarmPage.lua), a toolbar (search, sort, filter toggle, category tabs, advanced filters) over a result list: search over items and creatures by name, filters for the
-- level range (default player level plus and minus 5), the item category, the kind and the area of the source (open
-- world or instance), the minimum quality, a known rate and the zone, a sort, and a result list with the best source,
-- level, rate, category and the value per kill of every item. A row opens to show ALL sources of the item, each with
-- "Waypoint" (nearest spawn area) and "Hunt" (sets the hunted item of the session). A click on a creature lists
-- everything it drops. The list is virtual.
--
-- The search is the expensive part (thousands of items, one price lookup per hit). It runs once per change of the
-- filters or of the price data (the result is kept in `cache`), in steps over several frames, and never on a tick.
local _, ns = ...
local W, L, Theme, K = ns.W, ns.L, ns.Theme, ns.PageKit
local FP = ns.FarmPageLogic

local SB = {}
ns.FarmPageSearch = SB

local ROW_H, ROWS = 52, 9
local TOOL_H, SEARCH_MIN = 28, 180

ns.AddLocale("enUS", {
  ["farmpage.search.hint"] = "Without a search text the list shows items with a known drop rate, sorted as chosen.",
  ["farmpage.search.label"] = "Search",
  ["farmpage.search.ph"] = "Item or creature",
  ["farmpage.level.min"] = "From level",
  ["farmpage.level.max"] = "To level",
  ["farmpage.level.all"] = "All levels",
  ["farmpage.known"] = "Known rate only",
  ["farmpage.known.tip"] = "Hides sources without a measured drop rate.",
  ["farmpage.kindLabel"] = "Kind",
  ["farmpage.zoneLabel"] = "Zone",
  ["farmpage.zone.all"] = "All zones",
  ["farmpage.kind.all"] = "All kinds",
  ["farmpage.kind.mob"] = "Creature",
  ["farmpage.kind.object"] = "Object, ore, herb",
  ["farmpage.kind.vendor"] = "Vendor",
  ["farmpage.kind.quest"] = "Quest",
  ["farmpage.kind.fish"] = "Fishing",
  ["farmpage.kind.gather"] = "Gathering",
  ["farmpage.level"] = "Level %s",
  ["farmpage.dungeon"] = "Dungeon",
  ["farmpage.more"] = "+%d more sources",
  ["farmpage.collapse"] = "Hide sources",
  ["farmpage.rate"] = "Rate %s",
  ["farmpage.rate.unknown"] = "Rate unknown",
  ["farmpage.perKill"] = "per kill",
  ["farmpage.noValue"] = "no value",
  ["farmpage.decimal"] = ".",
  ["farmpage.hunt"] = "Hunt",
  ["farmpage.hunt.tip"] = "Makes this item the hunted item of the farm session.",
  ["farmpage.hunt.set"] = "Hunting %s.",
  ["farmpage.hunt.started"] = "Farm session started.",
  ["farmpage.way"] = "Waypoint",
  ["farmpage.way.tip"] = "Sets a waypoint on the nearest spawn area of this source.",
  ["farmpage.way.none"] = "No position known for this source.",
  ["farmpage.search.busy"] = "Searching ...",
  ["farmpage.filters"] = "Filters",
  ["farmpage.filters.tip"] = "Shows or hides the level, kind, source, zone, quality and rate filters.",
  ["farmpage.cat.all"] = "All",
  ["farmpage.cat.material"] = "Material",
  ["farmpage.cat.gear"] = "Gear",
  ["farmpage.cat.recipe"] = "Recipes",
  ["farmpage.cat.consumable"] = "Consumables",
  ["farmpage.cat.quest"] = "Quest",
  ["farmpage.cat.other"] = "Other",
  ["farmpage.areaLabel"] = "Source",
  ["farmpage.area.all"] = "All sources",
  ["farmpage.area.world"] = "Open world",
  ["farmpage.area.dungeon"] = "Instances",
  ["farmpage.qualityLabel"] = "Minimum quality",
  ["farmpage.quality.0"] = "Any quality",
  ["farmpage.quality.1"] = "Common or better",
  ["farmpage.quality.2"] = "Uncommon or better",
  ["farmpage.quality.3"] = "Rare or better",
  ["farmpage.quality.4"] = "Epic or better",
  ["farmpage.sortLabel"] = "Sort by",
  ["farmpage.sort.value"] = "Value per kill",
  ["farmpage.sort.rate"] = "Drop rate",
  ["farmpage.sort.name"] = "Name",
  ["farmpage.sort.level"] = "Level",
  ["farmpage.count"] = "%d results",
  ["farmpage.count.cut"] = "%d results, %d shown",
  ["farmpage.search.empty"] = "Nothing found. Change the search text or the filters.",
  ["farmpage.search.nodata"] = "The source data is not available (it does not load during combat).",
  ["farmpage.mob.drops"] = "%d items",
  ["farmpage.mob.heading"] = "Loot of %s (%d items)",
  ["farmpage.mob.back"] = "Back to the search",
  ["farmpage.mob.sells"] = "Sold",
  ["farmpage.mob.drop"] = "Drops",
  ["farmpage.mob.empty"] = "No item known for this creature.",
})
ns.AddLocale("deDE", {
  ["farmpage.search.hint"] = "Ohne Suchtext zeigt die Liste Gegenstände mit bekannter Droprate in der gewählten Sortierung.",
  ["farmpage.search.label"] = "Suche",
  ["farmpage.search.ph"] = "Gegenstand oder Gegner",
  ["farmpage.level.min"] = "Ab Stufe",
  ["farmpage.level.max"] = "Bis Stufe",
  ["farmpage.level.all"] = "Alle Stufen",
  ["farmpage.known"] = "Nur bekannte Rate",
  ["farmpage.known.tip"] = "Blendet Quellen ohne gemessene Droprate aus.",
  ["farmpage.kindLabel"] = "Art",
  ["farmpage.zoneLabel"] = "Gebiet",
  ["farmpage.zone.all"] = "Alle Gebiete",
  ["farmpage.kind.all"] = "Alle Arten",
  ["farmpage.kind.mob"] = "Gegner",
  ["farmpage.kind.object"] = "Objekt, Erz, Kraut",
  ["farmpage.kind.vendor"] = "Händler",
  ["farmpage.kind.quest"] = "Quest",
  ["farmpage.kind.fish"] = "Angeln",
  ["farmpage.kind.gather"] = "Sammelpunkt",
  ["farmpage.level"] = "Stufe %s",
  ["farmpage.dungeon"] = "Dungeon",
  ["farmpage.more"] = "+%d weitere Quellen",
  ["farmpage.collapse"] = "Quellen ausblenden",
  ["farmpage.rate"] = "Rate %s",
  ["farmpage.rate.unknown"] = "Rate unbekannt",
  ["farmpage.perKill"] = "pro Kill",
  ["farmpage.noValue"] = "kein Wert",
  ["farmpage.decimal"] = ",",
  ["farmpage.hunt"] = "Jagen",
  ["farmpage.hunt.tip"] = "Macht diesen Gegenstand zum gesuchten Gegenstand der Farm-Sitzung.",
  ["farmpage.hunt.set"] = "Gesucht wird %s.",
  ["farmpage.hunt.started"] = "Farm-Sitzung gestartet.",
  ["farmpage.way"] = "Wegpunkt",
  ["farmpage.way.tip"] = "Setzt einen Wegpunkt auf das nächste Gebiet dieser Quelle.",
  ["farmpage.way.none"] = "Für diese Quelle ist keine Position bekannt.",
  ["farmpage.search.busy"] = "Suche läuft ...",
  ["farmpage.filters"] = "Filter",
  ["farmpage.filters.tip"] = "Blendet die Filter für Stufe, Art, Quelle, Gebiet, Qualität und Rate ein oder aus.",
  ["farmpage.cat.all"] = "Alle",
  ["farmpage.cat.material"] = "Material",
  ["farmpage.cat.gear"] = "Ausrüstung",
  ["farmpage.cat.recipe"] = "Rezepte",
  ["farmpage.cat.consumable"] = "Verbrauchbar",
  ["farmpage.cat.quest"] = "Quest",
  ["farmpage.cat.other"] = "Sonstiges",
  ["farmpage.areaLabel"] = "Quelle",
  ["farmpage.area.all"] = "Alle Quellen",
  ["farmpage.area.world"] = "Offene Welt",
  ["farmpage.area.dungeon"] = "Instanzen",
  ["farmpage.qualityLabel"] = "Mindestqualität",
  ["farmpage.quality.0"] = "Jede Qualität",
  ["farmpage.quality.1"] = "Gewöhnlich oder besser",
  ["farmpage.quality.2"] = "Ungewöhnlich oder besser",
  ["farmpage.quality.3"] = "Selten oder besser",
  ["farmpage.quality.4"] = "Episch oder besser",
  ["farmpage.sortLabel"] = "Sortierung",
  ["farmpage.sort.value"] = "Wert pro Kill",
  ["farmpage.sort.rate"] = "Droprate",
  ["farmpage.sort.name"] = "Name",
  ["farmpage.sort.level"] = "Stufe",
  ["farmpage.count"] = "%d Treffer",
  ["farmpage.count.cut"] = "%d Treffer, %d gezeigt",
  ["farmpage.search.empty"] = "Nichts gefunden. Ändere den Suchtext oder die Filter.",
  ["farmpage.search.nodata"] = "Die Quellen-Daten sind nicht verfügbar (sie laden nicht im Kampf).",
  ["farmpage.mob.drops"] = "%d Gegenstände",
  ["farmpage.mob.heading"] = "Beute von %s (%d Gegenstände)",
  ["farmpage.mob.back"] = "Zurück zur Suche",
  ["farmpage.mob.sells"] = "Verkauft",
  ["farmpage.mob.drop"] = "Droppt",
  ["farmpage.mob.empty"] = "Für diesen Gegner ist kein Gegenstand bekannt.",
})

local function moneyText(copper)
  return ns.CostLogic.Format(copper) or "0"
end

local function playerLevel()
  local fn = rawget(_G, "UnitLevel")
  local ok, level = pcall(type(fn) == "function" and fn or function() end, "player")
  local secret = rawget(_G, "issecretvalue")
  if ok and type(level) == "number" and not (type(secret) == "function" and secret(level)) then
    return level
  end
end

local function zoneName(zones)
  if not zones or #zones == 0 then
    return nil
  end
  local name = ns.Waypoints.MapName(zones[1])
  return #zones > 1 and string.format("%s +%d", name, #zones - 1) or name
end

local function kindLabel(kind)
  return L["farmpage.kind." .. kind]
end

-- Kind, level and zone of a source in one line.
local function sourceLine(source)
  local parts = { kindLabel(source.kind) }
  local level = FP.LevelText(source.minLevel, source.maxLevel)
  if level then
    parts[#parts + 1] = string.format(L["farmpage.level"], level)
  end
  local zone = zoneName(source.zones)
  if zone then
    parts[#parts + 1] = zone
  end
  if source.dungeon then
    parts[#parts + 1] = L["farmpage.dungeon"]
  end
  return table.concat(parts, ", ")
end

local function meta(rate, perKill)
  local text = FP.RateText(rate, L["farmpage.decimal"])
  local first = text and string.format(L["farmpage.rate"], text) or L["farmpage.rate.unknown"]
  local second = perKill and (moneyText(math.floor(perKill + 0.5)) .. " " .. L["farmpage.perKill"])
    or L["farmpage.noValue"]
  return first .. "\n" .. second
end

function SB.Build(ctx)
  local view, state, add = ctx.view, ctx.state, ctx.add
  local content = view.content
  local gap = Theme.space
  local D = ns.ItemSourcesData
  local stored = ns.charDB and ns.charDB.farm
  local saved = FP.CleanFilters(stored and stored.search)
  local s = {
    query = "",
    allLevels = saved.allLevels,
    kind = saved.kind,
    known = saved.known,
    category = saved.category,
    area = saved.area,
    minQuality = saved.minQuality,
    sort = saved.sort,
    advanced = saved.advanced,
    expanded = {},
  }
  -- The filters that outlive the page are stored per character (the text, the levels and the zone are not).
  local function persist()
    local store = ns.charDB and ns.charDB.farm
    if store then
      store.search = {
        allLevels = s.allLevels,
        kind = s.kind,
        known = s.known,
        category = s.category,
        area = s.area,
        minQuality = s.minQuality,
        sort = s.sort,
        advanced = s.advanced,
      }
    end
  end
  -- The last search: { key, found, zones, truncated }, and the one that is running: { id, key }.
  local cache, job, jobCount = {}, nil, 0
  local levelsSet = false
  local refresh
  local spots, here = {}, nil
  local zoneOptions = { { value = "all", key = "farmpage.zone.all" } }
  local api = {}

  local function itemName(id)
    return D.ItemName(id)
  end

  local function hunt(itemId, name)
    ns.FarmSession.Hunt(itemId, name)
  end

  local function spotOf(source)
    if source.kind ~= "mob" and source.kind ~= "vendor" then
      return nil
    end
    local cached = spots[source.id]
    if cached == nil then
      cached = FP.Spot(D, source.id, here) or false
      spots[source.id] = cached
    end
    return cached or nil
  end

  local function wayAction(source)
    local spot = spotOf(source)
    return {
      icon = "map",
      tooltip = L["farmpage.way"],
      tooltipText = spot and L["farmpage.way.tip"] or L["farmpage.way.none"],
      dim = spot == nil,
      onClick = function()
        -- The player may have moved since the list was built: the nearest cell is picked again.
        local map, x, y = ns.Waypoints.PlayerPosition()
        local fresh = FP.Spot(D, source.id, map and { map = map, x = x, y = y } or nil) or spot
        ns.Waypoints.Command({ map = fresh.map, x = fresh.x, y = fresh.y, title = source.name })
      end,
    }
  end

  -- Marks spawn areas on the world map; run() is a ns.FarmAreas call.
  local function showOnMap(run)
    local count = run()
    if count == false then
      ns.Notify(L["farmareas.off"], "warning")
    elseif count == 0 then
      ns.Notify(L["farmareas.show.none"], "warning")
    else
      ns.Notify(string.format(L["farmareas.shown"], count), "success")
    end
  end

  local function mapAction(run)
    return {
      icon = "eye",
      tooltip = L["farmareas.show"],
      tooltipText = L["farmareas.show.tip"],
      onClick = function()
        showOnMap(run)
      end,
    }
  end
  -- The Hunt tab's card and zone list use the same actions.
  ctx.showOnMap, ctx.mapAction = showOnMap, mapAction

  local function huntAction(itemId, name)
    return {
      icon = "pin",
      boxed = true,
      tooltip = L["farmpage.hunt"],
      tooltipText = L["farmpage.hunt.tip"],
      onClick = function()
        hunt(itemId, name)
      end,
    }
  end

  -- Filters ---------------------------------------------------------------------------------------------------
  local function levels()
    return not s.allLevels and s.min or nil, not s.allLevels and s.max or nil
  end

  local function setDefaults()
    s.min, s.max = FP.DefaultRange(playerLevel(), false)
  end

  -- Filters behind the "Filter" toggle, and all filters (the reset button shows while one is set).
  local function advancedCount()
    return (s.allLevels and 1 or 0)
      + (s.kind ~= "all" and 1 or 0)
      + (s.known and 1 or 0)
      + (s.zone and 1 or 0)
      + (s.area ~= "all" and 1 or 0)
      + (s.minQuality > 0 and 1 or 0)
  end
  local function activeCount()
    return advancedCount() + (s.query ~= "" and 1 or 0) + (s.category ~= "all" and 1 or 0) + (s.sort ~= "value" and 1 or 0)
  end

  -- The toolbar: search, sort, filter toggle and reset; the category tabs with the count line; the advanced filters.
  local toolbar = CreateFrame("Frame", nil, content)
  toolbar.fgId = "farm-toolbar"
  local searchBox, minBox, maxBox, kindDrop, zoneDrop, allBox, knownBox, areaDrop, qualityDrop, sortDrop
  local filterButton, resetButton, sortLabel, clearMap, count
  local pills = {}
  local viewing = false
  -- The boxes of the hidden tab take no part: nothing is searched until the tab is shown.
  local function changed()
    s.mob = nil
    persist()
    if state.tab == "hunt" then
      refresh()
    end
  end
  searchBox = W.EditBox(toolbar, {
    placeholder = "farmpage.search.ph",
    clear = true,
    height = TOOL_H,
    tooltip = "farmpage.search.label",
    tooltipText = "farmpage.search.hint",
    onChange = function(text)
      s.query = text
      ns.Debounce("farm-search", 0.25, changed)
    end,
  })
  searchBox.edit.fgId = "farm-search-edit"
  sortLabel = W.Text(toolbar, { key = "farmpage.sortLabel", role = "ui", color = "textMuted" })
  local sorts = {}
  for _, id in ipairs(FP.SORTS) do
    sorts[#sorts + 1] = { value = id, key = "farmpage.sort." .. id }
  end
  sortDrop = W.Dropdown(toolbar, {
    key = "farmpage.sortLabel",
    compact = true,
    width = 160,
    options = sorts,
    get = function()
      return s.sort
    end,
    set = function(v)
      s.sort = v
      changed()
    end,
  })
  sortDrop:SetWidth(160)
  filterButton = W.Action(toolbar, {
    key = "farmpage.filters",
    variant = "tab",
    height = TOOL_H,
    tooltip = "farmpage.filters",
    tooltipText = "farmpage.filters.tip",
    onClick = function()
      s.advanced = not s.advanced
      persist()
      refresh()
      view:Layout()
    end,
  })
  filterButton.fgId = "farm-filters-toggle"
  resetButton = W.Action(toolbar, {
    key = W.EMPTY_RESET,
    variant = "ghost",
    height = TOOL_H,
    onClick = function()
      s.query, s.allLevels, s.kind, s.known, s.zone, s.mob = "", false, "all", false, nil, nil
      s.category, s.area, s.minQuality, s.sort = "all", "all", 0, "value"
      s.expanded = {}
      setDefaults()
      searchBox.edit:SetText("")
      persist()
      refresh()
    end,
  })
  resetButton.fgId = "farm-filters-reset"
  for _, id in ipairs(FP.CATEGORIES) do
    local pill = W.Action(toolbar, {
      key = "farmpage.cat." .. id,
      variant = "tab",
      height = TOOL_H,
      onClick = function()
        s.category = id
        changed()
      end,
    })
    pill.value = id
    pills[#pills + 1] = pill
  end
  count = W.Text(toolbar, { role = "small", color = "textSecondary", justify = "RIGHT" })
  clearMap = W.Action(toolbar, {
    key = "farmareas.clear",
    variant = "ghost",
    height = TOOL_H,
    onClick = function()
      ns.FarmAreas.Clear()
      ns.Notify(L["farmareas.cleared"], "info")
    end,
  })
  clearMap.fgId = "farm-areas-clear"

  -- Advanced filters: a flow of captioned fields below the tabs, shown by the toggle.
  local bar = K.FilterBar(toolbar, {
    count = function()
      return 0
    end,
    reset = function() end,
  })
  local function numberBox(key, field)
    local box = CreateFrame("Frame", nil, bar)
    box:SetSize(72, Theme.size.control)
    W.Text(box, { key = key, role = "ui", color = "textMuted" }):SetPoint("TOPLEFT")
    local edit = W.EditBox(box, {
      maxLetters = 3,
      onChange = function(text)
        s[field] = FP.ParseLevel(text)
        ns.Debounce("farm-search-" .. field, 0.25, changed)
      end,
    })
    edit:SetPoint("TOPLEFT", 0, -W.DROPDOWN_FIELD_Y)
    edit:SetWidth(72)
    bar:Add(box)
    return edit
  end
  minBox = numberBox("farmpage.level.min", "min")
  maxBox = numberBox("farmpage.level.max", "max")
  minBox.edit.fgId, maxBox.edit.fgId = "farm-level-min", "farm-level-max"
  allBox = bar:AddToggle({
    key = "farmpage.level.all",
    get = function()
      return s.allLevels
    end,
    set = function(on)
      s.allLevels = on
      changed()
    end,
  })
  local kinds = {}
  for _, kind in ipairs(FP.KINDS) do
    kinds[#kinds + 1] = { value = kind, key = "farmpage.kind." .. kind }
  end
  kindDrop = bar:AddDropdown({
    key = "farmpage.kindLabel",
    width = 190,
    options = kinds,
    get = function()
      return s.kind
    end,
    set = function(v)
      s.kind = v
      changed()
    end,
  })
  local function choice(key, width, ids, prefix, field)
    local options = {}
    for _, id in ipairs(ids) do
      options[#options + 1] = { value = id, key = prefix .. id }
    end
    return bar:AddDropdown({
      key = key,
      width = width,
      options = options,
      get = function()
        return s[field]
      end,
      set = function(v)
        s[field] = v
        changed()
      end,
    })
  end
  areaDrop = choice("farmpage.areaLabel", 170, FP.AREAS, "farmpage.area.", "area")
  zoneDrop = bar:AddDropdown({
    key = "farmpage.zoneLabel",
    width = 220,
    options = zoneOptions,
    get = function()
      return s.zone or "all"
    end,
    set = function(v)
      s.zone = v ~= "all" and v or nil
      changed()
    end,
  })
  qualityDrop = choice("farmpage.qualityLabel", 200, FP.QUALITIES, "farmpage.quality.", "minQuality")
  knownBox = bar:AddToggle({
    key = "farmpage.known",
    tooltip = "farmpage.known",
    tooltipText = "farmpage.known.tip",
    get = function()
      return s.known
    end,
    set = function(on)
      s.known = on
      changed()
    end,
  })

  -- Rows: search, sort, toggle and reset; the tabs and the count line; the advanced filters. In the list of a
  -- creature only the button that clears the map marking is left.
  function toolbar:fgGridLayout(width)
    local gapX, gapY = gap.sm, gap.sm
    local function put(frame, x, y)
      frame:ClearAllPoints()
      frame:SetPoint("LEFT", toolbar, "TOPLEFT", x, -(y + TOOL_H / 2))
    end
    local y = 0
    if viewing then
      clearMap:SetWidth(clearMap:FullWidth())
      put(clearMap, 0, 0)
      toolbar:SetHeight(TOOL_H)
      return TOOL_H
    end
    filterButton:SetWidth(filterButton:FullWidth())
    resetButton:SetWidth(resetButton:FullWidth())
    local sortW = math.ceil(sortLabel:GetStringWidth()) + gap.xs + sortDrop:GetWidth()
    local tail = sortW + gapX + filterButton:GetWidth() + (resetButton:IsShown() and gapX + resetButton:GetWidth() or 0)
    local searchW = width - tail - gapX
    local x = 0
    if searchW >= SEARCH_MIN then
      searchBox:SetWidth(searchW)
      put(searchBox, 0, y)
      x = searchW + gapX
    else
      searchBox:SetWidth(width)
      put(searchBox, 0, y)
      y = y + TOOL_H + gapY
    end
    put(sortLabel, x, y)
    put(sortDrop, x + math.ceil(sortLabel:GetStringWidth()) + gap.xs, y)
    x = x + sortW + gapX
    put(filterButton, x, y)
    x = x + filterButton:GetWidth() + gapX
    if resetButton:IsShown() then
      put(resetButton, x, y)
    end
    y = y + TOOL_H + gapY

    -- Category tabs; the count line and the map button sit right-aligned on the last line when they fit.
    x = 0
    for _, pill in ipairs(pills) do
      pill:SetWidth(pill:FullWidth())
      if x > 0 and x + pill:GetWidth() > width then
        x, y = 0, y + TOOL_H + gapY
      end
      put(pill, x, y)
      x = x + pill:GetWidth() + gapX
    end
    local countW = count:IsShown() and math.ceil(count:GetStringWidth()) or 0
    clearMap:SetWidth(clearMap:FullWidth())
    local mapW = clearMap:IsShown() and clearMap:GetWidth() + gapX or 0
    if x + countW + mapW > width then
      y = y + TOOL_H + gapY
    end
    count:SetWidth(math.max(1, countW))
    count:ClearAllPoints()
    count:SetPoint("RIGHT", toolbar, "TOPRIGHT", 0, -(y + TOOL_H / 2))
    if clearMap:IsShown() then
      put(clearMap, width - countW - mapW, y)
    end
    y = y + TOOL_H

    if bar:IsShown() then
      y = y + gapY
      bar:ClearAllPoints()
      bar:SetPoint("TOPLEFT", toolbar, "TOPLEFT", 0, -y)
      bar:SetWidth(width)
      y = y + bar:fgGridLayout(width)
    end
    toolbar:SetHeight(y)
    return y
  end
  add("hunt", toolbar, { gap = gap.md })

  -- Creature view header -------------------------------------------------------------------------------------
  local mobHead = W.Text(content, { role = "ui", color = "accent2", wrap = true })
  add("hunt", mobHead, { gap = gap.xs })
  local mobBack = W.Button(content, {
    key = "farmpage.mob.back",
    width = 200,
    height = 26,
    onClick = function()
      s.mob = nil
      refresh()
    end,
  })
  mobBack.fgId = "farm-mob-back"
  add("hunt", mobBack, { height = 26, width = 200, gap = gap.md })

  -- Result list ------------------------------------------------------------------------------------------------
  local function bindItem(row)
    local info = ns.FarmSession.Lookup(row.id)
    local hex = info and ns.ItemInfo.qualityHex(info.quality)
    local best = row.best
    local sub = best.name and (best.name .. ", ") or ""
    sub = sub .. sourceLine(best)
    if row.more > 0 then
      local label = s.expanded[row.id] and L["farmpage.collapse"] or string.format(L["farmpage.more"], row.more)
      sub = sub .. "  " .. Theme.hexText("accent2", label)
    end
    return {
      icon = ns.LootCapture.ItemIcon(row.id),
      iconFrame = { edge = hex and ("#" .. hex) or nil },
      title = ns.ItemInfo.ColorName(row.name, info and info.quality),
      sub = sub,
      meta = meta(row.rate, row.perKill),
      chevron = true,
      badge = { text = L["farmpage.cat." .. row.category], color = "textSecondary" },
      actions = {
        huntAction(row.id, row.name),
        mapAction(function()
          return ns.FarmAreas.ShowItem(row.id)
        end),
      },
      tooltipSpec = { link = "item:" .. row.id, title = row.name },
    }
  end

  local function sourceActions(row)
    local source = row.source
    local list = { wayAction(source), huntAction(row.item, row.itemName) }
    if source.kind == "mob" then
      list[3] = mapAction(function()
        return ns.FarmAreas.ShowMob(source.id, row.item, source.rate)
      end)
    end
    return list
  end

  local function bindSource(row)
    local source = row.source
    return {
      title = source.name or kindLabel(source.kind),
      sub = sourceLine(source),
      meta = meta(source.rate, row.perKill),
      leftBar = "accentDim",
      chevron = source.kind == "mob" or source.kind == "vendor",
      actions = sourceActions(row),
    }
  end

  local function bindMob(row)
    local level = FP.LevelText(row.minLevel, row.maxLevel)
    local parts = { kindLabel("mob") }
    if level then
      parts[#parts + 1] = string.format(L["farmpage.level"], level)
    end
    local zone = zoneName(row.zones)
    if zone then
      parts[#parts + 1] = zone
    end
    return {
      title = row.name,
      sub = table.concat(parts, ", "),
      right = string.format(L["farmpage.mob.drops"], row.drops),
      chevron = true,
      actions = {
        mapAction(function()
          return ns.FarmAreas.ShowMob(row.id)
        end),
      },
    }
  end

  local function bindDrop(row)
    local info = ns.FarmSession.Lookup(row.id)
    return {
      icon = ns.LootCapture.ItemIcon(row.id),
      title = ns.ItemInfo.ColorName(row.name, info and info.quality),
      sub = L[row.kind == "vendor" and "farmpage.mob.sells" or "farmpage.mob.drop"],
      meta = meta(row.rate, row.perKill),
      actions = { huntAction(row.id, row.name) },
      tooltipSpec = { link = "item:" .. row.id, title = row.name },
    }
  end

  local listOpts = { gap = gap.lg }
  local list = K.NewList(content, {
    rowHeight = ROW_H,
    bind = function(row)
      if row.type == "item" then
        return bindItem(row)
      elseif row.type == "source" then
        return bindSource(row)
      elseif row.type == "mob" then
        return bindMob(row)
      end
      return bindDrop(row)
    end,
    onClick = function(row)
      if row.type == "item" then
        s.expanded[row.id] = not s.expanded[row.id] or nil
        refresh()
      elseif row.type == "mob" then
        api.OpenMob(row.id)
      elseif row.type == "source" and (row.source.kind == "mob" or row.source.kind == "vendor") then
        api.OpenMob(row.source.id)
      end
    end,
  })
  add("hunt", list, listOpts)
  local empty = W.EmptyState(content, { text = "farmpage.search.empty", icon = "search", compact = true })
  add("hunt", empty, { gap = gap.lg })

  -- Painting ------------------------------------------------------------------------------------------------------
  -- The tab of the chosen category carries the number of results.
  local function paintPills(found)
    for _, pill in ipairs(pills) do
      local on = pill.value == s.category
      pill:SetSelected(on)
      W.SetCount(pill.label, on and found or nil)
    end
  end

  -- The creature list hides the toolbar but for the button that clears a map marking.
  local function paintTools()
    local active = ns.FarmAreas.Active()
    clearMap:SetShown(active)
    if state.tab == "hunt" then
      toolbar:SetShown(not viewing or active)
    end
    for _, part in ipairs({ searchBox, sortLabel, sortDrop, filterButton, count }) do
      part:SetShown(not viewing)
    end
    for _, pill in ipairs(pills) do
      pill:SetShown(not viewing)
    end
    resetButton:SetShown(not viewing and activeCount() > 0)
    bar:SetShown(not viewing and s.advanced)
    W.SetCount(filterButton.label, advancedCount() > 0 and advancedCount() or nil)
    filterButton:SetSelected(s.advanced)
  end

  local function syncBoxes()
    if not minBox.edit:HasFocus() then
      minBox.edit:SetText(s.min and tostring(s.min) or "")
    end
    if not maxBox.edit:HasFocus() then
      maxBox.edit:SetText(s.max and tostring(s.max) or "")
    end
    minBox:SetAlpha(s.allLevels and 0.5 or 1)
    maxBox:SetAlpha(s.allLevels and 0.5 or 1)
  end

  local function syncZones(zones)
    for i = #zoneOptions, 2, -1 do
      zoneOptions[i] = nil
    end
    local named = {}
    if s.zone then
      zones[s.zone] = true
    end
    for id in pairs(zones) do
      named[#named + 1] = { id = id, name = ns.Waypoints.MapName(id) }
    end
    table.sort(named, function(a, b)
      if a.name ~= b.name then
        return a.name < b.name
      end
      return a.id < b.id
    end)
    for _, z in ipairs(named) do
      zoneOptions[#zoneOptions + 1] = { value = z.id, text = z.name }
    end
    zoneDrop.Refresh()
  end

  local function filter()
    local minLevel, maxLevel = levels()
    return {
      kind = s.kind,
      area = s.area,
      known = s.known,
      zone = s.zone,
      category = s.category,
      minQuality = s.minQuality,
      sort = s.sort,
      minLevel = minLevel,
      maxLevel = maxLevel,
    }
  end

  -- Everything the result depends on: the filters, the text and the state of the price data.
  local function signature(f)
    return table.concat({
      s.query,
      tostring(f.minLevel),
      tostring(f.maxLevel),
      f.kind,
      f.area,
      tostring(f.known),
      tostring(f.zone),
      f.category,
      f.minQuality,
      f.sort,
      ns.FarmPage.DataKey(),
    }, "\31")
  end

  -- Paints a search result: zone choices, the flat list (with the opened items) and the count.
  local function showResult(result)
    syncZones(result.zones)
    local rows = FP.Flatten(result.found, s.expanded)
    paintPills(#result.found)
    count:SetText(
      result.truncated and string.format(L["farmpage.count.cut"], #result.found, FP.MAX_ROWS)
        or string.format(L["farmpage.count"], #result.found)
    )
    list:SetShown(#rows > 0)
    listOpts.height = K.scaledHeight(ROW_H) * math.min(math.max(#rows, 1), ROWS)
    empty:SetShown(#result.found == 0)
    if #result.found == 0 then
      empty:SetTexts("farmpage.search.empty")
    end
    -- The rows are bound after the layout gave the list its height: only the rows that fit are built.
    view:Layout()
    list:SetData(rows)
  end

  local function showNoData()
    paintPills(nil)
    count:SetText("")
    list:SetShown(false)
    empty:SetShown(true)
    empty:SetTexts("farmpage.search.nodata")
    view:Layout()
  end

  -- Runs the search of key in steps of FP.PACE items, one step per frame, and paints it when done. A newer search
  -- or a result of the same key cancels it. The first step comes a frame later, so a tab that opens paints first.
  local function startSearch(key, f)
    jobCount = jobCount + 1
    local mine = { id = jobCount, key = key }
    job = mine
    local unknown = 0
    local memo = {}
    local function value(itemId)
      local entry = memo[itemId]
      if not entry then
        local unit, quality = ns.FarmPage.ItemValue(itemId)
        if quality == nil then
          unknown = unknown + 1
        end
        entry = { unit, quality }
        memo[itemId] = entry
      end
      return entry[1], entry[2]
    end
    local co = coroutine.create(function()
      if not D.Ensure() then
        return nil
      end
      return FP.Browse(D, s.query, f, function(itemId)
        return (value(itemId))
      end, itemName, {
        quality = function(itemId)
          return select(2, value(itemId))
        end,
        pace = coroutine.yield,
      })
    end)
    local function step()
      if job ~= mine then
        return
      end
      local ok, found, zones, truncated = coroutine.resume(co)
      if not ok then
        job = nil
        ns.Errors.record("farm-browse", found)
        return
      end
      if coroutine.status(co) ~= "dead" then
        C_Timer.After(0, step)
        return
      end
      job = nil
      if not found then
        cache = {}
        if state.tab == "hunt" and not s.mob then
          showNoData()
        end
        return
      end
      cache = { key = key, found = found, zones = zones, truncated = truncated }
      ns.FarmPage.NoteUnknown(unknown)
      if state.tab == "hunt" and not s.mob then
        showResult(cache)
      end
    end
    C_Timer.After(0, step)
  end

  function refresh()
    if not levelsSet then
      levelsSet = true
      setDefaults()
    end
    spots = {}
    local map, x, y = ns.Waypoints.PlayerPosition()
    here = map and { map = map, x = x, y = y } or nil
    syncBoxes()
    kindDrop.Refresh()
    areaDrop.Refresh()
    qualityDrop.Refresh()
    sortDrop.Refresh()
    allBox.Refresh()
    knownBox.Refresh()

    viewing = s.mob ~= nil
    paintTools()
    paintPills(cache.key and #cache.found or nil)
    mobHead:SetShown(viewing)
    mobBack:SetShown(viewing)
    if viewing then
      local rows = FP.MobDrops(D, s.mob, ns.FarmPage.UnitPrice, itemName)
      mobHead:SetText(string.format(L["farmpage.mob.heading"], D.MobName(s.mob) or tostring(s.mob), #rows))
      count:SetText("")
      list:SetShown(#rows > 0)
      listOpts.height = K.scaledHeight(ROW_H) * math.min(math.max(#rows, 1), ROWS)
      empty:SetShown(#rows == 0)
      empty:SetTexts("farmpage.mob.empty")
      view:Layout()
      list:SetData(rows)
      return
    end
    local f = filter()
    local key = signature(f)
    if cache.key == key then
      showResult(cache)
    elseif not (job and job.key == key) then
      count:SetText(L["farmpage.search.busy"])
      startSearch(key, f)
    end
    -- A search that is still running lays the page out when it is done; the rest of the page is laid out now.
    if job then
      view:Layout()
    end
  end

  ns.On("FG_FARM_AREAS_CHANGED", function()
    paintTools()
    view:Layout()
  end)

  -- The list of a creature (a click on a creature, a source row or a creature of the session).
  function api.OpenMob(mobId)
    s.mob = mobId
    ctx.select("hunt")
  end
  ctx.openMob = api.OpenMob

  -- Search text from a link or command.
  function api.SetQuery(text)
    s.query, s.mob = text or "", nil
    searchBox.edit:SetText(s.query)
  end

  api.refresh = refresh
  api.State = s
  api.List = list
  api.Count = count
  -- The last finished search (tests and the page share it, nothing else reads it).
  function api.Cache()
    return cache
  end
  api.Bar, api.Advanced = toolbar, bar
  api.Filters, api.Reset, api.Pills, api.Sort = filterButton, resetButton, pills, sortDrop
  api.ClearMap = clearMap
  return api
end
