-- Gear bar and gear set links: a bar (kind, slots, layout, look, item choice) or a set (name, icon, item per slot)
-- goes into the chat as one short link ("[Gear bar - Name (3)]") like a layout or a profile (see NoteLink.lua, which
-- carries the protocol: inline payload, reference with addon-message transfer, hash check, limits, consent of
-- function linkShare). GearShareLogic.lua builds and cleans the content. The receiver sees a preview first; nothing
-- changes without a click on "Import": a bar becomes a new bar of the importing character, a set a new set of it.
local _, ns = ...
local W, L, NL, GS = ns.W, ns.L, ns.NoteLink, ns.GearShareLogic

local GSH = {}
ns.GearShare = GSH

local VIEW_W, VIEW_H = 480, 380
local BODY_W = 422

ns.AddLocale("enUS", {
  ["gearshare.label.bar"] = "Gear bar",
  ["gearshare.label.set"] = "Gear set",
  ["gearshare.untitled.bar"] = "Gear bar",
  ["gearshare.untitled.set"] = "Gear set",
  ["gearshare.hint.bar"] = "Sends only a link, not the bar.\nWith Forever Guides one click opens a preview, others see a short code.",
  ["gearshare.hint.set"] = "Sends only a link, not the set.\nWith Forever Guides one click opens a preview, others see a short code.",
  ["gearshare.err.tooLarge"] = "Too large to share in chat.",
  ["gearshare.err.unavailable"] = "Sharing unavailable (compression library missing).",
  ["gearshare.err.encode"] = "This could not be packed for sharing.",
  ["gearshare.err.missing"] = "There is nothing to share here.",
  ["gearshare.loading"] = "Requesting the data from %s ...",
  ["gearshare.timeout"] = "No answer from %s (offline, other faction, no addon).",
  ["gearshare.gone"] = "%s no longer shares this (only until /reload or logout).",
  ["gearshare.badData"] = "The data from %s could not be read.",
  ["gearshare.tooLarge"] = "The data from %s is too large.",
  ["gearshare.wrongType"] = "The link from %s holds other content than its label says.",
  ["gearshare.view.bar"] = "Shared gear bar",
  ["gearshare.view.set"] = "Shared gear set",
  ["gearshare.from"] = "From %s",
  ["gearshare.sum.bar"] = 'Bar "%s", %d slots',
  ["gearshare.sum.sets"] = 'Set bar "%s"',
  ["gearshare.sum.set"] = 'Set "%s", %d items',
  ["gearshare.layout"] = "%s, button size %d, scale %d%%",
  ["gearshare.layout.horizontal"] = "horizontal",
  ["gearshare.layout.vertical"] = "vertical",
  ["gearshare.setsOnly"] = "A set bar shows the sets of the character that imports it. Pick them after the import.",
  ["gearshare.note.bar"] = "Import adds it as a bar of this character. Your own bars stay as they are, slots they already use are not taken over. Nothing changes before that.",
  ["gearshare.note.set"] = "Import adds it to the sets of this character. Items you do not own stay in the set and are skipped when it is put on. Nothing changes before that.",
  ["gearshare.taken"] = "Not taken over, another bar already has these slots: %s",
  ["gearshare.allTaken"] = "All slots of this bar are already on your bars, nothing would be left to import.",
  ["gearshare.import"] = "Import",
  ["gearshare.importTip"] = "Adds this to the current character.",
  ["gearshare.imported.bar"] = 'Bar "%s" added to this character.',
  ["gearshare.imported.set"] = 'Set "%s" added to this character.',
  ["gearshare.barsOff"] = "The gear bars are switched off, turn them on on the page Gear bars.",
  ["gearshare.noSlot"] = "No slot",
  ["gearshare.item"] = "Item %d",
  ["gearshare.bar.btn"] = "Share this bar",
  ["gearshare.bar.tip"] = "Shares this bar as a link in the chat you choose. Others with Forever Guides click it, see a preview and import it as a bar of their own character.",
  ["gearshare.set.btn"] = "Share this set",
  ["gearshare.set.tip"] = "Shares this set as a link in the chat you choose. Others with Forever Guides click it, see a preview and add it to the sets of their own character.",
})
ns.AddLocale("deDE", {
  ["gearshare.label.bar"] = "Ausrüstungsleiste",
  ["gearshare.label.set"] = "Ausrüstungsset",
  ["gearshare.untitled.bar"] = "Ausrüstungsleiste",
  ["gearshare.untitled.set"] = "Ausrüstungsset",
  ["gearshare.hint.bar"] = "Sendet nur einen Link, nicht die Leiste.\nMit Forever Guides öffnet ein Klick eine Vorschau, andere sehen einen kurzen Code.",
  ["gearshare.hint.set"] = "Sendet nur einen Link, nicht das Set.\nMit Forever Guides öffnet ein Klick eine Vorschau, andere sehen einen kurzen Code.",
  ["gearshare.err.tooLarge"] = "Zu groß zum Teilen im Chat.",
  ["gearshare.err.unavailable"] = "Teilen nicht verfügbar (Kompressionsbibliothek fehlt).",
  ["gearshare.err.encode"] = "Das ließ sich nicht zum Teilen verpacken.",
  ["gearshare.err.missing"] = "Hier gibt es nichts zu teilen.",
  ["gearshare.loading"] = "Frage die Daten bei %s an ...",
  ["gearshare.timeout"] = "Keine Antwort von %s (offline, andere Fraktion, ohne Addon).",
  ["gearshare.gone"] = "%s teilt das nicht mehr (nur bis /reload oder Logout).",
  ["gearshare.badData"] = "Die Daten von %s konnten nicht gelesen werden.",
  ["gearshare.tooLarge"] = "Die Daten von %s sind zu groß.",
  ["gearshare.wrongType"] = "Der Link von %s enthält anderen Inhalt, als seine Beschriftung sagt.",
  ["gearshare.view.bar"] = "Geteilte Ausrüstungsleiste",
  ["gearshare.view.set"] = "Geteiltes Ausrüstungsset",
  ["gearshare.from"] = "Von %s",
  ["gearshare.sum.bar"] = "Leiste „%s“, %d Plätze",
  ["gearshare.sum.sets"] = "Set-Leiste „%s“",
  ["gearshare.sum.set"] = "Set „%s“, %d Items",
  ["gearshare.layout"] = "%s, Knopfgröße %d, Skalierung %d%%",
  ["gearshare.layout.horizontal"] = "waagerecht",
  ["gearshare.layout.vertical"] = "senkrecht",
  ["gearshare.setsOnly"] = "Eine Set-Leiste zeigt die Sets des Charakters, der sie importiert. Wähle sie nach dem Import aus.",
  ["gearshare.note.bar"] = "Der Import legt sie als Leiste dieses Charakters an. Deine eigenen Leisten bleiben unverändert, Plätze, die sie schon nutzen, werden nicht übernommen. Vorher ändert sich nichts.",
  ["gearshare.note.set"] = "Der Import fügt es den Sets dieses Charakters hinzu. Items, die du nicht besitzt, bleiben im Set und werden beim Anlegen übersprungen. Vorher ändert sich nichts.",
  ["gearshare.taken"] = "Nicht übernommen, eine andere Leiste hat diese Plätze schon: %s",
  ["gearshare.allTaken"] = "Alle Plätze dieser Leiste liegen schon auf deinen Leisten, es bliebe nichts zum Importieren.",
  ["gearshare.import"] = "Importieren",
  ["gearshare.importTip"] = "Fügt das dem aktuellen Charakter hinzu.",
  ["gearshare.imported.bar"] = "Leiste „%s“ zu diesem Charakter hinzugefügt.",
  ["gearshare.imported.set"] = "Set „%s“ zu diesem Charakter hinzugefügt.",
  ["gearshare.barsOff"] = "Die Ausrüstungsleisten sind ausgeschaltet, schalte sie auf der Seite Ausrüstungsleisten ein.",
  ["gearshare.noSlot"] = "Kein Platz",
  ["gearshare.item"] = "Item %d",
  ["gearshare.bar.btn"] = "Diese Leiste teilen",
  ["gearshare.bar.tip"] = "Teilt diese Leiste als Link in den Chat, den du wählst. Andere mit Forever Guides klicken ihn an, sehen eine Vorschau und importieren sie als Leiste ihres eigenen Charakters.",
  ["gearshare.set.btn"] = "Dieses Set teilen",
  ["gearshare.set.tip"] = "Teilt dieses Set als Link in den Chat, den du wählst. Andere mit Forever Guides klicken ihn an, sehen eine Vorschau und fügen es den Sets ihres eigenen Charakters hinzu.",
})

