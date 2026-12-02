-- Entry of the optional sub-addon ForeverGuides_Fishing (the fishing helper) in the main add-on: the page
-- "Fishing" (always in the menu, an enable card while the helper is off), the keys in the key bindings window,
-- "/fg angeln" and its words. The sub-addon registers its handlers here after it joined (hook version 1), so the
-- main add-on never calls into a folder that is missing, off or outdated. While the helper is off the cast key
-- only says where to switch it on and changes nothing else.
local _, ns = ...
local L, W = ns.L, ns.W

local FL = { version = 1 }
ns.FishingLauncher = FL

local ID = "fishing"

ns.AddLocale("enUS", {
  ["page.fishing"] = "Fishing",
  ["page.fishing.sub"] = "Catches, places, statistics and contests",
  ["binding.fishing"] = "Fishing helper: cast and reel in",
  ["binding.fishingPage"] = "Fishing page: open",
  ["binding.fishingTracker"] = "Fishing tracker: show or hide",
  ["fishing.launch.off"] = "The fishing helper is off. Switch it on under Settings > Fishing.",
  ["fishing.launch.usage"] = "/fg fishing [overview|places|journal|stats|contest|status]",
  ["fishing.page.off.title"] = "The fishing helper is off",
  ["fishing.page.off.text"] = "Switch it on to keep a journal of your catches and to see where the fish bite. It stays off until you decide.",
  ["fishing.page.off.p1"] = "Your catches by fish and place, with their value",
  ["fishing.page.off.p2"] = "Fish and places of every zone, with the chance per cast",
  ["fishing.page.off.p3"] = "Sessions with catches per hour and goals",
  ["fishing.page.off.p4"] = "Contests with your group",
  ["fishing.page.off.enable"] = "Switch on",
})
ns.AddLocale("deDE", {
  ["page.fishing"] = "Angeln",
  ["page.fishing.sub"] = "Fänge, Plätze, Statistik und Wettbewerb",
  ["binding.fishing"] = "Angelhilfe: Auswerfen und Einholen",
  ["binding.fishingPage"] = "Angelseite öffnen",
  ["binding.fishingTracker"] = "Angel-Tracker zeigen oder verstecken",
  ["fishing.launch.off"] = "Die Angelhilfe ist aus. Schalte sie unter Einstellungen > Angeln ein.",
  ["fishing.launch.usage"] = "/fg angeln [übersicht|plätze|journal|statistik|wettbewerb|status]",
  ["fishing.page.off.title"] = "Die Angelhilfe ist aus",
  ["fishing.page.off.text"] = "Schalte sie ein, um deine Fänge im Journal festzuhalten und zu sehen, wo die Fische beißen. Sie bleibt aus, bis du es entscheidest.",
  ["fishing.page.off.p1"] = "Deine Fänge nach Fisch und Ort, mit ihrem Wert",
  ["fishing.page.off.p2"] = "Fische und Plätze jeder Zone, mit der Chance pro Wurf",
  ["fishing.page.off.p3"] = "Sitzungen mit Fängen pro Stunde und Ziele",
  ["fishing.page.off.p4"] = "Wettbewerbe mit deiner Gruppe",
  ["fishing.page.off.enable"] = "Einschalten",
})

local handlers

-- handlers.StatusText(diagnosis) returns the status lines as one text (with diagnosis the line of the spell
-- search too). False for anything else.
function FL.Register(api)
  if type(api) ~= "table" or type(api.StatusText) ~= "function" then
    return false
  end
  handlers = api
  ns.Emit("FG_FISHING_HUB_READY")
  return true
end

-- What the sub-addon registered, nil while it does not run.
function FL.Api()
  return handlers
end

-- True while the sub-addon is switched on, loaded and registered.
function FL.Active()
  return handlers ~= nil and ns.SubAddons.State(ID) == "active"
end

local function ensure()
  if not handlers and ns.SubAddons.Enabled(ID) then
    ns.SubAddons.Ensure(ID)
  end
end

