-- Buttons of the news window (Modules/ChangelogNews.lua) that switch a feature of version 1.3.0 on or off: the farm
-- session window, its map areas, the instance progress window, the gear bars, the link between gear sets and talent
-- specs, the thanks for buffs, the disenchant tooltip and the disenchant tab at the auction house. All go through
-- the store like the settings cards do, the features follow through FG_SETTING_CHANGED.
local _, ns = ...

ns.AddLocale("enUS", {
  ["news.action.instrun"] = "Instance progress",
  ["news.action.gearbar"] = "Gear bars",
  ["news.action.farm"] = "Farm session",
  ["news.action.thanks"] = "Thanks for buffs",
  ["news.action.farmareas"] = "Farm areas on the map",
  ["news.action.gearspec"] = "Gear sets with talent spec",
  ["news.action.disenchant"] = "Disenchant tooltip",
  ["news.action.disenchanttab"] = "Disenchant tab at the auction house",
})
ns.AddLocale("deDE", {
  ["news.action.instrun"] = "Instanz-Fortschritt",
  ["news.action.gearbar"] = "Ausrüstungsleisten",
  ["news.action.farm"] = "Farm-Sitzung",
  ["news.action.thanks"] = "Danke für Buffs",
  ["news.action.farmareas"] = "Farmgebiete auf der Karte",
  ["news.action.gearspec"] = "Ausrüstungssets mit Skillung",
  ["news.action.disenchant"] = "Entzauber-Tooltip",
  ["news.action.disenchanttab"] = "Reiter Entzaubern im Auktionshaus",
})

local News, Store = ns.ChangelogNews, ns.Store

-- Off until the player switches it on (no stored value counts as off).
News.RegisterAction("instrun", {
  key = "news.action.instrun",
  icon = "instances",
  isOn = function()
    return Store.get("settings.instRunWindow") == true
  end,
  set = function(on)
    Store.set("settings.instRunWindow", on == true)
  end,
})

News.RegisterAction("gearbar", {
  key = "news.action.gearbar",
  icon = "gearbars",
  isOn = function()
    return Store.get("settings.gearBar.enabled") == true
  end,
  set = function(on)
    Store.set("settings.gearBar.enabled", on == true)
  end,
})

-- The window of the farm session; the session itself counts while the window is hidden.
News.RegisterAction("farm", {
  key = "news.action.farm",
  icon = "farm",
  isOn = function()
    return Store.get("settings.farmWindow") == true
  end,
  set = function(on)
    Store.set("settings.farmWindow", on == true)
  end,
})

-- Off until the player switches it on (the store default is off).
News.RegisterAction("thanks", {
  key = "news.action.thanks",
  icon = "wishlist",
  isOn = function()
    return Store.get("settings.thanks") == true
  end,
  set = function(on)
    Store.set("settings.thanks", on == true)
  end,
})

-- On by default: only an explicit false counts as off.
News.RegisterAction("farmareas", {
  key = "news.action.farmareas",
  icon = "map",
  isOn = function()
    return Store.get("settings.farmAreas") ~= false
  end,
  set = function(on)
    Store.set("settings.farmAreas", on == true)
  end,
})

-- Both directions of the link (a set switches the spec, a spec switches the set) are one switch here.
News.RegisterAction("gearspec", {
  key = "news.action.gearspec",
  icon = "talents",
  isOn = function()
    return Store.get("settings.gearBar.setSwitchSpec") ~= false and Store.get("settings.gearBar.specSwitchSet") ~= false
  end,
  set = function(on)
    Store.set("settings.gearBar.setSwitchSpec", on == true)
    Store.set("settings.gearBar.specSwitchSet", on == true)
  end,
})

News.RegisterAction("disenchant", {
  key = "news.action.disenchant",
  icon = "professions",
  isOn = function()
    return Store.get("settings.disenchantTip") ~= false
  end,
  set = function(on)
    Store.set("settings.disenchantTip", on == true)
  end,
})

News.RegisterAction("disenchanttab", {
  key = "news.action.disenchanttab",
  icon = "search",
  isOn = function()
    return Store.get("settings.disenchantScan") ~= false
  end,
  set = function(on)
    Store.set("settings.disenchantScan", on == true)
  end,
})
