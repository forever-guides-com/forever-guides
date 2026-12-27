-- Settings card "Gear bars" (Modules/GearBar.lua) in the feature Inventory: the global options (show, rotation,
-- mount, gathering and crafting gear, ready alert) and the button to the page Gear bars, where the bars, their
-- slots, layout and position are set up. Every change goes through Store.set, the bars follow at once through
-- FG_SETTING_CHANGED (a change in a fight waits for its end).
local _, ns = ...
local W, Store = ns.W, ns.Store
local GB = ns.GearBarLogic

local S = {}
ns.GearBarSettings = S

ns.AddLocale("enUS", {
  ["gearbar.set.heading"] = "Gear bars",
  ["gearbar.set.hint"] = "Bars with the worn items you pick. Click uses an item with a use effect, hovering, right click or a click on any other item opens a list of items that fit the slot. A swap in a fight waits and runs when the fight is over. Bars, slots, position and size are set up on their own page.",
  ["gearbar.set.enabled"] = "Show the gear bars",
  ["gearbar.set.setup"] = "Set up bars",
  ["gearbar.set.setup.tip"] = "Opens the page Gear bars: add bars for trinkets or weapons, pick their slots, place, pin and size them.",
  ["gearbar.set.combatWeaponSwap"] = "Swap weapons in combat (list of the weapon slots)",
  ["gearbar.set.showFishingPoles"] = "Show fishing poles in the item lists",
  ["gearbar.set.showProfessionItems"] = "Show profession tools and items with a profession bonus in the item lists",
  ["gearbar.set.rotation"] = "Rotate trinkets automatically",
  ["gearbar.set.rotationRings"] = "Rotate rings too",
  ["gearbar.set.rotationMin"] = "Swap when the worn item has more cooldown than",
  ["gearbar.set.mountSwap"] = "Mount trinket: wear it while mounted",
  ["gearbar.set.mountSlot"] = "Slot of the mount trinket",
  ["gearbar.set.mountSlot.13"] = "Trinket 1",
  ["gearbar.set.mountSlot.14"] = "Trinket 2",
  ["gearbar.set.mountNoInstance"] = "Mount trinket: not in dungeons and raids",
  ["gearbar.set.mountNoPvp"] = "Mount trinket: not in battlegrounds and arenas",
  ["gearbar.set.mountNoTarget"] = "Mount trinket: not while an enemy is targeted",
  ["gearbar.set.gatherGear"] = "Wear gathering gear at herbs, ore veins and skinnable corpses",
  ["gearbar.set.gatherHerbs"] = "Gathering gear: herbs",
  ["gearbar.set.gatherMining"] = "Gathering gear: mining",
  ["gearbar.set.gatherSkinning"] = "Gathering gear: skinning",
  ["gearbar.set.craftGear"] = "Wear crafting gear while a profession window is open",
  ["gearbar.set.argentSwap"] = "Argent Dawn trinket in Stratholme and Scholomance",
  ["gearbar.set.argentSlot"] = "Slot of the Argent Dawn trinket",
  ["gearbar.set.argentSlot.13"] = "Trinket 1",
  ["gearbar.set.argentSlot.14"] = "Trinket 2",
  ["gearbar.set.alertSoon"] = "Warn shortly before an item is ready",
  ["gearbar.set.alertSoonSeconds"] = "Warning time before it is ready",
  ["gearbar.rot.rank"] = "Rotation priority %d",
  ["gearbar.rot.keep"] = "Kept while ready",
  ["gearbar.rot.delay"] = "Stays %d seconds after a use",
  ["gearbar.rot.cannot"] = "Only items with a use effect can join the rotation of a trinket slot (rings only with the ring rotation).",
  ["gearbar.soon"] = "%s is ready in %d seconds.",
  ["gearbar.set.alertChat"] = "Chat message when an item is ready",
  ["gearbar.set.alertCenter"] = "Message in the screen center",
  ["gearbar.set.alertSound"] = "Sound",
  ["gearbar.set.alertFlash"] = "Flash the button",
  ["gearbar.set.setSwitchSpec"] = "A set linked to a talent group also switches the talent group",
  ["gearbar.set.specSwitchSet"] = "Switching the talent group puts on the linked set",
  ["gearbar.ready"] = "%s is ready.",
  ["gearbar.busy"] = "Try again in a moment.",
  ["gearbar.noswap"] = "This item cannot go into that slot right now.",
  ["gearbar.slot.1"] = "Head",
  ["gearbar.slot.2"] = "Neck",
  ["gearbar.slot.3"] = "Shoulders",
  ["gearbar.slot.4"] = "Shirt",
  ["gearbar.slot.5"] = "Chest",
  ["gearbar.slot.6"] = "Waist",
  ["gearbar.slot.7"] = "Legs",
  ["gearbar.slot.8"] = "Feet",
  ["gearbar.slot.9"] = "Wrists",
  ["gearbar.slot.10"] = "Hands",
  ["gearbar.slot.11"] = "Ring 1",
  ["gearbar.slot.12"] = "Ring 2",
  ["gearbar.slot.13"] = "Trinket 1",
  ["gearbar.slot.14"] = "Trinket 2",
  ["gearbar.slot.15"] = "Back",
  ["gearbar.slot.16"] = "Main hand",
  ["gearbar.slot.17"] = "Off hand",
  ["gearbar.slot.18"] = "Ranged",
  ["gearbar.slot.19"] = "Tabard",
  ["binding.gearUse1"] = "Use Head",
  ["binding.gearUse6"] = "Use Waist",
  ["binding.gearUse8"] = "Use Feet",
  ["binding.gearUse10"] = "Use Hands",
  ["binding.gearUse13"] = "Use Trinket 1",
  ["binding.gearUse14"] = "Use Trinket 2",
  ["binding.gearUse15"] = "Use Back",
  ["binding.gearUse16"] = "Use Main hand",
  ["binding.gearUse17"] = "Use Off hand",
})
ns.AddLocale("deDE", {
  ["gearbar.set.heading"] = "Ausrüstungsleisten",
  ["gearbar.set.hint"] = "Leisten mit den getragenen Items, die du wählst. Ein Klick benutzt ein Item mit Benutzen-Effekt. Darüberfahren, Rechtsklick oder ein Klick auf ein anderes Item öffnet die Liste der Items, die in den Platz passen. Ein Wechsel im Kampf wartet und läuft nach dem Kampf. Leisten, Plätze, Position und Größe richtest du auf einer eigenen Seite ein.",
  ["gearbar.set.enabled"] = "Ausrüstungsleisten anzeigen",
  ["gearbar.set.setup"] = "Leisten einrichten",
  ["gearbar.set.setup.tip"] = "Öffnet die Seite Ausrüstungsleisten: Leisten für Schmuck oder Waffen anlegen, Plätze wählen, platzieren, anpinnen und skalieren.",
  ["gearbar.set.combatWeaponSwap"] = "Waffen im Kampf wechseln (Liste der Waffenplätze)",
  ["gearbar.set.showFishingPoles"] = "Angelruten in den Itemlisten zeigen",
  ["gearbar.set.showProfessionItems"] = "Berufswerkzeuge und Items mit Berufsbonus in den Itemlisten zeigen",
  ["gearbar.set.rotation"] = "Schmuckstücke automatisch rotieren",
  ["gearbar.set.rotationRings"] = "Ringe ebenfalls rotieren",
  ["gearbar.set.rotationMin"] = "Wechseln, wenn das getragene Item mehr Abklingzeit hat als",
  ["gearbar.set.mountSwap"] = "Reittier-Schmuck: beim Reiten tragen",
  ["gearbar.set.mountSlot"] = "Platz des Reittier-Schmucks",
  ["gearbar.set.mountSlot.13"] = "Schmuck 1",
  ["gearbar.set.mountSlot.14"] = "Schmuck 2",
  ["gearbar.set.mountNoInstance"] = "Reittier-Schmuck: nicht in Dungeons und Schlachtzügen",
  ["gearbar.set.mountNoPvp"] = "Reittier-Schmuck: nicht in Schlachtfeldern und Arenen",
  ["gearbar.set.mountNoTarget"] = "Reittier-Schmuck: nicht, solange ein Gegner anvisiert ist",
  ["gearbar.set.gatherGear"] = "Sammelausrüstung bei Kräutern, Erzadern und häutbaren Kadavern tragen",
  ["gearbar.set.gatherHerbs"] = "Sammelausrüstung: Kräuter",
  ["gearbar.set.gatherMining"] = "Sammelausrüstung: Bergbau",
  ["gearbar.set.gatherSkinning"] = "Sammelausrüstung: Kürschnerei",
  ["gearbar.set.craftGear"] = "Herstellungsausrüstung tragen, solange ein Berufefenster offen ist",
  ["gearbar.set.argentSwap"] = "Schmuck der Argentumdämmerung in Stratholme und Scholomance",
  ["gearbar.set.argentSlot"] = "Platz des Schmucks der Argentumdämmerung",
  ["gearbar.set.argentSlot.13"] = "Schmuck 1",
  ["gearbar.set.argentSlot.14"] = "Schmuck 2",
  ["gearbar.set.alertSoon"] = "Kurz vor der Bereitschaft eines Items warnen",
  ["gearbar.set.alertSoonSeconds"] = "Vorwarnzeit vor der Bereitschaft",
  ["gearbar.rot.rank"] = "Rotationspriorität %d",
  ["gearbar.rot.keep"] = "Wird behalten, solange es bereit ist",
  ["gearbar.rot.delay"] = "Bleibt nach einer Benutzung %d Sekunden",
  ["gearbar.rot.cannot"] = "Nur Items mit Benutzungseffekt können in die Rotation eines Schmuckplatzes (Ringe nur mit der Ringrotation).",
  ["gearbar.soon"] = "%s ist in %d Sekunden bereit.",
  ["gearbar.set.alertChat"] = "Chatnachricht, wenn ein Item bereit ist",
  ["gearbar.set.alertCenter"] = "Meldung in der Bildschirmmitte",
  ["gearbar.set.alertSound"] = "Ton",
  ["gearbar.set.alertFlash"] = "Knopf blinken lassen",
  ["gearbar.set.setSwitchSpec"] = "Ein mit einer Skillung verknüpftes Set wechselt auch die Skillung",
  ["gearbar.set.specSwitchSet"] = "Ein Skillungswechsel legt das verknüpfte Set an",
  ["gearbar.ready"] = "%s ist bereit.",
  ["gearbar.busy"] = "Gleich noch einmal versuchen.",
  ["gearbar.noswap"] = "Dieses Item passt gerade nicht in den Platz.",
  ["gearbar.slot.1"] = "Kopf",
  ["gearbar.slot.2"] = "Hals",
  ["gearbar.slot.3"] = "Schultern",
  ["gearbar.slot.4"] = "Hemd",
  ["gearbar.slot.5"] = "Brust",
  ["gearbar.slot.6"] = "Taille",
  ["gearbar.slot.7"] = "Beine",
  ["gearbar.slot.8"] = "Füße",
  ["gearbar.slot.9"] = "Handgelenke",
  ["gearbar.slot.10"] = "Hände",
  ["gearbar.slot.11"] = "Ring 1",
  ["gearbar.slot.12"] = "Ring 2",
  ["gearbar.slot.13"] = "Schmuck 1",
  ["gearbar.slot.14"] = "Schmuck 2",
  ["gearbar.slot.15"] = "Rücken",
  ["gearbar.slot.16"] = "Waffenhand",
  ["gearbar.slot.17"] = "Schildhand",
  ["gearbar.slot.18"] = "Distanzwaffe",
  ["gearbar.slot.19"] = "Wappenrock",
  ["binding.gearUse1"] = "Kopf benutzen",
  ["binding.gearUse6"] = "Taille benutzen",
  ["binding.gearUse8"] = "Füße benutzen",
  ["binding.gearUse10"] = "Hände benutzen",
  ["binding.gearUse13"] = "Schmuck 1 benutzen",
  ["binding.gearUse14"] = "Schmuck 2 benutzen",
  ["binding.gearUse15"] = "Rücken benutzen",
  ["binding.gearUse16"] = "Waffenhand benutzen",
  ["binding.gearUse17"] = "Schildhand benutzen",
})

