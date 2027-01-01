local _, NS = ...
-- modules/Board.lua — NS.Board, the window's Board tab: which rows it lists and in which order, when it draws, and what
-- can be done with a row. modules/BoardView.lua draws it and registers here (Board.VIEW).
--
-- WHAT IS PICKED (the search, the one tag or All, the side, the other filters, the order and the row looked at) lasts for
-- the session.
--
-- WHEN IT DRAWS. NS.MSG.ROWS_CHANGED may come many times a second from inside the client's chat code, so the handler only
-- starts a timer, and only while the board can be seen; everything that came until it fires is one draw. What the
-- player asks for is drawn at once. With nothing new it draws every AGE_S, for the ages.
--
-- THE LIST HOLDS STILL while the mouse is over it: the rows on show keep their places, their numbers still change, and a
-- line under them says how many are waiting. They come in once the mouse leaves, or at a click on that line.
--
-- Nothing is made for a row while the list scrolls: what a row says is kept for as long as it stays the same (lookOf).
--
-- LOAD ORDER. Reads NS.Perf (core/PerfSetup.lua), registers the Board tab (modules/Tabs.lua), makes its bus target (core/Bus.lua) and adds its step to
-- NS.STAND_DOWN (core/ChatSorter.lua) at FILE SCOPE.

local Board = {}
NS.Board = Board
local L, Compat, Store, Perf = NS.L, NS.Compat, NS.Store, NS.Perf

--- What draws it: { build = fn(pane) -> view, paint = fn(view) }. A view has `frame`, `list` (NS.MakeList), `listHost`
--- (the frame the mouse is looked for on), `newLine`, `empty` and the filter bar's controls.
Board.VIEW = {}

Board.DRAW_S = 0.5      -- how long a change waits, so that a burst is one draw
Board.HOLD_S = 0.5      -- how often a held list looks whether the mouse has left
Board.AGE_S = 30
Board.OLD_S = 3600      -- a row not seen for this long is dimmed
Board.OLD_ALPHA = 0.5

local HOUR, DAY = 3600, 86400

local function nothingPicked()
    return { tag = nil, side = nil, search = "", since = nil, channel = nil, sort = "age", desc = true, row = nil }
end
local picked = nothingPicked()

local function noCounts() return { all = 0, tags = {} } end

local view                             -- once built
local items, onShow = {}, {}           -- the rows listed, and the same as a set
local counts = noCounts()              -- how many rows All and each tag would list
local waiting, held = 0, false         -- rows the held list has not taken in, and whether it is held
local now = 0                          -- the time of the last draw, which the ages are from
local timer, timerDelay

-- ---------------------------------------------------------------------------------------------
-- WORDS
-- ---------------------------------------------------------------------------------------------

local CHANNELS = {
    trade = L["Trade"], services = L["Services"], lfg = L["Group finder"], general = L["General"], say = L["Say"],
    yell = L["Yell"], guild = L["Guild"], party = L["Party"], raid = L["Raid"], system = L["System"],
}

local function channelName(key) return CHANNELS[key] or (tostring(key):gsub("^#", "")) end

