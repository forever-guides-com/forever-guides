-- SavedVariables with defaults, schema version and ordered migrations.
-- ForeverGuidesDB is account-wide, ForeverGuidesCharDB per character.
local _, ns = ...
local U = ns.U

local Store = {}
ns.Store = Store

Store.SCHEMA = 9
Store.CHAR_SCHEMA = 1

-- Default settings of one kind of gathering sparkles (the module's amber white, size and height of the first version, the
-- stars of the particle style).
local function sparkleKind(on)
  return {
    on = on,
    style = "auto",
    color = { r = 1, g = 0.93, b = 0.76 },
    size = 75,
    height = -45,
    count = 7,
    spread = 100,
  }
end

Store.defaults = {
  settings = {
    locale = "auto",
    scale = 1,
    fontScale = 1,
    -- Typography (Modules/TypographySettings.lua): factor per font role on top of fontScale,
    -- 0.8 to 1.6 (UI/Theme.lua FONT_ROLES).
    fontScales = { title = 1, h2 = 1, h3 = 1, body = 1, small = 1, micro = 1 },
    -- Main window look (Modules/Appearance.lua): background opacity in percent (0 to 100, the
    -- default is Theme.ALPHA_DEFAULT), color theme id (UI/Theme.lua presets), own accent color as
    -- "#rrggbb" ("" = theme accent). skin: window style id (UI/Skins.lua), "flat" or "forever".
    mainAlpha = 75,
    theme = "default",
    skin = "forever",
    -- The one-time hint about the search and the help button was shown (UI/Page.lua).
    startHintSeen = false,
    -- Spacing of pages and cards: "normal" or "compact" (UI/Theme.lua Theme.DENSITY).
    density = "normal",
    -- Marks that Store.migrateSkin ran (a fresh database starts with it); skinNotice = 1 asks for the
    -- one-time hint about the new default (Core/Init.lua clears it).
    skinDefault = 1,
    accent = "",
    contrast = false,
    colorblind = false,
    reduceMotion = false,
    -- Short text next to the icon of action buttons (W.Action label); off = icons only.
    buttonLabels = true,
    combatHide = false,
    -- Opt-in "Lock in combat" (ns.CombatLocked in Core/Capabilities.lua): off = every window, page and click of
    -- the addon works in combat as it does outside.
    combatLock = false,
    -- Reminder bar after a price scan and at calm moments while data is unsaved (Modules/SaveState.lua), off
    -- by default. saveHintDefault marks that Store.migrateSaveHint ran (a fresh database starts with it).
    saveHint = false,
    saveHintDefault = 1,
    sidebarCollapsed = false,
    -- Account default of the optional sub-addons by manifest id (Core/SubAddons.lua); a character
    -- overrides it in ForeverGuidesCharDB.subaddons. The key must exist so the controls can bind.
    subaddons = { guildmanager = false, chat = false, fishing = false },
    -- settings.nav (navigation layout for all characters, Modules/NavLayoutLogic.lua) has no default on
    -- purpose: an absent key is the default menu.
    -- Accordion state per sidebar group (UI/Sidebar.lua). A group id missing here (a group added later)
    -- counts as closed, like every group but the overview.
    sidebarOpen = {
      main = true,
      world = false,
      character = false,
      social = false,
      learn = false,
      professions = false,
      guides = false,
      inventory = false,
      tools = false,
      system = false,
    },
    -- Marks that Store.migrateNavCollapse ran (a fresh database starts with it); navCollapsePrompt = 1 asks an
    -- existing install once whether to keep its open groups (Modules/NavCollapse.lua).
    navCollapseDefault = 1,
    minimap = { hide = false, angle = 200 },
    trainersView = "list",
    weaponsView = "list",
    instancesSort = "name",
    -- Collapsed faction groups of the instance list (sort by faction): { A = true, H = true, B = true }.
    instancesClosed = {},
    -- Instance list grouped by faction (Alliance, Horde, both).
    instancesGroup = false,
    -- Instance overview (Modules/InstanceCards.lua): "list" or "cards", the sort column ("name", "level", "zone",
    -- "quests"), its reversed order, the level bracket filter ("all", "mine", "10" to "50") and the collapsed
    -- sections { ["20"] = true, raid = true }.
    instancesView = "cards",
    -- Marks that Store.migrateInstancesView ran (a fresh database starts with it).
    instancesViewDefault = 1,
    instancesSortBy = "level",
    instancesSortDesc = false,
    instancesBracket = "all",
    instancesCollapsed = {},
    -- Favorite instances as a set of slugs { ["gnomeregan"] = true } and the pin size of the dungeon map in
    -- percent, 60 to 200 (Modules/InstanceDisplayLogic.lua).
    instanceFavorites = {},
    dungeonPinScale = 100,
    -- Items tab of the instances page: "boss" (accordion by boss) or "all" (one list).
    instancesItemsView = "boss",
    -- Way to the access of an instance (Modules/QuestGraphView.lua): tree zoom in percent, 50 to 100, list instead
    -- of tree, steps of the other faction shown.
    questGraphZoom = 100,
    questGraphList = false,
    questGraphOtherSide = false,
    -- Quests tab of the instances page (Modules/QuestTreeView.lua): the tree instead of the list, the detail next to
    -- the tree.
    questsTree = true,
    -- Zoom of that tree in percent, 80 to 130.
    questsZoom = 100,
    -- Quests tab of the instances page: faction filter "all", "A" or "H". Not set: the faction of the player.
    mapTab = "azeroth",
    -- Map page: places the filters hide are dimmed instead of dropped.
    mapDimFiltered = false,
    -- Map page display: place symbols and names, symbol size in percent, map image mode (true =
    -- every area of the zone map drawn, false = only the areas the player explored).
    mapSymbols = true,
    mapNames = true,
    mapPlayerMarker = true,
    mapSymbolScale = 70,
    mapReveal = true,
    -- Ore and herb spots (Modules/GatheringMap.lua): on the Forever map (forever), on the Blizzard world
    -- map (worldmap) and on the minimap (minimap). The display choice of both maps and the minimap
    -- (Modules/GatheringFilter.lua): the professions (herbs, mining) and the items switched off (hidden,
    -- { [itemId] = true }, an item the data adds later is on). A zone shows all of them unless the player
    -- narrowed it on the page of the items (session choice, ns.GatherSelection). The minimap pins
    -- (Modules/MinimapLayer.lua) have an edge mode ("clamp" pulls spots just beyond the edge onto it, "hide"
    -- drops them), a pin size in px and an opacity in percent. Spots within minimapNear yards (0 = off) are
    -- drawn as a circle (minimapRingSize px, line minimapRingWidth px) instead of the symbol. Spots without an
    -- item (chests and other finds, fishing schools; Modules/GatherObjects.lua) have their own switch on the
    -- Forever map (foreverObjects), a switch per category (treasure, schools) and a list of the kinds switched
    -- off (hiddenKinds, { [kindId] = true }); the Blizzard world map shows them under its main switch (worldmap).
    -- A spot with several possible items (spawn pools) carries a marker (colored arcs and the count, see
    -- Modules/SpotMarker.lua) unless spotMarker is off. minimapStyle sets the look of the pins on the minimap and
    -- the farm HUD: "subtle" (a faint ring in the item color) or "icon" (the item symbol).
    -- The four categories (herbs, mining, treasure, schools) and the world map master (worldmap) start off so a
    -- new map stays clean; the setup row "gathering", the settings and the map filter all switch these same keys.
    gather = {
      forever = true,
      foreverObjects = true,
      worldmap = false,
      minimap = true,
      minimapEdge = "clamp",
      minimapStyle = "subtle",
      minimapSize = 12,
      minimapAlpha = 100,
      minimapNear = 60,
      minimapRingSize = 18,
      minimapRingWidth = 2,
      spotMarker = true,
      herbs = false,
      mining = false,
      hidden = {},
      treasure = false,
      schools = false,
      hiddenKinds = {},
    },
    -- Farm HUD (Modules/FarmHud.lua): the real minimap enlarged over the screen, on demand only (the switch is
    -- not stored). scale = share of the smaller screen side, strata of the HUD, terrain variant (auto, ground,
    -- alpha, none) with its alpha, zoom step while on (-1 keeps it), hiding in combat and in instances, own
    -- compass and gather ring, factor on the pin sizes.
    farmhud = {
      scale = 0.6,
      strata = "BACKGROUND",
      terrain = "auto",
      alpha = 0.3,
      zoom = 0,
      hideInCombat = false,
      hideInInstance = true,
      hideOtherIcons = true,
      blipTips = true,
      compass = true,
      compassSize = 14,
      compassColor = { 1, 1, 1 },
      ring = true,
      ringYards = 20,
      pinScale = 1,
    },
    -- Blizzard world map: draw every area of a zone map as explored (Modules/WorldMapGather.lua).
    worldMapReveal = true,
    shareChannel = "auto",
    -- Hidden: "auto" detects the game client (Core/Client.lua), "forever" or "retail" forces one for tests.
    clientOverride = "auto",
    -- Last whisper target of the share dialog, first name and surname apart.
    shareWhisper = { first = "", surname = "" },
    noteEditor = "normal",
    -- Reopen the note windows that were open at logout (off by default).
    reopenNoteWindows = true,
    -- Feedback routing (Core/Notify.lua): "off" keeps info and success silent, warnings and
    -- errors stay toasts; the chat line for them is opt-in.
    feedback = "off",
    feedbackErrorsInChat = false,
    -- Error catcher (Modules/ErrorCatcher.lua): chained handler, chat line and sound (both opt-in,
    -- errors are listed in the error window), other addons.
    errorCatcher = true,
    errorChat = false,
    errorSound = false,
    errorForeign = true,
    -- Hides Blizzard's Lua error window (scriptErrors CVar) while the catcher is on.
    errorHideBlizzard = true,
    -- Side tab in Blizzard's character window (Modules/BlizzardLinks.lua).
    characterButton = true,
    -- Panels on Blizzard windows (Modules/HostSkin.lua): "auto" follows the window, "light" or
    -- "dark" force the look. Store.migrateHostSkin carries over the old spellbookList choice.
    hostSkin = "auto",
    -- Item level, enchant and gem overlays on the slots of the character and inspect window
    -- (Modules/HostSkin.lua, ItemLevelOverlay.lua): "auto" hides what another add-on draws itself,
    -- "ours" always shows ours, "none" never.
    slotOverlays = "auto",
    -- Hides Blizzard's talking head window, the voice keeps playing (Modules/TalkingHead.lua).
    hideTalkingHead = false,
    -- Other add-ons' minimap buttons in one flyout (Modules/MinimapCollector.lua), the angle of its button, the free
    -- slots on the backpack button (Modules/BagSlots.lua) and the chat line about a newer version (Modules/VersionNotice.lua).
    minimapCollect = false,
    minimapCollectAngle = 160,
    bagFreeSlots = true,
    versionNotice = true,
    -- Window after the first start of a new version; important updates ignore it.
    changelogPopup = true,
    -- Blizzard world map (Modules/WorldMapLinks.lua): button, marker/route bar, own pins, bar state.
    worldMapButton = true,
    worldMapPanel = true,
    worldMapPins = true,
    -- Route planning on the world map (Modules/WorldMapRoute.lua): the pins, lines and the panel, and the panel's open state.
    worldMapRoute = true,
    -- Walking style of the route legs over free points (Modules/WalkPathLogic.lua): "fastest", "balanced", "roads".
    routeWalkStyle = "balanced",
    -- How walked route paths are drawn (Modules/MapRouteStrokeLogic.lua): "line", "dots" or "dash", width and dot spacing in px, opacity 0.3 to 1.
    routeLineStyle = "line",
    routeLineWidth = 3,
    routeDotSpacing = 9,
    routeLineAlpha = 0.9,
    -- The planned walking path as a line on the minimap (Modules/MinimapRoute.lua).
    routeMinimapLine = true,
    -- Plain right click on the map opens "set waypoint here"; off means Alt + right click only.
    worldMapRightClick = false,
    worldMapPanelOpen = false,
    worldMapPanelTab = "markers",
    -- Instance entrance markers (Modules/MapMarkerLogic.lua): on the Blizzard world map, on the add-on map,
    -- and which types show.
    mapMarkersWorld = true,
    mapMarkersAddonMap = true,
    mapMarkerDungeons = true,
    mapMarkerRaids = true,
    -- Flight points (Modules/WorldMapFlightPins.lua, Modules/MapPage.lua): icons on the Blizzard world map,
    -- dimming of undiscovered ones on the add-on map.
    mapFlightWorld = true,
    mapFlightAddonMap = true,
    -- Rare enemies (Modules/WorldMapRarePins.lua, MinimapRareSource.lua, RareDetect.lua): pins on the world map
    -- and the minimap, and the alert with its sound when one is found: the find window (RareFound.lua, position in
    -- frames.rareFound once moved), the big line in the screen center and the line in chat.
    -- rares is the main switch of all of it and starts off: the scanner runs only once the player turns it on
    -- (settings or setup), the other switches choose the parts. rareMapShow off keeps the scanner and its alert
    -- and takes the pins off both maps: the mode "only the alert" of RareLogic.Mode.
    rares = false,
    rareMapShow = true,
    rareMapPins = true,
    rareMinimapPins = true,
    rareAlert = true,
    rareSound = true,
    rareWindow = true,
    -- Instance progress window (Modules/InstanceRunWindow.lua): shown inside dungeons, raids and solo, position
    -- locked, scale in percent (70 to 150), the rare section. The position is saved per character. Off until the
    -- player decides (first-instance question, settings card, news button); instRunDecided records that decision.
    instRunWindow = false,
    instRunDecided = false,
    instRunRaids = true,
    instRunSolo = true,
    instRunLocked = false,
    instRunScale = 100,
    instRunRares = true,
    -- Gold line of the window: "looted" (only the gold taken in) or "total" (plus the vendor value of the looted
    -- items of the qualities switched on). instRunAskReset: the question on re-entering a run with progress.
    instRunGoldMode = "looted",
    instRunValueGray = true,
    instRunValueWhite = true,
    instRunValueGreen = false,
    instRunValueBlue = false,
    instRunAskReset = true,
    -- Farm session (Modules/FarmSession.lua): the window, the value that counts ("auto" = auction price, else vendor;
    -- "vendor"; "ah") and the item qualities that count (0 gray to 4 epic), idle time leaving the session clock.
    farmWindow = false,
    farmLocked = false,
    farmScale = 100,
    farmValueMode = "auto",
    farmValueGray = true,
    farmValueWhite = true,
    farmValueGreen = true,
    farmValueBlue = true,
    farmValuePurple = true,
    farmIdlePause = true,
    -- Spawn areas of the hunted item and of "Show on map" on the world map (Modules/FarmAreas.lua).
    farmAreas = true,
    -- The hunt (Modules/FarmHunt.lua): a waypoint to the nearest farm spot, a chat line for every find of the
    -- hunted item and for the goal, and ending the hunt when the goal is reached.
    huntWaypoint = true,
    huntNotify = true,
    huntAutoStop = false,
    rareCenterText = true,
    rareChat = true,
    -- Zone transition arrows (Modules/WorldMapZoneArrows.lua, Modules/MapZoneArrows.lua): on the maps, the
    -- estimated ones too (dashed, only between zones a path joins), and the recording of the crossings the
    -- player walks (Modules/ZoneCrossingRecorder.lua, kept on this computer, nothing is sent) with a short
    -- message for every new one.
    mapZoneArrowsWorld = true,
    mapZoneArrowsAddonMap = true,
    mapZoneArrowsGuess = true,
    zoneCrossRecord = true,
    zoneCrossNotify = true,
    -- Level range in the middle of every zone on the continent maps of Blizzard's window (Modules/WorldMapZoneLevels.lua);
    -- the range under the zone name while hovering is always shown.
    mapZoneLevels = false,
    -- List of the nearest flight points (Modules/FlightPointList.lua): length 3 to 10, only discovered points.
    flightListCount = 5,
    flightListOnlyKnown = false,
    -- Dungeon map in Blizzard's world map while inside a dungeon (Modules/DungeonWorldMap.lua).
    dungeonWorldMap = true,
    -- Ask when entering an instance with saved boss progress whether a new run begins (Modules/BossReset.lua).
    -- Off by default: the question on entering is opt-in, the manual reset on the boss tab stays.
    bossResetPrompt = false,
    -- Item level on items (Modules/ItemLevelOverlay.lua): corner TOPRIGHT, BOTTOMRIGHT or TOPLEFT,
    -- lowest quality shown (1 = common), font size 9 to 16.
    itemLevel = true,
    itemLevelCharacter = true,
    itemLevelBags = true,
    itemLevelInspect = true,
    itemLevelCorner = "TOPRIGHT",
    itemLevelMinQuality = 1,
    itemLevelSize = 12,
    -- Enchants and gems next to the slots (Modules/ItemEnchantOverlay.lua): missing-enchant note,
    -- gem icons, text size 9 to 14, slot ids where a missing enchant is flagged (ItemInfo.ENCHANT_SLOTS).
    enchantOverlay = true,
    enchantMissing = true,
    enchantGems = true,
    enchantInspect = true,
    enchantSize = 10,
    enchantSlots = "5,8,9,10,15,16,17,18",
    -- Short view of the gear totals next to the inspect window (Modules/InspectPage.lua).
    inspectPanel = true,
    -- Flight time at the flight master (Modules/FlightLabels.lua): label at the destinations, tooltip line.
    flightLabels = true,
    flightTooltip = true,
    flightFontSize = 10,
    -- Flight timer window (Modules/FlightTimer.lua): on, then its look: destination title, background,
    -- progress bar, "approx." for estimated times, locked position, font size, scale, bar height and color.
    flightTimer = true,
    flightTimerWindow = {
      title = false,
      background = false,
      bar = true,
      approx = false,
      locked = false,
      fontSize = 28,
      scale = 1,
      barHeight = 8,
      barColor = "c9a670",
    },
    -- Sleeping bag display (Modules/SleepBag.lua): on, message when the run ends, locked position.
    sleepBag = false,
    sleepBagMessage = true,
    sleepBagLocked = false,
    -- Skill order at the game's talent window (Modules/TalentFrameOrder.lua): numbers on the talents, side panel.
    talentFrameNumbers = false,
    talentFramePanel = true,
    -- Tooltips (Modules/TooltipTweaks.lua): lines for item level, vendor price, disenchant yield (Modules/DisenchantTooltip.lua), ids, the target and class color
    -- of units, guild rank, tooltip at the cursor, no unit tooltips in combat, scale in percent.
    tipItemLevel = true,
    tipSellPrice = true,
    disenchantTip = true,
    -- Disenchant tab of the auction house panel (Modules/AuctionDisenchant.lua).
    disenchantScan = true,
    tipItemId = false,
    tipSpellId = false,
    tipUnitTarget = true,
    tipClassColor = true,
    tipGuildRank = true,
    tipCursor = false,
    tipHideCombat = false,
    tipScale = 100,
    -- Unit frames (Modules/UnitFrameTweaks.lua): class colored health bars, class icons as portraits, scale in
    -- percent of the player, target and party frames.
    ufClassBars = false,
    ufClassIcons = false,
    ufScalePlayer = 100,
    ufScaleTarget = 100,
    ufScaleParty = 100,
    -- Cast bars (Modules/CastBarTweaks.lua): time and spell icon on the bars, larger target cast bar.
    castTimer = true,
    castIcon = true,
    castTargetBig = false,
    -- Experience bar (Modules/XpBarWindow.lua): window shown and pinned, chosen layout, saved layouts
    -- (seeded from the presets on first use), opacity, then the tracker options (Modules/XpTracker.lua).
    xpBar = {
      shown = false,
      pinned = false,
      layoutId = "classic",
      layouts = {},
      alpha = 1,
      autoPause = false,
      -- Time without input (movement, combat, casting, windows) that pauses the session; 30 to 600 seconds.
      idlePause = true,
      idleAfter = 120,
      -- A session is the time since the last login: a new login after a break starts a new one.
      sessionResetOnLogin = true,
      -- Number of the last settings migration (Store.migrateXpSession); a fresh database starts at the latest.
      migrated = 1,
      chatLevelUp = false,
      -- Where the level-up line goes once chatLevelUp is on: own chat window, group (party, raid or
      -- instance group), guild, say.
      chat = { self = true, group = false, guild = false, say = false },
      hideInCombat = false,
      showAtMax = false,
    },
    -- Mouse cursor ring (Modules/Cursor.lua): the switch (off by default, then nothing runs), the frame layer,
    -- the mouselook mode (hide, keep, center), `load` (when the ring is active, Modules/LoadLogic.lua, absent
    -- for always), the chosen layout and the saved layouts (seeded from the presets on first use), all account
    -- wide (a character may override the layout and the switch in ForeverGuidesCharDB.cursorRing). The five yes/no keys
    -- of the first version are carried into `load` by Cursor.Apply.
    cursorRing = {
      enabled = false,
      strata = "FULLSCREEN",
      mouselook = "hide",
      layoutId = "standard",
      layouts = {},
    },
    -- Free areas (Modules/AreaWindow.lua): items = { [id] = { name, layoutId, load, startShown } } (load: when the
    -- area is active, Modules/LoadLogic.lua, absent for always; the six yes/no keys of the first version are
    -- carried into it by AreaLogic.MigrateLoad; startShown: optional start value of "shown" for a character
    -- without an entry) and the layout each one shows, layouts = { [layoutId] = canvas layout }
    -- (Modules/AreaLayouts.lua), account wide, one layout per window and both carry one name. model marks data
    -- that went through the migration to that model. Where an area sits, whether it shows and whether it is
    -- locked is per character, in ForeverGuidesCharDB.areas. newCharShown: whether a window shows on a
    -- character that has no entry for it yet (Modules/CharScopeLogic.lua).
    areas = { items = {}, layouts = {}, newCharShown = true },
    -- Gathering sparkles (Modules/GatherSparkles.lua): on, ore, herbs, quest objects, quest item glitter
    -- (graphics settings), locked nodes shown without the profession, icons of the game over objects,
    -- flash when a node comes into gathering reach (reachFlash),
    -- style (auto, original and the keys of Logic.STYLE_CATALOG), gap of the effect below the plate center (offsetY, plate
    -- units, -200 to 0), size of the effect textures in percent (size, 30 to 150), range of the soft target
    -- in yards (range, 10 to 60, "max" = 60), the original console
    -- variable values kept while the module changes them (saved), the notice after the update shown
    -- (noticed), the measured detection range as counters only
    -- (measure = { n, min, max, sum, last, at }, empty until measured) and its chat line (measureChat).
    -- model: number of the settings model (Logic.MODEL_VERSION). kinds = { [herbs, ore, chests, quests, others,
    -- bobber, skinning] = { on, style, color = { r, g, b }, size, height, count, spread } } is the source of truth for
    -- what sparkles and how (Modules/GatherSparklesModel.lua): size in percent, height like offsetY, count the
    -- number of sprites, spread the spread in percent. general = { brightness (0 to 100), reachLook, combatHide,
    -- instanceHide, myProfessionsOnly, rareGlow, sound, gatherDim, finish }. reachFlash, lockedNodes (gray too hard) and
    -- gameIcons stay flat, they are the source of those options. The flat keys ore, herbs, quest, style, offsetY and
    -- size are carried into kinds by Store.migrateSparkles and by the module while a control writes them, and stay
    -- readable for older versions.
    sparkles = {
      model = 2,
      kinds = {
        herbs = sparkleKind(true),
        ore = sparkleKind(true),
        chests = sparkleKind(true),
        quests = sparkleKind(false),
        others = sparkleKind(false),
        bobber = sparkleKind(false),
        skinning = sparkleKind(false),
      },
      general = {
        brightness = 100,
        reachLook = true,
        combatHide = true,
        instanceHide = false,
        myProfessionsOnly = false,
        rareGlow = false,
        sound = false,
        gatherDim = true,
        finish = "fade",
      },
      enabled = true,
      ore = true,
      herbs = true,
      quest = false,
      questItems = true,
      lockedNodes = false,
      gameIcons = true,
      reachFlash = true,
      style = "auto",
      offsetY = -45,
      size = 75,
      range = 30,
      saved = {},
      noticed = false,
      measure = {},
      measureChat = false,
    },
    -- Loot capture (Modules/LootCapture.lua): on, also outside instances, lowest quality (2 = uncommon).
    lootEnabled = true,
    lootOutside = false,
    lootMinQuality = 2,
    -- Faster looting (Modules/FastLoot.lua): takes every slot at once while auto loot applies.
    fastLoot = false,
    -- Inventory of all characters in item tooltips (Modules/Inventory.lua, InventoryTooltip.lua): on, record the bank,
    -- record the mailbox, count the guild bank (record it while its window is open, show it as a row),
    -- own faction only, current character first, class colors.
    inventoryTooltip = true,
    inventoryBank = true,
    inventoryMail = true,
    inventoryGuildBank = true,
    inventoryFaction = false,
    inventoryCurrentFirst = true,
    inventoryColors = true,
    -- Auction house prices (Modules/PriceDb.lua): record them, age in days after which a price counts as old.
    -- showOther: item tooltips also list the prices of the other auction houses (neutral houses, other faction).
    -- craftTip: pattern items (plans, patterns, recipes, formulas) show crafting cost and profit.
    -- scanMode: "summary" (lowest price per item, no request limit) or "full" (low, median, high, every 15 min).
    priceDb = { enabled = true, maxAgeDays = 14, showOther = false, craftTip = true, scanMode = "summary" },
    -- Sell helper at the merchant (Modules/SellHelper.lua): gray items, white, green, blue and epic gear
    -- below an item level (0 = rule off) or every item of a quality (switches, off), bind filter (all,
    -- unbound, bound), keep consumables, crafting reagents and upgrades, protected item ids (comma
    -- list; the profession tools are appended once, sellProtectSeeded), game's own junk sale for the
    -- gray rule, sell on opening the merchant (off), take over the game's "sell all junk" button of the
    -- merchant window (on).
    sellGray = true,
    sellWhiteBelow = 0,
    sellWhiteAll = false,
    sellGreenBelow = 0,
    sellGreenAll = false,
    sellBlueBelow = 0,
    sellBlueAll = false,
    sellEpicBelow = 0,
    sellEpicAll = false,
    sellBind = "all",
    sellKeepConsumables = true,
    sellKeepReagents = true,
    sellKeepUpgrades = true,
    sellProtect = "",
    sellProtectSeeded = false,
    sellNative = true,
    sellAuto = false,
    sellBlizzButton = true,
    -- Plain click at the junk button: "quick" sells at once, "select" opens the selection (the swap key of Core/Keys.lua swaps).
    sellClickMode = "quick",
    -- Key combinations of the mouse actions { [action id] = "ctrl" ... } (Core/Keys.lua). Only changed
    -- ones are stored, a missing entry means the default of the action.
    modKeys = {},
    sellConfirmRare = true,
    -- Automatic helpers (Modules/AutoGuard.lua and Auto*.lua, HideErrors.lua), every one off until switched
    -- on. autoKey (shift, alt, ctrl) holds them back, autoChat prints what they do. Per helper: delays,
    -- who counts as trusted, quest kinds and exception lists (comma lists of quest ids and NPC ids).
    autoKey = "shift",
    autoChat = false,
    autoRepair = false,
    autoRepairGuild = false,
    autoSummon = false,
    autoSummonDelay = 10,
    autoSummonTrusted = true,
    autoResurrect = false,
    autoResurrectNoCombat = true,
    autoQuest = false,
    autoQuestNormal = true,
    autoQuestDaily = true,
    autoQuestWeekly = true,
    autoQuestItems = false,
    autoQuestNeedKey = false,
    autoQuestNotice = true,
    -- One chat line when a quest of the log turns ready to hand in (Modules/QuestReady.lua).
    questReadyNotice = false,
    -- Same event as one line with the quest link to the group chat.
    questReadyGroup = false,
    -- Objective counts going up (3/10) as group lines, coalesced per objective.
    questProgressGroup = false,
    -- "Forever Guides: " in front of those group lines, and the icon before it ("logo", "rt1".."rt8", "none").
    questChatPrefix = true,
    questChatIcon = "logo",
    autoQuestIgnoreQuests = "",
    autoQuestIgnoreNpcs = "",
    autoSocial = false,
    autoSocialDuel = true,
    -- Accept group invites per group, independent of autoSocial (Modules/AutoSocial.lua). The old
    -- single switch autoSocialAccept is carried over by Store.migrateSocialAccept.
    autoSocialAcceptFriends = false,
    autoSocialAcceptGuild = false,
    autoSocialAcceptContacts = false,
    autoSocialDecline = false,
    -- Thanks for buffs of other players (Modules/Thanks.lua): mode emote, whisper or say, own text with
    -- {name} and {spell} (empty = language default), minutes of pause per caster, filters.
    thanks = false,
    thanksMode = "emote",
    thanksText = "",
    thanksCooldown = 5,
    thanksNoInstance = false,
    thanksStrangersOnly = false,
    -- Confirms the dungeon finder role check and the group role poll (Modules/AutoRoleCheck.lua).
    autoRoleCheck = false,
    autoRelease = false,
    autoReleaseDelay = 1000,
    hideErrors = false,
    hideErrorsKeep = true,
    -- Look of the waypoint arrow window (Modules/WaypointArrow.lua): title bar and background.
    waypointWindowTitle = false,
    waypointWindowBackground = false,
    -- Move Blizzard windows and remember their position (Modules/FrameTweaks.lua),
    -- saved positions by frame name { p, r, rp, x, y } (Modules/FrameTweaksLogic.lua).
    frameTweaks = true,
    frames = {},
    -- Bar below the windows with opacity, zoom and resize grip (Modules/FrameTweaksBar.lua): on,
    -- windows without it { [name] = false }, zoom of the world map (moving, opacity and bar always work).
    -- The opacity of a window's background is frames[name].alpha (Modules/FrameTweaksAlpha.lua).
    -- frameBarMode (grip, bar, off) has no default on purpose: unset means grip, unless the old switch
    -- frameBar is false (then off), see FrameTweaksLogic.BarMode.
    frameBar = true,
    frameBars = {},
    frameMapZoom = true,
    -- Settings page "Windows" (Modules/FrameTweaksPage.lua): windows left out of single features
    -- { [name] = { move, zoom, alpha = true } }, windows the player ignores or added by hand
    -- { [name] = true }, steps and limits of zoom and opacity in percent, bar position (outside or
    -- inside the window), bar dimmed without the mouse, keep windows on screen, opacity mode (background
    -- or window; frames[name].alphaMode overrides it per window).
    frameOff = {},
    frameIgnore = {},
    frameAdd = {},
    frameZoomStep = 5,
    frameAlphaStep = 5,
    frameAlphaMode = "background",
    frameZoomMin = 50,
    frameZoomMax = 200,
    frameAlphaMin = 0,
    frameBarPos = "outside",
    frameBarHover = true,
    frameClamp = true,
    -- Whisper invites (Modules/Invites.lua), group and guild each: on, keywords (comma list), who may
    -- ask (everyone, friends, guild, communities, own, list), lowest level (0 = any), reply whisper
    -- on/text (empty = default text), chat line. Shared: allow/block name lists, skip while AFK or DND.
    -- Everything stays off until the player sets a keyword.
    inviteGroup = false,
    inviteGroupWords = "",
    inviteGroupMode = "friends",
    inviteGroupMinLevel = 0,
    inviteGroupReplyOn = false,
    inviteGroupReply = "",
    inviteGroupNotify = true,
    inviteGuild = false,
    inviteGuildWords = "",
    inviteGuildMode = "friends",
    inviteGuildMinLevel = 0,
    inviteGuildReplyOn = false,
    inviteGuildReply = "",
    inviteGuildNotify = true,
    -- Forever client: open the box with the /ginvite command at every guild request (Modules/Invites.lua).
    inviteGuildCopyBox = false,
    inviteAllow = "",
    inviteBlock = "",
    inviteSkipAway = false,
    -- Seconds a sender is ignored after a request (0 = off) and the requests per minute over all senders
    -- (0 = unlimited), Modules/InviteLogic.lua.
    inviteSenderCooldown = 60,
    inviteGlobalLimit = 0,
    -- Look of the guild request (Modules/InvitePrompt.lua): "window" or "bar".
    inviteBarStyle = "window",
    -- Key that confirms the first open guild request, "" is off (Modules/InviteKey.lua).
    inviteConfirmKey = "",
    -- Recently seen players (Modules/SeenPlayers.lua): keep the list, include players you target.
    seenSave = true,
    seenTargets = false,
    -- Known contacts that show up as a visible unit get their last sighting and values refreshed
    -- (Modules/NearbyContacts.lua). Passive, no server queries; needs the game's friendly name plates.
    nearbyDetect = true,
    -- Item level of group members through the inspect function (Modules/GroupInspect.lua) and the
    -- data exchange with other users of the add-on (Modules/PeerComm.lua): sending is opt-in.
    groupInspect = true,
    -- Not written any more (the consent lives in Core/Consent.lua); Consent.Migrate reads them once and
    -- old backups stay readable.
    peerShare = false,
    peerShareGuild = true,
    -- Guild map (Modules/GuildMapComm.lua): hide the own position (sends one end message and then nothing),
    -- and its accuracy: "exact", "grid" (5 percent of the map) or "zone" (no coordinates).
    guildMapInvisible = false,
    guildMapAccuracy = "exact",
    -- Guild map display (Modules/WorldMapGuildLogic.lua reads them clamped, the minimap source reads the same):
    -- show on the world map and the minimap, symbol size in percent (50 to 200) per map, class color, rank
    -- marks, level and name labels, grouping of members that lie close together, level range, rank filter
    -- (-1 all, else the lowest rank index that still shows, 0 is the guild master) and "online" per guild list.
    guildMapShowWorld = true,
    guildMapShowMini = true,
    guildMapWorldSize = 100,
    guildMapMiniSize = 100,
    guildMapShowClass = true,
    guildMapShowRank = false,
    guildMapShowLevel = false,
    guildMapShowName = false,
    guildMapGroup = true,
    guildMapMinLevel = 1,
    guildMapMaxLevel = 100,
    guildMapRankFilter = -1,
    guildMapOnlineOnly = true,
    -- Hide the dots of members and friends while inside a dungeon, raid or battleground, and show a badge on the
    -- zone of friends online that do not share their position.
    guildMapHideInstances = false,
    guildMapFriendZones = true,
    -- Sender wish of the presence mark (Modules/Presence.lua): badge in chat only, none on nameplates.
    -- The mark itself is the consent presenceMark, this key only sets a flag inside it.
    presenceChatOnly = false,
    -- Chat badge (Modules/ChatBadge.lua): show the logo of recognized players before their name in chat. On by
    -- default, yet nothing shows (and nothing is read) until the player turns on the receive consent of
    -- presenceMark (Consent has the final say), so a hidden second switch never keeps a logo away. Style
    -- icon/text/both, height in pixels (0 = font size of the window, else 10 to 24), chat groups with a badge,
    -- the own logo in chat, and "use it although another chat add-on is loaded".
    chatBadge = true,
    chatBadgeStyle = "icon",
    chatBadgeSize = 0,
    chatBadgeChannels = {
      guild = true,
      party = true,
      raid = true,
      instance = true,
      whisper = false,
      say = true,
      channel = true,
    },
    chatBadgeSelf = false,
    chatBadgeOtherAddons = false,
    -- Clickable web addresses in chat (Modules/ChatUrl.lua): display only, on by default.
    chatUrl = true,
    -- Sounds and alerts (Modules/Alerts.lua): master switch, sound channel ("Master" or "SFX", the add-on never
    -- changes a CVar) and per alert type only the fields that differ from the type default (Modules/AlertsLogic.lua).
    alerts = { master = true, channel = "Master", types = {} },
    -- Chat name (Modules/ChatName.lua): the own name in front of the own chat messages, everything off by default.
    -- This is the profile of the account; a character that deviates keeps a full copy in ForeverGuidesCharDB.chatName
    -- (absent = follows the account). Shape and repair: Modules/ChatNameProfile.lua, which must list the same
    -- defaults (tests/test_chatnameprofile.lua checks it). Style round, square, angle or none (no brackets), match off, starts, contains
    -- or ends, channels = one switch per chat group, custom = comma list of channel names, recent = earlier names.
    chatName = {
      v = 1,
      enabled = false,
      name = "",
      style = "round",
      classColor = false,
      hideSame = true,
      match = "off",
      channels = {
        guild = false,
        party = false,
        dungeon = false,
        raid = false,
        battleground = false,
        arena = false,
        world = false,
        community = false,
      },
      custom = "",
      recent = {},
    },
    -- Guild and community logos (Modules/CrestMark.lua), the consent is crestMark: how many logos follow the add-on
    -- logo in a chat line (0 to 8), show the own guild logo to others, and the ids of the own communities.
    chatCrestCount = 3,
    crestGuild = false,
    crestCommunities = {},
    -- Local recognition (Modules/CrestLocal.lua), off by default: guild and community logos also for players without
    -- the add-on, from the guild roster, the communities and the guild last seen on a player. Reads only.
    crestLocal = false,
    -- Plate badge (Modules/PlateBadge.lua), off by default: the logo at the nameplate of recognized players (needs
    -- the receive consent of presenceMark), pixel size 8 to 32, side of the name "left" or "right", and the own
    -- logo at the own plate.
    plateBadge = false,
    plateBadgeSize = 16,
    plateBadgeSide = "center",
    plateBadgeSelf = false,
    -- Which pictures the plate row holds: the add-on logo, the guild symbol and the community symbols (as in the
    -- chat, they need the logos of the group and guild or the local recognition), and the values of the two plate
    -- settings of the game from before "names only" was switched on (empty while nothing was changed).
    plateShowLogo = true,
    plateCrestGuild = true,
    plateCrestCommunity = true,
    plateNamesSaved = {},
    -- Hidden columns of the guild page per tab, id = false hides it (Modules/GuildPage.lua).
    guildCols = { guild = {}, social = {} },
    -- Durability window (Modules/DurabilityView.lua): percent limits of the colors (below yellow
    -- "fair", below orange "low", below red "critical"), show the window only while a part is below
    -- durabilityOnlyBelowPct, one chat line when a part falls below durabilityWarnPct. Both off by
    -- default. Position and open state are in frames.durabilityWindow.
    durabilityYellow = 50,
    durabilityOrange = 25,
    durabilityRed = 10,
    durabilityOnlyBelow = false,
    durabilityOnlyBelowPct = 50,
    durabilityWarn = false,
    durabilityWarnPct = 25,
    -- Gear bars (Modules/GearBar.lua, GearBarLogic.lua): worn items on bars with a flyout of fitting items. Off by
    -- default. `bars` (ordered list of { id, name, slots, vertical, scale, size, locked, show, alphaCombat,
    -- alphaIdle, open, dir, cols }) has no default on purpose (a list would be refilled index by index): absent means
    -- one bar with the two trinkets. The same goes for rotationPrio ({ [slot] = { itemId, ... } }) and rotationItems
    -- ({ [itemId] = { keep, delay } }); in `bars` the item choice `pick` ({ [slot] = { mode, only = { [itemId] = true }, hide } }) is such a list as well. The position is per character and bar in ForeverGuidesCharDB.gearBars[id]. A bar is "global" (no scope stored: every character, switched off per character in ForeverGuidesCharDB.gearBarsOff[id]) or scope = "char" with owner = "Name-Realm" (only that character).
    gearBar = {
      enabled = false,
      combatWeaponSwap = true,
      rotation = false,
      rotationRings = false,
      rotationMin = 30,
      mountSwap = false,
      mountSlot = 14,
      mountNoInstance = true,
      mountNoPvp = true,
      mountNoTarget = true,
      showProfessionItems = false,
      showFishingPoles = true,
      gatherGear = false,
      gatherHerbs = true,
      gatherMining = true,
      gatherSkinning = true,
      craftGear = false,
      argentSwap = false,
      argentSlot = 13,
      alertSoon = false,
      alertSoonSeconds = 10,
      alertChat = true,
      alertCenter = false,
      alertSound = false,
      alertFlash = true,
      setSwitchSpec = true,
      specSwitchSet = true,
    },
    -- Instance reset (Modules/InstanceReset.lua): one group chat line with the names after the player reset
    -- instances. Only in groups, off by default (opt-in: the line is written in the player's name).
    instanceResetAnnounce = false,
    -- Message planner (Modules/MessagePlan.lua): false switches the timer and the reminders off, the messages stay.
    messagePlanner = true,
    -- Filter panel and side tab at the group finder (Modules/LfgBrowseFilter.lua, BlizzardLinks.lua).
    lfgPanel = true,
    -- The panel appears by itself when the group finder opens, on any of its tabs (Modules/LfgFilterPanel.lua).
    lfgPanelAuto = true,
    -- The panel sits flush at the window and Blizzard's side tabs move to its right edge (Modules/LfgPanelDock.lua).
    lfgPanelDock = true,
    -- Chat and whisper history (Modules/ChatHistoryLimits.lua owns the limits and clamps this block
    -- in Store.cleanChat; the defaults here must equal ChatHistoryLimits.Defaults). Switches, size
    -- limits, chat types stored, whisper mode and the names never stored; restoreLines is a number or "window".
    -- enabled is the opt-in master switch: off by default, nothing is recorded or restored while it is off.
    chat = {
      enabled = false,
      clearOnLogout = false,
      totalWindowLines = 5000,
      totalWhisperLines = 20000,
      maxBytes = 4194304,
      maxChars = 512,
      windowsEnabled = true,
      windowLines = 250,
      windowDays = 30,
      windowTypes = {
        say = true,
        yell = true,
        party = true,
        raid = true,
        guild = true,
        officer = true,
        channel = true,
        emote = true,
        system = false,
      },
      whispersEnabled = true,
      contactLines = 250,
      whisperDays = 90,
      whisperNever = {},
      whisperRestore = 50,
      whisperMode = "tab",
      autoClose = false,
      autoCloseMinutes = 15,
      inputEnabled = true,
      inputLines = 250,
      inputPersist = true,
      inputSlash = false,
      inputTarget = true,
      inputSwitch = true,
      inputPlain = true,
      restoreEnabled = true,
      restoreLines = "window",
      restoreMarker = true,
    },
  },
  frames = {
    main = { point = "CENTER", rel = "CENTER", x = 0, y = 0, w = 960, h = 620 },
    dock = { point = "CENTER", rel = "CENTER", x = 0, y = -220, shown = false },
    toast = { point = "TOPRIGHT", rel = "TOPRIGHT", x = -20, y = -120 },
  },
  tutorials = { v = 1, autoOffer = true, seen = {} },
  -- Pages whose help strip the player collapsed (UI/Page.lua, ns.AddIntro): pageId = true.
  helpStrip = { hidden = {} },
  -- Setup wizard (Modules/SetupWizardLogic.lua): fresh = installed with an empty SavedVariables
  -- file, noticeVersion = addon version that already showed the "new setup" hint.
  setup = {
    fresh = false,
    done = false,
    skipped = false,
    version = 0,
    seenSteps = {},
    baselined = false,
    noticeVersion = "",
  },
  favorites = {},
  -- Recent searches of the search page, newest first, at most 8 (Modules/SearchLogic.lua S.CleanRecent).
  searchRecent = {},
  -- lastOpened: id of the note shown first on the Notes page (Modules/Notes.lua).
  notes = { v = 1, items = {}, trash = {}, ui = {}, lastOpened = "" },
  -- Macro library (Modules/MacroLibrary.lua): entries, next id, small settings of the page, last
  -- versions of overwritten macros.
  macros = { v = 2, library = {}, nextId = 1, ui = {}, backups = {} },
  -- Own talent builds { class, spec, name, code, level, created, updated } by id, account wide
  -- (Modules/TalentBuilds.lua, docs/SKILLUNGEN-FORMAT.md); dv = talent data version of the last check.
  talentBuilds = { v = 1, nextId = 1, dv = "", items = {} },
  -- Same for the Drawings page (Modules/Drawings.lua).
  drawings = { lastOpened = "" },
  -- Filter panel of the group finder (Modules/LfgBrowseFilterLogic.lua): own schema number in v, repaired on
  -- read (LfgBrowseFilterLogic.Clean). A missing entry of a checkbox group counts as on, classes keep only the
  -- ones switched off; levelMin, levelMax and maxAge 0 = off. show = kind of listing ("all", "groups" or "players"; older
  -- files hold a table of two switches, read as such). Groups without a free slot are always hidden, so there is
  -- no switch for it. categoryID 0 = the dungeon category, activities = set of chosen activity ids (empty counts as
  -- all of the category: shown checked and searched), noActivities = the player chose none (only true with an empty
  -- activities set), width 0 = automatic panel width. seek = roles the player searches as (set, true = chosen,
  -- kept in step with the game's role choice; all false is a valid choice), matchRoles = show only groups with a free slot for them, languages =
  -- set of extra search languages (client codes; the own language is always searched and not stored). An older
  -- roles table (the removed role filter) is dropped on read. show is the mode: "players" (looking for
  -- players), "groups" (looking for a group) or "all"; want = roles wanted in a player (set, true = chosen),
  -- classes = classes switched off (false); panelOpen ("open" | "closed", absent until the player toggled the
  -- side strip by hand) is account-wide.
  lfgFilter = {
    v = 1,
    open = false,
    seek = { tank = false, healer = false, damage = false },
    matchRoles = false,
    want = { tank = false, healer = false, damage = false },
    languages = {},
    classes = {},
    sizes = { [1] = true, [2] = true, [3] = true, [4] = true, [5] = true },
    levelMin = 0,
    levelMax = 0,
    playstyles = { [1] = true, [2] = true, [3] = true, [4] = true },
    text = "",
    maxAge = 0,
    show = "all",
    categoryID = 0,
    activities = {},
    noActivities = false,
    width = 0,
  },
  -- Guild craft directory (Modules/CraftDirectoryLogic.lua, function crafting, receiving side): what other
  -- guild members shared, one store per guild, repaired on first read (CraftDirectoryLogic.Clean). Never
  -- holds anything of the own character; empty while receiving is off.
  guildSync = { v = 1, guilds = {} },
  -- Named Legacy plans { name, ranks = { [perkKey] = rank }, updated } of the Legacy planner
  -- (Modules/LegacyPlan.lua), validated on read; the plan of a character is in the character table below.
  legacy = { v = 1, plans = {} },
  shots = {},
  shotMeta = { seq = 0, last = "", plates = true },
  -- Waypoints (Modules/Waypoints.lua): own schema number in v, validated on first read.
  waypoints = {
    v = 2,
    list = {},
    settings = {
      arrow = true,
      arrivalRadius = 10,
      autoClear = true,
      -- The last target stays on arrival (no toast, no removal) until the player clears it.
      keepOnArrival = false,
      nativeMarker = true,
      -- Screen navigation (Modules/WaypointNav.lua): on for new installs (saves keep their value); navCvarBefore is the
      -- showInGameNavigation value to restore ("" = we changed nothing).
      screenNav = true,
      navCvarBefore = "",
      -- Light beam above the marker and the marker size (factor).
      navBeam = true,
      -- Marker in the world at all, and what happens close to the target ("keep", "marker", "native").
      navMarker = true,
      navNear = "keep",
      navNearDistance = 30,
      -- Our marker also replaces the client marker of the super-tracked quest.
      navReplaceQuest = true,
      navSize = 1,
      -- Beam height: 0 = up to the top of the screen, else a fixed height.
      navBeamHeight = 0,
      -- Ordinary map pins the player sets become waypoints of ours.
      adoptNative = true,
      scale = 1,
      locked = false,
      style = {},
    },
  },
  -- Calculator (Modules/CalcView.lua): history { expr, result }, last input, last result (text),
  -- rules section open, thousands separator. Validated on first read.
  calc = { history = {}, input = "", ans = "", rulesOpen = false, group = false },
  -- Measured flight times per route key "fromId>toId": { n, sum, last, min, max } (Modules/FlightLogic.lua).
  flightTimes = {},
  -- Seconds from lying down to the aura "Gut erholt" of the last runs, at most 5 (Modules/SleepBagLogic.lua), cleaned on load.
  sleepBagTimes = {},
  -- Floors and rough area centres the player taught the dungeon map (Modules/DungeonAreaLogic.lua), cleaned on first read.
  dungeonAreas = { v = 1, items = {} },
  -- Aura durations seen on readable auras, per spell id: { duration, base, seen }, at most 200 (Modules/AuraTrackLogic.lua),
  -- repaired on first read.
  auraDurations = { v = 1, seq = 0, items = {} },
  -- Entrances the player set per instance slug and instances hidden from the map (Modules/MapMarkerLogic.lua).
  mapMarkers = { v = 1, items = {}, hidden = {} },
  -- Zone crossings per zone pair "a|b" on the world map: recorded while walking, set by hand, and the ids of
  -- deleted ones (Modules/ZoneCrossingLogic.lua), validated on every read.
  zoneCrossings = { v = 1, recorded = {}, items = {}, hidden = {} },
  -- Rare enemies found, newest last, at most 500 { npc, map, x, y, t } (Modules/RareFoundLogic.lua), account wide,
  -- kept on this computer, validated on every write.
  rareSightings = { v = 1, items = {} },
  -- Rare enemies killed, npc id -> last time, at most 500 (Modules/RareLogic.lua), account wide, validated on every write.
  rareKills = { v = 1, items = {} },
  -- NPC names in the client language, locale -> npc id -> name (Modules/NpcNamesLogic.lua), account wide, validated on every write.
  npcNames = {},
  -- Loot seen in game per boss (Modules/LootCapture.lua), validated on first read.
  lootCapture = { v = 1, sinceBuild = "", npcs = {}, objects = {} },
  -- Character overview (Modules/CharRoster.lua, RosterTodos.lua): own todo rows, row switches
  -- by row id, sort mode, default reset time of the todos (weekday 1 = Sunday, server time).
  todoDefs = {},
  rosterRows = {},
  rosterSort = "recent",
  rosterReset = { weekday = 3, hour = 7, min = 0 },
  -- Whisper history per contact key (Modules/ChatHistoryLogic.lua), account wide, local only.
  chatWhispers = { v = 1, contacts = {} },
  -- Last 50 whisper invites { t, name, kind, result, reason } (Modules/Invites.lua).
  inviteLog = {},
  -- Recently seen players { name, class, level, zone, src, t }, at most 300, local only (Modules/SeenPlayers.lua).
  seenPlayers = {},
  -- Known item level and professions of other players per guid or name key (Modules/Peers.lua), local only.
  peers = {},
  -- Item counts per character key (Modules/InventoryLogic.lua), local only.
  inventory = {},
  -- Auction house prices per house (Modules/PriceDb.lua, PriceDbLogic.lua), local only.
  prices = { v = 1, lastRequest = 0, houses = {} },
  -- Last weekly reset the client reported (server time epoch, 0 unknown), see Modules/RaidWeek.lua.
  weekReset = 0,
  -- XP per level step the client reported, [build][level] = UnitXPMax (Modules/XpTracker.lua).
  xpLearned = {},
  imports = {},
  chars = {},
  -- characters (register of the characters of the account for "when active", [ "Name-Realm" ] = { name, realm,
  -- class, seen }, at most 60, Modules/CharScopeLogic.lua) has no default: LoadState.Register creates it at login.
  errors = {},
  -- newestSeen = { version, important }: the newest version others reported (Modules/VersionCheck.lua).
  -- versionCheckSendBlocked: account wide lock, only the developer add-on sets it.
  meta = { sessions = 0 },
  -- consent (opt-in register, Core/Consent.lua) has no default: Consent.Migrate creates it before the defaults.
}

Store.charDefaults = {
  lastRoute = "dashboard",
  -- Remembered state per page: [pageId] = { scroll, fields = { filters, tab, selection } } (UI/Page.lua PageState).
  pageState = {},
  -- Legacy plan of this character: ranks by perk key (Modules/LegacyPlan.lua).
  legacy = { v = 1, ranks = {} },
  -- Per character override of the sub-addon switches: [id] = true or false, nil follows the account.
  subaddons = {},
  -- Library books the player marked as read (Modules/LibraryBooksPage.lua): [quest id as text] = true.
  libraryBooksRead = {},
  -- XP bar (Modules/XpTracker.lua): session (empty = none yet) and the played seconds at the start of each level.
  xp = { levelStart = {}, session = {} },
  -- Instance runs (Modules/InstanceRun.lua, state in InstanceRunLogic.lua): list in creation order, at most 50.
  instanceRuns = {},
  -- Position of the instance progress window { point, rel, x, y } once moved (Modules/InstanceRunWindow.lua).
  instRunWindow = {},
  -- The one-time question whether to show the instance progress window was asked (Modules/InstanceRunAsk.lua).
  instRunAsked = false,
  -- Farm session (Modules/FarmSession.lua): the running session, the last finished ones (newest last, at most 20)
  -- and the position of the window. search = the filters of the Hunt tab that stay (Modules/FarmPageSearch.lua).
  farm = { session = {}, history = {}, window = {}, search = {} },
  -- Free areas (Modules/AreaWindow.lua): [id] = { x, y, scale, shown, locked }, the account's areas live in
  -- settings.areas. A layoutId an older version stored here is not read any more and not deleted.
  areas = {},
  -- Message planner (Modules/MessagePlan.lua): planned chat messages of this character and the reminder position.
  messagePlan = { v = 1, messages = {} },
  -- The client's own profession links for the chat (Modules/ProfessionLink.lua): [profession slug] = link text.
  professionLinks = {},
  -- cursorRing = { layoutId, enabled } (Modules/CharScopeLogic.lua) is absent until the player overrides the ring
  -- for this character only; a missing field means "like the account".
  -- flightKnown (flight points learned at flight masters, Modules/FlightKnown.lua) is absent until the first
  -- flight map was read: no default, an absent key means "no data yet".
  -- learnedSpells (Modules/LearnedSpells.lua) = { [spell id] = true } is absent until a trainer entry was seen as learned.
  -- farmhudOn (Modules/FarmHud.lua) is absent until the player switches the Farm HUD on or off: the switch as the
  -- player left it, read after a /reload only.
  -- consent (Core/Consent.lua) is absent until this character overrides a flag of the account register.
  -- nav (navigation layout of this character) is absent until the user edits the menu for this
  -- character only; an empty table would count as an override that wins over the account layout.
  -- Chat history per chat window id (Modules/ChatHistoryLogic.lua), the window layouts are per character.
  chatWindows = { v = 1, windows = {} },
  -- Wishlist (Modules/WishlistLogic.lua): items the character wants, [item id] = order of adding.
  wishlist = { v = 1, seq = 0, items = {} },
  -- Active build per talent group (Modules/TalentActive.lua): [group] = id of an own build in talentBuilds.
  talentActive = {},
  -- Skill order panel of the talent editor (Modules/TalentOrderPanel.lua): open state and the step
  -- numbers on the talents; frameOpen is the side panel at the game's talent window (Modules/TalentFrameOrder.lua).
  -- The panels start collapsed, the numbers start off.
  talentOrderUi = { open = false, numbers = false, frameOpen = false },
  -- Route plan of this character (Modules/RoutePlan.lua, WorldMapRouteLogic.lua): the points in order (the last is the
  -- goal, slugs of places or free points "@map_x_y"), an optional start, and the two switches. Validated on first read.
  routePlan = { v = 1, points = {}, optimize = false, returnToStart = false, hearth = false, fromHere = false },
  -- The route drawer at the world map (Modules/WorldMapRoutePanel.lua): closed by default, kept per character.
  routeDrawerOpen = false,
}

-- Migrations[n] upgrades a db from schema n-1 to n.
Store.migrations = {
  -- v0.1.0 layout: { version = 1, characters = { [key] = { itemsSeen } }, settings = {} }
  [2] = function(db)
    db.chars = db.chars or {}
    if type(db.characters) == "table" then
      for key, entry in pairs(db.characters) do
        db.chars[key] = db.chars[key] or {}
        if type(entry) == "table" and type(entry.itemsSeen) == "table" then
          db.chars[key].itemsSeen = entry.itemsSeen
        end
      end
    end
    db.characters = nil
    db.version = nil
    local old = type(db.settings) == "table" and db.settings or {}
    if old.minimapIconAngle or old.showMinimapIcon ~= nil then
      old.minimap = old.minimap or {}
      if type(old.minimapIconAngle) == "number" then
        old.minimap.angle = math.deg(old.minimapIconAngle) % 360
      end
      old.minimap.hide = old.showMinimapIcon == false
      old.minimapIconAngle, old.showMinimapIcon = nil, nil
    end
  end,
}

-- Runs at ADDON_LOADED, so ns.Notes (cleaners) is already loaded.
local function cleanNote(raw, seen)
  if type(raw) ~= "table" or type(raw.id) ~= "string" or raw.id == "" or seen[raw.id] then
    return nil
  end
  seen[raw.id] = true
  local N = ns.Notes
  local now = U.now()
  return {
    id = raw.id,
    title = N.cleanTitle(raw.title),
    text = type(raw.text) == "string" and raw.text or "",
    tags = N.cleanTags(raw.tags),
    fav = raw.fav == true,
    created = type(raw.created) == "number" and raw.created or now,
    updated = type(raw.updated) == "number" and raw.updated or now,
    style = N.cleanStyle(raw.style),
    window = N.cleanWindow(raw.window),
    source = type(raw.source) == "string" and raw.source or nil,
  }
end

-- Notes: { v, items = { note }, trash = { { note, deleted } }, ui = {} }.
Store.migrations[3] = function(db)
  local old = type(db.notes) == "table" and db.notes or {}
  local seen, items, trash = {}, {}, {}
  for _, raw in ipairs(type(old.items) == "table" and old.items or {}) do
    items[#items + 1] = cleanNote(raw, seen)
  end
  for _, raw in ipairs(type(old.trash) == "table" and old.trash or {}) do
    local note = type(raw) == "table" and cleanNote(raw.note, seen)
    if note then
      trash[#trash + 1] = { note = note, deleted = type(raw.deleted) == "number" and raw.deleted or U.now() }
    end
  end
  db.notes = { v = 1, items = items, trash = trash, ui = type(old.ui) == "table" and old.ui or {} }
end

-- Macros: library entries get tags, favorite, folder and title, the IDs default becomes names.
Store.migrations[4] = function(db)
  if ns.MacroLibrary then
    ns.MacroLibrary.migrate(db)
  end
end

-- Schema 5: the opt-in register is created by Consent.Migrate from Store.init (own marker). The report of
-- instance resets in group chat was on by default and is a line written in the player's name, so it goes
-- back to off once; switching it on again is a choice the player makes.
Store.migrations[5] = function(db)
  if type(db.settings) == "table" then
    db.settings.instanceResetAnnounce = false
  end
end

-- Schema 6: the display switch of the chat logo is on by default (it used to be a second, hidden "off" next to
-- the receive consent). Existing profiles get it once; a later deliberate off stays.
Store.migrations[6] = function(db)
  if type(db.settings) == "table" then
    db.settings.chatBadge = true
  end
end

-- Schema 7: the weapon enchantment is an element of its own. Every stored layout (the mouse cursor ring, the HUD
-- windows and the experience bar keep theirs apart) turns the aura elements with the source "weapon" into weapon
-- elements once (CursorWeapon.lua registers the upgrade). Position, size, group and settings stay.
Store.migrations[7] = function(db)
  local CL = ns.CanvasLogic
  local settings = type(db.settings) == "table" and db.settings or nil
  if not (CL and settings) then
    return
  end
  for _, node in ipairs({ settings.cursorRing, settings.areas, settings.xpBar }) do
    local layouts = type(node) == "table" and type(node.layouts) == "table" and node.layouts or {}
    for _, layout in pairs(layouts) do
      CL.UpgradeElements(layout)
    end
  end
  -- A window of the first model still carries its layout in the window itself until AreaLayouts.Migrate moves it.
  local items = type(settings.areas) == "table" and type(settings.areas.items) == "table" and settings.areas.items or {}
  for _, item in pairs(items) do
    CL.UpgradeElements(type(item) == "table" and item.layout or nil)
  end
end

-- Schema 8: the reset question on entering an instance was on by default and is off now. Existing profiles go
-- back to off once; switching it on again in the settings is a choice the player makes.
Store.migrations[8] = function(db)
  if type(db.settings) == "table" then
    db.settings.bossResetPrompt = false
  end
end

-- Schema 9: the gear bar became a list of bars. The single bar of schema 7 (slots and layout in the flat fields of
-- settings.gearBar) becomes the bar "1"; the flat fields are dropped. Without the logic module the fields stay and
-- GearBarLogic.CleanBars reads them the same way.
Store.migrations[9] = function(db)
  local GB = ns.GearBarLogic
  local bar = type(db.settings) == "table" and db.settings.gearBar or nil
  if not (GB and type(bar) == "table" and bar.bars == nil) then
    return
  end
  bar.bars = GB.CleanBars(bar)
  for key in pairs(GB.BAR_DEFAULTS) do
    bar[key] = nil
  end
  bar.slots = nil
end

local function detectSchema(db)
  if type(db.schema) == "number" then
    return db.schema
  end
  if db.version == 1 then
    return 1
  end
  return nil
end

-- Pure: returns the upgraded table and a list of applied schema steps.
function Store.migrate(db, target, migrations)
  target = target or Store.SCHEMA
  migrations = migrations or Store.migrations
  local applied = {}
  local current = detectSchema(db)
  if current == nil then
    db.schema = target
    return db, applied
  end
  if current > target then
    -- Newer SavedVariables from a later addon version: keep as is.
    return db, applied
  end
  for step = current + 1, target do
    local fn = migrations[step]
    if fn then
      fn(db)
    end
    applied[#applied + 1] = step
    db.schema = step
  end
  return db, applied
end

-- settings.mapExplored (show the explored state) became settings.mapReveal (show everything); an old
-- choice for the exploration stays that way, the old default means the new default.
function Store.renameMapExplored(account)
  local s = account.settings
  if type(s) ~= "table" or s.mapExplored == nil then
    return
  end
  if s.mapReveal == nil and s.mapExplored == true then
    s.mapReveal = false
  end
  s.mapExplored = nil
end

-- autoSocial plus autoSocialAccept (default on) accepted invites of friends and guild members; that
-- is now one switch per group. Runs before the defaults are filled in: once the new keys exist the
-- decision is made and a later change of autoSocial does not touch them.
function Store.migrateSocialAccept(account)
  local s = account.settings
  if type(s) ~= "table" or s.autoSocialAcceptFriends ~= nil or s.autoSocialAcceptGuild ~= nil then
    return
  end
  local carry = s.autoSocial == true and s.autoSocialAccept ~= false
  s.autoSocialAcceptFriends, s.autoSocialAcceptGuild = carry, carry
  s.autoSocialAccept = nil
end

-- settings.spellbookList (auto, parchment, dark) became settings.hostSkin (auto, light, dark). The old
-- choice is carried over once; the old key stays as it was. Runs before the defaults are filled in.
local HOST_SKIN_FROM = { auto = "auto", parchment = "light", dark = "dark" }

function Store.migrateHostSkin(account)
  local s = account.settings
  if type(s) ~= "table" or s.hostSkin ~= nil then
    return
  end
  s.hostSkin = HOST_SKIN_FROM[s.spellbookList]
end

-- sessionResetOnLogin used to default to false and now defaults to true. The old default is carried
-- over once, marked by xpBar.migrated; a later deliberate false stays. Runs before the defaults are
-- filled in (a database without the table gets the new defaults and the marker with them).
function Store.migrateXpSession(account)
  local s = account.settings
  local bar = type(s) == "table" and s.xpBar
  if type(bar) ~= "table" or bar.migrated ~= nil then
    return
  end
  if bar.sessionResetOnLogin == false then
    bar.sessionResetOnLogin = true
  end
  bar.migrated = 1
end

-- saveHint used to default to true and now defaults to false. The old default is turned off once for every
-- existing database, marked by saveHintDefault; a later deliberate true stays. Runs before the defaults are
-- filled in (a database without settings gets the new defaults and the marker with them).
function Store.migrateSaveHint(account)
  local s = account.settings
  if type(s) ~= "table" or s.saveHintDefault ~= nil then
    return
  end
  s.saveHint = false
  s.saveHintDefault = 1
end

-- The instance overview default changed from "list" to "cards". A stored "list" becomes "cards" once, marked by
-- instancesViewDefault; a later deliberate list stays. Runs before the defaults are filled in.
function Store.migrateInstancesView(account)
  local s = account.settings
  if type(s) ~= "table" or s.instancesViewDefault ~= nil then
    return
  end
  if s.instancesView == "list" then
    s.instancesView = "cards"
  end
  s.instancesViewDefault = 1
end

-- The sidebar groups start collapsed now (only "main" open). An existing database (a session was saved) keeps its
-- look: every group that was open under the old rule (a missing key counts as open) is written as true, and
-- navCollapsePrompt = 1 asks once whether to keep or collapse. Runs before the defaults are filled in.
function Store.migrateNavCollapse(account)
  local s = account.settings
  if type(s) ~= "table" or s.navCollapseDefault ~= nil then
    return
  end
  s.navCollapseDefault = 1
  if type(account.meta) ~= "table" or account.meta.lastSession == nil then
    return
  end
  if type(s.sidebarOpen) ~= "table" then
    s.sidebarOpen = {}
  end
  for _, group in ipairs((ns.Sidebar and ns.Sidebar.GROUPS) or {}) do
    if s.sidebarOpen[group] == nil then
      s.sidebarOpen[group] = true
    end
  end
  s.navCollapsePrompt = 1
end

-- The window style default changed from "flat" to "forever". An existing database that still stores "flat"
-- gets "forever" once, marked by skinDefault, and skinNotice = 1 triggers a hint at login. A choice made
-- afterwards stays. Runs before the defaults are filled in (a fresh database gets the marker with them).
function Store.migrateSkin(account)
  local s = account.settings
  if type(s) ~= "table" or s.skinDefault ~= nil then
    return
  end
  s.skinDefault = 1
  if s.skin == "flat" then
    s.skin = "forever"
    s.skinNotice = 1
  end
end

-- settings.inviteBarStyle was a number (1 bar, 2 card, 3 chat line); it is a word now ("window" or "bar"):
-- every old number becomes the window (the new default: the number 1 was only the old default, not a choice).
-- A word stays as it is, so it can run on every start.
function Store.migrateInviteStyle(account)
  local s = account.settings
  if type(s) ~= "table" then
    return
  end
  local old = s.inviteBarStyle
  if type(old) == "number" then
    s.inviteBarStyle = "window"
  end
end

-- settings.fontScales must be a table of numbers: a damaged value is replaced by 1 (the default),
-- keys of other versions stay. Runs before the defaults are filled in.
function Store.cleanFontScales(account)
  local s = account.settings
  if type(s) ~= "table" or s.fontScales == nil then
    return
  end
  if type(s.fontScales) ~= "table" then
    s.fontScales = nil
    return
  end
  for key, value in pairs(s.fontScales) do
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
      s.fontScales[key] = 1
    end
  end
end

-- The profession tools join the sell protect list once, for new and existing installations. The
-- player's own entries stay; a tool removed later does not come back.
function Store.seedSellProtect(account)
  local tools = ns.Data and ns.Data.ProfessionTools
  if not (ns.SellLogic and tools and type(account.settings) == "table") then
    return
  end
  local ids = {}
  for i, tool in ipairs(tools) do
    ids[i] = tool.id
  end
  ns.SellLogic.SeedProtect(account.settings, ids)
end

-- Chat history: the settings are clamped to the limits and both stores validated in place, so a
-- hand edited file cannot exceed a cap. Runs before the defaults are filled in; the modules are
-- loaded by ADDON_LOADED.
function Store.cleanChat(account, char)
  local Limits, Logic = ns.ChatHistoryLimits, ns.ChatHistoryLogic
  if not (Limits and Logic) then
    return
  end
  if type(account.settings) == "table" and account.settings.chat ~= nil then
    account.settings.chat = Limits.Normalize(account.settings.chat)
  end
  if account.chatWhispers ~= nil then
    account.chatWhispers = Logic.CleanWhisperHistory(account.chatWhispers)
  end
  if char.chatWindows ~= nil then
    char.chatWindows = Logic.CleanWindowHistory(char.chatWindows)
  end
end

-- Chat name: both profiles are repaired in place (a hand edited name with a pipe, a wrong style). Runs before the
-- defaults are filled in; the module is loaded by ADDON_LOADED.
function Store.cleanChatName(account, char)
  if ns.ChatNameProfile then
    ns.ChatNameProfile.CleanStores(account, char)
  end
end

-- Gathering sparkles: the flat keys of the first version become settings.sparkles.kinds once (marked by model),
-- and the model is cleaned on every start. Runs before the defaults are filled in; the module is loaded by
-- ADDON_LOADED. A database without the table gets the defaults, which carry the marker.
function Store.migrateSparkles(account)
  local s = type(account.settings) == "table" and account.settings.sparkles
  if type(s) == "table" and ns.GatherSparklesLogic and ns.GatherSparklesLogic.Migrate then
    ns.GatherSparklesLogic.Migrate(s)
  end
end

-- Saved auction prices of version 1 (houses Horde, Alliance and Neutral per realm) become legacy houses, see
-- PriceDbLogic.MigrateHouses. Idempotent: a house that already has a current key is left alone.
function Store.migratePriceHouses(account)
  if type(account.prices) == "table" and ns.PriceDbLogic and ns.PriceDbLogic.MigrateHouses then
    ns.PriceDbLogic.MigrateHouses(account.prices)
  end
end

-- The position of the first gear bar was one table per character; it is the position of bar "1" now.
function Store.migrateGearBarPos(char)
  if type(char.gearBarPos) ~= "table" then
    return
  end
  if type(char.gearBars) ~= "table" then
    char.gearBars = {}
  end
  char.gearBars["1"] = char.gearBars["1"] or char.gearBarPos
  char.gearBarPos = nil
end

function Store.init(account, char)
  account = type(account) == "table" and account or {}
  char = type(char) == "table" and char or {}
  local hadSession = account.meta and account.meta.lastSession ~= nil
  local isNew = next(account) == nil
  local _, applied = Store.migrate(account)
  Store.renameMapExplored(account)
  Store.migrateSocialAccept(account)
  Store.migrateHostSkin(account)
  Store.migrateXpSession(account)
  Store.migrateSaveHint(account)
  Store.migrateInstancesView(account)
  Store.migrateSkin(account)
  Store.migrateNavCollapse(account)
  Store.migrateSparkles(account)
  Store.migratePriceHouses(account)
  Store.migrateInviteStyle(account)
  Store.cleanFontScales(account)
  Store.migrateGearBarPos(char)
  if ns.Consent then
    ns.Consent.Migrate(account, char)
  end
  Store.cleanChat(account, char)
  Store.cleanChatName(account, char)
  U.applyDefaults(account, Store.defaults)
  Store.seedSellProtect(account)
  if ns.ProfileLogic then
    ns.ProfileLogic.Attach(account, char, Store.defaults.settings)
  end
  if isNew then
    account.setup.fresh = true
  end
  char.schema = char.schema or Store.CHAR_SCHEMA
  U.applyDefaults(char, Store.charDefaults)
  account.meta.sessions = (account.meta.sessions or 0) + 1
  -- Some Forever beta builds wrote but did not read SavedVariables. A value
  -- written last session that comes back here proves the round trip; a
  -- permanent "first-run" after several logins means it is broken.
  Store.readBack = hadSession and "ok" or "first-run"
  account.meta.lastSession = U.now()
  Store.applied = applied
  -- A stored error belongs to the build that raised it: its line numbers and code do
  -- not match this build, so it only misleads the error page. Dropped once per version.
  Store.previousVersion = account.meta.version
  Store.clearedErrors = 0
  if account.meta.version ~= ns.version then
    Store.clearedErrors = type(account.errors) == "table" and #account.errors or 0
    account.errors = {}
    account.meta.version = ns.version
  end
  return account, char
end

function Store.get(path)
  local node = ns.db
  for part in path:gmatch("[^.]+") do
    if type(node) ~= "table" then
      return nil
    end
    node = node[part]
  end
  return node
end

function Store.set(path, value)
  local parts = U.split(path, ".")
  local node = ns.db
  for i = 1, #parts - 1 do
    node[parts[i]] = node[parts[i]] or {}
    node = node[parts[i]]
  end
  node[parts[#parts]] = value
  if ns.Emit then
    ns.Emit("FG_SETTING_CHANGED", path, value)
  end
end

-- Writes into the character store (ForeverGuidesCharDB). A value of nil removes the key. Same event as
-- Store.set, with the scope "char" as third argument: the path is relative to ns.charDB there, so a
-- listener that cares about account settings checks the scope (or its "settings." prefix) first.
function Store.setChar(path, value)
  local parts = U.split(path, ".")
  if #parts == 0 or type(ns.charDB) ~= "table" then
    return false
  end
  local node = ns.charDB
  for i = 1, #parts - 1 do
    if type(node[parts[i]]) ~= "table" then
      node[parts[i]] = {}
    end
    node = node[parts[i]]
  end
  node[parts[#parts]] = value
  if ns.Emit then
    ns.Emit("FG_SETTING_CHANGED", path, value, "char")
  end
  return true
end
