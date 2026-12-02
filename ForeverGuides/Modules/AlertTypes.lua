-- The built-in alert types as plain data, registered when the file loads (Modules/Alerts.lua). The types of
-- sub-add-ons are declared here too (owner), so the card looks the same with and without the sub-add-on and a
-- player can set them up beforehand. hidden = true keeps a type out of the card and switched off until its
-- detection is measured in the client.
local _, ns = ...

ns.AddLocale("enUS", {
  ["alerts.bags.full"] = "Bags full",
  ["alerts.bags.full.tip"] = "Warns when no free slot is left in the normal bags (special bags do not count).",
  ["alerts.bags.full.text"] = "Your bags are full.",
  ["alerts.bags.threshold"] = "Warn at this many free slots or fewer",
  ["alerts.fishing.catch"] = "Catch landed",
  ["alerts.fishing.catch.tip"] = "A short signal when a fish lands in your bags.",
  ["alerts.fishing.catch.text"] = "You caught something.",
  ["alerts.fishing.escaped"] = "Fish escaped",
  ["alerts.fishing.escaped.tip"] = "Warns when a hooked fish gets away.",
  ["alerts.fishing.escaped.text"] = "The fish got away.",
  ["alerts.fishing.nobite"] = "Reeled in too early",
  ["alerts.fishing.nobite.tip"] = "Warns when you click while nothing has bitten.",
  ["alerts.fishing.nobite.text"] = "Nothing had bitten yet.",
  ["alerts.fishing.lure"] = "Lure ran out",
  ["alerts.fishing.lure.text"] = "Your lure ran out.",
})
ns.AddLocale("deDE", {
  ["alerts.bags.full"] = "Taschen voll",
  ["alerts.bags.full.tip"] = "Warnt, wenn in den normalen Taschen kein Platz mehr frei ist (Spezialtaschen zählen nicht).",
  ["alerts.bags.full.text"] = "Deine Taschen sind voll.",
  ["alerts.bags.threshold"] = "Warnen bei so vielen freien Plätzen oder weniger",
  ["alerts.fishing.catch"] = "Fang gelandet",
  ["alerts.fishing.catch.tip"] = "Ein kurzes Signal, wenn ein Fisch in deinen Taschen landet.",
  ["alerts.fishing.catch.text"] = "Du hast etwas gefangen.",
  ["alerts.fishing.escaped"] = "Fisch entkommen",
  ["alerts.fishing.escaped.tip"] = "Warnt, wenn ein angebissener Fisch entkommt.",
  ["alerts.fishing.escaped.text"] = "Der Fisch ist entkommen.",
  ["alerts.fishing.nobite"] = "Zu früh eingeholt",
  ["alerts.fishing.nobite.tip"] = "Warnt, wenn du klickst, obwohl noch nichts angebissen hat.",
  ["alerts.fishing.nobite.text"] = "Es hatte noch nichts angebissen.",
  ["alerts.fishing.lure"] = "Köder abgelaufen",
  ["alerts.fishing.lure.text"] = "Dein Köder ist abgelaufen.",
})

local TYPES = {
  {
    id = "bags.full",
    category = "general",
    labelKey = "alerts.bags.full",
    hintKey = "alerts.bags.full.tip",
    default = { on = true, sound = "RAID_WARNING", visual = "center", throttle = 30, repeatSec = 0 },
    text = "alerts.bags.full.text",
    level = true,
    params = {
      {
        id = "threshold",
        kind = "slider",
        min = 0,
        max = 20,
        step = 1,
        default = 0,
        labelKey = "alerts.bags.threshold",
      },
    },
  },
  {
    id = "fishing.catch",
    category = "fishing",
    labelKey = "alerts.fishing.catch",
    hintKey = "alerts.fishing.catch.tip",
    default = { on = false, sound = "AUCTION_WINDOW_OPEN", visual = "none", throttle = 0, repeatSec = 0 },
    text = "alerts.fishing.catch.text",
    owner = "fishing",
  },
  {
    id = "fishing.escaped",
    category = "fishing",
    labelKey = "alerts.fishing.escaped",
    hintKey = "alerts.fishing.escaped.tip",
    default = { on = false, sound = "ALARM_CLOCK_WARNING_2", visual = "center", throttle = 0, repeatSec = 0 },
    text = "alerts.fishing.escaped.text",
    owner = "fishing",
  },
  {
    id = "fishing.nobite",
    category = "fishing",
    labelKey = "alerts.fishing.nobite",
    hintKey = "alerts.fishing.nobite.tip",
    default = { on = false, sound = "IG_MAINMENU_OPTION_CHECKBOX_ON", visual = "none", throttle = 0, repeatSec = 0 },
    text = "alerts.fishing.nobite.text",
    owner = "fishing",
  },
  {
    id = "fishing.lure",
    category = "fishing",
    labelKey = "alerts.fishing.lure",
    default = { on = false, sound = "ALARM_CLOCK_WARNING_2", visual = "center", throttle = 0, repeatSec = 0 },
    text = "alerts.fishing.lure.text",
    owner = "fishing",
    hidden = true,
  },
}

for _, def in ipairs(TYPES) do
  ns.Alerts.Register(def)
end
