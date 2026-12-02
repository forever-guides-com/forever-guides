-- Search side of the group finder panel: reads the categories and activities the game offers and starts a search
-- with the choice of the panel (Modules/LfgFilterPanel.lua). The result list is Blizzard's own, the filter hook
-- (Modules/LfgBrowseFilter.lua) works on it as for every other search.
--
-- C_LFGList.Search(categoryID, 0, 0, languages, false, nil, activityIDs): filter, preferred filters, language, cross
-- faction and advanced filter as Blizzard's own search sends them (LFGBrowse_DoSearch). An empty activity list
-- returns nothing, so an empty choice means every activity of the category; "None" is its own state (no search).
-- The languages are a set of client codes, nil while only the player's own language is searched (the client adds
-- that one itself). The call needs a real click, so S.Run is only called from the click of the panel's button,
-- never from a timer or an event. One search returns at most 100 results, whatever the choice.
--
-- The answer is asynchronous: busy until LFG_LIST_SEARCH_RESULTS_RECEIVED or LFG_LIST_SEARCH_FAILED, or until the
-- time limit. There is no check before the call. A refusal by the client shows as ADDON_ACTION_BLOCKED naming the
-- function, the search then ends with the note "blocked". Blizzard's frame lists the result through the same
-- events by itself; nothing of Blizzard's is written here.
--
-- The list of the results is the panel's own (Modules/LfgResults.lua). Blizzard's browse tab is never switched to
-- from here: its OnShow refreshes the dropdowns that LFGBrowse_DoSearch reads before the protected Search, and a
-- secure-call wrapper does not make that code secure again.
local addonName, ns = ...
local Guard, LB = ns.AutoGuard, ns.LfgBrowseFilterLogic

ns.AddLocale("enUS", {
  ["lfgp.lang.deDE"] = "German",
  ["lfgp.lang.enUS"] = "English",
  ["lfgp.lang.esES"] = "Spanish (Spain)",
  ["lfgp.lang.esMX"] = "Spanish (Latin America)",
  ["lfgp.lang.frFR"] = "French",
  ["lfgp.lang.itIT"] = "Italian",
  ["lfgp.lang.koKR"] = "Korean",
  ["lfgp.lang.ptBR"] = "Portuguese",
  ["lfgp.lang.ruRU"] = "Russian",
  ["lfgp.lang.zhCN"] = "Chinese (Simplified)",
  ["lfgp.lang.zhTW"] = "Chinese (Traditional)",
})
ns.AddLocale("deDE", {
  ["lfgp.lang.deDE"] = "Deutsch",
  ["lfgp.lang.enUS"] = "Englisch",
  ["lfgp.lang.esES"] = "Spanisch (Spanien)",
  ["lfgp.lang.esMX"] = "Spanisch (Lateinamerika)",
  ["lfgp.lang.frFR"] = "Französisch",
  ["lfgp.lang.itIT"] = "Italienisch",
  ["lfgp.lang.koKR"] = "Koreanisch",
  ["lfgp.lang.ptBR"] = "Portugiesisch",
  ["lfgp.lang.ruRU"] = "Russisch",
  ["lfgp.lang.zhCN"] = "Chinesisch (vereinfacht)",
  ["lfgp.lang.zhTW"] = "Chinesisch (traditionell)",
})

local S = {}
ns.LfgBrowseSearch = S

S.TIMEOUT = 15

local busy, note, generation = false, nil, 0
-- Activity ids (set) of the last search when our panel started it, nil when the game's own search button did.
local searched = nil

local function api()
  local list = rawget(_G, "C_LFGList")
  return type(list) == "table" and list or nil
end

local function call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, value = pcall(fn, ...)
  return ok and value or nil
end

local function whole(value)
  value = Guard.Safe(value)
  return type(value) == "number" and value == value and value or nil
end

local function label(value)
  value = Guard.Safe(value)
  return type(value) == "string" and value ~= "" and value or nil
