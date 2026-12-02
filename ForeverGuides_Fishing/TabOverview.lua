-- Fishing helper, the tab "Overview" of the fishing page, a dashboard: the skill with the next rank beside the quick
-- access, the running session beside the goal, then the contest and the fishing quests (EventCard.lua). The figures come from the recorder (Session), StatsLogic, GoalsLogic, SkillLogic and
-- Price; this file only draws them. It repaints on a catch and once per second while it is on screen.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local W, L, K, Theme = FG.W, FG.L, FG.PageKit, FG.Theme
local Hub, Skill, Stats, Goals, Price = fish.Hub, fish.SkillLogic, fish.StatsLogic, fish.GoalsLogic, fish.Price

FG.AddLocale("enUS", {
  ["fish.ov.skill"] = "Fishing skill",
  ["fish.ov.skill.line"] = "Fishing %d / %d",
  ["fish.ov.skill.bonus"] = "Fishing %d / %d (+%d bonus)",
  ["fish.ov.skill.none"] = "You have not learned fishing yet. A trainer teaches the first rank.",
  ["fish.ov.skill.maxed"] = "You have the highest rank.",
  ["fish.ov.next.trainer"] = "Next rank: %s up to skill %d. A trainer teaches it from skill %d and level %d.",
  ["fish.ov.next.book"] = "Next rank: %s up to skill %d. Old Man Heming in Booty Bay sells the book, from skill %d and level %d.",
  ["fish.ov.next.quest"] = "Next rank: %s up to skill %d. Nat Pagle in Dustwallow Marsh gives the quest, from skill %d and level %d.",
  ["fish.ov.next.ready"] = "Ready to learn.",
  ["fish.ov.next.needSkill"] = "Missing: skill %d.",
  ["fish.ov.next.needLevel"] = "Missing: level %d.",
  ["fish.ov.trainers"] = "Trainers and places",
  ["fish.ov.session"] = "Session",
  ["fish.ov.s.time"] = "Time",
  ["fish.ov.s.catches"] = "Catches",
  ["fish.ov.s.perHour"] = "Catches per hour",
  ["fish.ov.s.vendor"] = "Vendor value",
  ["fish.ov.s.ah"] = "Auction value",
  ["fish.ov.s.vendorHour"] = "Vendor value per hour",
  ["fish.ov.s.ahHour"] = "Auction value per hour",
  ["fish.ov.s.noAh"] = "No auction price known. Visit the auction house or scan.",
  ["fish.ov.s.someAh"] = "The auction price of %d kinds of fish is unknown. Visit the auction house or scan.",
  ["fish.ov.s.noVendor"] = "No vendor price known yet.",
  ["fish.ov.s.someVendor"] = "The vendor price of %d kinds of fish is not known yet.",
  ["fish.ov.s.none"] = "No session running. The session starts with your next cast.",
  ["fish.ov.s.end"] = "End session",
  ["fish.ov.s.recordOff"] = "Recording is off, so no session is kept.",
  ["fish.ov.s.recordOn"] = "Switch on",
  ["fish.ov.goal"] = "Goal",
  ["fish.ov.goal.none"] = "No goal set. A goal gives your session a target.",
  ["fish.ov.goal.set"] = "Set goal",
  ["fish.ov.goal.catches"] = "Catches %d / %d",
  ["fish.ov.goal.gold"] = "Value %s / %s",
  ["fish.ov.goal.time"] = "Time %s / %s",
  ["fish.ov.goal.fish"] = "%s %d / %d",
  ["fish.ov.goal.done"] = "%s, reached",
  ["fish.ov.quick"] = "Quick access",
  ["fish.ov.quick.tracker"] = "Show tracker",
  ["fish.ov.quick.find"] = "Find fish",
  ["fish.ov.quick.alerts"] = "Sounds and hints",
})
FG.AddLocale("deDE", {
  ["fish.ov.skill"] = "Angelskill",
  ["fish.ov.skill.line"] = "Angeln %d / %d",
  ["fish.ov.skill.bonus"] = "Angeln %d / %d (+%d Bonus)",
  ["fish.ov.skill.none"] = "Du hast Angeln noch nicht gelernt. Ein Lehrer bringt dir den ersten Rang bei.",
  ["fish.ov.skill.maxed"] = "Du hast den höchsten Rang.",
  ["fish.ov.next.trainer"] = "Nächster Rang: %s bis Skill %d. Ein Lehrer bringt ihn dir ab Skill %d und Stufe %d bei.",
  ["fish.ov.next.book"] = "Nächster Rang: %s bis Skill %d. Old Man Heming in Booty Bay verkauft das Buch, ab Skill %d und Stufe %d.",
  ["fish.ov.next.quest"] = "Nächster Rang: %s bis Skill %d. Nat Pagle in den Düstermarschen gibt die Quest, ab Skill %d und Stufe %d.",
  ["fish.ov.next.ready"] = "Bereit zum Lernen.",
  ["fish.ov.next.needSkill"] = "Es fehlt: Skill %d.",
  ["fish.ov.next.needLevel"] = "Es fehlt: Stufe %d.",
  ["fish.ov.trainers"] = "Lehrer & Ort",
  ["fish.ov.session"] = "Sitzung",
  ["fish.ov.s.time"] = "Zeit",
  ["fish.ov.s.catches"] = "Fänge",
  ["fish.ov.s.perHour"] = "Fänge pro Stunde",
  ["fish.ov.s.vendor"] = "Händlerwert",
  ["fish.ov.s.ah"] = "AH-Wert",
  ["fish.ov.s.vendorHour"] = "Händlerwert pro Stunde",
  ["fish.ov.s.ahHour"] = "AH-Wert pro Stunde",
  ["fish.ov.s.noAh"] = "Kein Auktionspreis bekannt. Besuche das Auktionshaus oder scanne.",
  ["fish.ov.s.someAh"] = "Der Auktionspreis von %d Fischarten ist unbekannt. Besuche das Auktionshaus oder scanne.",
  ["fish.ov.s.noVendor"] = "Noch kein Händlerpreis bekannt.",
  ["fish.ov.s.someVendor"] = "Der Händlerpreis von %d Fischarten ist noch nicht bekannt.",
  ["fish.ov.s.none"] = "Keine Sitzung aktiv. Sie beginnt mit deinem nächsten Wurf.",
  ["fish.ov.s.end"] = "Sitzung beenden",
  ["fish.ov.s.recordOff"] = "Die Aufzeichnung ist aus, darum gibt es keine Sitzung.",
  ["fish.ov.s.recordOn"] = "Einschalten",
  ["fish.ov.goal"] = "Ziel",
  ["fish.ov.goal.none"] = "Kein Ziel gesetzt. Ein Ziel gibt deiner Sitzung ein Maß.",
  ["fish.ov.goal.set"] = "Ziel setzen",
  ["fish.ov.goal.catches"] = "Fänge %d / %d",
  ["fish.ov.goal.gold"] = "Wert %s / %s",
  ["fish.ov.goal.time"] = "Zeit %s / %s",
  ["fish.ov.goal.fish"] = "%s %d / %d",
  ["fish.ov.goal.done"] = "%s, erreicht",
  ["fish.ov.quick"] = "Schnellzugriff",
  ["fish.ov.quick.tracker"] = "Tracker zeigen",
  ["fish.ov.quick.find"] = "Fisch suchen",
  ["fish.ov.quick.alerts"] = "Töne & Hinweise",
})

