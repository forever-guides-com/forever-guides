-- Roster of one dungeon visit as pure logic: the bosses of Data.Instances (PinLogic.BossList) followed by the
-- rare spawns of Data.InstanceRares. Kill tracking and the window build on this list.
local _, ns = ...

local IR = {}
ns.InstanceRunLogic = IR

IR.BOSS, IR.RARE = "boss", "rare"

-- Ordered entries { kind, npc, eid, name = { en, de }, opt, idx, lvl, dp } of an instance id (or English name). idx is the position in
-- the roster, so a boss keeps its BossList index. A rare that is also a boss is listed once, as the boss. A rare
-- bound to the other faction ("Horde" or "Alliance") is left out when the player faction is given. rares defaults
-- to Data.InstanceRares.
function IR.Roster(instanceId, faction, rares)
  local out, seen = {}, {}
  local bosses, inst = ns.PinLogic.BossList(instanceId)
  local id = type(instanceId) == "number" and instanceId or inst and inst.id
  for _, b in ipairs(bosses) do
    out[#out + 1] = {
      kind = IR.BOSS,
      npc = b.npc,
      eid = b.eid,
      name = b.name,
      opt = b.opt == true,
      idx = #out + 1,
    }
    if b.npc then
      seen[b.npc] = true
    end
  end
  rares = rares or ns.Data.InstanceRares or {}
  for _, r in ipairs(id and rares[id] or {}) do
    local mine = not (faction and r.faction and r.faction ~= faction)
    if mine and type(r.npc) == "number" and not seen[r.npc] then
      seen[r.npc] = true
      local n = r.n or {}
      out[#out + 1] = {
        kind = IR.RARE,
        npc = r.npc,
        name = { en = n.en or n.de, de = n.de or n.en },
        opt = true,
        idx = #out + 1,
        lvl = r.lvl,
        dp = r.dp,
      }
    end
  end
  return out
end

-- Run state --------------------------------------------------------------------------------------------------------

-- Resume rules: back inside within RESUME_OPEN (seconds) continues the run of the same copy. Once the final boss
-- is dead the run is finished and the window is only RESUME_DONE (a short trip to the city), later it is a new
-- run. A reset (message, ResetInstances, manual restart, a killed boss seen alive) closes the run: no resume.
IR.RESUME_OPEN = 90 * 60
IR.RESUME_DONE = 5 * 60
-- A boss counts as alive again only this long after its kill was noted (a dying unit may still read alive).
IR.REVIVE_GRACE = 60
IR.MAX_RUNS = 50

-- Bosses made of more than one creature. also: the death of the main creature counts these creatures dead
-- too (the second one of an encounter that ends with the first). need: the boss only counts as dead once these
-- creatures died as well (two bosses fought as a pair).
IR.COMPANIONS = {
  [10429] = { also = { 10339 } },
  [16101] = { need = { 16102 } },
}

