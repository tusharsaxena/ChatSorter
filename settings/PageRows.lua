local _, NS = ...
-- settings/PageRows.lua — NS.PageRows: the settings of the Chat and Notifications pages (the Floating buttons page's are settings/FloatRows.lua's) and of General's Ads tab,
-- the words that say whose they are, the channels a player names, and the buttons that lead to the window's tabs. The pages
-- are settings/General.lua's and settings/Pages.lua's, which register the rows.
--
-- WHOSE A SETTING IS. A path that starts with `global.` is the whole account's: its tooltip says so first, and Reset all
-- settings leaves it alone. Every other one goes with the profile.
--
-- LOAD-BEARING: after settings/Schema.lua and settings/OptionsSetup.lua, before settings/General.lua.
local PR = {}
NS.PageRows = PR

local L = NS.L
local P, G = NS.defaults.profile, NS.defaults.global
local LIMITS = NS.Learn.LIMITS

--- The tabs that hold rows of this file. The keys are the tabs' names.
PR.ADS      = L["Ads"]
PR.WATCHED  = L["Watched chat"]
PR.NEVER    = L["Never hidden"]
PR.LEARNING = L["Learning"]
PR.GENERAL  = L["General"]

--- What each tab says about whose its settings are.
PR.PROFILE_LINE = L["These settings go with your profile."]
PR.ACCOUNT_LINE = L["These settings are account-wide: every profile shares them."]

local ACCOUNT = L["Account-wide: shared by every profile."]
local HOUR, DAY = 3600, 86400

-- A tooltip in the order options-ui wants: whose it is, what it does, how it starts, what it needs.
local function tip(what, default, needs, account)
    local out = account and (ACCOUNT .. " " .. what) or what
    out = out .. " " .. L["Default: %s."]:format(default)
    return needs and (out .. " " .. L["Needs %s."]:format(needs)) or out
end
PR.Tip = tip

local LINKS = {
    board = { L["Open board"], L["Open the window on the board."] },
    rules = { L["Open rules"], L["Open the window on the Rules tab."] },
    tags  = { L["Open tags"], L["Open the window on the Tags tab."] },
    muted = { L["Open muted players"], L["Open the window on the Muted tab."] },
}

--- A button to one of the window's tabs, for InlineButtonPair.
function PR.Link(key)
    return { text = LINKS[key][1], tooltip = LINKS[key][2], onClick = function() NS.Tabs.Open(key) end }
end

--- The end of General's Ads tab: what is changed in the window itself, and the ways there.
function PR.InTheWindow(ctx)
    local H = NS.Helpers
    H.Section(ctx, L["In the window"])
    H.TextRow(ctx, L["Rules, tags and muted players are changed in the window. They are account-wide: every profile shares them. What chat does with a tag goes with your profile."], { gapBelow = true })
    H.InlineButtonPair(ctx, PR.Link("board"), PR.Link("rules"))
    H.InlineButtonPair(ctx, PR.Link("tags"), PR.Link("muted"))
end

local function onOff(value) return value and L["on"] or L["off"] end

local function switch(row, what, needs)
    row.type = "bool"
    row.desc = tip(what, onOff(row.default), needs, row.path:sub(1, 7) == "global.")
    return row
end
PR.Switch = switch

-- ---------------------------------------------------------------------------------------------
-- TIMES
-- ---------------------------------------------------------------------------------------------

local function timeText(seconds)
    if seconds == 0 then return L["This session only"] end
    if seconds < HOUR then return L["%d minutes"]:format(seconds / 60) end
    if seconds == HOUR then return L["1 hour"] end
    if seconds < DAY then return L["%d hours"]:format(seconds / HOUR) end
    if seconds == DAY then return L["1 day"] end
    return L["%d days"]:format(seconds / DAY)
end

local function times(...)
    local out = {}
    for i, seconds in ipairs({ ... }) do out[i] = { value = seconds, text = timeText(seconds) } end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- GENERAL > ADS
-- ---------------------------------------------------------------------------------------------

