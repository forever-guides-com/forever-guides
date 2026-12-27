-- Instance progress window, pure side (no frames, no client calls): which entries the window shows (wing
-- filter, rare section), clock and money formatting, the rule when the window is allowed and the saved
-- position. The window is Modules/InstanceRunWindow.lua, the run itself Modules/InstanceRun.lua.
local _, ns = ...

local WL = {}
ns.InstanceRunWindowLogic = WL

WL.COLUMNS = 5
WL.SCALE_MIN, WL.SCALE_MAX, WL.SCALE_STEP, WL.SCALE_DEFAULT = 70, 150, 5, 100
WL.DEFAULT_POSITION = { point = "TOPLEFT", rel = "TOPLEFT", x = 24, y = -220 }

-- Whether the window may show: settings is the settings table, kind the instance type ("party" or "raid"),
-- grouped whether the player is in a group. A missing switch counts as on, except the window itself (the defaults of the store).
function WL.Allowed(settings, kind, grouped)
  settings = type(settings) == "table" and settings or {}
  if settings.instRunWindow ~= true then
    return false
  end
  if kind == "raid" and settings.instRunRaids == false then
    return false
  end
  if not grouped and settings.instRunSolo == false then
    return false
  end
  return true
end

-- Window scale (1 = 100 %) from the saved percent, kept inside the slider range.
function WL.Scale(percent)
  if type(percent) ~= "number" or percent ~= percent then
    percent = WL.SCALE_DEFAULT
  end
  return math.max(WL.SCALE_MIN, math.min(WL.SCALE_MAX, percent)) / 100
end

-- Clock text: m:ss below an hour, h:mm:ss from then on.
function WL.FormatTime(seconds)
  seconds = math.max(0, math.floor(tonumber(seconds) or 0))
  local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
  if h > 0 then
    return string.format("%d:%02d:%02d", h, m, s)
  end
  return string.format("%d:%02d", m, s)
end

-- Boss details of an instance id by roster index (the order of PinLogic.BossList): { wing, dp, lvl } and the
-- number of wings. Wings are the Data.Instances entries that share the id. A display id of the boss model
-- data wins over the dp of the boss entry.
function WL.BossInfo(instanceId)
  local out, wings = {}, 0
  for _, inst in ipairs(ns.Data.Instances or {}) do
    if inst.id == instanceId then
      wings = wings + 1
      for _, b in ipairs(inst.bo or {}) do
        local model = ns.DataApi and ns.DataApi.BossModel(inst.n and inst.n.en, b.n and b.n.en)
        out[#out + 1] = { wing = wings, dp = (model and model.display) or b.dp, lvl = b.lvl }
      end
    end
  end
  return out, wings
end

local function entryOf(e, info, run)
  local extra = e.kind == "boss" and info[e.idx] or {}
  return {
    idx = e.idx,
    kind = e.kind,
    npc = e.npc,
    name = e.name,
    opt = e.opt,
    lvl = e.lvl or extra.lvl,
    dp = e.dp or extra.dp,
    wing = extra.wing,
    killed = run.killed[e.idx],
    seen = run.seen[e.idx],
  }
end

-- The entries of the window: { bosses = {...}, rares = {...}, final = roster index of the last boss }.
-- A dungeon of several wings (one id, several Data.Instances entries) shows only the wing of the run (chosen by
-- hand or detected, see InstanceWingLogic). Without one it shows all of its bosses until a boss of one wing
-- died, then only the wings with a kill. Rares follow the wing when the wing logic knows theirs, else they are
-- always listed when the rare section is on. opts.rares = false leaves the section out.
function WL.View(roster, run, info, wings, opts)
  info = info or {}
  local active = {}
  local picked = (wings or 0) > 1 and ns.InstanceWingLogic.Active(run) or nil
  if picked then
    active[picked] = true
  elseif (wings or 0) > 1 then
    for _, e in ipairs(roster) do
      if e.kind == "boss" and run.killed[e.idx] and info[e.idx] and info[e.idx].wing then
        active[info[e.idx].wing] = true
      end
    end
  end
  local filter = next(active) ~= nil
  local view = { bosses = {}, rares = {}, wingsKnown = filter, wing = picked }
  for _, e in ipairs(roster) do
    if e.kind == "boss" then
      local wing = info[e.idx] and info[e.idx].wing
      if not filter or not wing or active[wing] then
        view.bosses[#view.bosses + 1] = entryOf(e, info, run)
      end
    elseif not (opts and opts.rares == false) then
      -- A rare of another wing is left out; a rare without a known wing stays.
      local wing = picked and ns.InstanceWingLogic.FromNpc(run.instanceId, e.npc)
      if not wing or wing == picked then
        view.rares[#view.rares + 1] = entryOf(e, info, run)
      end
    end
  end
  view.final = ns.InstanceRunLogic.FinalIdx(roster)
  return view
end

-- Rows of the grid for a number of entries.
function WL.Rows(count)
  return math.ceil(count / WL.COLUMNS)
end

-- The saved { point, rel, x, y } when usable, else the default.
function WL.Position(saved)
  return ns.RareFoundLogic.Position(saved, WL.DEFAULT_POSITION)
end

-- Gold line -------------------------------------------------------------------------------------------------

-- Item qualities that can count towards the total (0 poor, 1 common, 2 uncommon, 3 rare), their setting keys and
-- the defaults of the store for a missing key.
WL.QUALITIES = { 0, 1, 2, 3 }
WL.QUALITY_KEYS = { [0] = "instRunValueGray", "instRunValueWhite", "instRunValueGreen", "instRunValueBlue" }
local QUALITY_DEFAULT = { [0] = true, true, false, false }

function WL.GoldMode(settings)
  return type(settings) == "table" and settings.instRunGoldMode == "total" and "total" or "looted"
end

function WL.QualityOn(settings, quality)
  local v = type(settings) == "table" and settings[WL.QUALITY_KEYS[quality]]
  if type(v) ~= "boolean" then
    return QUALITY_DEFAULT[quality] == true
  end
  return v
end

-- What the gold line shows: { looted, total, copper, items, unknown, byQuality = { [0..3] = copper } }. lookup(id)
-- gives the quality and the vendor price of an item, nil while the item is not cached (counted in unknown and
-- added once it resolves). total = looted gold plus the value of the qualities switched on; copper follows the mode.
function WL.Loot(run, settings, lookup)
  local out = { looted = run.money or 0, items = 0, unknown = 0, byQuality = { [0] = 0, 0, 0, 0 } }
  for id, count in pairs(run.loot or {}) do
    out.items = out.items + count
    local quality, price = lookup(id)
    if type(quality) ~= "number" or type(price) ~= "number" then
      out.unknown = out.unknown + 1
    elseif out.byQuality[quality] then
      out.byQuality[quality] = out.byQuality[quality] + price * count
    end
  end
  out.total = out.looted
  for _, q in ipairs(WL.QUALITIES) do
    if WL.QualityOn(settings, q) then
      out.total = out.total + out.byQuality[q]
    end
  end
  out.copper = WL.GoldMode(settings) == "total" and out.total or out.looted
  return out
end
