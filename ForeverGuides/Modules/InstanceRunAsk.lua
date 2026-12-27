-- One-time question on the first dungeon or raid of a character: show the instance progress window?
-- (Modules/InstanceRunWindow.lua). Yes keeps it on, No switches it off (settings.instRunWindow, off by
-- default), the settings card "Instance progress" changes it later. Asked once per character (charDB.instRunAsked,
-- set when the dialog opens), never in combat: the question waits for the end of the fight. Any change of the
-- switch (dialog, settings card, news button) counts as the decision (settings.instRunDecided); a player who
-- decided is not asked.
--
-- Second question: entering an instance alive with a run that holds progress (kills, time or loot) asks whether
-- to reset the tracking (settings.instRunAskReset, on by default, only while the window is on). The run module
-- reports real entries (FG_INSTRUN_ENTERED), so a reload, a reconnect, a fresh run and a run an automatic reset
-- closed never ask; a ghost on a corpse run does not either.
local _, ns = ...

local A = {}
ns.InstanceRunAsk = A

ns.AddLocale("enUS", {
  ["instrun.ask.title"] = "Instance progress",
  ["instrun.ask.text"] = "Do you want to show the boss window (instance progress)? You can change this at any time in the settings under Instances.",
  ["instrun.ask.yes"] = "Yes, show it",
  ["instrun.ask.no"] = "No",
  ["instrun.reset.title"] = "Instance progress",
  ["instrun.reset.text"] = "You are back in %s and the window still holds the boss kills, time, gold and loot of your last visit. Reset the tracking or continue?",
  ["instrun.reset.yes"] = "Reset tracking",
  ["instrun.reset.no"] = "Continue",
})
ns.AddLocale("deDE", {
  ["instrun.ask.title"] = "Instanz-Fortschritt",
  ["instrun.ask.text"] = "Möchtest du das Bossfenster (Instanz-Fortschritt) anzeigen? Du kannst das jederzeit in den Einstellungen unter Instanzen ändern.",
  ["instrun.ask.yes"] = "Ja, anzeigen",
  ["instrun.ask.no"] = "Nein",
  ["instrun.reset.title"] = "Instanz-Fortschritt",
  ["instrun.reset.text"] = "Du bist wieder in %s und das Fenster enthält noch die Boss-Kills, die Zeit, das Gold und die Beute deines letzten Besuchs. Tracking zurücksetzen oder fortsetzen?",
  ["instrun.reset.yes"] = "Zurücksetzen",
  ["instrun.reset.no"] = "Fortsetzen",
})

local pending = false

local function insideInstance()
  local fn = rawget(_G, "IsInInstance")
  if type(fn) ~= "function" then
    return false
  end
  local ok, inside, kind = pcall(fn)
  return ok and inside == true and (kind == "party" or kind == "raid")
end

local function ask()
  ns.Dialogs.Confirm("instrun.ask.title", "instrun.ask.text", function()
    ns.Store.set("settings.instRunWindow", true)
  end, function()
    ns.Store.set("settings.instRunWindow", false)
  end, { yesKey = "instrun.ask.yes", noKey = "instrun.ask.no" })
end

-- Asks when the player stands in a party or raid instance and was not asked yet. Answers "asked", "wait" (combat)
-- or nil.
function A.Check()
  if type(ns.charDB) ~= "table" or ns.charDB.instRunAsked == true then
    pending = false
    return nil
  end
  if not insideInstance() then
    pending = false
    return nil
  end
  if ns.InCombat() then
    pending = true
    return "wait"
  end
  pending = false
  ns.Store.setChar("instRunAsked", true)
  if ns.Store.get("settings.instRunDecided") == true then
    return nil
  end
  ask()
  return "asked"
end

ns.On("FG_SETTING_CHANGED", function(_, path, value)
  if path == "settings.instRunWindow" and value ~= nil then
    ns.Store.set("settings.instRunDecided", true)
  end
end)

ns.On("PLAYER_ENTERING_WORLD", A.Check)
ns.On("ZONE_CHANGED_NEW_AREA", A.Check)
ns.On("PLAYER_REGEN_ENABLED", function()
  if pending then
    A.Check()
  end
end)

local function alive()
  for _, name in ipairs({ "UnitIsDead", "UnitIsGhost" }) do
    local fn = rawget(_G, name)
    if type(fn) == "function" then
      local ok, state = pcall(fn, "player")
      if ok and state == true then
        return false
      end
    end
  end
  return true
end

-- Asks whether to reset a run the player entered again. Answers true when the question opened.
function A.AskReset(run)
  if
    not run
    or ns.Store.get("settings.instRunAskReset") == false
    or ns.Store.get("settings.instRunWindow") ~= true
    or not ns.InstanceRunLogic.HasProgress(run)
    or not alive()
  then
    return false
  end
  local text = string.format(ns.L["instrun.reset.text"], run.name or "?")
  ns.Dialogs.Confirm("instrun.reset.title", "instrun.reset.text", function()
    if ns.InstanceRun.Current() == run then
      ns.InstanceRun.Restart()
    end
  end, nil, { yesKey = "instrun.reset.yes", noKey = "instrun.reset.no", text = text })
  return true
end

ns.On("FG_INSTRUN_ENTERED", function(_, run)
  A.AskReset(run)
end)
