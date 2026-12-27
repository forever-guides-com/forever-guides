-- The way to an instance access as a view (Modules/QuestGraph.lua reads the game, Modules/QuestGraphLogic.lua lays
-- the graph out). Mode "access": header with the progress and the next steps, then a tree (cards on a canvas with
-- orthogonal edges, zoom 50 to 100 percent, scrolls sideways) or a compact list; a node opens a menu (waypoint, quest
-- window, "not doing this"). Mode "quests": only the canvas of all quests (nodes with an icon, the state as fill and
-- border color plus a mark, a pan and zoom area on an opaque backdrop); the toolbar belongs to the host
-- (Modules/QuestTreeView.lua). Nothing here is protected, so it works in combat.
local _, ns = ...
local W, L, Theme, K, QC = ns.W, ns.L, ns.Theme, ns.PageKit, ns.QuestChainLogic

ns.AddLocale("enUS", {
  ["qgraph.title"] = "Path to access",
  ["qgraph.progress"] = "%d of %d steps",
  ["qgraph.next"] = "Next",
  ["qgraph.nextNone"] = "Nothing left to do.",
  ["qgraph.otherSide"] = "Show other faction",
  ["qgraph.asList"] = "Show as list",
  ["qgraph.zoom"] = "Zoom %d%%",
  ["qgraph.zoomTip"] = "Scales the tree.",
  ["qgraph.inDungeon"] = "In the dungeon",
  ["qgraph.more.title"] = "More quests of the instance",
  ["qgraph.goal.name"] = "Access",
  ["qgraph.goal.open"] = "Not completed",
  ["qgraph.goal.done"] = "Completed",
  ["qgraph.tip.repeats"] = "%d quests with this title: %s",
  ["qgraph.waypoint"] = "Waypoint",
  ["qgraph.waypointTip"] = "Sets a waypoint at this step.",
  ["qgraph.skip"] = "Skip this",
  ["qgraph.skipTip"] = "Hides the step from the progress and unlocks what follows it.",
  ["qgraph.unskip"] = "Show again",
  ["qgraph.menu.waypoint"] = "Set waypoint",
  ["qgraph.menu.quest"] = "Show quest",
  ["qgraph.state.done"] = "Done",
  ["qgraph.state.active"] = "In your quest log",
  ["qgraph.state.available"] = "Possible now",
  ["qgraph.state.locked"] = "Not possible yet",
  ["qgraph.state.ignored"] = "Skipped",
  ["qgraph.state.unknown"] = "Not readable",
  ["qgraph.needs"] = "First: %s",
  ["qgraph.any"] = "One of the earlier steps is enough.",
  ["qgraph.click"] = "Click for actions.",
  ["qgraph.sub.accept"] = "Accept in %s",
  ["qgraph.sub.acceptAny"] = "Accept",
  ["qgraph.sub.turnIn"] = "Turn in at %s",
  ["qgraph.sub.turnInAny"] = "Turn in",
  ["qgraph.sub.item"] = "Item in %s",
  ["qgraph.sub.kill"] = "Kill in %s",
  ["qgraph.sub.talk"] = "Talk in %s",
  ["qgraph.sub.rep"] = "Reputation",
  ["qgraph.itemCount"] = "%dx %s",
  ["qgraph.tree"] = "Show as tree",
  ["qgraph.treeTip"] = "Opens the whole way to the access of this instance.",
  ["qgraph.access"] = "Access quest",
  ["qgraph.quests.title"] = "Quests and chains",
  ["qgraph.quests.progress"] = "%d of %d",
  ["qgraph.zoomName"] = "Zoom",
  ["qgraph.sub.level"] = "Required level",
  ["qgraph.tip.startsAt"] = "Starts at %s",
  ["qgraph.tip.open"] = "Click for rewards and map.",
  ["qgraph.tip.level"] = "Requires level %d",
  ["qgraph.tip.class"] = "Class quest: %s",
  ["qgraph.tip.inDungeon"] = "To do inside the dungeon",
  ["qgraph.tip.progress"] = "Progress: %s",
})

ns.AddLocale("deDE", {
  ["qgraph.title"] = "Weg zum Zugang",
  ["qgraph.progress"] = "%d von %d Schritten",
  ["qgraph.next"] = "Als Nächstes",
  ["qgraph.nextNone"] = "Nichts mehr offen.",
  ["qgraph.otherSide"] = "Andere Fraktion zeigen",
  ["qgraph.asList"] = "Als Liste zeigen",
  ["qgraph.zoom"] = "Zoom %d%%",
  ["qgraph.zoomTip"] = "Skaliert den Baum.",
  ["qgraph.inDungeon"] = "Im Dungeon",
  ["qgraph.more.title"] = "Weitere Quests der Instanz",
  ["qgraph.goal.name"] = "Zugang",
  ["qgraph.goal.open"] = "Nicht abgeschlossen",
  ["qgraph.goal.done"] = "Abgeschlossen",
  ["qgraph.tip.repeats"] = "%d Quests mit diesem Titel: %s",
  ["qgraph.waypoint"] = "Wegpunkt",
  ["qgraph.waypointTip"] = "Setzt einen Wegpunkt bei diesem Schritt.",
  ["qgraph.skip"] = "Mache ich nicht",
  ["qgraph.skipTip"] = "Nimmt den Schritt aus dem Fortschritt und gibt, was danach kommt, frei.",
  ["qgraph.unskip"] = "Wieder einblenden",
  ["qgraph.menu.waypoint"] = "Wegpunkt setzen",
  ["qgraph.menu.quest"] = "Quest anzeigen",
  ["qgraph.state.done"] = "Erledigt",
  ["qgraph.state.active"] = "Im Questlog",
  ["qgraph.state.available"] = "Jetzt möglich",
  ["qgraph.state.locked"] = "Noch nicht möglich",
  ["qgraph.state.ignored"] = "Übersprungen",
  ["qgraph.state.unknown"] = "Nicht lesbar",
  ["qgraph.needs"] = "Zuerst: %s",
  ["qgraph.any"] = "Einer der früheren Schritte genügt.",
  ["qgraph.click"] = "Klick für Aktionen.",
  ["qgraph.sub.accept"] = "Annehmen in %s",
  ["qgraph.sub.acceptAny"] = "Annehmen",
  ["qgraph.sub.turnIn"] = "Abgeben bei %s",
  ["qgraph.sub.turnInAny"] = "Abgeben",
  ["qgraph.sub.item"] = "Item in %s",
  ["qgraph.sub.kill"] = "Töten in %s",
  ["qgraph.sub.talk"] = "Ansprechen in %s",
  ["qgraph.sub.rep"] = "Ruf",
  ["qgraph.itemCount"] = "%dx %s",
  ["qgraph.tree"] = "Als Baum zeigen",
  ["qgraph.treeTip"] = "Öffnet den ganzen Weg zum Zugang dieser Instanz.",
  ["qgraph.access"] = "Zugangsquest",
  ["qgraph.quests.title"] = "Quests und Ketten",
  ["qgraph.quests.progress"] = "%d von %d",
  ["qgraph.zoomName"] = "Zoom",
  ["qgraph.sub.level"] = "Benötigte Stufe",
  ["qgraph.tip.startsAt"] = "Beginnt bei %s",
  ["qgraph.tip.open"] = "Klicken für Belohnungen und Karte.",
  ["qgraph.tip.level"] = "Benötigt Level %d",
  ["qgraph.tip.class"] = "Klassenquest: %s",
  ["qgraph.tip.inDungeon"] = "Im Dungeon zu erledigen",
  ["qgraph.tip.progress"] = "Fortschritt: %s",
})

