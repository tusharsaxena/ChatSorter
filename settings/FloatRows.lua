local _, NS = ...
-- settings/FloatRows.lua — the settings of the Floating buttons page: what the three share, a tab for each of them, and one for
-- the broker. The page is settings/Pages.lua's, the frames modules/Float.lua's and the broker modules/Broker.lua's.
--
-- LOAD-BEARING: after settings/PageRows.lua, whose list the rows join and whose words for a tooltip it uses, and before
-- settings/Pages.lua, which registers them.
local PR = NS.PageRows
local L = NS.L
local Float = NS.Float
local P, B = NS.defaults.profile.float, NS.defaults.profile.broker

local PAGE = "floating"

--- The tabs that belong to one of the three: the tab's name -> the key.
PR.FLOAT_TABS = {}

local function sync() Float.Sync() end

local function add(row)
    row.page, row.onChange = PAGE, row.onChange or sync
    PR.rows[#PR.rows + 1] = row
end

-- A choice from a list: { value, words } each.
local function choices(list)
    local out = {}
    for i, one in ipairs(list) do out[i] = { value = one[1], text = one[2] } end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- WHAT THEY SHARE
-- ---------------------------------------------------------------------------------------------

add(PR.Switch({ path = "float.dots", group = PR.GENERAL, default = P.dots, label = L["Show the alert dots"] },
    L["Shows a small dot with a number on each of them for every kind of notification that has something new. Which kinds there are, and their colors, is set on the Notifications page. A click on a dot opens the list."]))

add(PR.Switch({ path = "float.join", group = PR.GENERAL, default = P.join, label = L["Join the ring and the ticker"],
    disabledIf = function() return not (Float.Config("ring").on and Float.Config("ticker").on) end },
    L["Makes one bar of the two: the latest ad comes out of the ring on two lines, and goes when there is no ad to show. The ring's place, scale, opacity, lock and hiding hold for the bar."],
    L["Show the ring and Show the ticker"]))

add({ path = "float.side", group = PR.GENERAL, type = "string", widget = "Dropdown", default = P.side, label = L["Side of the ticker"],
    values = choices({ { "right", L["right"] }, { "left", L["left"] } }), disabledIf = function() return not Float.IsJoined() end,
    desc = PR.Tip(L["The side of the ring that the ticker comes out of. Where the screen has no room for it there, it takes the other side."],
        L["right"], L["Join the ring and the ticker"]) })

--- The tags that do not count, each id as true.
function PR.SkippedTags()
    local out = {}
    for id, skip in pairs(NS.db.profile.float.skip) do out[id] = skip == true or nil end
    return out
end

add({ path = "float.skip", group = PR.GENERAL, skipRender = true, type = "map", default = {}, label = L["Tags that do not count"],
    desc = PR.Tip(L["Ads that only have these tags are not counted and not shown on the floating buttons or the broker."], L["none"]),
    get = function() return PR.SkippedTags() end,
    set = function(v) NS.db.profile.float.skip = type(v) == "table" and v or {} end,
    onChange = function()
        NS.Fresh.Recount()
        Float.Sync()
        NS.Broker.Paint()
    end })

--- Let a tag count or not.
function PR.SetTagCounts(id, on)
    local skip = PR.SkippedTags()
    skip[id] = not on or nil
    NS.SetByPath("float.skip", skip)
end

-- ---------------------------------------------------------------------------------------------
-- EACH OF THE THREE
-- ---------------------------------------------------------------------------------------------

local LOOK, CONTENT, WHEN = L["Look"], L["What it shows"], L["When it shows"]

-- What the ring decides for a ticker that is joined to it. The ticker's own is kept for when they are apart.
local LED = { scale = true, opacity = true, lock = true, fade = true, hideCombat = true, hideInstance = true }

local ANIM = L["Animation"]
local ANIM_NAMES = { wave = L["wave"], gather = L["wave inward"], orbit = L["light around the rim"], pulse = L["pulse"], bounce = L["bounce"], shake = L["shake"],
    spin = L["spin"], flash = L["flash"], glow = L["glow"], blink = L["blink"], sweep = L["sweep from the left"], back = L["sweep from the right"],
    spread = L["spread from the middle"], rise = L["rise from the bottom"], scan = L["moving light"], none = L["none"] }

-- The rows of one of them. `words`: its name in a sentence and its labels, and with `led` what its tooltips say of the settings the
-- ring decides while they are joined; `own(row)` adds what it alone has.
local function element(key, words, own)
    local c, tab = P[key], Float.NAMES[key]
    PR.FLOAT_TABS[tab] = key
    local function isOff() return not Float.Config(key).on end
    local function isLed() return isOff() or Float.IsJoined() end
    local function addLed(name, row)
        if words.led and LED[name] then row.disabledIf, row.desc = isLed, row.desc .. " " .. words.led end
        add(row)
    end
    local function put(name, subgroup, row)
        row.path, row.group, row.subgroup, row.default = "float." .. key .. "." .. name, tab, subgroup, c[name]
        if name ~= "on" then row.disabledIf = isOff end
        return row
    end
    local function switch(name, subgroup, label, what)
        addLed(name, PR.Switch(put(name, subgroup, { label = label }), what, name ~= "on" and words.show or nil))
    end
    local function percent(name, label, what, low, high)
        addLed(name, put(name, LOOK, { type = "number", label = label, min = low, max = high, step = 0.05, isPercent = true,
            desc = PR.Tip(what, c[name] * 100 .. "%", words.show) }))
    end
    switch("on", LOOK, words.show, words.what)
    percent("scale", words.scale, words.scales, 0.6, 1.6)
    percent("opacity", words.opacity, words.opacities, 0.3, 1)
    own(put, switch, words.show)
    local anims = {}
    for i, anim in ipairs(Float.ANIMS[key]) do anims[i] = { anim, ANIM_NAMES[anim] } end
    -- each change is played once
    local function moves(name, row)
        put(name, ANIM, row)
        if name ~= "anim" then row.disabledIf = function() return isOff() or Float.Config(key).anim == "none" end end
        row.onChange = function()
            sync()
            Float.ShowAnimation(key)
        end
        add(row)
    end
    local needs = L["%s and an animation"]:format(words.show)
    moves("anim", { type = "string", widget = "Dropdown", label = L["Animation for a new ad"], values = choices(anims),
        desc = PR.Tip(words.anims, ANIM_NAMES[c.anim], words.show) })
    moves("animTime", { type = "number", label = L["Animation length (s)"], min = 0.2, max = 3, step = 0.1,
        desc = PR.Tip(L["How long it plays once, in seconds. Shorter is faster."], L["%s seconds"]:format(c.animTime), needs) })
    moves("animCount", { type = "number", label = L["Times it plays"], min = 1, max = 10, step = 1,
        desc = PR.Tip(L["How often it plays in a row for a new ad. The next ad starts it over."], c.animCount, needs) })
    moves("animStrength", { type = "number", label = L["Animation strength"], min = 0.1, max = 1, step = 0.05, isPercent = true,
        desc = PR.Tip(words.strong, c.animStrength * 100 .. "%", needs) })
    switch("lock", WHEN, words.lock, words.locks)
    switch("fade", WHEN, L["Fade when quiet"], L["Makes it fainter when no ad has come in for half a minute. The next ad, or your mouse on it, brings it back."])
    switch("hideCombat", WHEN, L["Hide in combat"], L["Hides it while you are in combat. Shown in combat, it never moves by itself."])
    switch("hideInstance", WHEN, L["Hide in instances"], L["Hides it in dungeons, raids, battlegrounds and arenas."])
end

element("ring", {
    show = L["Show the ring"],
    what = L["Shows a round button whose rim has the colors of the new ads' tags. Click it for the board."],
    scale = L["Ring scale"], scales = L["Scales the ring."],
    opacity = L["Ring opacity"], opacities = L["Opacity of the ring."],
    anims = L["What the ring does when an ad comes in. The waves, the light, the glow and the blink are on its rim in the tag's color, and the others move the picture. Never in combat."],
    strong = L["How bright the rim lights up, or how far the picture moves. A spin is always one whole turn."],
    lock = L["Lock the ring"], locks = L["Stops the ring being dragged."],
}, function(put, switch, needs)
    switch("number", CONTENT, L["Show the number of new ads"], L["Shows how many ads came in since you last opened the board."])
    add(put("peek", CONTENT, { type = "number", widget = "Dropdown", label = L["Latest ads on hover"],
        values = choices({ { 0, L["none"] }, { 3, "3" }, { 5, "5" }, { 10, "10" }, { 15, "15" } }),
        desc = PR.Tip(L["How many of the latest ads are listed while your mouse is on the ring, under the tags that have new ads. With none, no list opens."],
            P.ring.peek, needs) }))
end)

element("ticker", {
    show = L["Show the ticker"],
    what = L["Shows the latest ad. Click it for the board on that ad."],
    scale = L["Ticker scale"], scales = L["Scales the ticker."],
    opacity = L["Ticker opacity"], opacities = L["Opacity of the ticker."],
    anims = L["How the ticker lights up in the tag's color when an ad comes in. Never in combat."],
    strong = L["How bright it lights up."],
    lock = L["Lock the ticker"], locks = L["Stops the ticker being dragged."],
    led = L["Joined to the ring, the ticker goes by the ring's setting."],
}, function(put, switch, needs)
    add(put("width", LOOK, { type = "number", label = L["Ticker width (px)"], min = 180, max = 500, step = 5,
        desc = PR.Tip(L["Width of the ticker, in pixels."], L["%d px"]:format(P.ticker.width), needs) }))
    switch("name", CONTENT, L["Show the player's name"], L["Shows who said it, in front of the ad or, joined to the ring, under it."])
    add(put("hold", CONTENT, { type = "number", widget = "Dropdown", label = L["Keep an ad for"],
        values = choices({ { 3, L["3 seconds"] }, { 5, L["5 seconds"] }, { 0, L["until the next one"] } }),
        desc = PR.Tip(L["How long an ad stays on the ticker when no other comes in."], L["until the next one"], needs) }))
end)

element("stack", {
    show = L["Show the tag stack"],
    what = L["Lists the tags that have new ads, each with how many. Click a tag for the board on it."],
    scale = L["Tag stack scale"], scales = L["Scales the tag stack."],
    opacity = L["Tag stack opacity"], opacities = L["Opacity of the tag stack."],
    anims = L["How a tag's line lights up when an ad of it comes in. Never in combat."],
    strong = L["How bright it lights up."],
    lock = L["Lock the tag stack"], locks = L["Stops the tag stack being dragged."],
}, function(put, _, needs)
    add(put("grow", LOOK, { type = "string", widget = "Dropdown", label = L["Growth direction"],
        values = choices({ { "down", L["down"] }, { "up", L["up"] } }),
        desc = PR.Tip(L["Which way the list of tags grows from its head. The head stays where it is."], L["down"], needs) }))
    add(put("rows", CONTENT, { type = "number", label = L["Maximum tags"], min = 3, max = 6, step = 1,
        desc = PR.Tip(L["The most tags the stack lists."], P.stack.rows, needs) }))
    add(put("order", CONTENT, { type = "string", widget = "Dropdown", label = L["Order of the tags"],
        values = choices({ { "busy", L["busiest first"] }, { "newest", L["newest first"] }, { "tags", L["as on the Tags tab"] } }),
        desc = PR.Tip(L["Which tag comes first."], L["busiest first"], needs) }))
end)

-- ---------------------------------------------------------------------------------------------
-- THE BROKER
-- ---------------------------------------------------------------------------------------------

local Broker = NS.Broker

PR.BROKER = L["Broker"]

local function broker(name, subgroup, row)
    row.path, row.group, row.subgroup, row.default = "broker." .. name, PR.BROKER, subgroup, B[name]
    row.onChange = Broker.Paint
    add(row)
end

local function named(keys, names)
    local list = {}
    for i, key in ipairs(keys) do list[i] = { key, names[key] } end
    return choices(list)
end

local function showsNo(view) return function() return NS.db.profile.broker.view ~= view end end
local TITLE, ALERTS, LIST = L["Title"], L["Alerts in the title"], L["List"]

broker("view", TITLE, { type = "string", widget = "Dropdown", label = L["The title shows"], values = named(Broker.VIEWS, Broker.VIEW_NAMES),
    desc = PR.Tip(L["How many ads are new, the latest ad, or the tags that have new ads. Shift-click the broker for the next one."],
        Broker.VIEW_NAMES[B.view]) })
broker("letters", TITLE, { type = "number", label = L["Letters of the ad"], min = 20, max = 80, step = 5, disabledIf = showsNo("latest"),
    desc = PR.Tip(L["How much of the latest ad the title has."], B.letters, L["Latest ad as the title"]) })
broker("name", TITLE, PR.Switch({ path = "broker.name", default = B.name, label = L["Player's name"], disabledIf = showsNo("latest") },
    L["Shows who said it, in front of the ad."], L["Latest ad as the title"]))
broker("tags", TITLE, { type = "number", label = L["Tags in the title"], min = 1, max = 6, step = 1, disabledIf = showsNo("tags"),
    desc = PR.Tip(L["The most tags the title has."], B.tags, L["New ads by tag as the title"]) })
for _, kind in ipairs(NS.Notify.KINDS) do
    local path = "broker.alerts." .. kind
    add(PR.Switch({ path = path, group = PR.BROKER, subgroup = ALERTS, default = B.alerts[kind], label = NS.Notify.NAMES[kind], onChange = Broker.Paint,
        disabledIf = function() return not NS.Notify.IsOn(kind) end },
        L["Adds how many of them are new after what the title shows, in their color."], L["the same kind on the Notifications page"]))
end
broker("list", LIST, { type = "string", widget = "Dropdown", label = L["The list shows"], values = named(Broker.LISTS, Broker.LIST_NAMES),
    desc = PR.Tip(L["What is listed while your mouse is on the broker: the tags that have new ads, the latest ads, or both."],
        Broker.LIST_NAMES[B.list]) })
broker("ads", LIST, { type = "number", widget = "Dropdown", label = L["Ads in the list"],
    values = choices({ { 3, "3" }, { 5, "5" }, { 10, "10" }, { 15, "15" } }),
    disabledIf = function() return NS.db.profile.broker.list == "tags" end,
    desc = PR.Tip(L["How many of the latest ads are listed."], B.ads, L["a list with ads"]) })
broker("width", LIST, { type = "number", label = L["Width of the list"], min = 300, max = 620, step = 10,
    desc = PR.Tip(L["Width of the list, in pixels. A wider one has more of each ad."], L["%d px"]:format(B.width)) })
broker("order", LIST, { type = "string", widget = "Dropdown", label = L["Order of the tags"], values = named(Broker.ORDERS, Broker.ORDER_NAMES),
    desc = PR.Tip(L["Which tag comes first, in the list and in the title."], Broker.ORDER_NAMES[B.order]) })
