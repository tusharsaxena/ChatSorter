local _, NS = ...
-- modules/Listen.lua — from the client's chat to the judge, and back to what chat shows. Two ways in, for each kind
-- of chat that is watched: the event, so that a line no window shows is filed as well, and the client's own message
-- filter, which is where a line is hidden. Both hand the judge the line's id, so it is judged and counted once.
-- docs/data-flow.md, "Listening".
--
-- WHISPERS ARE NOT IN THIS FILE: EVENTS is every chat event there is a way in for, and no setting adds one.
-- AN ERROR IN HERE LEAVES THE LINE IN CHAT (heard, below).
--
-- THE ONE WRITER of `profile.paused` (SetPaused) and of the channels by name in `profile.watch` (SetChannels)
-- (architecture-§5). The switches of the Chat page (settings/PageRows.lua) write the rest of `watch` and `neverHide`.
local Listen = {}
NS.Listen = Listen

local Compat, Perf = NS.Compat, NS.Perf

--- How often old rows are taken out, in seconds.
Listen.PRUNE_EVERY = 300
--- When what waits for a quiet moment after the login is done at the latest, in seconds, unless there is a fight.
Listen.WARM_LATEST = 30

-- ---------------------------------------------------------------------------------------------
-- WHERE A LINE WAS SAID: one key for each kind of chat, the same in `profile.watch`, in a rule's channels and in a
-- row. A custom channel's is "#" and its name in lower case; its number is the player's own and may change.
-- ---------------------------------------------------------------------------------------------

local EVENTS = {
    CHAT_MSG_CHANNEL = "channel",      -- which one: channelKey
    CHAT_MSG_SAY = "say", CHAT_MSG_YELL = "yell", CHAT_MSG_GUILD = "guild", CHAT_MSG_SYSTEM = "system",
    CHAT_MSG_PARTY = "party", CHAT_MSG_PARTY_LEADER = "party",
    CHAT_MSG_RAID = "raid", CHAT_MSG_RAID_LEADER = "raid", CHAT_MSG_RAID_WARNING = "raid",
}

-- The game's own channels by the id the client gives them, which no translation changes; and by how their English name
-- starts, for an id that is not listed here. Any other of the game's channels, such as LocalDefense, is not read.
local ZONES = { [1] = "general", [2] = "trade", [24] = "lfg", [26] = "lfg", [42] = "services" }
local NAMES = { { "general", "general" }, { "trade (services)", "services" }, { "trade", "trade" },
                { "services", "services" }, { "lookingforgroup", "lfg" } }

