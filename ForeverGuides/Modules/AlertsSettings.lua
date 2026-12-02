-- Feature "Sounds & alerts" (card alerts.main): the master switch, the sound channel and one block per alert type
-- from the registry (Modules/Alerts.lua), grouped by category. Per alert: switch, sound with a preview, display and
-- a test button; throttle, repeat and the parameters of the types sit behind one "More settings" (SF.MORE in
-- Modules/SettingsFeatures.lua lists their ids). An empty category
-- is not shown. Every change goes through Alerts.Set, which stores only what differs from the type default.
local _, ns = ...
local W, Alerts, AL = ns.W, ns.Alerts, ns.AlertsLogic

local S = {}
ns.AlertsSettings = S

ns.AddLocale("enUS", {
  ["alerts.heading"] = "Sounds and alerts",
  ["alerts.hint"] = "Sounds and short messages for things that need your attention. Each alert has its own switch, sound and display.\nThe sounds play on the channel chosen below. With the main volume channel the game volume applies, at volume 0 an alert stays silent.",
  ["alerts.master"] = "Sounds and alerts",
  ["alerts.master.tip"] = "On by default.\nOff silences every alert and hides its message.",
  ["alerts.channel"] = "Sound channel",
  ["alerts.channel.tip"] = "Main volume follows the master volume of the game, effects follow the effects volume. The add-on never changes a sound setting of the game.",
  ["alerts.channel.master"] = "Main volume",
  ["alerts.channel.sfx"] = "Effects volume",
  ["alerts.set.sound"] = "Sound",
  ["alerts.set.sound.tip"] = "Choosing a sound plays it once.",
  ["alerts.set.visual"] = "Message",
  ["alerts.set.visual.tip"] = "Where the text of the alert appears.",
  ["alerts.visual.none"] = "None",
  ["alerts.visual.center"] = "Center of the screen",
  ["alerts.visual.toast"] = "Toast",
  ["alerts.visual.both"] = "Center and toast",
  ["alerts.set.test"] = "Test",
  ["alerts.set.test.tip"] = "Plays the sound and shows the message of this alert once.",
  ["alerts.set.throttle"] = "Pause between alerts",
  ["alerts.set.throttle.tip"] = "The same alert fires again after this many seconds at the earliest. 0 means no pause.",
  ["alerts.set.repeat"] = "Repeat while it lasts",
  ["alerts.set.repeat.tip"] = "Reminds again after this many seconds as long as the condition holds. 0 means no repeat.",
  ["alerts.set.seconds"] = "%d s",
  ["alerts.needs.fishing"] = "Needs the fishing help.",
  ["alerts.custom.help"] = "Put your own sounds as 1.ogg to 8.ogg (or .mp3) in the folder Interface\\AddOns\\ForeverGuides_Sounds. The game only finds new files after a restart of the game, a /reload is not enough.",
})
ns.AddLocale("deDE", {
  ["alerts.heading"] = "Töne und Hinweise",
  ["alerts.hint"] = "Töne und kurze Meldungen für Dinge, die deine Aufmerksamkeit brauchen. Jeder Hinweis hat einen eigenen Schalter, Ton und eine eigene Anzeige.\nDie Töne spielen auf dem unten gewählten Kanal. Beim Kanal Hauptlautstärke gilt die Spiellautstärke, bei Lautstärke 0 bleibt ein Hinweis stumm.",
  ["alerts.master"] = "Töne und Hinweise",
  ["alerts.master.tip"] = "Standard an.\nAus schaltet jeden Hinweis stumm und blendet seine Meldung aus.",
  ["alerts.channel"] = "Tonkanal",
  ["alerts.channel.tip"] = "Hauptlautstärke folgt der Gesamtlautstärke des Spiels, Effekte folgen der Effektlautstärke. Das Addon ändert nie eine Toneinstellung des Spiels.",
  ["alerts.channel.master"] = "Hauptlautstärke",
  ["alerts.channel.sfx"] = "Effektlautstärke",
  ["alerts.set.sound"] = "Ton",
  ["alerts.set.sound.tip"] = "Die Auswahl eines Tons spielt ihn einmal ab.",
  ["alerts.set.visual"] = "Meldung",
  ["alerts.set.visual.tip"] = "Wo der Text des Hinweises erscheint.",
  ["alerts.visual.none"] = "Keine",
  ["alerts.visual.center"] = "Bildschirmmitte",
  ["alerts.visual.toast"] = "Toast",
  ["alerts.visual.both"] = "Mitte und Toast",
  ["alerts.set.test"] = "Testen",
  ["alerts.set.test.tip"] = "Spielt den Ton und zeigt die Meldung dieses Hinweises einmal.",
  ["alerts.set.throttle"] = "Pause zwischen Hinweisen",
  ["alerts.set.throttle.tip"] = "Derselbe Hinweis kommt frühestens nach so vielen Sekunden wieder. 0 heißt keine Pause.",
  ["alerts.set.repeat"] = "Wiederholen, solange es gilt",
  ["alerts.set.repeat.tip"] = "Erinnert nach so vielen Sekunden erneut, solange die Bedingung gilt. 0 heißt keine Wiederholung.",
  ["alerts.set.seconds"] = "%d s",
  ["alerts.needs.fishing"] = "Braucht die Angelhilfe.",
  ["alerts.custom.help"] = "Lege eigene Töne als 1.ogg bis 8.ogg (oder .mp3) in den Ordner Interface\\AddOns\\ForeverGuides_Sounds. Neue Dateien erkennt das Spiel erst nach einem Neustart des Spiels, ein /reload reicht nicht.",
})

