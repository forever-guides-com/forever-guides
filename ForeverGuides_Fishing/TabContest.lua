-- Fishing helper, the tab "Contest" of the fishing page: the setup of a new contest, the invitation, the live
-- leaderboard, the result with the podium and the history with the comparison. The state and the board come from
-- fish.Contest (ContestComm.lua); this file only draws them and asks the one-line consent before the first start
-- or join. While a contest is invited, counting down or running it also owns the banner above every tab, the
-- contest line of the tracker and a one second ticker. This file replaces the temporary tab of Hub.lua.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG
local W, L, K, Theme = FG.W, FG.L, FG.PageKit, FG.Theme
local Hub = fish.Hub

local T = {}
fish.TabContest = T

FG.AddLocale("enUS", {
  ["fish.contest.title.setup"] = "New contest",
  ["fish.contest.title.invite"] = "Invitation",
  ["fish.contest.title.run"] = "Contest",
  ["fish.contest.title.history"] = "History",
  ["fish.contest.dur"] = "Duration",
  ["fish.contest.dur.10"] = "10 min",
  ["fish.contest.dur.15"] = "15 min",
  ["fish.contest.dur.30"] = "30 min",
  ["fish.contest.dur.60"] = "60 min",
  ["fish.contest.dur.90"] = "90 min",
  ["fish.contest.dur.custom"] = "Custom",
  ["fish.contest.dur.minutes"] = "Minutes",
  ["fish.contest.durfmt"] = "%d min",
  ["fish.contest.mode"] = "Scoring",
  ["fish.contest.mode.count"] = "Most fish",
  ["fish.contest.mode.value"] = "Value",
  ["fish.contest.mode.fish"] = "Specific fish",
  ["fish.contest.mode.rare"] = "Rarest catches",
  ["fish.contest.mode.fishNamed"] = "Specific fish: %s",
  ["fish.contest.modehint.count"] = "Every fish counts once.",
  ["fish.contest.modehint.value"] = "The vendor value of your catches decides.",
  ["fish.contest.modehint.fish"] = "Only the fish you pick counts.",
  ["fish.contest.modehint.rare"] = "Rarer fish score more by their base chance: 1 point from 10 % and up, 3 points from 2 to 10 %, 10 points from 0.5 to 2 % and 25 points below 0.5 %.",
  ["fish.contest.lead"] = "Start in",
  ["fish.contest.lead.30"] = "30 s",
  ["fish.contest.lead.60"] = "1 min",
  ["fish.contest.lead.120"] = "2 min",
  ["fish.contest.fishSearch"] = "Search fish",
  ["fish.contest.picked"] = "Fish: %s",
  ["fish.contest.start"] = "Start contest",
  ["fish.contest.summary.title"] = "Summary",
  ["fish.contest.summary.when"] = "%s, start in %s",
  ["fish.contest.summary.mode"] = "Scoring: %s",
  ["fish.contest.group.in"] = "In a group: %d players",
  ["fish.contest.clock.countdown"] = "until start",
  ["fish.contest.clock.running"] = "left",
  ["fish.contest.hcol.date"] = "Date",
  ["fish.contest.hcol.dur"] = "Duration",
  ["fish.contest.hcol.mode"] = "Scoring",
  ["fish.contest.hcol.winner"] = "Winner",
  ["fish.contest.hcol.place"] = "Your place",
  ["fish.contest.history.place"] = "%s of %d, %s",
  ["fish.contest.reason.group"] = "You need a group to start a contest.",
  ["fish.contest.err.group"] = "You need a group to start a contest.",
  ["fish.contest.err.busy"] = "A contest is already on.",
  ["fish.contest.err.mode"] = "Pick a scoring.",
  ["fish.contest.err.dur"] = "Pick a duration between 1 and 360 minutes.",
  ["fish.contest.err.target"] = "Pick a fish from the list first.",
  ["fish.contest.err.combat"] = "Not possible in combat.",
  ["fish.contest.err.send"] = "The message could not be sent. Try again in a moment.",
  ["fish.contest.err.none"] = "There is no earlier contest to repeat.",
  ["fish.contest.err.phase"] = "The contest is not running.",
  ["fish.contest.err.host"] = "Only the host can do this.",
  ["fish.contest.err.other"] = "That did not work.",
  ["fish.contest.consent.title"] = "Share catches with the group",
  ["fish.contest.consent.text"] = "Your catch counts go to your group while the contest runs. You can switch this off in the Share tab.",
  ["fish.contest.consent.yes"] = "Share and continue",
  ["fish.contest.invite.text"] = "%s starts: %s, %s, start in %s",
  ["fish.contest.invite.late"] = "%s has started: %s, %s, %s left",
  ["fish.contest.toast.invite"] = "%s invites you to a contest: %s, %s. Open the Contest tab to join.",
  ["fish.contest.toast.busy"] = "%s started a contest. You are in another one.",
  ["fish.contest.join"] = "Join",
  ["fish.contest.decline"] = "Decline",
  ["fish.contest.leave"] = "Leave",
  ["fish.contest.endnow"] = "End contest",
  ["fish.contest.rematch"] = "New round (same rules)",
  ["fish.contest.reset"] = "Reset",
  ["fish.contest.cancelled"] = "The contest was cancelled.",
  ["fish.contest.mismatch"] = "Version mismatch. Update the add-on to take part.",
  ["fish.contest.head.countdown"] = "%s, %s, host %s",
  ["fish.contest.head.running"] = "%s, %s, host %s",
  ["fish.contest.head.ended"] = "Finished: %s, %s, host %s",
  ["fish.contest.you"] = "You",
  ["fish.contest.col.rank"] = "#",
  ["fish.contest.col.name"] = "Player",
  ["fish.contest.col.catches"] = "Catches",
  ["fish.contest.col.vendor"] = "Vendor value",
  ["fish.contest.col.ah"] = "AH value (est.)",
  ["fish.contest.col.points"] = "Points",
  ["fish.contest.col.last"] = "Last",
  ["fish.contest.col.status"] = "Status",
  ["fish.contest.sort.on"] = "Sorted by %s, %s. Click to reverse.",
  ["fish.contest.sort.off"] = "Sort by %s.",
  ["fish.contest.sort.asc"] = "ascending",
  ["fish.contest.sort.desc"] = "descending",
  ["fish.contest.glyph.asc"] = " ^",
  ["fish.contest.glyph.desc"] = " v",
  ["fish.contest.tip.vendor"] = "The reported fish valued with the vendor prices your game knows.",
  ["fish.contest.tip.ah"] = "An estimate. The reported fish are valued with the auction prices known to your own add-on, so other players may see other values. A question mark means some prices are unknown.",
  ["fish.contest.tip.points"] = "The points of the contest scoring. They decide the place.",
  ["fish.contest.total"] = "Total, %d players",
  ["fish.contest.flag"] = "\226\154\160 unusual",
  ["fish.contest.flag.rate"] = "More than 8 catches per minute.",
  ["fish.contest.flag.jump"] = "More catches than the time allows.",
  ["fish.contest.flag.mismatch"] = "A different add-on version.",
  ["fish.contest.silent"] = "\226\154\160 silent %s",
  ["fish.contest.silent.tip"] = "No report for more than 60 seconds. The player may be offline or busy.",
  ["fish.contest.final"] = "Final",
  ["fish.contest.live"] = "Live",
  ["fish.contest.ago"] = "%s ago",
  ["fish.contest.tip.line"] = "%d catches, vendor %s, auction %s, points %s",
  ["fish.contest.tip.hidden"] = "Last report: %s. Status: %s.",
  ["fish.contest.detail"] = "Catches: %s",
  ["fish.contest.detail.none"] = "Nothing caught yet.",
  ["fish.contest.empty"] = "Nobody has reported yet.",
  ["fish.contest.footer"] = "Players without the add-on cannot be counted. Fair play: everybody reports only their own catches.",
  ["fish.contest.combat"] = "The report is sent after the fight.",
  ["fish.contest.podium"] = "%d. %s: %s",
  ["fish.contest.history.none"] = "No contest finished yet.",
  ["fish.contest.history.close"] = "Close the table",
  ["fish.contest.compare"] = "Compare",
  ["fish.contest.compare.stop"] = "Stop comparing",
  ["fish.contest.compare.hint"] = "Pick two contests from the list.",
  ["fish.contest.compare.head"] = "A: %s | B: %s",
  ["fish.contest.compare.modes"] = "The scoring differs, so the points are not comparable.",
  ["fish.contest.cmp.rank"] = "Place",
  ["fish.contest.cmp.points"] = "Points",
  ["fish.contest.cmp.catches"] = "Catches",
  ["fish.contest.cmp.vendor"] = "Vendor value",
  ["fish.contest.cmp.ah"] = "AH value",
  ["fish.contest.cmp.players"] = "Players",
  ["fish.contest.cmp.dur"] = "Duration",
  ["fish.contest.best"] = "Personal best",
  ["fish.contest.best.line"] = "%s: %s with %d catches",
  ["fish.contest.dateFmt"] = "%m/%d %H:%M",
  ["fish.contest.banner.running"] = "Contest on: %s, %s left, place %s/%d",
  ["fish.contest.banner.invite"] = "%s invites you: %s, start in %s",
  ["fish.contest.banner.countdown"] = "Contest starts in %s: %s",
  ["fish.contest.banner.view"] = "View",
  ["fish.contest.tracker.running"] = "Contest: place %s/%d \194\183 %s",
  ["fish.contest.tracker.countdown"] = "Contest: start in %s",
})
FG.AddLocale("deDE", {
  ["fish.contest.title.setup"] = "Neuer Wettbewerb",
  ["fish.contest.title.invite"] = "Einladung",
  ["fish.contest.title.run"] = "Wettbewerb",
  ["fish.contest.title.history"] = "Verlauf",
  ["fish.contest.dur"] = "Dauer",
  ["fish.contest.dur.10"] = "10 Min.",
  ["fish.contest.dur.15"] = "15 Min.",
  ["fish.contest.dur.30"] = "30 Min.",
  ["fish.contest.dur.60"] = "60 Min.",
  ["fish.contest.dur.90"] = "90 Min.",
  ["fish.contest.dur.custom"] = "Eigene",
  ["fish.contest.dur.minutes"] = "Minuten",
  ["fish.contest.durfmt"] = "%d Min.",
  ["fish.contest.mode"] = "Wertung",
  ["fish.contest.mode.count"] = "Meiste Fische",
  ["fish.contest.mode.value"] = "Wert",
  ["fish.contest.mode.fish"] = "Bestimmter Fisch",
  ["fish.contest.mode.rare"] = "Seltenste Fänge",
  ["fish.contest.mode.fishNamed"] = "Bestimmter Fisch: %s",
  ["fish.contest.modehint.count"] = "Jeder Fisch zählt einmal.",
  ["fish.contest.modehint.value"] = "Der Händlerwert deiner Fänge entscheidet.",
  ["fish.contest.modehint.fish"] = "Nur der gewählte Fisch zählt.",
  ["fish.contest.modehint.rare"] = "Seltenere Fische bringen mehr Punkte, nach ihrer Grundchance: 1 Punkt ab 10 %, 3 Punkte von 2 bis 10 %, 10 Punkte von 0,5 bis 2 % und 25 Punkte unter 0,5 %.",
  ["fish.contest.lead"] = "Start in",
  ["fish.contest.lead.30"] = "30 Sek.",
  ["fish.contest.lead.60"] = "1 Min.",
  ["fish.contest.lead.120"] = "2 Min.",
  ["fish.contest.fishSearch"] = "Fisch suchen",
  ["fish.contest.picked"] = "Fisch: %s",
  ["fish.contest.start"] = "Wettbewerb starten",
  ["fish.contest.summary.title"] = "Zusammenfassung",
  ["fish.contest.summary.when"] = "%s, Start in %s",
  ["fish.contest.summary.mode"] = "Wertung: %s",
  ["fish.contest.group.in"] = "In Gruppe: %d Spieler",
  ["fish.contest.clock.countdown"] = "bis zum Start",
  ["fish.contest.clock.running"] = "verbleibend",
  ["fish.contest.hcol.date"] = "Datum",
  ["fish.contest.hcol.dur"] = "Dauer",
  ["fish.contest.hcol.mode"] = "Wertung",
  ["fish.contest.hcol.winner"] = "Sieger",
  ["fish.contest.hcol.place"] = "Dein Platz",
  ["fish.contest.history.place"] = "%s von %d, %s",
  ["fish.contest.reason.group"] = "Für einen Wettbewerb brauchst du eine Gruppe.",
  ["fish.contest.err.group"] = "Für einen Wettbewerb brauchst du eine Gruppe.",
  ["fish.contest.err.busy"] = "Es läuft schon ein Wettbewerb.",
  ["fish.contest.err.mode"] = "Wähle eine Wertung.",
  ["fish.contest.err.dur"] = "Wähle eine Dauer zwischen 1 und 360 Minuten.",
  ["fish.contest.err.target"] = "Wähle zuerst einen Fisch aus der Liste.",
  ["fish.contest.err.combat"] = "Im Kampf nicht möglich.",
  ["fish.contest.err.send"] = "Die Nachricht ging nicht raus. Versuche es gleich noch einmal.",
  ["fish.contest.err.none"] = "Es gibt keinen früheren Wettbewerb zum Wiederholen.",
  ["fish.contest.err.phase"] = "Der Wettbewerb läuft nicht.",
  ["fish.contest.err.host"] = "Das kann nur der Gastgeber.",
  ["fish.contest.err.other"] = "Das hat nicht geklappt.",
  ["fish.contest.consent.title"] = "Fänge mit der Gruppe teilen",
  ["fish.contest.consent.text"] = "Deine Fangzahlen gehen an deine Gruppe, solange der Wettbewerb läuft. Du kannst das im Tab Teilen ausschalten.",
  ["fish.contest.consent.yes"] = "Teilen und weiter",
  ["fish.contest.invite.text"] = "%s startet: %s, %s, Start in %s",
  ["fish.contest.invite.late"] = "%s hat gestartet: %s, %s, noch %s",
  ["fish.contest.toast.invite"] = "%s lädt zu einem Wettbewerb ein: %s, %s. Öffne den Tab Wettbewerb zum Mitmachen.",
  ["fish.contest.toast.busy"] = "%s hat einen Wettbewerb gestartet. Du bist in einem anderen.",
  ["fish.contest.join"] = "Mitmachen",
  ["fish.contest.decline"] = "Ablehnen",
  ["fish.contest.leave"] = "Verlassen",
  ["fish.contest.endnow"] = "Beenden",
  ["fish.contest.rematch"] = "Neue Runde (gleiche Regeln)",
  ["fish.contest.reset"] = "Zurücksetzen",
  ["fish.contest.cancelled"] = "Der Wettbewerb wurde abgebrochen.",
  ["fish.contest.mismatch"] = "Version passt nicht. Aktualisiere das Addon, um mitzumachen.",
  ["fish.contest.head.countdown"] = "%s, %s, Gastgeber %s",
  ["fish.contest.head.running"] = "%s, %s, Gastgeber %s",
  ["fish.contest.head.ended"] = "Beendet: %s, %s, Gastgeber %s",
  ["fish.contest.you"] = "Du",
  ["fish.contest.col.rank"] = "#",
  ["fish.contest.col.name"] = "Spieler",
  ["fish.contest.col.catches"] = "Fänge",
  ["fish.contest.col.vendor"] = "Händlerwert",
  ["fish.contest.col.ah"] = "AH-Wert (Schätzung)",
  ["fish.contest.col.points"] = "Punkte",
  ["fish.contest.col.last"] = "Zuletzt",
  ["fish.contest.col.status"] = "Stand",
  ["fish.contest.sort.on"] = "Sortiert nach %s, %s. Klicken kehrt um.",
  ["fish.contest.sort.off"] = "Nach %s sortieren.",
  ["fish.contest.sort.asc"] = "aufsteigend",
  ["fish.contest.sort.desc"] = "absteigend",
  ["fish.contest.glyph.asc"] = " ^",
  ["fish.contest.glyph.desc"] = " v",
  ["fish.contest.tip.vendor"] = "Die gemeldeten Fische, bewertet mit den Händlerpreisen, die dein Spiel kennt.",
  ["fish.contest.tip.ah"] = "Eine Schätzung. Die gemeldeten Fische werden mit den Auktionspreisen bewertet, die dein eigenes Addon kennt. Andere Spieler sehen deshalb andere Werte. Ein Fragezeichen heißt, dass manche Preise fehlen.",
  ["fish.contest.tip.points"] = "Die Punkte der Wettbewerbswertung. Sie entscheiden über den Platz.",
  ["fish.contest.total"] = "Gesamt, %d Spieler",
  ["fish.contest.flag"] = "\226\154\160 ungewöhnlich",
  ["fish.contest.flag.rate"] = "Mehr als 8 Fänge pro Minute.",
  ["fish.contest.flag.jump"] = "Mehr Fänge, als die Zeit erlaubt.",
  ["fish.contest.flag.mismatch"] = "Eine andere Addon-Version.",
  ["fish.contest.silent"] = "\226\154\160 still %s",
  ["fish.contest.silent.tip"] = "Seit über 60 Sekunden keine Meldung. Der Spieler ist vielleicht offline oder beschäftigt.",
  ["fish.contest.final"] = "Endstand",
  ["fish.contest.live"] = "Live",
  ["fish.contest.ago"] = "vor %s",
  ["fish.contest.tip.line"] = "%d Fänge, Händler %s, Auktion %s, Punkte %s",
  ["fish.contest.tip.hidden"] = "Letzte Meldung: %s. Stand: %s.",
  ["fish.contest.detail"] = "Fänge: %s",
  ["fish.contest.detail.none"] = "Noch nichts gefangen.",
  ["fish.contest.empty"] = "Noch hat niemand gemeldet.",
  ["fish.contest.footer"] = "Teilnehmer ohne Addon können nicht gezählt werden. Fair-Play: jeder meldet nur eigene Fänge.",
  ["fish.contest.combat"] = "Meldung wird nach dem Kampf gesendet.",
  ["fish.contest.podium"] = "%d. %s: %s",
  ["fish.contest.history.none"] = "Noch kein Wettbewerb beendet.",
  ["fish.contest.history.close"] = "Tabelle schließen",
  ["fish.contest.compare"] = "Vergleichen",
  ["fish.contest.compare.stop"] = "Vergleich beenden",
  ["fish.contest.compare.hint"] = "Wähle zwei Wettbewerbe aus der Liste.",
  ["fish.contest.compare.head"] = "A: %s | B: %s",
  ["fish.contest.compare.modes"] = "Die Wertung ist verschieden, die Punkte sind nicht vergleichbar.",
  ["fish.contest.cmp.rank"] = "Platz",
  ["fish.contest.cmp.points"] = "Punkte",
  ["fish.contest.cmp.catches"] = "Fänge",
  ["fish.contest.cmp.vendor"] = "Händlerwert",
  ["fish.contest.cmp.ah"] = "AH-Wert",
  ["fish.contest.cmp.players"] = "Spieler",
  ["fish.contest.cmp.dur"] = "Dauer",
  ["fish.contest.best"] = "Persönlicher Bestwert",
  ["fish.contest.best.line"] = "%s: %s mit %d Fängen",
  ["fish.contest.dateFmt"] = "%d.%m. %H:%M",
  ["fish.contest.banner.running"] = "Wettbewerb läuft: %s, noch %s, Platz %s/%d",
  ["fish.contest.banner.invite"] = "%s lädt ein: %s, Start in %s",
  ["fish.contest.banner.countdown"] = "Wettbewerb startet in %s: %s",
  ["fish.contest.banner.view"] = "Ansehen",
  ["fish.contest.tracker.running"] = "Wettbewerb: Platz %s/%d \194\183 %s",
  ["fish.contest.tracker.countdown"] = "Wettbewerb: Start in %s",
})

