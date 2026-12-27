-- The tab "Sets" of the page "Gear bars": left the list of gear sets (icon, name, worn mark) and "New set", right the
-- editor of the selected set: name, icon, one picture per equipment slot (a click lists every fitting item in the bags
-- and worn), take over the worn items, put the set on, delete. A slot without an item is not part of the set ("do not
-- change"). Every write goes through ns.GearSets, the page never touches a set directly. The icon comes from the
-- shared icon picker of the macro editor (Modules/MacroPickers.lua).
-- API (ns.GearSetsPanel): Build(view, grid) -> { frame, refresh, Select }, Split(parent) -> frame, left, right, Icon(set),
-- ItemIcons(set), Slots(set), Candidates(slot, set), SetItem(id, slot, itemId), UpdateFromWorn(id), PickIcon(id),
-- ClearIcon(id), ConfirmDelete(id, after).
local _, ns = ...
local W, L = ns.W, ns.L
local GP = ns.GearProfileLogic

local S = {}
ns.GearSetsPanel = S

ns.AddLocale("enUS", {
  ["gearsets.title"] = "Sets",
  ["gearsets.hint"] = "A set puts on the items you chose for its slots with one click.",
  ["gearsets.list"] = "Your sets",
  ["gearsets.count"] = "%d of %d sets",
  ["gearsets.empty"] = "No set yet.",
  ["gearsets.select"] = "Edit this set",
  ["gearsets.active"] = "worn",
  ["gearsets.new"] = "New set",
  ["gearsets.new.tip"] = "Starts a set. It is saved with the first item you choose.",
  ["gearsets.default"] = "Set %d",
  ["gearsets.edit"] = "Edit set",
  ["gearsets.edit.none"] = "Pick a set in the list or start a new one.",
  ["gearsets.name"] = "Name",
  ["gearsets.name.placeholder"] = "Name of the set",
  ["gearsets.name.tip"] = "Renames the set.",
  ["gearsets.slots.hint"] = "Click a slot to choose its item. A slot without an item stays as it is.",
  ["gearsets.slot.item"] = "Item: %s",
  ["gearsets.slot.empty"] = "Not part of the set. Click to choose an item.",
  ["gearsets.slot.missing"] = "Not in your bags.",
  ["gearsets.slot.fine"] = "Click to change the item.",
  ["gearsets.pick.title"] = "Item for %s",
  ["gearsets.pick.none"] = "Do not change this slot",
  ["gearsets.pick.empty"] = "No fitting items in your bags or worn.",
  ["gearsets.pick.more"] = "%d more items are not shown.",
  ["gearsets.pick.count"] = "%d items fit.",
  ["gearsets.pick.loading"] = " %d items are still loading.",
  ["gearsets.pick.worn"] = " (worn)",
  ["gearsets.pick.missing"] = " (not in your bags)",
  ["gearsets.takeover"] = "Take over worn items",
  ["gearsets.takeover.tip"] = "Saves the items you wear now in the slots of this set. A slot with nothing worn keeps its item. A new set takes every worn item.",
  ["gearsets.apply"] = "Put on now",
  ["gearsets.apply.tip"] = "Puts on the items of the set. In a fight the change waits until it is over.",
  ["gearsets.icon"] = "Choose icon",
  ["gearsets.icon.tip"] = "Opens the icon list. The items of the set come first, then all other icons.",
  ["gearsets.spec"] = "Talent group",
  ["gearsets.spec.tip"] = "Links the set to a talent group. Putting the set on switches to that group, switching the group puts the set on (both can be turned off in the settings of the gear bars).",
  ["gearsets.spec.none"] = "None",
  ["gearsets.spec.primary"] = "Primary",
  ["gearsets.spec.secondary"] = "Secondary",
  ["gearsets.spec.single"] = "This character has only one talent group.",
  ["gearsets.icon.auto"] = "Automatic icon",
  ["gearsets.icon.auto.tip"] = "Takes the icon of the set from its items again.",
  ["gearsets.icon.title"] = "Choose set icon",
  ["gearsets.icon.hint"] = "Click or Enter: choose. Up/Down, wheel: move\nThe items of the set come first",
  ["gearsets.delete"] = "Delete set",
  ["gearsets.delete.tip"] = "Deletes the set after you confirm. Set bars lose the button.",
  ["gearsets.delete.title"] = "Delete set",
  ["gearsets.delete.text"] = 'Delete the set "%s"?',
})
ns.AddLocale("deDE", {
  ["gearsets.title"] = "Sets",
  ["gearsets.hint"] = "Ein Set legt die Items an, die du für seine Plätze gewählt hast, mit einem Klick.",
  ["gearsets.list"] = "Deine Sets",
  ["gearsets.count"] = "%d von %d Sets",
  ["gearsets.empty"] = "Noch kein Set.",
  ["gearsets.select"] = "Dieses Set bearbeiten",
  ["gearsets.active"] = "angelegt",
  ["gearsets.new"] = "Neues Set",
  ["gearsets.new.tip"] = "Beginnt ein Set. Es wird mit dem ersten gewählten Item gespeichert.",
  ["gearsets.default"] = "Set %d",
  ["gearsets.edit"] = "Set bearbeiten",
  ["gearsets.edit.none"] = "Wähle ein Set in der Liste oder beginne ein neues.",
  ["gearsets.name"] = "Name",
  ["gearsets.name.placeholder"] = "Name des Sets",
  ["gearsets.name.tip"] = "Benennt das Set um.",
  ["gearsets.slots.hint"] = "Klick auf einen Platz wählt sein Item. Ein Platz ohne Item bleibt unverändert.",
  ["gearsets.slot.item"] = "Item: %s",
  ["gearsets.slot.empty"] = "Gehört nicht zum Set. Klick wählt ein Item.",
  ["gearsets.slot.missing"] = "Nicht in den Taschen.",
  ["gearsets.slot.fine"] = "Klick ändert das Item.",
  ["gearsets.pick.title"] = "Item für %s",
  ["gearsets.pick.none"] = "Platz nicht ändern",
  ["gearsets.pick.empty"] = "Keine passenden Items in den Taschen oder angelegt.",
  ["gearsets.pick.more"] = "%d weitere Items werden nicht gezeigt.",
  ["gearsets.pick.count"] = "%d passende Items.",
  ["gearsets.pick.loading"] = " %d Items werden noch geladen.",
  ["gearsets.pick.worn"] = " (angelegt)",
  ["gearsets.pick.missing"] = " (nicht in den Taschen)",
  ["gearsets.takeover"] = "Aktuelle Ausrüstung übernehmen",
  ["gearsets.takeover.tip"] = "Speichert die Items, die du jetzt trägst, in den Plätzen dieses Sets. Ein Platz ohne getragenes Item behält sein Item. Ein neues Set übernimmt alles, was du trägst.",
  ["gearsets.apply"] = "Jetzt anlegen",
  ["gearsets.apply.tip"] = "Legt die Items des Sets an. Im Kampf wartet der Wechsel, bis er vorbei ist.",
  ["gearsets.icon"] = "Symbol wählen",
  ["gearsets.icon.tip"] = "Öffnet die Symbolliste. Die Items des Sets stehen vorn, danach alle anderen Symbole.",
  ["gearsets.spec"] = "Skillung",
  ["gearsets.spec.tip"] = "Verknüpft das Set mit einer Skillung. Beim Anlegen des Sets wechselt die Skillung, bei einem Skillungswechsel wird das Set angelegt (beides lässt sich in den Einstellungen der Ausrüstungsleisten abschalten).",
  ["gearsets.spec.none"] = "Keine",
  ["gearsets.spec.primary"] = "Primär",
  ["gearsets.spec.secondary"] = "Sekundär",
  ["gearsets.spec.single"] = "Dieser Charakter hat nur eine Skillung.",
  ["gearsets.icon.auto"] = "Automatisches Symbol",
  ["gearsets.icon.auto.tip"] = "Nimmt das Symbol des Sets wieder von seinen Items.",
  ["gearsets.icon.title"] = "Set-Symbol wählen",
  ["gearsets.icon.hint"] = "Klick oder Enter: wählen. Hoch/Runter, Mausrad: bewegen\nDie Items des Sets stehen vorn",
  ["gearsets.delete"] = "Set löschen",
  ["gearsets.delete.tip"] = "Löscht das Set nach einer Bestätigung. Set-Leisten verlieren den Knopf.",
  ["gearsets.delete.title"] = "Set löschen",
  ["gearsets.delete.text"] = 'Das Set "%s" löschen?',
})

local CELL_W, CELL_H, ICON = 70, 62, 32
local LIST_W, GAP, SIDE_BY_SIDE = 250, 16, 640
local PICK_ROWS = 40

-- Layout helpers shared by the two tabs ----------------------------------------------------------------------------------

-- A column of controls with its own stack (the stack of a page view needs a scroll area, a column only a frame).
local function column(parent)
  local frame = CreateFrame("Frame", nil, parent)
  local col = { frame = frame, content = frame, height = 0 }
  col.stack = W.Stack({
    content = frame,
    GetHeight = function()
      return 0
    end,
    SetContentHeight = function(_, h)
      col.height = h
    end,
  }, 0)
  function col:Layout(width)
    frame:SetWidth(width)
    self.stack:Layout()
    frame:SetHeight(self.height)
    return self.height
  end
  return col
end

-- A frame with a list column on the left and an editor column on the right; one under the other on a narrow page.
function S.Split(parent)
  local ws = CreateFrame("Frame", nil, parent)
  local left, right = column(ws), column(ws)
  function ws:fgGridLayout(width)
    local wide = width >= SIDE_BY_SIDE
    local lh = left:Layout(wide and LIST_W or width)
    left.frame:ClearAllPoints()
    left.frame:SetPoint("TOPLEFT", ws, "TOPLEFT", 0, 0)
    local rh = right:Layout(wide and (width - LIST_W - GAP) or width)
    right.frame:ClearAllPoints()
    if wide then
      right.frame:SetPoint("TOPLEFT", ws, "TOPLEFT", LIST_W + GAP, 0)
    else
      right.frame:SetPoint("TOPLEFT", ws, "TOPLEFT", 0, -(lh + GAP))
    end
    local height = wide and math.max(lh, rh) or (lh + GAP + rh)
    ws:SetHeight(height)
    return height
  end
  return ws, left, right
end

-- Icons -----------------------------------------------------------------------------------------------------------------

local function iconOf(itemId)
  if not itemId then
    return nil
  end
  local c = rawget(_G, "C_Item")
  local f = type(c) == "table" and c.GetItemIconByID or rawget(_G, "GetItemIcon")
  if type(f) == "function" then
    local ok, icon = pcall(f, itemId)
    if ok and icon ~= nil and ns.ItemInfo.readable(icon) then
      return icon
    end
  end
end

-- The picture of a set: its own icon, else the one of its first weapon, trinket or other item.
function S.Icon(set)
  return set.icon or iconOf(GP.IconItem(set)) or ns.ICON_FALLBACK
end

-- The slots of a set in the order of the gear sets (the same everywhere it is listed).
function S.Slots(set)
  local out = {}
  for _, slot in ipairs(GP.ORDER) do
    if set.items[slot] then
      out[#out + 1] = slot
    end
  end
  return out
end

-- The icons of the items of a set without doubles, in the order that picks the automatic icon.
function S.ItemIcons(set)
  local out, seen = {}, {}
  for _, slot in ipairs(GP.ICON_ORDER) do
    local icon = iconOf(set.items[slot])
    if icon and not seen[icon] then
      seen[icon] = true
      out[#out + 1] = icon
    end
  end
  return out
end

-- Items ------------------------------------------------------------------------------------------------------------------

-- Every item that fits `slot`, in the bags and worn, by name: { id, name, link, quality, icon, worn, missing }.
-- The item the set holds for the slot is listed even when it is nowhere (missing = true).
function S.Candidates(slot, set)
  local ok, list, report = pcall(ns.GearSwap.SetPickList, slot)
  local out, seen = {}, {}
  for _, item in ipairs(ok and list or {}) do
    if not seen[item.itemId] then
      seen[item.itemId] = true
      out[#out + 1] = {
        id = item.itemId,
        link = item.link,
        name = item.name or ns.ItemInfo.name(item.itemId, nil, "item:" .. item.itemId),
        worn = item.worn == true,
      }
    end
  end
  out.pending = ok and report and report.pending or 0
  local want = set and set.items[slot]
  if want and not seen[want] then
    out[#out + 1] = { id = want, name = ns.ItemInfo.name(want, nil, "item:" .. want), missing = true }
  end
  for _, e in ipairs(out) do
    e.icon = iconOf(e.id)
    e.quality = not e.missing and ns.ItemInfo.quality(e.link or e.id) or nil
  end
  return out
end

-- Writes -----------------------------------------------------------------------------------------------------------------

-- Sets the item of one slot (itemId nil: the slot is not part of the set). Returns true, or false and the reason.
function S.SetItem(id, slot, itemId)
  local set = ns.GearSets.Get(id)
  if not set then
    return false, "missing"
  end
  return ns.GearSets.Update(id, { items = GP.SetSlot(set.items, slot, itemId) })
end

-- Takes over the worn items in the slots the set holds. A slot with nothing worn keeps its item.
function S.UpdateFromWorn(id)
  local set = ns.GearSets.Get(id)
  if not set then
    return nil, "missing"
  end
  local ok, reason = ns.GearSets.Update(id, { items = GP.TakeOver(set.items, ns.GearSwap.Equipped()) })
  return ok and id or nil, reason
end

function S.ClearIcon(id)
  return ns.GearSets.Update(id, { icon = false })
end

function S.PickIcon(id)
  local set = ns.GearSets.Get(id)
  local picker = ns.MacroUI and ns.MacroUI.OpenIconPicker
  if not set or not picker then
    return false
  end
  picker({
    plain = true,
    first = S.ItemIcons(set),
    current = set.icon,
    title = "gearsets.icon.title",
    hint = "gearsets.icon.hint",
    onPick = function(icon)
      if type(icon) == "number" then
        ns.GearSets.Update(id, { icon = icon })
      end
    end,
  })
  return true
end

function S.ConfirmDelete(id, after)
  local set = ns.GearSets.Get(id)
  if not set then
    return
  end
  ns.Dialogs.Confirm("gearsets.delete.title", nil, function()
    ns.GearSets.Delete(id)
    if after then
      after()
    end
  end, nil, { text = string.format(L["gearsets.delete.text"], set.name) })
end

-- The tab ----------------------------------------------------------------------------------------------------------------

-- grid: the { slot, row, column } cells of the character sheet of the page.
function S.Build(view, grid)
  local selected, draft, draftName, pickSlot = nil, false, "", nil
  local rows, cells, detail, bound, saved = {}, {}, {}, {}, {}
  local ws, left, right = S.Split(view.content)

  local function list()
    return ns.GearSets.List()
  end
  local function current()
    if draft then
      return nil
    end
    local sets = list()
    for _, set in ipairs(sets) do
      if set.id == selected then
        return set
      end
    end
    selected = sets[1] and sets[1].id
    return sets[1]
  end
  local function refresh()
    view.refresh()
  end
  local function uniqueName()
    local n = #list() + 1
    while GP.Find(list(), string.format(L["gearsets.default"], n)) do
      n = n + 1
    end
    return string.format(L["gearsets.default"], n)
  end
  local function created(id)
    if id then
      selected, draft, draftName = id, false, ""
    end
    refresh()
    return id
  end
  -- Writes one item: into the selected set, or as the first item of the new set.
  local function chooseItem(slot, itemId)
    local set = current()
    if set then
      S.SetItem(set.id, slot, itemId)
    elseif draft and itemId then
      local name = GP.CleanName(draftName) or uniqueName()
      if GP.Find(list(), name) then
        ns.Notify(L["gearprof.exists"], "warning")
        return
      end
      created(ns.GearSets.Create(name, { [slot] = itemId }))
    end
    pickSlot = nil
    refresh()
  end

  -- Left: the list.
  ns.AddHeading(left, "gearsets.list", { gap = 4 })
  local count = W.Text(left.content, { text = "", role = "small", color = "textSecondary" })
  left.stack:Add(count, { gap = 4 })
  local empty = W.Text(left.content, { key = "gearsets.empty", role = "small", color = "textSecondary", wrap = true })
  left.stack:Add(empty, { gap = 4 })
  for i = 1, GP.MAX do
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
        local set = list()[i]
        if set then
          selected, draft, pickSlot = set.id, false, nil
          refresh()
        end
      end,
    })
    row.pick:SetPoint("TOPLEFT", row, "TOPLEFT", 32, 0)
    row.pick:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
    row.pick:HookScript("OnEnter", function(self)
      ns.ShowTooltip(self, self.fgName(), L["gearsets.select"])
    end)
    row.pick:HookScript("OnLeave", ns.HideTooltip)
    row.check = W.Glyph(row.pick, "check", 14, "success")
    row.check:SetPoint("RIGHT", row.pick, "RIGHT", -8, 0)
    rows[i] = row
    left.stack:Add(row, { height = 30, gap = 4 })
  end
  local newSet = W.Button(left.content, {
    key = "gearsets.new",
    tooltip = "gearsets.new",
    tooltipText = "gearsets.new.tip",
    onClick = function()
      draft, draftName, pickSlot = true, uniqueName(), nil
      refresh()
    end,
  })
  newSet.fgId = "gearsets-new"
  left.stack:Add(newSet, { height = 28, gap = 4 })

  -- Right: the editor. Everything but the note is listed in `detail` and hidden while there is no set.
  local noneSelected =
    W.Text(right.content, { key = "gearsets.edit.none", role = "small", color = "textSecondary", wrap = true })
  right.stack:Add(noneSelected, { gap = 4 })
  local function add(item, opts)
    right.stack:Add(item, opts)
    detail[#detail + 1] = item
    return item
  end
  local function control(item, id, height, width)
    item.fgId = "gearsets-" .. id
    add(item, { height = height, width = width, gap = 6 })
    bound[#bound + 1] = item
    return item
  end
  local function button(id, variant, onClick)
    return control(
      W.Button(right.content, {
        key = "gearsets." .. id,
        variant = variant,
        width = 280,
        tooltip = "gearsets." .. id,
        tooltipText = "gearsets." .. id .. ".tip",
        onClick = onClick,
      }),
      id,
      28,
      280
    )
  end
  detail[#detail + 1] = ns.AddHeading(right, "gearsets.edit", { gap = 4 })
  control(
    W.EditBox(right.content, {
      placeholder = "gearsets.name.placeholder",
      tooltip = "gearsets.name",
      tooltipText = "gearsets.name.tip",
      maxLetters = GP.NAME_MAX,
      -- The name of a draft counts while typing: a click on a slot does not take the focus from the box.
      onChange = function(text)
        if draft then
          draftName = text
        end
      end,
      get = function()
        local set = current()
        return set and set.name or draftName
      end,
      set = function(text)
        local set = current()
        if set then
          if text ~= set.name then
            ns.GearSets.Update(set.id, { name = text })
          end
        else
          draftName = text
        end
      end,
    }),
    "name",
    28,
    280
  )
  local active = W.Text(right.content, { key = "gearset.active", role = "small", color = "success" })
  add(active, { gap = 4 })
  saved[#saved + 1] = button("icon", nil, function()
    local set = current()
    if set then
      S.PickIcon(set.id)
    end
  end)
  saved[#saved + 1] = button("icon.auto", nil, function()
    local set = current()
    if set then
      S.ClearIcon(set.id)
    end
  end)
  local SPEC_VALUES = { none = false, primary = 1, secondary = 2 }
  local specDrop = control(
    W.Dropdown(right.content, {
      key = "gearsets.spec",
      width = 240,
      options = {
        { value = "none", key = "gearsets.spec.none" },
        { value = "primary", key = "gearsets.spec.primary" },
        { value = "secondary", key = "gearsets.spec.secondary" },
      },
      tooltip = "gearsets.spec",
      tooltipText = "gearsets.spec.tip",
      get = function()
        local set = current()
        return set and (set.spec == 1 and "primary" or set.spec == 2 and "secondary") or "none"
      end,
      set = function(v)
        local set = current()
        if set and SPEC_VALUES[v] ~= nil then
          ns.GearSets.Update(set.id, { spec = SPEC_VALUES[v] })
        end
      end,
    }),
    "spec",
    46,
    240
  )
  saved[#saved + 1] = specDrop
  local specNote =
    W.Text(right.content, { key = "gearsets.spec.single", role = "small", color = "textMuted", wrap = true })
  add(specNote, { gap = 4 })
  add(
    W.Text(right.content, { key = "gearsets.slots.hint", role = "small", color = "textMuted", wrap = true }),
    { gap = 4 }
  )

  local sheet = CreateFrame("Frame", nil, right.content)
  sheet:SetSize(CELL_W * 4, CELL_H * 5)
  for _, g in ipairs(grid) do
    local slot = g[1]
    local cell = W.Action(sheet, {
      texture = ns.GearBar.SlotTexture(slot) or ns.ICON_FALLBACK,
      iconSize = ICON - 6,
      size = ICON,
      width = ICON,
      boxed = true,
      manual = true,
      onClick = function()
        pickSlot = pickSlot ~= slot and slot or nil
        refresh()
      end,
    })
    cell.row, cell.col = g[2], g[3]
    cell:SetPoint("TOPLEFT", sheet, "TOPLEFT", g[3] * CELL_W + (CELL_W - ICON) / 2, -g[2] * CELL_H)
    cell.fgName = function()
      return ns.GearBar.SlotName(slot)
    end
    cell.fgId = "gearsets-slot" .. slot
    cell.check = W.Glyph(cell, "check", 12, "success")
    cell.check:SetPoint("TOPRIGHT", cell, "TOPRIGHT", -1, -1)
    cell.warn = W.Glyph(cell, "close", 12, "danger")
    cell.warn:SetPoint("TOPRIGHT", cell, "TOPRIGHT", -1, -1)
    cell.caption = W.Text(
      sheet,
      { text = ns.GearBar.SlotName(slot), role = "micro", color = "textSecondary", justify = "CENTER", wrap = true }
    )
    cell.caption:SetPoint("TOP", cell, "BOTTOM", 0, -2)
    cell.caption:SetWidth(CELL_W - 4)
    cell:HookScript("OnEnter", function(self)
      local set = current()
      local id = set and set.items[slot]
      local lines
      if not id then
        lines = L["gearsets.slot.empty"]
      else
        local where = ns.GearSets.Where(set)
        lines = string.format(L["gearsets.slot.item"], ns.ItemInfo.name(id, nil, "item:" .. id))
          .. "\n"
          .. (where.missingBy[slot] and L["gearsets.slot.missing"] or L["gearsets.slot.fine"])
      end
      ns.ShowTooltip(self, ns.GearBar.SlotName(slot), lines)
    end)
    cell:HookScript("OnLeave", ns.HideTooltip)
    cells[slot] = cell
  end
  function sheet:fgGridLayout(width)
    local w = math.min(CELL_W, math.floor(width / 4))
    for _, cell in pairs(cells) do
      cell:ClearAllPoints()
      cell:SetPoint("TOPLEFT", sheet, "TOPLEFT", cell.col * w + (w - ICON) / 2, -cell.row * CELL_H)
      cell.caption:SetWidth(w - 4)
    end
    sheet:SetSize(w * 4, CELL_H * 5)
    return CELL_H * 5
  end
  add(sheet, { height = CELL_H * 5, width = CELL_W * 4, gap = 6 })

  -- The item list of the chosen slot.
  local pickHead = W.Text(right.content, { text = "", role = "ui", color = "heading", wrap = true })
  add(pickHead, { gap = 4 })
  local pickNone = W.Button(right.content, {
    key = "gearsets.pick.none",
    width = 280,
    onClick = function()
      if pickSlot then
        chooseItem(pickSlot, nil)
      end
    end,
  })
  pickNone.fgId = "gearsets-pick-none"
  add(pickNone, { height = 26, width = 280, gap = 2 })
  local pickNote = W.Text(right.content, { text = "", role = "small", color = "textSecondary", wrap = true })
  add(pickNote, { gap = 4 })
  local pickRows = {}
  for i = 1, PICK_ROWS do
    local row
    row = W.Button(right.content, {
      text = "",
      height = 24,
      manual = true,
      onClick = function()
        if pickSlot and row.entry then
          chooseItem(pickSlot, row.entry.id)
        end
      end,
    })
    row.fgId = "gearsets-pickrow" .. i
    add(row, { height = 24, gap = 2 })
    pickRows[i] = row
  end

  button("takeover", nil, function()
    local set = current()
    if set then
      S.UpdateFromWorn(set.id)
    elseif draft then
      local items = GP.TakeOver({}, ns.GearSwap.Equipped(), GP.ORDER)
      local name = GP.CleanName(draftName) or uniqueName()
      if GP.Find(list(), name) then
        ns.Notify(L["gearprof.exists"], "warning")
        return
      end
      created(ns.GearSets.Create(name, items))
    end
  end)
  saved[#saved + 1] = button("apply", "primary", function()
    local set = current()
    if set then
      ns.GearSets.Apply(set.id)
    end
  end)
  saved[#saved + 1] = button("delete", "danger", function()
    local set = current()
    if set then
      S.ConfirmDelete(set.id, function()
        selected, pickSlot = nil, nil
        refresh()
      end)
    end
  end)
  saved[#saved + 1] = control(
    ns.PageShare.Button(right.content, {
      size = 28,
      tooltip = "gearshare.set.btn",
      tooltipText = "gearshare.set.tip",
      onClick = function()
        local set = current()
        if set then
          ns.GearShare.ShareSet(set.id)
        end
      end,
    }),
    "share",
    28,
    28
  )
  view.stack:Add(ws, { gap = 0 })

  local panel = { frame = ws }
  function panel.Select(id)
    selected, draft = id, false
  end
  function panel.refresh()
    local sets = list()
    local set = current()
    local editing = set ~= nil or draft
    W.SetText(count, nil, string.format(L["gearsets.count"], #sets, GP.MAX))
    empty:SetShown(#sets == 0)
    for i, row in ipairs(rows) do
      local s = sets[i]
      row:SetShown(s ~= nil)
      if s then
        local isActive = ns.GearSets.IsActive(s.id)
        W.SetText(row.pick.label, nil, s.name)
        row.pick.fgName = function()
          return isActive and (s.name .. " (" .. L["gearsets.active"] .. ")") or s.name
        end
        row.pick:SetSelected(set ~= nil and s.id == set.id)
        row.check:SetShown(isActive)
        row.icon:SetTexture(S.Icon(s))
      end
    end
    noneSelected:SetShown(not editing)
    for _, item in ipairs(detail) do
      item:SetShown(editing)
    end
    for _, item in ipairs(saved) do
      item:SetShown(set ~= nil)
    end
    local single = set ~= nil and ns.GearSpec.Count() == 1
    specDrop:SetShown(set ~= nil and not single)
    specNote:SetShown(single)
    local items = set and set.items or {}
    local where = set and ns.GearSets.Where(set) or { missingBy = {} }
    for slot, cell in pairs(cells) do
      local id = items[slot]
      local missing = id ~= nil and where.missingBy[slot] == true
      cell:SetIcon(iconOf(id) or ns.GearBar.SlotTexture(slot) or ns.ICON_FALLBACK)
      cell.icon:SetDesaturated(id == nil or missing)
      if missing then
        cell.icon:SetVertexColor(1, 0.3, 0.3)
      else
        cell.icon:SetVertexColor(1, 1, 1)
      end
      cell:SetSelected(pickSlot == slot)
      cell.check:SetShown(id ~= nil and not missing)
      cell.warn:SetShown(missing)
    end
    -- the list of the chosen slot
    local entries = pickSlot and S.Candidates(pickSlot, set) or {}
    pickHead:SetShown(editing and pickSlot ~= nil)
    pickNone:SetShown(editing and pickSlot ~= nil)
    if pickSlot then
      W.SetText(pickHead, nil, string.format(L["gearsets.pick.title"], ns.GearBar.SlotName(pickSlot)))
    end
    local note = ""
    if pickSlot then
      note = #entries == 0 and L["gearsets.pick.empty"] or string.format(L["gearsets.pick.count"], #entries)
      if #entries > PICK_ROWS then
        note = note .. " " .. string.format(L["gearsets.pick.more"], #entries - PICK_ROWS)
      end
      if (entries.pending or 0) > 0 then
        note = note .. string.format(L["gearsets.pick.loading"], entries.pending)
      end
    end
    W.SetText(pickNote, nil, note)
    pickNote:SetShown(editing and note ~= "")
    for i, row in ipairs(pickRows) do
      local e = entries[i]
      row.entry = e
      row:SetShown(editing and e ~= nil)
      if e then
        local tag = (e.missing and L["gearsets.pick.missing"]) or (e.worn and L["gearsets.pick.worn"]) or ""
        local icon = e.icon and ("|T" .. e.icon .. ":16|t ") or ""
        W.SetText(row.label, nil, icon .. ns.ItemInfo.ColorName(e.name, e.quality) .. tag)
        W.SetColor(row.label, e.missing and "textMuted" or "text")
        row.fgName = function()
          return e.name .. tag
        end
        row:SetSelected(set ~= nil and set.items[pickSlot] == e.id)
      end
    end
    active:SetShown(set ~= nil and ns.GearSets.IsActive(set.id))
    for _, item in ipairs(bound) do
      if item.Refresh and item:IsShown() then
        item:Refresh()
      end
    end
  end
  return panel
end