local GAP, BAR_H, TICK = Theme.space.lg, 10, 1
-- Two cards share a row from this width per card, else they stack.
local PAIR_MIN = 300
local DASH = "\226\128\147"

local function game()
  return fish.Game
end

-- "1:05:09" or "5:09".
local function clock(secs)
  secs = math.max(0, math.floor(tonumber(secs) or 0))
  local h, m, s = math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60
  if h > 0 then
    return string.format("%d:%02d:%02d", h, m, s)
  end
  return string.format("%d:%02d", m, s)
end

local function money(copper)
  return FG.CostLogic.Format(copper)
end

local function playerLevel()
  local ok, level = pcall(function()
    return UnitLevel("player")
  end)
  return ok and type(level) == "number" and level or nil
end

local function rankName(rank)
  local key = "profroute.rank." .. tostring(rank)
  return L[key] ~= key and L[key] or tostring(rank)
end

-- Lays the parts out under each other inside a card body: text parts wrap, parts with fgLayout size themselves,
-- the rest keep their height. Hidden parts are skipped. Returns the height.
local function flow(body, width, parts)
  local y = 0
  for _, part in ipairs(parts) do
    if part:IsShown() then
      part:ClearAllPoints()
      part:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
      local h
      if part.fgLayout then
        h = part:fgLayout(width)
      elseif part.fgFixed then
        h = part:GetHeight()
      elseif part:GetObjectType() == "FontString" then
        h = W.FitLabel(part, width)
      else
        part:SetWidth(width)
        h = part:GetHeight()
      end
      y = y + h + Theme.space.sm
    end
  end
  return math.max(0, y - Theme.space.sm)