local HIDING, KEEPING = L["Hiding"], L["Keeping"]

PR.ads = {
    switch({ path = "paused", page = "general", group = PR.ADS, subgroup = HIDING, default = P.paused,
        label = L["Pause hiding"],
        get = function() return NS.Listen.IsPaused() end,
        set = function(v) NS.Listen.SetPaused(v) end,
        onChange = function() NS.Tabs.PaintFooter() end },
        L["Leaves ads and addon messages in chat. They still go on the board, and muted players stay hidden. The same as /cs pause, and as Keep ads in chat in the first message."]),
    { path = "global.keep", page = "general", group = PR.ADS, subgroup = KEEPING, default = G.keep,
        type = "number", widget = "Dropdown", label = L["Keep ads for"],
        values = times(0, HOUR, 3 * HOUR, 6 * HOUR, 12 * HOUR, DAY, 2 * DAY, 3 * DAY, 7 * DAY),
        desc = tip(L["How long an ad stays on the board after it was last seen. With a shorter time older ads go at once; with This session only no ad is saved when you log out. Learning mode still keeps the phrases it counts, without names. Reset all settings leaves this alone."],
            timeText(G.keep), nil, true),
        onChange = function() NS.World.Live(NS.Store.ApplyKeep, NS.Compat.ServerTime()) end },
}

--- Under each of the two headings, whose the setting is.
PR.adsNotes = {
    [HIDING]  = function(ctx) NS.Helpers.TextRow(ctx, L["Goes with your profile."]) end,
    [KEEPING] = function(ctx) NS.Helpers.TextRow(ctx, L["Account-wide: every profile shares it."]) end,
}

-- ---------------------------------------------------------------------------------------------
-- THE CHAT PAGE
-- ---------------------------------------------------------------------------------------------

