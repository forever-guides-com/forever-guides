-- Page "Gear bars" of the main window with two tabs. "Bars": the list of bars on the left, the selected bar on the
-- right in numbered groups (1 content, 2 look, 3 behavior, 4 item selection behind "Advanced"); the bar in the
-- game is outlined while its settings are open. "Sets": the block of Modules/GearSetsPanel.lua. Every write goes
-- through ns.GearBar (AddBar, RemoveBar, UpdateBar, SetEditMode, ResetPosition, Highlight), the page never touches a
-- secure frame. A change in a fight is applied by the bar after the fight, the page says so.
local _, ns = ...
local W, L, Store = ns.W, ns.L, ns.Store
local GB = ns.GearBarLogic
local Theme = ns.Theme

local P = {}
ns.GearBarsPage = P

ns.AddLocale("enUS", {
  ["page.gearbars"] = "Gear bars",
  ["gearbars.tab.bars"] = "Bars",
  ["gearbars.tab.sets"] = "Sets",
  ["gearbars.hint"] = "A bar shows equipment slots or sets as buttons on the screen. Pick a bar on the left to set it up.",
  ["gearbars.enabled"] = "Gear bars active",
  ["gearbars.enabled.tip"] = "Shows or hides all gear bars. The bars and their settings are kept.",
  ["gearbars.edit.start"] = "Edit mode",
  ["gearbars.edit.stop"] = "Leave edit mode",
  ["gearbars.edit.tip"] = "Shows every bar with its name on the screen. Drag a bar to move it, right click pins it, the mouse wheel resizes it. Not possible in a fight.",
  ["gearbars.combat"] = "In combat: changes are applied after the fight.",
  ["gearbars.list"] = "Your bars",
  ["gearbars.list.count"] = "%d of %d bars",
  ["gearbars.list.empty"] = "No bar yet.",
  ["gearbars.list.select"] = "Edit this bar",
  ["gearbars.list.slots"] = "Slot bar",
  ["gearbars.list.sets"] = "Set bar",
  ["gearbars.list.shown"] = "Shown on the screen",
  ["gearbars.list.shown.tip"] = "Shows or hides this bar. The visibility rule is in the group Look.",
  ["gearbars.new"] = "New bar",
  ["gearbars.new.tip"] = "Adds a bar. You choose its type next.",
  ["gearbars.new.slots"] = "Equipment slots",
  ["gearbars.new.sets"] = "Sets",
  ["gearbars.new.type"] = "What does the bar carry?",
  ["gearbars.new.type.tip"] = "A slot bar swaps the item of a slot. A set bar puts on a whole set.",
  ["gearbars.preset.trinkets"] = "Trinkets",
  ["gearbars.preset.weapons"] = "Weapons",
  ["gearbars.preset.rings"] = "Rings",
  ["gearbars.preset.sets"] = "Sets",
  ["gearbars.full"] = "There are already %d bars, delete one first.",
  ["gearbars.delete"] = "Delete",
  ["gearbars.delete.tip"] = "Deletes this bar and its saved position after you confirm.",
  ["gearbars.delete.title"] = "Delete bar",
  ["gearbars.delete.text"] = 'Delete the bar "%s" and its position?',
  ["gearbars.none"] = "Add a bar on the left to set it up here.",
  ["gearbars.name"] = "Name of the bar",
  ["gearbars.name.placeholder"] = "Name (empty: automatic)",
  ["gearbars.name.tip"] = "Shown in the list and in edit mode. Empty keeps the automatic name.",
  ["gearbars.scope"] = "Available on",
  ["gearbars.scope.tip"] = "Only this character: the bar belongs to this character and no other one shows it. All characters: every character shows it and each one can switch it off for itself.",
  ["gearbars.scope.char"] = "Only this character",
  ["gearbars.scope.global"] = "All characters",
  ["gearbars.scope.full"] = "A character can show at most %d bars.",
  ["gearbars.here"] = "Show on this character",
  ["gearbars.here.tip"] = "Switches this bar on or off for this character only. The other characters keep their own choice.",
  ["gearbars.list.off"] = "(off here)",
  ["gearbars.others"] = "Bars of other characters (%d)",
  ["gearbars.others.tip"] = "Bars that belong to your other characters. Copy one to get your own bar with the same slots and look.",
  ["gearbars.others.copy"] = "Copy here",
  ["gearbars.others.copy.tip"] = "Makes a bar of this character with the content and the look of this one.",
  ["gearbars.others.copied"] = "Bar copied to this character.",
  ["gearbars.group.content"] = "1  Content",
  ["gearbars.group.look"] = "2  Look",
  ["gearbars.group.behavior"] = "3  Behavior",
  ["gearbars.group.pick"] = "4  Item selection",
  ["gearbars.adv.closed"] = "Advanced: show",
  ["gearbars.adv.open"] = "Advanced: hide",
  ["gearbars.adv.tip"] = "The item selection per slot, fishing poles and profession items.",
  ["gearbars.sets.hint"] = "Tick the sets this bar carries. The arrows set the order. A set can sit on several bars.",
  ["gearbars.sets.none"] = "No set yet. Create one in the tab Sets.",
  ["gearbars.sets.manage"] = "Create or edit sets",
  ["gearbars.sets.manage.tip"] = "Opens the tab Sets: create a set, rename it, choose its items or delete it.",
  ["gearbars.sets.up"] = "Move %s up",
  ["gearbars.sets.down"] = "Move %s down",
  ["gearbars.sets.on"] = "Position %d of %d on this bar.",
  ["gearbars.slots.hint"] = "Click a slot to add or remove it. A number means the slot sits on that other bar and moves here.",
  ["gearbars.slot.here"] = "On this bar. Click to remove it.",
  ["gearbars.slot.free"] = "On no bar. Click to add it to this bar.",
  ["gearbars.slot.other"] = 'On bar %d "%s". Click to move it to this bar: a slot sits on one bar only.',
  ["gearbars.slot.item"] = "Worn: %s",
  ["gearbars.pick.hint"] = 'Decides which items the list of a slot offers. "All fitting items" lists everything that fits except the items you hide. "Only chosen items" lists just the ticked ones. In game, {key:gearPick} on an item in the list hides it or takes it out of the selection.',
  ["gearbars.pick.slot"] = "Slot",
  ["gearbars.pick.slot.tip"] = "The slot of this bar whose item list you set up.",
  ["gearbars.pickmode"] = "Items in the list",
  ["gearbars.pickmode.tip"] = "All fitting items, or only the ones you tick below.",
  ["gearbars.pickmode.all"] = "All fitting items",
  ["gearbars.pickmode.only"] = "Only chosen items",
  ["gearbars.pick.absent"] = " (not in your bags right now)",
  ["gearbars.pick.profession"] = " (profession item, hidden by the global option)",
  ["gearbars.pick.fishing"] = " (fishing pole, hidden by the global option)",
  ["gearbars.pick.none"] = "No fitting items in your bags or worn right now.",
  ["gearbars.pick.noslots"] = "Add a slot to this bar first, then you can choose its items here.",
  ["gearbars.pick.more"] = "%d more items are not shown.",
  ["gearbars.vertical"] = "Vertical layout",
  ["gearbars.vertical.tip"] = "Stacks the buttons from top to bottom instead of side by side.",
  ["gearbars.size"] = "Button size",
  ["gearbars.size.tip"] = "Size of one button in pixels.",
  ["gearbars.scale"] = "Scale",
  ["gearbars.scale.tip"] = "Scales the whole bar.",
  ["gearbars.alphaCombat"] = "Opacity in combat",
  ["gearbars.alphaCombat.tip"] = "How solid the bar is during a fight.",
  ["gearbars.alphaIdle"] = "Opacity out of combat",
  ["gearbars.alphaIdle.tip"] = "How solid the bar is outside a fight.",
  ["gearbars.show"] = "Visibility",
  ["gearbars.show.tip"] = "When the bar is on the screen.",
  ["gearbars.show.always"] = "Always",
  ["gearbars.show.combat"] = "Only in combat",
  ["gearbars.show.idle"] = "Only out of combat",
  ["gearbars.show.hidden"] = "Hidden",
  ["gearbars.open"] = "Open the item list",
  ["gearbars.open.tip"] = "How the list of items for a slot opens.",
  ["gearbars.open.both"] = "On hover and click",
  ["gearbars.open.click"] = "On click only",
  ["gearbars.left"] = "Left click",
  ["gearbars.left.tip"] = "What a left click on a slot does. Trinkets are always used.",
  ["gearbars.left.use"] = "Use (list on hover or right click)",
  ["gearbars.left.auto"] = "Automatic (use with a use effect, else list)",
  ["gearbars.dir"] = "Direction of the item list",
  ["gearbars.dir.tip"] = "Where the list of items opens, seen from the button.",
  ["gearbars.dir.up"] = "Up",
  ["gearbars.dir.down"] = "Down",
  ["gearbars.dir.left"] = "Left",
  ["gearbars.dir.right"] = "Right",
  ["gearbars.cols"] = "Items per line in the list",
  ["gearbars.cols.tip"] = "How many items the list shows next to each other.",
  ["gearbars.move"] = "Move in game",
  ["gearbars.move.tip"] = "Turns on the edit mode so you can drag this bar on the screen. The bars show their names.",
  ["gearbars.reset"] = "Reset position",
  ["gearbars.reset.tip"] = "Puts this bar back to its default place.",
  ["gearbars.locked"] = "Pinned",
  ["gearbars.locked.tip"] = "A pinned bar cannot be dragged by accident.",
  ["gearbars.menuButton"] = "Show menu button",
  ["gearbars.menuButton.tip"] = "Adds a small cog to this bar. It opens the gear profiles menu (save, load and delete whole outfits).",
  ["gearbars.profiles"] = "Gear profiles",
  ["gearbars.profiles.tip"] = "Opens the gear profiles menu: save, load and delete whole outfits.",
})
ns.AddLocale("deDE", {
  ["page.gearbars"] = "Ausrüstungsleisten",
  ["gearbars.tab.bars"] = "Leisten",
  ["gearbars.tab.sets"] = "Sets",
  ["gearbars.hint"] = "Eine Leiste zeigt Ausrüstungsplätze oder Sets als Knöpfe auf dem Bildschirm. Wähle links eine Leiste, um sie einzustellen.",
  ["gearbars.enabled"] = "Ausrüstungsleisten aktiv",
  ["gearbars.enabled.tip"] = "Zeigt oder versteckt alle Ausrüstungsleisten. Die Leisten und ihre Einstellungen bleiben erhalten.",
  ["gearbars.edit.start"] = "Bearbeitungsmodus",
  ["gearbars.edit.stop"] = "Bearbeitungsmodus beenden",
  ["gearbars.edit.tip"] = "Zeigt jede Leiste mit ihrem Namen auf dem Bildschirm. Ziehen verschiebt eine Leiste, Rechtsklick pinnt sie, das Mausrad ändert die Größe. Im Kampf nicht möglich.",
  ["gearbars.combat"] = "Im Kampf: Änderungen gelten nach dem Kampf.",
  ["gearbars.list"] = "Deine Leisten",
  ["gearbars.list.count"] = "%d von %d Leisten",
  ["gearbars.list.empty"] = "Noch keine Leiste.",
  ["gearbars.list.select"] = "Diese Leiste bearbeiten",
  ["gearbars.list.slots"] = "Platzleiste",
  ["gearbars.list.sets"] = "Set-Leiste",
  ["gearbars.list.shown"] = "Auf dem Bildschirm zeigen",
  ["gearbars.list.shown.tip"] = "Zeigt oder versteckt diese Leiste. Die Sichtbarkeitsregel steht in der Gruppe Aussehen.",
  ["gearbars.new"] = "Neue Leiste",
  ["gearbars.new.tip"] = "Fügt eine Leiste hinzu. Den Typ wählst du als Nächstes.",
  ["gearbars.new.slots"] = "Ausrüstungsplätze",
  ["gearbars.new.sets"] = "Sets",
  ["gearbars.new.type"] = "Was trägt die Leiste?",
  ["gearbars.new.type.tip"] = "Eine Platzleiste tauscht das Item eines Platzes. Eine Set-Leiste legt ein ganzes Set an.",
  ["gearbars.preset.trinkets"] = "Schmuck",
  ["gearbars.preset.weapons"] = "Waffen",
  ["gearbars.preset.rings"] = "Ringe",
  ["gearbars.preset.sets"] = "Sets",
  ["gearbars.full"] = "Es gibt schon %d Leisten, lösche zuerst eine.",
  ["gearbars.delete"] = "Löschen",
  ["gearbars.delete.tip"] = "Löscht diese Leiste und ihre gespeicherte Position nach einer Bestätigung.",
  ["gearbars.delete.title"] = "Leiste löschen",
  ["gearbars.delete.text"] = 'Die Leiste "%s" und ihre Position löschen?',
  ["gearbars.none"] = "Lege links eine Leiste an, um sie hier einzustellen.",
  ["gearbars.name"] = "Name der Leiste",
  ["gearbars.name.placeholder"] = "Name (leer: automatisch)",
  ["gearbars.name.tip"] = "Steht in der Liste und im Bearbeitungsmodus. Leer behält den automatischen Namen.",
  ["gearbars.scope"] = "Gilt für",
  ["gearbars.scope.tip"] = "Nur dieser Charakter: Die Leiste gehört zu diesem Charakter, kein anderer zeigt sie. Alle Charaktere: Jeder Charakter zeigt sie, jeder kann sie für sich ausschalten.",
  ["gearbars.scope.char"] = "Nur dieser Charakter",
  ["gearbars.scope.global"] = "Alle Charaktere",
  ["gearbars.scope.full"] = "Ein Charakter kann höchstens %d Leisten zeigen.",
  ["gearbars.here"] = "Auf diesem Charakter anzeigen",
  ["gearbars.here.tip"] = "Schaltet diese Leiste nur für diesen Charakter an oder aus. Die anderen Charaktere behalten ihre eigene Wahl.",
  ["gearbars.list.off"] = "(hier aus)",
  ["gearbars.others"] = "Leisten anderer Charaktere (%d)",
  ["gearbars.others.tip"] = "Leisten, die zu deinen anderen Charakteren gehören. Kopiere eine, um eine eigene Leiste mit denselben Plätzen und demselben Aussehen zu bekommen.",
  ["gearbars.others.copy"] = "Hierher kopieren",
  ["gearbars.others.copy.tip"] = "Legt eine Leiste dieses Charakters mit Inhalt und Aussehen dieser Leiste an.",
  ["gearbars.others.copied"] = "Leiste auf diesen Charakter kopiert.",
  ["gearbars.group.content"] = "1  Inhalt",
  ["gearbars.group.look"] = "2  Aussehen",
  ["gearbars.group.behavior"] = "3  Verhalten",
  ["gearbars.group.pick"] = "4  Item-Auswahl",
  ["gearbars.adv.closed"] = "Erweitert: anzeigen",
  ["gearbars.adv.open"] = "Erweitert: ausblenden",
  ["gearbars.adv.tip"] = "Die Item-Auswahl pro Platz, Angelruten und Berufsitems.",
  ["gearbars.sets.hint"] = "Hake die Sets dieser Leiste ab. Die Pfeile setzen die Reihenfolge. Ein Set kann auf mehreren Leisten liegen.",
  ["gearbars.sets.none"] = "Noch kein Set. Lege eines im Reiter Sets an.",
  ["gearbars.sets.manage"] = "Sets anlegen oder bearbeiten",
  ["gearbars.sets.manage.tip"] = "Öffnet den Reiter Sets: Set anlegen, umbenennen, Items wählen oder löschen.",
  ["gearbars.sets.up"] = "%s nach oben",
  ["gearbars.sets.down"] = "%s nach unten",
  ["gearbars.sets.on"] = "Position %d von %d auf dieser Leiste.",
  ["gearbars.slots.hint"] = "Klick auf einen Platz fügt ihn hinzu oder nimmt ihn weg. Eine Zahl heißt: Der Platz liegt auf dieser anderen Leiste und zieht hierher um.",
  ["gearbars.slot.here"] = "Auf dieser Leiste. Klick nimmt ihn weg.",
  ["gearbars.slot.free"] = "Auf keiner Leiste. Klick fügt ihn dieser Leiste hinzu.",
  ["gearbars.slot.other"] = 'Auf Leiste %d "%s". Klick holt ihn auf diese Leiste: Ein Platz liegt nur auf einer Leiste.',
  ["gearbars.slot.item"] = "Getragen: %s",
  ["gearbars.pick.hint"] = 'Bestimmt, welche Items die Liste eines Platzes anbietet. "Alle passenden Items" listet alles, was passt, außer den Items, die du ausblendest. "Nur gewählte Items" listet nur die abgehakten. Im Spiel blendet {key:gearPick} auf einem Item der Liste es aus oder nimmt es aus der Auswahl.',
  ["gearbars.pick.slot"] = "Platz",
  ["gearbars.pick.slot.tip"] = "Der Platz dieser Leiste, dessen Itemliste du einstellst.",
  ["gearbars.pickmode"] = "Items in der Liste",
  ["gearbars.pickmode.tip"] = "Alle passenden Items oder nur die, die du unten abhakst.",
  ["gearbars.pickmode.all"] = "Alle passenden Items",
  ["gearbars.pickmode.only"] = "Nur gewählte Items",
  ["gearbars.pick.absent"] = " (gerade nicht in den Taschen)",
  ["gearbars.pick.profession"] = " (Berufsitem, durch die globale Option ausgeblendet)",
  ["gearbars.pick.fishing"] = " (Angelrute, durch die globale Option ausgeblendet)",
  ["gearbars.pick.none"] = "Gerade keine passenden Items in den Taschen oder angelegt.",
  ["gearbars.pick.noslots"] = "Füge der Leiste zuerst einen Platz hinzu, dann wählst du hier seine Items.",
  ["gearbars.pick.more"] = "%d weitere Items werden nicht gezeigt.",
  ["gearbars.vertical"] = "Senkrechte Anordnung",
  ["gearbars.vertical.tip"] = "Stapelt die Knöpfe von oben nach unten statt nebeneinander.",
  ["gearbars.size"] = "Knopfgröße",
  ["gearbars.size.tip"] = "Größe eines Knopfs in Pixeln.",
  ["gearbars.scale"] = "Skalierung",
  ["gearbars.scale.tip"] = "Skaliert die ganze Leiste.",
  ["gearbars.alphaCombat"] = "Deckkraft im Kampf",
  ["gearbars.alphaCombat.tip"] = "Wie deckend die Leiste im Kampf ist.",
  ["gearbars.alphaIdle"] = "Deckkraft außerhalb des Kampfs",
  ["gearbars.alphaIdle.tip"] = "Wie deckend die Leiste außerhalb des Kampfs ist.",
  ["gearbars.show"] = "Sichtbarkeit",
  ["gearbars.show.tip"] = "Wann die Leiste auf dem Bildschirm steht.",
  ["gearbars.show.always"] = "Immer",
  ["gearbars.show.combat"] = "Nur im Kampf",
  ["gearbars.show.idle"] = "Nur außerhalb des Kampfs",
  ["gearbars.show.hidden"] = "Versteckt",
  ["gearbars.open"] = "Itemliste öffnen",
  ["gearbars.open.tip"] = "Wie sich die Itemliste eines Platzes öffnet.",
  ["gearbars.open.both"] = "Bei Hover und Klick",
  ["gearbars.open.click"] = "Nur bei Klick",
  ["gearbars.left"] = "Linksklick",
  ["gearbars.left.tip"] = "Was ein Linksklick auf einen Platz tut. Schmuck wird immer benutzt.",
  ["gearbars.left.use"] = "Benutzen (Liste bei Hover oder Rechtsklick)",
  ["gearbars.left.auto"] = "Automatisch (benutzen bei Nutzeffekt, sonst Liste)",
  ["gearbars.dir"] = "Richtung der Itemliste",
  ["gearbars.dir.tip"] = "Wohin sich die Itemliste öffnet, vom Knopf aus gesehen.",
  ["gearbars.dir.up"] = "Nach oben",
  ["gearbars.dir.down"] = "Nach unten",
  ["gearbars.dir.left"] = "Nach links",
  ["gearbars.dir.right"] = "Nach rechts",
  ["gearbars.cols"] = "Items pro Zeile in der Liste",
  ["gearbars.cols.tip"] = "Wie viele Items die Liste nebeneinander zeigt.",
  ["gearbars.move"] = "Im Spiel verschieben",
  ["gearbars.move.tip"] = "Schaltet den Bearbeitungsmodus ein, damit du diese Leiste auf dem Bildschirm ziehen kannst. Die Leisten zeigen ihre Namen.",
  ["gearbars.reset"] = "Position zurücksetzen",
  ["gearbars.reset.tip"] = "Setzt diese Leiste an ihren Standardplatz zurück.",
  ["gearbars.locked"] = "Gepinnt",
  ["gearbars.locked.tip"] = "Eine gepinnte Leiste lässt sich nicht aus Versehen ziehen.",
  ["gearbars.menuButton"] = "Menüknopf zeigen",
  ["gearbars.menuButton.tip"] = "Setzt ein kleines Zahnrad an diese Leiste. Es öffnet das Menü der Ausrüstungsprofile (ganze Outfits speichern, laden, löschen).",
  ["gearbars.profiles"] = "Ausrüstungsprofile",
  ["gearbars.profiles.tip"] = "Öffnet das Menü der Ausrüstungsprofile: ganze Outfits speichern, laden und löschen.",
})
-- The presets of "New bar": the name comes from the language at the time of adding.
P.PRESETS = {
  { id = "trinkets", slots = { 13, 14 } },
  { id = "weapons", slots = { 16, 17, 18 } },
  { id = "rings", slots = { 11, 12 } },
  { id = "empty", slots = {} },
  { id = "sets", kind = "sets", slots = {} },
}