local V = {}
ns.QuestGraphView = V

V.ZOOM_MIN, V.ZOOM_MAX, V.ZOOM_DEFAULT = 50, 100, 100
-- The tree of all quests never gets smaller than where its titles stay readable.
V.QUEST_ZOOM_MIN, V.QUEST_ZOOM_MAX = 60, 130
V.MIN_VIEW_H = 260
V.NEXT_SHOWN = 3
-- Icon per kind of step and per state (a check, an arrow, a bar for "not yet", a crossed eye, a question mark).
V.KIND_ICON = { quest = "exclaim", item = "tag", kill = "alert", level = "sort-up", rep = "star", interact = "pin" }
V.STATE_ICON = {
  done = "check",
  active = "play",
  available = "chevron-right",
  locked = "minus",
  ignored = "eye-off",
  unknown = "help",
}
V.STATE_COLOR = {
  done = "success",
  active = "accent2",
  available = "text",
  locked = "textMuted",
  ignored = "textMuted",
  unknown = "warning",
}

-- Nodes of the tree of all quests: icon, title line and a second line, small enough for a whole instance.
V.NODE_ICON = {
  quest = "Interface\\Icons\\INV_Scroll_03",
  kill = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
  rep = "Interface\\Icons\\INV_Banner_01",
  interact = "Interface\\GossipFrame\\GossipGossipIcon",
}
-- fill and border of a node per state (a state is also a mark and a tooltip text, never the color alone)
V.NODE_STYLE = {
  done = { border = "success", alpha = 0.95, tint = "success", tintAlpha = 0.16, text = "text" },
  available = { border = "accent2", alpha = 1, tint = "accent2", tintAlpha = 0.2, text = "text" },
  active = { border = "info", alpha = 1, tint = "info", tintAlpha = 0.2, text = "text" },
  locked = { border = "textMuted", alpha = 0.45, text = "textMuted", dim = true },
  ignored = { border = "danger", alpha = 0.6, tint = "danger", tintAlpha = 0.1, text = "textMuted", dim = true },
  unknown = { border = "warning", alpha = 0.6, text = "textSecondary" },
  open = { border = "danger", alpha = 0.85, tint = "danger", tintAlpha = 0.14, text = "text" },
}
V.GOAL_ICON = "Interface\\Icons\\INV_Misc_Key_03"

-- Colors of a connector (rank = paint order, the highest lies on top): green when both ends are done, gold when its
-- source is done or in progress (the way on), grey otherwise.
function V.EdgeStyle(fromState, toState)
  local function complete(s)
    return s == "done" or s == "ignored"
  end
  if complete(fromState) and complete(toState) then
    return 3, "success", 1
  elseif complete(fromState) or fromState == "active" then
    return 2, "accent2", 1
  end
  return 1, "textMuted", 0.5
end

-- State of a node that stands for several quests: done when all are, else the furthest one.
function V.MergedState(states, ids)
  local best = states[ids[1]]
  local done = true
  for _, id in ipairs(ids) do
    if states[id] ~= "done" then
      done = false
    end
    if states[id] == "active" then
      best = "active"
    elseif states[id] == "available" and best ~= "active" then
      best = "available"
    end
  end
  return done and "done" or best
end

-- State of the goal row: done when every step that ends a chain is done (optional ones do not count).
function V.GoalState(graph, states, goal)
  for _, id in ipairs(goal.ends) do
    local node = graph.byId[id]
    if node and not node.step.optional and states[id] ~= "done" and states[id] ~= "ignored" then
      return "open"
    end
  end
  return "done"
end

V.TREE_LAYOUT = {
  nodeW = 160,
  nodeH = 34,
  gapX = 14,
  gapY = 24,
  laneW = 14,
  groupGap = 28,
  sectionGap = 48,
  goalPad = 16,
}
local NODE_W, NODE_H, GAP_X, GAP_Y, PAD = 256, 52, 24, 30, 6
local EDGE = 2
local ROW_H, MENU_W, MENU_ROW = 26, 190, 24
local LAYOUT = { nodeW = NODE_W, nodeH = NODE_H, gapX = GAP_X, gapY = GAP_Y }

local views = {}

-- Settings ------------------------------------------------------------------------------------------------

local function settings()
  return ns.db and ns.db.settings or {}
end

local function zoomLimits(mode)
  if mode == "quests" then
    return V.QUEST_ZOOM_MIN, V.QUEST_ZOOM_MAX, "questsZoom"
  end
  return V.ZOOM_MIN, V.ZOOM_MAX, "questGraphZoom"
end

-- Zoom in percent of the access tree (default) or of the tree of all quests (mode "quests").
function V.Zoom(mode)
  local lo, hi, key = zoomLimits(mode)
  local z = tonumber(settings()[key])
  if not z then
    return V.ZOOM_DEFAULT
  end
  return math.max(lo, math.min(hi, math.floor(z / 10 + 0.5) * 10))
end

function V.SetZoom(z, mode)
  local lo, hi, key = zoomLimits(mode)
  if ns.db and ns.db.settings then
    ns.db.settings[key] = math.max(lo, math.min(hi, math.floor((tonumber(z) or 100) / 10 + 0.5) * 10))
  end
end

local function flag(name)
  return settings()[name] == true
end

local function setFlag(name, on)
  if ns.db and ns.db.settings then
    ns.db.settings[name] = on == true
  end
end

-- Texts ---------------------------------------------------------------------------------------------------

local function mapName(mapId)
  local c = rawget(_G, "C_Map")
  if type(mapId) ~= "number" or type(c) ~= "table" or type(c.GetMapInfo) ~= "function" then
    return nil
  end
  local ok, info = pcall(c.GetMapInfo, mapId)
  local name = ok and type(info) == "table" and info.name or nil
  if type(name) == "string" and name ~= "" and (not ns.AutoGuard or ns.AutoGuard.Safe(name) ~= nil) then
    return name
  end
  return nil
end

V.MapName = mapName