local function fmt(key, ...)
  return string.format(L[key], ...)
end

-- Sending ------------------------------------------------------------------------------------------------------

-- Opens the share dialog with the link message for an exchange string, or with the reason when there is none.
local function offer(letter, kind, name, count, code, why)
  local built
  if code then
    built, why = NL.BuildFor(letter, code, NL.Hash(code), GS.Title(name, count))
  end
  built = built or { err = why == "too-large" and "tooLarge" or why }
  return ns.Share.OpenLink(built, "gearshare.hint." .. kind, "gearshare.err.")
end

function GSH.ShareBar(id)
  for _, bar in ipairs(ns.GearBar.Listed()) do
    if bar.id == id then
      local code, why = GS.EncodeBar(bar)
      return offer(GS.LETTER_BAR, "bar", ns.GearBar.BarName(bar, 1), #bar.slots, code, why)
    end
  end
  return offer(GS.LETTER_BAR, "bar", "", 0, nil, "missing")
end

function GSH.ShareSet(id)
  local set = ns.GearSets.Get(id)
  if not set then
    return offer(GS.LETTER_SET, "set", "", 0, nil, "missing")
  end
  local count = 0
  for _ in pairs(set.items) do
    count = count + 1
  end
  local code, why = GS.EncodeSet(set)
  return offer(GS.LETTER_SET, "set", set.name, count, code, why)
end

-- Receiving ----------------------------------------------------------------------------------------------------

local function itemName(id)
  local c = rawget(_G, "C_Item")
  local get = type(c) == "table" and c.GetItemNameByID or nil
  if type(get) == "function" then
    local ok, name = pcall(get, id)
    if ok and type(name) == "string" and name ~= "" then
      return name
    end
  end
  return fmt("gearshare.item", id)
end

local function slotName(slot)
  return ns.GearBar.SlotName(slot) or tostring(slot)
end

-- The lines of the preview for a read result.
local function bodyText(data)
  local rows = {}
  if data.letter == GS.LETTER_BAR then
    local spec = data.read.spec
    rows[1] = fmt(
      "gearshare.layout",
      L[spec.vertical and "gearshare.layout.vertical" or "gearshare.layout.horizontal"],
      spec.size,
      spec.scale
    )
    if spec.kind == "sets" then
      rows[2] = L["gearshare.setsOnly"]
    else
      for _, slot in ipairs(data.read.slots) do
        rows[#rows + 1] = "- " .. slotName(slot)
      end
      local _, dropped = ns.GearBar.ImportBar(GS.BarSpec(data.read, ns.GearBar.Owner()), true)
      if dropped and #dropped > 0 then
        local names = {}
        for _, slot in ipairs(dropped) do
          names[#names + 1] = slotName(slot)
        end
        rows[#rows + 1] = fmt("gearshare.taken", table.concat(names, ", "))
      end
    end
  else
    local slots = {}
    for slot in pairs(data.read.items) do
      slots[#slots + 1] = slot
    end
    table.sort(slots)
    for _, slot in ipairs(slots) do
      rows[#rows + 1] = slotName(slot) .. ": " .. itemName(data.read.items[slot])
    end
  end
  return table.concat(rows, "\n")
end

-- Adds what the preview shows to this character. Returns whether it worked.
local function import(data)
  if data.letter == GS.LETTER_BAR then
    local id, why = ns.GearBar.ImportBar(GS.BarSpec(data.read, ns.GearBar.Owner()))
    if not id then
      if why == "empty" then
        ns.Notify(L["gearshare.allTaken"], "warning")
      else
        ns.Notify(string.format(L["gearbars.full"], ns.GearBarLogic.MAX_BARS), "warning")
      end
      return false, why
    end
    local name = data.read.name ~= "" and data.read.name or L["gearshare.untitled.bar"]
    ns.Notify(fmt("gearshare.imported.bar", name), "success")
    if not ns.Store.get("settings.gearBar.enabled") then
      ns.Notify(L["gearshare.barsOff"], "info")
    end
    return true
  end
  local id = ns.GearProfiles.Import(data.read)
  if not id then
    return false
  end
  ns.Notify(fmt("gearshare.imported.set", data.read.name), "success")
  return true
end

local view

local function build()
  if view then
    return view
  end
  local d = ns.Dialogs.Create("ForeverGuidesGearShareView", VIEW_W, VIEW_H)
  view = d
  d.author = W.Text(d, { role = "ui", color = "textSecondary" })
  d.author:SetPoint("TOPLEFT", 16, -44)
  d.author:SetPoint("RIGHT", -16, 0)
  d.summary = W.Text(d, { role = "ui", color = "text", wrap = true })
  d.summary:SetPoint("TOPLEFT", d.author, "BOTTOMLEFT", 0, -4)
  d.summary:SetPoint("RIGHT", -16, 0)
  d.area = W.ScrollArea(d)
  d.area:SetPoint("TOPLEFT", 16, -96)
  d.area:SetPoint("BOTTOMRIGHT", -16, 100)
  W.Fill(d.area, "surface", 1)
  d.body = W.Text(d.area.content, { role = "text", wrap = true })
  d.body:SetPoint("TOPLEFT", 6, -6)
  d.note = W.Text(d, { role = "small", color = "textSecondary", wrap = true })
  d.note:SetPoint("BOTTOMLEFT", 16, 50)
  d.note:SetPoint("RIGHT", -16, 0)
  d.import = W.Action(d, {
    label = "gearshare.import",
    icon = "import",
    variant = "primary",
    width = 140,
    tooltip = "gearshare.import",
    tooltipText = "gearshare.importTip",
    onClick = function()
      if d.data and import(d.data) then
        d:Hide()
      end
    end,
  })
  d.import:SetPoint("BOTTOMRIGHT", -16, 14)
  d.close = W.Action(d, {
    label = "act.close",
    icon = "close",
    tooltip = "common.close",
    width = 100,
    onClick = function()
      d:Hide()
    end,
  })
  d.close:SetPoint("RIGHT", d.import, "LEFT", -8, 0)
  return d
end

-- data: { letter, read, name, count }, already decoded and cleaned; nothing is added anywhere before the button.
function GSH.Show(sender, data)
  local d = build()
  d.data = data
  local kind = data.letter == GS.LETTER_BAR and "bar" or "set"
  W.SetText(d.title, "gearshare.view." .. kind)
  W.SetText(d.author, nil, fmt("gearshare.from", sender))
  local name = data.read.name ~= "" and data.read.name or L["gearshare.untitled." .. kind]
  if kind == "bar" then
    local sets = data.read.kind == "sets"
    W.SetText(
      d.summary,
      nil,
      sets and fmt("gearshare.sum.sets", name) or fmt("gearshare.sum.bar", name, data.read.count)
    )
  else
    W.SetText(d.summary, nil, fmt("gearshare.sum.set", name, data.read.count))
  end
  d.body:SetWidth(BODY_W)
  W.SetText(d.body, nil, bodyText(data))
  d.area:SetContentHeight(d.body:GetStringHeight() + 16)
  d.area:ScrollTo(0)
  W.SetText(d.note, "gearshare.note." .. kind)
  d:Show()
  return d
end

local function register(letter, spec)
  NL.RegisterKind(letter, {
    token = spec.token,
    link = spec.link,
    label = "gearshare.label." .. spec.kind,
    prefix = "gearshare",
    untitled = "gearshare.untitled." .. spec.kind,
    wrongType = true,
    decode = function(code, hash)
      if hash and NL.Hash(code) ~= hash then
        return nil, "hash"
      end
      local read, why = spec.read(code)
      if not read then
        return nil, why
      end
      return { letter = letter, read = read }
    end,
    show = function(sender, result)
      GSH.Show(sender, result)
    end,
  })
end

register(GS.LETTER_BAR, { kind = "bar", token = "FGB", link = "FGGearBar", read = GS.DecodeBar })
register(GS.LETTER_SET, { kind = "set", token = "FGK", link = "FGGearSet", read = GS.DecodeSet })