-- Says why the helper does not run. With showSwitch the Addons tab opens where it is switched on.
-- Returns "off", "outdated" or the State of the sub-addon ("waiting", "failed", "missing", ...).
local function explain(showSwitch)
  local state = ns.SubAddons.State(ID)
  if state == "pending-off" then
    state = "off"
  end
  if state == "off" then
    ns.Notify.chat(L["fishing.launch.off"])
    if showSwitch then
      ns.SettingsPage.Select("fishing", "fishing.enable")
      ns.Main.Show("settings")
    end
  elseif state == "active" then
    -- Loaded without a registered handler: the hook version differs.
    ns.Notify.chat(L["addons.state.outdated"])
    return "outdated"
  else
    ns.Notify.chat((ns.AddonSettings.StatusText(ID)))
  end
  return state
end

-- Prints the status lines in chat (never as a toast, "feedback off" must not silence it). Returns "status"
-- or what keeps the helper from running.
function FL.Status()
  ensure()
  if FL.Active() then
    -- One call, one chat line: the lines of the status come as one text.
    ns.Notify.chat(handlers.StatusText(true))
    return "status"
  end
  return explain(false)
end

-- Opens the settings on the tab with the card of the helper. Returns "open" or what keeps it from running.
function FL.Open()
  ensure()
  if FL.Active() then
    if type(handlers.Show) == "function" then
      handlers.Show()
    end
    return "open"
  end
  return explain(true)
end

-- The key while the helper has no binding in place (something blocks fishing, the option is off, the
-- helper is off): it names the reason in chat and does nothing else.
-- The same hint again within this many seconds stays out of the chat: a held or repeated key must not flood it.
FL.KEY_REPEAT = 5
local lastKeyText, lastKeyAt

function FL.Key()
  ensure()
  if FL.Active() and type(handlers.KeyText) == "function" then
    local text = handlers.KeyText()
    local now = type(GetTime) == "function" and GetTime() or 0
    if type(text) == "string" and text ~= "" and not (text == lastKeyText and lastKeyAt and now - lastKeyAt < FL.KEY_REPEAT) then
      lastKeyText, lastKeyAt = text, now
      ns.Notify.chat(text)
    end
    return "status"
  end
  return FL.Status()
end

-- Opens a tab of the page "Fishing" (route fishing/<path>). The page is always there: with the helper off it shows
-- the enable card, and the chat names the reason as well. Returns "page" or what keeps the helper from running.
function FL.OpenTab(path)
  ensure()
  local result = FL.Active() and "page" or explain(false)
  ns.Main.Show("fishing/" .. tostring(path or "overview"))
  return result
end

-- Opens the catch journal tab. Returns "journal" or what keeps the helper from running.
function FL.Journal()
  local result = FL.OpenTab("journal")
  return result == "page" and "journal" or result
end

-- The words of "/fg angeln": a tab of the page, "status" for the chat line and "settings" for the card, in both
-- languages.
FL.WORDS = {
  status = "status",
  zustand = "status",
  settings = "settings",
  einstellungen = "settings",
  overview = "overview",
  ["übersicht"] = "overview",
  uebersicht = "overview",
  places = "places",
  ["plätze"] = "places",
  plaetze = "places",
  fischsuche = "places",
  journal = "journal",
  fangjournal = "journal",
  faenge = "journal",
  ["fänge"] = "journal",
  stats = "stats",
  statistics = "stats",
  statistik = "stats",
  contest = "contest",
  wettbewerb = "contest",
}

-- Runs a word. Returns what the action returned, or nil for a word that is none of them (the caller names the
-- usage). No word opens the overview.
function FL.Command(word)
  word = tostring(word or ""):lower():match("^%s*(%S*)") or ""
  if word == "" then
    return FL.OpenTab("overview")
  end
  local action = FL.WORDS[word]
  if action == "status" then
    return FL.Status()
  elseif action == "settings" then
    return FL.Open()
  elseif action == "journal" then
    return FL.Journal()
  elseif action then
    return FL.OpenTab(action)
  end
  return nil
end

-- The page ----------------------------------------------------------------------------------------------------

-- The tracker key: the helper's tracker toggles when there is one, else nothing happens (no message).
function FL.Tracker()
  ensure()
  local tracker = FL.Active() and handlers.Tracker
  if type(tracker) == "table" and type(tracker.Toggle) == "function" then
    tracker.Toggle()
  end
end

