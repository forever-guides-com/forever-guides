-- Registry of slash commands and key bindings. Every entry names the menu
-- control that does the same: page = page id or "main" (window chrome),
-- control = locale key(s) of the button/toggle, or "page.<id>" for a sidebar
-- entry. tests/test_menu.lua fails when a command has no entry or the
-- control does not exist. exec = what the help page's "Run" button sends.
-- Add-ons that extend the main add-on register through C.Add.
local _, ns = ...

local C = { list = {}, byId = {}, bound = {}, bindings = {} }
ns.Commands = C

local function add(entry)
  C.list[#C.list + 1] = entry
  C.byId[entry.id] = entry
end

add({
  id = "show",
  names = { "show", "zeigen" },
  usage = "/fg show",
  page = "settings",
  control = "settings.minimap",
  area = "general",
  public = false,
})
add({
  id = "hide",
  names = { "hide", "verbergen" },
  usage = "/fg hide",
  page = "main",
  control = "common.close",
  area = "general",
  public = false,
})
add({
  id = "search",
  area = "general",
  example = { en = "/fg search silverleaf", de = "/fg suche Silberblatt" },
  public = true,
  names = { "search", "suche", "suchen" },
  usage = "/fg search <text>",
  page = "main",
  control = "search.placeholder",
})
add({
  id = "scale",
  area = "general",
  example = { en = "/fg scale 110", de = "/fg skalierung 110" },
  public = true,
  names = { "scale", "skalierung" },
  usage = "/fg scale 70-150",
  page = "settings",
  control = "settings.scale",
})
add({
  id = "reset",
  area = "general",
  example = { en = "/fg reset", de = "/fg reset" },
  public = true,
  names = { "reset" },
  usage = "/fg reset",
  page = "settings",
  control = "settings.resetWindow",
  exec = "reset",
})
add({
  id = "diag",
  area = "general",
  public = false,
  names = { "diag" },
  usage = "/fg diag [chat | share | frame]",
  page = "help",
  control = "help.diagButton",
  exec = "diag",
})
add({
  id = "errors",
  area = "general",
  example = { en = "/fg errors", de = "/fg fehler" },
  public = true,
  names = { "errors", "fehler" },
  usage = "/fg errors",
  page = "errors",
  control = "help.copyErrors",
  exec = "errors",
})
add({
  id = "tour",
  area = "general",
  example = { en = "/fg tour", de = "/fg tour" },
  public = true,
  names = { "tour", "tutorial" },
  usage = "/fg tour [id]",
  page = "tutorials",
  control = "tutorials.start",
  exec = "tour",
})
add({
  id = "setup",
  area = "general",
  example = { en = "/fg setup", de = "/fg einrichtung" },
  public = true,
  names = { "setup", "einrichtung", "install", "installer", "assistent" },
  usage = "/fg setup [close | skip | diag]",
  page = "settings",
  control = "setup.start",
  exec = "setup",
})
add({
  id = "note",
  area = "tools",
  example = { en = "/fg note new", de = "/fg notiz new" },
  public = true,
  names = { "note", "notiz" },
  usage = "/fg note [new|close|stick|unstick|<title>]",
  page = "notes",
  control = { "notes.new", "notes.closeAll", "notes.field.sticky" },
  exec = "note",
})
add({
  id = "draw",
  area = "tools",
  example = { en = "/fg draw new", de = "/fg zeichnen new" },
  public = true,
  names = { "draw", "zeichnen", "zeichnung", "paint" },
  usage = "/fg draw [new|window <name>|name]",
  page = "drawings",
  control = { "page.drawings", "draw.new", "draw.page.window" },
  exec = "draw",
})
add({
  id = "shot",
  area = "map",
  example = { en = "/fg shot list", de = "/fg ortsshot list" },
  public = true,
  names = { "shot", "ortsshot" },
  usage = "/fg shot [list|save]",
  page = "shots",
  control = { "shots.take", "shots.save", "page.shots" },
  exec = "shot list",
})
add({
  id = "levels",
  area = "trainers",
  example = { en = "/fg levels MAGE", de = "/fg stufen MAGE" },
  public = true,
  names = { "levels", "stufen" },
  usage = "/fg levels [class]",
  page = "levels",
  control = { "levels.search", "levels.fromMe", "page.levels" },
  exec = "levels",
})
add({
  id = "weapons",
  area = "trainers",
  example = { en = "/fg weapons MAGE", de = "/fg waffen MAGE" },
  public = true,
  names = { "weapons", "waffen" },
  usage = "/fg weapons [class]",
  page = "weapons",
  control = "page.weapons",
  exec = "weapons",
})
add({
  id = "trainers",
  area = "trainers",
  example = { en = "/fg trainers MAGE", de = "/fg lehrer MAGE" },
  public = true,
  names = { "trainers", "lehrer" },
  usage = "/fg trainers [class]",
  page = "trainers",
  control = "page.trainers",
  exec = "trainers",
})
add({
  id = "way",
  area = "map",
  example = { en = "/fg way 45.2 63.1 Mine", de = "/fg weg 45,2 63,1 Mine" },
  public = true,
  names = { "way", "wegpunkt", "weg" },
  usage = "/fg way <x> <y> [title] | list | clear | next | prev | here [title] | arrow | remove <n>",
  page = "waypoints",
  control = { "page.waypoints", "wp.here", "wp.next", "wp.clear", "wp.set.arrow" },
  exec = "way list",
})
add({
  id = "calc",
  area = "tools",
  example = { en = "/fg calc 12g 50s * 3", de = "/fg rechner 12g 50s * 3" },
  public = true,
  names = { "calc", "rechner", "taschenrechner" },
  usage = "/fg calc [calculation]",
  page = "calc",
  control = "page.calc",
  exec = "calc",
})
add({
  id = "durability",
  area = "tools",
  example = { en = "/fg durability", de = "/fg haltbarkeit" },
  public = true,
  names = { "durability", "haltbarkeit", "haltbar", "repair", "reparatur" },
  usage = "/fg durability",
  page = "durability",
  control = "page.durability",
  exec = "durability",
})
add({
  id = "xpbar",
  area = "tools",
  example = { en = "/fg xp", de = "/fg erfahrung" },
  public = true,
  names = { "erfahrung", "xp", "xpbar" },
  usage = "/fg erfahrung [pause | reset | edit | zeit <von> <bis> | chat an|aus | chat <selbst|gruppe|gilde|sagen> an|aus]",
  page = "xpbar",
  control = "xpbar.set.show",
})
add({
  id = "cursor",
  area = "tools",
  example = { en = "/fg cursor", de = "/fg mauszeiger" },
  public = true,
  names = { "mauszeiger", "cursor", "ring" },
  usage = "/fg mauszeiger [an | aus | edit | reset]",
  page = "cursor",
  control = "cursor.set.enabled",
  exec = "mauszeiger",
})
add({
  id = "console",
  area = "tools",
  example = { en = "/fg console", de = "/fg konsole" },
  public = true,
  names = { "konsole", "console", "grafik", "graphics", "cvar" },
  usage = "/fg konsole",
  page = "console",
  control = "console.profile.max",
  exec = "console",
})
add({
  id = "farmhud",
  area = "map",
  example = { en = "/fg farmhud", de = "/fg farmhud" },
  public = true,
  names = { "farmhud", "farmmodus" },
  usage = "/fg farmhud [an | aus]",
  page = "settings",
  control = "farmhud.set.enabled",
  exec = "farmhud",
})
add({
  id = "sparkleeffects",
  area = "map",
  example = { en = "/fg gatherspots", de = "/fg sammelstellen" },
  public = true,
  names = { "sammelstellen", "gatherspots", "effekte", "effects" },
  usage = "/fg sammelstellen [Art]",
  page = "settings",
  control = "sparkles.cfg.openWindow",
  exec = "sammelstellen",
})
add({
  id = "areas",
  area = "tools",
  example = { en = "/fg hudwindow new", de = "/fg hudfenster neu" },
  public = true,
  names = { "hudfenster", "hudwindow", "hudwindows", "tracker", "bereich", "area", "areas", "bereiche" },
  usage = "/fg hudfenster [neu [Name] | bearbeiten <Name> | duplizieren <Name> | zeigen [Name] | verstecken [Name] | sperren [Name] | entsperren [Name] | löschen <Name> | liste | kopieren <von> <nach>]",
  page = "areas",
  control = "areas.set.new",
  exec = "hudfenster liste",
})
add({
  id = "einkauf",
  area = "professions",
  example = { en = "/fg shopping", de = "/fg einkauf" },
  public = true,
  names = { "einkauf", "shopping", "einkaufsliste" },
  usage = "/fg einkauf [profession]",
  page = "professionroute",
  control = { "page.professionroute", "profroute.shop" },
  exec = "einkauf",
})
add({
  id = "loot",
  area = "character",
  example = { en = "/fg loot", de = "/fg beute" },
  public = true,
  names = { "beute", "loot", "lootcapture" },
  usage = "/fg loot [reset]",
  page = "loot",
  control = { "page.loot", "loot.clear" },
  exec = "loot",
})
add({
  id = "automation",
  area = "tools",
  example = { en = "/fg automation", de = "/fg automatik" },
  public = true,
  names = { "automatik", "automation" },
  usage = "/fg automatik",
  page = "settings",
  control = "auto.set.heading",
  exec = "automatik",
})
add({
  id = "lfg",
  area = "guild",
  example = { en = "/fg lfg", de = "/fg gruppensuche" },
  public = true,
  names = { "gruppensuche", "lfg" },
  usage = "/fg gruppensuche",
  page = "settings",
  control = "lfg.set.panel",
  exec = "gruppensuche",
})
add({
  id = "autoquest",
  area = "tools",
  example = { en = "/fg autoquest list", de = "/fg autoquest list" },
  public = true,
  names = { "autoquest", "autoquests" },
  usage = "/fg autoquest ignore <questID> | ignore npc <npcID> | list | log [on|off|show|clear]",
  page = "settings",
  control = "auto.set.ignoreQuests",
  exec = "autoquest list",
})
add({
  id = "chathistory",
  area = "guild",
  example = { en = "/fg chathistory", de = "/fg chatverlauf" },
  public = true,
  names = { "chatverlauf", "chathistory" },
  usage = "/fg chatverlauf [loeschen|clear]",
  page = "settings",
  control = "chathistory.set.heading",
  exec = "chatverlauf",
})
add({
  id = "chatname",
  area = "guild",
  example = { en = "/fg chatname name Ana", de = "/fg chatname name Ana" },
  public = true,
  names = { "chatname" },
  usage = "/fg chatname [name <name> | on|an | off|aus | status | log | help|hilfe]",
  page = "settings",
  control = "chatname.heading",
  exec = "chatname",
})
add({
  id = "chat",
  area = "guild",
  example = { en = "/fg chat", de = "/fg nachrichten" },
  public = true,
  names = { "chat", "nachrichten" },
  usage = "/fg chat [toggle | open | close] (also /fgchat)",
  page = "settings",
  control = "subaddon.chat.title",
})
add({
  id = "fishing",
  area = "tools",
  example = { en = "/fg fishing places", de = "/fg angeln plätze" },
  public = true,
  names = { "angeln", "fishing" },
  usage = "/fg angeln [übersicht|plätze|journal|statistik|wettbewerb|status]",
  page = "fishing",
  control = "page.fishing",
})
add({
  id = "fenster",
  area = "general",
  example = { en = "/fg windows list", de = "/fg fenster list" },
  public = true,
  names = { "fenster", "windows" },
  usage = "/fg fenster list | reset [name] | open",
  page = "windows",
  control = "win.enabled",
  exec = "fenster list",
})
add({
  id = "flighttimer",
  area = "map",
  example = { en = "/fg flighttimer", de = "/fg flugtimer" },
  public = true,
  names = { "flugtimer", "flighttimer", "flugzeit" },
  usage = "/fg flugtimer",
  page = "settings",
  control = "flighttimer.enable",
})
add({
  id = "flightpoints",
  area = "map",
  example = { en = "/fg flights 8", de = "/fg flugpunkte 8" },
  public = true,
  names = { "flugpunkte", "flights" },
  usage = "/fg flugpunkte [3-10]",
  page = "settings",
  control = "fp.set.listCount",
})
add({
  id = "guildmap",
  area = "guild",
  example = { en = "/fg guildmap", de = "/fg gildenkarte" },
  public = true,
  names = { "gildenkarte", "guildmap" },
  usage = "/fg gildenkarte",
  page = "settings",
  control = "guildmap.set.showWorld",
})
add({
  id = "route",
  area = "map",
  example = { en = "/fg route", de = "/fg route" },
  public = true,
  names = { "route", "routen" },
  usage = "/fg route",
  page = "map",
  control = "map.rb.open",
})
add({
  id = "share",
  area = "tools",
  example = { en = "/fg share", de = "/fg teilen" },
  public = true,
  names = { "share", "teilen" },
  usage = "/fg share [note title]",
  page = "notes",
  control = "notes.act.share",
})
add({
  id = "pagelink",
  area = "general",
  example = { en = "/fg link", de = "/fg seitenlink" },
  public = true,
  names = { "link", "seitenlink" },
  usage = "/fg link",
  page = "main",
  control = "pageshare.tip",
})
add({
  id = "opencode",
  area = "general",
  example = { en = "/fg open FG-7K2Q9XMA", de = "/fg öffnen FG-7K2Q9XMA" },
  public = true,
  names = { "open", "öffnen", "oeffnen" },
  usage = "/fg open <code>",
  page = "main",
  control = { "pageshare.codeButton", "search.placeholder" },
})
add({
  id = "dock",
  area = "tools",
  example = { en = "/fg dock", de = "/fg kompakt" },
  public = true,
  names = { "dock", "kompakt" },
  usage = "/fg dock",
  page = "main",
  control = { "dock.toggle", "settings.dock" },
  exec = "dock",
})
add({
  id = "export",
  names = { "export" },
  usage = "/fg export",
  page = "character",
  control = "page.character",
  area = "character",
  example = { en = "/fg export", de = "/fg export" },
  public = true,
})
add({
  id = "import",
  names = { "import" },
  usage = "/fg import",
  page = "talents",
  control = "page.talents",
  area = "trainers",
  example = { en = "/fg import", de = "/fg import" },
  public = true,
})
add({
  id = "lang",
  area = "general",
  example = { en = "/fg lang de", de = "/fg sprache en" },
  public = true,
  names = { "lang", "sprache" },
  usage = "/fg lang de|en|auto",
  page = "settings",
  control = "settings.languageLabel",
})
add({
  id = "help",
  area = "general",
  example = { en = "/fg help map", de = "/fg hilfe karte" },
  public = true,
  names = { "help", "hilfe", "?" },
  usage = "/fg help",
  page = "help",
  control = "page.help",
  exec = "help",
})
add({
  id = "chars",
  area = "character",
  example = { en = "/fg alts", de = "/fg chars" },
  public = true,
  names = { "chars", "alts" },
  usage = "/fg chars",
  page = "chars",
  control = "page.chars",
  exec = "chars",
})
add({
  id = "todo",
  area = "character",
  example = { en = "/fg todo Empty guild bank", de = "/fg todo Gildenbank leeren" },
  public = true,
  names = { "todo" },
  usage = "/fg todo <text>",
  page = "chars",
  control = "chars.todo.addRow",
})
add({
  id = "find",
  area = "character",
  example = { en = "/fg find Silverleaf", de = "/fg bestand Silberblatt" },
  public = true,
  names = { "bestand", "find" },
  usage = "/fg find <item>",
  page = "search",
  control = "page.search",
  exec = "find",
})
add({
  id = "inventory",
  area = "character",
  example = { en = "/fg inventory", de = "/fg inventar" },
  public = true,
  names = { "inventar", "inventory" },
  usage = "/fg inventory [item]",
  page = "settings",
  control = "inv.set.enable",
  exec = "inventory",
})
add({
  id = "gearset",
  area = "character",
  example = { en = "/fg gearset Fishing", de = "/fg ausruestungsset Angeln" },
  public = true,
  names = { "gearset", "ausruestungsset" },
  usage = "/fg gearset [<name> | save <name> | saveall <name> | delete <name> | list | check | items | spec]",
  page = "settings",
  control = "gearbar.set.enabled",
})
add({
  id = "gearbar",
  area = "character",
  example = { en = "/fg gearbar edit", de = "/fg ausruestungsleiste bearbeiten" },
  public = true,
  names = { "gearbar", "ausruestungsleiste" },
  usage = "/fg gearbar [edit | check]",
  page = "gearbars",
  control = "gearbars.enabled",
})
add({
  id = "instrun",
  area = "instances",
  example = { en = "/fg instrun check", de = "/fg instanzfenster pruefen" },
  public = true,
  names = { "instrun", "instanzfenster" },
  usage = "/fg instrun [check | wing <name | number | auto>]",
  page = "instances",
  control = "page.instances",
})
add({
  id = "inspect",
  area = "character",
  example = { en = "/fg inspect", de = "/fg betrachten" },
  public = true,
  names = { "untersuchen", "inspect", "betrachten" },
  usage = "/fg inspect",
  page = "inspect",
  control = "page.inspect",
  exec = "inspect",
})
add({
  id = "talents",
  area = "trainers",
  example = { en = "/fg talents", de = "/fg talente" },
  public = true,
  names = { "talente", "talents" },
  usage = "/fg talents",
  page = "talents",
  control = "page.talents",
  exec = "talents",
})
add({
  id = "legacy",
  area = "character",
  example = { en = "/fg legacy", de = "/fg vermaechtnis" },
  public = true,
  names = { "legacy", "vermaechtnis", "vermächtnis" },
  usage = "/fg legacy",
  page = "legacy",
  control = "page.legacy",
  exec = "legacy",
})
add({
  id = "map",
  area = "map",
  example = { en = "/fg map Orgrimmar", de = "/fg karte Orgrimmar" },
  public = true,
  names = { "karte", "map" },
  usage = "/fg map [place]",
  page = "map",
  control = { "page.map", "map.placeSearch" },
  exec = "map",
})
add({
  id = "marker",
  area = "map",
  example = { en = "/fg marks", de = "/fg marker" },
  public = true,
  names = { "marker", "marks" },
  usage = "/fg marker",
  page = "map",
  control = "map.mode.markers",
  exec = "marker",
})
add({
  id = "access",
  area = "instances",
  example = { en = "/fg access", de = "/fg zugang" },
  public = true,
  names = { "zugang", "access" },
  usage = "/fg access [instance]",
  page = "instances",
  control = { "page.instances", "instances.dtab.access" },
  exec = "access",
})
add({
  id = "lockouts",
  area = "instances",
  example = { en = "/fg lockouts", de = "/fg sperren" },
  public = true,
  names = { "sperren", "lockouts" },
  usage = "/fg lockouts",
  page = "chars",
  control = "chars.row.raids",
  exec = "lockouts",
})
add({
  id = "profession",
  area = "professions",
  example = { en = "/fg profession", de = "/fg beruf" },
  public = true,
  names = { "beruf", "profession", "berufsroute", "professionroute" },
  usage = "/fg profession",
  page = "professionroute",
  control = "page.professionroute",
  exec = "profession",
})
add({
  id = "proftrainers",
  area = "professions",
  example = { en = "/fg proftrainers alchemy", de = "/fg berufslehrer alchemie" },
  public = true,
  names = { "berufslehrer", "proftrainers", "professiontrainers" },
  usage = "/fg proftrainers [profession]",
  page = "proftrainers",
  control = "page.proftrainers",
  exec = "proftrainers",
})
add({
  id = "vendors",
  area = "professions",
  example = { en = "/fg vendors cooking", de = "/fg haendler kochkunst" },
  public = true,
  names = { "haendler", "händler", "vendors", "vendor" },
  usage = "/fg vendors [profession]",
  page = "vendors",
  control = "page.vendors",
  exec = "vendors",
})
add({
  id = "gathering",
  area = "professions",
  example = { en = "/fg ore copper", de = "/fg erze kupfer" },
  public = true,
  names = { "erze", "kraeuter", "kräuter", "sammelpunkte", "gathering", "nodes", "ore", "herbs" },
  usage = "/fg ore [item]",
  page = "gathering",
  control = "page.gathering",
  exec = "gathering",
})
add({
  id = "farm",
  area = "professions",
  example = { en = "/fg farm start", de = "/fg farmen start" },
  public = true,
  names = { "farmen", "farm", "session", "sitzung" },
  usage = "/fg farm | /fg farm hunt <name, link or id> | /fg farm hunt stop | /fg farm goal <number> | /fg farm search [text] | /fg farm start | pause | resume | stop | reset | show | overview | target [item] | probe",
  page = "farm",
  control = "page.farm",
  exec = "farm overview",
})
add({
  id = "guild",
  area = "guild",
  example = { en = "/fg guild", de = "/fg gilde" },
  public = true,
  names = { "gilde", "guild", "gilden" },
  usage = "/fg guild",
  page = "guild",
  control = "page.guild",
  exec = "guild",
})
add({
  id = "social",
  area = "guild",
  example = { en = "/fg social", de = "/fg sozial" },
  public = true,
  names = { "sozial", "social", "kontakte", "contacts" },
  usage = "/fg social",
  page = "contacts",
  control = "page.contacts",
  exec = "social",
})
add({
  id = "macros",
  area = "tools",
  example = { en = "/fg macros", de = "/fg makro" },
  public = true,
  names = { "makro", "macros", "makros" },
  usage = "/fg macros",
  page = "macros",
  control = "page.macros",
  exec = "macros",
})
add({
  id = "settings",
  area = "general",
  example = { en = "/fg settings gathering", de = "/fg einstellungen sammeln" },
  public = true,
  names = { "einstellungen", "settings", "optionen", "options" },
  usage = "/fg settings [text]",
  page = "settings",
  control = "page.settings",
  exec = "settings",
})
add({
  id = "about",
  area = "general",
  example = { en = "/fg about", de = "/fg info" },
  public = true,
  names = { "info", "about" },
  usage = "/fg about",
  page = "help",
  control = "help.websiteButton",
  exec = "about",
})
add({
  id = "news",
  area = "general",
  example = { en = "/fg news", de = "/fg news" },
  public = true,
  names = { "news", "neu" },
  usage = "/fg news",
  page = "changelog",
  control = "changelog.news",
  exec = "news",
})

-- Help areas in display order. names[1] is the English id, names[2] the German name (both are
-- typed after /fg help), further names are synonyms. Titles live in the "area.<id>" locale keys.
C.AREAS = {
  { id = "general", names = { "general", "allgemein" } },
  { id = "map", names = { "map", "karte", "reise", "travel" } },
  { id = "trainers", names = { "trainers", "lehrer", "talents", "talente" } },
  { id = "instances", names = { "instances", "instanzen", "raids", "dungeons" } },
  { id = "professions", names = { "professions", "berufe" } },
  { id = "character", names = { "character", "charakter", "übersicht", "overview" } },
  { id = "guild", names = { "guild", "gilde", "social", "sozial", "contacts", "kontakte" } },
  { id = "tools", names = { "tools", "werkzeuge" } },
  { id = "next", names = { "next", "weiter", "nächste" } },
}
C.areaById = {}
for _, a in ipairs(C.AREAS) do
  C.areaById[a.id] = a
end

for _, c in ipairs(C.list) do
  assert(C.areaById[c.area], "command without a known area: " .. c.id)
end

-- Entry of an add-on that loads after the main add-on, under the same rules as the entries above.
function C.Add(entry)
  assert(not C.byId[entry.id], "command id taken: " .. entry.id)
  assert(C.areaById[entry.area], "command without a known area: " .. entry.id)
  add(entry)
end

-- Help area of every page of the main window: the "Commands" link in the page header opens
-- the help of that area. tests/test_slash.lua fails for a page without an entry.
C.PAGE_AREA = {
  dashboard = "general",
  search = "general",
  help = "general",
  settings = "general",
  errors = "general",
  tutorials = "general",
  changelog = "general",
  windows = "general",
  map = "map",
  waypoints = "map",
  shots = "map",
  trainers = "trainers",
  weapons = "trainers",
  levels = "trainers",
  talents = "trainers",
  legacy = "character",
  classes = "trainers",
  instances = "instances",
  professions = "professions",
  professionroute = "professions",
  proftrainers = "professions",
  gathering = "professions",
  farm = "professions",
  vendors = "professions",
  lockpicking = "professions",
  comprehension = "professions",
  librarybooks = "professions",
  pets = "character",
  mounts = "character",
  wishlist = "character",
  gearplan = "character",
  gearbars = "character",
  reputation = "character",
  chars = "character",
  character = "character",
  inspect = "character",
  loot = "character",
  guild = "guild",
  contacts = "guild",
  messageplan = "guild",
  notes = "tools",
  drawings = "tools",
  calc = "tools",
  durability = "tools",
  xpbar = "tools",
  cursor = "tools",
  console = "tools",
  areas = "tools",
  macros = "tools",
}
for page, area in pairs(C.PAGE_AREA) do
  assert(C.areaById[area], "page mapped to an unknown area: " .. page)
end

-- Entries of one area, public (player) commands or the hidden developer ones.
function C.inArea(area, public)
  local out = {}
  for _, c in ipairs(C.list) do
    if c.area == area and c.public == public then
      out[#out + 1] = c
    end
  end
  return out
end

-- Areas that have at least one public command, in AREAS order.
function C.activeAreas()
  local out = {}
  for _, a in ipairs(C.AREAS) do
    if #C.inArea(a.id, true) > 0 then
      out[#out + 1] = a
    end
  end
  return out
end

-- Example line in the active language, nil for hidden commands.
function C.example(entry)
  local ex = entry.example
  return ex and (ns.GetActiveLocale() == "deDE" and ex.de or ex.en) or nil
end

C.bindings.FOREVERGUIDES_TOGGLE = { page = "settings", control = "settings.minimap" }
C.bindings.FOREVERGUIDES_SEARCH = { page = "main", control = "search.placeholder" }
C.bindings.FOREVERGUIDES_DOCK = { page = "main", control = { "dock.toggle", "settings.dock" } }
C.bindings.FOREVERGUIDES_SHOT = { page = "shots", control = "shots.take" }
C.bindings.FOREVERGUIDES_NOTES = { page = "notes", control = "page.notes" }
C.bindings.FOREVERGUIDES_NOTE_NEW = { page = "notes", control = "notes.new" }
C.bindings.FOREVERGUIDES_DRAWINGS = { page = "drawings", control = "page.drawings" }
C.bindings.FOREVERGUIDES_DRAWING_NEW = { page = "drawings", control = "draw.new" }
C.bindings.FOREVERGUIDES_TALENTS = { page = "talents", control = "page.talents" }
C.bindings.FOREVERGUIDES_LEVELS = { page = "levels", control = "page.levels" }
C.bindings.FOREVERGUIDES_MAP = { page = "map", control = "page.map" }
C.bindings.FOREVERGUIDES_ROUTE = { page = "map", control = "map.rb.open" }
C.bindings.FOREVERGUIDES_WEAPONS = { page = "weapons", control = "page.weapons" }
C.bindings.FOREVERGUIDES_TRAINERS = { page = "trainers", control = "page.trainers" }
C.bindings.FOREVERGUIDES_SHARE = { page = "notes", control = "notes.act.share" }
C.bindings.FOREVERGUIDES_CHAT = { page = "settings", control = "subaddon.chat.title" }
C.bindings.FOREVERGUIDES_CHAT_REPLY = { page = "settings", control = "subaddon.chat.title" }
C.bindings.FOREVERGUIDES_WAYPOINT_NEXT = { page = "waypoints", control = "wp.next" }
C.bindings.FOREVERGUIDES_WAYPOINT_ARROW = { page = "waypoints", control = "wp.set.arrow" }
C.bindings.FOREVERGUIDES_WAYPOINT_HERE = { page = "waypoints", control = "wp.here" }
C.bindings.FOREVERGUIDES_CALC = { page = "calc", control = "page.calc" }
C.bindings.FOREVERGUIDES_DURABILITY = { page = "durability", control = "page.durability" }
C.bindings.FOREVERGUIDES_XPBAR = { page = "xpbar", control = "xpbar.set.show" }
C.bindings.FOREVERGUIDES_CURSORRING = { page = "cursor", control = "cursor.set.enabled" }
for _, slot in ipairs({ 1, 6, 8, 10, 13, 14, 15, 16, 17 }) do
  C.bindings["CLICK ForeverGuidesUse" .. slot .. ":LeftButton"] = { page = "settings", control = "gearbar.set.enabled" }
end
C.bindings.FOREVERGUIDES_FARM = { page = "farm", control = "page.farm" }
C.bindings.FOREVERGUIDES_FARM_SESSION = { page = "farm", control = "page.farm" }
C.bindings.FOREVERGUIDES_FARMHUD = { page = "settings", control = "farmhud.set.enabled" }
C.bindings.FOREVERGUIDES_FARMHUD_ZOOM_IN = { page = "settings", control = "farmhud.set.zoom" }
C.bindings.FOREVERGUIDES_FARMHUD_ZOOM_OUT = { page = "settings", control = "farmhud.set.zoom" }
C.bindings.FOREVERGUIDES_FARMHUD_BIGGER = { page = "settings", control = "farmhud.set.scale" }
C.bindings.FOREVERGUIDES_FARMHUD_SMALLER = { page = "settings", control = "farmhud.set.scale" }
C.bindings.FOREVERGUIDES_FISHING_CAST = { page = "settings", control = "subaddon.fishing.title" }
C.bindings.FOREVERGUIDES_FISHING_PAGE = { page = "fishing", control = "page.fishing" }
C.bindings.FOREVERGUIDES_FISHING_TRACKER = { page = "fishing", control = "page.fishing" }

local EN = {}
local DE = {}
local function desc(id, en, de)
  EN["cmd." .. id] = en
  DE["cmd." .. id] = de
end
desc(
  "levels",
  "Opens the level overview, optional class (e.g. MAGE).",
  "Öffnet die Stufenübersicht, optional Klasse (z. B. MAGE)."
)
desc(
  "weapons",
  "Opens the weapon skills page, optional class (e.g. MAGE).",
  "Öffnet die Waffenfertigkeiten, optional Klasse (z. B. MAGE)."
)
desc(
  "trainers",
  "Opens the class trainers page, optional class (e.g. MAGE).",
  "Öffnet die Klassenlehrer, optional Klasse (z. B. MAGE)."
)
desc(
  "way",
  "Sets waypoints with an arrow: /fg way 45.2 63.1 title. Also list, clear, next, prev, here, arrow, remove <n>.",
  "Setzt Wegpunkte mit Pfeil: /fg way 45,2 63,1 Titel. Auch list, clear, next, prev, here, arrow, remove <n>."
)
desc(
  "calc",
  "Toggles the calculator, with text it calculates (e.g. /fg calc 12g 50s * 3).",
  "Schaltet den Rechner um, mit Text rechnet er (z. B. /fg calc 12g 50s * 3)."
)
desc(
  "durability",
  "Toggles the durability window: condition of your gear in percent per part.",
  "Schaltet das Haltbarkeitsfenster um: Zustand der Ausrüstung in Prozent je Teil."
)
desc(
  "xpbar",
  "Toggles the experience bar window. Also pause, reset, edit, time <from> <to>, chat on|off, chat <channel> on|off.",
  "Schaltet die Erfahrungsleiste um. Auch pause, reset, edit, zeit <von> <bis>, chat an|aus, chat <Kanal> an|aus."
)
desc(
  "cursor",
  "Toggles the ring that follows the mouse cursor. Also on, off, edit, reset.",
  "Schaltet den Ring um, der dem Mauszeiger folgt. Auch an, aus, edit, reset."
)
desc(
  "console",
  "Opens the Console page: sliders and buttons for graphics, FPS, camera and sound variables, with profiles.",
  "Öffnet die Konsoleneinstellungen: Regler und Knöpfe für Grafik, FPS, Kamera und Sound, mit Profilen."
)
desc(
  "farmhud",
  "Toggles the Farm HUD: enlarges the real minimap over the screen with your ore and herb pins. Also on, off. Never in combat.",
  "Schaltet das Farm-HUD um: vergrößert die echte Minimap über den Bildschirm, mit deinen Erz- und Kraut-Pins. Auch an, aus. Nie im Kampf."
)
desc(
  "areas",
  ns.AreaTerms.Fill(
    "enUS",
    "Manages {tracker}: windows of your own for cooldowns and auras, filled from a library of layouts. new, edit, show, hide, lock, unlock, delete, list, layouts, layout (also layout new, layout edit), copy, share."
  ),
  ns.AreaTerms.Fill(
    "deDE",
    "Verwaltet {tracker}: eigene Fenster für Abklingzeiten und Auren, gefüllt aus einer Bibliothek von Layouts. neu, bearbeiten, zeigen, verstecken, sperren, entsperren, löschen, liste, layouts, layout (auch layout neu, layout bearbeiten), kopieren, teilen."
  )
)
desc(
  "einkauf",
  "Opens the shopping list window of the profession route, optional profession.",
  "Öffnet die Einkaufsliste der Berufsroute, optional Beruf."
)
desc(
  "loot",
  "Opens the loot page: boss drops with drop rate. reset deletes after asking.",
  "Öffnet die Beute-Seite: Boss-Drops mit Droprate. reset löscht nach Rückfrage."
)
desc(
  "fenster",
  "Lists moved game windows or resets their positions.",
  "Zeigt verschobene Spielfenster oder setzt ihre Positionen zurück."
)
desc(
  "automation",
  "Opens the automation settings (repair, summon, quests, duels, release).",
  "Öffnet die Automatik-Einstellungen (Reparatur, Beschwörung, Quests, Duelle, Freilassen)."
)
desc(
  "autoquest",
  "Manages quest helper exceptions: ignore <questID>, ignore npc <npcID>, list.",
  "Verwaltet Ausnahmen der Quest-Automatik: ignore <Quest-ID>, ignore npc <NPC-ID>, list."
)
desc(
  "lfg",
  "Shows or hides the filter panel at the group finder.",
  "Blendet die Filterleiste an der Gruppensuche ein oder aus."
)
desc(
  "chathistory",
  "Shows the chat history status: lines per window, whispers, size. clear deletes the history after asking.",
  "Zeigt den Status des Chat-Verlaufs: Zeilen je Fenster, Flüstern, Größe. loeschen löscht den Verlauf nach Rückfrage."
)
desc(
  "chatname",
  "Puts your own name in front of your messages. Without arguments it opens the settings. Also name <name>, on, off, status, log (last decisions), help.",
  "Setzt deinen Namen vor deine Nachrichten. Ohne Angabe öffnet es die Einstellungen. Auch name <Name>, an, aus, status, log (letzte Entscheidungen), hilfe."
)
desc(
  "chat",
  "Opens, closes or toggles Forever Chat (messenger), also /fgchat and /click FGChatToggleButton. Off by default, switch it on under Settings > Forever Chat.",
  "Öffnet, schließt oder schaltet Forever Chat (Messenger) um, auch /fgchat und /click FGChatToggleButton. Standardmäßig aus, einschalten unter Einstellungen > Forever Chat."
)
desc(
  "fishing",
  "Opens the fishing page. The words overview, places, journal, stats and contest open that tab, status says in chat whether fishing is possible now and why not. The helper is off by default, switch it on under Settings > Addons.",
  "Öffnet die Angelseite. Mit übersicht, plätze, journal, statistik oder wettbewerb öffnet sich der jeweilige Reiter, status sagt im Chat, ob Angeln jetzt möglich ist und warum nicht. Die Angelhilfe ist standardmäßig aus, einschalten unter Einstellungen > Addons."
)
desc(
  "flighttimer",
  "Shows or hides a 60 s example flight in the flight timer.",
  "Blendet einen Beispielflug (60 s) im Flug-Timer ein oder aus."
)
desc(
  "flightpoints",
  "Shows the nearest flight points with distance in chat, optional number (3-10).",
  "Zeigt die nächsten Flugpunkte mit Entfernung im Chat, optional Anzahl (3-10)."
)
desc(
  "guildmap",
  "Toggles the list of guild members on the map: zone, age, waypoint, whisper, invite.",
  "Schaltet die Liste der Gildenmitglieder auf der Karte um: Zone, Alter, Wegpunkt, Flüstern, Einladen."
)
desc("route", "Opens or closes the route window.", "Öffnet oder schließt das Routenfenster.")
desc(
  "share",
  "Shares a note in chat, without a title an empty dialog opens.",
  "Teilt eine Notiz im Chat, ohne Titel öffnet sich ein leerer Dialog."
)
desc(
  "pagelink",
  "Puts a link to the open page (tab and selection) into the chat box.",
  "Legt einen Link zur offenen Seite (Reiter und Auswahl) ins Chatfeld."
)
desc(
  "opencode",
  "Opens a shared view from its code (FG-...).",
  "Öffnet eine geteilte Ansicht über ihren Code (FG-...)."
)
EN["way.usage"] =
  "Usage: /fg way <x> <y> [title], #map x y [title], zone x, y [title], list, clear, next, prev, here [title], arrow, remove <n>"
DE["way.usage"] =
  "Benutzung: /fg way <x> <y> [Titel], #Karte x y [Titel], Zone x, y [Titel], list, clear, next, prev, here [Titel], arrow, remove <n>"
desc("show", "Opens the main window.", "Öffnet das Hauptfenster.")
desc("hide", "Closes the main window.", "Schließt das Hauptfenster.")
desc(
  "search",
  "Searches everything, without text it jumps to the search box.",
  "Durchsucht alles, ohne Text springt der Cursor ins Suchfeld."
)
desc("scale", "Sets the window scale in percent (70-150).", "Setzt die Fensterskalierung in Prozent (70-150).")
desc("reset", "Resets window position, size and scale.", "Setzt Position, Größe und Skalierung des Fensters zurück.")
desc("diag", "Shows the diagnostic report to copy.", "Zeigt den Diagnosebericht zum Kopieren.")
desc("errors", "Opens the errors page.", "Öffnet die Seite Fehler.")
desc(
  "news",
  "Shows the news window with the highlights of this version.",
  "Zeigt das Neuerungen-Fenster mit den Highlights dieser Version."
)
desc(
  "tour",
  "Starts a tour (default: first steps), else opens the tutorials page.",
  "Startet eine Tour (Standard: Erste Schritte), sonst die Seite Tutorials."
)
desc(
  "setup",
  "Opens the setup wizard from the first step. close/skip closes it without the mouse, diag shows the report.",
  "Öffnet die Einrichtung ab dem ersten Schritt. close/skip schließt sie ohne Maus, diag zeigt den Bericht."
)
desc("note", "Manages notes, without arguments the notes page.", "Verwaltet Notizen, ohne Angabe die Notizseite.")
desc(
  "draw",
  "Opens drawings: new, <name> or window <name>, without arguments the page.",
  "Öffnet Zeichnungen: new, <Name> oder window <Name>, ohne Angabe die Seite."
)
desc(
  "shot",
  "Takes a location screenshot. list opens the page, save writes it with a reload.",
  "Nimmt einen Orts-Screenshot auf. list öffnet die Seite, save speichert per Neuladen."
)
desc("dock", "Shows or hides the compact window.", "Blendet das Kompaktfenster ein oder aus.")
desc("export", "Opens the character export page.", "Öffnet die Seite Charakter und Export.")
desc("import", "Talent editor: import link, load, apply.", "Talent-Editor: Link importieren, laden, anwenden.")
desc("lang", "Sets the language: de, en or auto.", "Stellt die Sprache ein: de, en oder auto.")
desc("help", "Lists the commands in chat.", "Listet die Befehle im Chat.")
desc("chars", "Opens the character overview.", "Öffnet die Charakterübersicht.")
desc("todo", "Add your own todo to the overview.", "Fügt einen eigenen Punkt zur Übersicht hinzu.")
desc("find", "Searches for an item.", "Sucht ein Item.")
desc(
  "inventory",
  "Checks the stock of all characters in the item tooltip, optional item link or ID.",
  "Prüft den Bestand aller Charaktere im Item-Tooltip, optional Item-Link oder ID."
)
desc(
  "gearset",
  "Gear profiles of the gear bar: puts a profile on, or save, saveall, delete, list.",
  "Ausrüstungsprofile der Leiste: legt ein Profil an, auch speichern, alles, loeschen, liste."
)
desc(
  "gearbar",
  "Gear bars: edit mode shows every bar with its name (drag moves it, right click pins it), check lists per slot why the swap list is empty.",
  "Ausrüstungsleisten: Der Bearbeitungsmodus zeigt jede Leiste mit Namen (Ziehen verschiebt, Rechtsklick sperrt), pruefen listet je Platz, warum die Tauschliste leer ist."
)
desc(
  "instrun",
  "Instance progress window: check prints the instance, the zone texts and the detected wing, wing picks a wing by hand (auto returns to detection).",
  "Instanzfortschritt-Fenster: pruefen zeigt Instanz, Zonentexte und erkannten Flügel, wing wählt einen Flügel von Hand (auto kehrt zur Erkennung zurück)."
)
desc("inspect", "Opens the inspect page.", "Öffnet die Seite Betrachten.")
desc("talents", "Opens the talent editor.", "Öffnet den Talent-Editor.")
desc("legacy", "Opens the Legacy planner.", "Öffnet den Vermächtnis-Planer.")
desc("map", "Opens the map, optional place search.", "Öffnet die Karte, optional Ortssuche.")
desc("marker", "Open the map in marker mode.", "Öffnet die Karte im Marker-Modus.")
desc(
  "access",
  "Shows access requirements, optionally for an instance.",
  "Zeigt die Zugangsbedingungen, optional für eine Instanz."
)
desc("lockouts", "Shows the raid lockouts of all characters.", "Zeigt die Raid-Sperren aller Charaktere.")
desc("profession", "Opens the profession route.", "Öffnet die Berufsroute.")
desc(
  "proftrainers",
  "Opens the profession trainers page with positions, optional profession.",
  "Öffnet die Berufslehrer mit Standorten, optional Beruf."
)
desc(
  "vendors",
  "Opens the vendors for the professions with positions, optional profession.",
  "Öffnet die Händler für die Berufe mit Standorten, optional Beruf."
)
desc(
  "gathering",
  "Opens the ores and herbs page with zones for the map, optional item.",
  "Öffnet Erze und Kräuter mit Gebieten für die Karte, optional ein Item."
)
desc(
  "farm",
  "Opens the farm page with the tabs Session and Hunt: the running session and its history, and the search for items and their sources. /fg farm hunt <name, link or id> hunts the best matching item. /fg farm start, pause, resume, stop, reset, show, overview, target and probe run the session, any other text is an item of the ores and herbs page.",
  "Öffnet die Farm-Seite mit den Reitern Sitzung und Jagd: laufende Sitzung samt Verlauf und die Suche nach Gegenständen und ihren Quellen. /fg farm hunt <Name, Link oder ID> jagt den am besten passenden Gegenstand. /fg farm start, pause, resume, stop, reset, show, overview, target und probe steuern die Sitzung, anderer Text ist ein Item der Seite Erze und Kräuter."
)
desc(
  "sparkleeffects",
  "Opens a window for the effect of each kind of gathering spot (style gallery, color, size), optional kind to open on.",
  "Öffnet ein Fenster für den Effekt jeder Art von Sammelstelle (Stilgalerie, Farbe, Größe), optional die Art zum Öffnen."
)
desc("guild", "Opens the guild page.", "Öffnet die Gildenseite.")
desc("social", "Opens the contacts: players you have met.", "Öffnet die Kontakte: Spieler, die du getroffen hast.")
desc("macros", "Opens the macro editor.", "Öffnet den Makroeditor.")
desc(
  "settings",
  "Opens the settings. With a word (a tab, a card or any part of a name) it jumps there or searches the settings.",
  "Öffnet die Einstellungen. Mit einem Wort (Reiter, Karte oder Teil eines Namens) springt er dorthin oder durchsucht die Einstellungen."
)
desc("about", "Shows version, data status, website and license.", "Zeigt Version, Datenstand, Website und Lizenz.")
local AREA_TITLES = {
  general = { "General", "Allgemein" },
  map = { "Map and travel", "Karte und Reise" },
  trainers = { "Trainers and talents", "Lehrer und Talente" },
  instances = { "Instances and raids", "Instanzen und Raids" },
  professions = { "Professions", "Berufe" },
  character = { "Character and overview", "Charakter und Übersicht" },
  guild = { "Guild & Contacts", "Gilde & Kontakte" },
  tools = { "Tools", "Werkzeuge" },
  next = { "Next steps", "Nächste Schritte" },
}
for id, t in pairs(AREA_TITLES) do
  EN["area." .. id] = t[1]
  DE["area." .. id] = t[2]
end
EN["cmdhelp.areas"] = "Help by area, click to type:"
DE["cmdhelp.areas"] = "Hilfe nach Bereich, Klick tippt ein:"
EN["cmdhelp.area"] = "%s, click to type:"
DE["cmdhelp.area"] = "%s, Klick tippt ein:"
EN["cmdhelp.unknownArea"] = 'No area "%s". Areas:'
DE["cmdhelp.unknownArea"] = "Kein Bereich „%s“. Bereiche:"
EN["cmdhelp.more"] = "More:"
DE["cmdhelp.more"] = "Weitere:"
EN["cmdhelp.copyHint"] = "Commands of this area, one per line."
DE["cmdhelp.copyHint"] = "Befehle dieses Bereichs, je einer pro Zeile."
EN["pagecmd.button"] = "Commands"
DE["pagecmd.button"] = "Befehle"
EN["pagecmd.tip"] = "Commands of this area in chat"
DE["pagecmd.tip"] = "Befehle dieses Bereichs im Chat"
EN["cmdhelp.copy"] = "Copy example"
DE["cmdhelp.copy"] = "Beispiel kopieren"
EN["help.section.commands"] = "Commands and key bindings"
DE["help.section.commands"] = "Befehle und Tastenbelegung"
EN["help.commandsIntro"] = "All commands also exist in the menu, Run starts them."
DE["help.commandsIntro"] = "Alle Befehle gibt es auch im Menü, Ausführen startet sie."
EN["help.commandMenu"] = "Menu: %s"
DE["help.commandMenu"] = "Menü: %s"
EN["help.commandRun"] = "Run"
DE["help.commandRun"] = "Ausführen"
EN["help.commandRunTip"] = "Runs this command as if typed in chat."
DE["help.commandRunTip"] = "Führt den Befehl aus, als hättest du ihn im Chat getippt."
EN["help.bindings"] =
  "Key bindings: Esc > Options > Key Bindings > AddOns > Forever Guides, none set by default.\nBindable: window, search, compact window, location screenshot, notes, drawings, talent editor, learn list, map, route window, weapon masters, class trainers, share, farm page, farm session, waypoints, calculator, durability window, experience bar, mouse cursor ring, farm HUD.\nEvery action also has a button in the window."
DE["help.bindings"] =
  "Tastenbelegung: Esc > Optionen > Tastaturbelegung > AddOns > Forever Guides, standardmäßig leer.\nBelegbar: Fenster, Suche, Kompaktfenster, Orts-Screenshot, Notizen, Zeichnungen, Talent-Editor, Lernliste, Karte, Routenfenster, Waffenmeister, Klassenlehrer, Teilen, Farm-Seite, Farm-Sitzung, Wegpunkte, Rechner, Haltbarkeitsfenster, Erfahrungsleiste, Mauszeiger-Ring, Farm-HUD.\nJede Aktion gibt es auch als Knopf im Fenster."
ns.AddLocale("enUS", EN)
ns.AddLocale("deDE", DE)
