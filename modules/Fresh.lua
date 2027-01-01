local _, NS = ...
-- modules/Fresh.lua — NS.Fresh, what is new on the board since the player last looked: the one model behind the floating ring,
-- ticker and tag stack (modules/Float.lua), their list (modules/FreshList.lua) and the broker (modules/Broker.lua).
-- It holds ids of the board's own rows and counts, never an ad.
-- docs/data-flow.md, "The floating buttons".
--
-- WHAT IS NEW. An ad that went on the board as a row of its own while the board was not on the screen, until the board opens. The
-- same ad said again is not new, and comes first among the latest again. Not counted: an addon's lines, the player's own ads,
-- muted players, blocked ads, and ads that only have tags the player left out.
--
-- NOTING IS LIGHT. The message comes from inside the client's chat code, many times a second: the id is noted, and a timer
-- started only when something shows it. Everything that came until it fires is one draw (Fresh.Draw).
--
-- IT COUNTS while the addon is on, with every floating button off too: the addon cannot know whether a bar shows the broker.
--
-- Nothing is saved: it lasts for the session.
--
-- LOAD ORDER. After core/Bus.lua (its bus target), core/World.lua and core/ChatSorter.lua (NS.STAND_UP), at FILE SCOPE, and before
-- modules/Float.lua, which stops it with the addon, and modules/Broker.lua.
local Fresh = {}
NS.Fresh = Fresh

local Store = NS.Store

Fresh.DRAW_S = 0.2      -- how long what came waits, so that a burst is one draw
Fresh.LATEST = 16       -- how many of the latest ads are remembered
Fresh.PARTS = 16        -- the parts of the ring; its texture is a sixteenth of the circle

local lastSeq = 0       -- one count for every board and the whole session, so that no two ads ever have the same number
local change = 0        -- another one whenever what was counted may not count any more

-- new: row id -> when it came, as a number that only grows. under: row id -> the tags it was counted under. tags: tag id ->
-- { n, seq }. first: tag id -> how many go by it, each ad under one tag only. latest: row ids, the newest last. change: the one this
-- was counted at; the player's own may lie behind during a demo.
local function nothing() return { new = {}, under = {}, count = 0, tags = {}, first = {}, latest = {}, seq = 0, change = change } end
local state = nothing()
local hot               -- the tag of the newest new ad since the last draw
local seeing            -- the one tag being opened, or nil
local timer

NS.World.Hold(function(to)
    local was = state
    state = to or nothing()
    return was
end)

-- ---------------------------------------------------------------------------------------------
-- WHAT COUNTS
-- ---------------------------------------------------------------------------------------------

--- Whether the player lets a tag count.
function Fresh.Counts(id) return NS.db.profile.float.skip[id] ~= true end

-- The first of a row's tags that counts, or nil when the row does not.
local function countedTag(row)
    if row.kind == "addon" then return nil end
    local first
    for _, id in ipairs(row.tags) do
        local tag = NS.Rules.Get("tags", id)
        if tag then
            if NS.Judge.TagChat(id) == "block" then return nil end
            if not first and Fresh.Counts(id) then first = tag end
        end
    end
    if first and row.sender and (Store.IsOwn(row.sender) or Store.IsMuted(row.sender)) then return nil end
    return first
end

-- One more new ad, `tag` the one it goes by.
local function addNew(row, tag, seq)
    state.count = state.count + 1
    state.first[tag.id] = (state.first[tag.id] or 0) + 1
    state.under[row.id] = row.tags
    for _, id in ipairs(row.tags) do
        if Fresh.Counts(id) then
            local under = state.tags[id] or { n = 0, seq = 0 }
            state.tags[id] = under
            under.n, under.seq = under.n + 1, math.max(under.seq, seq)
        end
    end
end