local function factionName(id)
  local c = rawget(_G, "C_Reputation")
  if type(c) == "table" and type(c.GetFactionDataByID) == "function" then
    local ok, data = pcall(c.GetFactionDataByID, id)
    local name = ok and type(data) == "table" and data.name or nil
    if type(name) == "string" and name ~= "" then
      return name
    end
  end
  local fn = rawget(_G, "GetFactionInfoByID")
  if type(fn) == "function" then
    local ok, name = pcall(fn, id)
    if ok and type(name) == "string" and name ~= "" then
      return name
    end
  end
  return nil
end

local function npcName(ctx, step)
  local npc = step.npc
  for _, b in ipairs(ctx.bosses) do
    if b.npc == npc then
      return ns.T(b.name)
    end
  end
  local own = step.name and ns.T(step.name)
  local name = own or (ns.NpcNames and ns.NpcNames.Get(npc, nil))
  return name or ("NPC #" .. tostring(npc))
end

local function zoneOf(step, rec)
  return (rec and ns.T(rec.sz)) or (step.zone and ns.T(step.zone)) or nil
end

local function plainNumber(v)
  local secret = rawget(_G, "issecretvalue")
  if type(v) ~= "number" or (secret and secret(v)) then
    return nil
  end
  return v
end

-- "2/5" of the first open objective of a quest in the log, nil when the client tells nothing.
local function questProgress(id)
  local c = rawget(_G, "C_QuestLog")
  if type(id) ~= "number" or type(c) ~= "table" or type(c.GetQuestObjectives) ~= "function" then
    return nil
  end
  local ok, list = pcall(c.GetQuestObjectives, id)
  if not ok or type(list) ~= "table" then
    return nil
  end
  for _, o in ipairs(list) do
    local have, need =
      plainNumber(type(o) == "table" and o.numFulfilled), plainNumber(type(o) == "table" and o.numRequired)
    if have and need and need > 1 and have < need then
      return have .. "/" .. need
    end
  end
  return nil
end

local function nodeIcon(step)
  if step.kind == "item" then
    return ns.InstanceView.ItemIcon(step.item)
  end
  return V.NODE_ICON[step.kind]
end

