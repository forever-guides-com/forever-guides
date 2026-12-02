-- Fishing helper, the floating tracker: a small movable window with the skill, the running session, the value per
-- hour with the goal bar and one line the contest fills (Tracker.SetContestLine). It takes the mouse and the key
-- of the binding only, joins no Tab ring and no Esc stack, and holds no protected frame, so it works in combat.
-- Options: trackerShown keeps it open, trackerAuto shows it while a session runs and hides it again when the
-- session ends or nothing was cast for AUTO_IDLE seconds.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local W, L, WS = FG.W, FG.L, FG.WindowStyle
local Stats, Goals, Price = fish.StatsLogic, fish.GoalsLogic, fish.Price

local Tracker = {}
fish.Tracker = Tracker

FG.AddLocale("enUS", {
  ["fish.track.title"] = "Fishing tracker",
  ["fish.track.skill"] = "Fishing %d / %d",
  ["fish.track.skill.bonus"] = "Fishing %d / %d (+%d)",
  ["fish.track.skill.none"] = "Fishing not learned",
  ["fish.track.session"] = "%s, %d catches, %s/h",
  ["fish.track.session.none"] = "No session running",
  ["fish.track.value.vendor"] = "Vendor/h: %s",
  ["fish.track.value.ah"] = "Auction/h: %s",
  ["fish.track.goal.done"] = "%s, reached",
  ["fish.track.close"] = "Hide tracker",
})
FG.AddLocale("deDE", {
  ["fish.track.title"] = "Angel-Tracker",
  ["fish.track.skill"] = "Angeln %d / %d",
  ["fish.track.skill.bonus"] = "Angeln %d / %d (+%d)",
  ["fish.track.skill.none"] = "Angeln nicht gelernt",
  ["fish.track.session"] = "%s, %d Fänge, %s/h",
  ["fish.track.session.none"] = "Keine Sitzung aktiv",
  ["fish.track.value.vendor"] = "Händler/h: %s",
  ["fish.track.value.ah"] = "AH/h: %s",
  ["fish.track.goal.done"] = "%s, erreicht",
  ["fish.track.close"] = "Tracker ausblenden",
})

Tracker.WIDTH = 240
-- A session without a cast for this long ends the automatic display.
Tracker.AUTO_IDLE = 300
local PAD, LINE_H, BAR_H, HEAD_H = 8, 15, 6, 20
local DASH = "\226\128\147"
local FRAME_KEY = "fishTracker"

local frame, contestLine
-- The tracker that came up on its own and the wish to keep it away until the session ends.
local autoShown, suppressed = false, false

local function game()
  return fish.Game
end

local function finite(v)
  return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

-- Content -------------------------------------------------------------------------------------------------------

-- The texts of the lines: { skill, session, value, goal = { text, fraction, done } | nil, contest }.
function Tracker.Snapshot()
  local g, now = game(), game().Epoch()
  local out = { contest = contestLine }
  local rank, max, modifier = g.SkillDetail()
  if rank then
    out.skill = (modifier or 0) > 0 and string.format(L["fish.track.skill.bonus"], rank, max, modifier)
      or string.format(L["fish.track.skill"], rank, max)
  else
    out.skill = L["fish.track.skill.none"]
  end
  local live = fish.Recorder.Session()
  local source = fish.Controller.Options().valueSource
  if live then
    local summary = Stats.Summary(live, Price.Fn(source), now)
    out.session = string.format(
      L["fish.track.session"],
      fish.TabStats.Clock(summary.duration),
      summary.catches,
      summary.perHour and string.format("%.1f", summary.perHour) or DASH
    )
    out.value = string.format(
      L["fish.track.value." .. (source == "ah" and "ah" or "vendor")],
      summary.valuePerHour and fish.TabStats.Money(summary.valuePerHour) or DASH
    )
  else
    out.session = L["fish.track.session.none"]
    out.value = string.format(
      L["fish.track.value." .. (source == "ah" and "ah" or "vendor")],
      DASH
    )
  end
  local goals = fish.TabStats.Goals()
  if goals[1] then
    local value, target, fraction, done = Goals.Progress(goals[1], fish.TabStats.LiveSet(now), Price.Fn(source), now)
    local text = fish.TabStats.GoalText(goals[1], math.floor(value), target)
    out.goal = { text = done and string.format(L["fish.track.goal.done"], text) or text, fraction = fraction, done = done }
  end
  return out
end

-- The line the contest owns, nil takes it away again.
function Tracker.SetContestLine(text)
  contestLine = type(text) == "string" and text ~= "" and text or nil
  if frame and frame:IsShown() then
    Tracker.Paint()
  end
end

-- Window ---------------------------------------------------------------------------------------------------------

local function store()
  local frames = FG.db and FG.db.frames
  if type(frames) ~= "table" then
    return nil
  end
  if type(frames[FRAME_KEY]) ~= "table" then
    frames[FRAME_KEY] = {}
  end
  return frames[FRAME_KEY]
end

local function savePosition()
  local saved = store()
  local left, top = frame:GetLeft(), frame:GetTop()
  if saved and finite(left) and finite(top) then
    local scale = frame:GetScale() or 1
    saved.x, saved.y = left * scale, top * scale
  end
end