end

-- Language codes ----------------------------------------------------------------------------------------------------

-- The codes of a game answer, whether it is a list of codes or a set keyed by code. Sorted, so the order is stable.
local function codes(value)
  value = Guard.Safe(value)
  local out = {}
  if type(value) ~= "table" then
    return out
  end
  for _, code in ipairs(value) do
    code = label(code)
    if code then
      out[#out + 1] = code
    end
  end
  local keyed = {}
  for key, flag in pairs(value) do
    if type(key) == "string" and Guard.Safe(flag) == true then
      keyed[#keyed + 1] = key
    end
  end
  table.sort(keyed)
  for _, code in ipairs(keyed) do
    out[#out + 1] = code
  end
  return out
end

-- The game's own text for a code where one exists: Blizzard names Spanish and Chinese alike in the group finder
-- texts, those four use their locale texts.
local NAME_GLOBALS =
  { esES = "ESES", esMX = "ESMX", zhCN = "LOCALE_DISPLAY_NAME_ZHCN", zhTW = "LOCALE_DISPLAY_NAME_ZHTW" }

-- Display name of a language code: Blizzard's text in the player's language, else ours, else the code itself.
function S.LanguageName(code)
  local text = label(rawget(_G, NAME_GLOBALS[code] or ("LFG_LIST_LANGUAGE_" .. code:upper())))
  if text then
    return text
  end
  local key = "lfgp.lang." .. code
  local own = ns.L[key]
  return own ~= key and own or code
end

-- Entries { code, name, locked } of the languages the client offers for a search, the player's own language
-- (the client's default filter, always searched) locked. Empty when the client offers none.
function S.Languages()
  local list = api()
  if not list then
    return {}
  end
  local own = {}
  for _, code in ipairs(codes(call(list.GetDefaultLanguageSearchFilter))) do
    own[code] = true
  end
  return LB.LanguageEntries(codes(call(list.GetAvailableLanguageSearchFilter)), own, S.LanguageName)
end

-- The ids the game offers for a category, whatever the level filter of Blizzard's own dropdown says.
local function activityIDs(list, categoryID)
  local out = {}
  local ids = Guard.Safe(call(list.GetAvailableActivities, categoryID))
  for _, id in ipairs(type(ids) == "table" and ids or {}) do
    id = whole(id)
    if id then
      out[#out + 1] = id
    end
  end
  return out
end

-- Entries { id, name, min, max } of a category in display order. An activity without an info table stays in
-- the list (name nil, no range), so the player can still pick it.
function S.Activities(categoryID)
  local list = api()
  local out = {}
  if not list then
    return out
  end
  for _, id in ipairs(activityIDs(list, categoryID)) do
    local info = Guard.Safe(call(list.GetActivityInfoTable, id))
    local entry = { id = id }
    if type(info) == "table" then
      entry.name = label(info.fullName) or label(info.shortName)
      entry.min, entry.max = whole(info.minLevelSuggestion) or 0, whole(info.maxLevelSuggestion) or 0
    end
    out[#out + 1] = entry
  end
  return LB.SortActivities(out)
end

-- { categories = { { id, name, total, ranged } }, activities = { [categoryID] = entries } } for the categories
-- that have activities. The chosen category comes from LB.ResolveCategory.
function S.Snapshot()
  local snapshot = { categories = {}, activities = {} }
  local list = api()
  if not list then
    return snapshot
  end
  local ids = Guard.Safe(call(list.GetAvailableCategories))
  for _, id in ipairs(type(ids) == "table" and ids or {}) do
    id = whole(id)
    local entries = id and S.Activities(id)
    if entries and #entries > 0 then
      local ranged = 0
      for _, entry in ipairs(entries) do
        if (entry.min or 0) > 0 or (entry.max or 0) > 0 then
          ranged = ranged + 1
        end
      end
      local info = Guard.Safe(call(list.GetLfgCategoryInfo, id))
      local name = type(info) == "table" and label(info.name) or tostring(id)
      snapshot.categories[#snapshot.categories + 1] = { id = id, name = name, total = #entries, ranged = ranged }
      snapshot.activities[id] = entries
    end
  end
  return snapshot
end

function S.Busy()
  return busy
end

-- nil, "failed" (no answer, an error or nothing to search) or "blocked" (the client refused the call).
function S.Note()
  return note
end

local function changed()
  ns.Emit("FG_LFG_SEARCH_CHANGED")
end

local function finish(result)
  busy = false
  generation = generation + 1
  note = result
  changed()
end

-- Starts a search for a category with the chosen activities (a set of ids; none = the player chose "None", which
-- searches nothing and sets no note) and the chosen extra languages (a set of codes). Only from a click.
function S.Run(categoryID, chosen, none, languages)
  if busy or none == true then
    return false
  end
  local list = api()
  -- No category (0) is not a failed search: the panel disables its button and says so.
  if type(categoryID) ~= "number" or categoryID <= 0 then
    return false
  end
  if not list or type(list.Search) ~= "function" then
    note = "failed"
    changed()
    return false
  end
  local ids = LB.SearchIDs(chosen, activityIDs(list, categoryID))
  if #ids == 0 then
    note = "failed"
    changed()
    return false
  end
  local languageFilter = LB.LanguageSearch(S.Languages(), languages)
  busy, note = true, nil
  generation = generation + 1
  local mine = generation
  searched = {}
  for _, id in ipairs(ids) do
    searched[id] = true
  end
  -- Busy before the call: a refusal raises its event inside the call and must find the search running.
  -- The game's function is called from a Lua closure, not handed to pcall: a protected function reached through
  -- pcall is refused as UNKNOWN() in this client, the same call from a plain statement is not.
  local ok, err = pcall(function()
    list.Search(categoryID, 0, 0, languageFilter, false, nil, ids)
  end)
  if not ok then
    ns.Log.warn("lfg search: %s", tostring(err))
    finish("failed")
    return false
  end
  if busy and generation == mine then
    -- Cleared only after the call went through: a refused search must leave the old list standing. Same tick,
    -- so no row with a dead result id can be hovered in between.
    local filter = ns.LfgBrowseFilter
    if filter then
      ns.Safe("lfg-browse-clear", filter.Clear)
    end
    local timer = rawget(_G, "C_Timer")
    if type(timer) == "table" and type(timer.After) == "function" then
      pcall(timer.After, S.TIMEOUT, function()
        if busy and generation == mine then
          finish("failed")
        end
      end)
    end
    changed()
  end
  return true
end

ns.On("LFG_LIST_SEARCH_RESULTS_RECEIVED", function()
  -- Any answer, also one of the game's own search, ends an old "failed" note.
  if busy then
    finish(nil)
  elseif note ~= nil then
    note = nil
    changed()
  end
end)

ns.On("LFG_LIST_SEARCH_FAILED", function()
  if busy then
    finish("failed")
  end
end)

-- The client names the add-on and the function it refused.
ns.On("ADDON_ACTION_BLOCKED", function(_, blockedAddon, func)
  -- A protected call reached through the engine's own wrappers is reported as UNKNOWN(), so that counts too.
  local name = tostring(func)
  if busy and blockedAddon == addonName and (name:find("Search", 1, true) or name:find("UNKNOWN", 1, true)) then
    finish("blocked")
  end
end)

-- Row colours -------------------------------------------------------------------------------------------------------
-- The game greys every row whose activities are not selected in ITS activity dropdown. Our search uses the panel's
-- own activities, so after the game's row update the colours are recomputed against the ids we searched. Nothing
-- is written into the game's frames or dropdown (that taints the search): only post hooks and widget calls on the
-- row's own regions. The game calls LFGBrowseSearchEntry_Update through the global name (row init and the result
-- event), so one hooksecurefunc on the global covers every row, no matter when the row frame was created.

-- The seam for later per-row decisions (panel filters): what a row of the last search of the panel is.
-- matches = has an activity we searched; dim is reserved and always false.
function S.RowState(info)
  local state = { matches = false, dim = false }
  local ids = type(info) == "table" and Guard.Safe(info.activityIDs)
  if type(ids) ~= "table" or not searched then
    return state
  end
  for _, id in ipairs(ids) do
    id = whole(id)
    if id and searched[id] then
      state.matches = true
      break
    end
  end
  return state
end

local function paint(region, color)
  if type(region) == "table" and type(region.SetTextColor) == "function" and type(color) == "table" then
    region:SetTextColor(color.r or 1, color.g or 1, color.b or 1)
  end
end

local function recolor(row)
  local list = api()
  if not searched or type(row) ~= "table" or row.isDelisted == true or not list then
    return
  end
  local info = type(list.GetSearchResultInfo) == "function" and Guard.Safe(list.GetSearchResultInfo(row.resultID))
  if type(info) ~= "table" then
    return
  end
  local state = S.RowState(info)
  local gray = rawget(_G, "GRAY_FONT_COLOR")
  local nameColor = rawget(_G, "NORMAL_FONT_COLOR")
  local leader = type(list.GetSearchResultLeaderInfo) == "function"
    and Guard.Safe(list.GetSearchResultLeaderInfo(row.resultID))
  local classes = rawget(_G, "RAID_CLASS_COLORS")
  local class = type(leader) == "table" and label(leader.classFilename)
  if class and type(classes) == "table" and classes[class] then
    nameColor = classes[class]
  end
  local activityColor = rawget(_G, "LFGBROWSE_ACTIVITY_NOMATCH_FONT_COLOR")
  if not state.matches then
    local delisted = rawget(_G, "LFGBROWSE_DELISTED_FONT_COLOR")
    nameColor, gray, activityColor = delisted, delisted, delisted
  elseif Guard.Safe(info.hasSelf) == true then
    activityColor = rawget(_G, "LFGBROWSE_SELF_FONT_COLOR")
  elseif type(list.GetActiveEntryInfo) == "function" then
    local active = Guard.Safe(list.GetActiveEntryInfo())
    local mine = type(active) == "table" and Guard.Safe(active.activityIDs)
    local theirs = Guard.Safe(info.activityIDs)
    for _, id in ipairs(type(mine) == "table" and mine or {}) do
      for _, have in ipairs(type(theirs) == "table" and theirs or {}) do
        local wanted = whole(id)
        if wanted and whole(have) == wanted then
          activityColor = rawget(_G, "LFGBROWSE_ACTIVITY_MATCH_FONT_COLOR")
        end
      end
    end
  end
  paint(row.Name, nameColor)
  paint(row.Level, gray)
  paint(row.ActivityName, activityColor)
  if type(row.ClassIcon) == "table" and type(row.ClassIcon.SetDesaturated) == "function" then
    row.ClassIcon:SetDesaturated(false)
  end
end

local hooked = false

-- Called once the browse filter is in place (same delay rules: never while a file loads).
function S.InstallRows()
  if
    hooked
    or type(hooksecurefunc) ~= "function"
    or type(rawget(_G, "LFGBrowseSearchEntry_Update")) ~= "function"
    or type(rawget(_G, "LFGBrowse_DoSearch")) ~= "function"
  then
    return false
  end
  hooked = true
  hooksecurefunc("LFGBrowseSearchEntry_Update", function(row)
    ns.Safe("lfg-row-colors", recolor, row)
  end)
  -- The game's own search (button, dropdown change) leaves its colours alone.
  hooksecurefunc("LFGBrowse_DoSearch", function()
    searched = nil
  end)
  return true
end

ns.On("FG_LFG_FILTER_INSTALLED", S.InstallRows)