-- The card of a helper that is off: what it does and the way to the switch.
local function buildOffView(container)
  local view = ns.NewPageView(container)
  ns.AddHeading(view, "fishing.page.off.title")
  ns.AddParagraph(view, "fishing.page.off.text", { color = "textSecondary" })
  for i = 1, 4 do
    local line = W.Text(view.content, { role = "ui", color = "text", wrap = true })
    line:SetText("- " .. L["fishing.page.off.p" .. i])
    view.stack:Add(line, { gap = ns.Theme.space.xs, indent = ns.Theme.space.sm })
  end
  local enable = W.Button(view.content, {
    key = "fishing.page.off.enable",
    width = 160,
    opens = true,
    onClick = function()
      ns.SettingsPage.Select("fishing", "fishing.enable")
      ns.Main.Show("settings")
    end,
  })
  enable.fgId = "fishing-enable"
  view.stack:Add(enable, { height = 26, width = 160, gap = ns.Theme.space.lg })
  return view
end

local function build(container)
  local page = ns.buildingPage
  local off = buildOffView(container)
  local hubFrame = CreateFrame("Frame", nil, container)
  hubFrame:SetAllPoints()
  hubFrame:Hide()
  local view = { area = off.area }
  local hub, shown, lastParams

  -- The helper decides on every visit: it may have been switched on while the page was built.
  function view:Show(params)
    lastParams = params
    ensure()
    if not hub and FL.Active() and type(handlers.BuildHub) == "function" then
      local before = ns.buildingPage
      ns.buildingPage = page
      local ok, built = ns.Safe("fishing-hub-build", handlers.BuildHub, hubFrame)
      ns.buildingPage = before
      hub = ok and built or nil
    end
    shown = hub or off
    off.area:SetShown(shown == off)
    hubFrame:SetShown(shown == hub)
    view.area, view.introKey, view.introStrip = shown.area, shown.introKey, shown.introStrip
    if shown == hub then
      hub:Show(params)
    else
      off:Layout()
    end
  end

  function view:Layout(...)
    if shown and shown.Layout then
      shown:Layout(...)
    end
  end

  function view:ShareState()
    return shown == hub and hub:ShareState() or {}
  end

  local function follow()
    if container:IsVisible() then
      view:Show(lastParams)
    end
  end
  ns.On("FG_SUBADDON_CHANGED", function(_, id)
    if id == ID then
      follow()
    end
  end)
  ns.On("FG_FISHING_HUB_READY", follow)
  return view
end

ns.RegisterPage({
  id = ID,
  order = 445,
  group = "professions",
  title = "page.fishing",
  subtitle = "page.fishing.sub",
  icon = ns.ICONS.fishing,
  -- The first param is the tab; its name lives in the sub-addon, the raw id stays while that is off.
  crumbLabel = function(param, index)
    local key = "fish.hub.tab." .. tostring(param)
    return index == 1 and L[key] ~= key and L[key] or param
  end,
  aliases = {
    "angeln",
    "fishing",
    "angelplätze",
    "angelplaetze",
    "fischsuche",
    "wettbewerb",
    "contest",
    "angelstatistik",
    "fang",
    "fänge",
    "faenge",
    "fangjournal",
    "fischen",
    "catches",
  },
  build = build,
})
ns.Commands.PAGE_AREA.fishing = "professions"

-- Key binding, appended to the list of Modules/KeyBindings.lua (Bindings.xml calls it). The helper puts its
-- own override binding over the key while fishing is possible, so this runs only when it does not.
ns.KeyBindings.list[#ns.KeyBindings.list + 1] =
  { name = "FOREVERGUIDES_FISHING_CAST", label = "binding.fishing", fn = "Fishing" }
ns.KeyBindings.Fishing = function()
  ns.Safe("binding:Fishing", FL.Key)
end

-- The page and the tracker: the page opens even while the helper is off (the enable card), the tracker key does
-- nothing there.
ns.KeyBindings.list[#ns.KeyBindings.list + 1] =
  { name = "FOREVERGUIDES_FISHING_PAGE", label = "binding.fishingPage", fn = "FishingPage" }
ns.KeyBindings.list[#ns.KeyBindings.list + 1] =
  { name = "FOREVERGUIDES_FISHING_TRACKER", label = "binding.fishingTracker", fn = "FishingTracker" }
ns.KeyBindings.FishingPage = function()
  ns.Safe("binding:FishingPage", ns.Main.Show, "fishing")
end
ns.KeyBindings.FishingTracker = function()
  ns.Safe("binding:FishingTracker", FL.Tracker)
end
