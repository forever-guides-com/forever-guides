-- Hunt links: a hunt (item, goal and name, never a count) goes into the chat as one short link ("[Hunt - Linen Cloth
-- (20)]") like a note or a shopping list (see NoteLink.lua, which carries the protocol: inline payload, hash check,
-- limits, consent of function linkShare). The content is the packed line of FarmHuntLogic.Pack as a printable
-- string, small enough to travel inline. The receiver reads it with the strict FarmHuntLogic.Unpack and sees a
-- preview; nothing is added to the own hunts without a click on "add".
local _, ns = ...
local W, L, NL, HL = ns.W, ns.L, ns.NoteLink, ns.FarmHuntLogic

local LK = { TOKEN = "FGH", LINK = "FGHunt", LETTER = "H" }
ns.HuntLink = LK

local MAX_CODE = 400
local VIEW_W, VIEW_H = 440, 250

ns.AddLocale("enUS", {
  ["huntlink.label"] = "Hunt",
  ["huntlink.untitled"] = "Hunt",
  ["huntlink.viewTitle"] = "Shared hunt",
  ["huntlink.from"] = "From %s",
  ["huntlink.goal"] = "Goal: %d",
  ["huntlink.noGoal"] = "No goal",
  ["huntlink.take"] = "Add to my hunts",
  ["huntlink.taken"] = "Added",
  ["huntlink.note.add"] = "Adds it as a hunt of this character. Nothing changes before that.",
  ["huntlink.note.goal"] = "You hunt this already. Your goal is raised to the shared one.",
  ["huntlink.note.goalAll"] = "This hunt counts for all your characters. Its goal is raised to the shared one on every character.",
  ["huntlink.note.enable"] = "You hunt this already, but it is switched off here. The click switches it on and gives it the focus.",
  ["huntlink.note.exists"] = "You hunt this already. The click gives it the focus.",
  ["huntlink.note.cap"] = "You run as many hunts as one character can. End one first.",
  ["huntlink.added"] = "Hunt added: %s.",
  ["huntlink.raised"] = "Goal of %s raised to %d.",
  ["huntlink.enabled"] = "Hunt %s switched on again, it has the focus now.",
  ["huntlink.focused"] = "You hunt %s already, it has the focus now.",
  ["huntlink.hint"] = "Sends only a link, not the hunt.\nWith Forever Guides one click opens a preview, others see a short code.",
  ["huntlink.loading"] = "Requesting the hunt from %s ...",
  ["huntlink.timeout"] = "No answer from %s (offline, other faction, no addon).",
  ["huntlink.gone"] = "%s no longer shares this hunt (only until /reload or logout).",
  ["huntlink.badData"] = "The hunt from %s could not be read.",
  ["huntlink.tooLarge"] = "The hunt from %s is too large.",
  ["huntlink.err.missing"] = "There is no hunt to share.",
  ["huntlink.err.tooLarge"] = "This hunt is too large to share in chat.",
  ["huntlink.err.unavailable"] = "Sharing unavailable (compression library missing).",
})
ns.AddLocale("deDE", {
  ["huntlink.label"] = "Jagd",
  ["huntlink.untitled"] = "Jagd",
  ["huntlink.viewTitle"] = "Geteilte Jagd",
  ["huntlink.from"] = "Von %s",
  ["huntlink.goal"] = "Ziel: %d",
  ["huntlink.noGoal"] = "Kein Ziel",
  ["huntlink.take"] = "Zu meinen Jagden hinzufügen",
  ["huntlink.taken"] = "Hinzugefügt",
  ["huntlink.note.add"] = "Fügt sie als Jagd dieses Charakters hinzu. Vorher ändert sich nichts.",
  ["huntlink.note.goal"] = "Du jagst das schon. Dein Ziel wird auf das geteilte angehoben.",
  ["huntlink.note.goalAll"] = "Diese Jagd gilt für alle deine Charaktere. Ihr Ziel wird auf jedem Charakter auf das geteilte angehoben.",
  ["huntlink.note.enable"] = "Du jagst das schon, hier ist es ausgeschaltet. Der Klick schaltet es ein und gibt ihr den Fokus.",
  ["huntlink.note.exists"] = "Du jagst das schon. Der Klick gibt ihr den Fokus.",
  ["huntlink.note.cap"] = "Du führst so viele Jagden, wie ein Charakter kann. Beende zuerst eine.",
  ["huntlink.added"] = "Jagd hinzugefügt: %s.",
  ["huntlink.raised"] = "Ziel für %s auf %d angehoben.",
  ["huntlink.enabled"] = "Jagd %s wieder eingeschaltet, sie hat jetzt den Fokus.",
  ["huntlink.focused"] = "Du jagst %s schon, sie hat jetzt den Fokus.",
  ["huntlink.hint"] = "Sendet nur einen Link, nicht die Jagd.\nMit Forever Guides öffnet ein Klick eine Vorschau, andere sehen einen kurzen Code.",
  ["huntlink.loading"] = "Frage die Jagd bei %s an ...",
  ["huntlink.timeout"] = "Keine Antwort von %s (offline, andere Fraktion, ohne Addon).",
  ["huntlink.gone"] = "%s teilt diese Jagd nicht mehr (nur bis /reload oder Logout).",
  ["huntlink.badData"] = "Die Jagd von %s konnte nicht gelesen werden.",
  ["huntlink.tooLarge"] = "Die Jagd von %s ist zu groß.",
  ["huntlink.err.missing"] = "Es gibt keine Jagd zum Teilen.",
  ["huntlink.err.tooLarge"] = "Diese Jagd ist zu groß, um sie im Chat zu teilen.",
  ["huntlink.err.unavailable"] = "Teilen nicht verfügbar (Kompressionsbibliothek fehlt).",
})

