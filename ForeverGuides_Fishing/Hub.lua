-- Fishing helper, the shell of the page "Fishing": the tab bar, a banner slot above the tab content and the route
-- fishing/<tab>/<params>. The page itself is registered by the main add-on (Modules/FishingLauncher.lua) and
-- hands the container over to Hub.Build through the hook (Hook.lua), so the entry exists while this add-on is off.
--
-- Tabs register with Hub.AddTab{ id, key, order, build(container, params), show(handle, params), height }:
--   build  runs once, when the tab is shown the first time, with the frame the tab owns. It may return a handle
--          { Layout(width, ctx) -> height } for a tab whose height follows its content; without one the tab gets
--          `height` (default 420 px).
--   show   runs on every visit with the handle and the route params behind the tab id.
-- The same id again replaces the tab (the later packages take over the temporary tabs of this file).
-- Hub.SetBanner(fn | nil) puts a strip above the content of every tab: fn(host, width) fills `host` and returns
-- its height (0 for nothing).
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local W, Theme = FG.W, FG.Theme

local Hub = {}
fish.Hub = Hub

-- The tab a route without a tab opens.
Hub.DEFAULT = "overview"
local STUB_H = 420

FG.AddLocale("enUS", {
  ["fish.hub.intro"] = "Overview shows your skill, session and goal. Fish and places tell you where fish bite, the journal and statistics evaluate your catches.",
  ["fish.hub.tab.overview"] = "Overview",
  ["fish.hub.tab.places"] = "Fish and places",
  ["fish.hub.tab.journal"] = "Catch journal",
  ["fish.hub.tab.stats"] = "Statistics",
  ["fish.hub.tab.contest"] = "Contest",
})
FG.AddLocale("deDE", {
  ["fish.hub.intro"] = "Die Übersicht zeigt Skill, Sitzung und Ziel. Fische & Plätze verraten, wo etwas beißt, Journal und Statistik werten deine Fänge aus.",
  ["fish.hub.tab.overview"] = "Übersicht",
  ["fish.hub.tab.places"] = "Fische & Plätze",
  ["fish.hub.tab.journal"] = "Fangjournal",
  ["fish.hub.tab.stats"] = "Statistik",
  ["fish.hub.tab.contest"] = "Wettbewerb",
})

-- Registry --------------------------------------------------------------------------------------------------------

local list, byId, seq = {}, {}, 0

local function byOrder(a, b)
  if a.order ~= b.order then
    return a.order < b.order
  end
  return a.seq < b.seq
end