-- Display data of one step: { title, sub, kind, icon, state, stateText, quest (data row), place, hint, level,
-- needLevel, progress, giver, classes, inDungeon }.
-- ctx = { byId (QuestChainLogic.Index), bosses, graph, states, inst }.
function V.Describe(ctx, id)
  local node = ctx.graph.byId[id]
  local step, state = node.step, ctx.states[id] or "unknown"
  local hit = step.quest and ctx.byId[step.quest]
  local rec = hit and hit.quest or nil
  local title, sub, place
  local zone = zoneOf(step, rec)
  if step.kind == "quest" then
    title = rec and ns.QuestNames.Name(rec)
      or (step.name and ns.T(step.name))
      or ns.QuestNames.NameById(step.quest)
      or ("#" .. tostring(step.quest))
    local fin = rec and QC.FinishPlace(rec)
    if fin and (state == "active" or step.phase == "turnin") then
      local where = fin.label or mapName(fin.map)
      sub = where and string.format(L["qgraph.sub.turnIn"], where)
        or L[step.phase == "turnin" and "qgraph.sub.turnInAny" or "qgraph.sub.acceptAny"]
      place = fin
    elseif step.phase == "turnin" then
      local at = step.zone and ns.T(step.zone)
      sub = at and string.format(L["qgraph.sub.turnIn"], at) or L["qgraph.sub.turnInAny"]
    else
      sub = zone and string.format(L["qgraph.sub.accept"], zone) or L["qgraph.sub.acceptAny"]
      if rec and QC.HasPlace(rec) then
        place = { map = rec.m, x = rec.x, y = rec.y, label = type(rec.sn) == "string" and rec.sn or title }
      end
    end
  elseif step.kind == "item" then
    local name = ns.ItemInfo.name(step.item, nil, "Item #" .. tostring(step.item))
    title = (step.count and step.count > 1) and string.format(L["qgraph.itemCount"], step.count, name) or name
    sub = zone and string.format(L["qgraph.sub.item"], zone) or nil
  elseif step.kind == "kill" then
    title = npcName(ctx, step)
    sub = zone and string.format(L["qgraph.sub.kill"], zone) or nil
  elseif step.kind == "level" then
    title = string.format(L["access.levelName"], step.level)
    sub = L["qgraph.sub.level"]
  elseif step.kind == "rep" then
    title = factionName(step.faction) or ("#" .. tostring(step.faction))
    local standing = L["access.standing." .. tostring(step.standing)]
    sub = L["qgraph.sub.rep"] .. ": " .. (standing ~= "access.standing." .. tostring(step.standing) and standing or "")
  else
    title = npcName(ctx, step)
    sub = zone and string.format(L["qgraph.sub.talk"], zone) or nil
  end
  local hint
  if state == "locked" then
    local names = {}
    for _, p in ipairs(node.pre) do
      if ctx.states[p] ~= "done" and ctx.states[p] ~= "ignored" then
        names[#names + 1] = V.Describe(ctx, p).title
      end
    end
    if #names > 0 then
      hint = string.format(L["qgraph.needs"], table.concat(names, ", "))
    end
  end
  return {
    id = id,
    title = title or "?",
    sub = sub or "",
    kind = step.kind,
    state = state,
    stateText = L["qgraph.state." .. state],
    quest = rec,
    inst = hit and hit.inst or nil,
    place = place,
    hint = hint,
    any = #node.preAny > 0,
    access = step.access == true,
    icon = nodeIcon(step),
    level = step.kind == "level" and step.level or nil,
    progress = state == "active" and questProgress(step.quest) or nil,
    giver = rec and type(rec.sn) == "string" and rec.sn ~= "" and rec.sn or nil,
    needLevel = rec and QC.Availability(rec) and QC.Availability(rec).kind ~= "hint" and QC.Availability(rec).level
      or nil,
    classes = rec and QC.Classes(rec) or nil,
    inDungeon = step.inDungeon == true,
  }
end

-- Tooltip of a node of the tree of all quests: where it starts, the level, who may do it, what to do.
local function nodeTooltip(info)
  local lines = {}
  local function add(text, color)
    lines[#lines + 1] = color and { text = text, color = color } or text
  end
  if info.giver then
    add(string.format(L["qgraph.tip.startsAt"], info.giver), "accent2")
  elseif info.sub ~= "" then
    add(info.sub, "textSecondary")
  end
  add(info.stateText, V.NODE_STYLE[info.state] and V.NODE_STYLE[info.state].border or "textSecondary")
  if info.needLevel then
    add(string.format(L["qgraph.tip.level"], info.needLevel), "textSecondary")
  end
  if info.classes then
    local names = {}
    for i, token in ipairs(info.classes) do
      names[i] = (rawget(_G, "LOCALIZED_CLASS_NAMES_MALE") or {})[token] or token
    end
    add(string.format(L["qgraph.tip.class"], table.concat(names, ", ")), "textSecondary")
  end
  if info.progress then
    add(string.format(L["qgraph.tip.progress"], info.progress), "info")
  end
  if info.access then
    add(L["qgraph.access"], "accent2")
  end
  if info.questIds then
    add(string.format(L["qgraph.tip.repeats"], #info.questIds, table.concat(info.questIds, ", ")), "textSecondary")
  end
  if info.hint then
    add(info.hint, "textSecondary")
  end
  if info.quest and ns.QuestText then
    local _, goal = ns.QuestText.Get(info.quest.id)
    if type(goal) == "string" and goal ~= "" then
      add(#goal > 220 and (goal:sub(1, 217) .. "...") or goal, "text")
    end
  end
  if info.inDungeon then
    add(L["qgraph.tip.inDungeon"], "info")
  end
  return lines
end

local function tooltipOf(info)
  local lines = { info.stateText }
  if info.access then
    lines[#lines + 1] = L["qgraph.access"]
  end
  if info.sub ~= "" then
    lines[#lines + 1] = info.sub
  end
  if info.hint then
    lines[#lines + 1] = info.hint
  end
  if info.any then
    lines[#lines + 1] = L["qgraph.any"]
  end
  lines[#lines + 1] = L["qgraph.click"]
  return table.concat(lines, "\n")
end

-- Menu ----------------------------------------------------------------------------------------------------

local menu

local function focusRow(step)
  local rows = menu.shown
  if #rows == 0 then
    return
  end
  local index = 0
  for i, row in ipairs(rows) do
    if ns.Focus.current == row then
      index = i
    end
  end
  index = index == 0 and (step > 0 and 1 or #rows) or (index - 1 + step) % #rows + 1
  ns.Focus.set(rows[index])
end

local function menuRow(i)
  local r = menu.rows[i]
  if not r then
    r = W.Action(menu, {
      text = " ",
      variant = "ghost",
      width = MENU_W,
      height = MENU_ROW,
      wrap = "button",
      onClick = function()
        ns.Desktop.Layer.close("select")
        if r.run then
          r.run()
        end
      end,
    })
    r.label:SetJustifyH("LEFT")
    menu.rows[i] = r
  end
  return r
end

local function buildMenu()
  local p = ns.Desktop.Layer.newPopup("surface2")
  p.rows, p.shown = {}, {}
  p:EnableKeyboard(true)
  p:SetScript("OnKeyDown", function(self, key)
    local handled = true
    if key == "ESCAPE" then
      ns.Desktop.Layer.close("escape")
    elseif key == "UP" or key == "DOWN" then
      focusRow(key == "DOWN" and 1 or -1)
    elseif key == "ENTER" or key == "SPACE" then
      ns.Focus.activate()
    else
      handled = false
    end
    ns.PropagateKeys(self, not handled)
  end)
  return p
end

-- Entries { key, run } of the menu of a step.
function V.MenuItems(view, info)
  local items = {}
  if info.place then
    items[#items + 1] = {
      key = "qgraph.menu.waypoint",
      run = function()
        K.PlaceMarker(info.place)
      end,
    }
  end
  if info.quest and info.inst then
    items[#items + 1] = {
      key = "qgraph.menu.quest",
      run = function()
        ns.QuestChainWindow.Open(info.inst, info.quest)
      end,
    }
  end
  if info.state ~= "done" then
    local ignored = info.state == "ignored"
    items[#items + 1] = {
      key = ignored and "qgraph.unskip" or "qgraph.skip",
      run = function()
        ns.QuestGraph.SetIgnored(view.slug, info.id, not ignored)
      end,
    }
  end
  return items
end

local function openMenu(view, owner, info)
  local items = V.MenuItems(view, info)
  if #items == 0 then
    return
  end
  menu = menu or buildMenu()
  menu.shown = {}
  for i, item in ipairs(items) do
    local r = menuRow(i)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 2, -2 - (i - 1) * MENU_ROW)
    W.SetText(r.label, item.key)
    r.run = item.run
    r:Show()
    menu.shown[i] = r
  end
  for i = #items + 1, #menu.rows do
    menu.rows[i]:Hide()
  end
  menu:SetSize(MENU_W + 4, #items * MENU_ROW + 4)
  ns.Desktop.Layer.open({ frames = { menu }, owner = owner, move = focusRow })
  ns.Desktop.Layer.place(menu, owner, "TOPLEFT", "BOTTOMLEFT", 0, -2)
  menu:Show()
  ns.Focus.set(menu.shown[1])
end

-- Card of a step (tree) or row of the list --------------------------------------------------------------------

local function paintCard(card, info)
  card.info = info
  card.title:SetText(info.title)
  card.sub:SetText(info.sub)
  card.kindIcon:SetIcon(V.KIND_ICON[info.kind] or "tag")
  card.stateIcon:SetIcon(V.STATE_ICON[info.state])
  card.stateIcon:SetColorToken(V.STATE_COLOR[info.state])
  card.border.set(V.STATE_COLOR[info.state], info.state == "available" and 0.9 or 0.7)
  card.fade:SetShown(info.state == "ignored" or info.state == "locked")
  card.mark:SetShown(card.view.highlight ~= nil and card.view.highlight == info.id)
  card.badge:SetShown(info.access == true)
end

local function makeCard(view, parent)
  local card = CreateFrame("Button", nil, parent)
  card.view = view
  card.bg = W.Fill(card, "surface2", 1)
  card.border = W.Border(card, "accentDim", 0.8, 2)
  card.fade = card:CreateTexture(nil, "ARTWORK")
  card.fade:SetAllPoints()
  ns.Bind(card.fade, function(t)
    t:SetColorTexture(Theme.color("bg", 0.35))
  end)
  card.mark = card:CreateTexture(nil, "OVERLAY")
  card.mark:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -1)
  card.mark:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 0, -1)
  card.mark:SetHeight(3)
  ns.Bind(card.mark, function(t)
    t:SetColorTexture(Theme.color("accent2"))
  end)
  card.kindIcon = W.Glyph(card, "tag", 14, "textSecondary")
  card.stateIcon = W.Glyph(card, "help", 14, "text")
  card.badge = W.Glyph(card, "star", 12, "accent2")
  card.badge:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -6, 5)
  card.title = W.Text(card, { role = "ui", color = "text" })
  card.sub = W.Text(card, { role = "micro", color = "textSecondary" })
  card:SetScript("OnEnter", function(self)
    ns.ShowTooltip(self, self.info.title, tooltipOf(self.info))
  end)
  card:SetScript("OnLeave", ns.HideTooltip)
  card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  card:SetScript(
    "OnClick",
    ns.Wrap("questgraph-card", function(self)
      openMenu(self.view, self, self.info)
    end)
  )
  ns.Focus.register(card, function(self)
    self:Click()
  end)
  return card
end

-- Node of the tree of all quests ----------------------------------------------------------------------------

local NODE_ICON = 20

local function paintNode(node, info)
  node.info = info
  local style = V.NODE_STYLE[info.state] or V.NODE_STYLE.unknown
  node.title:SetText(info.title)
  W.SetColor(node.title, style.text)
  node.sub:SetText(info.sub)
  node.border.set(style.border, style.alpha)
  node.tintToken, node.tintAlpha = style.tint, style.tintAlpha
  node.paintTint()
  local level = info.kind == "level"
  node.icon:SetShown(not level)
  node.badgeBg:SetShown(level)
  node.levelText:SetShown(level)
  node.levelText:SetText(level and tostring(info.level or "") or "")
  if not level then
    node.icon:SetTexture(info.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    node.icon:SetDesaturated(style.dim == true)
  end
  node.icon:SetAlpha(style.dim and 0.55 or 1)
  node.check:SetShown(info.state == "done")
  local tag = info.progress or (info.count and ("x" .. info.count)) or nil
  node.tag:SetText(tag or "")
  node.tag:SetShown(tag ~= nil)
  node.mark:SetShown(node.view.highlight ~= nil and node.view.highlight == info.id)
  node.badge:SetShown(info.access == true)
end

local function makeNode(view, parent)
  local node = CreateFrame("Button", nil, parent)
  node.view = view
  node:SetSize(V.TREE_LAYOUT.nodeW, V.TREE_LAYOUT.nodeH)
  node.base = W.Fill(node, "surface2", 1)
  node.tint = node:CreateTexture(nil, "BACKGROUND", nil, 1)
  node.tint:SetAllPoints()
  node.paintTint = function()
    if node.tintToken then
      node.tint:SetColorTexture(Theme.color(node.tintToken, node.tintAlpha))
    else
      node.tint:SetColorTexture(0, 0, 0, 0)
    end
  end
  ns.Bind(node.tint, node.paintTint)
  node.border = W.Border(node, "accentDim", 0.8, 1)
  node.icon = node:CreateTexture(nil, "ARTWORK")
  node.icon:SetSize(NODE_ICON, NODE_ICON)
  node.icon:SetPoint("LEFT", node, "LEFT", 6, 0)
  node.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  node.badgeBg = node:CreateTexture(nil, "ARTWORK")
  node.badgeBg:SetSize(NODE_ICON, NODE_ICON)
  node.badgeBg:SetPoint("LEFT", node, "LEFT", 6, 0)
  ns.Bind(node.badgeBg, function(t)
    t:SetColorTexture(Theme.color("surface3", 1))
  end)
  node.levelText = W.Text(node, { role = "ui", color = "accent2", justify = "CENTER" })
  node.levelText:SetPoint("CENTER", node.badgeBg, "CENTER", 0, 0)
  node.title = W.Text(node, { role = "ui", color = "text" })
  node.title:SetPoint("TOPLEFT", node, "TOPLEFT", 32, -4)
  node.title:SetWidth(V.TREE_LAYOUT.nodeW - 32 - 18)
  node.title:SetWordWrap(false)
  node.sub = W.Text(node, { role = "micro", color = "textSecondary" })
  node.sub:SetPoint("TOPLEFT", node, "TOPLEFT", 32, -19)
  node.sub:SetWidth(V.TREE_LAYOUT.nodeW - 32 - 18)
  node.sub:SetWordWrap(false)
  node.check = W.Glyph(node, "check", 12, "success")
  node.check:SetPoint("TOPRIGHT", node, "TOPRIGHT", -4, -4)
  node.tag = W.Text(node, { role = "micro", color = "info", justify = "RIGHT" })
  node.tag:SetPoint("TOPRIGHT", node, "TOPRIGHT", -4, -5)
  node.badge = W.Glyph(node, "star", 10, "accent2")
  node.badge:SetPoint("BOTTOMRIGHT", node, "BOTTOMRIGHT", -4, 3)
  node.mark = node:CreateTexture(nil, "OVERLAY")
  node.mark:SetPoint("TOPLEFT", node, "BOTTOMLEFT", 0, -1)
  node.mark:SetPoint("TOPRIGHT", node, "BOTTOMRIGHT", 0, -1)
  node.mark:SetHeight(3)
  ns.Bind(node.mark, function(t)
    t:SetColorTexture(Theme.color("accent2"))
  end)
  node:SetScript("OnEnter", function(self)
    ns.ShowTooltip(self, self.info.title, nil, {
      lines = nodeTooltip(self.info),
      hint = (not self.info.synthetic) and L["qgraph.tip.open"] or nil,
    })
  end)
  node:SetScript("OnLeave", ns.HideTooltip)
  node:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  node:SetScript(
    "OnClick",
    ns.Wrap("questgraph-node", function(self, button)
      if self.info.synthetic then
        return
      end
      if button == "RightButton" then
        openMenu(self.view, self, self.info)
      else
        self.view:Select(self.info.id)
      end
    end)
  )
  node.fgName = function()
    return node.info and (node.info.title .. ", " .. node.info.stateText) or nil
  end
  ns.Focus.register(node, function(self)
    self:Click()
  end)
  return node
end

-- The card sized for the tree (two lines) or the list (one line, indented).
local function sizeCard(card, width, height, indent)
  card:SetSize(width, height)
  card.kindIcon:ClearAllPoints()
  card.kindIcon:SetPoint("TOPLEFT", card, "TOPLEFT", 6 + indent, -6)
  card.stateIcon:ClearAllPoints()
  card.stateIcon:SetPoint("TOPRIGHT", card, "TOPRIGHT", -6, -6)
  card.title:ClearAllPoints()
  card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 24 + indent, -6)
  card.title:SetWidth(width - 48 - indent)
  card.sub:ClearAllPoints()
  card.sub:SetPoint("TOPLEFT", card, "TOPLEFT", 24 + indent, -26)
  card.sub:SetWidth(width - 48 - indent)
end

-- The view -------------------------------------------------------------------------------------------------

local function makeNextRow(view, parent)
  local row = CreateFrame("Frame", nil, parent)
  row.icon = W.Glyph(row, "chevron-right", 14, "accent2")
  row.text = W.Text(row, { role = "ui", color = "text" })
  row.go = W.Action(row, {
    key = "qgraph.waypoint",
    tooltip = "qgraph.waypoint",
    tooltipText = "qgraph.waypointTip",
    height = 24,
    onClick = function()
      if row.info and row.info.place then
        K.PlaceMarker(row.info.place)
      end
    end,
  })
  row.skip = W.Action(row, {
    key = "qgraph.skip",
    tooltip = "qgraph.skip",
    tooltipText = "qgraph.skipTip",
    height = 24,
    onClick = function()
      if row.info then
        ns.QuestGraph.SetIgnored(view.slug, row.info.id, true)
      end
    end,
  })
  return row
end

-- A graph view for an instance; the parent lays it out through fgGridLayout. opts.mode "quests" shows all quests of
-- the instance (a click selects a node, opts.onSelect(id, info) hears of it, the list switch is opts.onList()),
-- else its access steps. A parent that sets view.inset keeps that much room left of the tree or list (the
-- detail panel); view.bodyY is the line where they start.
function V.Create(parent, opts)
  opts = opts or {}
  local f = CreateFrame("Frame", nil, parent)
  f.mode = opts.mode == "quests" and "quests" or "access"
  f.onSelect, f.onList = opts.onSelect, opts.onList
  f.state = { slug = nil, inst = nil }
  f.nextRows, f.cards, f.segments, f.listCards = {}, {}, {}, {}
  f.stats = { nodes = 0, edges = 0, segments = 0, listRows = 0 }
  local quests = f.mode == "quests"
  local hsOpts = {}
  if quests then
    -- Ctrl and wheel: one step of the zoom.
    hsOpts.onZoom = function(direction)
      V.SetZoom(V.Zoom("quests") + direction * 10, "quests")
      f:Refresh()
      if f.onZoom then
        f.onZoom()
      end
    end
  end
  if not quests then
    f.title = W.Text(f, {
      key = "qgraph.title",
      role = "h3",
      family = "heading",
      color = "text",
    })
    f.progress = W.Text(f, { role = "ui", color = "textSecondary", justify = "RIGHT" })
    f.nextLabel = W.Text(f, { key = "qgraph.next", role = "ui", color = "textSecondary" })
    f.nextNone = W.Text(f, { key = "qgraph.nextNone", role = "ui", color = "textMuted" })
    f.otherSide = W.Checkbox(f, {
      key = "qgraph.otherSide",
      get = function()
        return flag("questGraphOtherSide")
      end,
      set = function(on)
        setFlag("questGraphOtherSide", on)
        f:Refresh()
      end,
    })
    f.asList = W.Checkbox(f, {
      key = "qgraph.asList",
      get = function()
        return flag("questGraphList")
      end,
      set = function(on)
        setFlag("questGraphList", on)
        f:Refresh()
      end,
    })
    f.zoomText = W.Text(f, { role = "ui", color = "textSecondary" })
    f.zoom = W.CompactSlider(f, {
      min = (zoomLimits(f.mode)),
      max = select(2, zoomLimits(f.mode)),
      step = 10,
      width = 120,
      tooltip = "qgraph.zoomName",
      tooltipText = "qgraph.zoomTip",
      set = function(v)
        V.SetZoom(v, f.mode)
        f:Refresh()
      end,
    })
  end
  if quests then
    -- Opaque, so nothing of the world shows through the tree.
    f.back = CreateFrame("Frame", nil, f)
  end
  f.scroll = (quests and W.PanArea or W.HScrollArea)(f, hsOpts)
  if quests then
    f.back:SetAllPoints(f.scroll)
    W.Fill(f.back, "bg", 1)
    f.rim = CreateFrame("Frame", nil, f)
    f.rim:SetAllPoints(f.scroll)
    f.rim:SetFrameLevel(f.scroll:GetFrameLevel() + 6)
    W.Border(f.rim, "accentDim", 0.55, 1)
    f.labels = {}
  end
  f.canvas = CreateFrame("Frame", nil, f.scroll.content)
  f.canvas:SetPoint("TOPLEFT")
  f.band = CreateFrame("Frame", nil, f.canvas)
  W.Fill(f.band, "surface3", 0.9)
  f.bandText = W.Text(f.band, { key = "qgraph.inDungeon", role = "micro", color = "textSecondary" })
  f.bandText:SetPoint("LEFT", 4, 0)
  f.bandRule = f.canvas:CreateTexture(nil, "BACKGROUND")
  ns.Bind(f.bandRule, function(t)
    t:SetColorTexture(Theme.color("accentDim", 0.5))
  end)
  f.list = CreateFrame("Frame", nil, f)

  -- The scroll area of the page: the wheel goes on to it.
  function f:SetWheelTarget(area)
    hsOpts.passTo = area
  end

  function f:SetInstance(key, highlight, faction)
    self.faction = faction
    local slug, inst = ns.QuestGraph.Resolve(key)
    if highlight ~= nil or slug ~= self.slug then
      self.highlight = highlight
    end
    self.slug, self.inst = slug, inst
    self:Refresh(true)
  end

  -- Chooses a node (mode "quests"): marks it and tells the host. Choosing the chosen node again clears the choice
  -- (keep = true leaves it), the host hears nil then.
  function f:Select(id, keep)
    if not (self.model and self.model.graph.byId[id]) then
      return
    end
    local clear = self.highlight == id and not keep
    self.highlight = (not clear) and id or nil
    self:Refresh(true)
    if self.onSelect then
      self.onSelect(self.highlight, self.highlight and V.Describe(self.ctx, id) or nil)
    end
  end

  -- Steps of the highlighted quest id become the id of its step.
  local function highlightId(model, quest)
    if type(quest) == "string" then
      return quest
    end
    for _, node in ipairs(model.graph.nodes) do
      if node.step.quest == quest then
        return node.id
      end
    end
    return nil
  end

  local function edgeSegment(i)
    local t = f.segments[i]
    if not t then
      t = f.canvas:CreateTexture(nil, "ARTWORK")
      f.segments[i] = t
    end
    return t
  end

  local function paintTree(model, ctx)
    local zoom = V.Zoom(f.mode)
    local layout, y0 = model.layout, 0
    f.canvas:SetScale(zoom / 100)
    -- The dungeon band starts at the first layer that holds a step inside the dungeon.
    local bandLayer
    for _, n in ipairs(layout.nodes) do
      if model.graph.byId[n.id].step.inDungeon and (not bandLayer or n.layer < bandLayer) then
        bandLayer = n.layer
      end
    end
    local bandY
    for _, n in ipairs(layout.nodes) do
      if n.layer == bandLayer then
        bandY = n.y
      end
    end
    local count = 0
    for i, n in ipairs(layout.nodes) do
      local card = f.cards[i]
      if not card then
        card = makeCard(f, f.canvas)
        f.cards[i] = card
      end
      sizeCard(card, NODE_W, NODE_H, 0)
      card:ClearAllPoints()
      card:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", PAD + n.x, -(PAD + y0 + n.y))
      paintCard(card, V.Describe(ctx, n.id))
      card:Show()
      count = i
    end
    for i = count + 1, #f.cards do
      f.cards[i]:Hide()
    end
    local used = 0
    for _, e in ipairs(layout.edges) do
      local colorName = model.states[e.from] == "done" and "success" or "textMuted"
      local thick = e.any and 1 or EDGE
      for p = 1, #e.points - 1 do
        local a, b = e.points[p], e.points[p + 1]
        used = used + 1
        local t = edgeSegment(used)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", PAD + math.min(a[1], b[1]), -(PAD + y0 + math.min(a[2], b[2])))
        t:SetSize(math.abs(b[1] - a[1]) + thick, math.abs(b[2] - a[2]) + thick)
        t:SetColorTexture(Theme.color(colorName, colorName == "success" and 1 or 0.7))
        t:Show()
      end
    end
    for i = used + 1, #f.segments do
      f.segments[i]:Hide()
    end
    f.stats.nodes, f.stats.edges, f.stats.segments = count, #layout.edges, used
    local showBand = bandLayer ~= nil and bandLayer > 0
    f.band:SetShown(showBand)
    f.bandRule:SetShown(showBand)
    if showBand then
      f.band:ClearAllPoints()
      f.band:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", PAD, -(PAD + bandY - 18))
      f.band:SetSize(math.max(70, math.ceil(f.bandText:GetStringWidth() or 60) + 10), 14)
      f.bandRule:ClearAllPoints()
      f.bandRule:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", PAD, -(PAD + bandY - 11))
      f.bandRule:SetSize(layout.width, 1)
    end
    f.treeW, f.treeH = layout.width + 2 * PAD, layout.height + 2 * PAD
    f.canvas:SetSize(f.treeW, f.treeH)
  end

  -- Texts of the tree (the title of the second section, the "in the dungeon" mark) made of fonts of the canvas.
  local LABEL_KEY = { more = "qgraph.more.title", dungeon = "qgraph.inDungeon" }
  local function labelText(id)
    local t = f.labels[id]
    if not t then
      t = W.Text(f.canvas, { key = LABEL_KEY[id], role = id == "more" and "ui" or "micro", color = "textSecondary" })
      f.labels[id] = t
    end
    return t
  end

  local function paintQuestTree(model, ctx)
    local zoom = V.Zoom("quests")
    local layout = model.layout
    f.canvas:SetScale(zoom / 100)
    local count = 0
    local function place(info, x, y)
      count = count + 1
      local node = f.cards[count]
      if not node then
        node = makeNode(f, f.canvas)
        f.cards[count] = node
      end
      node:ClearAllPoints()
      node:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", PAD + x, -(PAD + y))
      paintNode(node, info)
      node:Show()
    end
    local stateOf = {}
    for _, n in ipairs(layout.nodes) do
      local info = V.Describe(ctx, n.id)
      if n.members then
        info.count = n.count
        info.questIds = {}
        for i, id in ipairs(n.members) do
          info.questIds[i] = model.graph.byId[id].step.quest
        end
        info.state = V.MergedState(model.states, n.members)
        info.stateText = L["qgraph.state." .. info.state]
      end
      stateOf[n.id] = info.state
      place(info, n.x, n.y)
    end
    local goalState
    if layout.goal then
      goalState = V.GoalState(model.graph, model.states, layout.goal)
      place({
        id = "goal",
        title = L["qgraph.goal.name"],
        sub = L["qgraph.goal." .. goalState],
        kind = "goal",
        state = goalState,
        stateText = L["qgraph.goal." .. goalState],
        icon = V.GOAL_ICON,
        synthetic = true,
        inDungeon = true,
      }, layout.goal.x, layout.goal.y)
    end
    for i = count + 1, #f.cards do
      f.cards[i]:Hide()
    end
    local shown = {}
    for _, l in ipairs(layout.labels) do
      local t = labelText(l.id)
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", PAD + l.x, -(PAD + l.y))
      t:Show()
      shown[l.id] = true
    end
    for id, t in pairs(f.labels) do
      t:SetShown(shown[id] == true)
    end
    -- Grey connectors first, so the colored ones lie on top where they share a stretch.
    local used = 0
    for rank = 1, 3 do
      for _, e in ipairs(layout.edges) do
        local toState = e.to == "goal" and goalState or stateOf[e.to]
        local r, token, alpha = V.EdgeStyle(stateOf[e.from], toState)
        if r == rank then
          local thick = e.any and 1 or EDGE
          for p = 1, #e.points - 1 do
            local a, b = e.points[p], e.points[p + 1]
            used = used + 1
            local t = edgeSegment(used)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", PAD + math.min(a[1], b[1]), -(PAD + math.min(a[2], b[2])))
            t:SetSize(math.abs(b[1] - a[1]) + thick, math.abs(b[2] - a[2]) + thick)
            t:SetColorTexture(Theme.color(token, alpha))
            t:Show()
          end
        end
      end
    end
    for i = used + 1, #f.segments do
      f.segments[i]:Hide()
    end
    f.stats.nodes, f.stats.edges, f.stats.segments = count, #layout.edges, used
    f.treeW, f.treeH = layout.width + 2 * PAD, layout.height + 2 * PAD
    f.canvas:SetSize(f.treeW, f.treeH)
  end

  local function paintList(model, ctx)
    local count = 0
    local depth = {}
    for _, id in ipairs(model.order) do
      local node = model.graph.byId[id]
      local d = 0
      for _, p in ipairs(node.pre) do
        d = math.max(d, (depth[p] or 0) + 1)
      end
      for _, p in ipairs(node.preAny) do
        d = math.max(d, (depth[p] or 0) + 1)
      end
      depth[id] = math.min(d, 6)
      count = count + 1
      local card = f.listCards[count]
      if not card then
        card = makeCard(f, f.list)
        f.listCards[count] = card
      end
      card:Show()
      card.listDepth = depth[id]
      card.listId = id
      paintCard(card, V.Describe(ctx, id))
    end
    for i = count + 1, #f.listCards do
      f.listCards[i]:Hide()
    end
    f.stats.listRows = count
  end

  function f:Refresh(silent)
    local model = self.slug
      and ns.QuestGraph.Build(self.slug, {
        mode = f.mode,
        showOtherSide = flag("questGraphOtherSide"),
        layout = quests and V.TREE_LAYOUT or LAYOUT,
        faction = self.faction,
      })
    self.model = model
    self.has = model ~= nil
    if quests then
      return self:RefreshQuests(model, silent)
    end
    local listMode = flag("questGraphList")
    f.otherSide:SetShown(self.has)
    f.asList:SetShown(self.has)
    f.otherSide.Refresh()
    f.asList.Refresh()
    f.title:SetShown(self.has)
    f.progress:SetShown(self.has)
    if not model then
      f.nextLabel:Hide()
      f.nextNone:Hide()
      f.zoom:Hide()
      f.zoomText:Hide()
      f.scroll:Hide()
      f.list:Hide()
      for _, r in ipairs(f.nextRows) do
        r:Hide()
      end
      return
    end
    local inst = self.inst
    local ctx = {
      byId = QC.Index(inst),
      bosses = inst and type(inst.id) == "number" and ns.PinLogic.BossList(inst.id) or {},
      graph = model.graph,
      states = model.states,
    }
    self.ctx = ctx
    model.order = ns.QuestGraphLogic.Order(model.graph)
    f.progress:SetText(string.format(L["qgraph.progress"], model.progress.done, model.progress.total))
    -- next steps
    local shown = math.min(#model.next, V.NEXT_SHOWN)
    for i = 1, shown do
      local row = f.nextRows[i]
      if not row then
        row = makeNextRow(f, f)
        f.nextRows[i] = row
      end
      local info = V.Describe(ctx, model.next[i])
      row.info = info
      row.text:SetText(info.title .. (info.sub ~= "" and (" · " .. info.sub) or ""))
      row.go:SetShown(info.place ~= nil)
      row:Show()
    end
    for i = shown + 1, #f.nextRows do
      f.nextRows[i]:Hide()
      f.nextRows[i].info = nil
    end
    f.nextLabel:Show()
    f.nextNone:SetShown(shown == 0)
    f.zoom:SetShown(not listMode)
    f.zoomText:SetShown(not listMode)
    if not listMode then
      f.zoom:Sync(V.Zoom(f.mode))
      f.zoomText:SetText(string.format(L["qgraph.zoom"], V.Zoom(f.mode)))
    end
    f.scroll:SetShown(not listMode)
    f.list:SetShown(listMode)
    if self.highlight ~= nil then
      self.highlight = highlightId(model, self.highlight)
    end
    if listMode then
      paintList(model, ctx)
    else
      paintTree(model, ctx)
    end
    if self.onChange and not silent then
      self.onChange()
    end
  end

  -- Mode "quests": the canvas only, the host draws the toolbar from model.progress.
  function f:RefreshQuests(model, silent)
    self.scroll:SetShown(self.has)
    self.back:SetShown(self.has)
    self.rim:SetShown(self.has)
    if not model then
      return
    end
    local inst = self.inst
    self.ctx = {
      byId = QC.Index(inst),
      bosses = inst and type(inst.id) == "number" and ns.PinLogic.BossList(inst.id) or {},
      graph = model.graph,
      states = model.states,
    }
    model.order = ns.QuestGraphLogic.Order(model.graph)
    if self.highlight ~= nil then
      self.highlight = highlightId(model, self.highlight)
    end
    paintQuestTree(model, self.ctx)
    if self.onChange and not silent then
      self.onChange()
    end
  end

  function f:fgGridLayout(width)
    if not self.has then
      self:SetHeight(1)
      return 0
    end
    if quests then
      local x = math.min(self.inset or 0, math.max(0, width - 200))
      self.bodyY = 0
      self.scroll:ClearAllPoints()
      self.scroll:SetPoint("TOPLEFT", self, "TOPLEFT", x, 0)
      local zoom = V.Zoom("quests") / 100
      -- The canvas gets the height the host leaves, never less than a readable minimum; the rest scrolls inside.
      self.viewH = math.max(V.MIN_VIEW_H, math.floor(self.fillHeight or 0))
      self.scroll:SetLayout(width - x, self.viewH, (self.treeW or 1) * zoom, math.ceil((self.treeH or 1) * zoom))
      self:SetHeight(self.viewH)
      return self.viewH
    end
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
    self.progress:ClearAllPoints()
    self.progress:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -2)
    local y = math.max(22, math.ceil(self.title:GetStringHeight() or 18) + 4)
    self.nextLabel:ClearAllPoints()
    self.nextLabel:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
    y = y + 18
    if self.nextNone:IsShown() then
      self.nextNone:ClearAllPoints()
      self.nextNone:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
      y = y + 20
    end
    for _, row in ipairs(self.nextRows) do
      if row:IsShown() then
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
        row:SetSize(width, ROW_H)
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.skip:ClearAllPoints()
        row.skip:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row.go:ClearAllPoints()
        row.go:SetPoint("RIGHT", row.skip, "LEFT", -6, 0)
        local gap = (row.go:IsShown() and (row.go:GetWidth() or 90) + 6 or 0) + (row.skip:GetWidth() or 100) + 6
        row.text:ClearAllPoints()
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.text:SetWidth(math.max(60, width - 20 - gap))
        y = y + ROW_H + 2
      end
    end
    y = y + 4
    for i, box in ipairs({ self.otherSide, self.asList }) do
      box:ClearAllPoints()
      box:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y + (i - 1) * 24))
      box:SetWidth(math.min(width, 260))
    end
    y = y + 48
    if self.zoom:IsShown() then
      self.zoomText:ClearAllPoints()
      self.zoomText:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y + 2))
      self.zoom:ClearAllPoints()
      self.zoom:SetPoint("TOPLEFT", self, "TOPLEFT", 110, -y)
      y = y + 24
    end
    local x = math.min(self.inset or 0, math.max(0, width - 200))
    width = width - x
    self.bodyY = y
    if self.scroll:IsShown() then
      self.scroll:ClearAllPoints()
      self.scroll:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
      local zoom = V.Zoom(self.mode) / 100
      y = y + self.scroll:SetLayout(width, (self.treeW or 1) * zoom, math.ceil((self.treeH or 1) * zoom))
      self.scroll:SetWidth(width)
    elseif self.list:IsShown() then
      self.list:ClearAllPoints()
      self.list:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
      self.list:SetWidth(width)
      local ly = 0
      for _, card in ipairs(self.listCards) do
        if card:IsShown() then
          local indent = (card.listDepth or 0) * 14
          sizeCard(card, width, 28, indent)
          card.sub:Hide()
          card:ClearAllPoints()
          card:SetPoint("TOPLEFT", self.list, "TOPLEFT", 0, -ly)
          ly = ly + 30
        end
      end
      self.list:SetHeight(math.max(1, ly))
      y = y + ly
    end
    self:SetHeight(math.max(1, y + 8))
    return y + 8
  end

  views[#views + 1] = f
  return f
end

-- A node of the tree or list per step, for tests: { id, info } of the shown cards.
function V.Cards(view)
  local out = {}
  for _, list in ipairs({ view.cards, view.listCards }) do
    for _, card in ipairs(list) do
      if card:IsShown() and card.info then
        out[#out + 1] = card
      end
    end
  end
  return out
end

local function refreshVisible()
  for _, f in ipairs(views) do
    if f:IsVisible() and f.slug then
      ns.Safe("questgraph-refresh", f.Refresh, f)
    end
  end
end

for _, event in ipairs({ "FG_QUESTGRAPH_CHANGED", "FG_QUEST_NAMES", "GET_ITEM_INFO_RECEIVED" }) do
  ns.On(event, refreshVisible)
end