local DASH = "\226\128\147"
local NARROW = 560
local GAP = Theme.space.lg
local ROW_H, HEAD_H, BAR_H = 22, 26, 8
local DURATIONS = { "10", "15", "30", "60", "90", "custom" }
local LEADS = { "30", "60", "120" }
local MODES = { "count", "value", "fish", "rare" }
local MAX_MINUTES = 360
local ACTIVE = { invited = true, countdown = true, running = true }

local function contest()
  return fish.Contest
end

local function game()
  return fish.Game
end

-- Pure helpers -----------------------------------------------------------------------------------------------------

-- "1:05:09" or "5:09".
function T.Clock(secs)
  secs = math.max(0, math.floor(tonumber(secs) or 0))
  local h, m, s = math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60
  if h > 0 then
    return string.format("%d:%02d:%02d", h, m, s)
  end
  return string.format("%d:%02d", m, s)
end

function T.Money(copper)
  return FG.CostLogic.Format(copper) or "0"
end

local function fishName(id)
  local g = game()
  return g and g.FishName and g.FishName(id) or tostring(id)
end

-- The scoring as words; a contest for one fish names the fish.
function T.ModeText(mode, target)
  if mode == "fish" and target then
    return string.format(L["fish.contest.mode.fishNamed"], fishName(target))
  end
  return L["fish.contest.mode." .. tostring(mode)] or tostring(mode)
