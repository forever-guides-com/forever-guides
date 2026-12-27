-- Settings card "Farm session" (feature Farm HUD of the group Display): the switches and the scale of the farm
-- session window (Modules/FarmSessionWindow.lua). The value source and the item qualities are chosen in the cog
-- of the window. Every change goes through the store, the window follows through FG_SETTING_CHANGED.
local _, ns = ...
local W, WL = ns.W, ns.InstanceRunWindowLogic

local S = {}
ns.FarmSessionSettings = S

ns.AddLocale("enUS", {
  ["farm.set.heading"] = "Farm session",
  ["farm.set.hint"] = "A small window that counts the time, kills, looted gold and the value of the looted items of a farming trip, in total and per active hour. Start it with the button or /fg farm start. The cog of the window sets which price counts and which item qualities.",
  ["farm.set.enabled"] = "Show the farm session window",
  ["farm.set.enabledTip"] = "The same as /fg farm show. The session keeps counting while the window is hidden.",
  ["farm.set.locked"] = "Lock the position",
  ["farm.set.lockedTip"] = "The window cannot be moved with the mouse.",
  ["farm.set.idle"] = "Pause the clock while I do nothing",
  ["farm.set.idleTip"] = "After two minutes without moving, fighting or looting the clock stops until you play again. Time marked away stops it in any case.",
  ["farm.set.areas"] = "Farm areas on the map",
  ["farm.set.areasTip"] = "Marks the spawn areas of the hunted item on the world map, also zoomed out on the continent. The farm page can mark a creature on the map as well.",
  ["farm.set.scale"] = "Window size",
  ["farm.set.huntWaypoint"] = "Waypoint to the farm spot",
  ["farm.set.huntWaypointTip"] = "Starting a hunt points a waypoint at the nearest farm spot of the item and clears it when you arrive. A waypoint you set yourself is never replaced.",
  ["farm.set.huntNotify"] = "Chat line for every find",
  ["farm.set.huntNotifyTip"] = "Says in chat how many of the hunted item you have, and when the goal is reached.",
  ["farm.set.huntAutoStop"] = "End the hunt at the goal",
  ["farm.set.huntAutoStopTip"] = "The hunt ends by itself once the goal is reached. The farm session keeps running.",
})
ns.AddLocale("deDE", {
  ["farm.set.heading"] = "Farm-Sitzung",
  ["farm.set.hint"] = "Ein kleines Fenster, das Zeit, Kills, geplündertes Gold und den Wert der geplünderten Items einer Farm-Runde zählt, gesamt und pro aktiver Stunde. Starte es mit dem Knopf oder /fg farm start. Das Zahnrad des Fensters legt fest, welcher Preis und welche Item-Qualitäten zählen.",
  ["farm.set.enabled"] = "Farm-Sitzung-Fenster anzeigen",
  ["farm.set.enabledTip"] = "Dasselbe wie /fg farm show. Die Sitzung zählt weiter, solange das Fenster verborgen ist.",
  ["farm.set.locked"] = "Position sperren",
  ["farm.set.lockedTip"] = "Das Fenster lässt sich nicht mit der Maus verschieben.",
  ["farm.set.idle"] = "Uhr anhalten, solange ich nichts tue",
  ["farm.set.idleTip"] = "Nach zwei Minuten ohne Bewegen, Kämpfen oder Plündern steht die Uhr, bis du weiterspielst. Als abwesend markierte Zeit hält sie in jedem Fall an.",
  ["farm.set.areas"] = "Farmgebiete auf der Karte",
  ["farm.set.areasTip"] = "Markiert die Spawngebiete des gesuchten Gegenstands auf der Weltkarte, auch herausgezoomt auf dem Kontinent. Die Farm-Seite kann außerdem einen Gegner auf der Karte markieren.",
  ["farm.set.scale"] = "Fenstergröße",
  ["farm.set.huntWaypoint"] = "Wegpunkt zum Farmplatz",
  ["farm.set.huntWaypointTip"] = "Beim Start einer Jagd zeigt ein Wegpunkt auf den nächsten Farmplatz des Items und verschwindet, wenn du ankommst. Ein Wegpunkt, den du selbst gesetzt hast, wird nie ersetzt.",
  ["farm.set.huntNotify"] = "Chatzeile bei jedem Fund",
  ["farm.set.huntNotifyTip"] = "Meldet im Chat, wie viele des gesuchten Items du hast und wann das Ziel erreicht ist.",
  ["farm.set.huntAutoStop"] = "Jagd am Ziel beenden",
  ["farm.set.huntAutoStopTip"] = "Die Jagd endet von selbst, sobald das Ziel erreicht ist. Die Farm-Sitzung läuft weiter.",
})

local function toggle(view, key, id, default)
  local path = "settings." .. key
  local control = W.Toggle(view.content, {
    key = "farm.set." .. id,
    get = function()
      local v = ns.Store.get(path)
      if v == nil then
        return default
      end
      return v == true
    end,
    set = function(v)
      ns.Store.set(path, v == true)
    end,
    tooltip = "farm.set." .. id,
    tooltipText = "farm.set." .. id .. "Tip",
  })
  control.fgId = "farm-set-" .. id
  view.stack:Add(control, { height = 24, gap = 6 })
end

function S.Add(view)
  ns.AddHeading(view, "farm.set.heading")
  ns.AddParagraph(view, "farm.set.hint", { role = "micro", color = "textMuted", gap = 6 })
  toggle(view, "farmWindow", "enabled", false)
  toggle(view, "farmAreas", "areas", true)
  toggle(view, "huntWaypoint", "huntWaypoint", true)
  toggle(view, "huntNotify", "huntNotify", true)
  toggle(view, "huntAutoStop", "huntAutoStop", false)
  local slider = W.Slider(view.content, {
    key = "farm.set.scale",
    min = WL.SCALE_MIN,
    max = WL.SCALE_MAX,
    step = WL.SCALE_STEP,
    get = function()
      return WL.Scale(ns.Store.get("settings.farmScale")) * 100
    end,
    set = function(value)
      ns.Store.set("settings.farmScale", value)
    end,
    format = function(value)
      return string.format("%d %%", math.floor(value + 0.5))
    end,
    tooltip = "farm.set.scale",
  })
  slider.fgId = "farm-set-scale"
  view.stack:Add(slider, { height = 42, width = 320, gap = 6 })
  local more = W.Accordion(view, { id = view.id or "farmhud.session" })
  toggle(more, "farmLocked", "locked", false)
  toggle(more, "farmIdlePause", "idle", true)
end

ns.SettingsPage.Add(S.Add, "display", "farmhud.session")