--- The keys of the channels a rule can be kept to: the game's own, those there are ads from, and those in `also`.
function Board.ChannelKeys(also)
    local out, seen = {}, {}
    local function add(key) if not seen[key] then out[#out + 1], seen[key] = key, true end end
    for key in pairs(CHANNELS) do add(key) end
    for key in pairs(Store.Channels()) do add(key) end
    for _, key in ipairs(also or {}) do add(key) end
    table.sort(out, function(a, b) return channelName(a) < channelName(b) end)
    return out
end

--- The names of some channels, given by their keys, in one line.
function Board.ChannelNames(keys)
    local out = {}
    for i, key in ipairs(keys) do out[i] = channelName(key) end
    table.sort(out)
    return table.concat(out, ", ")
end

local ages = {}      -- the few texts there are, each made once

--- How long ago, in one short word.
function Board.Age(seconds)
    local minutes = math.max(0, math.floor(seconds / 60))
    if minutes < 1 then return L["now"] end
    local text = ages[minutes]
    if not text then
        if minutes < 60 then text = L["%dm"]:format(minutes)
        elseif minutes < 1440 then text = L["%dh"]:format(math.floor(minutes / 60))
        else text = L["%dd"]:format(math.floor(minutes / 1440)) end
        ages[minutes] = text
    end
    return text
end

-- "2g50s" as copper; nil for no price.
local COPPER = { k = 10000000, g = 10000, s = 100, c = 1 }
local function worth(price)
    if type(price) ~= "string" then return nil end
    local sum, any = 0, false
    for amount, unit in price:lower():gmatch("([%d%.]+)([kgsc])") do
        sum, any = sum + (tonumber(amount) or 0) * COPPER[unit], true
    end
    return any and sum or nil
end

-- A message on one line: its signs as pictures, and without the pictures and breaks of its own, which would not fit.
local function oneLine(raw)
    local text = raw:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|n", " "):gsub("[\r\n]+", " ")
    return (Compat.ChatIcons(NS.Clean.Shown(text)))
end

local looks = setmetatable({}, { __mode = "k" })      -- row -> what it says on the board

--- What a row says on the board: { line, name, full (the name with its realm), worth, count }.
local function lookOf(row)
    local look = looks[row]
    if look and look.raw == row.raw then
        if look.n ~= row.count then look.n, look.count = row.count, tostring(row.count) end
        return look
    end
    local full = row.addon or row.sender or L["Unknown"]
    look = { raw = row.raw, line = oneLine(row.raw), full = full, n = row.count, count = tostring(row.count),
             name = row.addon or full:match("^([^%-]+)") or full, worth = worth(row.price) }
    look.sorted = look.name:lower()
    looks[row] = look
    return look
end
Board.Look = lookOf

--- Where a row was seen, in words.
function Board.SeenIn(row)
    if row.addon then return L["An addon's own message"] end
    local out = {}
    for key in pairs(row.channels) do out[#out + 1] = channelName(key) end
    table.sort(out)
    return table.concat(out, ", ")
end

-- ---------------------------------------------------------------------------------------------
-- WHAT IS LISTED
-- ---------------------------------------------------------------------------------------------

local tagRank = {}      -- tag id -> its place, for the order by tags

local SORT_BY = {
    age     = function(row) return row.last end,
    count   = function(row) return row.count end,
    player  = function(row) return lookOf(row).sorted end,
    message = function(row) return row.text end,
    price   = function(row) return lookOf(row).worth end,
    tags    = function(row) return tagRank[row.tags[1]] end,
    side    = function(row) return row.side end,      -- "offer" comes before "want"
}
-- The columns whose first click puts the largest on top.
local LARGE_FIRST = { age = true, count = true }

local keyOf = {}

-- The order of two rows with a value, then a row without one, then the newest.
local function before(a, b)
    local x, y = keyOf[a], keyOf[b]
    if x ~= y then
        if x == nil or y == nil then return y == nil end
        if picked.desc then return x > y end
        return x < y
    end
    if a.last ~= b.last then return a.last > b.last end
    return a.id > b.id
end

local function order(list)
    if picked.sort == "age" and picked.desc then return end      -- as the store hands them over
    for i, tag in ipairs(NS.Rules.All("tags")) do tagRank[tag.id] = i end
    local read = SORT_BY[picked.sort]
    for _, row in ipairs(list) do keyOf[row] = read(row) end
    table.sort(list, before)
    for _, row in ipairs(list) do keyOf[row] = nil end
end

-- The line under All on the board, for what no rule took. No tag of the rules': it cannot be changed, and no rule gives it.
Board.UNFILTERED = { id = Store.UNFILTERED, name = L["Unfiltered"], color = "8f969e" }
local UNTAGGED = { Board.UNFILTERED }

--- The tags to show on a row, as NS.UI.Chips takes them.
function Board.ChipsOf(row) return Store.IsLoose(row) and UNTAGGED or row.tags end

local function query()
    now = Compat.ServerTime()
    if picked.tag and picked.tag ~= Store.UNFILTERED and not NS.Rules.Get("tags", picked.tag) then picked.tag = nil end      -- it was removed
    local list
    list, counts.tags, counts.all = Store.Query({ tag = picked.tag, side = picked.side, search = picked.search,
        channel = picked.channel, since = picked.since and now - picked.since or nil })
    order(list)
    return list
end

local function take(list)
    items = list
    for row in pairs(onShow) do onShow[row] = nil end
    for _, row in ipairs(list) do onShow[row] = true end
    waiting, held = 0, false
end

local function countWaiting(list)
    waiting = 0
    for _, row in ipairs(list) do
        if not onShow[row] then waiting = waiting + 1 end
    end
end

-- ---------------------------------------------------------------------------------------------
-- DRAWING
-- ---------------------------------------------------------------------------------------------

--- The view, or nil before its first draw.
function Board.CurrentView() return view end

--- Whether the board can be seen: the window is open, not folded, and on this tab.
function Board.OnScreen()
    return NS.Window.IsShown() and not NS.Window.IsFolded() and NS.Tabs.Active() == "board"
end

local arm
local changed = false      -- something came in since the last draw

local function pointed() return view.listHost:IsMouseOver() == true end

local function nothingPickedButOrder()
    return not (picked.tag or picked.side or picked.since or picked.channel) and picked.search == ""
end

local function paint()
    if view.list then
        view.newLine:SetShown(waiting > 0)
        if waiting > 0 then view.newLine.text:SetText(L["%d new"]:format(waiting)) end
        view.list:SetCount(#items)
        local none = #items == 0
        view.empty:SetShown(none)
        if none then
            view.empty:SetText((Store.Count() == 0 or nothingPickedButOrder()) and L["No ads yet. They show up here as they come in."]
                or L["No ad fits what you picked. Clear takes every filter off."])
        end
    end
    Board.VIEW.paint(view)
end

-- One draw. `asked`: the player did something, so the list does not wait for the mouse.
local function draw(asked)
    if not (view and Board.OnScreen()) then return end
    local t0 = Perf.on and debugprofilestop()
    changed = false
    local list = query()
    if asked or not pointed() then
        take(list)
    else
        held = true
        countWaiting(list)
    end
    paint()
    NS.Tabs.PaintFooter()
    if t0 then Perf.Note("boardDraw", debugprofilestop() - t0) end
    arm(held and Board.HOLD_S or Board.AGE_S)
end

local function onTimer()
    timer, timerDelay = nil, nil
    if not Board.OnScreen() then return end
    -- a held list is not read again only to see whether the mouse is still there
    if held and not changed and pointed() and Compat.ServerTime() - now < Board.AGE_S then
        return arm(Board.HOLD_S)
    end
    draw(false)
end

-- Have the next draw in `delay` seconds at the latest.
arm = function(delay)
    if timer then
        if timerDelay <= delay then return end
        NS.addon:CancelTimer(timer)
    end
    timer, timerDelay = NS.addon:ScheduleTimer(onTimer, delay), delay
end

local function onRowsChanged()
    changed = true
    if timer and timerDelay <= Board.DRAW_S then return end
    if Board.OnScreen() then arm(Board.DRAW_S) end
end

--- Draw the board now, with what is there now.
function Board.Refresh() draw(true) end

-- From the top, after another filter or order.
local function redraw()
    if view and view.list then view.list:SetOffset(0) end
    draw(true)
    if view and Board.OnScreen() then NS.Fresh.SeenRows(items) end
    if NS.State.debug then
        NS.Debug("UI", "board: %d of %d rows, by %s %s", #items, Store.Count(), picked.sort, picked.desc and "down" or "up")
    end
end

--- The rows listed, first to last. READ ONLY.
function Board.Items() return items end
--- How many rows there are under All and under each tag with the search, the side and the other filters as they are:
--- { all, tags = { id -> n } }. READ ONLY.
function Board.Counts() return counts end
--- What is picked: { tag (nil for All), side, search, since, channel, sort, desc, row }. READ ONLY.
function Board.Picked() return picked end

-- ---------------------------------------------------------------------------------------------
-- WHAT THE PLAYER PICKS
-- ---------------------------------------------------------------------------------------------

function Board.SetSearch(text)
    if text == picked.search then return end
    picked.search = text
    redraw()
end

--- Only rows with this tag, or with NS.Store.UNFILTERED those without one; nil for All, which leaves both these and the blocked ones out.
function Board.SetTag(id)
    if id == picked.tag then return end
    picked.tag = id
    redraw()
end

--- Only rows of one side, "offer" or "want"; nil for both and for those with neither.
function Board.SetSide(side)
    if side == picked.side then return end
    picked.side = side
    redraw()
end

--- Only rows seen in the last so many seconds; nil for any time.
function Board.SetSince(seconds)
    picked.since = seconds
    redraw()
end

--- Only rows seen in this channel; nil for any.
function Board.SetChannel(key)
    picked.channel = key
    redraw()
end

-- Put what is picked in the search box, after taking in what was typed a moment ago.
local function fillSearch()
    local box = view and view.search
    if not box then return end
    NS.Widgets.SearchFlush(box)
    if box:GetText() ~= picked.search then box:SetText(picked.search) end
end

-- Take every filter off but these two. What was typed a moment ago comes first, or it would come after.
local function filterBy(tag, search)
    if view and view.search then NS.Widgets.SearchFlush(view.search) end
    picked.tag, picked.side, picked.search, picked.since, picked.channel = tag, nil, search, nil, nil
end

function Board.ClearFilters()
    filterBy(nil, "")
    fillSearch()
    redraw()
end

--- Put the list in the order of a column, or turn it round when it is in that order already.
function Board.SortBy(column)
    if picked.sort == column then
        picked.desc = not picked.desc
    else
        picked.sort, picked.desc = column, LARGE_FIRST[column] == true
    end
    redraw()
end

--- Look at one row, by its id; nil for none. The list stays where it is.
function Board.Select(id)
    picked.row = id
    if view and Board.OnScreen() then paint() end
end

-- Open the window on this tab with nothing picked but these.
local function open(tag, search, id)
    filterBy(tag, search)
    picked.row = id
    NS.Window.Show()
    if NS.Window.IsFolded() then NS.Window.ToggleFold() end
    NS.Tabs.Select("board")
    fillSearch()
    redraw()
end

-- What has to be picked for a row to be listed: a tag that blocks it, Unfiltered for one without a tag, or nil.
local function listedUnder(row)
    if Store.IsLoose(row) then return Store.UNFILTERED end
    for _, id in ipairs(row.tags) do
        if NS.Judge.TagChat(id) == "block" then return id end
    end
end

--- Open the board at a row, by its id, whatever is picked now. False when it is not listed any more.
function Board.Reveal(id)
    local row = Store.Get(id)
    if not row then return false end
    open(listedUnder(row), "", id)
    for i, listed in ipairs(items) do
        if listed == row then
            if view and view.list then view.list:ScrollTo(i) end
            return true
        end
    end
    return false
end

--- Open the board on one tag, as it is there, blocked or not. What is new under other tags stays new.
function Board.OpenTag(id)
    NS.Fresh.SeeOnly(id, function(tag) open(tag, "", nil) end)
end

-- The newest of `row` and what an addon printed that is listed under this tag, or under All without one. The second answer is
-- true when that is another one.
local function newerOf(row, name, tag)
    for _, other in ipairs((NS.Store.Query({ tag = tag, search = name }))) do
        if other.addon == name then
            if row and (other.last < row.last or other.last == row.last and other.id <= row.id) then break end
            return other, true
        end
    end
    return row, false
end

--- Open the board on what an addon printed, the newest line looked at. When a tag blocks that one, it is on that tag.
function Board.ShowAddon(name)
    local newest, tag = newerOf(nil, name, nil), nil
    for _, other in ipairs(NS.Rules.All("tags")) do
        if NS.Judge.TagChat(other.id) == "block" then
            local isNewer
            newest, isNewer = newerOf(newest, name, other.id)
            if isNewer then tag = other.id end
        end
    end
    open(tag, name, nil)
    if items[1] then Board.Select(items[1].id) end
end

-- ---------------------------------------------------------------------------------------------
-- WHAT CAN BE DONE WITH A ROW
-- ---------------------------------------------------------------------------------------------

-- The name of a row's player, for a line in chat.
local function nameIn(row) return NS.UI.NameWords(lookOf(row).name, NS.UI.ClassOf(row)) end

-- Whether the row is one of test mode's or a simulation's, and the line that says why nothing is done with its player.
local function isMadeUp(row)
    if not NS.World.Kind() then return false end
    NS.Print(L["%s is made up, so there is nobody to whisper, invite or look up."]:format(nameIn(row)))
    return true
end

local function tell(what, row, done)
    NS.Debug("UI", "board: %s for row %d, done=%s", what, row.id, done)
    if not done then NS.Print(L["The game did not take that."]) end
end

--- Begin a whisper to the row's player: the chat box opens, and nothing is sent.
function Board.Whisper(row)
    if not isMadeUp(row) then tell("whisper", row, Compat.SendTell(row.sender)) end
end

function Board.Invite(row)
    if not isMadeUp(row) then tell("invite", row, Compat.InviteByName(row.sender)) end
end

function Board.OpenCard(row)
    if isMadeUp(row) then return end
    if not Compat.OpenPlayerCard(row.sender) then
        NS.Print(L["Better Who could not show %s. It may be turned off."]:format(nameIn(row)))
    end
end

--- See on the Rules tab which rules match the row's message, and why.
function Board.Test(row) NS.RulesTab.TryMessage(row.raw, row.addon) end

--- Open a new rule for lines like this one of an addon's, with the addon and the words filled in. Nothing is saved.
function Board.MakeRule(row)
    NS.Debug("UI", "board: a new rule from row %d", row.id)
    NS.RulesTab.NewFromMessage(row.raw, nil, NS.RuleFrom.Line(row.raw, row.addon), row.addon)
end

--- Mute the row's player, for good or with `brief` for this session.
function Board.Mute(row, brief)
    if not Store.Mute(row.sender, brief) then return end
    NS.Print((brief and L["%s is muted until you log out."] or L["%s is muted."]):format(nameIn(row)))
    draw(true)
end

local function hasTag(row, id)
    for _, tag in ipairs(row.tags) do if tag == id then return true end end
    return false
end

-- Put a tag on a row or take it off. A player's message without one is under Unfiltered; an addon's line would be nowhere, so its last
-- one stays.
local function flipTag(row, id)
    local out = {}
    for _, tag in ipairs(NS.Rules.All("tags")) do
        if hasTag(row, tag.id) ~= (tag.id == id) then out[#out + 1] = tag.id end
    end
    if #out == 0 and row.addon then return NS.Print(L["An ad needs at least one tag."]) end
    Store.SetTags(row.id, out)
    NS.Debug("UI", "board: row %d has %d tags now", row.id, #out)
    draw(true)
end

--- The menu rows that change a row's tags. They hold for this ad and its repeats; no rule changes.
--- The last one makes a tag.
function Board.TagRows(id)
    local out = {}
    for i, tag in ipairs(NS.Rules.All("tags")) do
        local r, g, b = NS.UI.TagColor(tag)
        out[i] = { value = tag.id, label = tag.name, keepOpen = true, color = { r, g, b },
            selected = function()
                local row = Store.Get(id)
                return row ~= nil and hasTag(row, tag.id)
            end,
            onClick = function()
                local row = Store.Get(id)
                if row then flipTag(row, tag.id) end
            end }
    end
    return NS.TagsTab.AddNewRow(out, function(new)
        local row = Store.Get(id)
        if row and not hasTag(row, new) then flipTag(row, new) end
    end)
end

--- The menu rows that mute a row's player.
function Board.MuteRows(row)
    return {
        { value = "session", label = L["For this session"], onClick = function() Board.Mute(row, true) end },
        { value = "always", label = L["Always"], onClick = function() Board.Mute(row) end },
    }
end

--- Everything that can be done with a row, as a menu. An addon's line has no player to whisper, invite or mute.
function Board.MenuRows(row)
    local rows = { { title = true, label = lookOf(row).name } }
    local function add(value, label, fn) rows[#rows + 1] = { value = value, label = label, onClick = fn } end
    local isPlayer = not row.addon
    if isPlayer then
        add("whisper", L["Whisper"], function() Board.Whisper(row) end)
        add("invite", L["Invite"], function() Board.Invite(row) end)
        if Compat.HasPlayerCard() then add("betterwho", L["Better Who"], function() Board.OpenCard(row) end) end
    end
    add("test", L["Test"], function() Board.Test(row) end)
    if row.addon then add("rule", L["Make a rule"], function() Board.MakeRule(row) end) end
    rows[#rows + 1] = { value = "tags", label = L["Change tags"], submenu = Board.TagRows(row.id) }
    if isPlayer then rows[#rows + 1] = { value = "mute", label = L["Mute"], submenu = Board.MuteRows(row) } end
    return rows
end

function Board.OpenMenu(frame, row) NS.ContextMenu(frame, Board.MenuRows(row), { cursor = true }) end

-- ---------------------------------------------------------------------------------------------
-- WHAT THE VIEW IS MADE OF
-- ---------------------------------------------------------------------------------------------

--- Make the links in a frame's text work as they do in chat: a tooltip under the mouse, and a click.
function Board.TakeLinks(frame)
    frame:SetHyperlinksEnabled(true)
    frame:SetScript("OnHyperlinkEnter", function(self, link) NS.Tip.ShowLink(self, link) end)
    frame:SetScript("OnHyperlinkLeave", function(self) NS.Tip.HideLink(self) end)
    frame:SetScript("OnHyperlinkClick", function(_, link, text, button) Compat.ClickChatLink(link, text, button) end)
end

--- A row's two clicks: look at it, and its menu.
function Board.RowClicks(row)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if not self.ad then return end
        Board.Select(self.ad.id)
        if button == "RightButton" then Board.OpenMenu(self, self.ad) end
    end)
end

--- The list with its two lines over it: why it is empty, and how many rows wait for the mouse to leave.
function Board.MakeList(v, host, opts)
    v.listHost = host
    v.list = NS.MakeList(host, opts)
    v.empty = NS.UI.Label(host, "muted", { font = "GameFontHighlight", justify = "CENTER", wrap = true })
    v.empty:SetPoint("LEFT", host, "LEFT", 20, 0)
    v.empty:SetPoint("RIGHT", host, "RIGHT", -20, 0)
    if not v.list then
        v.empty:SetText(L["%s, so the ads cannot be listed."]:format(NS.LIBKA0S_MISSING))
        return
    end
    local line = NS.UI.Button(host, 90, "", function() redraw() end, { primary = true, tip = L["Show them at the top of the list."] })
    line:SetPoint("BOTTOM", host, "BOTTOM", 0, 6)
    line:SetFrameLevel(host:GetFrameLevel() + NS.Constants.LAYERS.LEVEL.CHROME)
    line:Hide()
    v.newLine = line
end

local SINCE = { { 300, L["5 minutes"] }, { 900, L["15 minutes"] }, { 3600, L["1 hour"] }, { 21600, L["6 hours"] } }

--- What the last-seen filter is set to, in words.
function Board.SinceText()
    for _, choice in ipairs(SINCE) do if choice[1] == picked.since then return choice[2] end end
    return L["Any time"]
end

--- What the channel filter is set to, in words.
function Board.ChannelText() return picked.channel and channelName(picked.channel) or L["Any"] end

local function radio(label, value, field, set)
    return { value = tostring(value), label = label, radio = true, selected = function() return picked[field] == value end,
             onClick = function() set(value) end }
end

function Board.SinceRows()
    local rows = { radio(L["Any time"], nil, "since", Board.SetSince) }
    for i, choice in ipairs(SINCE) do rows[i + 1] = radio(choice[2], choice[1], "since", Board.SetSince) end
    return rows
end

--- The channels there are rows from, by name.
function Board.ChannelRows()
    local rows = {}
    for key in pairs(Store.Channels()) do rows[#rows + 1] = radio(channelName(key), key, "channel", Board.SetChannel) end
    table.sort(rows, function(a, b) return a.label < b.label end)
    table.insert(rows, 1, radio(L["Any"], nil, "channel", Board.SetChannel))
    return rows
end

--- Whether a row was not seen for so long that it is dimmed, and how long ago in words.
function Board.AgeOf(row)
    local ago = now - row.last
    return ago > Board.OLD_S, Board.Age(ago)
end

-- ---------------------------------------------------------------------------------------------
-- THE TAB
-- ---------------------------------------------------------------------------------------------

local function keptText()
    local keep = NS.db.global.keep
    if keep == 0 then return L["Kept until you log out"] end
    if keep == DAY then return L["Kept 1 day"] end
    if keep % DAY == 0 then return L["Kept %d days"]:format(keep / DAY) end
    if keep == HOUR then return L["Kept 1 hour"] end
    return L["Kept %d hours"]:format(math.floor(keep / HOUR))
end

local function footer()
    local said = 0
    for _, row in ipairs(items) do said = said + row.count end
    local ads = #items == 1 and L["1 ad"] or L["%d ads"]:format(#items)
    local merged = said == 1 and L["1 message merged"] or L["%d messages merged"]:format(said)
    return ads .. " \194\183 " .. merged, NS.Listen.IsPaused() and L["Hiding is paused"] or keptText()
end

local function paintTab(pane)
    if not view then
        view = Board.VIEW.build(pane)
        view.frame:SetAllPoints(pane)
    end
    fillSearch()
    draw(true)
end

NS.Tabs.Register("board", {
    label = L["Board"], tip = L["The ads, newest first."],
    build = function() end,
    paint = paintTab,
    footer = footer,
})

-- What is picked and listed goes with the world (core/World.lua). What was typed a moment ago belongs to the one before.
NS.World.HoldPage(function(to)
    local was = { picked = picked, items = items, onShow = onShow, counts = counts, waiting = waiting, held = held }
    to = to or { picked = nothingPicked(), items = {}, onShow = {}, counts = noCounts(), waiting = 0, held = false }
    picked, items, onShow, counts, waiting, held = to.picked, to.items, to.onShow, to.counts, to.waiting, to.held
    return was
end)
NS.World.BEFORE_TURN[#NS.World.BEFORE_TURN + 1] = function()
    if view and view.search then NS.Widgets.SearchFlush(view.search) end
end
NS.World.AFTER_TURN[#NS.World.AFTER_TURN + 1] = function()
    if view and view.list then view.list:SetOffset(0) end
end

Board.__ev = NS.NewBusTarget()
if Board.__ev then Board.__ev:RegisterMessage(NS.MSG.ROWS_CHANGED, onRowsChanged) end

NS.STAND_DOWN[#NS.STAND_DOWN + 1] = function()
    if timer then NS.addon:CancelTimer(timer) end
    timer, timerDelay = nil, nil
end
