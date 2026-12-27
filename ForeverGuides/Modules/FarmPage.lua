-- Page "Farm" (/fg farm): two modes. "Session" shows the running farm session (time, kills, gold, item value, per
-- hour), the table of looted items, the creatures killed and the history of finished sessions. "Hunt" picks the
-- hunted item: it searches items and creatures with level, kind, rate and zone filters and lists every source of an
-- item. The tabs are built by Modules/FarmPageSession.lua, Modules/FarmPageHunt.lua (hunt bar, zones, history) and
-- Modules/FarmPageSearch.lua (the picker of the Hunt tab), the rules are in Modules/FarmPageLogic.lua.
--
-- Routes: farm/session, farm/hunt, farm/hunt/<text>. farm/search[/<text>] stays an alias of the Hunt tab for shared
-- links. The message FG_FARM_OVERVIEW (a click on the window of the session, /fg farm overview) opens the page on the
-- tab named by its second argument.
local _, ns = ...
local W, L, Theme, K = ns.W, ns.L, ns.Theme, ns.PageKit

local P = {}
ns.FarmPage = P

ns.AddLocale("enUS", {
  ["page.farm"] = "Farm",
  ["farmpage.intro"] = "Session counts what a farming trip brings in. Hunt looks for one item and shows where it drops.",
  ["farmpage.tab.session"] = "Session",
  ["farmpage.tab.hunt"] = "Hunt",
  ["farmpage.subtitle.session"] = "Session counts what a farming trip brings in.",
  ["farmpage.subtitle.hunt"] = "Pick an item and farm it on purpose.",
})
ns.AddLocale("deDE", {
  ["page.farm"] = "Farmen",
  ["farmpage.intro"] = "Die Sitzung zählt, was ein Farm-Ausflug einbringt. Die Jagd sucht einen Gegenstand und zeigt, wo er herkommt.",
  ["farmpage.tab.session"] = "Sitzung",
  ["farmpage.tab.hunt"] = "Jagd",
  ["farmpage.subtitle.session"] = "Die Sitzung zählt, was ein Farm-Ausflug einbringt.",
  ["farmpage.subtitle.hunt"] = "Such dir ein Item aus und farm gezielt danach.",
})

local TABS = { "session", "hunt" }
-- "search" is the old name of the Hunt tab, still used by shared links and older callers.
local TAB_NAMES = { session = "session", hunt = "hunt", search = "hunt" }

-- The tab a name stands for, nil for an unknown name.
function P.Tab(name)
  return TAB_NAMES[name]
end

-- The whole price chain of the session: client item data, auction price source, vendor price. Returns the copper
-- of one piece (nil without a price) and the quality; both are nil until the client knows the item.
function P.ItemValue(itemId)
  local info = ns.FarmSession.Lookup(itemId)
  if not info then
    return nil
  end
  local price = ns.FarmSessionLogic.UnitValue(ns.FarmSessionLogic.Mode(ns.db.settings), info)
  return price > 0 and price or nil, info.quality
end

function P.UnitPrice(itemId)
  return (P.ItemValue(itemId))
end

-- What a cached search depends on besides its filters: the version of the price and item data (bumped when the
-- client or the price source delivers news) and the value mode.
local dataVersion, unknownItems = 0, 0
function P.DataKey()
  return dataVersion .. ":" .. ns.FarmSessionLogic.Mode(ns.db.settings)
end

-- The last search met n items the client does not know yet: its next delivery of item data is worth a new search.
function P.NoteUnknown(n)
  unknownItems = n
end

-- Opens the page on a tab ("session" or "hunt"), optionally with a search text for the Hunt tab.
function P.Open(tab, text)
  tab = P.Tab(tab) or "session"
  local route = "farm/" .. tab
  if tab == "hunt" and text and text ~= "" then
    route = route .. "/" .. text
  end
  ns.Main.Show(route)
end

-- The route follows the tab: "farm/hunt" instead of "farm/session" in the breadcrumb, a text of the route stays.
local function syncRoute(tab)
  local current = ns.Router.current
  if not current then
    return
  end
  local id, params = ns.RouterClass.parse(current)
  if id == "farm" and (P.Tab(params[1]) or "session") ~= tab then
    ns.Router:retarget("farm/" .. tab)
  end
