-- Settings card "Instance progress" (feature Instances of the group World): the switches and the scale of the
-- instance progress window (Modules/InstanceRunWindow.lua). Every change goes through the store, the window
-- follows through FG_SETTING_CHANGED.
local _, ns = ...
local W, WL = ns.W, ns.InstanceRunWindowLogic

local S = {}
ns.InstanceRunSettings = S

ns.AddLocale("enUS", {
  ["instrun.set.heading"] = "Instance progress",
  ["instrun.set.hint"] = "A small window inside dungeons and raids with the clock, mob XP, money and the bosses and rares of the instance. A click on a living one targets it.",
  ["instrun.set.enabled"] = "Show the instance progress window",
  ["instrun.set.raids"] = "Show it in raids",
  ["instrun.set.solo"] = "Show it when I am not in a group",
  ["instrun.set.rares"] = "Show rare enemies",
  ["instrun.set.raresTip"] = "Lists the rare enemies of the instance below the bosses, from the start.",
  ["instrun.set.locked"] = "Lock the position",
  ["instrun.set.lockedTip"] = "The window cannot be moved with the mouse. In combat it cannot be moved either, because the targeting buttons stay where they are.",
  ["instrun.set.scale"] = "Window size",
  ["instrun.set.askReset"] = "Ask on entering whether to reset the tracking",
  ["instrun.set.askResetTip"] = "When you enter an instance alive and the window holds kills, time or loot of your last visit, a small question offers to reset the tracking or continue.",
})
ns.AddLocale("deDE", {
  ["instrun.set.heading"] = "Instanzfortschritt",
  ["instrun.set.hint"] = "Ein kleines Fenster in Dungeons und Raids mit Zeit, Mob-XP, Gold sowie den Bossen und Seltenen der Instanz. Ein Klick auf einen lebenden Gegner visiert ihn an.",
  ["instrun.set.enabled"] = "Instanzfortschritt-Fenster anzeigen",
  ["instrun.set.raids"] = "In Raids anzeigen",
  ["instrun.set.solo"] = "Anzeigen, wenn ich in keiner Gruppe bin",
  ["instrun.set.rares"] = "Seltene Gegner anzeigen",
  ["instrun.set.raresTip"] = "Listet die seltenen Gegner der Instanz von Anfang an unter den Bossen auf.",
  ["instrun.set.locked"] = "Position sperren",
  ["instrun.set.lockedTip"] = "Das Fenster lässt sich nicht mit der Maus verschieben. Im Kampf geht das ohnehin nicht, weil die Anvisieren-Knöpfe an ihrem Platz bleiben.",
  ["instrun.set.scale"] = "Fenstergröße",
  ["instrun.set.askReset"] = "Beim Betreten fragen, ob das Tracking zurückgesetzt wird",
  ["instrun.set.askResetTip"] = "Betrittst du eine Instanz lebend und das Fenster enthält Kills, Zeit oder Beute deines letzten Besuchs, fragt ein kleines Fenster, ob du das Tracking zurücksetzen oder fortsetzen willst.",
})

local function percent(value)
  return string.format("%d %%", math.floor(value + 0.5))
end

local function toggle(view, key, id, tip)
  local path = "settings." .. key
  local control = W.Toggle(view.content, {
    key = "instrun.set." .. id,
    get = function()
      local v = ns.Store.get(path)
      return v == true or (v == nil and key ~= "instRunLocked" and key ~= "instRunWindow")
    end,
    set = function(v)
      ns.Store.set(path, v == true)
    end,
    tooltip = "instrun.set." .. id,
    tooltipText = tip and ("instrun.set." .. id .. "Tip") or nil,
  })
  control.fgId = "instrun-" .. id
  view.stack:Add(control, { height = 24, gap = 6 })
end

function S.Add(view)
  ns.AddHeading(view, "instrun.set.heading")
  ns.AddParagraph(view, "instrun.set.hint", { role = "micro", color = "textMuted", gap = 6 })
  toggle(view, "instRunWindow", "enabled")
  -- Where it shows and how it looks is set once: behind "More settings".
  view = W.Accordion(view, { id = view.id or "instances.run" })
  toggle(view, "instRunRaids", "raids")
  toggle(view, "instRunSolo", "solo")
  toggle(view, "instRunRares", "rares", true)
  toggle(view, "instRunLocked", "locked", true)
  toggle(view, "instRunAskReset", "askReset", true)
  local slider = W.Slider(view.content, {
    key = "instrun.set.scale",
    min = WL.SCALE_MIN,
    max = WL.SCALE_MAX,
    step = WL.SCALE_STEP,
    get = function()
      return WL.Scale(ns.Store.get("settings.instRunScale")) * 100
    end,
    set = function(value)
      ns.Store.set("settings.instRunScale", value)
    end,
    format = percent,
    tooltip = "instrun.set.scale",
  })
  slider.fgId = "instrun-scale"
  view.stack:Add(slider, { height = 42, width = 320, gap = 6 })
end

ns.SettingsPage.Add(S.Add, "social", "instances.run")