end

function T.DurText(secs)
  return string.format(L["fish.contest.durfmt"], math.floor((tonumber(secs) or 0) / 60 + 0.5))
end

-- Points as the viewer reads them: the value mode counts copper.
function T.PointsText(mode, points)
  points = tonumber(points) or 0
  if mode == "value" then
    return T.Money(points)
  end
  return tostring(points)
end

-- Seconds of the chosen duration; the custom one is typed in whole minutes. nil for anything out of range.
function T.Seconds(id, typed)
  local minutes
  if id == "custom" then
    local text = type(typed) == "string" and typed:match("^%s*(%d+)%s*$") or nil
    minutes = text and tonumber(text)
  else
    minutes = tonumber(id)
  end
  if not minutes or minutes < 1 or minutes > MAX_MINUTES then
    return nil
  end
  return minutes * 60
end

-- Members of the group including the player; 0 outside a group.
function T.GroupSize()
  local f = rawget(_G, "GetNumGroupMembers")
  return type(f) == "function" and tonumber(f()) or 0
end

function T.InGroup()
  local f = rawget(_G, "IsInGroup")
  return type(f) == "function" and f() == true
end

-- True when the group consent of the contest is on in both directions.
function T.Consented()
  local C = FG.Consent
  return C ~= nil and C.Allows("fishContest", "send", "group") and C.Allows("fishContest", "receive", "group")
end

-- Runs `action` at once when the consent is on, otherwise after the one-line confirm. Start and Join switch the
-- consent on themselves, so nothing is switched before the player said yes.
function T.Ask(action)
  if T.Consented() or not FG.Dialogs then
    action()
    return
  end
  FG.Dialogs.Confirm("fish.contest.consent.title", "fish.contest.consent.text", action, nil, {
    yesKey = "fish.contest.consent.yes",
  })
end

local function errText(reason)
  return L["fish.contest.err." .. tostring(reason)] or L["fish.contest.err.other"]
end

-- Columns of the table. `asc` is the natural direction of the first click: numbers high to low, names and
-- places from the start.
local COLS = {
  { id = "rank", w = 30, asc = true },
  { id = "name", flex = true, asc = true },
  { id = "catches", w = 60, right = true },
  { id = "vendor", w = 92, right = true },
  { id = "ah", w = 118, right = true },
  { id = "points", w = 74, right = true },
  { id = "last", w = 70, right = true, wideOnly = true },
  { id = "status", w = 112, wideOnly = true },
}
T.COLUMNS = COLS

