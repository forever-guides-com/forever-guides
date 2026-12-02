-- Own results list of the group finder filter panel (Modules/LfgFilterPanel.lua, tab "Results"). The game's list
-- cannot be filtered from add-on code (writing its fields taints the search, see Modules/LfgBrowseFilter.lua), so the
-- entries that pass the panel's filters are listed here, in the order of the game's list. Only reads of C_LFGList
-- and our own frames; nothing of Blizzard's is written or called.
--
-- Actions of a row, the ones an add-on may call from a click without a block:
--   Whisper: fills the chat box (ChatFrameUtil.SendTell, the same call as Blizzard's "Send message").
--   Invite (single players only): ns.Invites.InviteToGroup, the same InviteToGroup path as Blizzard's "Invite" button
--   (C_PartyInfo.InviteUnit is not protected), only when the player may invite (no group, or leader or assistant).
-- The classic group finder has no request to join a group (Blizzard's list offers whisper and invite only), so a
-- group row offers the whisper to its leader.
local _, ns = ...
local W, L, Theme, K, Guard = ns.W, ns.L, ns.Theme, ns.PageKit, ns.AutoGuard
local H, S = ns.LfgBrowseFilter, ns.LfgBrowseSearch

ns.AddLocale("enUS", {
  ["lfgr.tab"] = "Results",
  ["lfgr.empty.none"] = "The search found no listings.",
  ["lfgr.empty.filtered"] = "No listing matches your filters.",
  ["lfgr.activities"] = "%d activities",
  ["lfgr.self"] = "Your listing",
  ["lfgr.group"] = "%d players: T %d, H %d, D %d",
  ["lfgr.members"] = "%d players",
  ["lfgr.row"] = "%s, level %d",
  ["lfgr.whisper"] = "Whisper",
  ["lfgr.whisper.tip"] = "Opens the chat to whisper the player.",
  ["lfgr.whisper.group.tip"] = "Opens the chat to whisper the leader.\nThe game offers no sign-up here, the leader invites you.",
  ["lfgr.invite"] = "Invite",
  ["lfgr.invite.tip"] = "Invites the player to your group.",
  ["lfgr.delisted"] = "No longer listed",
  ["lfgr.level"] = "Level %d",
  ["lfgr.comment"] = "Comment",
  ["lfgr.activity.list"] = "Activities",
})
ns.AddLocale("deDE", {
  ["lfgr.tab"] = "Ergebnisse",
  ["lfgr.empty.none"] = "Die Suche hat keine Einträge gefunden.",
  ["lfgr.empty.filtered"] = "Kein Eintrag passt zu deinen Filtern.",
  ["lfgr.activities"] = "%d Aktivitäten",
  ["lfgr.self"] = "Dein Eintrag",
  ["lfgr.group"] = "%d Spieler: T %d, H %d, S %d",
  ["lfgr.members"] = "%d Spieler",
  ["lfgr.row"] = "%s, Stufe %d",
  ["lfgr.whisper"] = "Flüstern",
  ["lfgr.whisper.tip"] = "Öffnet den Chat, um dem Spieler zu flüstern.",
  ["lfgr.whisper.group.tip"] = "Öffnet den Chat, um dem Anführer zu flüstern.\nDas Spiel bietet hier keine Anmeldung, der Anführer lädt dich ein.",
  ["lfgr.invite"] = "Einladen",
  ["lfgr.invite.tip"] = "Lädt den Spieler in deine Gruppe ein.",
  ["lfgr.delisted"] = "Nicht mehr eingetragen",
  ["lfgr.level"] = "Stufe %d",
  ["lfgr.comment"] = "Kommentar",
  ["lfgr.activity.list"] = "Aktivitäten",
})

local R = {}
ns.LfgResults = R

local ICON, BUTTON_HEIGHT, MEMBER_LIMIT = 16, 24, 10
local activityNames = {}

local function call(fn, ...)
  if type(fn) ~= "function" then
    return nil
  end
  local ok, value = pcall(fn, ...)
  return ok and value or nil
end

local function text(value)
  value = Guard.Safe(value)
  return type(value) == "string" and value or nil
end

local function number(value)
  value = Guard.Safe(value)
  return type(value) == "number" and value == value and value or nil
end

local function activityName(api, id)
  local cached = activityNames[id]
  if cached == nil then
    local info = Guard.Safe(call(api.GetActivityInfoTable, id))
    cached = type(info) == "table" and (text(info.fullName) or text(info.shortName)) or false
    activityNames[id] = cached
  end
  return cached or nil
end

-- One listing as the row shows it, nil when the game dropped it. Unreadable values are left out.
function R.Read(id)
  local api = rawget(_G, "C_LFGList")
  if type(api) ~= "table" then
    return nil
  end
  local info = Guard.Safe(call(api.GetSearchResultInfo, id))
  if type(info) ~= "table" then
    return nil
  end
  local leader = Guard.Safe(call(api.GetSearchResultLeaderInfo, id))
  leader = type(leader) == "table" and leader or {}
  local rec = {
    id = id,
    name = text(info.leaderName) or text(leader.name) or "",
    class = text(leader.classFilename),
    level = number(leader.level),
    members = number(info.numMembers), -- nil = unreadable: neither a solo player nor a group
    delisted = Guard.Safe(info.isDelisted) == true,
    self = Guard.Safe(info.hasSelf) == true,
    comment = text(info.comment) or "",
    activities = {},
  }
  local ids = Guard.Safe(info.activityIDs)
  for _, activityID in ipairs(type(ids) == "table" and ids or {}) do
    local name = type(number(activityID)) == "number" and activityName(api, activityID)
    if name then
      rec.activities[#rec.activities + 1] = name
    end
    rec.activityCount = (rec.activityCount or 0) + 1
  end
  if rec.members == 1 then
    -- The member entry holds a solo player's roles, as in Blizzard's own row; the leader entry is the fallback.
    local member = Guard.Safe(call(api.GetSearchResultPlayerInfo, id, 1))
    local roles = type(member) == "table" and Guard.Safe(member.lfgRoles) or nil
    if type(roles) ~= "table" then
      roles = Guard.Safe(leader.lfgRoles)
    end
    if type(roles) == "table" then
      rec.roles = { tank = roles.tank == true, healer = roles.healer == true, damage = roles.dps == true }
    end
  else
    local counts = Guard.Safe(call(api.GetSearchResultMemberCounts, id))
    if type(counts) == "table" then
      rec.counts = { tank = number(counts.TANK), healer = number(counts.HEALER), damage = number(counts.DAMAGER) }
    end
  end
  return rec
end

-- "Stratholme", "3 activities" or "Your listing".
function R.ActivityText(rec)
  if rec.self then
    return L["lfgr.self"]
  end
  if (rec.activityCount or 0) > 1 then
    return string.format(L["lfgr.activities"], rec.activityCount)
  end
  return rec.activities[1] or ""
end

local ROLE_KEYS = { { "tank", "lfgp.role.tank" }, { "healer", "lfgp.role.healer" }, { "damage", "lfgp.role.damage" } }

-- A single player's roles ("Tank, Damage") or a group's size with its role counts.
function R.MetaText(rec)
  if rec.members == 1 then
    local names = {}
    for _, role in ipairs(ROLE_KEYS) do
      if rec.roles and rec.roles[role[1]] then
        names[#names + 1] = L[role[2]]
      end
    end
    return table.concat(names, ", ")
  end
  if not rec.members then
    return ""
  end
  local c = rec.counts
  if c and c.tank and c.healer and c.damage then
    return string.format(L["lfgr.group"], rec.members, c.tank, c.healer, c.damage)
  end
  return string.format(L["lfgr.members"], rec.members)
end

-- The leader's name in the class colour (the plain name for a class the add-on does not know).
function R.ColoredName(name, class)
  local known = ns.GuildKit and ns.GuildKit.KNOWN_CLASS
  if not (known and known[class]) then
    return name
  end
  local ok, hex = pcall(K.ClassColorHex, class)
  return ok and type(hex) == "string" and string.format("|cff%s%s|r", hex:sub(2), name) or name
end

-- The data rows of the list: every id that passes the filters and still has a listing.
function R.Rows()
  local out = {}
  for _, id in ipairs(H.Ids()) do
    local rec = R.Read(id)
    if rec then
      out[#out + 1] = rec
    end
  end
  return out
end

-- What the list says instead of rows: nil when there are rows to show.
function R.EmptyKey(rows)
  if S.Note() == "failed" then
    return "lfgp.search.failed"
  elseif S.Note() == "blocked" then
    return "lfgp.search.blocked"
  elseif S.Busy() then
    return "lfgp.searching"
  elseif not H.HasList() then
    return "lfgp.nosearch"
  elseif #rows > 0 then
    return nil
  elseif H.Counts().total > 0 then
    return "lfgr.empty.filtered"
  end
  return "lfgr.empty.none"
end

-- Actions ----------------------------------------------------------------------------------------------------------

-- Fills the chat box with "/w name ", nothing is sent. True when a chat call ran.
function R.Whisper(name)
  name = ns.PlayerName.Clean(name)
  if name == "" then
    return false
  end
  local util = rawget(_G, "ChatFrameUtil")
  if type(util) == "table" and type(util.SendTell) == "function" and pcall(util.SendTell, name) then
    return true
  end
  if ns.GuildKit then
    ns.GuildKit.Whisper(name)
    return true
  end
  return false
end

-- Why the invite of a row is not offered or not possible now (key suffix of "invite.why.*"), nil when it can.
-- Only a single player is invited; a group invites its members itself.
function R.InviteBlock(rec)
  if rec.members ~= 1 or rec.delisted or rec.self or rec.name == "" then
    return "error"
  end
  return ns.Invites.GroupInviteBlock(rec.name)
end

function R.Invite(rec)
  if R.InviteBlock(rec) == nil then
    return ns.Invites.InviteToGroup(rec.name)
  end
  return false
end

-- Tooltip ----------------------------------------------------------------------------------------------------------

local function memberLines(api, rec)
  local lines = {}
  if not rec.members or rec.members < 2 or rec.members > MEMBER_LIMIT then
    return lines
  end
  for i = 1, rec.members do
    local member = Guard.Safe(call(api.GetSearchResultPlayerInfo, rec.id, i))
    local name = type(member) == "table" and text(member.name)
    if name and Guard.Safe(member.isLeader) ~= true then
      local level = number(member.level)
      lines[#lines + 1] = {
        left = R.ColoredName(name, text(member.classFilename)),
        right = level and string.format(L["lfgr.level"], level) or "",
        color = "text",
      }
    end
  end
  return lines
end

local function showTip(row)
  local rec = row.rec
  if not rec then
    return
  end
  local api = rawget(_G, "C_LFGList")
  local lines = {}
  if rec.delisted then
    lines[#lines + 1] = { text = L["lfgr.delisted"], color = "warning" }
  end
  if rec.level then
    lines[#lines + 1] = string.format(L["lfgr.level"], rec.level)
  end
  if (rec.members or 0) > 1 or rec.roles then
    lines[#lines + 1] = R.MetaText(rec)
  end
  for _, line in ipairs(type(api) == "table" and memberLines(api, rec) or {}) do
    lines[#lines + 1] = line
  end
  if rec.comment ~= "" then
    lines[#lines + 1] = { separator = true }
    lines[#lines + 1] = rec.comment
  end
  if #rec.activities > 0 then
    lines[#lines + 1] = { separator = true }
    for _, name in ipairs(rec.activities) do
      lines[#lines + 1] = { text = name, color = "textSecondary" }
    end
  end
  ns.ShowTooltip(row, R.ColoredName(rec.name, rec.class), nil, { lines = lines })
end

-- Rows -------------------------------------------------------------------------------------------------------------

local function u(px)
  return Theme.lineHeight(px, "ui")
end

function R.RowHeight()
  return u(66)
end

local function placeRow(row)
  local top = u(4)
  row.icon:ClearAllPoints()
  row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -top - 2)
  row.icon:SetSize(ICON, ICON)
  row.invite:ClearAllPoints()
  row.whisper:ClearAllPoints()
  row.whisper:SetPoint("TOPRIGHT", row, "TOPRIGHT", -2, -top)
  local right = row.whisper
  if row.invite:IsShown() then
    row.invite:SetPoint("TOPRIGHT", row.whisper, "TOPLEFT", -4, 0)
    right = row.invite
  end
  -- The level sits left of the buttons, the name fills the space between the icon and the level.
  row.level:ClearAllPoints()
  row.level:SetPoint("TOPRIGHT", right, "TOPLEFT", -8, 0)
  row.level:SetHeight(BUTTON_HEIGHT)
  row.level:SetJustifyV("MIDDLE")
  row.name:ClearAllPoints()
  row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 4 + ICON + 4, 0)
  row.name:SetPoint("RIGHT", row.level, "LEFT", -6, 0)
  row.name:SetHeight(BUTTON_HEIGHT + top * 2)
  row.name:SetJustifyV("MIDDLE")
  local second = top + BUTTON_HEIGHT + 4
  row.meta:ClearAllPoints()
  row.meta:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, -second)
  row.activity:ClearAllPoints()
  row.activity:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -second)
  row.activity:SetPoint("RIGHT", row.meta, "LEFT", -8, 0)
  row.comment:ClearAllPoints()
  row.comment:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -(second + u(16)))
  row.comment:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  for _, fs in ipairs({ row.activity, row.meta, row.comment }) do
    fs:SetHeight(u(16))
  end
end

local function paintIcon(row, class)
  local coords = ns.GuildKit and ns.GuildKit.ClassIcon(class)
  if coords then
    coords(row.icon)
    row.icon:Show()
  else
    row.icon:Hide()
  end
  row.icon:SetDesaturated(row.rec.delisted)
end

local function bindRow(row, rec)
  row.rec = rec
  local dead = rec.delisted
  paintIcon(row, rec.class)
  row.name:SetText(dead and rec.name or R.ColoredName(rec.name, rec.class))
  W.SetColor(row.name, dead and "textMuted" or "text")
  row.level:SetText(rec.level and string.format(L["lfgr.level"], rec.level) or "")
  W.SetColor(row.level, dead and "textMuted" or "textSecondary")
  row.activity:SetText(R.ActivityText(rec))
  W.SetColor(row.activity, dead and "textMuted" or rec.self and "success" or "textSecondary")
  row.meta:SetText(R.MetaText(rec))
  W.SetColor(row.meta, dead and "textMuted" or "textSecondary")
  row.comment:SetText(rec.comment)
  W.SetColor(row.comment, "textMuted")
  row.fgNameText = string.format(L["lfgr.row"], rec.name, rec.level or 0)
  local single = rec.members == 1
  row.invite:SetShown(single)
  local active = not dead and not rec.self
  row.whisper:SetEnabled(active and rec.name ~= "")
  row.invite:SetEnabled(single and active and R.InviteBlock(rec) == nil)
  for _, b in ipairs({ row.whisper, row.invite }) do
    b:SetWidth(math.ceil(b.label:GetStringWidth()) + 24)
  end
  placeRow(row)
end

local function createRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:EnableMouse(true)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.name = W.Text(row, { role = "ui" })
  row.level = W.Text(row, { role = "small", color = "textSecondary" })
  row.activity = W.Text(row, { role = "small", color = "textSecondary" })
  row.meta = W.Text(row, { role = "small", color = "textSecondary", justify = "RIGHT" })
  row.comment = W.Text(row, { role = "small", color = "textMuted" })
  local divider = row:CreateTexture(nil, "BACKGROUND")
  divider:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
  divider:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
  divider:SetHeight(1)
  ns.Bind(divider, function(t)
    t:SetColorTexture(Theme.fillColor("line"))
  end)
  row.whisper = W.Action(row, {
    key = "lfgr.whisper",
    size = BUTTON_HEIGHT,
    variant = "secondary",
    onClick = function()
      R.Whisper(row.rec and row.rec.name or "")
    end,
  })
  row.invite = W.Action(row, {
    key = "lfgr.invite",
    size = BUTTON_HEIGHT,
    variant = "secondary",
    onClick = function()
      if row.rec then
        R.Invite(row.rec)
      end
    end,
  })
  row.whisper:HookScript("OnEnter", function(self)
    local group = row.rec and (row.rec.members or 0) > 1
    ns.ShowTooltip(self, L["lfgr.whisper"], L[group and "lfgr.whisper.group.tip" or "lfgr.whisper.tip"])
  end)
  row.invite:HookScript("OnEnter", function(self)
    local reason = row.rec and R.InviteBlock(row.rec)
    ns.ShowTooltip(self, L["lfgr.invite"], reason and L["invite.why." .. reason] or L["lfgr.invite.tip"])
  end)
  for _, b in ipairs({ row.whisper, row.invite }) do
    b:HookScript("OnLeave", ns.HideTooltip)
  end
  row:HookScript("OnEnter", function(self)
    ns.Safe("lfg-results-tip", showTip, self)
  end)
  row:HookScript("OnLeave", ns.HideTooltip)
  function row.fgName()
    return row.fgNameText
  end
  return row
end

-- The view ---------------------------------------------------------------------------------------------------------

-- opts.claim(make): runs the creation of a row and hands its focus items to the panel's tab order;
-- opts.onReset(): the "Reset filters" button of the empty list.
function R.Build(parent, opts)
  local view = CreateFrame("Frame", nil, parent)
  view.rows = {}
  view.list = W.ScrollList(view, {
    rowHeight = R.RowHeight(),
    createRow = function(rowParent)
      return opts.claim(function()
        return createRow(rowParent)
      end)
    end,
    bindRow = bindRow,
  })
  view.list:SetAllPoints(view)
  view.empty = W.Text(view, { role = "ui", color = "textSecondary", wrap = true, justify = "CENTER" })
  view.reset = opts.claim(function()
    return W.Action(
      view,
      { key = "lfgp.reset", icon = "reset", variant = "secondary", size = 28, onClick = opts.onReset }
    )
  end)

  -- Rows and the empty state follow the filtered ids; the scroll position stays.
  function view.Refresh()
    local rows = R.Rows()
    view.rows = rows
    local key = R.EmptyKey(rows)
    view.emptyKey = key
    view.list:SetRowHeight(R.RowHeight())
    view.list:SetData(rows)
    view.list:SetShown(key == nil)
    view.empty:SetShown(key ~= nil)
    view.reset:SetShown(key == "lfgr.empty.filtered")
    if key then
      W.SetText(view.empty, key)
      view.empty:ClearAllPoints()
      view.empty:SetPoint("TOPLEFT", view, "TOPLEFT", 12, -u(24))
      view.empty:SetPoint("TOPRIGHT", view, "TOPRIGHT", -12, -u(24))
      view.reset:ClearAllPoints()
      view.reset:SetPoint("TOP", view.empty, "BOTTOM", 0, -u(12))
    end
    return rows
  end
  return view
end