-- The slots of the grid, four per row like a character sheet: { slot, row, column }, rows and columns from 0.
local GRID = {
  { 1, 0, 0 },
  { 2, 0, 1 },
  { 3, 0, 2 },
  { 15, 0, 3 },
  { 5, 1, 0 },
  { 4, 1, 1 },
  { 19, 1, 2 },
  { 9, 1, 3 },
  { 10, 2, 0 },
  { 6, 2, 1 },
  { 7, 2, 2 },
  { 8, 2, 3 },
  { 11, 3, 0 },
  { 12, 3, 1 },
  { 13, 3, 2 },
  { 14, 3, 3 },
  { 16, 4, 0 },
  { 17, 4, 1 },
  { 18, 4, 2 },
}
P.GRID = GRID
local CELL_W, CELL_H, ICON = 76, 74, 40
local PICK_ROWS = 48
local OTHER_ROWS = 16
local WIDTH = 320

-- The bars of the page: the global ones and the own, also while a global bar is switched off here.
local function bars()
  return ns.GearBar.Listed()
end

local function indexOf(id)
  for i, b in ipairs(bars()) do
    if b.id == id then
      return i, b
    end
  end
end

function P.Name(spec, index)
  return ns.GearBar.BarName(spec, index)
end

-- Adds a bar with the slots of the preset; returns its id, or nil and "full".
function P.AddPreset(preset)
  local name = preset.id ~= "empty" and L["gearbars.preset." .. preset.id] or ""
  local slots = {}
  for i, s in ipairs(preset.slots) do
    slots[i] = s
  end
  local spec = { name = name, slots = slots }
  if preset.kind == "sets" then
    spec.kind, spec.sets = "sets", {}
  end
  local id, why = ns.GearBar.AddBar(spec)
  if not id then
    ns.Notify(string.format(L["gearbars.full"], GB.MAX_BARS), "warning")
  end
  return id, why
