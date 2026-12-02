-- Hands the add-on to the main add-on once everything is built: from here on "/fg angeln", the key and the
-- Addons tab reach it.
local _, fish = ...
if not fish.FG then
  return
end

-- Every file ran: the controller may start on the saved data from now on (C.Bootstrap).
fish.ready = true

fish.FG.FishingLauncher.Register({
  -- StatusText(true) adds the line of the spell search.
  StatusText = fish.Controller.StatusText,
  KeyText = fish.Controller.KeyText,
  Show = fish.Card.Show,
  Journal = function()
    fish.FG.Main.Show("fishing/journal")
  end,
  -- The page "Fishing" of the main window: the launcher registers it and builds the hub into its container.
  BuildHub = fish.Hub.Build,
  -- Opens a tab of the page by its route ("places", "stats", "places/zone/17").
  OpenTab = function(path)
    fish.FG.Main.Show("fishing/" .. tostring(path or ""):gsub("^/+", ""))
  end,
  -- The tracker, once its file exists: nothing happens before.
  Tracker = {
    Toggle = function()
      local tracker = fish.Tracker
      if type(tracker) == "table" and type(tracker.Toggle) == "function" then
        tracker.Toggle()
      end
    end,
  },
  -- The fishing places for the panel of the world map: the fish of the area a zone name belongs to, the
  -- icon and the quality color of a fish, its item tooltip and the way to the places on the page.
  Places = {
    ForNames = function(names)
      return fish.PlacesLogic.ForNames(fish.PlacesData, names, fish.Game.AreaName, fish.Game.FishName)
    end,
    Icon = fish.Game.ItemIcon,
    ColorName = function(name, id)
      return fish.JournalDetail.ColorName(name, fish.Game.ItemQuality(id))
    end,
    ShowItem = function(owner, id, name)
      fish.JournalDetail.ShowItem(owner, id, name, nil, nil)
    end,
    Percent = fish.PlacesLogic.Percent,
    Open = function()
      fish.FG.Main.Show("fishing/places")
    end,
    OpenZone = function(id)
      fish.FG.Main.Show("fishing/places/zone/" .. tostring(id))
    end,
  },
  -- The parts, for the tests of the main add-on.
  Fish = fish,
})