-- The columns shown at a width and their x and width; the name takes what the fixed columns leave.
function T.Columns(width)
  local gap = Theme.space.sm
  local wide = width >= NARROW
  local shown, fixed = {}, 0
  for _, col in ipairs(COLS) do
    if wide or not col.wideOnly then
      shown[#shown + 1] = col
      fixed = fixed + (col.w or 0) + gap
    end
  end
  local flex = math.max(70, width - fixed)
  local out, x = {}, 0
  for _, col in ipairs(shown) do
    local w = col.flex and flex or col.w
    out[#out + 1] = { id = col.id, x = x, w = w, right = col.right, asc = col.asc }
    x = x + w + gap
  end
  return out, wide
end

-- The column that is sorted when the player did not pick one: the scoring of the mode.
function T.DefaultSort(mode)
  return mode == "value" and "vendor" or (mode == "count" and "catches" or "points")
end

local function severity(row, live)
  if row.flags and next(row.flags) then
    return 2
  end
  return live and row.silent and 1 or 0
end

-- A sorted copy of the rows. id is a column id; `reverse` flips the natural order of the column.
function T.Sort(rows, id, reverse)
  local out = {}
  for i, row in ipairs(rows) do
    out[i] = row
  end
  local function byRank(a, b)
    if (a.rank or 0) ~= (b.rank or 0) then
      return (a.rank or 0) < (b.rank or 0)
    end
    return tostring(a.name):lower() < tostring(b.name):lower()
  end
  local function number(key)
    return function(a, b)
      if (a[key] or 0) ~= (b[key] or 0) then
        return (a[key] or 0) > (b[key] or 0)
      end
      return byRank(a, b)
    end
  end
  local cmp = byRank
  if id == "name" then
    cmp = function(a, b)
      return tostring(a.name):lower() < tostring(b.name):lower()
    end
  elseif id == "catches" or id == "vendor" or id == "ah" or id == "points" then
    cmp = number(id)
  elseif id == "last" then
    cmp = number("at")
  elseif id == "status" then
    cmp = function(a, b)
      local sa, sb = severity(a, true), severity(b, true)
      if sa ~= sb then
        return sa > sb
      end
      return byRank(a, b)
    end
  end
  table.sort(out, cmp)
  if reverse then
    for i = 1, math.floor(#out / 2) do
      out[i], out[#out + 1 - i] = out[#out + 1 - i], out[i]
    end
  end
  return out
end

-- The status of a row as words with a glyph: unusual, silent, final or live. Second value: a colour token.
function T.Status(row, now, ended)
  if row.flags and next(row.flags) then
    return L["fish.contest.flag"], "warning"
  end
  if not ended and row.silent then
    local gone = row.at and math.max(0, now - row.at) or 0
    return string.format(L["fish.contest.silent"], T.Clock(gone)), "warning"
  end
  if ended or row.final then
    return L["fish.contest.final"], "textSecondary"
  end
  return L["fish.contest.live"], "textSecondary"
end

local function lastText(row, now)
  if not row.at then
    return DASH
  end
  return string.format(L["fish.contest.ago"], T.Clock(now - row.at))
end

local function ahText(row)
  if (row.ahUnknown or 0) > 0 then
    return (row.ah or 0) > 0 and (T.Money(row.ah) .. " ?") or DASH
  end
  return T.Money(row.ah or 0)
end

-- The per-fish counts of a row, biggest first, at most eight kinds.
function T.Detail(row)
  local list = {}
  for id, count in pairs(row.items or {}) do
    list[#list + 1] = { id = id, count = count }
  end
  if #list == 0 then
    return L["fish.contest.detail.none"]
  end
  table.sort(list, function(a, b)
    if a.count ~= b.count then
      return a.count > b.count
    end
    return a.id < b.id
  end)
  local parts = {}
  for i = 1, math.min(8, #list) do
    parts[i] = fishName(list[i].id) .. " x" .. list[i].count
  end
  if #list > 8 then
    parts[#parts + 1] = "+" .. (#list - 8)
  end
  return string.format(L["fish.contest.detail"], table.concat(parts, ", "))
end

-- The tooltip text of a row: the figures, the hidden columns of a narrow table, the flags and the fish.
function T.RowTip(row, ctx)
  local lines = {
    string.format(
      L["fish.contest.tip.line"],
      row.catches or 0,
      T.Money(row.vendor or 0),
      ahText(row),
      T.PointsText(ctx.mode, row.points)
    ),
  }
  if ctx.narrow then
    local status = T.Status(row, ctx.now, ctx.ended)
    lines[#lines + 1] = string.format(L["fish.contest.tip.hidden"], lastText(row, ctx.now), status)
  end
  for key in pairs(row.flags or {}) do
    lines[#lines + 1] = L["fish.contest.flag." .. key] or key
  end
  if not ctx.ended and row.silent then
    lines[#lines + 1] = L["fish.contest.silent.tip"]
  end
  lines[#lines + 1] = T.Detail(row)
  return table.concat(lines, "\n")
end

-- The own place and the number of players of a live board.
local function placeOf()
  local rows, totals = contest().Board("points")
  for _, row in ipairs(rows) do
    if row.me then
      return row.rank, totals.players
    end
  end
  return nil, totals.players
end

function T.BannerText(s, rank, players)
  if s.phase == "invited" then
    if s.untilStart > 0 then
      return string.format(L["fish.contest.banner.invite"], s.host or DASH, T.ModeText(s.mode, s.target), T.Clock(s.untilStart))
    end
    return string.format(L["fish.contest.invite.late"], s.host or DASH, T.ModeText(s.mode, s.target), T.DurText(s.dur), T.Clock(s.remaining))
  elseif s.phase == "countdown" then
    return string.format(L["fish.contest.banner.countdown"], T.Clock(s.untilStart), T.ModeText(s.mode, s.target))
  elseif s.phase == "running" then
    return string.format(
      L["fish.contest.banner.running"],
      T.ModeText(s.mode, s.target),
      T.Clock(s.remaining),
      rank and tostring(rank) or "?",
      players or 0
    )
  end
end

function T.TrackerText(s, rank, players)
  if s.phase == "countdown" then
    return string.format(L["fish.contest.tracker.countdown"], T.Clock(s.untilStart))
  elseif s.phase == "running" then
    return string.format(L["fish.contest.tracker.running"], rank and tostring(rank) or "?", players or 0, T.Clock(s.remaining))
  end
end

local function stamp(time)
  local format = rawget(_G, "date")
  return type(format) == "function" and format(L["fish.contest.dateFmt"], time) or tostring(time)
end

-- The value of a comparison row as text.
function T.CompareValue(key, v)
  if v == nil then
    return DASH
  elseif key == "vendor" or key == "ah" then
    return T.Money(v)
  elseif key == "dur" then
    return T.DurText(v)
  end
  return tostring(v)
end

-- Lines "Place: 2 | 3 | +1" of the comparison of two summaries (ContestLogic.Compare).
function T.CompareLines(cmp)
  local out = {}
  for _, row in ipairs(cmp and cmp.rows or {}) do
    local diff = DASH
    if row.diff then
      local sign = row.diff > 0 and "+" or (row.diff < 0 and "-" or "")
      local amount = math.abs(row.diff)
      diff = sign .. ((row.key == "vendor" or row.key == "ah") and T.Money(amount) or T.CompareValue(row.key, amount))
    end
    out[#out + 1] = string.format(
      "%s: %s | %s | %s",
      L["fish.contest.cmp." .. row.key],
      T.CompareValue(row.key, row.a),
      T.CompareValue(row.key, row.b),
      diff
    )
  end
  return out
end

-- Small widgets --------------------------------------------------------------------------------------------------------

local function flow(body, x, width, parts, y0)
  local y = y0 or 0
  for _, part in ipairs(parts) do
    if part:IsShown() then
      part:ClearAllPoints()
      part:SetPoint("TOPLEFT", body, "TOPLEFT", x, -y)
      local h
      if part:GetObjectType() == "FontString" then
        h = W.FitLabel(part, width)
      elseif part.fgFixed then
        h = part:GetHeight()
      else
        part:SetWidth(width)
        h = part.fgGridLayout and part:fgGridLayout(width) or (part.fgLayout and part:fgLayout(width)) or part:GetHeight()
      end
      y = y + h + Theme.space.sm
    end
  end
  return math.max(y0 or 0, y - Theme.space.sm)
end

local function button(parent, key, onClick, width, variant)
  local b = W.Button(parent, { key = key, width = width, onClick = onClick, variant = variant })
  b.fgFixed = true
  return b
end

local function note(parent, color)
  return W.Text(parent, { role = "ui", color = color or "textSecondary", wrap = true })
end

local function newBar(parent)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(BAR_H)
  bar.track = bar:CreateTexture(nil, "BACKGROUND")
  bar.track:SetAllPoints()
  bar.fill = bar:CreateTexture(nil, "ARTWORK")
  bar.fill:SetPoint("TOPLEFT")
  bar.fill:SetPoint("BOTTOMLEFT")
  FG.Bind(bar, function(self)
    self.track:SetColorTexture(Theme.color("surface3", 1))
    self.fill:SetColorTexture(Theme.color("accent", 1))
  end)
  function bar:SetFraction(f, width)
    f = math.max(0, math.min(1, f or 0))
    self:SetWidth(width)
    self.fill:SetWidth(math.max(1, math.floor(width * f)))
    self.fill:SetShown(f > 0)
  end
  return bar
end

-- The table -----------------------------------------------------------------------------------------------------------
-- One component for the live board, the result and a contest of the history. `data` = { rows, totals, mode, now,
-- ended, sortId, reverse, onSort, expanded, onToggle }.

local function sortGlyph(col, o)
  local natural = col.asc == true
  local up = natural ~= (o.reverse == true)
  return L[up and "fish.contest.glyph.asc" or "fish.contest.glyph.desc"]
end

local function newTable(parent)
  local t = CreateFrame("Frame", nil, parent)
  t.heads, t.rows = {}, {}
  for _, col in ipairs(COLS) do
    local b = W.Button(t, { text = "", variant = "ghost", height = HEAD_H, wrap = "fish-contest-sort" })
    b.label:SetJustifyH(col.right and "RIGHT" or "LEFT")
    b.fgId = "fish-contest-sort-" .. col.id
    b.fgCol = col
    b:HookScript("OnEnter", function(self)
      local d = t.data
      if d then
        FG.ShowTooltip(self, T.HeadTip(col.id, d))
      end
    end)
    b:HookScript("OnLeave", FG.HideTooltip)
    t.heads[col.id] = b
  end
  t.totals = CreateFrame("Frame", nil, t)
  t.totals.cells = {}
  for _, col in ipairs(COLS) do
    local fs = W.Text(t.totals, { role = "ui", color = "heading", justify = col.right and "RIGHT" or "LEFT" })
    t.totals.cells[col.id] = fs
  end
  t.empty = note(t)
  t.empty:SetText(L["fish.contest.empty"])
  FG.On("FG_LOCALE_CHANGED", function()
    t.empty:SetText(L["fish.contest.empty"])
  end)

  local function newRow()
    local row = CreateFrame("Button", nil, t)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.cells = {}
    for _, col in ipairs(COLS) do
      row.cells[col.id] = W.Text(row, { role = "ui", color = "text", justify = col.right and "RIGHT" or "LEFT" })
    end
    row.detail = W.Text(row, { role = "small", color = "textSecondary", wrap = true })
    row.outline = W.Border(row, "accent", 1)
    row.outline.show(false)
    row:SetScript("OnEnter", function(self)
      if self.fgTip then
        FG.ShowTooltip(self, self.fgTitle, self.fgTip)
      end
    end)
    row:SetScript("OnLeave", FG.HideTooltip)
    row:SetScript("OnClick", function(self)
      if t.data and t.data.onToggle and self.fgName then
        t.data.onToggle(self.fgName)
      end
    end)
    FG.Focus.register(row, function(self)
      self:Click()
    end)
    return row
  end

  function t:Set(data)
    self.data = data
  end

  function t:fgGridLayout(width)
    local d = self.data or { rows = {}, totals = {}, mode = "count", now = 0 }
    local cols, wide = T.Columns(width)
    local sortId = d.sortId or T.DefaultSort(d.mode)
    for _, b in pairs(self.heads) do
      b:Hide()
    end
    for _, c in ipairs(cols) do
      local b = self.heads[c.id]
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", self, "TOPLEFT", c.x, 0)
      b:SetWidth(c.w)
      b:Show()
      b.label:SetJustifyH(c.right and "RIGHT" or "LEFT")
      local text = L["fish.contest.col." .. c.id]
      if c.id == sortId then
        text = text .. sortGlyph(c, d)
      end
      W.SetText(b.label, nil, text)
      b:SetScript("OnClick", function()
        if d.onSort then
          d.onSort(c.id)
        end
      end)
    end
    local y = HEAD_H
    local sorted = T.Sort(d.rows, sortId, d.reverse)
    for _, row in ipairs(self.rows) do
      row:Hide()
    end
    for i, data in ipairs(sorted) do
      local row = self.rows[i]
      if not row then
        row = newRow()
        self.rows[i] = row
      end
      row.fgName = data.name
      row:Show()
      local ctx = { mode = d.mode, now = d.now, ended = d.ended, narrow = not wide }
      local status, color = T.Status(data, d.now, d.ended)
      local flagged = severity(data, not d.ended) > 0
      local label = data.me and L["fish.contest.you"] or data.name
      if not wide and flagged then
        label = label .. " \226\154\160"
      end
      local texts = {
        rank = tostring(data.rank or i),
        name = label,
        catches = tostring(data.catches or 0),
        vendor = T.Money(data.vendor or 0),
        ah = ahText(data),
        points = T.PointsText(d.mode, data.points),
        last = lastText(data, d.now),
        status = status,
      }
      for _, c in ipairs(cols) do
        local cell = row.cells[c.id]
        cell:Show()
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", row, "TOPLEFT", c.x, -4)
        cell:SetWidth(c.w)
        cell:SetText(texts[c.id])
        W.SetColor(cell, c.id == "status" and color or (data.me and "accent" or "text"))
      end
      for id, cell in pairs(row.cells) do
        if not self.heads[id]:IsShown() then
          cell:Hide()
        end
      end
      row.fgTitle = data.me and L["fish.contest.you"] or data.name
      row.fgTip = T.RowTip(data, ctx)
      row.outline.show(data.me == true)
      local rowH = ROW_H
      local open = d.expanded and d.expanded[data.name]
      row.detail:SetShown(open == true)
      if open then
        row.detail:ClearAllPoints()
        row.detail:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -ROW_H)
        row.detail:SetText(T.Detail(data))
        rowH = rowH + W.FitLabel(row.detail, width - 12) + 4
      end
      row.bg:SetColorTexture(Theme.fillColor())
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
      row:SetSize(width, rowH)
      y = y + rowH + 2
    end
    self.empty:SetShown(#sorted == 0)
    if #sorted == 0 then
      self.empty:ClearAllPoints()
      self.empty:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
      y = y + W.FitLabel(self.empty, width) + 2
    end
    -- Totals row of all participants.
    local totals = d.totals or {}
    local unknown = false
    for _, data in ipairs(d.rows) do
      unknown = unknown or (data.ahUnknown or 0) > 0
    end
    local totalTexts = {
      rank = "",
      name = string.format(L["fish.contest.total"], totals.players or #d.rows),
      catches = tostring(totals.catches or 0),
      vendor = T.Money(totals.vendor or 0),
      ah = T.Money(totals.ah or 0) .. (unknown and " ?" or ""),
      points = T.PointsText(d.mode, totals.points),
      last = "",
      status = "",
    }
    self.totals:ClearAllPoints()
    self.totals:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y + 2))
    self.totals:SetSize(width, ROW_H)
    for _, cell in pairs(self.totals.cells) do
      cell:Hide()
    end
    for _, c in ipairs(cols) do
      local cell = self.totals.cells[c.id]
      cell:Show()
      cell:ClearAllPoints()
      cell:SetPoint("TOPLEFT", self.totals, "TOPLEFT", c.x, -4)
      cell:SetWidth(c.w)
      cell:SetText(totalTexts[c.id])
    end
    y = y + 2 + ROW_H
    self:SetSize(width, y)
    return y
  end
  return t
end

-- The tooltip of a column header: what the column is and how it is sorted now.
function T.HeadTip(id, d)
  local name = L["fish.contest.col." .. id]
  local sortId = d.sortId or T.DefaultSort(d.mode)
  local col
  for _, c in ipairs(COLS) do
    if c.id == id then
      col = c
    end
  end
  local text
  if id == sortId then
    local up = (col.asc == true) ~= (d.reverse == true)
    text = string.format(L["fish.contest.sort.on"], name, L[up and "fish.contest.sort.asc" or "fish.contest.sort.desc"])
  else
    text = string.format(L["fish.contest.sort.off"], name)
  end
  local extra = id == "ah" and L["fish.contest.tip.ah"]
    or id == "vendor" and L["fish.contest.tip.vendor"]
    or id == "points" and L["fish.contest.tip.points"]
  if extra then
    text = text .. "\n" .. extra
  end
  return name, text
end

-- The tab -----------------------------------------------------------------------------------------------------------

local current
local toasted

local function toast(text, level)
  local sink = rawget(FG, "Toast")
  if sink and sink.Show then
    sink.Show(text, level or "info")
  end
end

local LABEL_W, PANEL_W = 92, 250

local function setupCard(host, o)
  local card = K.SectionCard(host, { key = "fish.contest.title.setup" })
  local body = card.body
  local function meta(key)
    return W.Meta(body, { key = key, color = "textSecondary" })
  end
  local function choice(ids, prefix, get, set)
    local tabs = {}
    for _, id in ipairs(ids) do
      tabs[#tabs + 1] = { id = id, key = prefix .. id }
    end
    local bar
    bar = W.Tabs(body, {
      tabs = tabs,
      wrap = true,
      onSelect = function(id)
        set(id)
        bar:SetSelected(id)
        o.Relayout()
      end,
    })
    bar:SetSelected(get())
    return bar
  end
  o.durLabel, o.modeLabel, o.leadLabel = meta("fish.contest.dur"), meta("fish.contest.mode"), meta("fish.contest.lead")
  o.durTabs = choice(DURATIONS, "fish.contest.dur.", function()
    return o.dur
  end, function(id)
    o.dur = id
  end)
  o.custom = W.EditBox(body, {
    placeholder = "fish.contest.dur.minutes",
    maxLetters = 3,
    onEnter = function() end,
    onChange = function()
      if o.Relayout then
        o.Relayout()
      end
    end,
  })
  o.custom:SetWidth(140)
  o.custom.fgFixed = true
  o.modeTabs = choice(MODES, "fish.contest.mode.", function()
    return o.mode
  end, function(id)
    o.mode = id
  end)
  for _, id in ipairs(MODES) do
    local b = o.modeTabs.buttons[id]
    b:HookScript("OnEnter", function(self)
      FG.ShowTooltip(self, L["fish.contest.mode." .. id], L["fish.contest.modehint." .. id])
    end)
    b:HookScript("OnLeave", FG.HideTooltip)
  end
  o.hint = note(body)
  o.leadTabs = choice(LEADS, "fish.contest.lead.", function()
    return o.lead
  end, function(id)
    o.lead = id
  end)
  o.search = W.EditBox(body, {
    placeholder = "fish.contest.fishSearch",
    clear = true,
    maxLetters = 40,
    onChange = function()
      o.Search()
    end,
  })
  o.search:SetWidth(240)
  o.search.fgFixed = true
  o.picked = W.Text(body, { role = "ui", color = "text", wrap = true })
  o.found, o.resultButtons = {}, {}

  -- The summary panel: what will happen, the group and the one primary action.
  o.summary = W.Panel(body, {})
  local panel = o.summary
  o.sumTitle = W.Meta(panel, { key = "fish.contest.summary.title", color = "textMuted" })
  o.sumWhen = W.Text(panel, { role = "h3", color = "text", wrap = true })
  o.sumMode = W.Text(panel, { role = "ui", color = "textSecondary", wrap = true })
  o.group = W.Text(panel, { role = "ui", color = "success", wrap = true })
  o.reason = note(panel, "warning")
  o.err = note(panel, "warning")
  o.start = W.Button(panel, {
    key = "fish.contest.start",
    variant = "primary",
    height = 34,
    onClick = function()
      o.Start()
    end,
  })
  o.start.fgFixed = true
  o.start:HookScript("OnEnter", function(self)
    if not self:IsEnabled() then
      FG.ShowTooltip(self, L["fish.contest.title.setup"], L["fish.contest.reason.group"])
    end
  end)
  o.start:HookScript("OnLeave", FG.HideTooltip)

  card:SetBody(function(width)
    local two = width >= NARROW
    local pad = Theme.space.md
    local panelW = two and math.min(PANEL_W, math.floor(width * 0.4)) or width
    local setW = two and (width - panelW - GAP) or width
    local labelW = two and LABEL_W or 0
    local ctrlW = setW - labelW
    -- One labelled row: the label in its column, the controls to its right (below it when narrow).
    local function row(y, label, parts)
      if two then
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(y + 7))
        W.FitLabel(label, labelW - Theme.space.sm)
        return flow(body, labelW, ctrlW, parts, y) + GAP
      end
      table.insert(parts, 1, label)
      return flow(body, 0, setW, parts, y) + GAP
    end
    local fishParts = { o.modeTabs, o.hint, o.search, o.picked }
    for i = 1, 5 do
      local b = o.resultButtons[i]
      if b and b:IsShown() then
        fishParts[#fishParts + 1] = b
      end
    end
    local y = row(0, o.durLabel, { o.durTabs, o.custom })
    y = row(y, o.leadLabel, { o.leadTabs })
    y = row(y, o.modeLabel, fishParts) - GAP

    -- Summary panel.
    local px, py = two and (setW + GAP) or 0, two and 0 or (y + GAP)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", body, "TOPLEFT", px, -py)
    panel:SetWidth(panelW)
    local innerW = panelW - 2 * pad
    o.start:SetWidth(innerW)
    local ph = flow(panel, pad, innerW, { o.sumTitle, o.sumWhen, o.sumMode, o.group, o.reason, o.err, o.start }, pad)
    ph = ph + pad
    panel:SetHeight(ph)
    return math.max(y, py + ph)
  end)
  return card
end

local function inviteCard(host, o)
  local card = K.SectionCard(host, { key = "fish.contest.title.invite" })
  local body = card.body
  o.inviteText = note(body, "text")
  o.join = button(body, "fish.contest.join", function()
    o.Join()
  end, 140, "primary")
  o.decline = button(body, "fish.contest.decline", function()
    contest().Decline()
  end, 140)
  o.inviteNote = note(body, "warning")
  card:SetBody(function(width)
    local h = flow(body, 0, width, { o.inviteText, o.inviteNote })
    h = h + Theme.space.sm
    o.join:ClearAllPoints()
    o.join:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -h)
    o.decline:ClearAllPoints()
    o.decline:SetPoint("LEFT", o.join, "RIGHT", Theme.space.sm, 0)
    o.join:SetEnabled(not o.mismatch)
    return h + 28
  end)
  return card
end

local function runCard(host, o)
  local card = K.SectionCard(host, { key = "fish.contest.title.run" })
  local body = card.body
  o.head = W.Text(body, { role = "ui", color = "text", wrap = true })
  o.clock = W.Text(body, { role = "title", family = "heading", color = "accent" })
  o.clockCap = W.Text(body, { role = "small", color = "textSecondary" })
  o.bar = newBar(body)
  o.bar.fgFixed = true
  o.podium = note(body, "text")
  o.leave = button(body, "fish.contest.leave", function()
    contest().Leave()
  end, 130)
  o.endNow = button(body, "fish.contest.endnow", function()
    local ok, why = contest().End()
    if not ok then
      toast(errText(why), "warning")
    end
  end, 130)
  o.rematch = button(body, "fish.contest.rematch", function()
    local ok, why = contest().Rematch()
    if not ok then
      toast(errText(why), "warning")
    end
  end, 240, "primary")
  o.reset = button(body, "fish.contest.reset", function()
    contest().Reset()
  end, 130)
  o.buttons = { o.leave, o.endNow, o.rematch, o.reset }
  o.combat = note(body, "textSecondary")
  o.table = newTable(body)
  o.footer = W.Text(body, { role = "small", color = "textMuted", wrap = true })
  card:SetBody(function(width)
    -- Time left on the left, the rules of the contest to its right.
    local y = 0
    local clockW = 0
    if o.clock:IsShown() then
      clockW = math.max(96, o.clock:GetStringWidth(), o.clockCap:GetStringWidth()) + GAP
      o.clock:ClearAllPoints()
      o.clock:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
      o.clockCap:ClearAllPoints()
      o.clockCap:SetPoint("TOPLEFT", o.clock, "BOTTOMLEFT", 0, -2)
      y = math.ceil(o.clock:GetStringHeight() + o.clockCap:GetStringHeight()) + 2
    end
    o.head:ClearAllPoints()
    o.head:SetPoint("TOPLEFT", body, "TOPLEFT", clockW, 0)
    y = math.max(y, W.FitLabel(o.head, width - clockW))
    o.bar:ClearAllPoints()
    o.bar:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(y + Theme.space.sm))
    o.bar:SetFraction(o.fraction, width)
    y = y + Theme.space.sm + BAR_H + Theme.space.sm
    -- The buttons wrap when the width is short.
    local x, row = 0, 0
    for _, b in ipairs(o.buttons) do
      if b:IsShown() then
        local w = b:GetWidth()
        if x > 0 and x + w > width then
          x, row = 0, row + 1
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", body, "TOPLEFT", x, -(y + row * 30))
        x = x + w + Theme.space.sm
      end
    end
    if x > 0 then
      y = y + (row + 1) * 30
    end
    return flow(body, 0, width, { o.combat, o.podium, o.table, o.footer }, y)
  end)
  return card
end

-- Columns of the history table at a width; the narrow table drops duration and winner.
local HCOLS = {
  { id = "date", w = 88 },
  { id = "dur", w = 64, wideOnly = true },
  { id = "mode", flex = true },
  { id = "winner", w = 110, wideOnly = true },
  { id = "place", w = 120, right = true },
}

function T.HistoryColumns(width)
  local gap = Theme.space.sm
  local wide = width >= NARROW
  local shown, fixed = {}, 0
  for _, col in ipairs(HCOLS) do
    if wide or not col.wideOnly then
      shown[#shown + 1] = col
      fixed = fixed + (col.w or 0) + gap
    end
  end
  local flex = math.max(70, width - fixed)
  local out, x = {}, 6
  for _, col in ipairs(shown) do
    local w = col.flex and flex or col.w
    out[#out + 1] = { id = col.id, x = x, w = w - (col == shown[1] and 6 or 0), right = col.right }
    x = x + w + gap
  end
  return out
end

-- The name of the winner of a summary; the own name reads "You".
local function winnerText(summary)
  for _, row in ipairs(summary.rows or {}) do
    if row.rank == 1 then
      return row.me and L["fish.contest.you"] or row.name
    end
  end
  return DASH
end

local function historyCard(host, o)
  local card = K.SectionCard(host, { key = "fish.contest.title.history" })
  local body = card.body
  o.compareBtn = button(body, "fish.contest.compare", function()
    o.comparing = not o.comparing
    o.picks = {}
    W.SetText(o.compareBtn.label, o.comparing and "fish.contest.compare.stop" or "fish.contest.compare")
    o.Relayout()
  end, 170)
  o.bests = note(body, "textSecondary")
  o.cmpHint = note(body, "textSecondary")
  o.cmpHead = W.Text(body, { role = "ui", color = "heading", wrap = true })
  o.cmpText = note(body, "text")
  o.histNone = note(body)
  o.histRows = {}
  o.histHead = CreateFrame("Frame", nil, body)
  o.histHead.cells = {}
  for _, col in ipairs(HCOLS) do
    o.histHead.cells[col.id] = W.Text(o.histHead, { role = "small", color = "textMuted", justify = col.right and "RIGHT" or "LEFT" })
  end
  o.histList = CreateFrame("Frame", nil, body)
  o.histTable = newTable(body)
  o.histClose = button(body, "fish.contest.history.close", function()
    o.openId = nil
    o.Relayout()
  end, 190)
  card:SetBody(function(width)
    local list = o.history or {}
    local y = flow(body, 0, width, { o.bests, o.compareBtn, o.cmpHint, o.cmpHead, o.cmpText, o.histNone })
    -- The column heads and the rows of the list.
    local cols = T.HistoryColumns(width)
    o.histHead:SetShown(#list > 0)
    local hy = 0
    if #list > 0 then
      o.histHead:ClearAllPoints()
      o.histHead:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(y + Theme.space.sm))
      o.histHead:SetSize(width, 18)
      for _, cell in pairs(o.histHead.cells) do
        cell:Hide()
      end
      for _, c in ipairs(cols) do
        local cell = o.histHead.cells[c.id]
        cell:Show()
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", o.histHead, "TOPLEFT", c.x, 0)
        cell:SetWidth(c.w)
        cell:SetText(L["fish.contest.hcol." .. c.id])
      end
      hy = 18 + Theme.space.sm
    end
    o.histList:ClearAllPoints()
    o.histList:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(y + Theme.space.sm + hy))
    o.histList:SetWidth(width)
    local ly = 0
    for i = 1, #list do
      local b = o.histRows[i]
      if not b then
        b = W.Button(o.histList, { text = "", variant = "ghost", height = 26, wrap = "fish-contest-history" })
        b.label:Hide()
        b.cells = {}
        for _, col in ipairs(HCOLS) do
          b.cells[col.id] = W.Text(b, { role = "ui", color = "text", justify = col.right and "RIGHT" or "LEFT" })
        end
        o.histRows[i] = b
      end
      local s = list[i]
      local mine = s.mine
      local texts = {
        date = stamp(s.startAt or 0),
        dur = T.DurText(s.dur),
        mode = T.ModeText(s.mode, s.target),
        winner = winnerText(s),
        place = mine and string.format(L["fish.contest.history.place"], tostring(mine.rank), s.players or 0, T.PointsText(s.mode, mine.points)) or DASH,
      }
      for _, cell in pairs(b.cells) do
        cell:Hide()
      end
      for _, c in ipairs(cols) do
        local cell = b.cells[c.id]
        cell:Show()
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", b, "TOPLEFT", c.x, -6)
        cell:SetWidth(c.w)
        cell:SetText(texts[c.id])
      end
      b:SetScript("OnClick", function()
        o.PickHistory(s.id)
      end)
      b:SetSelected(o.openId == s.id or (o.picks and (o.picks[1] == s.id or o.picks[2] == s.id)) or false)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", o.histList, "TOPLEFT", 0, -ly)
      b:SetWidth(width)
      b:Show()
      ly = ly + 28
    end
    for i = #list + 1, #o.histRows do
      o.histRows[i]:Hide()
    end
    o.histList:SetSize(width, math.max(1, ly))
    y = y + Theme.space.sm + hy + ly
    if o.openSummary then
      o.histTable:Show()
      o.histClose:Show()
      o.histClose:ClearAllPoints()
      o.histClose:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -(y + Theme.space.sm))
      y = y + Theme.space.sm + 26 + Theme.space.sm
      o.histTable:ClearAllPoints()
      o.histTable:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
      o.histTable:SetWidth(width)
      y = y + o.histTable:fgGridLayout(width)
    else
      o.histTable:Hide()
      o.histClose:Hide()
    end
    return y
  end)
  return card
end

local function findIn(list, id)
  for _, summary in ipairs(list) do
    if summary.id == id then
      return summary
    end
  end
end

-- Paints the live data into the cards of the open state, returns nothing; the layout reads what it set.
local function paint(o)
  local C = contest()
  local s = C.State()
  o.s = s
  local phase = s.phase
  local now = game().Epoch()
  o.mismatch = s.mismatch
  o.setup:SetShown(phase == "none")
  o.invite:SetShown(phase == "invited")
  o.run:SetShown(phase == "countdown" or phase == "running" or phase == "ended")
  o.historyCard:SetShown(phase == "none" or phase == "ended")
  local message
  if s.mismatch then
    message = L["fish.contest.mismatch"]
  elseif s.cancelled and phase == "none" then
    message = L["fish.contest.cancelled"]
  end
  o.note:SetShown(message ~= nil and phase == "none")
  if message then
    o.note:SetText(message)
  end

  if phase == "none" then
    local group = T.InGroup()
    o.start:SetEnabled(group)
    o.reason:SetShown(not group)
    o.reason:SetText(L["fish.contest.reason.group"])
    o.group:SetShown(group)
    o.group:SetText(string.format(L["fish.contest.group.in"], math.max(2, T.GroupSize())))
    local secs = T.Seconds(o.dur, o.custom.edit:GetText())
    o.sumWhen:SetText(
      string.format(
        L["fish.contest.summary.when"],
        secs and T.DurText(secs) or L["fish.contest.dur.custom"],
        L["fish.contest.lead." .. o.lead]
      )
    )
    o.sumMode:SetText(string.format(L["fish.contest.summary.mode"], T.ModeText(o.mode, o.pickedId)))
    o.custom:SetShown(o.dur == "custom")
    o.hint:SetText(L["fish.contest.modehint." .. o.mode])
    o.search:SetShown(o.mode == "fish")
    o.picked:SetShown(o.mode == "fish" and o.pickedId ~= nil)
    if o.pickedId then
      o.picked:SetText(string.format(L["fish.contest.picked"], fishName(o.pickedId)))
    end
    for i, b in ipairs(o.resultButtons) do
      b:SetShown(o.mode == "fish" and i <= #o.found)
    end
    o.err:SetShown(o.errText ~= nil)
    if o.errText then
      o.err:SetText(o.errText)
    end
    for _, tabs in ipairs({ o.durTabs, o.modeTabs, o.leadTabs }) do
      tabs:SetSelected(tabs == o.durTabs and o.dur or (tabs == o.modeTabs and o.mode or o.lead))
    end
  elseif phase == "invited" then
    local mode, dur = T.ModeText(s.mode, s.target), T.DurText(s.dur)
    if s.untilStart > 0 then
      o.inviteText:SetText(string.format(L["fish.contest.invite.text"], s.host or DASH, mode, dur, T.Clock(s.untilStart)))
    else
      o.inviteText:SetText(string.format(L["fish.contest.invite.late"], s.host or DASH, mode, dur, T.Clock(s.remaining)))
    end
    o.inviteNote:SetShown(s.mismatch)
    o.inviteNote:SetText(L["fish.contest.mismatch"])
  else
    local mode = T.ModeText(s.mode, s.target)
    local ended = phase == "ended"
    if phase == "countdown" then
      o.head:SetText(string.format(L["fish.contest.head.countdown"], mode, T.DurText(s.dur), s.host or DASH))
      o.fraction = 0
      o.clock:SetText(T.Clock(s.untilStart))
      o.clockCap:SetText(L["fish.contest.clock.countdown"])
    elseif phase == "running" then
      o.head:SetText(string.format(L["fish.contest.head.running"], mode, T.DurText(s.dur), s.host or DASH))
      o.fraction = s.dur > 0 and (s.dur - s.remaining) / s.dur or 0
      o.clock:SetText(T.Clock(s.remaining))
      o.clockCap:SetText(L["fish.contest.clock.running"])
    else
      o.head:SetText(string.format(L["fish.contest.head.ended"], mode, T.DurText(s.dur), s.host or DASH))
      o.fraction = 1
    end
    o.clock:SetShown(not ended)
    o.clockCap:SetShown(not ended)
    o.leave:SetShown(not ended)
    o.endNow:SetShown(phase == "running" and s.isHost == true)
    o.rematch:SetShown(ended)
    o.reset:SetShown(ended)
    local rows, totals = C.Board("points")
    o.table:Set({
      rows = rows,
      totals = totals,
      mode = s.mode,
      now = now,
      ended = ended,
      sortId = o.sortId,
      reverse = o.reverse,
      onSort = o.SortBy,
      expanded = o.expanded,
      onToggle = o.Toggle,
    })
    o.podium:SetShown(ended and #rows > 0)
    if ended and #rows > 0 then
      local lines = {}
      for _, row in ipairs(rows) do
        if #lines < 3 then
          lines[#lines + 1] = string.format(
            L["fish.contest.podium"],
            row.rank,
            row.me and L["fish.contest.you"] or row.name,
            T.PointsText(s.mode, row.points)
          )
        end
      end
      o.podium:SetText(table.concat(lines, "\n"))
    end
    local queued = not ended and s.joined and game().InCombat()
    o.combat:SetShown(queued == true)
    o.combat:SetText(L["fish.contest.combat"])
    o.footer:SetText(L["fish.contest.footer"])
  end

  if phase == "none" or phase == "ended" then
    o.history = C.History()
    o.histNone:SetShown(#o.history == 0)
    o.histNone:SetText(L["fish.contest.history.none"])
    o.compareBtn:SetShown(#o.history >= 2)
    local bests = {}
    for _, mode in ipairs(MODES) do
      local best = C.Best(mode)
      if best then
        bests[#bests + 1] = string.format(L["fish.contest.best.line"], T.ModeText(mode), T.PointsText(mode, best.points), best.catches or 0)
      end
    end
    o.bests:SetShown(#bests > 0)
    if #bests > 0 then
      o.bests:SetText(L["fish.contest.best"] .. "\n" .. table.concat(bests, "\n"))
    end
    o.cmpHint:SetShown(o.comparing == true and not (o.picks and o.picks[2]))
    o.cmpHint:SetText(L["fish.contest.compare.hint"])
    local showCompare = o.comparing and o.picks and o.picks[2] ~= nil
    o.cmpHead:SetShown(showCompare == true)
    o.cmpText:SetShown(showCompare == true)
    if showCompare then
      local a, b = findIn(o.history, o.picks[1]), findIn(o.history, o.picks[2])
      local cmp = C.Compare(o.picks[1], o.picks[2])
      o.cmpHead:SetText(string.format(L["fish.contest.compare.head"], T.Describe(a), T.Describe(b)))
      local lines = T.CompareLines(cmp)
      if cmp and not cmp.sameMode then
        lines[#lines + 1] = L["fish.contest.compare.modes"]
      end
      o.cmpText:SetText(table.concat(lines, "\n"))
    end
    o.openSummary = nil
    for _, s2 in ipairs(o.history) do
      if s2.id == o.openId then
        o.openSummary = s2
      end
    end
    if o.openSummary then
      local sum = o.openSummary
      o.histTable:Set({
        rows = sum.rows or {},
        totals = sum.totals or {},
        mode = sum.mode,
        now = sum.endedAt or now,
        ended = true,
        sortId = o.histSort,
        reverse = o.histReverse,
        onSort = o.HistSortBy,
        expanded = o.expanded,
        onToggle = o.Toggle,
      })
    end
  end
end

-- "11/23 14:05, Most fish" of a summary, for the headline of a comparison.
function T.Describe(summary)
  if not summary then
    return DASH
  end
  return stamp(summary.startAt or 0) .. " " .. T.ModeText(summary.mode, summary.target)
end

local function build(host)
  local o = {
    host = host,
    dur = "30",
    mode = "count",
    lead = "30",
    expanded = {},
    picks = {},
    fraction = 0,
  }
  o.note = note(host, "warning")
  o.setup = setupCard(host, o)
  o.invite = inviteCard(host, o)
  o.run = runCard(host, o)
  o.history = {}
  o.historyCard = historyCard(host, o)
  local parts = { o.note, o.setup, o.invite, o.run, o.historyCard }

  local index
  function o.Search()
    index = index or fish.FishLogic.Index(fish.PlacesData, fish.PoolsData)
    local found = fish.FishLogic.Search(index, o.search.edit:GetText(), game().ItemName, fish.FishNames.names)
    o.found = {}
    for i = 1, math.min(5, #found) do
      o.found[i] = found[i]
      local b = o.resultButtons[i]
      if not b then
        b = W.Button(o.setup.body, { text = " ", width = 240, onClick = function() end })
        b.fgFixed = true
        o.resultButtons[i] = b
      end
      W.SetText(b.label, nil, found[i].name)
      local id = found[i].id
      b:SetScript("OnClick", function()
        o.pickedId = id
        o.found = {}
        o.search.edit:SetText("")
        o.Relayout()
      end)
    end
    o.Relayout()
  end

  function o.Start()
    local secs = T.Seconds(o.dur, o.custom.edit:GetText())
    local message
    if not secs then
      message = errText("dur")
    elseif o.mode == "fish" and not o.pickedId then
      message = errText("target")
    elseif not T.InGroup() then
      message = errText("group")
    end
    o.errText = message
    if message then
      o.Relayout()
      return false
    end
    T.Ask(function()
      local ok, why = contest().Start({
        mode = o.mode,
        dur = secs,
        lead = tonumber(o.lead),
        target = o.mode == "fish" and o.pickedId or nil,
      })
      o.errText = not ok and errText(why) or nil
      o.Relayout()
    end)
    return true
  end

  function o.Join()
    T.Ask(function()
      local ok, why = contest().Join()
      if not ok then
        toast(errText(why), "warning")
      end
    end)
  end

  function o.SortBy(id)
    local effective = o.sortId or T.DefaultSort(o.s and o.s.mode)
    if effective == id then
      o.reverse = not o.reverse
    else
      o.sortId, o.reverse = id, false
    end
    o.Relayout()
  end

  function o.HistSortBy(id)
    local sum = o.openSummary
    local effective = o.histSort or T.DefaultSort(sum and sum.mode)
    if effective == id then
      o.histReverse = not o.histReverse
    else
      o.histSort, o.histReverse = id, false
    end
    o.Relayout()
  end

  function o.Toggle(name)
    o.expanded[name] = not o.expanded[name] or nil
    o.Relayout()
  end

  function o.PickHistory(id)
    if o.comparing then
      local picks = o.picks
      if picks[1] == id then
        table.remove(picks, 1)
      elseif picks[2] == id then
        table.remove(picks, 2)
      else
        picks[#picks + 1] = id
        if #picks > 2 then
          table.remove(picks, 1)
        end
      end
    else
      o.openId = o.openId ~= id and id or nil
      o.histSort, o.histReverse = nil, false
    end
    o.Relayout()
  end

  function o.Layout(width)
    o.width = width
    paint(o)
    local y = 0
    for _, part in ipairs(parts) do
      if part:IsShown() then
        part:ClearAllPoints()
        part:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -y)
        local h
        if part:GetObjectType() == "FontString" then
          h = W.FitLabel(part, width)
        else
          part:SetWidth(width)
          h = part:fgGridLayout(width)
        end
        y = y + h + GAP
      end
    end
    local height = math.max(1, y - GAP)
    host:SetHeight(height)
    return height
  end

  function o.Relayout()
    if o.width then
      local before = host:GetHeight()
      if o.Layout(o.width) ~= before then
        Hub.Refresh()
      end
    end
  end

  -- Esc closes an open table of the history first.
  function o.HandleBack()
    if o.openId then
      o.openId = nil
      o.Relayout()
      return true
    end
    return false
  end

  current = o
  return o
end

Hub.AddTab({ id = "contest", order = 50, build = build })

-- Banner, tracker line, toast and ticker ---------------------------------------------------------------------------

local function onContestTab()
  local view = Hub.View()
  return view ~= nil and view:Tab() == "contest"
end

-- The strip above every tab while a contest is invited, counting down or running. The contest tab shows the same
-- on its own, so the strip stays away there.
local function bannerFill(host, width)
  local s = contest().State()
  if not ACTIVE[s.phase] or onContestTab() then
    return 0
  end
  if not host.fgContest then
    host.fgContest = true
    host.panel = W.Panel(host, {})
    host.panel:SetAllPoints()
    host.text = W.Text(host, { role = "ui", color = "text", wrap = true })
    host.view = W.Button(host, {
      key = "fish.contest.banner.view",
      opens = true,
      width = 110,
      onClick = function()
        FG.Router:navigate("fishing/contest")
      end,
    })
  end
  local rank, players
  if s.phase == "running" then
    rank, players = placeOf()
  end
  host.text:SetText(T.BannerText(s, rank, players))
  host.view:ClearAllPoints()
  host.view:SetPoint("RIGHT", host, "RIGHT", -8, 0)
  host.text:ClearAllPoints()
  host.text:SetPoint("TOPLEFT", host, "TOPLEFT", 10, -8)
  local h = W.FitLabel(host.text, math.max(60, width - 20 - 110 - Theme.space.sm))
  return math.max(h + 16, 36)
end
T.BannerFill = bannerFill

local ticker

local function line()
  local C = contest()
  local s = C.State()
  local rank, players
  if s.phase == "running" then
    rank, players = placeOf()
  end
  return s, T.TrackerText(s, rank, players)
end

-- One second of the clock: the tracker line and the open page follow it.
function T.Tick()
  local s, text = line()
  if fish.Tracker then
    fish.Tracker.SetContestLine(text)
  end
  if ACTIVE[s.phase] then
    Hub.Refresh()
  elseif ticker then
    ticker:Hide()
  end
end

function T.Ticker()
  return ticker
end

local function ensureTicker(on)
  if on and not ticker then
    ticker = CreateFrame("Frame")
    local waited = 0
    ticker:SetScript("OnUpdate", function(_, elapsed)
      waited = waited + elapsed
      if waited >= 1 then
        waited = 0
        FG.Safe("fishing-contest-tick", T.Tick)
      end
    end)
  end
  if ticker then
    ticker:SetShown(on)
  end
end

-- Sets what the state of the contest owns outside of the tab: banner, tracker line, toast, ticker.
function T.Sync()
  if not contest() then
    return
  end
  local s, text = line()
  if fish.Tracker then
    fish.Tracker.SetContestLine(text)
  end
  local active = ACTIVE[s.phase] == true
  Hub.SetBanner(active and bannerFill or nil)
  ensureTicker(active)
  if s.phase == "invited" and s.id ~= toasted then
    toasted = s.id
    toast(string.format(L["fish.contest.toast.invite"], s.host or DASH, T.ModeText(s.mode, s.target), T.DurText(s.dur)))
  end
  if s.phase == "none" then
    toasted = nil
  end
  if current and current.host:IsVisible() and current.width then
    current.Relayout()
  end
end

FG.On("FG_FISHING_CONTEST", function()
  FG.Safe("fishing-contest-sync", T.Sync)
end)
FG.On("FG_FISHING_CONTEST_BUSY", function(_, sender)
  toast(string.format(L["fish.contest.toast.busy"], tostring(sender or DASH)), "warning")
end)
FG.On("FG_LOCALE_CHANGED", function()
  if current and current.host:IsVisible() and current.width then
    current.Relayout()
  end
end)
FG.Safe("fishing-contest-sync", T.Sync)
