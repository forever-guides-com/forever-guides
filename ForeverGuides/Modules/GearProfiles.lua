-- Gear sets of the gear bar: named sets of worn items for any subset of the slots (at most twenty per
-- character, rules in Modules/GearProfileLogic.lua) kept in ForeverGuidesCharDB.gearProfiles. A set goes on
-- through GearSwap.Equip, one swap after the other out of combat (the plan is made again after each step
-- because items move), queued in a fight. A small menu opens from the button at the edge of the bar; /fg
-- gearset works the same from chat. The set bar (Modules/GearSetBar.lua) shows the sets as buttons.
-- API (ns.GearSets = ns.GearProfiles): List(), Get(id), SaveFromEquipped(name, slots), Create(name, items),
-- Where(set), Check(), Update(id, patch),
-- Import(read) (a received set), Delete(id or name), Apply(id or name), IsActive(id), Rename(old, new), Save(name, scope), Slash(rest),
-- Attach(list), Menu(). Event FG_GEARSETS_CHANGED after every change of the list.
local _, ns = ...

local GB, GSW, P = ns.GearBarLogic, ns.GearSwap, ns.GearProfileLogic
local Pr = {}
ns.GearProfiles = Pr
ns.GearSets = Pr

local STEP_DELAY = 0.5
local MAX_STEPS = 25
local ROW, ROW_GAP, MENU_WIDTH = 22, 2, 220

ns.AddLocale("enUS", {
  ["gearprof.button"] = "Gear profiles",
  ["gearprof.button.tip"] = "Opens the menu to save, load and delete whole outfits.",
  ["gearprof.hint"] = "Click: put on. Right click: rename.",
  ["gearprof.none"] = "No profile saved yet.",
  ["gearprof.saveBar"] = "Save the slots of the bar",
  ["gearprof.saveAll"] = "Save all slots",
  ["gearprof.delete"] = "Delete",
  ["gearprof.nameTitle"] = "Profile name",
  ["gearprof.nameLabel"] = "Name of the profile",
  ["gearprof.nameGo"] = "Save",
  ["gearprof.deleteTitle"] = "Delete profile",
  ["gearprof.deleteText"] = "Delete this gear profile?",
  ["gearprof.saved"] = "Profile %s saved.",
  ["gearprof.deleted"] = "Profile %s deleted.",
  ["gearprof.renamed"] = "Profile %s renamed to %s.",
  ["gearprof.on"] = "Profile %s is on.",
  ["gearprof.queued"] = "Profile %s waits until the fight is over.",
  ["gearprof.missing"] = "Profile %s: %d item(s) not in your bags.",
  ["gearprof.unknown"] = "No profile called %s.",
  ["gearprof.full"] = "You can keep %d profiles. Delete one first.",
  ["gearprof.badName"] = "Give the profile a name.",
  ["gearprof.empty"] = "No worn items to save.",
  ["gearprof.exists"] = "A profile with that name exists already.",
  ["gearprof.failed"] = "Profile %s stopped, an item cannot go on right now.",
  ["gearprof.list"] = "Profiles: %s",
  ["gearprof.usage"] = "/fg gearset <name> | save <name> | saveall <name> | delete <name> | list | check | items <slot> | spec",
  ["gearprof.check"] = "Set %s: %d worn, %d in the bags, %d missing%s",
  ["gearprof.items.head"] = "Slot %d: %d items listed, %d left out, %d still loading.",
  ["gearprof.items.listed"] = "Listed: %s%s",
  ["gearprof.items.left"] = "Left out (%s): %s",
  ["gearprof.items.usage"] = "/fg gearset items <slot number 1-19>",
})
ns.AddLocale("deDE", {
  ["gearprof.button"] = "Ausrüstungsprofile",
  ["gearprof.button.tip"] = "Öffnet das Menü zum Speichern, Laden und Löschen ganzer Outfits.",
  ["gearprof.hint"] = "Klick: anlegen. Rechtsklick: umbenennen.",
  ["gearprof.none"] = "Noch kein Profil gespeichert.",
  ["gearprof.saveBar"] = "Plätze der Leiste speichern",
  ["gearprof.saveAll"] = "Alle Plätze speichern",
  ["gearprof.delete"] = "Löschen",
  ["gearprof.nameTitle"] = "Profilname",
  ["gearprof.nameLabel"] = "Name des Profils",
  ["gearprof.nameGo"] = "Speichern",
  ["gearprof.deleteTitle"] = "Profil löschen",
  ["gearprof.deleteText"] = "Dieses Ausrüstungsprofil löschen?",
  ["gearprof.saved"] = "Profil %s gespeichert.",
  ["gearprof.deleted"] = "Profil %s gelöscht.",
  ["gearprof.renamed"] = "Profil %s heißt jetzt %s.",
  ["gearprof.on"] = "Profil %s ist angelegt.",
  ["gearprof.queued"] = "Profil %s wartet, bis der Kampf vorbei ist.",
  ["gearprof.missing"] = "Profil %s: %d Item(s) nicht in deinen Taschen.",
  ["gearprof.unknown"] = "Es gibt kein Profil namens %s.",
  ["gearprof.full"] = "Du kannst %d Profile behalten. Lösche zuerst eines.",
  ["gearprof.badName"] = "Gib dem Profil einen Namen.",
  ["gearprof.empty"] = "Keine getragenen Items zum Speichern.",
  ["gearprof.exists"] = "Ein Profil mit diesem Namen gibt es schon.",
  ["gearprof.failed"] = "Profil %s angehalten, ein Item lässt sich gerade nicht anlegen.",
  ["gearprof.list"] = "Profile: %s",
  ["gearprof.usage"] = "/fg ausruestungsset <Name> | speichern <Name> | alles <Name> | loeschen <Name> | liste | pruefen | spec",
  ["gearprof.check"] = "Set %s: %d getragen, %d in den Taschen, %d fehlen%s",
  ["gearprof.items.head"] = "Slot %d: %d Items gelistet, %d ausgelassen, %d werden noch geladen.",
  ["gearprof.items.listed"] = "Gelistet: %s%s",
  ["gearprof.items.left"] = "Ausgelassen (%s): %s",
  ["gearprof.items.usage"] = "/fg ausruestungsset items <Slot-Nummer 1-19>",
})