-- Companion npc ids, for the modules that learn names.
function IR.CompanionIds()
  local out = {}
  for _, c in pairs(IR.COMPANIONS) do
    for _, list in ipairs({ c.also or {}, c.need or {} }) do
      for _, id in ipairs(list) do
        out[#out + 1] = id
      end
    end
  end
  table.sort(out)
  return out
end

-- Kind, npc id, instance id and copy (zone uid) of a creature GUID "Creature-0-server-instance-zoneUid-npc-spawn".
-- Players, pets and objects give nil.
function IR.ParseGuid(guid)
  if type(guid) ~= "string" then
    return nil
  end
  local kind, map, copy, npc = guid:match("^(%a+)%-%d+%-%d+%-(%d+)%-(%d+)%-(%d+)%-[^-]+$")
  if kind == "Creature" or kind == "Vehicle" then
    return tonumber(npc), tonumber(map), tonumber(copy)
  end
end

function IR.NewRun(instanceId, t, name, copy)
  return {
    instanceId = instanceId,
    name = name,
    copy = copy,
    created = t,
    lastSeen = t,
    killed = {},
    npcs = {},
    seen = {},
    xp = 0,
    money = 0,
    loot = {},
  }
end

-- Whether the run holds something a player would lose by a restart: time, kills or loot.
function IR.HasProgress(run)
  return run.started ~= nil or next(run.killed or {}) ~= nil or (run.money or 0) > 0 or next(run.loot or {}) ~= nil
end

function IR.Touch(run, t)
  if type(t) == "number" and t > (run.lastSeen or 0) then
    run.lastSeen = t
  end
end

-- The first pull starts the clock.
function IR.Pull(run, t)
  if not run.started then
    run.started = t
    return true
  end
  return false
end

-- Roster index of the boss that ends the run: the last boss that is not optional (else the last boss).
function IR.FinalIdx(roster)
  local last, any
  for _, e in ipairs(roster) do
    if e.kind == IR.BOSS then
      any = e.idx
      if not e.opt then
        last = e.idx
      end
    end
  end
  return last or any
end

local function listHas(list, id)
  for _, v in ipairs(list or {}) do
    if v == id then
      return true
    end
  end
  return false
end

local function lower(s)
  return type(s) == "string" and s:lower() or nil
end

-- The npc a client name stands for: a roster entry or a companion creature. nameOf(npcId, dataName) gives the
-- name of the client language (NpcNames.Get); without it the data names count.
local function npcOfName(roster, name, nameOf)
  local want = lower(name)
  if not want then
    return nil
  end
  local function known(npc, data)
    if nameOf and lower(nameOf(npc, data)) == want then
      return true
    end
    return data ~= nil and (lower(data.en) == want or lower(data.de) == want)
  end
  for _, e in ipairs(roster) do
    if known(e.npc, e.name) then
      return e.npc, e
    end
    local c = e.npc and IR.COMPANIONS[e.npc]
    for _, list in ipairs({ c and c.also or {}, c and c.need or {} }) do
      for _, id in ipairs(list) do
        if nameOf and known(id, nil) then
          return id
        end
      end
    end
  end
end

local function mark(run, e, t)
  if not run.killed[e.idx] then
    run.killed[e.idx] = t
    return true
  end
  return false
end

-- A creature died. key is an npc id or a client name. Marks the roster entries it completes and the clock
-- start; returns the list of newly killed roster indices (empty when nothing changed). The run ends with the
-- kill of the final boss.
function IR.Kill(run, roster, key, t, nameOf)
  local npc, entry = key, nil
  if type(key) == "string" then
    npc, entry = npcOfName(roster, key, nameOf)
  end
  local out = {}
  -- Only creatures of the roster are kept: trash would fill the run.
  local relevant = entry ~= nil
  for _, e in ipairs(roster) do
    local c = e.npc and IR.COMPANIONS[e.npc]
    relevant = relevant or (npc and (e.npc == npc or (c and listHas(c.need, npc))))
  end
  if not relevant then
    return out
  end
  if npc then
    run.npcs[npc] = run.npcs[npc] or t
  end
  for _, e in ipairs(roster) do
    local c = e.npc and IR.COMPANIONS[e.npc]
    local related = e == entry or (npc and (e.npc == npc or (c and listHas(c.need, npc))))
    local done = related
    if related and e.npc then
      done = run.npcs[e.npc] ~= nil
      for _, id in ipairs(c and c.need or {}) do
        done = done and run.npcs[id] ~= nil
      end
    end
    if done and mark(run, e, t) then
      out[#out + 1] = e.idx
    end
    if done and c and c.also and e.npc == npc then
      for _, other in ipairs(roster) do
        if listHas(c.also, other.npc) then
          run.npcs[other.npc] = run.npcs[other.npc] or t
          if mark(run, other, t) then
            out[#out + 1] = other.idx
          end
        end
      end
    end
  end
  if #out > 0 then
    run.started = run.started or t
    local final = IR.FinalIdx(roster)
    if final and run.killed[final] and not run.ended then
      run.ended = run.killed[final]
    end
  end
  table.sort(out)
  return out
end

-- A rare that was in sight.
function IR.Seen(run, roster, npc, t)
  for _, e in ipairs(roster) do
    if e.kind == IR.RARE and e.npc == npc and not run.seen[e.idx] then
      run.seen[e.idx] = t
      return true
    end
  end
  return false
end

function IR.AddXp(run, amount)
  if type(amount) == "number" and amount > 0 then
    run.xp = (run.xp or 0) + amount
    return true
  end
  return false
end

-- Gains only: buying or repairing does not take money back.
function IR.AddMoney(run, delta)
  if type(delta) == "number" and delta > 0 then
    run.money = (run.money or 0) + delta
    return true
  end
  return false
end

-- Looted items by item id with their count; the value is computed on display from the item cache.
function IR.AddItem(run, itemId, count)
  count = count or 1
  if type(itemId) == "number" and itemId > 0 and type(count) == "number" and count >= 1 then
    run.loot = run.loot or {}
    run.loot[itemId] = (run.loot[itemId] or 0) + math.floor(count)
    return true
  end
  return false
end

-- Seconds of the run: from the first pull to the final boss, still running without it. A run the instance
-- reset closed stops at the last time it was seen.
function IR.Elapsed(run, now)
  if not run.started then
    return 0
  end
  local stop = run.ended or (run.closed and run.lastSeen) or now
  return math.max(0, (stop or run.started) - run.started)
end

-- The run a visit continues: the latest of the instance that is not closed and was seen recently enough. With
-- a copy, runs of another copy do not match.
function IR.Resume(runs, instanceId, copy, now)
  local pick
  for _, run in ipairs(runs) do
    local window = run.ended and IR.RESUME_DONE or IR.RESUME_OPEN
    local fresh = type(run.lastSeen) == "number" and now - run.lastSeen <= window
    local same = copy == nil or run.copy == nil or run.copy == copy
    if run.instanceId == instanceId and not run.closed and fresh and same then
      if not pick or run.lastSeen >= pick.lastSeen then
        pick = run
      end
    end
  end
  return pick
end

-- Name comparison without case, spaces and punctuation ("Zul'Gurub" = "zul gurub").
function IR.NameKey(name)
  if type(name) ~= "string" then
    return ""
  end
  return (name:lower():gsub("%W", ""))
end

-- Whether a reset message name stands for the run: run.name or one of the extra names namesOf(run) gives
-- (zone text of the client, data names).
function IR.Matches(run, name, namesOf)
  local want = IR.NameKey(name)
  if want == "" then
    return false
  end
  if IR.NameKey(run.name) == want then
    return true
  end
  for _, extra in ipairs(namesOf and namesOf(run) or {}) do
    if IR.NameKey(extra) == want then
      return true
    end
  end
  return false
end

-- The instance reset message names the instance in the client language. Closes ALL open runs it stands for.
-- Returns the count closed.
function IR.Reset(runs, name, namesOf)
  local count = 0
  for _, run in ipairs(runs) do
    if not run.closed and IR.Matches(run, name, namesOf) then
      run.closed = true
      count = count + 1
    end
  end
  return count
end

-- Closes every open run except the one of the instance the player is inside (insideId, may be nil) and the
-- runs keep(run) is true for.
function IR.ResetOutside(runs, insideId, keep)
  local count = 0
  for _, run in ipairs(runs) do
    if not run.closed and run.instanceId ~= insideId and not (keep and keep(run)) then
      run.closed = true
      count = count + 1
    end
  end
  return count
end

-- Closes the most recent open run outside the instance the player is in (a reset name nothing could be mapped to).
function IR.ResetLatest(runs, insideId)
  local pick
  for _, run in ipairs(runs) do
    if not run.closed and run.instanceId ~= insideId and (not pick or (run.lastSeen or 0) >= (pick.lastSeen or 0)) then
      pick = run
    end
  end
  if pick then
    pick.closed = true
    return 1
  end
  return 0
end

-- A creature (npc id or client name) that the run marked dead stands there alive: the instance was reset behind
-- our back (a leader reset is not reported to the members). Creatures that only count as dead through a
-- companion (IR.COMPANIONS also) are no proof, the second creature of the pair may still live.
function IR.Revived(run, roster, key, t, nameOf)
  local npc = key
  if type(key) == "string" then
    npc = npcOfName(roster, key, nameOf)
  end
  if type(npc) ~= "number" or type(t) ~= "number" then
    return false
  end
  for _, c in pairs(IR.COMPANIONS) do
    if listHas(c.also, npc) then
      return false
    end
  end
  for _, e in ipairs(roster) do
    local at = run.killed[e.idx]
    if e.npc == npc and type(at) == "number" and t - at > IR.REVIVE_GRACE then
      return true
    end
  end
  return false
end

-- Keeps the newest max runs by last sight (the list stays in creation order).
function IR.Trim(runs, max)
  max = max or IR.MAX_RUNS
  while #runs > max do
    local oldest = 1
    for i, run in ipairs(runs) do
      if (run.lastSeen or 0) < (runs[oldest].lastSeen or 0) then
        oldest = i
      end
    end
    table.remove(runs, oldest)
  end
end
