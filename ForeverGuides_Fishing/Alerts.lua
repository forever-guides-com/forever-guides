-- Fishing helper, the failed-cast alerts: the game reports "the fish got away" and "nothing had bitten" as red error
-- text (UI_ERROR_MESSAGE). The texts are compared with the global strings of the client, never with fixed words.
-- The alerts themselves (switch, sound, display) live in the general alert system, both are off by default.
local _, fish = ...
if not fish.FG then
  return
end

local FG = fish.FG

local Watch = {}
fish.AlertsWatch = Watch

-- Global string of the client -> alert id.
Watch.MESSAGES = {
  ERR_FISH_ESCAPED = "fishing.escaped",
  ERR_FISH_NOT_HOOKED = "fishing.nobite",
}

function Watch.OnError(message)
  message = FG.AutoGuard.Safe(message)
  if type(message) ~= "string" then
    return
  end
  local alerts = rawget(FG, "Alerts")
  for name, id in pairs(Watch.MESSAGES) do
    if rawget(_G, name) == message and alerts and alerts.Fire then
      alerts.Fire(id)
      return
    end
  end
end

FG.On("UI_ERROR_MESSAGE", function(_, _, message)
  FG.Safe("fishing-alerts", Watch.OnError, message)
end)
