-- Settings card "Thanks for buffs" (Modules/Thanks.lua): switch, mode, text, pause per caster, filters
-- and a preview button that only writes the line to my own chat.
local _, ns = ...
local W, Store, TL = ns.W, ns.Store, ns.ThanksLogic

local S = {}
ns.ThanksSettings = S

ns.AddLocale("enUS", {
  ["thanks.set.heading"] = "Thanks for buffs",
  ["thanks.tip.enable"] = "Thanks players who buff you, once per\nplayer and pause. Never in combat.",
  ["thanks.set.mode"] = "How to thank",
  ["thanks.tip.mode"] = "Emote: the /thank emote.\nWhisper: your text as a whisper.\nSay: name and text in say.",
  ["thanks.set.text"] = "Text",
  ["thanks.set.textHint"] = "{name} is the player, {spell} the buff.\nSay starts with the name when the text has no {name}.\nOutdoors the game wants a click for say: a button appears.",
  ["thanks.set.cooldown"] = "Pause per player",
  ["thanks.set.noInstance"] = "Not in instances",
  ["thanks.tip.noInstance"] = "No thanks in dungeons, raids\nand battlegrounds.",
  ["thanks.set.strangers"] = "Only strangers",
  ["thanks.tip.strangers"] = "Skips group, raid, guild and friends.",
  ["thanks.set.preview"] = "Preview",
})
ns.AddLocale("deDE", {
  ["thanks.set.heading"] = "Danke für Buffs",
  ["thanks.tip.enable"] = "Dankt Spielern, die dich buffen, einmal pro\nSpieler und Pause. Nie im Kampf.",
  ["thanks.set.mode"] = "Wie danken",
  ["thanks.tip.mode"] = "Emote: das Emote /danke.\nFlüstern: dein Text als Flüsternachricht.\nSagen: Name und Text im Sagen-Chat.",
  ["thanks.set.text"] = "Text",
  ["thanks.set.textHint"] = "{name} ist der Spieler, {spell} der Buff.\nSagen beginnt mit dem Namen, wenn der Text kein {name} hat.\nIm Freien verlangt das Spiel für Sagen einen Klick: es erscheint eine Schaltfläche.",
  ["thanks.set.cooldown"] = "Pause pro Spieler",
  ["thanks.set.noInstance"] = "Nicht in Instanzen",
  ["thanks.tip.noInstance"] = "Kein Dank in Dungeons, Raids\nund Schlachtfeldern.",
  ["thanks.set.strangers"] = "Nur Fremde",
  ["thanks.tip.strangers"] = "Überspringt Gruppe, Raid, Gilde und Freunde.",
  ["thanks.set.preview"] = "Vorschau",
})

local FIELD_WIDTH = 320
local INDENT = 12

local controls = {}

local function stored(key)
  local value = ns.db.settings[key]
  if value == nil then
    value = Store.defaults.settings[key]
  end
  return value
end

local function add(view, control, opts)
  controls[#controls + 1] = control
  view.stack:Add(control, opts)
  return control
end

local function toggle(view, key, label, tip, id, sub)
  local control = W.Toggle(view.content, {
    key = label,
    tooltip = label,
    tooltipText = tip,
    get = function()
      return stored(key) == true
    end,
    set = function(value)
      Store.set("settings." .. key, value)
    end,
  })
  control.fgId = id
  return add(view, control, { height = 24, gap = 6, indent = sub and INDENT or nil })
end

function S.Add(view)
  ns.AddHeading(view, "thanks.set.heading")
  toggle(view, "thanks", "auto.name.thanks", "thanks.tip.enable", "auto-thanks")

  local options = {}
  for _, mode in ipairs(TL.MODES) do
    options[#options + 1] = { value = mode, key = "thanks.mode." .. mode }
  end
  local mode = W.Dropdown(view.content, {
    key = "thanks.set.mode",
    tooltip = "thanks.set.mode",
    tooltipText = "thanks.tip.mode",
    width = 240,
    options = options,
    get = function()
      return TL.CleanMode(stored("thanksMode"))
    end,
    set = function(value)
      Store.set("settings.thanksMode", TL.CleanMode(value))
    end,
  })
  mode.fgId = "thanks-mode"
  add(view, mode, { height = 46, width = 240, indent = INDENT })

  view.stack:Add(
    W.Text(view.content, { key = "thanks.set.text", role = "ui", color = "textSecondary" }),
    { gap = 4, indent = INDENT }
  )
  local box = W.EditBox(view.content, {
    maxLetters = TL.MAX_TEXT,
    get = function()
      return ns.Thanks.Template()
    end,
    set = function(text)
      Store.set("settings.thanksText", text)
    end,
  })
  box.fgId = "thanks-text"
  add(view, box, { height = 26, width = FIELD_WIDTH, gap = 4, indent = INDENT })
  ns.AddParagraph(view, "thanks.set.textHint", { role = "micro", color = "textMuted" })

  -- Pause, filters and the preview sit behind "More settings".
  local more = W.Accordion(view, { id = view.id or "party.thanks" })
  local cooldown = W.Slider(more.content, {
    key = "thanks.set.cooldown",
    min = TL.COOLDOWN_MIN,
    max = TL.COOLDOWN_MAX,
    step = 1,
    get = function()
      return TL.CleanCooldown(stored("thanksCooldown"))
    end,
    set = function(value)
      Store.set("settings.thanksCooldown", TL.CleanCooldown(value))
    end,
    format = function(value)
      return string.format("%d min", math.floor(value + 0.5))
    end,
  })
  cooldown.fgId = "thanks-cooldown"
  add(more, cooldown, { height = 42, width = FIELD_WIDTH, indent = INDENT })

  toggle(more, "thanksNoInstance", "thanks.set.noInstance", "thanks.tip.noInstance", "thanks-noInstance", true)
  toggle(more, "thanksStrangersOnly", "thanks.set.strangers", "thanks.tip.strangers", "thanks-strangers", true)

  local preview = W.Button(more.content, {
    key = "thanks.set.preview",
    width = 150,
    height = 24,
    onClick = function()
      ns.Thanks.Preview()
    end,
  })
  preview.fgId = "thanks-preview"
  more.stack:Add(preview, { height = 24, width = 150, gap = 10, indent = INDENT })
end

-- The helper switches itself off after errors, and the toggle follows.
ns.On("FG_SETTING_CHANGED", function(_, path)
  if path ~= "settings.thanks" then
    return
  end
  for _, control in ipairs(controls) do
    if control.Refresh then
      control:Refresh()
    end
  end
end)
