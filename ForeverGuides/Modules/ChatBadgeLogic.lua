-- Rules of the chat badge (ChatBadge.lua): which chat lines get the badge, where it is set and the sizes.
-- The text of a message is never touched: the badge goes in front of the message text, once.
-- No game calls here. A secret value (Retail 12) is handed back as nothing, so the line stays as it is.
local _, ns = ...

local CBL = {}
ns.ChatBadgeLogic = CBL

-- Chat groups of the settings, in the order of the settings page.
CBL.CHANNELS = { "guild", "party", "raid", "instance", "whisper", "say", "channel" }
-- Whispers stay off until chosen: they are private and often the only line of a window.
CBL.DEFAULT_CHANNELS = {
  guild = true,
  party = true,
  raid = true,
  instance = true,
  whisper = false,
  say = true,
  channel = true,
}

-- Chat events (without the CHAT_MSG_ prefix) to the group of the settings. Emotes are left out: their text is the
-- verb that follows the name, a logo in front of it would sit in the middle of the line. System events are never
-- listed (the game's own filter list for them is protected in battlegrounds).
local GROUP_OF = {
  GUILD = "guild",
  OFFICER = "guild",
  PARTY = "party",
  PARTY_LEADER = "party",
  PARTY_GUIDE = "party",
  RAID = "raid",
  RAID_LEADER = "raid",
  RAID_WARNING = "raid",
  INSTANCE_CHAT = "instance",
  INSTANCE_CHAT_LEADER = "instance",
  WHISPER = "whisper",
  WHISPER_INFORM = "whisper",
  SAY = "say",
  YELL = "say",
  CHANNEL = "channel",
  COMMUNITIES_CHANNEL = "channel",
}
-- The same events in a fixed order, for registering the filter.
CBL.EVENTS = {
  "GUILD",
  "OFFICER",
  "PARTY",
  "PARTY_LEADER",
  "PARTY_GUIDE",
  "RAID",
  "RAID_LEADER",
  "RAID_WARNING",
  "INSTANCE_CHAT",
  "INSTANCE_CHAT_LEADER",
  "WHISPER",
  "WHISPER_INFORM",
  "SAY",
  "YELL",
  "CHANNEL",
  "COMMUNITIES_CHANNEL",
}

-- Starts of a text that already carries a badge (the hover link of the logos, the texture folder, the text tag).
-- Only the start counts: the badge is always put in front, so a message that mentions one of them later is
-- still badged.
local MARKS = {
  "|Haddon:ForeverGuides:crest:",
  "|TInterface\\AddOns\\ForeverGuides\\Media\\",
  "|cff6cc4ff[FG]|r",
}

CBL.MIN_HEIGHT = 10
CBL.MAX_HEIGHT = 24
CBL.DEFAULT_HEIGHT = 14

-- Settings --------------------------------------------------------------------------------------------

function CBL.CleanStyle(style)
  if style == "text" or style == "both" then
    return style
  end
  return "icon"
end

-- 0 = follow the font size of the chat window, else the pixel height from 10 to 24.
function CBL.CleanSize(size)
  size = tonumber(size)
  if not size or size ~= size or size < 1 then
    return 0
  end
  return math.max(CBL.MIN_HEIGHT, math.min(CBL.MAX_HEIGHT, math.floor(size + 0.5)))
end

-- Pixel height of the badge: the setting, else the font size of the window, else the default.
function CBL.Height(size, fontSize)
  local fixed = CBL.CleanSize(size)
  if fixed > 0 then
    return fixed
  end
  fontSize = tonumber(fontSize)
  if not fontSize or fontSize ~= fontSize or fontSize < 1 then
    return CBL.DEFAULT_HEIGHT
  end
  return math.max(CBL.MIN_HEIGHT, math.min(CBL.MAX_HEIGHT, math.floor(fontSize + 0.5)))
end

-- A group that the table does not mention counts as its default.
function CBL.ChannelOn(channels, group)
  local default = CBL.DEFAULT_CHANNELS[group]
  if default == nil then
    return false
  end
  if type(channels) == "table" and type(channels[group]) == "boolean" then
    return channels[group]
  end
  return default
end

-- Lines -----------------------------------------------------------------------------------------------

-- Group of the settings for a chat event ("CHAT_MSG_PARTY"), nil for every event the badge does not cover.
function CBL.GroupOf(event)
  if type(event) ~= "string" then
    return nil
  end
  return GROUP_OF[event:match("^CHAT_MSG_(.+)$") or ""]
end

-- True when the text starts with a badge.
function CBL.HasBadge(text)
  for _, mark in ipairs(MARKS) do
    if text:sub(1, #mark) == mark then
      return true
    end
  end
  return false
end

-- The message text with the badge in front, nil when nothing changes. opts: safe(value) (the value or nil when it
-- is secret), channels (settings table), badge(name, group) (badge markup or "" for this player). On nil the second
-- result says why ("no text", "no group" for an event the badge does not cover, "channel off", "has badge",
-- "no logo") and the third is { name, group } when the line got that far.
function CBL.Rewrite(text, author, event, opts)
  if opts.safe then
    text, author = opts.safe(text), opts.safe(author)
  end
  if type(text) ~= "string" or type(author) ~= "string" or author == "" then
    return nil, "no text"
  end
  local group = CBL.GroupOf(event)
  if not group then
    return nil, "no group"
  end
  local info = { name = author, group = group }
  if not CBL.ChannelOn(opts.channels, group) then
    return nil, "channel off", info
  elseif CBL.HasBadge(text) then
    return nil, "has badge", info
  end
  local badge = opts.badge(author, group)
  if type(badge) ~= "string" or badge == "" then
    return nil, "no logo", info
  end
  return badge .. " " .. text
end

-- The chat groups of the settings that are switched off, in the order of the settings page.
function CBL.ChannelsOff(channels)
  local out = {}
  for _, group in ipairs(CBL.CHANNELS) do
    if not CBL.ChannelOn(channels, group) then
      out[#out + 1] = group
    end
  end
  return out
end

-- Status ------------------------------------------------------------------------------------------------

-- Why the chat shows no logo or only some, as an ordered list of { key, argument } (the key is the end of
-- "chatbadge.status.<key>"; the settings card turns it into a line). facts: off (switched off after errors),
-- forever (the add-on logo is on), crests (the number of guild and community logos per line, 0 for none),
-- crestSource (receiving them or the local recognition is on), crestLocal, directory (entries of the logo list),
-- blockers (names of other chat add-ons that keep the logo away), heard (add-on users in the register), sending
-- (false while the own logo is shared with nobody, so nobody sees it; nil when unknown), switch (the display
-- switch settings.chatBadge) and listening (the receive consent of the presence mark): receiving with the switch
-- off is the one state that has to say so, the add-on logo is read and never shown. localState ("unread" while the
-- guild roster was not read yet, "noGuild" when the game names no guild, nil otherwise), channelsOff (the chat
-- groups of the settings that are switched off) add lines.
function CBL.Status(facts)
  if facts.off then
    return { { "off" } }
  end
  local crests = (tonumber(facts.crests) or 0) > 0
  local out = {}
  if facts.switch == false and facts.listening == true then
    out[1] = { "switchOff" }
  end
  if not facts.forever and not crests then
    out[#out + 1] = { facts.crestLocal and "noCount" or "idle" }
    return out
  elseif not facts.forever and not facts.crestSource then
    out[#out + 1] = { "noSource" }
    return out
  end
  if #(facts.blockers or {}) > 0 then
    out[#out + 1] = { "other", table.concat(facts.blockers, ", ") }
  end
  if facts.forever then
    out[#out + 1] = { "heard", tonumber(facts.heard) or 0 }
  end
  if facts.sending == false then
    out[#out + 1] = { "noSend" }
  end
  if not crests then
    out[#out + 1] = { "noCount" }
  elseif not facts.crestSource then
    out[#out + 1] = { "noSource" }
  else
    if (tonumber(facts.directory) or 0) == 0 then
      out[#out + 1] = { facts.crestLocal and "emptyLocal" or "emptyList" }
    end
    if facts.crestLocal and facts.localState then
      out[#out + 1] = { facts.localState == "unread" and "localUnread" or "localNoGuild" }
    end
  end
  if #(facts.channelsOff or {}) > 0 then
    out[#out + 1] = { "channelsOff", table.concat(facts.channelsOff, ",") }
  end
  return out
end