local function after(delay, fn)
  local t = rawget(_G, "C_Timer")
  if type(t) == "table" and type(t.After) == "function" then
    t.After(delay, function()
      ns.Safe("GearProfiles.timer", fn)
    end)
  end
end

local function say(key, level, ...)
  ns.Notify(string.format(ns.L[key], ...), level or "info")
end

-- Storage ---------------------------------------------------------------------------------------------------------------

local menu, nameDialog, button
local buttons = {}
local fill

local function write(list)
  if ns.charDB then
    ns.charDB.gearProfiles = list
  end
  if menu and menu:IsShown() then
    fill()
  end
  ns.Emit("FG_GEARSETS_CHANGED")
end

-- The sets of this character. Profiles of the first version carry no id: they get one and are stored again once.
function Pr.List()
  local list, made = P.Clean(ns.charDB and ns.charDB.gearProfiles)
  if made and ns.charDB then
    ns.charDB.gearProfiles = list
  end
  return list
end

function Pr.Get(id)
  return (P.ById(Pr.List(), id))
end

function Pr.IsActive(id)
  local set = Pr.Get(id)
  return set ~= nil and P.IsActive(set, GSW.Equipped())
end

local function why(reason, name)
  if reason == "full" then
    say("gearprof.full", "warning", P.MAX)
  elseif reason == "name" then
    say("gearprof.badName", "warning")
  elseif reason == "empty" then
    say("gearprof.empty", "warning")
  elseif reason == "exists" then
    say("gearprof.exists", "warning")
  else
    say("gearprof.unknown", "warning", name or "")
  end
end

-- Saves the worn items of `slots` (nil = every slot) as the set `name` (an existing name is overwritten).
-- Returns the id, or nil and the reason.
function Pr.SaveFromEquipped(name, slots)
  local list, id = P.Save(Pr.List(), name, P.Snapshot(GSW.Equipped(), slots))
  if not list then
    why(id, name)
    return nil, id
  end
  write(list)
  say("gearprof.saved", "success", P.CleanName(name))
  return id