PR.rows = {}
local function add(row) PR.rows[#PR.rows + 1] = row end

-- The footers name what is watched, so an open window is drawn anew.
local function onWatch()
    NS.Listen.Sync()
    NS.Window.Render()
end

local function watch(key, subgroup, label, what)
    add(switch({ path = "watch." .. key, page = "chat", group = PR.WATCHED, subgroup = subgroup,
        default = P.watch[key], label = label, onChange = onWatch }, what))
end

local PUBLIC, CLOSE = L["Public chat"], L["Guild, group and system"]
watch("trade", PUBLIC, L["Trade"], L["Sorts what is said in the Trade channel."])
watch("services", PUBLIC, L["Services"], L["Sorts what is said in the trade channel for services."])
watch("lfg", PUBLIC, L["Group finder"], L["Sorts what is said in the game's channel for finding a group."])
watch("general", PUBLIC, L["General"], L["Sorts what is said in the zone's General channel."])
watch("custom", PUBLIC, L["Player channels"],
    L["Sorts what is said in channels players made. One you add by name below goes by its own switch."])
watch("say", PUBLIC, L["Say"], L["Sorts what players near you say."])
watch("yell", PUBLIC, L["Yell"], L["Sorts what players near you yell."])
watch("guild", CLOSE, L["Guild"],
    L["Puts ads from guild chat on the board. They stay in chat too, unless you untick Guild members on the Never hidden tab."])
watch("party", CLOSE, L["Party"],
    L["Puts ads from party chat on the board. They stay in chat too, unless you untick Group members on the Never hidden tab."])
watch("raid", CLOSE, L["Raid"],
    L["Puts ads from raid chat on the board. They stay in chat too, unless you untick Group members on the Never hidden tab."])
watch("system", CLOSE, L["System"], L["Sorts the game's own lines, for rules you write about them."])

add({ path = "watch.channels", page = "chat", group = PR.WATCHED, subgroup = CLOSE, skipRender = true, type = "map", default = {},
    label = L["Channels by name"],
    desc = tip(L["Channels with a switch of their own, whatever Player channels says."], L["none"]),
    get = function() return NS.Listen.Channels() end,
    set = function(v) NS.Listen.SetChannels(type(v) == "table" and v or {}) end,
    onChange = onWatch })

-- The language filter's, which the window's Tags tab draws. The next message is judged by them, and learning looks through what
-- it holds within the minute; an open window is drawn anew.
local function language(row)
    row.page, row.group, row.skipRender = "chat", PR.WATCHED, true
    row.onChange = function() NS.Window.Render() end
    return row
end
for _, key in ipairs(NS.Script.KEYS) do
    local name = NS.Script.NAMES[key]
    add(switch(language({ path = "languages." .. key, default = P.languages[key], label = name }),
        L["Gives messages in %s letters the tag Other languages."]:format(name)))
end
add(language({ path = "languages.share", type = "number", min = 0.1, max = 1, step = 0.05, default = P.languages.share,
    label = L["Share of the letters"],
    desc = tip(L["How many of a message's letters must be in the scripts that are on for it to get the tag Other languages: 0.1 is 10%, 1 is all of them."],
        P.languages.share) }))

add(switch({ path = "chatMenu", page = "chat", group = PR.WATCHED, subgroup = L["Right-click menu"], default = P.chatMenu,
    label = L["Show Filter and Mute in the chat menu"] },
    L["Adds two entries to the menu you get by right-clicking a player's name in chat. Filter starts a rule from the message, and Mute opens the Muted tab with the name filled in. A whisper is never read, so it has no Filter."]))

local function never(key, label, what)
    add(switch({ path = "neverHide." .. key, page = "chat", group = PR.NEVER, default = P.neverHide[key], label = label }, what))
end
never("friend", L["Friends"], L["Keeps what your friends say in chat, Battle.net friends too. Their ads still go on the board."])
never("guild", L["Guild members"], L["Keeps what your guild says in chat. Their ads still go on the board."])
never("group", L["Group members"], L["Keeps what your party or raid says in chat. Their ads still go on the board."])

local ENABLE_LEARNING = L["Enable learning"]
add(switch({ path = "global.learn.on", page = "chat", group = PR.LEARNING, subgroup = L["Suggestions"], default = G.learn.on, label = ENABLE_LEARNING,
    get = function() return NS.Learn.IsOn() end,
    set = function(v) NS.Learn.SetOn(v) end,
    onChange = function() NS.Window.Render() end },
    L["Turn learning on. While it is off, no rules are suggested. Turning it off clears what it had gathered."]))

-- There are never more players than messages: the players give way, whichever was changed.
local function clampPlayers()
    local learn = NS.db.global.learn
    if learn.phrasePlayers > learn.phraseMessages then
        NS.SetByPath("global.learn.phrasePlayers", learn.phraseMessages)
    end
end

local function limit(key, subgroup, label, what, values)
    local range = LIMITS[key]
    local default = values and timeText(G.learn[key]) or G.learn[key]
    add({ path = "global.learn." .. key, page = "chat", group = PR.LEARNING, subgroup = subgroup, default = G.learn[key],
        type = "number", widget = values and "Dropdown" or nil, values = values,
        min = not values and range[1] or nil, max = not values and range[2] or nil, step = not values and 1 or nil,
        label = label, desc = tip(what, default, ENABLE_LEARNING, true),
        disabledIf = function() return not NS.Learn.IsOn() end,
        onChange = key:find("^phrase[MP]") and clampPlayers or nil })
end

local AD, PHRASE = L["The same ad"], L["The same phrase"]
limit("adRepeats", AD, L["Repeats"], L["How often one player must say nearly the same thing before a rule is suggested for it."])
limit("adWithin", AD, L["Repeats within"], L["The time those repeats must fall in."],
    times(600, 1800, HOUR, 3 * HOUR, 6 * HOUR, 12 * HOUR, DAY))
limit("phraseMessages", PHRASE, L["Messages"], L["How many messages must hold the same phrase before a rule is suggested for it."])
limit("phrasePlayers", PHRASE, L["Different players"],
    L["How many different players must say the phrase. Never more than Messages: it follows when you lower that."])
limit("phraseWithin", PHRASE, L["Messages within"], L["The time those messages must fall in."],
    times(HOUR, 6 * HOUR, 12 * HOUR, DAY, 3 * DAY, 7 * DAY))

-- ── channels by name ────────────────────────────────────────────────────────────────────────

local MAX_NAME = 31      -- the most a channel's name can have, on both clients

-- What was typed as the client names the channel, in lower case: "5. Name" and "#Name" are the name. Nil when it is no
-- channel's name, which has no space and starts with no digit.
local function channelName(text)
    local name = tostring(text or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("^/?%d+%.%s*", ""):gsub("^#+", "")
    if name == "" or #name > MAX_NAME or name:find("[%s|]") or name:find("^%d") then return nil end
    return name
end

--- Give a channel a switch of its own, which starts as the opposite of Player channels: that is what one is added for.
--- @return boolean added, string|nil why not
function PR.AddChannel(text)
    local name = channelName(text)
    if not name then return false, L["That is no channel's name."] end
    if NS.Listen.IsGameChannel(name) then return false, L["That is one of the game's channels. Those that are read have a switch of their own above."] end
    local channels = NS.Listen.Channels()
    if channels[name] ~= nil then return false, L["That channel is in the list already."] end
    for _, joined in ipairs(NS.Listen.Joined()) do      -- listed with a box to untick
        if joined == name then return false, L["That channel is in the list already."] end
    end
    channels[name] = not NS.GetSetting("watch.custom")
    return NS.SetByPath("watch.channels", channels) == true
end

--- Turn one of them on or off, or with nil take it off the list.
function PR.SetChannel(name, read)
    local channels = NS.Listen.Channels()
    channels[name] = read
    NS.SetByPath("watch.channels", channels)
end

-- ---------------------------------------------------------------------------------------------
-- THE NOTIFICATIONS PAGE
-- ---------------------------------------------------------------------------------------------

local function syncNotify() NS.Notify.Sync() end

local MARKS, WANTED = L["On the minimap button"], L["When an ad you want comes in"]
local SHOW_WANTED = L["Show things you want"]

local function kind(key, label, what, colorLabel)
    add(switch({ path = "notify." .. key, page = "notifications", group = PR.GENERAL, subgroup = MARKS, startsLine = true,
        default = P.notify[key], label = label, onChange = syncNotify }, what))
    add({ path = "notify." .. key .. "Color", page = "notifications", group = PR.GENERAL, subgroup = MARKS, type = "color",
        hasAlpha = false, default = P.notify[key .. "Color"], label = colorLabel,
        desc = L["The color of its dot and of its lines in the list."] .. " " .. L["Needs %s."]:format(label),
        disabledIf = function() return not NS.Notify.IsOn(key) end, onChange = syncNotify })
end
kind("warning", L["Show warnings"], L["Counts errors that addons print, and rules that were stopped because they took too long."], L["Warning color"])
kind("wanted", SHOW_WANTED, L["Counts ads you asked to be told about on the window's Tags and Rules tabs."], L["Wanted ad color"])
kind("addon", L["Show addon messages"], L["Counts the lines taken out of chat because an addon printed them."], L["Addon message color"])
kind("suggestion", L["Show suggestions"], L["Counts new rules that learning suggests."], L["Suggestion color"])

local function noWanted() return not NS.Notify.IsOn("wanted") end
add(switch({ path = "notify.toast", page = "notifications", group = PR.GENERAL, subgroup = WANTED, default = P.notify.toast,
    label = L["Show a message on the screen"], disabledIf = noWanted, onChange = syncNotify },
    L["Shows the ad in a small box with buttons to whisper the player and to open the board. In combat and in an instance it waits until you are out."],
    SHOW_WANTED))
add(switch({ path = "notify.sound", page = "notifications", group = PR.GENERAL, subgroup = WANTED, default = P.notify.sound,
    label = L["Play a sound"], disabledIf = noWanted, onChange = syncNotify },
    L["Plays the game's whisper sound. In combat and in an instance it stays silent."], SHOW_WANTED))