local function cfg()
  return GB.Clean(ns.db.settings.gearBar)
end

local function write(field, value)
  Store.set("settings.gearBar." .. field, value)
end

local function options(field, values)
  local out = {}
  for _, v in ipairs(values) do
    out[#out + 1] = { value = v, key = "gearbar.set." .. field .. "." .. v }
  end
  return out
end

local function toggle(target, field)
  local t = W.Toggle(target.content, {
    key = "gearbar.set." .. field,
    get = function()
      return cfg()[field] == true
    end,
    set = function(v)
      write(field, v == true)
    end,
    tooltip = "gearbar.set." .. field,
  })
  t.fgId = "gearbar-" .. field
  target.stack:Add(t, { height = 24, gap = 6 })
end

local function choice(target, field, values)
  local d = W.Dropdown(target.content, {
    key = "gearbar.set." .. field,
    width = 240,
    options = options(field, values),
    get = function()
      return cfg()[field]
    end,
    set = function(v)
      write(field, v)
    end,
  })
  d.fgId = "gearbar-" .. field
  target.stack:Add(d, { height = 46, width = 240, gap = 2 })
end

local function seconds(v)
  return v .. " s"
end

local function slider(target, field, min, max, step, format)
  local s = W.Slider(target.content, {
    key = "gearbar.set." .. field,
    min = min,
    max = max,
    step = step,
    get = function()
      return cfg()[field]
    end,
    set = function(v)
      write(field, v)
    end,
    format = format,
  })
  s.fgId = "gearbar-" .. field
  target.stack:Add(s, { height = 42, width = 320, gap = 2 })
end

function S.Add(view)
  ns.AddHeading(view, "gearbar.set.heading")
  ns.AddParagraph(view, "gearbar.set.hint", { role = "micro", color = "textMuted" })
  toggle(view, "enabled")
  local setup = W.Button(view.content, {
    key = "gearbar.set.setup",
    width = 220,
    opens = true,
    tooltip = "gearbar.set.setup",
    tooltipText = "gearbar.set.setup.tip",
    onClick = function()
      ns.Main.Show("gearbars")
    end,
  })
  setup.fgId = "gearbar-setup"
  view.stack:Add(setup, { height = 28, width = 220, gap = 8 })
  toggle(view, "rotation")
  toggle(view, "mountSwap")
  toggle(view, "gatherGear")
  toggle(view, "craftGear")
  toggle(view, "argentSwap")

  local more = W.Accordion(view, { id = view.id or "inventory.gearbar" })
  toggle(more, "combatWeaponSwap")
  toggle(more, "showFishingPoles")
  toggle(more, "showProfessionItems")
  toggle(more, "rotationRings")
  slider(more, "rotationMin", 5, 300, 5, seconds)
  choice(more, "mountSlot", GB.MOUNT_SLOTS)
  toggle(more, "mountNoInstance")
  toggle(more, "mountNoPvp")
  toggle(more, "mountNoTarget")
  toggle(more, "gatherHerbs")
  toggle(more, "gatherMining")
  toggle(more, "gatherSkinning")
  choice(more, "argentSlot", GB.MOUNT_SLOTS)
  toggle(more, "alertSoon")
  slider(more, "alertSoonSeconds", 3, 60, 1, seconds)
  toggle(more, "alertChat")
  toggle(more, "alertCenter")
  toggle(more, "alertSound")
  toggle(more, "alertFlash")
  toggle(more, "setSwitchSpec")
  toggle(more, "specSwitchSet")
end

ns.SettingsPage.Add(S.Add, "bags", "inventory.gearbar")