local function fgId(def, field)
  return "alerts-" .. def.id:gsub("%.", "-") .. "-" .. field
end

local function seconds(v)
  return string.format(ns.L["alerts.set.seconds"], math.floor(v + 0.5))
end

local function soundOptions()
  local out = { { value = AL.NO_SOUND, key = "alerts.sound.none" } }
  for _, s in ipairs(AL.AvailableSounds(rawget(_G, "SOUNDKIT"))) do
    out[#out + 1] = { value = s.name, key = s.key }
  end
  for slot = 1, AL.CUSTOM_SLOTS do
    out[#out + 1] = { value = "custom:" .. slot, text = string.format(ns.L["alerts.sound.custom"], slot) }
  end
  return out
end

local VISUAL_OPTIONS = {
  { value = "none", key = "alerts.visual.none" },
  { value = "center", key = "alerts.visual.center" },
  { value = "toast", key = "alerts.visual.toast" },
  { value = "both", key = "alerts.visual.both" },
}

local CHANNEL_OPTIONS = {
  { value = "Master", key = "alerts.channel.master" },
  { value = "SFX", key = "alerts.channel.sfx" },
}

local function dropdown(view, def, field, labelKey, tipKey, options, set)
  local item = W.Dropdown(view.content, {
    key = labelKey,
    tooltipText = tipKey,
    width = 240,
    options = options,
    get = function()
      return Alerts.Resolve(def.id)[field]
    end,
    set = set,
  })
  item.fgId = fgId(def, field)
  view.stack:Add(item, { height = 46, width = 240, gap = 2 })
  return item
end

local function slider(view, def, field, labelKey, tipKey, min, max, step, format)
  local item = W.Slider(view.content, {
    key = labelKey,
    tooltipText = tipKey,
    min = min,
    max = max,
    step = step,
    get = function()
      return Alerts.Resolve(def.id)[field]
    end,
    set = function(v)
      Alerts.Set(def.id, field, v)
    end,
    format = format,
  })
  item.fgId = fgId(def, field)
  view.stack:Add(item, { height = 42, width = 320, gap = 2 })
  return item
end

local function alertRow(view, def)
  local toggle = W.Toggle(view.content, {
    key = def.labelKey,
    get = function()
      return Alerts.Resolve(def.id).on
    end,
    set = function(v)
      Alerts.Set(def.id, "on", v == true)
    end,
    tooltip = def.labelKey,
    tooltipText = def.hintKey,
  })
  toggle.fgId = fgId(def, "on")
  view.stack:Add(toggle, { height = 24, gap = 2 })
  if def.owner == "fishing" then
    ns.AddParagraph(view, "alerts.needs.fishing", { role = "micro", color = "textMuted", gap = 2 })
  end
  dropdown(view, def, "sound", "alerts.set.sound", "alerts.set.sound.tip", soundOptions(), function(v)
    Alerts.Set(def.id, "sound", v)
    Alerts.Preview(v)
  end)
  dropdown(view, def, "visual", "alerts.set.visual", "alerts.set.visual.tip", VISUAL_OPTIONS, function(v)
    Alerts.Set(def.id, "visual", v)
  end)
  local test = W.Button(view.content, {
    key = "alerts.set.test",
    width = 120,
    height = 26,
    tooltip = "alerts.set.test",
    tooltipText = "alerts.set.test.tip",
    onClick = function()
      Alerts.Test(def.id)
    end,
  })
  test.fgId = fgId(def, "test")
  view.stack:Add(test, { height = 26, width = 120, gap = 4 })
end

-- Pause, repeat and the parameters of every shown alert, one block per alert inside the one "More settings".
local function moreRows(more, def)
  ns.AddHeading(more, def.labelKey, { role = "h3", gap = 2 })
  slider(more, def, "throttle", "alerts.set.throttle", "alerts.set.throttle.tip", 0, AL.MAX_SECONDS, 5, seconds)
  if def.level then
    slider(more, def, "repeatSec", "alerts.set.repeat", "alerts.set.repeat.tip", 0, AL.MAX_SECONDS, 5, seconds)
  end
  for _, p in ipairs(def.params or {}) do
    slider(more, def, p.id, p.labelKey, p.tipKey, p.min, p.max, p.step)
  end
end

function S.Add(view)
  ns.AddHeading(view, "alerts.heading")
  ns.AddParagraph(view, "alerts.hint", { role = "micro", color = "textMuted", gap = 6 })
  local master = W.Toggle(view.content, {
    key = "alerts.master",
    get = Alerts.MasterOn,
    set = function(v)
      Alerts.SetMaster(v == true)
    end,
    tooltip = "alerts.master",
    tooltipText = "alerts.master.tip",
  })
  master.fgId = "alerts-master"
  view.stack:Add(master, { height = 24, gap = 6 })
  local channel = W.Dropdown(view.content, {
    key = "alerts.channel",
    tooltipText = "alerts.channel.tip",
    width = 240,
    options = CHANNEL_OPTIONS,
    get = Alerts.Channel,
    set = Alerts.SetChannel,
  })
  channel.fgId = "alerts-channel"
  view.stack:Add(channel, { height = 46, width = 240, gap = 4 })
  ns.AddParagraph(view, "alerts.custom.help", { role = "micro", color = "textMuted", gap = 8 })
  for _, cat in ipairs(AL.CATEGORIES) do
    local list = Alerts.List(cat.id)
    if #list > 0 then
      ns.AddHeading(view, cat.titleKey, { role = "h3", gap = 4 })
      for _, def in ipairs(list) do
        alertRow(view, def)
      end
    end
  end
  local more = W.Accordion(view, { id = "alerts.main" })
  for _, def in ipairs(Alerts.List()) do
    moreRows(more, def)
  end
end

-- A type registered after the page was built shows up without a /reload.
ns.On("FG_ALERT_REGISTERED", function()
  ns.Debounce("alerts-settings-rebuild", 0, function()
    local page = ns.SettingsPage.page
    if page and page.features and page.features.alerts then
      page:Rebuild("alerts")
    end
  end)
end)

ns.SettingsPage.Add(S.Add, "alerts", "alerts.main")