end

local function build(container)
  local view = ns.NewPageView(container)
  local state = { tab = "session" }
  view.subtitleKey = "farmpage.subtitle.session"
  local groups = { session = {}, hunt = {} }
  local tabs

  ns.AddIntro(view, "farmpage.intro")

  local function paintTabs()
    for name, items in pairs(groups) do
      for _, item in ipairs(items) do
        item:SetShown(name == state.tab)
      end
    end
  end
  local function show(id)
    local switched = state.tab ~= id
    state.tab = id
    view.subtitleKey = "farmpage.subtitle." .. id
    ns.Emit("FG_HELPSTRIP_CHANGED", view)
    paintTabs()
    if view.refresh then
      view.refresh()
    end
    -- Another tab starts at the top; a repaint of the same tab keeps the position.
    if switched then
      view.area:ScrollTo(0)
    end
    syncRoute(id)
  end
  local tabList = {}
  for _, id in ipairs(TABS) do
    tabList[#tabList + 1] = { id = id, key = "farmpage.tab." .. id }
  end
  tabs = W.Tabs(view.content, { tabs = tabList, onSelect = show })
  tabs.fgId = "farm-tabs"
  K.Anchor("FG.Farm.Tabs", tabs)
  view.stack:Add(tabs, { height = 28, gap = Theme.space.lg })

  local ctx = {
    view = view,
    state = state,
    select = function(id)
      tabs:Select(id)
    end,
    add = function(group, item, opts)
      groups[group][#groups[group] + 1] = item
      view.stack:Add(item, opts)
      return item
    end,
  }
  local session = ns.FarmPageSession.Build(ctx)
  -- The Hunt tab top down: card and zones, the search as the picker, the history.
  local hunt = ns.FarmPageHunt.Build(ctx)
  local search = ns.FarmPageSearch.Build(ctx)
  hunt.AddHistory()
  view.session, view.search, view.hunt = session, search, hunt
  paintTabs()

  function view.refresh()
    if state.tab == "session" then
      session.refresh()
    else
      -- The search lays the page out.
      hunt.refresh()
      search.refresh()
    end
  end

  -- Page link: the tab (farm/session, farm/hunt).
  function view:ShareState()
    return { state.tab }
  end

  -- params[1] = tab, params[2] = search text.
  function view:Show(params)
    local tab = P.Tab(params and params[1]) or state.tab
    if tab == "hunt" and params and params[2] then
      search.SetQuery(table.concat(params, " ", 2))
    end
    tabs:Select(tab)
  end

  ns.On("FG_FARM_CHANGED", function()
    if container:IsVisible() then
      view.refresh()
    end
  end)
  ns.On("FG_FARM_TICK", function()
    if not container:IsVisible() then
      return
    end
    if state.tab == "session" then
      session.refresh()
    else
      -- Only the status card changes with time: the zone list, the history and the search stay as they are.
      hunt.tick()
    end
  end)
  -- A goal reached repaints the card (the same refresh as every change).
  ns.On("FG_FARM_GOAL", function()
    if container:IsVisible() then
      view.refresh()
    end
  end)
  -- Item names and prices arrive late from the client.
  ns.On("GET_ITEM_INFO_RECEIVED", function()
    ns.Debounce("farm-page-items", 1, function()
      -- A search that met unknown items is run again with what the client knows now.
      if unknownItems > 0 then
        dataVersion = dataVersion + 1
      end
      if container:IsVisible() then
        view.refresh()
      end
    end)
  end)
  return view
end

ns.On("FG_FARM_OVERVIEW", function(_, _, tab)
  P.Open(tab)
end)
ns.On("FG_PRICES_UPDATED", function()
  dataVersion = dataVersion + 1
end)

ns.RegisterPage({
  id = "farm",
  order = 445,
  group = "professions",
  title = "page.farm",
  icon = ns.ICONS.farm,
  aliases = { "farmen", "farm", "session", "sitzung" },
  crumbLabel = function(param)
    local key = "farmpage.tab." .. tostring(P.Tab(param) or param)
    return L[key] ~= key and L[key] or param
  end,
  build = build,
})