-- Count anew, without the rows that are gone or do not count any more.
local function recount()
    state.change = change
    state.count, state.tags, state.first, state.under = 0, {}, {}, {}
    for id, seq in pairs(state.new) do
        local row = Store.Get(id)
        local tag = row and countedTag(row)
        if tag then
            addNew(row, tag, seq)
        else
            state.new[id] = nil
        end
    end
    local kept = {}
    for _, id in ipairs(state.latest) do
        local row = Store.Get(id)
        if row and countedTag(row) then kept[#kept + 1] = id end
    end
    state.latest = kept
end

-- What is counted, right as of now. Everything that reads it comes through here.
local function current()
    if state.change ~= change then recount() end
    return state
end

local function noteChange() change = change + 1 end

-- ---------------------------------------------------------------------------------------------
-- WHAT COMES
-- ---------------------------------------------------------------------------------------------

--- Draw all that shows what is new. `tag`: an ad of it just came.
function Fresh.Draw(tag)
    NS.Float.Paint(tag)
    NS.Broker.Paint()
    NS.FreshList.Repaint()
end

local function onTimer()
    timer = nil
    local tag = hot
    hot = nil
    Fresh.Draw(tag)
end

--- Whether anything shows what is new: one of the three on the screen, or the broker, which is there whenever its library is.
function Fresh.IsWatched()
    return not NS.IsStoodDown() and (NS.Broker.Object() ~= nil or NS.Float.AnyShown())
end

local function drawSoon()
    if not timer and Fresh.IsWatched() then timer = NS.addon:ScheduleTimer(onTimer, Fresh.DRAW_S) end
end

-- The latest ad now, with the next number.
local function putLast(id)
    lastSeq = lastSeq + 1
    state.seq = lastSeq
    local latest = state.latest
    for i, other in ipairs(latest) do
        if other == id then table.remove(latest, i) break end
    end
    latest[#latest + 1] = id
    if #latest > Fresh.LATEST then table.remove(latest, 1) end
end

local function sameTags(a, b)
    if #a ~= #b then return false end
    for i, id in ipairs(a) do if b[i] ~= id then return false end end
    return true
end

-- An ad that was said again may have other tags now, and with them may not count any more.
local function isOutdated(row, tag)
    local under = state.under[row.id]
    if under then return not tag or not sameTags(under, row.tags) end
    if tag then return false end
    for _, id in ipairs(state.latest) do if id == row.id then return true end end
    return false
end

-- `isNew`: true for a row that was not there, false for one that was said again, nil when no message came.
local function onRowsChanged(_, id, isNew)
    if not id or isNew == nil then
        noteChange()
        return drawSoon()
    end
    local row = Store.Get(id)
    local tag = row and countedTag(row)
    if row and isOutdated(row, tag) then
        noteChange()
        drawSoon()
    end
    if not tag then return end
    putLast(id)
    local behind = NS.World.Demo() and not NS.World.Kind()      -- a real ad while the made-up ones are on show
    if isNew and (behind or not NS.Board.OnScreen()) then
        state.new[id] = state.seq
        addNew(row, tag, state.seq)
    end
    if behind then return end
    if isNew then hot = tag end
    drawSoon()
end

-- A tag has another name, color, place or chat setting, or is gone.
local function onTagsChanged()
    noteChange()
    drawSoon()
end

Fresh.__ev = NS.NewBusTarget()
if Fresh.__ev then
    Fresh.__ev:RegisterMessage(NS.MSG.ROWS_CHANGED, onRowsChanged)
    Fresh.__ev:RegisterMessage(NS.MSG.TAGS_CHANGED, onTagsChanged)
end

-- ---------------------------------------------------------------------------------------------
-- WHAT THOSE THAT SHOW IT READ
-- ---------------------------------------------------------------------------------------------

function Fresh.Count() return current().count end

--- The number of the ad that came last, new or said again; 0 before the first. No other ad has it.
function Fresh.Seq() return state.seq end

local ORDER = {
    busy   = function(a, b) return a.n > b.n end,
    newest = function(a, b) return a.seq > b.seq end,
}

--- The tags with something new: { tag, n, seq } each, in the tags' own order, or "busy" for the most first or "newest".
function Fresh.Tags(order)
    local out, tags = {}, current().tags
    for i, tag in ipairs(NS.Rules.All("tags")) do
        local new = tags[tag.id]
        if new then out[#out + 1] = { tag = tag, n = new.n, seq = new.seq, at = i } end
    end
    local first = ORDER[order]
    if first then
        table.sort(out, function(a, b)
            if first(a, b) then return true end
            return not first(b, a) and a.at < b.at
        end)
    end
    return out
end

--- The latest ads as rows of the board, the newest first, `most` at the most.
function Fresh.Latest(most)
    local out, latest = {}, current().latest
    for i = #latest, 1, -1 do
        if #out >= most then break end
        out[#out + 1] = Store.Get(latest[i])
    end
    return out
end

-- The share furthest from what is due to it: short of it with `sign` 1, over it with -1. One of `least` parts gives none up.
local function furthest(shares, sign, least)
    local best, most
    for _, s in ipairs(shares) do
        local off = sign * (s.due - s.n)
        if (sign > 0 or s.n > least) and (not most or off > most) then best, most = s, off end
    end
    return best
end

--- The tag of each part of the ring, those of one tag side by side, in the tags' order. An ad is under the first of its tags
--- that counts. Up to PARTS new ads have a part each. Past that the parts are shared out by the largest remainder, each tag at
--- least one while there are no more tags than parts.
function Fresh.Shares()
    local first, shares, count, sum = current().first, {}, 0, 0
    for _, tag in ipairs(NS.Rules.All("tags")) do
        local n = first[tag.id]
        if n then
            shares[#shares + 1] = { tag = tag, new = n }
            count = count + n
        end
    end
    local parts = math.min(Fresh.PARTS, count)
    local least = #shares <= parts and 1 or 0
    for _, s in ipairs(shares) do
        s.due = parts * s.new / count
        s.n = math.max(math.floor(s.due), least)
        sum = sum + s.n
    end
    while sum ~= parts do
        local sign = sum < parts and 1 or -1
        local s = furthest(shares, sign, least)
        s.n, sum = s.n + sign, sum + sign
    end
    local out = {}
    for _, s in ipairs(shares) do
        for _ = 1, s.n do out[#out + 1] = s.tag end
    end
    return out
end

--- The tag an ad goes by, or nil.
function Fresh.TagOf(row) return countedTag(row) end

-- A message without the client's codes: no colors, links, pictures or raid signs, on one line.
local function plain(raw)
    if NS.Compat.IsSecret(raw) or type(raw) ~= "string" then return "" end
    return (NS.Clean.Shown(raw):gsub("||", "/"):gsub("|[cC]%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|[rR]", "")
        :gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|[nN]", " ")
        :gsub("|", ""):gsub("{%w+}", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

local words = setmetatable({}, { __mode = "k" })      -- row -> { raw, name, text }

--- What the ticker, the broker and the list (modules/FreshList.lua) say of a row: the player's name without the realm, and the message in plain words.
--- @return string, string
function Fresh.Words(row)
    if NS.Compat.IsSecret(row.raw) then return "", "" end
    local said = words[row]
    if not said or said.raw ~= row.raw then
        said = { raw = row.raw, name = plain(NS.Board.Look(row).name), text = plain(row.raw) }
        words[row] = said
    end
    return said.name, said.text
end

-- ---------------------------------------------------------------------------------------------
-- SEEN
-- ---------------------------------------------------------------------------------------------

--- The player has seen what is new, or with a tag's id that tag's.
function Fresh.Seen(tag)
    if tag then
        for id in pairs(state.new) do
            local row = Store.Get(id)
            for _, has in ipairs(row and row.tags or {}) do
                if has == tag then state.new[id] = nil break end
            end
        end
    else
        state.new = {}
    end
    recount()
    Fresh.Draw()
end

--- The player has seen these rows of the board: what another pick on the open board lists (modules/Board.lua).
function Fresh.SeenRows(rows)
    NS.Notify.SeenOnBoard(rows)
    if current().count == 0 then return end
    local any = false
    for _, row in ipairs(rows) do
        if state.new[row.id] then state.new[row.id], any = nil, true end
    end
    if not any then return end
    recount()
    Fresh.Draw()
end

--- The board may have come on the screen (modules/Window.lua, modules/Tabs.lua): then everything new is seen, and what
--- addons printed with it. Test mode's stays, as its ads do (Pretend).
function Fresh.OnBoard()
    if seeing or not NS.Board.OnScreen() then return end
    if current().count > 0 then Fresh.Seen() end
    if NS.World.Kind() ~= "test" then NS.Notify.SeenOnBoard() end
end

-- An ad may have come while a demo's board was on the screen, and now the player's own is there.
NS.World.AFTER_TURN[#NS.World.AFTER_TURN + 1] = function()
    if not NS.World.Demo() then Fresh.OnBoard() end
end

--- Open the board on one tag with `open(tag)`, so that only this tag's count goes.
function Fresh.SeeOnly(tag, open)
    seeing = tag
    local ok, err = pcall(open, tag)
    seeing = nil
    Fresh.Seen(tag)
    if not ok then error(err, 0) end
end

--- Which tags count was changed, or the profile that says so.
Fresh.Recount = noteChange

-- While the addon was off nobody heard of ads that left the board. Before Float's step and Broker's, which draw.
NS.STAND_UP[#NS.STAND_UP + 1] = noteChange

--- Take in what changed while nothing was drawn.
function Fresh.Refresh() current() end

--- Test mode's board: all of it counts as new, though the window is open beside it.
function Fresh.Pretend()
    state = nothing()
    local rows = Store.Query({})
    for i = #rows, 1, -1 do
        if countedTag(rows[i]) then
            putLast(rows[i].id)
            state.new[rows[i].id] = state.seq
        end
    end
    recount()
    Fresh.Draw()
end

--- Draw nothing any more: nothing shows it. What is new stays.
function Fresh.Stop()
    if timer then NS.addon:CancelTimer(timer) end
    timer, hot = nil, nil
end