end

-- Saves a new set from chosen items { [slot] = itemId } (an existing name is overwritten). Returns the id, or nil
-- and the reason.
function Pr.Create(name, items)
  local list, id = P.Save(Pr.List(), name, items)
  if not list then
    why(id, name)
    return nil, id
  end
  write(list)
  say("gearprof.saved", "success", P.CleanName(name))
  return id
end

-- Adds a received set under a free name. Returns the id, or nil and the reason (the limit is said in the chat).
function Pr.Import(read)
  local list, id = ns.GearShareLogic.ImportSet(Pr.List(), read)
  if not list then
    why(id)
    return nil, id
  end
  write(list)
  say("gearprof.saved", "success", P.ById(list, id).name)
  return id
end

-- scope "bar" saves the slots of the bars, "all" every worn item. Returns true or false and the reason.
function Pr.Save(name, scope)
  local slots
  if scope ~= "all" then
    slots = GB.Clean(ns.db and ns.db.settings and ns.db.settings.gearBar).slots
  end
  local id, reason = Pr.SaveFromEquipped(name, slots)
  return id ~= nil, reason
end

-- patch: { name, icon (false = automatic), items }. Returns true, or false and the reason.
function Pr.Update(id, patch)
  local list, reason = P.Update(Pr.List(), id, patch)
  if not list then
    why(reason, id)
    return false, reason
  end
  write(list)
  return true
end

function Pr.Delete(key)
  local profile = P.Resolve(Pr.List(), key)
  local list, reason = P.Delete(Pr.List(), profile and profile.name or key)
  if not list then
    why(reason, key)
    return false, reason
  end
  write(list)
  say("gearprof.deleted", "info", profile.name)
  return true
end

function Pr.Rename(old, new)
  local profile = P.Resolve(Pr.List(), old)
  local list, reason = P.Rename(Pr.List(), profile and profile.name or old, new)
  if not list then
    why(reason, old)
    return false, reason
  end
  write(list)
  say("gearprof.renamed", "success", profile.name, P.CleanName(new))
  return true
end

-- Apply -----------------------------------------------------------------------------------------------------------------

local function plan(profile)
  return P.Plan(profile, { equipped = GSW.Equipped(), bag = GSW.ScanBags(), canDualWield = GSW.CanDualWield() })
end