end

-- Adds the slot to the bar, or takes it off; the bar logic moves it away from the bar that held it.
function P.ToggleSlot(id, slot)
  local _, spec = indexOf(id)
  if not spec then
    return nil
  end
  local list, had = {}, false
  for _, s in ipairs(spec.slots) do
    if s == slot then
      had = true
    else
      list[#list + 1] = s
    end
  end
  if not had then
    list[#list + 1] = slot
  end
  return ns.GearBar.UpdateBar(id, { slots = list })
end

-- Adds the set to the sets bar, or takes it off.
function P.ToggleSet(id, setId)
  local _, spec = indexOf(id)
  if not spec then
    return nil
  end
  local list, had = {}, false
  for _, s in ipairs(spec.sets) do
    if s == setId then
      had = true
    else
      list[#list + 1] = s
    end
  end
  if not had then
    list[#list + 1] = setId
  end
  return ns.GearBar.UpdateBar(id, { sets = list })
end

-- Moves the set `delta` places (-1 up, 1 down) within the sets bar.
function P.MoveSet(id, setId, delta)
  local _, spec = indexOf(id)
  if not spec then
    return nil
  end
  local list, at = {}, nil
  for i, s in ipairs(spec.sets) do
    list[i] = s
    at = s == setId and i or at
  end
  local to = at and at + delta
  if not to or to < 1 or to > #list then
    return nil
  end
  list[at], list[to] = list[to], list[at]
  return ns.GearBar.UpdateBar(id, { sets = list })
end

local built = setmetatable({}, { __mode = "k" })

local function refreshAll()
  for view in pairs(built) do
    view.refresh()
  end
end

ns.On("FG_GEARBARS_CHANGED", refreshAll)
ns.On("FG_GEARSETS_CHANGED", refreshAll)
ns.On("FG_GEAR_CHANGED", refreshAll)
ns.On("BAG_UPDATE", function()
  ns.Debounce("gearbars-page-bags", 0.3, refreshAll)
end)
ns.On("PLAYER_EQUIPMENT_CHANGED", refreshAll)
ns.On("PLAYER_REGEN_DISABLED", refreshAll)
ns.On("PLAYER_REGEN_ENABLED", refreshAll)
ns.On("FG_SETTING_CHANGED", function(_, path)
  if type(path) == "string" and path:find("^settings%.gearBar") then
    refreshAll()
  end
end)

local function iconOf(id)
  local c = rawget(_G, "C_Item")
  local f = type(c) == "table" and c.GetItemIconByID or rawget(_G, "GetItemIcon")
  if type(f) == "function" then
    local ok, icon = pcall(f, id)
    if ok and icon ~= nil and ns.ItemInfo.readable(icon) then
      return icon
    end
  end
end

-- The rows of the item choice of `slot` on `spec`: the fitting items in the bags and worn (the ones the game
-- lists), then the chosen items that are not in the bags right now. { id, link, name, quality, icon, present,
-- fishing, profession, on }; `on` is true when the item is in the list of the slot by the choice.
function P.PickEntries(spec, slot)
  local pick = GB.PickOf(spec, slot)
  local only = pick.mode == "only"
  local out, seen = {}, {}
  local ok, list = pcall(ns.GearSwap.PickList, slot)
  for _, item in ipairs(ok and list or {}) do
    if not seen[item.itemId] then
      seen[item.itemId] = true
      out[#out + 1] = {
        id = item.itemId,
        link = item.link,
        name = item.name or ns.ItemInfo.name(item.itemId, nil, "item:" .. item.itemId),
        present = true,
        fishing = item.fishing == true,
        profession = ns.GearSlotLogic.IsProfession(item),
      }
    end
  end
  local lost = {}
  for id in pairs(only and pick.only or pick.hide) do
    if not seen[id] then
      lost[#lost + 1] = { id = id, name = ns.ItemInfo.name(id, nil, "item:" .. id), present = false }
    end
  end
  table.sort(lost, function(a, b)
    return a.name:lower() < b.name:lower()
  end)
  for _, e in ipairs(lost) do
    out[#out + 1] = e
  end
  for _, e in ipairs(out) do
    e.quality = e.present and ns.ItemInfo.quality(e.link or e.id) or nil
    e.icon = iconOf(e.id)
    e.on = only and pick.only[e.id] == true or (not only and not pick.hide[e.id])
  end
  return out
end

local function options(prefix, values)
  local out = {}
  for _, v in ipairs(values) do
    out[#out + 1] = { value = v, key = prefix .. v }
  end
  return out
end

local function build(container)
  local view = ns.NewPageView(container)
  local selected
  local tab, choosing, advOpen, othersOpen = "bars", false, false, false
  local rows, cells = {}, {}
  local bound, detail = {}, {}
  -- scope: "slots" or "sets" for the items that belong to one kind of bar only, "adv" for the slot bar items behind
  -- "Advanced", nil for the ones both kinds share.
  local scopeOf, scope = {}, nil

  local function current()
    local i, spec = indexOf(selected)
    if not spec then
      spec, i = bars()[1], 1
      selected = spec and spec.id
    end
    return spec, i
  end

  local function field(name, value)
    local spec = current()
    if spec then
      ns.GearBar.UpdateBar(spec.id, { [name] = value })
    end
  end

  -- Fixed header above the scrolling content: the tabs and one help sentence per tab stay in view.
  local HEAD_PAD, HEAD_GAP, TABS_HEIGHT = 8, 6, 28
  local pageHead = CreateFrame("Frame", nil, container)
  pageHead:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
  pageHead:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, 0)
  pageHead:SetHeight(TABS_HEIGHT + HEAD_PAD * 2)
  local tabs = W.Tabs(pageHead, {
    tabs = { { id = "bars", key = "gearbars.tab.bars" }, { id = "sets", key = "gearbars.tab.sets" } },
    onSelect = function(id)
      tab = id
      view.refresh()
    end,
  })
  tabs.fgId = "gearbars-tabs"
  -- Two anchors give the strip a width: a region anchored to a frame without a rect is not placed by the client.
  tabs:SetPoint("TOPLEFT", pageHead, "TOPLEFT", Theme.space.lg + 2, -HEAD_PAD)
  tabs:SetPoint("TOPRIGHT", pageHead, "TOPRIGHT", -(Theme.space.lg + 2), -HEAD_PAD)
  local barsHint = W.Text(pageHead, { key = "gearbars.hint", role = "small", color = "textSecondary", wrap = true })
  local setsHint = W.Text(pageHead, { key = "gearsets.hint", role = "small", color = "textSecondary", wrap = true })
  -- Anchored to the header itself, not to the strip: a hint hung on the strip drifts to the right edge when the
  -- strip has no rect yet, and a lone RIGHT point would also pin its vertical centre.
  local hintTop = -(HEAD_PAD + TABS_HEIGHT + HEAD_GAP)
  for _, hint in ipairs({ barsHint, setsHint }) do
    hint:SetPoint("TOPLEFT", pageHead, "TOPLEFT", Theme.space.lg + 2, hintTop)
    hint:SetPoint("TOPRIGHT", pageHead, "TOPRIGHT", -(Theme.space.lg + 2), hintTop)
    hint:SetJustifyH("LEFT")
  end
  -- Above the scroll area, which is a sibling created first.
  pageHead:SetFrameLevel(view.area:GetFrameLevel() + 5)
  view.area:ClearAllPoints()
  view.area:SetPoint("TOPLEFT", pageHead, "BOTTOMLEFT", 0, 0)
  view.area:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", 0, 0)
  view.head = pageHead
  local function layoutHead()
    local hint = tab == "bars" and barsHint or setsHint
    pageHead:SetHeight(TABS_HEIGHT + HEAD_GAP + (hint:GetStringHeight() or 0) + HEAD_PAD * 2)
  end
  pageHead:HookScript("OnSizeChanged", layoutHead)

  local enabled = W.Toggle(view.content, {
    key = "gearbars.enabled",
    get = function()
      return GB.Clean(ns.db.settings.gearBar).enabled == true
    end,
    set = function(v)
      Store.set("settings.gearBar.enabled", v == true)
    end,
    tooltip = "gearbars.enabled",
    tooltipText = "gearbars.enabled.tip",
  })
  enabled.fgId = "gearbars-enabled"
  view.stack:Add(enabled, { height = 24, gap = 6 })
  bound[#bound + 1] = enabled

  local edit = W.Button(view.content, {
    key = "gearbars.edit.start",
    width = 240,
    tooltip = "gearbars.edit.start",
    tooltipText = "gearbars.edit.tip",
    onClick = function()
      ns.GearBar.SetEditMode(not ns.GearBar.EditMode())
    end,
  })
  edit.fgId = "gearbars-edit"
  view.stack:Add(edit, { height = 28, width = 240, gap = 6 })

  local combat = W.Text(view.content, { key = "gearbars.combat", role = "small", color = "warning", wrap = true })
  view.stack:Add(combat, { gap = 6 })

  -- Tab "Bars": left the list and "New bar", right the selected bar.
  local ws, left, right = ns.GearSetsPanel.Split(view.content)

  ns.AddHeading(left, "gearbars.list", { gap = 4 })
  local count = W.Text(left.content, { text = "", role = "small", color = "textSecondary" })
  left.stack:Add(count, { gap = 4 })
  local empty =
    W.Text(left.content, { key = "gearbars.list.empty", role = "small", color = "textSecondary", wrap = true })
  left.stack:Add(empty, { gap = 4 })

  for i = 1, GB.MAX_BARS do
    local row = CreateFrame("Frame", nil, left.content)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(26, 26)
    row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -1)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.pick = W.Button(row, {
      text = "",
      height = 28,
      manual = true,
      onClick = function()
        local spec = bars()[i]
        if spec then
          selected = spec.id
          view.refresh()
        end
      end,
    })
    row.pick:SetPoint("TOPLEFT", row, "TOPLEFT", 32, 0)
    row.pick:SetPoint("TOPRIGHT", row, "TOPRIGHT", -30, 0)
    row.pick:HookScript("OnEnter", function(self)
      ns.ShowTooltip(self, self.fgName(), L["gearbars.list.select"])
    end)
    row.pick:HookScript("OnLeave", ns.HideTooltip)
    row.box = W.Checkbox(row, {
      text = "",
      tooltip = "gearbars.list.shown",
      tooltipText = "gearbars.list.shown.tip",
      get = function()
        local spec = bars()[i]
        return spec ~= nil and spec.show ~= "hidden"
      end,
      set = function(v)
        local spec = bars()[i]
        if spec then
          ns.GearBar.UpdateBar(spec.id, { show = v and "always" or "hidden" })
        end
      end,
    })
    row.box.fgId = "gearbars-shown" .. i
    row.box:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
    row.box:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
    row.box:SetWidth(24)
    rows[i] = row
    left.stack:Add(row, { height = 30, gap = 4 })
  end

  -- "New bar" asks for the type first.
  local newBar = W.Button(left.content, {
    key = "gearbars.new",
    tooltip = "gearbars.new",
    tooltipText = "gearbars.new.tip",
    onClick = function()
      choosing = not choosing
      view.refresh()
    end,
  })
  newBar.fgId = "gearbars-new"
  left.stack:Add(newBar, { height = 28, gap = 4 })
  local chooseNote =
    W.Text(left.content, { key = "gearbars.new.type", role = "small", color = "textSecondary", wrap = true })
  left.stack:Add(chooseNote, { gap = 4 })
  local choose = {}
  for _, kind in ipairs({ "slots", "sets" }) do
    local b = W.Button(left.content, {
      key = "gearbars.new." .. kind,
      tooltip = "gearbars.new.type",
      tooltipText = "gearbars.new.type.tip",
      onClick = function()
        local id = P.AddPreset(kind == "sets" and { id = "sets", kind = "sets", slots = {} } or P.PRESETS[4])
        choosing = false
        if id then
          selected = id
        end
        view.refresh()
      end,
    })
    b.fgId = "gearbars-new-" .. kind
    left.stack:Add(b, { height = 28, gap = 4 })
    choose[#choose + 1] = b
  end

  -- Bars of other characters, folded: a click on the title opens the list, each row copies a bar to this character.
  local others = W.Button(left.content, {
    text = "",
    tooltip = "gearbars.others",
    tooltipText = "gearbars.others.tip",
    onClick = function()
      othersOpen = not othersOpen
      view.refresh()
    end,
  })
  others.fgId = "gearbars-others"
  left.stack:Add(others, { height = 28, gap = 4 })
  local otherRows = {}
  for i = 1, OTHER_ROWS do
    local row = CreateFrame("Frame", nil, left.content)
    row.label = W.Text(row, { text = "", role = "small", color = "textSecondary" })
    row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.label:SetPoint("RIGHT", row, "RIGHT", -112, 0)
    row.label:SetJustifyH("LEFT")
    row.copy = W.Button(row, {
      key = "gearbars.others.copy",
      width = 108,
      height = 24,
      tooltip = "gearbars.others.copy",
      tooltipText = "gearbars.others.copy.tip",
      onClick = function()
        local bar = row.bar
        if not bar then
          return
        end
        local id, why = ns.GearBar.CopyHere(bar.id)
        if id then
          selected = id
          ns.Notify(L["gearbars.others.copied"], "success")
        elseif why == "full" then
          ns.Notify(string.format(L["gearbars.full"], GB.MAX_BARS), "warning")
        end
        view.refresh()
      end,
    })
    row.copy:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.copy.fgId = "gearbars-others-copy" .. i
    row:Hide()
    left.stack:Add(row, { height = 26, gap = 2 })
    otherRows[i] = row
  end

  -- Right column. Items of the selected bar are listed in `detail`: they are hidden while there is no bar.
  local none = W.Text(right.content, { key = "gearbars.none", role = "text", color = "textSecondary", wrap = true })
  right.stack:Add(none, { gap = 4 })

  local function add(item, opts)
    right.stack:Add(item, opts)
    detail[#detail + 1] = item
    scopeOf[item] = scope
    return item
  end
  local function heading(key)
    local item = ns.AddHeading(right, key, { gap = 4 })
    detail[#detail + 1] = item
    scopeOf[item] = scope
  end
  local function control(item, id, height, width)
    item.fgId = "gearbars-" .. id
    add(item, { height = height, width = width, gap = 6 })
    bound[#bound + 1] = item
    return item
  end

  -- Header: name and delete.
  local head = CreateFrame("Frame", nil, right.content)
  local name = W.EditBox(head, {
    placeholder = "gearbars.name.placeholder",
    tooltip = "gearbars.name",
    tooltipText = "gearbars.name.tip",
    maxLetters = GB.MAX_NAME,
    get = function()
      local spec = current()
      return spec and spec.name or ""
    end,
    set = function(text)
      field("name", text)
    end,
  })
  name.fgId = "gearbars-name"
  name:SetPoint("TOPLEFT", head, "TOPLEFT", 0, 0)
  name:SetPoint("TOPRIGHT", head, "TOPRIGHT", -130, 0)
  name:SetHeight(28)
  bound[#bound + 1] = name
  local delete = W.Button(head, {
    key = "gearbars.delete",
    variant = "danger",
    width = 90,
    tooltip = "gearbars.delete",
    tooltipText = "gearbars.delete.tip",
    onClick = function()
      local spec, index = current()
      if not spec then
        return
      end
      local id = spec.id
      ns.Dialogs.Confirm("gearbars.delete.title", nil, function()
        ns.GearBar.RemoveBar(id)
        selected = nil
        view.refresh()
      end, nil, { text = string.format(L["gearbars.delete.text"], P.Name(spec, index)) })
    end,
  })
  delete.fgId = "gearbars-delete"
  local share = ns.PageShare.Button(head, {
    size = 28,
    tooltip = "gearshare.bar.btn",
    tooltipText = "gearshare.bar.tip",
    onClick = function()
      local spec = current()
      if spec then
        ns.GearShare.ShareBar(spec.id)
      end
    end,
  })
  share.fgId = "gearbars-share"
  share:SetPoint("TOPRIGHT", head, "TOPRIGHT", -96, 0)
  delete:SetPoint("TOPRIGHT", head, "TOPRIGHT", 0, 0)
  head:SetHeight(28)
  add(head, { height = 28, gap = 8 })

  -- Who shows the bar. A sets bar lists the sets of one character, so it stays with its owner.
  scope = "scope"
  control(
    W.Dropdown(right.content, {
      key = "gearbars.scope",
      width = 240,
      options = options("gearbars.scope.", GB.SCOPES),
      tooltip = "gearbars.scope",
      tooltipText = "gearbars.scope.tip",
      get = function()
        local spec = current()
        return spec and spec.scope or "global"
      end,
      set = function(v)
        local spec = current()
        if not spec then
          return
        end
        local patch = v == "char" and { scope = "char", owner = ns.GearBar.Owner() } or { scope = "global" }
        local ok, why = ns.GearBar.UpdateBar(spec.id, patch)
        if not ok and why == "full" then
          ns.Notify(string.format(L["gearbars.scope.full"], GB.MAX_BARS), "warning")
        end
        view.refresh()
      end,
    }),
    "scope",
    46,
    240
  )
  scope = "global"
  control(
    W.Toggle(right.content, {
      key = "gearbars.here",
      get = function()
        local spec = current()
        return spec ~= nil and ns.GearBar.IsOn(spec.id)
      end,
      set = function(v)
        local spec = current()
        if spec then
          ns.GearBar.SetOn(spec.id, v == true)
        end
      end,
      tooltip = "gearbars.here",
      tooltipText = "gearbars.here.tip",
    }),
    "here",
    24
  )
  scope = nil

  -- 1 Content. Sets bar: the checklist of the sets with their order.
  heading("gearbars.group.content")
  scope = "sets"
  add(
    W.Text(right.content, { key = "gearbars.sets.hint", role = "small", color = "textMuted", wrap = true }),
    { gap = 4 }
  )
  local manageSets = W.Button(right.content, {
    key = "gearbars.sets.manage",
    width = 240,
    tooltip = "gearbars.sets.manage",
    tooltipText = "gearbars.sets.manage.tip",
    onClick = function()
      tab = "sets"
      view.refresh()
    end,
  })
  manageSets.fgId = "gearbars-sets-manage"
  add(manageSets, { height = 28, width = 240, gap = 6 })
  local setsNone = add(
    W.Text(right.content, { key = "gearbars.sets.none", role = "small", color = "textSecondary", wrap = true }),
    { gap = 4 }
  )
  local setRows = {}
  for i = 1, ns.GearProfileLogic.MAX do
    local row = CreateFrame("Frame", nil, right.content)
    row.box = W.Checkbox(row, {
      text = "",
      get = function()
        return row.entry ~= nil and row.entry.on == true
      end,
      set = function()
        local spec = current()
        if spec and row.entry then
          P.ToggleSet(spec.id, row.entry.id)
        end
      end,
    })
    row.box.fgId = "gearbars-setrow" .. i
    row.box:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.box:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -54, 0)
    for n, step in ipairs({ { "up", "chevron-up" }, { "down", "chevron-down" } }) do
      local dir = step[1]
      local b = W.Action(row, {
        icon = step[2],
        size = 22,
        manual = true,
        onClick = function()
          local spec = current()
          if spec and row.entry then
            P.MoveSet(spec.id, row.entry.id, dir == "up" and -1 or 1)
          end
        end,
      })
      b:SetPoint("RIGHT", row, "RIGHT", -(2 - n) * 26, 0)
      b.fgName = function()
        return string.format(L["gearbars.sets." .. dir], row.entry and row.entry.name or "")
      end
      b:HookScript("OnEnter", function(self)
        ns.ShowTooltip(self, self.fgName(), row.entry and row.entry.rank or nil)
      end)
      b:HookScript("OnLeave", ns.HideTooltip)
      row[dir] = b
    end
    row:Hide()
    add(row, { height = 24, gap = 2 })
    setRows[i] = row
  end

  scope = "slots"
  -- The hint wraps at the width the stack hands out and reports its measured height, so the grid starts below it.
  local hintBox = CreateFrame("Frame", nil, right.content)
  local hint = W.Text(hintBox, { key = "gearbars.slots.hint", role = "small", color = "textMuted", wrap = true })
  hint:SetPoint("TOPLEFT", hintBox, "TOPLEFT", 0, 0)
  function hintBox:fgGridLayout(width)
    hint:SetWidth(width)
    hint:SetHeight(0)
    local h = math.ceil(hint:GetStringHeight())
    self:SetHeight(h)
    return h
  end
  add(hintBox, { gap = 4 })

  local grid = CreateFrame("Frame", nil, right.content)
  grid:SetSize(CELL_W * 4, CELL_H * 5)
  for _, g in ipairs(GRID) do
    local slot = g[1]
    local cell = W.Action(grid, {
      texture = ns.GearBar.SlotTexture(slot) or ns.ICON_FALLBACK,
      iconSize = ICON - 6,
      size = ICON,
      width = ICON,
      boxed = true,
      manual = true,
      onClick = function()
        local spec = current()
        if spec then
          P.ToggleSlot(spec.id, slot)
        end
      end,
    })
    cell:SetPoint("TOPLEFT", grid, "TOPLEFT", g[3] * CELL_W + (CELL_W - ICON) / 2, -g[2] * CELL_H)
    cell.row, cell.col = g[2], g[3]
    cell.fgName = function()
      return ns.GearBar.SlotName(slot)
    end
    cell.check = W.Glyph(cell, "check", 12, "success")
    cell.check:SetPoint("TOPRIGHT", cell, "TOPRIGHT", -1, -1)
    cell.owner = W.Text(cell, { text = "", role = "small", color = "text", justify = "RIGHT" })
    cell.owner:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", -2, 1)
    cell.caption = W.Text(
      grid,
      { text = ns.GearBar.SlotName(slot), role = "micro", color = "textSecondary", justify = "CENTER", wrap = true }
    )
    cell.caption:SetPoint("TOP", cell, "BOTTOM", 0, -2)
    cell.caption:SetWidth(CELL_W - 4)
    cell:HookScript("OnEnter", function(self)
      local spec = current()
      if not spec then
        return
      end
      local owner, index = GB.BarOfSlot(bars(), slot)
      local text
      if owner and owner.id == spec.id then
        text = L["gearbars.slot.here"]
      elseif owner then
        text = string.format(L["gearbars.slot.other"], index, P.Name(owner, index))
      else
        text = L["gearbars.slot.free"]
      end
      ns.ShowTooltip(self, ns.GearBar.SlotName(slot), text)
    end)
    cell:HookScript("OnLeave", ns.HideTooltip)
    cells[slot] = cell
  end
  -- The columns narrow with the page so that no caption reaches past its edge.
  function grid:fgGridLayout(width)
    local w = math.min(CELL_W, math.floor(width / 4))
    for _, cell in pairs(cells) do
      cell:ClearAllPoints()
      cell:SetPoint("TOPLEFT", grid, "TOPLEFT", cell.col * w + (w - ICON) / 2, -cell.row * CELL_H)
      cell.caption:SetWidth(w - 4)
    end
    grid:SetSize(w * 4, CELL_H * 5)
    return CELL_H * 5
  end
  add(grid, { height = CELL_H * 5, width = CELL_W * 4, gap = 6 })

  -- 2 Look.
  scope = nil
  heading("gearbars.group.look")
  control(
    W.Toggle(right.content, {
      key = "gearbars.vertical",
      get = function()
        local spec = current()
        return spec ~= nil and spec.vertical == true
      end,
      set = function(v)
        field("vertical", v == true)
      end,
      tooltip = "gearbars.vertical",
      tooltipText = "gearbars.vertical.tip",
    }),
    "vertical",
    24
  )
  local function slider(id, min, max, step, format)
    control(
      W.Slider(right.content, {
        key = "gearbars." .. id,
        min = min,
        max = max,
        step = step,
        format = format,
        tooltip = "gearbars." .. id,
        tooltipText = "gearbars." .. id .. ".tip",
        get = function()
          local spec = current()
          return spec and spec[id] or GB.BAR_DEFAULTS[id]
        end,
        set = function(v)
          field(id, v)
        end,
      }),
      id,
      42,
      WIDTH
    )
  end
  local function percent(v)
    return v .. "%"
  end
  local function choice(id, values)
    control(
      W.Dropdown(right.content, {
        key = "gearbars." .. id,
        width = 240,
        options = options("gearbars." .. id .. ".", values),
        tooltip = "gearbars." .. id,
        tooltipText = "gearbars." .. id .. ".tip",
        get = function()
          local spec = current()
          return spec and spec[id] or GB.BAR_DEFAULTS[id]
        end,
        set = function(v)
          field(id, v)
        end,
      }),
      id,
      46,
      240
    )
  end
  slider("size", 24, 64, 2, function(v)
    return v .. " px"
  end)
  slider("scale", 50, 200, 5, percent)
  slider("alphaCombat", 10, 100, 5, percent)
  slider("alphaIdle", 10, 100, 5, percent)
  choice("show", GB.SHOW)
  scope = "slots"
  choice("dir", GB.DIRS)
  slider("cols", 1, 6, 1)

  -- 3 Behavior.
  scope = nil
  heading("gearbars.group.behavior")
  scope = "slots"
  choice("open", GB.OPEN)
  choice("left", GB.LEFT)
  scope = nil
  local move = W.Button(right.content, {
    key = "gearbars.move",
    width = 240,
    tooltip = "gearbars.move",
    tooltipText = "gearbars.move.tip",
    onClick = function()
      ns.GearBar.SetEditMode(true)
    end,
  })
  move.fgId = "gearbars-move"
  add(move, { height = 28, width = 240, gap = 6 })
  local reset = W.Button(right.content, {
    key = "gearbars.reset",
    width = 240,
    tooltip = "gearbars.reset",
    tooltipText = "gearbars.reset.tip",
    onClick = function()
      local spec = current()
      if spec then
        ns.GearBar.ResetPosition(spec.id)
      end
    end,
  })
  reset.fgId = "gearbars-reset"
  add(reset, { height = 28, width = 240, gap = 6 })
  control(
    W.Toggle(right.content, {
      key = "gearbars.locked",
      get = function()
        local spec = current()
        return spec ~= nil and spec.locked == true
      end,
      set = function(v)
        field("locked", v == true)
      end,
      tooltip = "gearbars.locked",
      tooltipText = "gearbars.locked.tip",
    }),
    "locked",
    24
  )
  control(
    W.Toggle(right.content, {
      key = "gearbars.menuButton",
      get = function()
        local spec = current()
        return spec ~= nil and spec.menuButton == true
      end,
      set = function(v)
        field("menuButton", v == true)
      end,
      tooltip = "gearbars.menuButton",
      tooltipText = "gearbars.menuButton.tip",
    }),
    "menuButton",
    24
  )
  local profiles = W.Button(right.content, {
    key = "gearbars.profiles",
    width = 240,
    tooltip = "gearbars.profiles",
    tooltipText = "gearbars.profiles.tip",
    onClick = function()
      ns.GearProfiles.Menu()
    end,
  })
  profiles.fgId = "gearbars-profiles"
  add(profiles, { height = 28, width = 240, gap = 6 })

  -- 4 Item selection, folded away behind "Advanced": slot, mode and the checklist of the slot.
  scope = "slots"
  heading("gearbars.group.pick")
  local adv = W.Button(right.content, {
    key = "gearbars.adv.closed",
    width = 240,
    tooltip = "gearbars.adv.closed",
    tooltipText = "gearbars.adv.tip",
    onClick = function()
      advOpen = not advOpen
      view.refresh()
    end,
  })
  adv.fgId = "gearbars-adv"
  add(adv, { height = 28, width = 240, gap = 6 })
  scope = "adv"
  local function globalToggle(option)
    control(
      W.Toggle(right.content, {
        key = "gearbar.set." .. option,
        get = function()
          return GB.Clean(ns.db.settings.gearBar)[option] == true
        end,
        set = function(v)
          Store.set("settings.gearBar." .. option, v == true)
        end,
        tooltip = "gearbar.set." .. option,
      }),
      option,
      24
    )
  end
  globalToggle("showFishingPoles")
  globalToggle("showProfessionItems")
  local pickSlot
  local slotOptions = {}
  local function pickSpec()
    local spec = current()
    if not spec then
      return nil
    end
    local has = false
    for _, s in ipairs(spec.slots) do
      has = has or s == pickSlot
    end
    if not has then
      pickSlot = spec.slots[1]
    end
    return spec, pickSlot
  end
  add(
    W.Text(right.content, { key = "gearbars.pick.hint", role = "small", color = "textMuted", wrap = true }),
    { gap = 4 }
  )
  local slotDrop = control(
    W.Dropdown(right.content, {
      key = "gearbars.pick.slot",
      width = 240,
      options = slotOptions,
      tooltip = "gearbars.pick.slot",
      tooltipText = "gearbars.pick.slot.tip",
      get = function()
        local _, slot = pickSpec()
        return slot
      end,
      set = function(v)
        pickSlot = v
        view.refresh()
      end,
    }),
    "pickslot",
    46,
    240
  )
  control(
    W.Dropdown(right.content, {
      key = "gearbars.pickmode",
      width = 240,
      options = options("gearbars.pickmode.", { "all", "only" }),
      tooltip = "gearbars.pickmode",
      tooltipText = "gearbars.pickmode.tip",
      get = function()
        local spec, slot = pickSpec()
        return slot and GB.PickOf(spec, slot).mode or "all"
      end,
      set = function(v)
        local _, slot = pickSpec()
        if slot then
          ns.GearBar.SetPickMode(slot, v)
        end
      end,
    }),
    "pickmode",
    46,
    240
  )
  local pickNote = W.Text(right.content, { text = "", role = "small", color = "textSecondary", wrap = true })
  right.stack:Add(pickNote, { gap = 4 })
  local pickRows = {}
  for i = 1, PICK_ROWS do
    local row
    row = W.Checkbox(right.content, {
      text = "",
      get = function()
        return row ~= nil and row.entry ~= nil and row.entry.on == true
      end,
      set = function()
        local _, slot = pickSpec()
        if slot and row.entry and not row.entry.locked then
          ns.GearBar.TogglePick(slot, row.entry.id)
        end
      end,
    })
    row.fgId = "gearbars-pickrow" .. i
    row:Hide()
    right.stack:Add(row, { height = 22, gap = 2 })
    pickRows[i] = row
  end
  scope = nil

  view.stack:Add(ws, { gap = 0 })
  local sets = ns.GearSetsPanel.Build(view, GRID)

  -- Paints the state of the bars into the controls.
  function view.refresh()
    local list = bars()
    local spec = current()
    local onBars = tab == "bars"
    tabs:SetSelected(tab)
    barsHint:SetShown(onBars)
    setsHint:SetShown(not onBars)
    layoutHead()
    ws:SetShown(onBars)
    sets.frame:SetShown(not onBars)
    W.SetText(count, nil, string.format(L["gearbars.list.count"], #list, GB.MAX_BARS))
    empty:SetShown(#list == 0)
    none:SetShown(spec == nil)
    chooseNote:SetShown(choosing)
    for _, b in ipairs(choose) do
      b:SetShown(choosing)
    end
    newBar:SetSelected(choosing)
    for i, row in ipairs(rows) do
      local bar = list[i]
      row:SetShown(bar ~= nil)
      if bar then
        local isSets = bar.kind == "sets"
        local label = P.Name(bar, i)
        local type = L[isSets and "gearbars.list.sets" or "gearbars.list.slots"]
        W.SetText(row.pick.label, nil, ns.GearBar.IsOn(bar.id) and label or (label .. " " .. L["gearbars.list.off"]))
        row.pick.fgName = function()
          return label .. " (" .. type .. ")"
        end
        row.pick:SetSelected(spec ~= nil and bar.id == spec.id)
        local first = isSets and bar.sets[1] and ns.GearSets.Get(bar.sets[1])
        row.icon:SetTexture(
          isSets and (first and ns.GearSetsPanel.Icon(first) or ns.ICON_FALLBACK)
            or ns.GearBar.SlotTexture(bar.slots[1])
            or ns.ICON_FALLBACK
        )
        row.box:Refresh()
      end
    end
    local elsewhere = ns.GearBar.Others()
    others:SetShown(#elsewhere > 0)
    W.SetText(others.label, nil, string.format(L["gearbars.others"], #elsewhere))
    others:SetSelected(othersOpen)
    for i, row in ipairs(otherRows) do
      local bar = othersOpen and elsewhere[i] or nil
      row.bar = bar
      row:SetShown(bar ~= nil)
      if bar then
        local who = (bar.owner or ""):match("^(.-)%-") or bar.owner
        W.SetText(row.label, nil, who .. ": " .. P.Name(bar, i))
      end
    end
    delete:SetEnabled(spec ~= nil)
    local kind = spec and spec.kind or "slots"
    local advShown = spec ~= nil and kind == "slots" and advOpen
    W.SetText(adv.label, advOpen and "gearbars.adv.open" or "gearbars.adv.closed")
    adv:SetSelected(advOpen)
    for _, item in ipairs(detail) do
      local sc = scopeOf[item]
      item:SetShown(
        spec ~= nil
          and (
            sc == nil
            or sc == kind
            or (sc == "adv" and advShown)
            or (sc == "global" and spec.scope == "global")
            or (sc == "scope" and (kind ~= "sets" or spec.scope == "global"))
          )
      )
    end
    local isSetsBar = kind == "sets"
    local order, byId = {}, {}
    for _, set in ipairs(ns.GearSets.List()) do
      byId[set.id] = set
    end
    for _, id in ipairs(isSetsBar and spec.sets or {}) do
      if byId[id] then
        order[#order + 1] = { id = id, on = true }
      end
    end
    local onCount = #order
    for _, set in ipairs(ns.GearSets.List()) do
      local listed = false
      for _, e in ipairs(order) do
        listed = listed or e.id == set.id
      end
      if not listed then
        order[#order + 1] = { id = set.id, on = false }
      end
    end
    setsNone:SetShown(spec ~= nil and isSetsBar and #order == 0)
    for i, row in ipairs(setRows) do
      local e = order[i]
      row.entry = e
      row:SetShown(spec ~= nil and isSetsBar and e ~= nil)
      if e then
        local set = byId[e.id]
        e.name = set.name
        e.rank = e.on and string.format(L["gearbars.sets.on"], i, onCount) or nil
        W.SetText(row.box.label, nil, "|T" .. ns.GearSetsPanel.Icon(set) .. ":16|t " .. set.name)
        row.box.fgName = function()
          return set.name
        end
        row.up:SetShown(e.on and i > 1)
        row.down:SetShown(e.on and i < onCount)
        row.box:Refresh()
      end
    end
    for slot, cell in pairs(cells) do
      local owner, index = GB.BarOfSlot(list, slot)
      local mine = spec ~= nil and owner ~= nil and owner.id == spec.id
      cell:SetIcon(ns.GearBar.SlotTexture(slot) or ns.ICON_FALLBACK)
      cell:SetSelected(mine)
      cell.check:SetShown(mine)
      W.SetText(cell.owner, nil, (owner and not mine) and tostring(index) or "")
    end
    local pspec, pslot = pickSpec()
    for i = #slotOptions, 1, -1 do
      slotOptions[i] = nil
    end
    for _, s in ipairs(pspec and pspec.slots or {}) do
      slotOptions[#slotOptions + 1] = { value = s, text = ns.GearBar.SlotName(s) }
    end
    slotDrop:SetShown(advShown and pslot ~= nil)
    local entries = (advShown and pslot) and P.PickEntries(pspec, pslot) or {}
    local note = (advShown and pspec and not pslot and L["gearbars.pick.noslots"])
      or (advShown and pslot and #entries == 0 and L["gearbars.pick.none"])
      or (#entries > PICK_ROWS and string.format(L["gearbars.pick.more"], #entries - PICK_ROWS))
      or ""
    W.SetText(pickNote, nil, note)
    pickNote:SetShown(note ~= "")
    local mode = pslot and GB.PickOf(pspec, pslot).mode or "all"
    local filters = GB.Clean(ns.db.settings.gearBar)
    for i, row in ipairs(pickRows) do
      local e = entries[i]
      row.entry = e
      row:SetShown(e ~= nil)
      if e then
        e.locked = mode == "all"
          and ((e.fishing and not filters.showFishingPoles) or (e.profession and not filters.showProfessionItems))
        local shown = ns.ItemInfo.ColorName(e.name, e.quality)
        local tag = (not e.present and L["gearbars.pick.absent"])
          or (e.locked and (e.fishing and L["gearbars.pick.fishing"] or L["gearbars.pick.profession"]))
          or ""
        if e.locked then
          e.on = false
        end
        local icon = e.icon and ("|T" .. e.icon .. ":16|t ") or ""
        W.SetText(row.label, nil, icon .. shown .. tag)
        W.SetColor(row.label, (e.present and not e.locked) and "text" or "textMuted")
        row.fgName = function()
          return e.name .. tag
        end
        row:SetAlpha(e.locked and 0.6 or 1)
        row:Refresh()
      end
    end
    for _, item in ipairs(bound) do
      if item.Refresh and item:IsShown() then
        item:Refresh()
      end
    end
    sets.refresh()
    ns.GearBar.Highlight(onBars and spec and container:IsShown() and spec.id or nil)
    local editing = ns.GearBar.EditMode()
    W.SetText(edit.label, editing and "gearbars.edit.stop" or "gearbars.edit.start")
    edit:SetSelected(editing)
    combat:SetShown(ns.InCombat() == true)
    view:Layout()
  end

  built[view] = true
  container:HookScript("OnHide", function()
    ns.GearBar.Highlight(nil)
  end)
  function view:Show()
    view.refresh()
  end
  view.refresh()
  return view
end

ns.RegisterPage({
  id = "gearbars",
  order = 524,
  group = "inventory",
  title = "page.gearbars",
  icon = ns.ICONS.gearbars,
  aliases = {
    "gearbar",
    "gearbars",
    "ausruestungsleiste",
    "ausruestungsleisten",
    "trinket",
    "trinkets",
    "schmuck",
    "schmuckleiste",
    "waffenleiste",
    "itemleiste",
  },
  build = build,
})