end

-- A button of its own width (`stretch`: the width of the card instead); `opens` marks one that leads to another page.
local function button(parent, key, onClick, width, opts)
  opts = opts or {}
  local b = W.Button(parent, { key = key, width = width, opens = opts.opens, variant = opts.variant, onClick = onClick })
  b.fgFixed = not opts.stretch
  return b
end

-- Two cards side by side with the same height; `share` is the part of the width the left one takes. Below the
-- width for two they stack. Hidden cards are skipped.
local function pairRow(host, left, right, share)
  local row = CreateFrame("Frame", nil, host)
  left:SetParent(row)
  right:SetParent(row)
  function row:fgLayout(width)
    local live = {}
    for _, card in ipairs({ left, right }) do
      if card:IsShown() then
        live[#live + 1] = card
      end
    end
    local side = #live == 2 and width >= 2 * PAIR_MIN + GAP
    local first = math.floor((width - GAP) * share)
    local y, tallest = 0, 0
    if side then
      tallest = math.max(left:fgLayout(first), right:fgLayout(width - GAP - first))
    end
    for i, card in ipairs(live) do
      card:ClearAllPoints()
      if side then
        card:SetHeight(tallest)
        card:SetPoint("TOPLEFT", self, "TOPLEFT", i == 1 and 0 or first + GAP, 0)
      else
        card:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
        y = y + card:fgLayout(width) + GAP
      end
    end
    local total = side and tallest or math.max(0, y - GAP)
    self:SetSize(width, total)
    return total
  end
  row.fgGridLayout = row.fgLayout
  return row
end

-- Skill card ------------------------------------------------------------------------------------------------------

local function skillCard(host, o)
  local card = K.SectionCard(host, { key = "fish.ov.skill" })
  local body = card.body
  o.skillLine = W.Text(body, { role = "h3", color = "text", wrap = true })
  o.skillBar = fish.JournalDetail.NewBar(body, BAR_H)
  o.skillHint = W.Text(body, { role = "ui", color = "textSecondary", wrap = true })
  o.skillState = W.Text(body, { role = "ui", color = "textSecondary", wrap = true })
  o.trainers = button(body, "fish.ov.trainers", function()
    FG.Router:navigate("proftrainers/fishing")
  end, 170, { opens = true })
  card:SetBody(function(width)
    return flow(body, width, { o.skillLine, o.skillBar, o.skillHint, o.skillState, o.trainers })
  end)
  return card
end

local function paintSkill(o)
  local rank, max, modifier = game().SkillDetail()
  if not rank then
    o.skillLine:SetText(L["fish.ov.skill.none"])
    o.skillBar:Hide()
    o.skillHint:Hide()
    o.skillState:Hide()
    return
  end
  o.skillBar:Show()
  local cap = Skill.Next(rank, max, playerLevel())
  local line = (modifier or 0) > 0 and string.format(L["fish.ov.skill.bonus"], rank, max, modifier)
    or string.format(L["fish.ov.skill.line"], rank, max)
  o.skillLine:SetText(line)
  o.skillBar:SetShare(max > 0 and rank * 100 / max or 0)
  if not (cap and cap.next) then
    o.skillHint:SetText(L["fish.ov.skill.maxed"])
    o.skillHint:Show()
    o.skillState:Hide()
    return
  end
  o.skillHint:SetText(
    string.format(
      L["fish.ov.next." .. tostring(cap.kind or "trainer")],
      rankName(cap.next),
      cap.nextCap or 0,
      cap.minSkill or 0,
      cap.minLevel or 0
    )
  )
  o.skillHint:Show()
  local state
  if cap.ready then
    state = L["fish.ov.next.ready"]
  elseif not cap.skillReady then
    state = string.format(L["fish.ov.next.needSkill"], cap.minSkill or 0)
  else
    state = string.format(L["fish.ov.next.needLevel"], cap.minLevel or 0)
  end
  o.skillState:SetText(state)
  o.skillState:Show()
end

-- Session card ----------------------------------------------------------------------------------------------------

local function sessionCard(host, o)
  local card = K.SectionCard(host, { key = "fish.ov.session" })
  local body = card.body
  o.sessionNote = W.Text(body, { role = "ui", color = "textSecondary", wrap = true })
  o.sessionValues = K.KeyValue(body, {})
  o.recordOn = button(body, "fish.ov.s.recordOn", function()
    fish.Controller.Set("recordCatches", true)
  end, 150)
  o.sessionEnd = button(body, "fish.ov.s.end", function()
    fish.Recorder.EndSession()
  end, 150)
  card:SetBody(function(width)
    return flow(body, width, { o.sessionNote, o.sessionValues, o.recordOn, o.sessionEnd })
  end)
  return card
end

-- One value row: a dash without a price, with the reason as a tooltip.
local function valueRow(key, sum, tipUnknown, tipSome)
  local text = sum.value > 0 and money(sum.value) or DASH
  local tip
  if sum.value <= 0 then
    tip = { title = L[key], text = L[tipUnknown] }
  elseif sum.unknown > 0 then
    tip = { title = L[key], text = string.format(L[tipSome], sum.unknown) }
  end
  return { key = key, value = text, tip = tip }
end

local function hourRow(key, sum)
  local per = sum.valuePerHour
  return { key = key, value = per and money(per) or DASH }
end

local function paintSession(o)
  local live = fish.Recorder.Session()
  local note
  if fish.Recorder.Status() == "newer" then
    note = L["fishj.newer"]
  elseif not live then
    note = fish.Controller.Options().recordCatches and L["fish.ov.s.none"] or L["fish.ov.s.recordOff"]
  end
  o.sessionNote:SetShown(note ~= nil)
  if note then
    o.sessionNote:SetText(note)
  end
  o.recordOn:SetShown(not live and fish.Recorder.Status() ~= "newer" and not fish.Controller.Options().recordCatches)
  o.sessionEnd:SetShown(live ~= nil)
  o.sessionValues:SetShown(live ~= nil)
  if not live then
    o.sessionValues:SetRows({})
    return
  end
  local now = game().Epoch()
  local vendor = Stats.Summary(live, Price.Fn("vendor"), now)
  local ah = Stats.Summary(live, Price.Fn("ah"), now)
  o.sessionValues:SetRows({
    { key = "fish.ov.s.time", value = clock(vendor.duration) },
    { key = "fish.ov.s.catches", value = tostring(vendor.catches) },
    { key = "fish.ov.s.perHour", value = vendor.perHour and string.format("%.1f", vendor.perHour) or DASH },
    valueRow("fish.ov.s.vendor", vendor, "fish.ov.s.noVendor", "fish.ov.s.someVendor"),
    valueRow("fish.ov.s.ah", ah, "fish.ov.s.noAh", "fish.ov.s.someAh"),
    hourRow("fish.ov.s.vendorHour", vendor),
    hourRow("fish.ov.s.ahHour", ah),
  })
end

-- Goal card -------------------------------------------------------------------------------------------------------

local function goalCard(host, o)
  local card = K.SectionCard(host, { key = "fish.ov.goal" })
  local body = card.body
  o.goalLine = W.Text(body, { role = "h3", color = "text", wrap = true })
  o.goalBar = fish.JournalDetail.NewBar(body, BAR_H)
  o.goalNone = W.Text(body, { role = "ui", color = "textSecondary", wrap = true })
  o.goalSet = button(body, "fish.ov.goal.set", function()
    FG.Router:navigate("fishing/stats")
  end, 150, { opens = true })
  card:SetBody(function(width)
    return flow(body, width, { o.goalLine, o.goalBar, o.goalNone, o.goalSet })
  end)
  return card
end

local function goalText(goal, value, target)
  if goal.kind == "gold" then
    return string.format(L["fish.ov.goal.gold"], money(value) or "0", money(target) or "0")
  elseif goal.kind == "time" then
    return string.format(L["fish.ov.goal.time"], clock(value), clock(target))
  elseif goal.kind == "fish" then
    local name = game().FishName(goal.item)
    return string.format(L["fish.ov.goal.fish"], name or tostring(goal.item), value, target)
  end
  return string.format(L["fish.ov.goal.catches"], value, target)
end

local function paintGoal(o)
  local journal = fish.Recorder.Journal()
  local list = journal and fish.CatchStore.Goals(journal, fish.Recorder.CharKey()) or {}
  local goal = list[1]
  o.goalLine:SetShown(goal ~= nil)
  o.goalBar:SetShown(goal ~= nil)
  o.goalNone:SetShown(goal == nil)
  o.goalSet:SetShown(goal == nil)
  if not goal then
    o.goalNone:SetText(L["fish.ov.goal.none"])
    return
  end
  local live = fish.Recorder.Session() or { catches = 0, items = {}, secs = 0 }
  local source = fish.Controller.Options().valueSource
  local value, target, fraction, done = Goals.Progress(goal, live, Price.Fn(source), game().Epoch())
  local text = goalText(goal, math.floor(value), target)
  o.goalLine:SetText(done and string.format(L["fish.ov.goal.done"], text) or text)
  o.goalBar:SetShare(fraction * 100)
end

-- Quick access ----------------------------------------------------------------------------------------------------

local function quickCard(host, o)
  local card = K.SectionCard(host, { key = "fish.ov.quick" })
  local body = card.body
  o.tracker = button(body, "fish.ov.quick.tracker", function()
    fish.Tracker.Toggle()
  end, 150, { opens = true, stretch = true, variant = "primary" })
  o.find = button(body, "fish.ov.quick.find", function()
    FG.Router:navigate("fishing/places")
  end, 150, { opens = true, stretch = true })
  o.alerts = button(body, "fish.ov.quick.alerts", function()
    Hub.OpenAlerts()
  end, 170, { opens = true, stretch = true })
  card:SetBody(function(width)
    return flow(body, width, { o.tracker, o.find, o.alerts })
  end)
  return card
end

-- Tab -------------------------------------------------------------------------------------------------------------

local current

local function paint(o)
  paintSkill(o)
  paintSession(o)
  paintGoal(o)
  local tracker = fish.Tracker
  o.tracker:SetShown(type(tracker) == "table" and type(tracker.Toggle) == "function")
end

local function build(host)
  local o = { host = host }
  o.skill = skillCard(host, o)
  o.quick = quickCard(host, o)
  o.session = sessionCard(host, o)
  o.goal = goalCard(host, o)
  o.top = pairRow(host, o.skill, o.quick, 0.62)
  o.cards = pairRow(host, o.session, o.goal, 0.58)
  local parts = { o.top, o.cards }
  if fish.EventCard then
    o.events = CreateFrame("Frame", nil, host)
    o.events.fgGridLayout = fish.EventCard.Build
    parts[#parts + 1] = o.events
  end

  function o.Layout(width)
    o.width = width
    paint(o)
    return K.StackLayout(host, parts, width, GAP)
  end

  -- The figures move with the clock: one repaint per second, only while the tab is on screen (OnUpdate does not
  -- run on a hidden frame).
  local waited = 0
  host:SetScript("OnUpdate", function(_, elapsed)
    waited = waited + elapsed
    if waited < TICK then
      return
    end
    waited = 0
    if o.width then
      local before = host:GetHeight()
      if o.Layout(o.width) ~= before then
        Hub.Refresh()
      end
    end
  end)
  current = o
  return o
end

Hub.AddTab({ id = "overview", order = 10, build = build })

-- A catch, a new session or a changed option: the open tab shows it right away.
local function repaint()
  if current and current.host:IsVisible() and current.width then
    local before = current.host:GetHeight()
    if current.Layout(current.width) ~= before then
      Hub.Refresh()
    end
  end
end
FG.On("FG_FISHING_JOURNAL", repaint)
FG.On("FG_FISHING_CATCH", repaint)
FG.On("FG_FISHING_CHANGED", repaint)
FG.On("FG_LOCALE_CHANGED", repaint)
