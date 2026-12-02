-- The client's own link of a whole profession (|Htrade:...), for the chat. A spell link of the profession rank is
-- stripped by the server, the trade link from C_TradeSkillUI.GetTradeSkillListLink arrives as a link (a
-- well-known add-on posts profession offers this way on this client; the dev chat probe case "trade" is
-- still to confirm it in game). The client gives the link only while the profession window is open, so it is read on
-- TRADE_SKILL_SHOW and TRADE_SKILL_LIST_UPDATE and kept per profession slug in ns.charDB.professionLinks. The text
-- is never rewritten, an empty or foreign answer is ignored.
local _, ns = ...

local M = {}
ns.ProfessionLink = M

-- Not 0.5: the recipe capture owns that bucket in its tests.
local DELAY = 0.6

local function tradeApi(name)
  local api = rawget(_G, "C_TradeSkillUI")
  return type(api) == "table" and type(api[name]) == "function" and api[name] or nil
end

local function call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, a = pcall(fn, ...)
  return ok and a or nil
end

-- True for a complete trade link that ChatSafe sends as it is.
local function usable(link)
  return type(link) == "string"
    and link:find("|Htrade:", 1, true) ~= nil
    and ns.ChatSafe ~= nil
    and ns.ChatSafe.Prepare(link, math.huge) == link
end

-- Slug of the profession whose window is open: by skill line id, else by the name the client gives, else by the
-- name in the link text.
local function openSlug(link)
  local R = ns.ProfessionRouteLogic
  local info = call(tradeApi("GetBaseProfessionInfo"))
  local name = type(info) == "table" and info.professionName or nil
  local id = type(info) == "table" and info.professionID or nil
  local line = call(tradeApi("GetTradeSkillLine"))
  if not id and type(line) == "number" then
    id = line
  end
  name = name or link:match("|h%[([^|%]]+)%]|h")
  for slug, p in pairs(R.PROFESSIONS) do
    if (id and p.id == id) or (name and (p.en == name or p.de == name)) then
      return slug
    end
  end
end

local function store()
  local db = ns.charDB
  if type(db) ~= "table" then
    return nil
  end
  if type(db.professionLinks) ~= "table" then
    db.professionLinks = {}
  end
  return db.professionLinks
end

-- Reads the link of the open window and keeps it. Returns the slug when a link was stored.
function M.Capture()
  local links = store()
  local link = links and call(tradeApi("GetTradeSkillListLink"))
  if not usable(link) then
    return nil
  end
  local slug = openSlug(link)
  if slug then
    links[slug] = link
    return slug
  end
end

-- The kept link of a profession, nil when the window was not opened for it yet.
function M.Get(slug)
  local links = store()
  local link = links and links[slug]
  return usable(link) and link or nil
end

local function schedule()
  ns.Debounce("profession-link", DELAY, M.Capture)
end

-- The open event reads right away (no timer), the list updates that follow come in bursts and are bundled.
ns.On("TRADE_SKILL_SHOW", M.Capture)
ns.On("TRADE_SKILL_LIST_UPDATE", schedule)
