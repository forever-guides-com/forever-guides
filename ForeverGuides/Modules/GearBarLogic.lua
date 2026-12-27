-- Rules of the gear bar without the game: cleaned settings, the layout of the bar and of the flyout,
-- visibility and alpha by mode, and the decision when a "ready" alert fires. Modules/GearBar.lua draws it.
local _, ns = ...

local GB = {}
ns.GearBarLogic = GB

GB.MIN_COOLDOWN = 5
GB.FIRST_SLOT, GB.LAST_SLOT = 1, 19
GB.GAP = 4
GB.SHOW = { "always", "combat", "idle", "hidden" }
GB.DIRS = { "up", "down", "left", "right" }
-- "both": hover and click open the list; "click": hover does not (a saved "hover" of an older version reads as "both").
GB.OPEN = { "both", "click" }
-- Left click on a slot button: "auto" uses an item with a use effect and opens the list for the others, "use" always uses.
GB.LEFT = { "auto", "use" }
-- Trinkets are used on a left click whatever the detection says (a trinket without a use effect does nothing).
GB.TRINKET_SLOTS = { [13] = true, [14] = true }
GB.MOUNT_SLOTS = { 13, 14 }
-- Slots that get a key binding for "use" (Bindings.xml lists the same ones).
GB.USE_SLOTS = { 1, 6, 8, 10, 13, 14, 15, 16, 17 }

-- Bars one character sees (the global ones plus its own); the account list may hold more bars in total.
GB.MAX_BARS = 8
-- "global": every character shows it (each can switch it off for itself), "char": only the character that owns it.
GB.SCOPES = { "char", "global" }
GB.MAX_OWNER = 64
-- "slots": one button per equipment slot; "sets": one button per gear set (Modules/GearSetBar.lua).
GB.KINDS = { "slots", "sets" }
GB.MAX_SETS = 20
GB.MAX_NAME = 24
GB.DEFAULT_SLOTS = { 13, 14 }

-- What one bar carries. The lists (bars, slots) are not in the Store defaults, the store would fill a list
-- index by index: missing = computed default, see CleanBars.
GB.BAR_DEFAULTS = {
  name = "",
  vertical = false,
  scale = 100,
  size = 36,
  locked = false,
  menuButton = false,
  show = "always",
  alphaCombat = 100,
  alphaIdle = 100,
  open = "both",
  left = "auto",
  dir = "up",
  cols = 1,
}

GB.DEFAULTS = {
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
}

local function member(list, v, fallback)
  for _, x in ipairs(list) do
    if x == v then
      return v
    end
  end
  return fallback
end

local function num(v, lo, hi, fallback)
  v = tonumber(v)
  if v == nil or v ~= v then
    return fallback
  end
  return math.max(lo, math.min(hi, math.floor(v + 0.5)))
end

local function flag(v, fallback)
  if type(v) == "boolean" then
    return v
  end
  return fallback
end