local function fmt(key, ...)
  return string.format(L[key], ...)
end

-- Content ---------------------------------------------------------------------------------------------------

-- Returns { itemId, goal, name } of received content, or nil and a reason ("unavailable" | "too-large" | "decode" |
-- "hash"). `hash` (optional) is checked before anything is unpacked.
function LK.Decode(code, hash)
  local LD = ns.LibDeflate
  if not LD then
    return nil, "unavailable"
  end
  if type(code) ~= "string" or code == "" or #code > MAX_CODE then
    return nil, "too-large"
  end
  if hash and NL.Hash(code) ~= hash then
    return nil, "hash"
  end
  local ok, raw = pcall(LD.DecodeForPrint, LD, code)
  local shared = ok and raw and HL.Unpack(raw)
  if not shared then
    return nil, "decode"
  end
  return shared
end

-- Builds the one chat message for a hunt (a state of ns.FarmHunt). Returns { msg } or nil, "missing" |
-- "unavailable" | "tooLarge".
function LK.Build(hunt, mode)
  if type(hunt) ~= "table" or type(hunt.itemId) ~= "number" then
    return nil, "missing"
  end
  local LD = ns.LibDeflate
  if not LD then
    return nil, "unavailable"
  end
  local code = LD:EncodeForPrint(HL.Pack(hunt))
  return NL.BuildFor(LK.LETTER, code, NL.Hash(code), HL.Title(hunt), mode)
end

-- Opens the share dialog with the hunt `id` (default: the focus) as one link message.
function LK.Share(id)
  local built, why = LK.Build(ns.FarmHunt.State(id))
  return ns.Share.OpenLink(built or { err = why }, "huntlink.hint", "huntlink.err.")
end

-- Viewer ----------------------------------------------------------------------------------------------------

local view

local function take()
  local data = view and view.data
  if not data or data.taken then
    return
  end
  local action, state = ns.FarmHunt.Import(data.shared)
  if action == "cap" then
    return
  end
  data.taken = true
  view.take:Disable()
  W.SetText(view.take.label, "huntlink.taken")
  local name = data.name
  if action == "add" then
    ns.Notify(fmt("huntlink.added", name), "success")
  elseif action == "goal" or action == "goalAll" then
    ns.Notify(fmt("huntlink.raised", name, state and state.goal or 0), "success")
  elseif action == "enable" then
    ns.Notify(fmt("huntlink.enabled", name), "success")
  else
    ns.Notify(fmt("huntlink.focused", name), "info")
  end
end

local function build()
  if view then
    return view
  end
  local d = ns.Dialogs.Create("ForeverGuidesHuntLinkView", VIEW_W, VIEW_H)
  view = d
  d.author = W.Text(d, { role = "ui", color = "textSecondary" })
  d.author:SetPoint("TOPLEFT", 16, -44)
  d.author:SetPoint("RIGHT", -16, 0)
  d.name = W.Text(d, { role = "h3", family = "heading" })
  d.name:SetPoint("TOPLEFT", d.author, "BOTTOMLEFT", 0, -14)
  d.name:SetPoint("RIGHT", -16, 0)
  d.goal = W.Text(d, { role = "ui", color = "text" })
  d.goal:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -6)
  d.note = W.Text(d, { role = "small", color = "textSecondary", wrap = true })
  d.note:SetPoint("TOPLEFT", d.goal, "BOTTOMLEFT", 0, -14)
  d.note:SetPoint("RIGHT", -16, 0)
  d.take = W.Button(d, { key = "huntlink.take", variant = "primary", width = 230, onClick = take })
  d.take:SetPoint("BOTTOMRIGHT", -16, 14)
  d.close = W.Action(d, {
    label = "act.close",
    icon = "close",
    tooltip = "common.close",
    width = 110,
    onClick = function()
      d:Hide()
    end,
  })
  d.close:SetPoint("RIGHT", d.take, "LEFT", -8, 0)
  return d
end

-- shared: already decoded and validated ({ itemId, goal, name }).
function LK.Show(sender, shared)
  local d = build()
  local name = ns.ItemSourcesData.ItemName(shared.itemId) or shared.name or tostring(shared.itemId)
  d.data = { sender = sender, shared = shared, name = name }
  local plan = HL.PlanImport(ns.FarmHunt.List(), shared)
  W.SetText(d.title, "huntlink.viewTitle")
  W.SetText(d.author, nil, fmt("huntlink.from", sender))
  W.SetText(d.name, nil, name)
  W.SetText(d.goal, nil, shared.goal and fmt("huntlink.goal", shared.goal) or L["huntlink.noGoal"])
  W.SetText(d.note, "huntlink.note." .. plan)
  W.SetText(d.take.label, "huntlink.take")
  if plan == "cap" then
    d.take:Disable()
  else
    d.take:Enable()
  end
  d:Show()
  return d
end

NL.RegisterKind(LK.LETTER, {
  token = LK.TOKEN,
  link = LK.LINK,
  label = "huntlink.label",
  prefix = "huntlink",
  untitled = "huntlink.untitled",
  decode = function(code, hash)
    local shared, why = LK.Decode(code, hash)
    if not shared then
      return nil, why
    end
    return shared
  end,
  show = function(sender, shared)
    LK.Show(sender, shared)
  end,
})
