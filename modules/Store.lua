local _, NS = ...
-- modules/Store.lua — the rows of the board, one for each ad, and the mute list. No frame and no client call: the
-- caller hands over the time. What a row holds: docs/schema.md, "Rows and mutes"; how repeats merge: docs/data-flow.md.
--
-- THE ONE WRITER of `factionrealm.rows`, `factionrealm.lastRow` and `global.mutes` (architecture-§5).
local Store = {}
NS.Store = Store

--- The most rows, those of MAX_LANGUAGE_ROWS and MAX_LOOSE_ROWS aside.
Store.MAX_ROWS = 2000
--- The share of its words an ad must have in common with an earlier one to be a repeat of it (spec §4).
Store.SAME = 0.8
--- The same for a long ad of the same side and tags: when both have as many different words as LONG. A seller who words a long ad anew keeps most
--- of it, while two short ones may differ in the one word that counts.
Store.SAME_LONG, Store.LONG = 0.7, 15
--- How many of a player's latest rows a message is compared with.
Store.LOOK_BACK = 50
--- The most rows of one addon. One that prints a new line every second would push the players' ads off the board.
Store.MAX_ADDON_ROWS = 500
--- The most rows that only the language filter took, which are plain talk too. They have room of their own, so no ad goes
--- for them.
Store.MAX_LANGUAGE_ROWS = 500
--- The most rows of messages without a tag, for the same reason.
Store.MAX_LOOSE_ROWS = 1000
--- What a filter takes as its `tag` for the messages without one, and the counts as their key. No tag has such an id.
Store.UNFILTERED = "@unfiltered"

-- ---------------------------------------------------------------------------------------------
-- WHO: a sender in one form, "name-realm", lower case, so that "Mocka" and "Mocka-Samplerealm" are one player.
-- ---------------------------------------------------------------------------------------------

local MAX_KEYS = 1000
local keys, keyCount = {}, 0       -- sender as the client wrote it -> key, so a busy channel builds none twice

local function makeKey(sender)
    local name, realm = sender:match("^([^%-]*)%-?(.*)$")
    name = NS.Clean.Text(name).text
    if name == "" then return "" end
    return name .. "-" .. NS.Clean.Text(realm ~= "" and realm or NS.db.keys.realm).text:gsub(" ", "")
end

-- "" for no name at all.
local function personKey(sender)
    if type(sender) ~= "string" then return "" end
    local key = keys[sender]
    if not key then
        if keyCount >= MAX_KEYS then keys, keyCount = {}, 0 end
        key = makeKey(sender)
        keys[sender], keyCount = key, keyCount + 1
    end
    return key
end

-- ---------------------------------------------------------------------------------------------
-- THE ROWS IN USE, by id: the saved ones, or, when ads are kept for this session only, a table that is not saved
-- ---------------------------------------------------------------------------------------------

local session = {}
local rows                         -- one of the two, once opened
local bySender, count = {}, 0      -- a sender's key -> its rows, the last seen at the end; how many rows
local wordsOf = setmetatable({}, { __mode = "k" })      -- row -> { set, n }: its different words

-- The rows that have room of their own, so that no ad goes for them: `script`, those only the language filter took, and `loose`, those
-- without a tag. Each is a set and how many are in it.
local function newRooms() return { script = { rows = {}, n = 0 }, loose = { rows = {}, n = 0 } } end
local rooms = newRooms()
local roomOf = setmetatable({}, { __mode = "k" })      -- row -> the one of the two it is in

-- With the filter's tag and no other, or with no tag. One that lost the filter's when that was removed is known by its script and stays
-- among them. An addon's line without a tag is an ad like the rest.
local function roomFor(tags, script, addon)
    if tags[1] == nil then return script and rooms.script or not addon and rooms.loose or nil end
    return tags[1] == NS.Judge.LANGUAGE_TAG and tags[2] == nil and rooms.script or nil