-- Slot ids in ascending order, each once, 1..19 only.
function GB.CleanSlots(list, fallback)
  if type(list) ~= "table" then
    return { unpack(fallback) }
  end
  local seen, out = {}, {}
  for _, v in pairs(list) do
    v = tonumber(v)
    if v and v == math.floor(v) and v >= GB.FIRST_SLOT and v <= GB.LAST_SLOT and not seen[v] then
      seen[v] = true
      out[#out + 1] = v
    end
  end
  table.sort(out)
  return out
end

GB.MAX_PICK_IDS = 200

-- { [itemId] = true } of the positive whole numbers of a stored set.
local function idSet(raw)
  local out, n = {}, 0
  if type(raw) ~= "table" then
    return out
  end
  for id, on in pairs(raw) do
    id = tonumber(id)
    if
      on == true
      and id
      and id == math.floor(id)
      and id > 0
      and id < 2 ^ 31
      and not out[id]
      and n < GB.MAX_PICK_IDS
    then
      out[id] = true
      n = n + 1
    end
  end
  return out
end

-- The item selection of a bar: { [slot] = { mode = "all" | "only", only = { [itemId] = true }, hide = {...} } }.
-- "all" lists every fitting item except `hide`, "only" lists the ticked ones. A slot without a choice is left out.
function GB.CleanPick(raw)
  local out = {}
  if type(raw) ~= "table" then
    return out
  end
  for slot, p in pairs(raw) do
    slot = tonumber(slot)
    if slot and slot == math.floor(slot) and slot >= GB.FIRST_SLOT and slot <= GB.LAST_SLOT and type(p) == "table" then
      local entry = { mode = p.mode == "only" and "only" or "all", only = idSet(p.only), hide = idSet(p.hide) }
      if entry.mode == "only" or next(entry.only) ~= nil or next(entry.hide) ~= nil then
        out[slot] = entry
      end
    end
  end
  return out
end

-- The choice for `slot` of a cleaned bar (a default one without a stored choice).
function GB.PickOf(spec, slot)
  return spec and spec.pick and spec.pick[slot] or { mode = "all", only = {}, hide = {} }
end

-- New cleaned `pick` with the mode of `slot` set.
function GB.PickMode(pick, slot, mode)
  local raw = GB.CleanPick(pick)
  local entry = GB.PickOf({ pick = raw }, slot)
  raw[slot] = { mode = mode, only = entry.only, hide = entry.hide }
  return GB.CleanPick(raw)
end

-- New cleaned `pick` with the item flipped for the mode of the slot: in "all" the item is hidden or shown again,
-- in "only" it is added to or taken from the selection. Second value: true when the item is listed afterwards.
function GB.PickToggle(pick, slot, itemId)
  local raw = GB.CleanPick(pick)
  local entry = GB.PickOf({ pick = raw }, slot)
  local set = entry.mode == "only" and entry.only or entry.hide
  set[itemId] = not set[itemId] or nil
  raw[slot] = entry
  local listed = (entry.mode == "only") == (set[itemId] == true)
  return GB.CleanPick(raw), listed
end

local function cleanName(v)
  if type(v) ~= "string" then
    return ""
  end
  v = v:gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
  return v:sub(1, GB.MAX_NAME)
end

local function cleanId(v)
  if type(v) == "number" then
    v = tostring(v)
  end
  if type(v) == "string" and v:match("^[%w_%-]+$") and #v <= 16 then
    return v
  end
end

-- Set ids of a sets bar: valid, unique, in order.
local function cleanSets(raw)
  local out, seen = {}, {}
  for _, v in ipairs(type(raw) == "table" and raw or {}) do
    local id = cleanId(v)
    if id and not seen[id] and #out < GB.MAX_SETS then
      seen[id] = true
      out[#out + 1] = id
    end
  end
  return out
end

-- A character key "Name-Realm" as stored in the register of the account.
local function cleanOwner(v)
  if type(v) == "string" and #v >= 3 and #v <= GB.MAX_OWNER and v:find("%-") and not v:find("%c") then
    return v
  end
end

-- Scope and owner of a stored bar. A bar without a scope (stored before scopes existed) is global; a character bar
-- without a usable owner is global as well, so it never disappears.
local function scopeOf(raw)
  local owner = cleanOwner(raw.owner)
  if raw.scope == "char" and owner then
    return "char", owner
  end
  return "global", nil
end
GB.ScopeOf = scopeOf

local function cleanBar(raw, id, slots)
  local d = GB.BAR_DEFAULTS
  local kind = member(GB.KINDS, raw.kind, "slots")
  local scope, owner = scopeOf(raw)
  return {
    id = id,
    kind = kind,
    scope = scope,
    owner = owner,
    sets = kind == "sets" and cleanSets(raw.sets) or {},
    name = cleanName(raw.name),
    slots = slots,
    vertical = flag(raw.vertical, d.vertical),
    scale = num(raw.scale, 50, 200, d.scale),
    size = num(raw.size, 24, 64, d.size),
    locked = flag(raw.locked, d.locked),
    menuButton = flag(raw.menuButton, d.menuButton),
    show = member(GB.SHOW, raw.show, d.show),
    alphaCombat = num(raw.alphaCombat, 10, 100, d.alphaCombat),
    alphaIdle = num(raw.alphaIdle, 10, 100, d.alphaIdle),
    open = member(GB.OPEN, raw.open, d.open),
    left = member(GB.LEFT, raw.left, d.left),
    dir = member(GB.DIRS, raw.dir, d.dir),
    cols = num(raw.cols, 1, 6, d.cols),
    pick = GB.CleanPick(raw.pick),
  }
end

-- True when a left click uses the worn item. state is the use-effect detection: "yes", "no" or "unknown"; only an
-- item positively known to have no use effect in a non-trinket slot opens the list in "auto".
function GB.LeftUses(mode, slot, state)
  return mode == "use" or GB.TRINKET_SLOTS[slot] == true or state ~= "no"
end

-- The smallest "1", "2", ... that no bar of the list uses.
function GB.NextId(bars)
  local used = {}
  for _, b in ipairs(bars) do
    used[b.id] = true
  end
  local n = 1
  while used[tostring(n)] do
    n = n + 1
  end
  return tostring(n)
end

-- Whether two bars can be shown on the same character (a slot may sit on one of them only).
local function shares(a, b)
  return a.scope ~= "char" or b.scope ~= "char" or a.owner == b.owner
end

-- Whether a bar of `scope` and `owner` still fits: a character sees the global bars plus its own, at most MAX_BARS.
function GB.Fits(bars, scope, owner)
  local global, own, most = 0, {}, 0
  for _, b in ipairs(bars) do
    if b.scope == "char" then
      own[b.owner] = (own[b.owner] or 0) + 1
      most = math.max(most, own[b.owner])
    else
      global = global + 1
    end
  end
  if scope == "char" then
    return global + (own[owner] or 0) < GB.MAX_BARS
  end
  return global + most < GB.MAX_BARS
end

-- The bars of settings.gearBar, cleaned: ids unique, a slot on one bar per character only (the first bar that has it
-- wins; bars of different characters never compete), no character sees more than MAX_BARS bars. Without a stored
-- `bars` the single bar of the first version is read from the flat fields (slots, vertical, scale, ...) and falls
-- back to the two trinkets.
function GB.CleanBars(raw)
  raw = type(raw) == "table" and raw or {}
  local list = raw.bars
  local legacy = type(list) ~= "table"
  if legacy then
    list = { raw }
  end
  local entries, ids, kept = {}, {}, {}
  for _, entry in ipairs(list) do
    entry = type(entry) == "table" and entry or {}
    local scope, owner = scopeOf(entry)
    if GB.Fits(kept, scope, owner) then
      kept[#kept + 1] = { scope = scope, owner = owner }
      local id = legacy and "1" or cleanId(entry.id)
      if id and ids[id] then
        id = nil
      end
      if id then
        ids[id] = true
      end
      entries[#entries + 1] = { raw = entry, id = id }
    end
  end
  local bars, taken = {}, {}
  for _, e in ipairs(entries) do
    local id = e.id
    if not id then
      local n = 1
      while ids[tostring(n)] do
        n = n + 1
      end
      id = tostring(n)
      ids[id] = true
    end
    local scope, owner = scopeOf(e.raw)
    local slots = {}
    if e.raw.kind ~= "sets" then
      for _, s in ipairs(GB.CleanSlots(e.raw.slots, legacy and GB.DEFAULT_SLOTS or {})) do
        local free = true
        for _, t in ipairs(taken[s] or {}) do
          free = free and not shares(t, { scope = scope, owner = owner })
        end
        if free then
          taken[s] = taken[s] or {}
          taken[s][#taken[s] + 1] = { scope = scope, owner = owner }
          slots[#slots + 1] = s
        end
      end
    end
    bars[#bars + 1] = cleanBar(e.raw, id, slots)
  end
  return bars
end

-- Copies of `bars` without `slots` on the bars that can show up next to `keep` (another bar than keep.id).
local function without(bars, slots, keep)
  local gone = {}
  for _, s in ipairs(slots) do
    gone[s] = true
  end
  local out = {}
  for _, b in ipairs(bars) do
    local copy = {}
    for k, v in pairs(b) do
      copy[k] = v
    end
    if b.id ~= keep.id and shares(b, keep) then
      copy.slots = {}
      for _, s in ipairs(b.slots) do
        if not gone[s] then
          copy.slots[#copy.slots + 1] = s
        end
      end
    end
    out[#out + 1] = copy
  end
  return out
end

-- Edits on a cleaned list; each returns the new cleaned list (and a second value) or nil and the reason.
-- Slots a bar takes are removed from the other bars of the same audience: the explicit choice wins over the order.
function GB.PatchBar(bars, id, patch)
  local list = {}
  local target
  for _, b in ipairs(bars) do
    list[#list + 1] = b
    target = b.id == id and b or target
  end
  if not target then
    return nil, "unknown"
  end
  local merged = {}
  for k, v in pairs(target) do
    merged[k] = v
  end
  for k, v in pairs(patch) do
    if k ~= "id" then
      merged[k] = v
    end
  end
  local scope, owner = scopeOf(merged)
  if scope ~= target.scope or owner ~= target.owner then
    -- A bar that becomes visible to more characters has to fit their lists.
    local rest = {}
    for _, b in ipairs(bars) do
      if b.id ~= id then
        rest[#rest + 1] = b
      end
    end
    if not GB.Fits(rest, scope, owner) then
      return nil, "full"
    end
  end
  if merged.kind ~= "sets" and (type(patch.slots) == "table" or scope ~= target.scope or owner ~= target.owner) then
    list = without(list, GB.CleanSlots(merged.slots, {}), { id = id, scope = scope, owner = owner })
  end
  for i, b in ipairs(list) do
    if b.id == id then
      list[i] = merged
    end
  end
  return GB.CleanBars({ bars = list }), id
end

function GB.AddBar(bars, spec)
  spec = type(spec) == "table" and spec or {}
  local scope, owner = scopeOf(spec)
  if not GB.Fits(bars, scope, owner) then
    return nil, "full"
  end
  local id = cleanId(spec.id)
  for _, b in ipairs(bars) do
    if b.id == id then
      id = nil
    end
  end
  id = id or GB.NextId(bars)
  local list = spec.kind == "sets" and bars
    or without(bars, GB.CleanSlots(spec.slots, {}), { id = id, scope = scope, owner = owner })
  local new = {}
  for k, v in pairs(spec) do
    new[k] = v
  end
  new.id = id
  list[#list + 1] = new
  return GB.CleanBars({ bars = list }), id
end

-- Adds a received bar without touching any existing bar: the bars before it keep their slots (CleanBars lets the
-- earlier bar win), so the new bar loses the slots that are already taken. Returns the new list, the id and the
-- slots dropped from the new bar; or nil and "full" | "empty" (a slot bar that has nothing left).
function GB.ImportBar(bars, spec)
  spec = type(spec) == "table" and spec or {}
  local scope, owner = scopeOf(spec)
  if not GB.Fits(bars, scope, owner) then
    return nil, "full"
  end
  local id = GB.NextId(bars)
  local list = {}
  for _, b in ipairs(bars) do
    list[#list + 1] = b
  end
  local new = {}
  for k, v in pairs(spec) do
    new[k] = v
  end
  new.id = id
  list[#list + 1] = new
  local out = GB.CleanBars({ bars = list })
  local added = out[#out]
  if not added or added.id ~= id then
    return nil, "full"
  end
  local kept = {}
  for _, s in ipairs(added.slots) do
    kept[s] = true
  end
  local dropped = {}
  if spec.kind ~= "sets" then
    for _, s in ipairs(GB.CleanSlots(spec.slots, {})) do
      if not kept[s] then
        dropped[#dropped + 1] = s
      end
    end
    if #added.slots == 0 then
      return nil, "empty"
    end
  end
  return out, id, dropped
end

function GB.RemoveBar(bars, id)
  local list = {}
  for _, b in ipairs(bars) do
    if b.id ~= id then
      list[#list + 1] = b
    end
  end
  if #list == #bars then
    return nil, "unknown"
  end
  return GB.CleanBars({ bars = list }), id
end

-- The bar that holds `slot` and its position in the list.
function GB.BarOfSlot(bars, slot)
  for i, b in ipairs(bars) do
    for _, s in ipairs(b.slots) do
      if s == slot then
        return b, i
      end
    end
  end
end

-- Scope ---------------------------------------------------------------------------------------------------------

-- Whether a bar is switched on for the character `charKey`: a character bar only for its owner, a global bar unless
-- the character switched it off (`off` = { [barId] = true }, kept in the character store).
function GB.IsActive(bar, charKey, off)
  if bar.scope == "char" then
    return charKey ~= nil and bar.owner == charKey
  end
  return not (type(off) == "table" and off[bar.id] == true)
end

-- Bars the character can see on its page: the global ones and its own.
function GB.Listed(bars, charKey)
  local out = {}
  for _, b in ipairs(bars) do
    if b.scope ~= "char" or (charKey ~= nil and b.owner == charKey) then
      out[#out + 1] = b
    end
  end
  return out
end

-- Character bars of other characters (to copy one to this character).
function GB.Others(bars, charKey)
  local out = {}
  for _, b in ipairs(bars) do
    if b.scope == "char" and b.owner ~= charKey then
      out[#out + 1] = b
    end
  end
  return out
end

-- The bars that are drawn for the character.
function GB.Active(bars, charKey, off)
  local out = {}
  for _, b in ipairs(bars) do
    if GB.IsActive(b, charKey, off) then
      out[#out + 1] = b
    end
  end
  return out
end

-- Set by the module that knows the character: () -> { char = key | nil, off = { [barId] = true } }. GB.Clean reads
-- it when no view is passed, so every reader of the settings sees the bars of this character only.
GB.viewProvider = nil

-- A new bar spec with the look and content of `bar`, owned by `charKey` (copy of a character bar of someone else).
function GB.CopySpec(bar, charKey)
  local spec = {}
  for k, v in pairs(bar) do
    if k ~= "id" and k ~= "sets" then
      spec[k] = v
    end
  end
  spec.scope, spec.owner, spec.sets = "char", charKey, {}
  return spec
end

-- Cleaned settings: the global options plus `bars`. The flat fields of the first bar (slots of all bars,
-- vertical, scale, ...) stay readable for the code that does not care about bars. `view` ({ char, off }, see
-- GB.viewProvider) limits `bars` to the bars drawn for that character; `false` keeps every stored bar (the writers).
function GB.Clean(raw, view)
  local d = GB.DEFAULTS
  raw = type(raw) == "table" and raw or {}
  local bars = GB.CleanBars(raw)
  if view == nil and GB.viewProvider then
    view = GB.viewProvider()
  end
  if view then
    bars = GB.Active(bars, view.char, view.off)
  end
  local first = bars[1] or cleanBar({}, "1", {})
  local all = {}
  for _, b in ipairs(bars) do
    for _, s in ipairs(b.slots) do
      all[#all + 1] = s
    end
  end
  table.sort(all)
  return {
    enabled = flag(raw.enabled, d.enabled),
    bars = bars,
    slots = all,
    vertical = first.vertical,
    scale = first.scale,
    size = first.size,
    locked = first.locked,
    show = first.show,
    alphaCombat = first.alphaCombat,
    alphaIdle = first.alphaIdle,
    open = first.open,
    dir = first.dir,
    cols = first.cols,
    combatWeaponSwap = flag(raw.combatWeaponSwap, d.combatWeaponSwap),
    rotation = flag(raw.rotation, d.rotation),
    rotationRings = flag(raw.rotationRings, d.rotationRings),
    rotationMin = num(raw.rotationMin, 5, 300, d.rotationMin),
    -- The lists are not in the Store defaults (they would be filled index by index): none stored = empty.
    rotationPrio = ns.GearRotationLogic.CleanPrio(raw.rotationPrio),
    rotationItems = ns.GearRotationLogic.CleanItems(raw.rotationItems),
    mountSwap = flag(raw.mountSwap, d.mountSwap),
    mountSlot = member(GB.MOUNT_SLOTS, tonumber(raw.mountSlot), d.mountSlot),
    mountNoInstance = flag(raw.mountNoInstance, d.mountNoInstance),
    mountNoPvp = flag(raw.mountNoPvp, d.mountNoPvp),
    mountNoTarget = flag(raw.mountNoTarget, d.mountNoTarget),
    showProfessionItems = flag(raw.showProfessionItems, d.showProfessionItems),
    showFishingPoles = flag(raw.showFishingPoles, d.showFishingPoles),
    gatherGear = flag(raw.gatherGear, d.gatherGear),
    gatherHerbs = flag(raw.gatherHerbs, d.gatherHerbs),
    gatherMining = flag(raw.gatherMining, d.gatherMining),
    gatherSkinning = flag(raw.gatherSkinning, d.gatherSkinning),
    craftGear = flag(raw.craftGear, d.craftGear),
    argentSwap = flag(raw.argentSwap, d.argentSwap),
    argentSlot = member(GB.MOUNT_SLOTS, tonumber(raw.argentSlot), d.argentSlot),
    alertSoon = flag(raw.alertSoon, d.alertSoon),
    alertSoonSeconds = num(raw.alertSoonSeconds, 3, 60, d.alertSoonSeconds),
    alertChat = flag(raw.alertChat, d.alertChat),
    alertCenter = flag(raw.alertCenter, d.alertCenter),
    alertSound = flag(raw.alertSound, d.alertSound),
    alertFlash = flag(raw.alertFlash, d.alertFlash),
    setSwitchSpec = flag(raw.setSwitchSpec, d.setSwitchSpec),
    specSwitchSet = flag(raw.specSwitchSet, d.specSwitchSet),
  }
end

-- Layout --------------------------------------------------------------------------------------------------

-- Offsets of the buttons from the TOPLEFT of the bar (x right, y down as negative numbers) and its size.
function GB.Layout(count, size, vertical)
  local step = size + GB.GAP
  local out = {}
  for i = 1, count do
    out[i] = vertical and { x = 0, y = -(i - 1) * step } or { x = (i - 1) * step, y = 0 }
  end
  local n = math.max(count, 1)
  local long = n * size + (n - 1) * GB.GAP
  if vertical then
    return out, size, long
  end
  return out, long, size
end

-- Same offsets for the flyout. The first entry sits next to the button, the lines grow away from it;
-- `cols` is the number of entries in a line across the direction.
function GB.FlyoutLayout(count, cols, size, dir)
  local step = size + GB.GAP
  local across = math.max(1, math.min(cols, math.max(count, 1)))
  local lines = math.max(1, math.ceil(count / across))
  local acrossLen = across * step - GB.GAP
  local alongLen = lines * step - GB.GAP
  local horizontal = dir == "left" or dir == "right"
  local w, h = acrossLen, alongLen
  if horizontal then
    w, h = alongLen, acrossLen
  end
  local out = {}
  for i = 1, count do
    local pos, line = (i - 1) % across, math.floor((i - 1) / across)
    local p
    if dir == "up" then
      p = { x = pos * step, y = -(h - size - line * step) }
    elseif dir == "down" then
      p = { x = pos * step, y = -line * step }
    elseif dir == "right" then
      p = { x = line * step, y = -pos * step }
    else
      p = { x = w - size - line * step, y = -pos * step }
    end
    out[i] = p
  end
  return out, w, h
end

-- Offset of the BOTTOMLEFT of a flyout of size w x h from the BOTTOMLEFT of its button.
function GB.FlyoutOrigin(dir, bw, bh, w, h, gap)
  gap = gap or 2
  if dir == "down" then
    return 0, -(h + gap)
  elseif dir == "right" then
    return bw + gap, bh - h
  elseif dir == "left" then
    return -(w + gap), bh - h
  end
  return 0, bh + gap
end

-- Visibility -------------------------------------------------------------------------------------------------

-- Macro condition of the state driver that shows the bar. A driver for every mode keeps the visibility in
-- the secure environment, so it follows the fight without touching the protected bar from addon code.
function GB.Driver(show)
  if show == "combat" then
    return "[combat] show; hide"
  elseif show == "idle" then
    return "[combat] hide; show"
  elseif show == "hidden" then
    return "hide"
  end
  return "show"
end

function GB.Alpha(settings, inCombat)
  return (inCombat and settings.alphaCombat or settings.alphaIdle) / 100
end

-- Weapon lists for the fight ---------------------------------------------------------------------------------

-- Only a secure macro may change a weapon in a fight (/equipslot), so each weapon slot on the bar gets a
-- secure list that is filled out of combat (Modules/GearCombatList.lua).
GB.COMBAT_SLOTS = { 16, 17, 18 }
GB.COMBAT_MAX = 8
local TWO_HAND = "INVTYPE_2HWEAPON"

-- The weapon slots on the bar that get a list: bar and setting on, ascending.
function GB.CombatSlots(settings)
  local out = {}
  if not (settings.enabled and settings.combatWeaponSwap) then
    return out
  end
  local chosen = {}
  for _, s in ipairs(settings.slots) do
    chosen[s] = true
  end
  for _, slot in ipairs(GB.COMBAT_SLOTS) do
    if chosen[slot] then
      out[#out + 1] = slot
    end
  end
  return out
end

function GB.CombatMacro(slot, itemId)
  return "/equipslot " .. slot .. " item:" .. itemId
end

-- Entries of the list of `slot`: the worn item first (the way back in the same fight), then the bag items
-- that fit. Left out: items that ask to bind first (a macro cannot answer the dialog), a two-hand weapon for
-- the off hand, items worn in the partner slot and doubles. Each entry is { itemId, link, name, macro }.
function GB.CombatItems(slot, candidates, worn, limit)
  local out, seen = {}, {}
  limit = limit or GB.COMBAT_MAX
  local function add(item)
    local id = item.itemId
    if #out >= limit or type(id) ~= "number" or id <= 0 or id ~= math.floor(id) or seen[id] then
      return
    end
    seen[id] = true
    out[#out + 1] = { itemId = id, link = item.link, name = item.name, macro = GB.CombatMacro(slot, id) }
  end
  if type(worn) == "table" then
    add(worn)
  end
  for _, item in ipairs(candidates or {}) do
    local confirm = item.bindType == ns.GearSlotLogic.BIND_ON_EQUIP and item.bound ~= true
    if not (item.from or confirm or (slot == 17 and item.equipLoc == TWO_HAND)) then
      add(item)
    end
  end
  return out
end

-- Ready alert ---------------------------------------------------------------------------------------------------

-- entry: { itemId, endsAt } or nil. start/duration are numbers, or nil while the game keeps them secret.
-- Returns the new entry and whether the alert fires: a cooldown of at least MIN_COOLDOWN that was seen
-- running for this item is over.
function GB.NextAlert(entry, itemId, hasUse, start, duration, now)
  if not itemId or not hasUse then
    return nil, false
  end
  if not entry or entry.itemId ~= itemId then
    entry = { itemId = itemId }
  end
  if start == nil or duration == nil then
    return entry, false
  end
  if start > 0 and duration >= GB.MIN_COOLDOWN then
    return { itemId = itemId, endsAt = start + duration }, false
  end
  if entry.endsAt and now >= entry.endsAt - 0.5 then
    return { itemId = itemId }, true
  end
  -- A short global cooldown on top of a long one keeps the entry; a reset to zero drops it.
  return start > 0 and entry or { itemId = itemId }, false
end

-- Ready-soon warning: once per cooldown, `lead` seconds before it ends. entry: { itemId, endsAt, warned } or
-- nil; the other arguments as NextAlert. Returns the new entry and whether the warning fires. A cooldown that
-- is not longer than `lead` gives no warning (it would fire at the moment of the use).
function GB.NextSoon(entry, itemId, hasUse, start, duration, now, lead)
  if not itemId or not hasUse then
    return nil, false
  end
  if not entry or entry.itemId ~= itemId then
    entry = { itemId = itemId }
  end
  if start == nil or duration == nil then
    return entry, false
  end
  if start > 0 and duration >= GB.MIN_COOLDOWN then
    local endsAt = start + duration
    local same = entry.endsAt ~= nil and math.abs(entry.endsAt - endsAt) < 0.5
    local warned = same and entry.warned == true
    if not warned and duration > lead and now < endsAt and endsAt - now <= lead then
      return { itemId = itemId, endsAt = endsAt, warned = true }, true
    end
    return { itemId = itemId, endsAt = endsAt, warned = warned }, false
  end
  return start > 0 and entry or { itemId = itemId }, false
end

-- Modifier prefix of a secure attribute for a combination of Keys ("ctrl+alt" -> "alt-ctrl-"), the game's order.
function GB.ModifierPrefix(combo)
  local held = {}
  for part in tostring(combo):gmatch("[^+]+") do
    held[part] = true
  end
  local out = ""
  for _, m in ipairs({ "alt", "ctrl", "shift" }) do
    if held[m] then
      out = out .. m .. "-"
    end
  end
  return out
end
