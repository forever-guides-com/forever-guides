-- Rare spawns inside dungeons, keyed by the instance id of Data/Instances.lua.
local _, ns = ...
ns.Data = ns.Data or {}
ns.Data.InstanceRares = {
  [33] = {
    { npc = 3872, n = { en = "Deathsworn Captain", de = "Todeshöriger Captain" }, lvl = 25, dp = 3224 },
  },
  [34] = {
    { npc = 1720, n = { en = "Bruegal Ironknuckle", de = "Bruegal Eisenfaust" }, lvl = 26, dp = 2142 },
  },
  [36] = {
    { npc = 3586, n = { en = "Miner Johnson", de = "Minenarbeiter Johnson" }, lvl = 19, dp = 556 },
  },
  [43] = {
    { npc = 5912, n = { en = "Deviate Faerie Dragon", de = "Deviatfeendrache" }, lvl = 20, dp = 1267 },
  },
  [47] = {
    { npc = 4425, n = { en = "Blind Hunter", de = "Blinder Jäger" }, lvl = 32, dp = 4735 },
    { npc = 4842, n = { en = "Earthcaller Halmgar", de = "Erdenrufer Halmgar" }, lvl = 32, dp = 6102 },
  },
  [90] = {
    { npc = 6228, n = { en = "Dark Iron Ambassador", de = "Botschafter der Dunkeleisenzwerge" }, lvl = 33, dp = 6669 },
  },
  [129] = {
    { npc = 7354, n = { en = "Ragglesnout" }, lvl = 37, dp = 11382 },
  },
  [189] = {
    { npc = 6490, n = { en = "Azshir the Sleepless", de = "Azshir der Schlaflose" }, lvl = 33, dp = 5534 },
    { npc = 6488, n = { en = "Fallen Champion", de = "Gestürzter Held" }, lvl = 33, dp = 5230 },
    { npc = 6489, n = { en = "Ironspine", de = "Eisenrücken" }, lvl = 33, dp = 5231 },
  },
  [209] = {
    { npc = 10082, n = { en = "Zerillis" }, lvl = 45, dp = 9293 },
    { npc = 10080, n = { en = "Sandarr Dunereaver" }, lvl = 45, dp = 9291 },
    { npc = 10081, n = { en = "Dustwraith" }, lvl = 45, dp = 9292 },
  },
  [229] = {
    { npc = 9219, n = { en = "Spirestone Butcher" }, lvl = 57, dp = 11574 },
    { npc = 9218, n = { en = "Spirestone Battle Lord", de = "Kampflord der Felsspitzoger" }, lvl = 58, dp = 11576 },
    { npc = 9217, n = { en = "Spirestone Lord Magus", de = "Maguslord der Felsspitzoger" }, lvl = 58, dp = 11578 },
    { npc = 10376, n = { en = "Crystal Fang" }, lvl = 60, dp = 9755 },
    { npc = 9596, n = { en = "Bannok Grimaxe" }, lvl = 59, dp = 9668 },
    { npc = 9718, n = { en = "Ghok Bashguud" }, lvl = 59, dp = 11809 },
    { npc = 10509, n = { en = "Jed Runewatcher" }, lvl = 59, dp = 9686 },
  },
  [230] = {
    { npc = 8923, n = { en = "Panzor the Invincible" }, lvl = 57, dp = 8270 },
  },
  [329] = {
    { npc = 10809, n = { en = "Stonespine" }, lvl = 60, dp = 7856 },
    { npc = 10393, n = { en = "Skul" }, lvl = 58, dp = 2606 },
    { npc = 10558, n = { en = "Hearthsinger Forresten" }, lvl = 57, dp = 10482 },
  },
  [349] = {
    { npc = 12237, n = { en = "Meshlok the Harvester" }, lvl = 48, dp = 9014 },
  },
  [429] = {
    { npc = 11467, n = { en = "Tsu'zee" }, lvl = 59, dp = 11250 },
  },
  [2959] = {
    { npc = 247032, n = { en = "Lyn the Ignored", de = "Lyn der Ignorierte" }, dp = 130235 },
  },
  [2970] = {
    { npc = 264177, n = { en = "Gill" }, dp = 144023 },
    { npc = 264172, n = { en = "Umbra" }, dp = 144022 },
    { npc = 260468, n = { en = '"Pyromancer" Braxton', de = '"Pyromant" Braxton' }, dp = 142457 },
  },
  [2974] = {
    { npc = 269104, n = { en = "Moontouched Wanderer", de = "Mondbestrahlter Wanderer" }, lvl = 55, dp = 12235 },
    { npc = 269111, n = { en = "Gortek the Apprentice", de = "Gortek der Lehrling" }, lvl = 55, dp = 145808 },
    { npc = 250034, n = { en = "Tunnelweb Matriarch", de = "Tunnelnetzmatriarchin" }, lvl = 55, dp = 2424 },
  },
  [3039] = {
    { npc = 262716, n = { en = "Kroog" }, lvl = 41, dp = 17273 },
  },
}