end

local function leaveRoom(row)
    local room = roomOf[row]
    if room then room.rows[row], room.n, roomOf[row] = nil, room.n - 1, nil end
end

-- Called when a row came or got other tags.
local function noteRoom(row)
    local room = roomFor(row.tags, row.script, row.addon)
    if roomOf[row] == room then return end
    leaveRoom(row)
    if room then room.rows[row], room.n, roomOf[row] = true, room.n + 1, room end
end

-- Rows came into a room that are older than others in it, so which is the oldest is looked up again.
local function forgetOrder() rooms.script.line, rooms.loose.line = nil, nil end

--- Whether a row is a player's message without a tag, which the board lists under Unfiltered.
function Store.IsLoose(row) return row.tags[1] == nil and not row.addon end

local function link(row)
    local list = bySender[row.key]
    if not list then
        list = {}
        bySender[row.key] = list
    end
    list[#list + 1] = row
    count = count + 1
    noteRoom(row)
end

local function drop(row)
    local list = bySender[row.key]
    for i, other in ipairs(list) do
        if other == row then table.remove(list, i) break end
    end
    if #list == 0 then bySender[row.key] = nil end
    rows[row.id] = nil
    count = count - 1
    leaveRoom(row)
end

-- Asked before every use, because the setting, a new session or a wiped store can change which table it is.
local function open()
    local saved, brief = NS.World.Db().factionrealm.rows, NS.World.Db().global.keep == 0
    local home, other = brief and session or saved, brief and saved or session
    if rows == home then return end
    for id, row in pairs(other) do home[id], other[id] = row, nil end
    rows, bySender, count, rooms, roomOf = home, {}, 0, newRooms(), setmetatable({}, { __mode = "k" })
    local byTime = {}
    for _, row in pairs(rows) do byTime[#byTime + 1] = row end
    table.sort(byTime, function(a, b)
        if a.last ~= b.last then return a.last < b.last end
        return a.id < b.id
    end)
    for _, row in ipairs(byTime) do link(row) end
end

-- ---------------------------------------------------------------------------------------------
-- FILING
-- ---------------------------------------------------------------------------------------------

-- The words of a group call and the roles and classes it can ask for, out of the shipped lists as they are now.
local calls, asked, askedAt = {}, {}, nil

local function readAsked()
    if askedAt == NS.Rules.Revision() then return end
    askedAt, calls, asked = NS.Rules.Revision(), { looking = true }, {}
    for id, into in pairs({ looking = calls, role = asked, class = asked }) do
        local list = NS.Rules.Get("lists", id)
        for _, word in ipairs(list and list.words or {}) do into[word] = true end
    end
end

-- The other ways to write one: "need tank" and then "need tanks" asks for the same.
local ONE = { tanks = "tank", healer = "heal", healers = "heal", heals = "heal", pally = "paladin", lock = "warlock", sham = "shaman",
              shammy = "shaman", rshammy = "rsham", boomkin = "moonkin" }

local function asksFor(set, who)
    for word in pairs(set) do if asked[word] and (ONE[word] or word) == who then return true end end
    return false
end

local function lacksAsked(a, b)
    for word in pairs(a) do
        if asked[word] and not b[word] and not asksFor(b, ONE[word] or word) then return true end
    end
    return false
end

-- Whether two calls for a group ask for somebody else: "LF1M tank" and then "LF1M healer". That one word is the news.
local function asksAnew(theirs, ours)
    readAsked()
    for word in pairs(ours) do
        if calls[word] then return lacksAsked(theirs, ours) or lacksAsked(ours, theirs) end
    end
    return false
end

local function differentWords(row)
    local known = wordsOf[row]
    if known then return known end
    known = { set = {}, n = 0 }
    for word in row.text:gmatch("[^ ]+") do
        if not known.set[word] then known.set[word], known.n = true, known.n + 1 end
    end
    wordsOf[row] = known
    return known
end

-- How alike a row and a message are, or nil when it is not enough for a repeat. Two lines without a word are the same
-- when they are written the same.
local function likeness(row, raw, c, n, akin)
    local theirs = differentWords(row)
    local like = NS.Clean.Likeness(theirs.set, theirs.n, c.set, n) or (row.raw == raw and 1 or 0)
    local enough = math.min(theirs.n, n) >= Store.LONG and akin(row) and Store.SAME_LONG or Store.SAME
    if like < enough or asksAnew(theirs.set, c.set) then return nil end
    return like
end

-- Where in a player's rows the one is that is most like this message, if one is alike enough: the latest of two as close. A message no
-- rule took is no repeat of an ad, or it would take the ad's tags away; only tags the player gave by hand hold for it too. The rows
-- without a tag are looked back at apart from the ads, so that a player's talk does not come between an ad and its repeat.
local function closest(list, raw, c, tags, since)
    local n, best, most = 0, nil, 0
    local side, wanted = NS.Side.Of(c), table.concat(tags, " ")
    local function akin(row) return row.side == side and (row.tagged or table.concat(row.tags, " ") == wanted) end
    for _ in pairs(c.set) do n = n + 1 end
    local talk, ads, untagged = Store.LOOK_BACK, Store.LOOK_BACK, tags[1] == nil
    for i = #list, 1, -1 do
        local row, look = list[i], false
        if Store.IsLoose(row) then
            look, talk = talk > 0, talk - 1
        elseif not untagged or row.tagged then
            look, ads = ads > 0, ads - 1
        end
        local like = look and row.last >= since and likeness(row, raw, c, n, akin)
        if like and like > most then best, most = i, like end
        if talk <= 0 and ads <= 0 then break end
    end
    return best
end

-- An addon's line has to be written the same: it leaves chat, so a word that is not on the board would be nowhere.
local function identical(list, raw, since)
    for i = #list, 1, -1 do if list[i].raw == raw and list[i].last >= since then return i end end
end

-- The sender's row this message repeats. It moves to the end. One that is too old to be kept is none, though it may be there still.
local function findRepeat(key, msg, c, tags, now)
    local list = bySender[key]
    if not list then return nil end
    local best
    local keep = NS.World.Db().global.keep
    local since = keep > 0 and now - keep or -math.huge
    if msg.kind == "addon" then best = identical(list, msg.raw, since) else best = closest(list, msg.raw, c, tags, since) end
    if not best then return nil end
    local row = table.remove(list, best)
    list[#list + 1] = row
    return row
end

-- What the board shows changed: one row, or with no id more than one. `isNew` only for a message that was filed.
local function changed(id, isNew) NS.bus:SendMessage(NS.MSG.ROWS_CHANGED, id, isNew) end

local function isOlder(a, b) return not b or a.last < b.last or (a.last == b.last and a.id < b.id) end

-- The oldest ad goes; a row with room of its own is not looked at.
local function dropOldest()
    local oldest
    for _, row in pairs(rows) do
        if (not oldest or row.last < oldest.last or (row.last == oldest.last and row.id < oldest.id)) and not roomOf[row] then oldest = row end
    end
    drop(oldest)
    changed(oldest.id)
end

-- A room's rows with the time each was last said, the oldest at the end. It serves until it is used up: what came later is newer than
-- all of it, and a row that was said again since is passed over. So a busy channel does not look at every row for every line.
local function lineUp(room)
    local line = {}
    for row in pairs(room.rows) do line[#line + 1] = { row = row, last = row.last } end
    table.sort(line, function(a, b) return isOlder(b.row, a.row) end)
    room.line = line
    return line
end

local function oldestOf(room, but)
    for _ = 1, 2 do
        local line = room.line or lineUp(room)
        while #line > 0 do
            local entry = table.remove(line)
            if entry.row ~= but and room.rows[entry.row] and entry.row.last == entry.last then return entry.row end
        end
        room.line = nil
    end
end

-- The same for one of the rooms, when there are more rows than there may be. `but`, the one just filed, stays.
local function trimRoom(room, most, but)
    while room.n > most do
        local oldest = oldestOf(room, but)
        if not oldest then return end
        drop(oldest)
        changed(oldest.id)
    end
end

-- Each row that has to go for it is told of.
local function newRow(key, msg, now, tags, script)
    local own = msg.kind == "addon" and bySender[key]
    if own and #own >= Store.MAX_ADDON_ROWS then
        local oldest = own[1]
        drop(oldest)
        changed(oldest.id)
    end
    while not roomFor(tags, script, msg.addon) and count - rooms.script.n - rooms.loose.n >= Store.MAX_ROWS do dropOldest() end
    local home = NS.World.Db().factionrealm
    home.lastRow = home.lastRow + 1
    local row = {
        id = home.lastRow, key = key, sender = msg.sender, kind = msg.kind, addon = msg.addon,
        count = 0, channels = {}, first = now, last = now,
    }
    rows[row.id] = row
    return row
end

--- File a message under its tags: as a repeat of a row its sender has, or as a new row. The row then says what was
--- said last. Answers the row, whether it is new, and for a repeat the seconds since the one before. `cleaned` may be
--- used again by the caller; `tags` is kept, so it must not be changed later. `script` is what the language filter found.
function Store.File(msg, cleaned, tags, now, script)
    open()
    -- a character's name holds no colon, so an addon is never taken for a player
    local key = msg.kind == "addon" and "addon:" .. tostring(msg.addon) or personKey(msg.sender)
    local row = findRepeat(key, msg, cleaned, tags, now)
    local isNew, quiet = row == nil, row and now - row.last
    if isNew then row = newRow(key, msg, now, tags, script) end
    if row.text ~= cleaned.text then row.text, wordsOf[row] = cleaned.text, nil end
    row.raw, row.price, row.guid = msg.raw, cleaned.price, msg.guid or row.guid
    local class = msg.class or row.class
    if row.class ~= class then row.class = class end
    row.side = msg.kind ~= "addon" and NS.Side.Of(cleaned) or nil      -- an addon neither offers nor wants
    if row.script ~= script then row.script = script end      -- naming a field a row has not makes room for it, also with nil
    if not row.tagged then row.tags = tags end
    row.count, row.last = row.count + 1, math.max(row.last, now)
    if msg.channel ~= nil then row.channels[msg.channel] = true end
    if isNew then link(row) else noteRoom(row) end
    trimRoom(rooms.script, Store.MAX_LANGUAGE_ROWS, row)
    trimRoom(rooms.loose, Store.MAX_LOOSE_ROWS, row)
    changed(row.id, isNew)
    return row, isNew, quiet
end

--- Take out a sender's rows without a tag that say the same as this message, which is about to be filed with one and for every time it
--- was said (modules/Learn.lua).
function Store.DropLoose(sender, raw, cleaned)
    open()
    local list, n = bySender[personKey(sender)] or {}, 0
    for _ in pairs(cleaned.set) do n = n + 1 end
    for i = #list, 1, -1 do
        local row = list[i]
        if Store.IsLoose(row) and not row.tagged and likeness(row, raw, cleaned, n, function() return false end) then
            drop(row)
            changed(row.id)
        end
    end
end

--- Give a row other tags, which later repeats of it keep; with none a player's message is listed under Unfiltered. Whether there is such
--- a row.
function Store.SetTags(id, tags)
    local row = Store.Get(id)
    if not row then return false end
    row.tags, row.tagged = {}, true
    for i, tag in ipairs(tags) do row.tags[i] = tag end
    noteRoom(row)
    forgetOrder()
    changed(id)
    return true
end

local function dropTagFrom(list, id)
    local any = false
    for _, row in pairs(list) do
        local left, has = {}, false
        for _, tag in ipairs(row.tags) do
            if tag == id then has = true else left[#left + 1] = tag end
        end
        if has then
            any, row.tags = true, left
            if #left == 0 then row.tagged = nil end
        end
    end
    return any
end

--- Take a tag that was removed off every row, also those of other realms and factions, since the tags are for the whole
--- account. A row that is left without a tag stays, and gets the rules' tags when it is said again.
function Store.DropTag(id)
    open()
    for _, home in pairs(NS.World.Db().sv.factionrealm or {}) do
        if home.rows and home.rows ~= rows then dropTagFrom(home.rows, id) end
    end
    if dropTagFrom(rows, id) then
        for _, row in pairs(rows) do noteRoom(row) end
        forgetOrder()
        changed()
    end
end

--- Note whether chat has shown a row since it was last quiet. Whether there is such a row.
function Store.SetShown(id, shown)
    local row = Store.Get(id)
    if not row then return false end
    row.shown = shown or nil
    return true
end

--- Take out the rows not seen for as long as ads are kept, and answer how many went.
function Store.Prune(now)
    open()
    local keep, gone = NS.World.Db().global.keep, 0
    if keep == 0 then return 0 end
    for _, row in pairs(rows) do
        if now - row.last > keep then
            drop(row)
            gone = gone + 1
        end
    end
    if gone > 0 then changed() end
    return gone
end

--- The same for the saved rows of the other realms and factions, which nothing else reads until a character of theirs logs in.
function Store.PruneOthers(now)
    open()
    local db = NS.World.Db()
    local keep, gone = db.global.keep, 0
    if keep == 0 then return 0 end
    for _, board in pairs(db.sv.factionrealm or {}) do
        if board.rows and board.rows ~= rows then
            for id, row in pairs(board.rows) do
                if now - (row.last or 0) > keep then board.rows[id], gone = nil, gone + 1 end
            end
        end
    end
    return gone
end

--- After the player changed how long ads are kept: what is older goes now, and with "this session only" nothing stays
--- saved, for no realm and faction. What is on the board then stays there until the session ends. The open suggestions
--- follow, since they hold messages too.
--- @param now number
function Store.ApplyKeep(now)
    local gone = Store.Prune(now)
    Store.PruneOthers(now)
    if NS.World.Db().global.keep == 0 then
        for _, board in pairs(NS.World.Db().sv.factionrealm or {}) do
            board.rows = {}
        end
    end
    NS.Learn.ApplyKeep(now)
    if gone == 0 then changed() end
end

local muted = {}        -- this session's mutes, below

-- What belongs to the player's own board or to a demo's (core/World.lua).
NS.World.Hold(function(to)
    local was = { session = session, rows = rows, bySender = bySender, count = count, rooms = rooms, roomOf = roomOf, muted = muted }
    to = to or { session = {}, bySender = {}, count = 0, rooms = newRooms(), roomOf = setmetatable({}, { __mode = "k" }), muted = {} }
    session, rows, bySender, count, muted = to.session, to.rows, to.bySender, to.count, to.muted
    rooms, roomOf = to.rooms, to.roomOf
    return was
end)

-- ---------------------------------------------------------------------------------------------
-- READING. A row is READ ONLY.
-- ---------------------------------------------------------------------------------------------

--- One row by id, or nil.
function Store.Get(id)
    open()
    return rows[id]
end

--- How many rows there are, the blocked and the muted ones with them.
function Store.Count()
    open()
    return count
end

--- The addons that have rows, name -> how many.
function Store.Addons()
    open()
    local out = {}
    for _, row in pairs(rows) do
        if row.addon then out[row.addon] = (out[row.addon] or 0) + 1 end
    end
    return out
end

local function blockedTags()
    local out = {}
    for _, tag in ipairs(NS.Rules.All("tags")) do out[tag.id] = NS.Judge.TagChat(tag.id) == "block" end
    return out
end

-- Whether All lists a row: it is an ad, and no tag of it blocks.
local function isFree(row, blocked)
    if Store.IsLoose(row) then return false end
    for _, id in ipairs(row.tags) do if blocked[id] then return false end end
    return true
end

-- Whether a tag lists a row. A blocked one shows only under a tag that blocks it.
local function tagLists(row, tag, free, blocked)
    if tag == Store.UNFILTERED then return Store.IsLoose(row) end
    for _, id in ipairs(row.tags) do
        if id == tag then return free or blocked[id] end
    end
    return false
end

-- Count a row under each tag that lists it.
local function countTags(row, free, blocked, counts)
    if Store.IsLoose(row) then counts[Store.UNFILTERED] = (counts[Store.UNFILTERED] or 0) + 1 end
    for _, id in ipairs(row.tags) do
        if free or blocked[id] then counts[id] = (counts[id] or 0) + 1 end
    end
end

-- An addon's name in the form a search is cleaned to, so that "Mock_Talker" is found by what it is called.
local addonNames = {}
local function addonName(name)
    if not addonNames[name] then addonNames[name] = NS.Clean.Text(name).text end
    return addonNames[name]
end

local function holds(row, needle)
    if row.text:find(needle, 1, true) then return true end
    if row.addon then
        -- as it is written too: "lfg" is part of "LFGuildTools", which is cleaned to "lf guildtools"
        return addonName(row.addon):find(needle, 1, true) ~= nil or row.addon:lower():find(needle, 1, true) ~= nil
    end
    -- the player's name without the realm, which nearly everyone shares
    local _, last = row.key:find(needle, 1, true)
    return last ~= nil and last < row.key:find("-", 1, true)
end

--- The channels the rows were seen in, as a set of keys.
function Store.Channels()
    open()
    local out = {}
    for _, row in pairs(rows) do
        for key in pairs(row.channels) do out[key] = true end
    end
    return out
end

local function newestFirst(a, b)
    if a.last ~= b.last then return a.last > b.last end
    return a.id > b.id
end

-- Whether a row passes everything of a filter but its tag. `needle` is the search, cleaned.
local function passes(row, filter, needle)
    return (not filter.since or row.last >= filter.since)
        and (not filter.channel or row.channels[filter.channel] == true)
        and (not filter.side or row.side == filter.side)
        and (needle == "" or holds(row, needle))
end

-- Hand each row that passes a filter to `take(row, free)`, its tag aside and the muted players' left out.
local function eachPassing(filter, blocked, take)
    open()
    local needle = filter.search and NS.Clean.Text(filter.search).text or ""
    local always = NS.World.Db().global.mutes
    for _, row in pairs(rows) do
        if passes(row, filter, needle) and not (muted[row.key] or always[row.key]) then take(row, isFree(row, blocked)) end
    end
end

--- How many rows of the whole board each tag lists, tag id -> how many, the muted players' left out. A row that is blocked
--- counts only under the tags that block it, since no other one brings it out.
function Store.TagCounts()
    local blocked, counts = blockedTags(), {}
    eachPassing({}, blocked, function(row, free) countTags(row, free, blocked, counts) end)
    return counts
end

--- Whether an ad of a player's on the board has a tag, whoever gave it: a rule, or the player by hand.
function Store.PlayersHave(id)
    open()
    for _, row in pairs(rows) do
        if not row.addon then
            for _, tag in ipairs(row.tags) do if tag == id then return true end end
        end
    end
    return false
end

--- How many ads on the board are in each script, by the keys of NS.Script.KEYS, the muted players' left out.
function Store.ScriptCounts()
    local counts = {}
    eachPassing({}, {}, function(row)
        if row.script then counts[row.script] = (counts[row.script] or 0) + 1 end
    end)
    return counts
end

--- The rows a filter lets through, newest first, in a table of the caller's own. Every part of `filter` may be left
--- out: `tag` (an id, or UNFILTERED; without one every ad that is not blocked), `side`, `search` (in the player's name and the words),
--- `since` (a time) and `channel`. Then, as TagCounts, how many each tag would list with the rest of the filter, and how
--- many there would be without a tag.
--- @return table rows, table counts, number all
function Store.Query(filter)
    filter = filter or {}
    local blocked, out, counts, all = blockedTags(), {}, {}, 0
    eachPassing(filter, blocked, function(row, free)
        countTags(row, free, blocked, counts)
        if free then all = all + 1 end
        if filter.tag == nil and free or filter.tag ~= nil and tagLists(row, filter.tag, free, blocked) then out[#out + 1] = row end
    end)
    table.sort(out, newestFirst)
    return out, counts, all
end

-- ---------------------------------------------------------------------------------------------
-- MUTES: by key, for good (saved, for the whole account) or for this session
-- ---------------------------------------------------------------------------------------------

local function muteOf(sender)
    local always = NS.World.Db().global.mutes
    if next(always) == nil and next(muted) == nil then return nil end
    local key = personKey(sender)
    return always[key] or muted[key]
end

--- Whether this player is muted.
function Store.IsMuted(sender) return muteOf(sender) ~= nil end

--- Note that a muted player's message was stopped.
function Store.CountMuted(sender, class)
    local mute = muteOf(sender)
    if not mute then return end
    mute.stopped = mute.stopped + 1
    if class and not mute.class then mute.class = class end
end

-- `who` is a name, or the key of a mute from Store.Mutes: a name alone would mean someone of this realm.
local function keyOf(who)
    return (NS.World.Db().global.mutes[who] or muted[who]) and who or personKey(who)
end

--- Whether a name as chat writes it is the player's own character.
function Store.IsOwn(name) return personKey(name) == personKey(NS.db.keys.char) end

-- The class of a player with an ad on the board, or nil.
local function classOf(key)
    open()
    local list = bySender[key]
    return list and NS.UI.ClassOf(list[#list])
end

--- The class of someone who is muted, by name or by the key of their mute, or nil.
function Store.MutedClass(who)
    local key = keyOf(who)
    local mute = NS.World.Db().global.mutes[key] or muted[key]
    return mute and mute.class
end

--- Mute a player, by name or by the key of their mute, for good, or with `brief` for this session; the later choice
--- holds. False when that is no name.
function Store.Mute(who, brief)
    local key = keyOf(who)
    if key == "" then return false end
    local mute = NS.World.Db().global.mutes[key] or muted[key]
    if not mute then
        local name = who:match("^%s*(.-)%s*$")
        mute = { name = name, realm = not name:find("-", 1, true) and NS.db.keys.realm or nil, stopped = 0, class = classOf(key) }
    end
    NS.World.Db().global.mutes[key] = not brief and mute or nil
    muted[key] = brief and mute or nil
    changed()
    return true
end

--- Unmute a player, by name or by the key of their mute. Whether there was one to take off.
function Store.Unmute(who)
    local key = keyOf(who)
    if not (NS.World.Db().global.mutes[key] or muted[key]) then return false end
    NS.World.Db().global.mutes[key], muted[key] = nil, nil
    changed()
    return true
end

-- A mute's name, with the realm when it was given without one on another realm.
local function nameOf(mute)
    if not mute.realm or mute.realm == NS.db.keys.realm then return mute.name end
    return mute.name .. "-" .. mute.realm
end

--- The mute list by name: { { key, name, stopped, session } }. `key` is for Mute and Unmute.
function Store.Mutes()
    local out = {}
    for brief, list in pairs({ [true] = muted, [false] = NS.World.Db().global.mutes }) do
        for key, mute in pairs(list) do
            out[#out + 1] = { key = key, name = nameOf(mute), stopped = mute.stopped, session = brief }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end