local function place()
  local saved = store()
  frame:ClearAllPoints()
  if saved and finite(saved.x) and finite(saved.y) then
    local scale = frame:GetScale() or 1
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", saved.x / scale, saved.y / scale)
  else
    frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -220)
  end
end

local function applyLook()
  WS.Apply(frame, WS.Resolve("note", nil), frame.styleParts)
end

local function line(parent, color)
  local fs = W.Text(parent, { role = "small", color = color or "text" })
  fs:SetWordWrap(false)
  return fs
end

local function build()
  local f = CreateFrame("Frame", "FGFishingTracker", UIParent)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetSize(Tracker.WIDTH, 110)
  f.bg = W.Fill(f, "bg", 0.92)
  f.border = W.Border(f, "white", 0.25)
  f.title = W.Text(f, { key = "fish.track.title", role = "small", family = "heading", color = "heading" })
  f.close = W.Action(f, { icon = "close", size = 18, tooltip = "fish.track.close" })
  f.close:SetScript(
    "OnClick",
    FG.Wrap("fishing-tracker-close", function()
      Tracker.Hide()
    end)
  )
  f.skill = line(f)
  f.session = line(f)
  f.value = line(f)
  f.goal = line(f)
  f.bar = fish.JournalDetail.NewBar(f, BAR_H)
  f.contest = line(f, "accent")
  f:SetScript("OnDragStart", function(self)
    self:StartMoving()
  end)
  f:SetScript(
    "OnDragStop",
    FG.Wrap("fishing-tracker-move", function(self)
      self:StopMovingOrSizing()
      savePosition()
    end)
  )
  f.styleParts = { bg = { f.bg }, border = f.border }
  frame = f
  place()
  applyLook()
  return f
end

local function anchor(part, y)
  part:ClearAllPoints()
  part:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
  part:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
end

-- Fills the lines and sizes the window to the lines that are shown.
function Tracker.Paint()
  if not frame then
    return
  end
  local s = Tracker.Snapshot()
  frame.title:ClearAllPoints()
  frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -4)
  frame.title:SetPoint("RIGHT", frame.close, "LEFT", -4, 0)
  frame.close:ClearAllPoints()
  frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -2)
  local y = HEAD_H + 2
  for _, name in ipairs({ "skill", "session", "value" }) do
    frame[name]:SetText(s[name])
    anchor(frame[name], y)
    y = y + LINE_H
  end
  frame.goal:SetShown(s.goal ~= nil)
  frame.bar:SetShown(s.goal ~= nil)
  if s.goal then
    frame.goal:SetText(s.goal.text)
    anchor(frame.goal, y)
    y = y + LINE_H
    frame.bar:ClearAllPoints()
    frame.bar:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
    frame.bar:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
    frame.bar:SetShare(s.goal.fraction * 100)
    y = y + BAR_H + 4
  end
  frame.contest:SetShown(s.contest ~= nil)
  if s.contest then
    frame.contest:SetText(s.contest)
    anchor(frame.contest, y)
    y = y + LINE_H
  end
  frame:SetHeight(y + PAD - 2)
end

-- Public ---------------------------------------------------------------------------------------------------------

function Tracker.IsShown()
  return frame ~= nil and frame:IsShown()
end

local function open()
  frame = frame or build()
  frame:Show()
  Tracker.Paint()
end

-- Shows the tracker and keeps it open (the option trackerShown).
function Tracker.Show()
  autoShown, suppressed = false, false
  fish.Controller.Set("trackerShown", true)
  open()
end

function Tracker.Hide()
  if autoShown then
    suppressed = true
  end
  autoShown = false
  fish.Controller.Set("trackerShown", false)
  if frame then
    frame:Hide()
  end
end

function Tracker.Toggle()
  if Tracker.IsShown() then
    Tracker.Hide()
  else
    Tracker.Show()
  end
end

-- Brings the window in line with the options and the session; called every second and on every fishing event.
function Tracker.Tick()
  local options = fish.Controller.Options()
  local live = fish.Recorder.Session()
  local running = live ~= nil and game().Epoch() - live.last <= Tracker.AUTO_IDLE
  if not running then
    suppressed = false
  end
  local auto = options.trackerAuto == true and running and not suppressed
  local want = options.trackerShown == true or auto
  if want and not Tracker.IsShown() then
    autoShown = options.trackerShown ~= true
    open()
  elseif not want and Tracker.IsShown() then
    autoShown = false
    frame:Hide()
  elseif want and options.trackerShown == true then
    autoShown = false
  end
  if Tracker.IsShown() then
    Tracker.Paint()
  end
end

local ticker = CreateFrame("Frame")
local waited = 0
ticker:SetScript(
  "OnUpdate",
  FG.Wrap("fishing-tracker-tick", function(_, elapsed)
    waited = waited + elapsed
    if waited >= 1 then
      waited = 0
      Tracker.Tick()
    end
  end)
)

local function tick()
  if fish.ready then
    FG.Safe("fishing-tracker", Tracker.Tick)
  end
end
FG.On("FG_FISHING_CHANGED", tick)
FG.On("FG_FISHING_JOURNAL", tick)
FG.On("FG_FISHING_CATCH", tick)
FG.On("FG_LOCALE_CHANGED", function()
  Tracker.Paint()
end)

-- What the tests look at.
function Tracker.Frame()
  return frame
end
