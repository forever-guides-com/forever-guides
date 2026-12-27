-- Sharing a gear bar or a gear set in the chat, pure logic without WoW API. The content of a link is an exchange
-- string (ns.Strings) with the type "gearbar" or "gearset". A bar carries what it is made of (kind, slots, layout,
-- look, item choice), never its position, owner, scope or the ids of sets. A set carries name, icon and the item id
-- of every slot. Everything that arrives goes through the cleaners of GearBarLogic and GearProfileLogic, so a
-- received string never puts anything into the store that the own editors could not have written. The protocol
-- (link, transfer, hash, consent) lives in NoteLink.lua, the dialogs in GearShare.lua.
local _, ns = ...
local GB, P = ns.GearBarLogic, ns.GearProfileLogic

local GS = {
  KIND_BAR = "gearbar",
  KIND_SET = "gearset",
  LETTER_BAR = "B",
  LETTER_SET = "K",
  VERSION = 1,
  -- Largest exchange string a link carries (the limit of NoteLink for transferred content).
  MAX_CODE = 20 * 1024,
  -- Largest inflated size of a received string; a bar or a set stays far below.
  MAX_JSON = 262144,
}
ns.GearShareLogic = GS

-- The fields of a bar that are shared (the look and the content, no position, scope or owner).
local BAR_FIELDS = {
  "kind",
  "name",
  "slots",
  "vertical",
  "scale",
  "size",
  "menuButton",
  "show",
  "alphaCombat",
  "alphaIdle",
  "open",
  "left",
  "dir",
  "cols",
  "pick",
}

local function encode(kind, data)
  local code, why = ns.Strings.encode(kind, data)
  if not code then
    return nil, why == "LibDeflate missing" and "unavailable" or "encode"
  end
  if #code > GS.MAX_CODE then
    return nil, "tooLarge", #code
  end
  return code, nil, #code
end

-- Reads the envelope of a received string: the data table, or nil and "too-large" | "decode" | "type" | "version" |
-- "shape".
local function open(code, kind)
  if type(code) ~= "string" or code == "" or #code > GS.MAX_CODE then
    return nil, "too-large"
  end
  local env, why = ns.Strings.decode(code, GS.MAX_JSON)
  if not env then
    return nil, why == "too-large" and why or "decode"
  end
  if env.type ~= kind then
    return nil, "type"
  end
  if type(env.v) ~= "number" or env.v > ns.Strings.VERSION then
    return nil, "version"
  end
  local data = env.data
  if type(data) ~= "table" or (tonumber(data.gv) or 1) > GS.VERSION then
    return nil, type(data) == "table" and "version" or "shape"
  end
  return data
end

-- Bar ---------------------------------------------------------------------------------------------------------

-- Exchange string of a cleaned bar, or nil and "unavailable" | "encode" | "tooLarge".
function GS.EncodeBar(bar)
  if type(bar) ~= "table" then
    return nil, "missing"
  end
  local data = { gv = GS.VERSION }
  for _, key in ipairs(BAR_FIELDS) do
    data[key] = bar[key]
  end
  return encode(GS.KIND_BAR, data)
end

-- A received bar, cleaned: { spec = fields ready for GearBarLogic.AddBar (no id, no scope), kind, name, slots,
-- count }, or nil and the reason ("none" = nothing to show: a slots bar without any slot).
function GS.DecodeBar(code)
  local data, why = open(code, GS.KIND_BAR)
  if not data then
    return nil, why
  end
  local clean = GB.CleanBars({ bars = { data } })[1]
  if not clean then
    return nil, "shape"
  end
  if clean.kind == "slots" and #clean.slots == 0 then
    return nil, "none"
  end
  local spec = {}
  for _, key in ipairs(BAR_FIELDS) do
    spec[key] = clean[key]
  end
  spec.sets = {}
  return { spec = spec, kind = clean.kind, name = clean.name, slots = clean.slots, count = #clean.slots }
end

-- The spec of the imported bar for the character `owner`: a character bar, as every new bar.
function GS.BarSpec(read, owner)
  local spec = {}
  for k, v in pairs(read.spec) do
    spec[k] = v
  end
  spec.scope, spec.owner = "char", owner
  return spec
end

-- Set --------------------------------------------------------------------------------------------------------

-- Exchange string of a set { name, icon, items }, or nil and "unavailable" | "encode" | "tooLarge".
function GS.EncodeSet(set)
  if type(set) ~= "table" then
    return nil, "missing"
  end
  return encode(GS.KIND_SET, { gv = GS.VERSION, name = set.name, icon = set.icon, items = set.items })
end

-- A received set, cleaned: { name, icon, items = { [slot] = itemId }, count }, or nil and the reason ("none" = no
-- usable name or no item).
function GS.DecodeSet(code)
  local data, why = open(code, GS.KIND_SET)
  if not data then
    return nil, why
  end
  local list = P.Clean({ { id = "s1", name = data.name, icon = data.icon, items = data.items } })
  local set = list[1]
  if not set then
    return nil, "none"
  end
  local count = 0
  for _ in pairs(set.items) do
    count = count + 1
  end
  return { name = set.name, icon = set.icon, items = set.items, count = count }
end

-- A name no set of `list` has: "Name", "Name 2", ... within the length limit of a name.
function GS.UniqueName(list, name)
  local function free(candidate)
    candidate = P.CleanName(candidate)
    if not candidate then
      return false
    end
    for _, set in ipairs(list) do
      if set.name:lower() == candidate:lower() then
        return false
      end
    end
    return true
  end
  name = P.CleanName(name) or name
  if free(name) then
    return name
  end
  for n = 2, 99 do
    local suffix = " " .. n
    local candidate = P.CleanName(ns.MacroCore.truncateChars(name, P.NAME_MAX - #suffix) .. suffix)
    if candidate and free(candidate) then
      return candidate
    end
  end
  return name
end

-- The list with the received set added under a free name, or nil and "full". The second result is the id.
function GS.ImportSet(list, read)
  if #list >= P.MAX then
    return nil, "full"
  end
  local out, id = P.Save(list, GS.UniqueName(list, read.name), read.items)
  if not out then
    return nil, id
  end
  if P.ById(list, id) then
    return nil, "exists"
  end
  if read.icon then
    local patched = P.Update(out, id, { icon = read.icon })
    out = patched or out
  end
  return out, id
end

-- Title of the chat link: the name, a number marks the count.
function GS.Title(name, count)
  local text = tostring(name or ""):gsub("[%c|%[%]]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  return count and count > 0 and string.format("%s (%d)", text, count) or text
end