function Hub.AddTab(def)
  assert(type(def) == "table" and type(def.id) == "string" and type(def.build) == "function", "tab needs id and build")
  local entry = byId[def.id]
  if not entry then
    seq = seq + 1
    entry = { id = def.id, seq = seq }
    byId[def.id] = entry
    list[#list + 1] = entry
  end
  entry.key = def.key or ("fish.hub.tab." .. def.id)
  entry.order = def.order or 1000
  entry.build, entry.show, entry.height = def.build, def.show, def.height
  table.sort(list, byOrder)
  return entry
end

-- The tabs in order (a copy of the list, the entries are the registered ones).
function Hub.Tabs()
  local out = {}
  for i, entry in ipairs(list) do
    out[i] = entry
  end
  return out
end

function Hub.Tab(id)
  return byId[id]
end

-- The tab and the params behind it for the params of a route. A route without a known tab returns nil as the tab:
-- the open one stays (the overview on the first visit).
function Hub.Route(params)
  local first = params and params[1]
  if first and byId[first] then
    local rest = {}
    for i = 2, #params do
      rest[#rest + 1] = params[i]
    end
    return first, rest
  end
  return nil, {}
end

-- Banner ----------------------------------------------------------------------------------------------------------

local bannerFn
local current

-- Lays the open page out again, for a state that changed outside of it.
function Hub.Refresh()
  if current and current.area:IsVisible() then
    current:Layout()
  end
end

-- The page view that was built last (nil before the first visit).
function Hub.View()
  return current
end

function Hub.SetBanner(fn)
  bannerFn = type(fn) == "function" and fn or nil
  Hub.Refresh()
end

-- Settings of the sounds and hints: the settings feature "alerts" when the main add-on has it, else the settings.
function Hub.OpenAlerts()
  local page = FG.SettingsPage
  if page and page.Select then
    page.Select("alerts")
  end
  FG.Main.Show("settings")
end

-- Build -----------------------------------------------------------------------------------------------------------

-- The page view for `container`. Returns the view the main window drives (Show(params), Layout).
function Hub.Build(container)
  local view = FG.NewPageView(container)
  current = view
  local stack = view.stack
  local hosts = {}
  local active
  -- The subtitle already says what the page is; the help starts closed (the "?" opens it, not remembered).
  local intro = FG.AddIntro(view, "fish.hub.intro")
  if intro.available then
    intro.collapsed = true
    intro:SetShown(false)
  end

  local defs = {}
  for _, tab in ipairs(Hub.Tabs()) do
    defs[#defs + 1] = { id = tab.id, key = tab.key }
  end
  local bar = W.Tabs(view.content, {
    tabs = defs,
    wrap = true,
    onSelect = function(id)
      -- Through the route, so back and the page link know the tab.
      FG.Router:navigate("fishing/" .. id)
    end,
  })
  bar.fgId = "fishing-tabs"
  stack:Add(bar, { gap = Theme.space.lg })

  local banner = CreateFrame("Frame", nil, view.content)
  banner.fgId = "fishing-banner"
  function banner:fgGridLayout(width)
    local h = 0
    if bannerFn then
      local ok, got = FG.Safe("fishing-banner", bannerFn, self, width)
      h = ok and tonumber(got) or 0
    end
    self:SetHeight(math.max(h, 1))
    self:SetShown(h > 0)
    -- A hidden item is skipped by the stack: it asks again through the shown frame of the next layout.
    return h > 0 and (h + Theme.space.lg) or 0
  end
  stack:Add(banner, { gap = 0, keepSpace = true })

  for _, tab in ipairs(Hub.Tabs()) do
    local host = CreateFrame("Frame", nil, view.content)
    host.fgId = "fishing-tab-" .. tab.id
    host.tab = tab
    host:Hide()
    function host:fgGridLayout(width, ctx)
      local h
      local handle = self.handle
      if handle and handle.Layout then
        local ok, got = FG.Safe("fishing-tab-layout:" .. tab.id, handle.Layout, width, ctx)
        h = ok and tonumber(got) or nil
      end
      h = h or tab.height or STUB_H
      self:SetHeight(h)
      return h
    end
    hosts[tab.id] = host
    stack:Add(host, { gap = 0 })
  end

  local function select(id, rest)
    local tab = byId[id] or byId[Hub.DEFAULT]
    if not tab then
      return
    end
    active = tab.id
    bar:SetSelected(active)
    for tabId, host in pairs(hosts) do
      host:SetShown(tabId == active)
    end
    local host = hosts[active]
    if not host.built then
      host.built = true
      local ok, handle = FG.Safe("fishing-tab-build:" .. tab.id, tab.build, host, rest)
      host.handle = ok and type(handle) == "table" and handle or nil
    end
    if tab.show then
      FG.Safe("fishing-tab-show:" .. tab.id, tab.show, host.handle, rest)
    end
    view:Layout()
  end

  -- The tab of a route: a bare route keeps the one that is open, the first visit starts on the overview.
  function view:Show(params)
    local id, rest = Hub.Route(params)
    select(id or active or Hub.DEFAULT, rest)
  end

  function view:Tab()
    return active
  end

  function view:Host(id)
    return hosts[id]
  end

  -- Esc and the back key: the open tab steps back first (a narrow detail, a search).
  function view:HandleBack()
    local host = active and hosts[active]
    local handle = host and host.handle
    return handle and handle.HandleBack and handle.HandleBack() or false
  end

  -- Page link: the open tab.
  function view:ShareState()
    return active and { active } or {}
  end

  FG.On("FG_LOCALE_CHANGED", function()
    Hub.Refresh()
  end)
  return view
end