local function finish(profile, result)
  if #result.missing > 0 then
    say("gearprof.missing", "warning", profile.name, #result.missing)
  else
    say("gearprof.on", "success", profile.name)
  end
end

-- Every remaining step into the queue of GearSwap (a fight or a cast forbids a swap now).
local function enqueue(profile, steps)
  for _, step in ipairs(steps) do
    pcall(GSW.Equip, step.slot, step.source)
  end
  say("gearprof.queued", "info", profile.name)
end

local function run(profile, guard)
  local result = plan(profile)
  local step = result.steps[1]
  if not step or guard >= MAX_STEPS then
    finish(profile, result)
    return
  end
  local ok, answer = pcall(GSW.Equip, step.slot, step.source)
  if ok and answer == true then
    after(STEP_DELAY, function()
      run(profile, guard + 1)
    end)
  elseif ok and answer == "queued" then
    enqueue(profile, { unpack(result.steps, 2) })
  else
    say("gearprof.failed", "warning", profile.name)
  end
end

-- Returns true when the set exists (it then goes on or waits), false and the reason otherwise. opts.skip =
-- { [slot] = true } leaves those slots out (the set bar changes the weapons through a secure macro). opts.noSpec
-- keeps a set that is linked to a talent group from switching the group (the group change put it on).
function Pr.Apply(key, opts)
  local profile = P.Resolve(Pr.List(), key)
  if not profile then
    why("missing", key)
    return false, "missing"
  end
  if not (opts and opts.noSpec) and ns.GearSpec then
    ns.GearSpec.BeforeApply(profile)
  end
  if opts and opts.skip then
    profile = P.Without(profile, opts.skip)
    if not next(profile.items) then
      return true
    end
  end
  if ns.InCombat() then
    enqueue(profile, plan(profile).steps)
    return true
  end
  run(profile, 0)
  return true
end

-- Where the items of a set are: worn in the right slot, somewhere else worn or in the bags, nowhere.
-- Returns { worn = n, bags = n, missing = { { slot, itemId } }, missingBy = { [slot] = true } }.
function Pr.Where(set)
  local equipped, bag = GSW.Equipped(), GSW.ScanBags()
  local have = {}
  for _, item in pairs(equipped) do
    have[item.itemId] = true
  end
  for _, item in ipairs(bag) do
    have[item.itemId] = true
  end
  local out = { worn = 0, bags = 0, missing = {}, missingBy = {} }
  for _, slot in ipairs(P.ORDER) do
    local id = set.items[slot]
    if id then
      if equipped[slot] and equipped[slot].itemId == id then
        out.worn = out.worn + 1
      elseif have[id] then
        out.bags = out.bags + 1
      else
        out.missing[#out.missing + 1] = { slot = slot, itemId = id }
        out.missingBy[slot] = true
      end
    end
  end
  return out
end

-- /fg gearset check: one line per set.
function Pr.Check()
  local list = Pr.List()
  if #list == 0 then
    say("gearprof.none")
    return
  end
  for _, set in ipairs(list) do
    local where = Pr.Where(set)
    local ids = {}
    for _, m in ipairs(where.missing) do
      ids[#ids + 1] = m.itemId
    end
    say(
      "gearprof.check",
      #ids > 0 and "warning" or "info",
      set.name,
      where.worn,
      where.bags,
      #ids,
      #ids > 0 and (" (" .. table.concat(ids, ", ") .. ")") or ""
    )
  end
end

-- Menu ------------------------------------------------------------------------------------------------------------------

local function askName(current, onDone)
  if not nameDialog then
    local d = ns.Dialogs.Create("ForeverGuidesGearProfileName", 380, 170)
    nameDialog = d
    d.label = ns.W.Text(d, { key = "gearprof.nameLabel", role = "ui" })
    d.label:SetPoint("TOPLEFT", 16, -48)
    d.name = ns.W.EditBox(d, {
      maxLetters = P.NAME_MAX,
      onEnter = function()
        d.go:Click()
      end,
    })
    d.name:SetPoint("TOPLEFT", 16, -68)
    d.name:SetPoint("RIGHT", -16, 0)
    d.go = ns.W.Button(d, { key = "gearprof.nameGo", variant = "primary", width = 130 })
    d.go:SetPoint("BOTTOMRIGHT", -16, 14)
  end
  local d = nameDialog
  ns.W.SetText(d.title, "gearprof.nameTitle")
  d.name.edit:SetText(current or "")
  d.go:SetScript(
    "OnClick",
    ns.Wrap("gearprofile-name", function()
      local name = d.name.edit:GetText()
      if onDone(name) ~= false then
        d:Hide()
      end
    end)
  )
  d:Show()
  d.name.edit:SetFocus()
end

local function newRow(parent)
  local row = CreateFrame("Button", nil, parent)
  row:RegisterForClicks("AnyUp")
  row:SetHeight(ROW)
  row.back = ns.W.Fill(row, "surface2", 0.0)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(ROW - 4, ROW - 4)
  row.icon:SetPoint("LEFT", 4, 0)
  row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  row.label = ns.W.Text(row, { role = "ui", justify = "LEFT" })
  row.label:SetPoint("LEFT", ROW + 4, 0)
  row.label:SetPoint("RIGHT", -26, 0)
  row.del = CreateFrame("Button", nil, row)
  row.del:SetSize(ROW - 4, ROW - 4)
  row.del:SetPoint("RIGHT", -2, 0)
  row.del.x = ns.W.Text(row.del, { text = "x", role = "ui", color = "textMuted", justify = "CENTER" })
  row.del.x:SetAllPoints()
  row:SetScript("OnEnter", function(self)
    self.back:SetAlpha(0.8)
    local tip = rawget(_G, "GameTooltip")
    if tip then
      pcall(function()
        tip:SetOwner(self, "ANCHOR_RIGHT")
        ns.W.Tooltip.Lift(tip, self)
        tip:SetText(ns.L["gearprof.hint"])
        tip:Show()
      end)
    end
  end)
  row:SetScript("OnLeave", function(self)
    self.back:SetAlpha(0)
    local tip = rawget(_G, "GameTooltip")
    if tip then
      pcall(tip.Hide, tip)
    end
  end)
  row:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then
      askName(self.profile, function(new)
        return (Pr.Rename(self.profile, new))
      end)
    else
      menu:Hide()
      Pr.Apply(self.profile)
    end
  end)
  row.del:SetScript("OnClick", function()
    local name = row.profile
    ns.Dialogs.Confirm("gearprof.deleteTitle", "gearprof.deleteText", function()
      Pr.Delete(name)
      Pr.Menu(true)
    end)
  end)
  return row
end

local function newAction(parent, key, scope)
  local b = CreateFrame("Button", nil, parent)
  b:SetHeight(ROW)
  b.label = ns.W.Text(b, { key = key, role = "ui", color = "textMuted", justify = "LEFT" })
  b.label:SetPoint("LEFT", 8, 0)
  b:SetScript("OnClick", function()
    askName("", function(name)
      local done, reason = Pr.Save(name, scope)
      return done or reason == "full"
    end)
  end)
  return b
end

function fill()
  local list = Pr.List()
  menu.rows = menu.rows or {}
  local y = -6
  for i = 1, P.MAX do
    menu.rows[i] = menu.rows[i] or newRow(menu)
    local row = menu.rows[i]
    local profile = list[i]
    if profile then
      row.profile = profile.name
      row.label:SetText(profile.name)
      row.icon:SetTexture(ns.GearSetsPanel.Icon(profile))
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, y)
      row:SetPoint("RIGHT", menu, "RIGHT", -6, 0)
      row:Show()
      y = y - ROW - ROW_GAP
    else
      row:Hide()
    end
  end
  menu.none:SetShown(#list == 0)
  if #list == 0 then
    y = y - ROW
  end
  for _, b in ipairs({ menu.saveBar, menu.saveAll }) do
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, y - 4)
    b:SetPoint("RIGHT", menu, "RIGHT", -6, 0)
    y = y - ROW - ROW_GAP
  end
  menu:SetSize(MENU_WIDTH, -y + 10)
end

local function buildMenu()
  menu = CreateFrame("Frame", "ForeverGuidesGearProfiles", rawget(_G, "UIParent"))
  menu:SetFrameStrata("DIALOG")
  menu:SetClampedToScreen(true)
  ns.W.Fill(menu, "surface2", 0.97)
  ns.W.Border(menu, "line", 0.8)
  menu.none = ns.W.Text(menu, { key = "gearprof.none", role = "ui", color = "textMuted", justify = "LEFT" })
  menu.none:SetPoint("TOPLEFT", 12, -12)
  menu.saveBar = newAction(menu, "gearprof.saveBar", "bar")
  menu.saveAll = newAction(menu, "gearprof.saveAll", "all")
  menu:Hide()
end

-- Opens or closes the menu; open = true opens it again (after a change).
function Pr.Menu(open)
  if not menu then
    buildMenu()
  end
  if menu:IsShown() and not open then
    menu:Hide()
    return
  end
  fill()
  menu:ClearAllPoints()
  if button and button:IsVisible() and button:GetLeft() then
    menu:SetPoint("BOTTOMLEFT", button, "TOPLEFT", 0, 4)
  else
    menu:SetPoint("CENTER", rawget(_G, "UIParent"), "CENTER", 0, 0)
  end
  menu:Show()
end

-- One cog button per bar that has the option "menu button" (the gear profiles menu itself exists once). A child of
-- the secure bar is created and placed out of combat only (Bar.Apply calls this); clicking it only opens the
-- plain menu frame. `list` holds { id, frame, vertical } per bar to show; every other button hides.
function Pr.Attach(list)
  local wanted = {}
  for _, item in ipairs(list or {}) do
    if item.frame then
      wanted[item.id] = true
      local btn = buttons[item.id]
      if not btn then
        btn = CreateFrame("Button", "ForeverGuidesGearProfilesButton" .. item.id, item.frame)
        btn:SetSize(18, 18)
        btn:RegisterForClicks("AnyUp")
        ns.W.Fill(btn, "surface2", 0.9)
        ns.W.Border(btn, "line", 0.6)
        btn.mark = ns.W.Glyph(btn, "gear", 12, "text")
        btn.mark:SetPoint("CENTER")
        btn:SetScript("OnClick", function(self)
          button = self
          Pr.Menu()
        end)
        btn:SetScript("OnEnter", function(self)
          local tip = rawget(_G, "GameTooltip")
          if tip then
            pcall(function()
              tip:SetOwner(self, "ANCHOR_RIGHT")
              ns.W.Tooltip.Lift(tip, self)
              tip:SetText(ns.L["gearprof.button"])
              tip:AddLine(ns.L["gearprof.button.tip"], 1, 1, 1, true)
              tip:Show()
            end)
          end
        end)
        btn:SetScript("OnLeave", function()
          local tip = rawget(_G, "GameTooltip")
          if tip then
            pcall(tip.Hide, tip)
          end
        end)
        buttons[item.id] = btn
      end
      if btn:GetParent() ~= item.frame then
        btn:SetParent(item.frame)
      end
      btn:ClearAllPoints()
      if item.vertical then
        btn:SetPoint("BOTTOM", item.frame, "TOP", 0, 2)
      else
        btn:SetPoint("RIGHT", item.frame, "LEFT", -2, 0)
      end
      btn:Show()
    end
  end
  for id, btn in pairs(buttons) do
    if not wanted[id] then
      btn:Hide()
    end
  end
end

-- /fg gearset items <slot>: what the set editor offers for a slot and why the other items are left out.
function Pr.Items(arg)
  local slot = tonumber(arg)
  if not (slot and slot >= 1 and slot <= 19 and slot == math.floor(slot)) then
    say("gearprof.items.usage", "warning")
    return
  end
  local list, report = ns.GearSwap.SetPickList(slot)
  say("gearprof.items.head", "info", slot, #list, #report.left, report.pending)
  local function label(e)
    return tostring(e.name or e.link or e.itemId)
  end
  local names = {}
  for _, e in ipairs(list) do
    names[#names + 1] = label(e) .. (e.worn and "*" or "")
  end
  if #names > 0 then
    say("gearprof.items.listed", "info", table.concat(names, ", "), "")
  end
  local byWhy, order = {}, {}
  for _, e in ipairs(report.left) do
    if not byWhy[e.why] then
      byWhy[e.why] = {}
      order[#order + 1] = e.why
    end
    table.insert(byWhy[e.why], tostring(e.link or e.itemId))
  end
  for _, reason in ipairs(order) do
    say("gearprof.items.left", "info", reason, table.concat(byWhy[reason], ", "))
  end
end

-- Chat ------------------------------------------------------------------------------------------------------------------

local VERBS = {
  save = "bar",
  speichern = "bar",
  saveall = "all",
  alles = "all",
}

function Pr.Slash(rest)
  rest = ns.U.trim(rest or "")
  local verb, arg = rest:match("^(%S+)%s*(.-)$")
  verb = verb and verb:lower() or ""
  if rest == "" then
    local names = {}
    for _, p in ipairs(Pr.List()) do
      names[#names + 1] = p.name
    end
    if #names == 0 then
      say("gearprof.none")
    else
      say("gearprof.list", "info", table.concat(names, ", "))
    end
    ns.Notify(ns.L["gearprof.usage"], "info")
  elseif VERBS[verb] then
    Pr.Save(arg, VERBS[verb])
  elseif verb == "delete" or verb == "loeschen" then
    Pr.Delete(arg)
  elseif verb == "list" or verb == "liste" then
    Pr.Slash("")
  elseif verb == "check" or verb == "pruefen" then
    Pr.Check()
  elseif verb == "items" then
    Pr.Items(arg)
  elseif verb == "spec" then
    ns.GearSpec.Probe()
  else
    Pr.Apply(rest)
  end
end