local function zoneKey(id, name)
    if id and ZONES[id] then return ZONES[id] end
    name = name:lower()
    for _, row in ipairs(NAMES) do
        if name:sub(1, #row[1]) == row[1] then return row[2] end
    end
end

-- A busy realm has numbered copies of the game's channels, such as "LookingForGroup 6". One counts as the channel it is a
-- copy of, also when the client gives it no id. No player can name a channel so: a name has no space.
local function copyKey(name)
    local base = name:lower():match("^(.-) %d+$")
    for _, row in ipairs(NAMES) do
        if base == row[1] then return row[2] end
    end
end

local customKeys = {}      -- name -> key, so a busy channel builds none twice

local function channelKey(zoneID, name)
    if type(name) ~= "string" or name == "" then return nil end
    if type(zoneID) == "number" and zoneID > 0 then return zoneKey(zoneID, name) end
    local key = customKeys[name]
    if not key then
        key = copyKey(name) or "#" .. name:lower()
        customKeys[name] = key
    end
    return key
end

-- `watch` is the player's settings, or a demo's (core/World.lua).
local function watches(key, watch)
    if not key then return false end
    if watch[key] ~= nil then return watch[key] == true end
    return key:sub(1, 1) == "#" and watch.custom == true
end

local CHANNELS = { "general", "trade", "services", "lfg", "custom" }

local function wantsChannels()
    for _, key in ipairs(CHANNELS) do
        if watches(key, NS.db.profile.watch) then return true end
    end
    for key, on in pairs(NS.db.profile.watch) do
        if on == true and key:sub(1, 1) == "#" then return true end
    end
    return false
end

-- ---------------------------------------------------------------------------------------------
-- WHAT THE JUDGE ASKS (its seam, modules/Judge.lua)
-- ---------------------------------------------------------------------------------------------

local BY_PLACE = { guild = "guild", party = "group", raid = "group" }

local seam = {
    watched = function(msg) return watches(msg.channel, NS.World.Db().profile.watch) end,
    known = function(msg)
        if msg.channel == "system" then return nil end      -- the game's own line: nobody said it
        local counts = NS.World.Db().profile.neverHide
        local who = Compat.KnownSender(msg.guid, counts)
        if who then return who end
        local place = BY_PLACE[msg.channel]
        return place and counts[place] ~= false and place or nil
    end,
    now = function() return Compat.ServerTime() end,
}

-- ---------------------------------------------------------------------------------------------
-- ONE LINE
-- ---------------------------------------------------------------------------------------------

local on = {}                    -- the events that are read now
local filters = true             -- whether the client took the filters
local errors = 0
local current, failed            -- the id of the line at hand, and of the last one that raised

local function anySecret(...)
    local isSecret = Compat.IsSecret
    for i = 1, select("#", ...) do
        if isSecret((select(i, ...))) then return true end
    end
    return false
end

-- A line without an id cannot be recognized by the judge when it comes again for the next window. The client hands one
-- line to all of them in one go, so the same text by the same sender at the same moment is the same line. Answers what
-- the judge does: the clean text comes with the first of them only.
local last = {}

local function judgeWithoutId(msg)
    local at = GetTime()
    if last.verdict and last.at == at and last.raw == msg.raw and last.sender == msg.sender
        and last.channel == msg.channel then return last.verdict end
    local verdict, text = NS.Judge.Message(msg)
    last.at, last.raw, last.sender, last.channel, last.verdict = at, msg.raw, msg.sender, msg.channel, verdict
    return verdict, text
end

-- During a pause what the rules hide is shown, and the row remembers it. A mute is the player's word about one person,
-- not about ads, so it holds.
local function hides(verdict)
    if not verdict.hidden then return false end
    if verdict.muted or NS.World.Db().profile.paused ~= true then return true end
    NS.Store.SetShown(verdict.row, true)
    return false
end

-- The latest lines, by the client's id: what was said, where and by whom, for the chat menu (modules/ChatMenu.lua). For
-- this session only, and never a whisper, since none comes in here.
local REMEMBERED = 512
local heardIds, heardRaw, heardIn, heardBy = {}, {}, {}, {}

local function remember(line)
    if not line.lineID then return end
    local slot = line.lineID % REMEMBERED
    heardIds[slot], heardRaw[slot], heardIn[slot], heardBy[slot] = line.lineID, line.raw, line.channel, line.sender
end

--- What was said in one of the latest lines that were read, and the key of where; nil when it is not among them.
--- @return string|nil raw, string|nil channel
function Listen.Said(lineID)
    local slot = lineID % REMEMBERED
    if heardIds[slot] ~= lineID then return nil end
    return heardRaw[slot], heardIn[slot]
end

--- Who said the latest lines: a set of names as chat writes them.
function Listen.Speakers()
    local out = {}
    for _, sender in pairs(heardBy) do out[sender] = true end
    return out
end

local msg = { kind = "chat" }    -- filled again for every line; nobody keeps it

local function judge()
    if msg.lineID then return NS.Judge.Message(msg) end
    return judgeWithoutId(msg)
end

-- Whether chat hides this line. The arguments are the chat event's.
local function take(event, ...)
    current = nil
    if anySecret(...) then return false end
    local text, sender, _, _, _, _, zoneID, _, name, _, lineID, guid = ...
    if type(text) ~= "string" then return false end
    lineID = type(lineID) == "number" and lineID > 0 and lineID or nil
    if lineID and lineID == failed then return false end
    current = lineID
    msg.channel = event == "CHAT_MSG_CHANNEL" and channelKey(zoneID, name) or EVENTS[event]
    msg.raw, msg.sender, msg.guid, msg.lineID = text, sender, guid, lineID
    remember(msg)
    local verdict, cleaned = judge()
    if cleaned and not verdict.filed then NS.Learn.See(msg, cleaned) end      -- no rule matched it
    if cleaned and verdict.alert then NS.Notify.Wanted(verdict) end
    return hides(verdict)
end

-- Take a line in. After an error the line stays in chat, in every window, and the client's error display is told once a
-- session, not for every line of a busy channel.
local function hear(event, ...)
    local t0 = Perf.on and debugprofilestop()
    local ok, hidden = pcall(take, event, ...)
    if t0 then Perf.Note("chatLine", debugprofilestop() - t0) end
    if ok then return hidden end
    errors, failed = errors + 1, current
    NS.Debug("Listen", "a line was left in chat: %s", hidden)
    if errors == 1 then Compat.ReportError(hidden) end
    return false
end

-- The one way in for the event and for the filter. A line of the client's is the player's own, also during a demo.
local function heard(event, ...)
    if not on[event] then return false end
    return NS.World.Live(hear, event, ...)
end

local function filter(_, event, ...) return heard(event, ...) end

--- For the simulator (modules/Sim.lua): a made-up line, taken in as the client's own are, by the event and then by the
--- filter. Whether chat would hide it; nil for an event that is no chat.
function Listen.Simulate(event, ...)
    if not EVENTS[event] then return nil end
    hear(event, ...)
    return hear(event, ...)
end

-- A demo's lines have numbers of their own (core/World.lua).
NS.World.Hold(function(to)
    local was = { errors = errors, failed = failed, ids = heardIds, raw = heardRaw, where = heardIn, by = heardBy }
    to = to or { errors = 0, ids = {}, raw = {}, where = {}, by = {} }
    errors, failed = to.errors, to.failed
    heardIds, heardRaw, heardIn, heardBy = to.ids, to.raw, to.where, to.by
    return was
end)

local ears = {}                  -- this module's own event target
LibStub("AceEvent-3.0"):Embed(ears)
ears.OnChat = function(_, event, ...) heard(event, ...) end

-- ---------------------------------------------------------------------------------------------
-- ON AND OFF
-- ---------------------------------------------------------------------------------------------

local function wants(event)
    if NS.IsStoodDown() then return false end
    if event == "CHAT_MSG_CHANNEL" then return wantsChannels() end
    return watches(EVENTS[event], NS.db.profile.watch)
end

--- Read the kinds of chat that are watched now and no other. Called after `watch` or the profile changed, and by the
--- stand-up and the stand-down; while the addon is off nothing is read.
function Listen.Sync()
    for event in pairs(EVENTS) do
        local want = wants(event)
        if want ~= (on[event] == true) then
            on[event] = want or nil
            if want then
                NS.SafeRegisterEvent(ears, event, "OnChat", NS.rejectedEvents)
                filters = Compat.AddChatFilter(event, filter)
            else
                ears:UnregisterEvent(event)
                Compat.RemoveChatFilter(event, filter)
            end
        end
    end
end

--- Whether hiding is paused: everything is still filed, and chat shows it.
function Listen.IsPaused() return NS.db.profile.paused == true end

--- Pause hiding, or go on with it. It holds until told otherwise, over a login too.
function Listen.SetPaused(paused)
    NS.db.profile.paused = paused and true or false
    NS.Debug("Listen", "hiding %s", paused and "paused" or "on")
end

--- The channels that are set by name: name (lower case) -> whether it is read. Every other channel a player made goes by
--- `watch.custom`. A copy.
--- @return table
function Listen.Channels()
    local out = {}
    for key, read in pairs(NS.db.profile.watch) do
        if key:sub(1, 1) == "#" then out[key:sub(2)] = read == true end
    end
    return out
end

-- What the client calls a channel of the game's own that the player is in, in lower case and without the zone; nil for a player's.
local function gameName(channel)
    local name, zoneID = channel.name, channel.info and channel.info.zoneChannelID
    if anySecret(name, zoneID) or type(name) ~= "string" or type(zoneID) ~= "number" or zoneID <= 0 then return nil end
    name = name:lower()
    return name:match("^(.-) %- ") or name
end

--- Whether a name, in lower case, is that of a channel of the game's own. A switch by name would do nothing for it.
function Listen.IsGameChannel(name)
    for _, row in ipairs(NAMES) do if name == row[1] then return true end end
    if name == "localdefense" or name == "worlddefense" then return true end      -- not read, whatever the player ticks
    -- in the client's own language
    for _, channel in ipairs(Compat.JoinedChannels() or {}) do
        if gameName(channel) == name then return true end
    end
    return false
end

--- The players' channels this character is in, by name in lower case and in order. The game's own are not among them, nor
--- communities, which are not read.
--- @return table
function Listen.Joined()
    local out = {}
    for _, channel in ipairs(Compat.JoinedChannels() or {}) do
        local name, zoneID = channel.name, channel.info and channel.info.zoneChannelID
        if not anySecret(name, zoneID) and type(name) == "string" and not name:find("^Community:") then
            -- without the client's record only the name tells the game's own
            local key = (channel.info or not zoneKey(nil, name)) and channelKey(zoneID, name)
            if key and key:sub(1, 1) == "#" then out[#out + 1] = key:sub(2) end
        end
    end
    table.sort(out)
    return out
end

--- Set all of them at once, as Channels answers them.
--- @param channels table
function Listen.SetChannels(channels)
    local watch = NS.db.profile.watch
    for key in pairs(Listen.Channels()) do watch["#" .. key] = nil end
    for name, read in pairs(channels) do watch["#" .. tostring(name):lower()] = read == true end
end

--- For the diagnostics report: the events read, whether the client took the filters, and how many lines raised.
function Listen.Status()
    local events = {}
    for event in pairs(on) do events[#events + 1] = event end
    table.sort(events)
    return { events = events, filters = filters, errors = errors }
end

-- It walks every row, so not in a fight: the next time takes them.
local function prune()
    if not Compat.InCombatLockdown() then NS.World.Live(NS.Store.Prune, Compat.ServerTime()) end
end

local warmed = false      -- once this session

-- What would be slow in the frame of the login, or about the first line: old ads go, on every realm's board, and the
-- rules' index is built. A line that comes sooner builds the index by itself, and is no repeat of an ad that is too old.
local function warm()
    if warmed or Compat.InCombatLockdown() then return end
    warmed = true
    NS.World.Live(function()
        local now = Compat.ServerTime()
        NS.Store.Prune(now)
        NS.Store.PruneOthers(now)
        NS.Learn.ApplyKeep(now)
        NS.Rules.Match(NS.Clean.Text(""))
    end)
end

-- Listening comes last, so should any of it raise, chat is left alone. The timer goes with the stand-down's.
NS.STAND_UP[#NS.STAND_UP + 1] = function()
    if not warmed then
        NS.WhenIdle("warm", warm)
        NS.addon:ScheduleTimer(warm, Listen.WARM_LATEST)      -- that moment may have come while the addon was off
    end
    NS.addon:ScheduleRepeatingTimer(function() prune() warm() end, Listen.PRUNE_EVERY)
    NS.Judge.SetSeam(seam)
    Listen.Sync()
end
NS.STAND_DOWN[#NS.STAND_DOWN + 1] = Listen.Sync
