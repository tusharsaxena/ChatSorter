-- tests/perf.lua — offline perf scenarios (performance-§9) and the frame-budget checks
-- (performance-§13). OUTSIDE the green gate: timings are for orientation within one run, never
-- across machines. Run: lua tests/perf.lua [--out path.json] [--label text] (either client profile).

local Loader     = dofile("tests/_kit/loader.lua")
local PB         = dofile("tests/_kit/perf_budget.lua")
local buildMocks = dofile("tests/wow_mock.lua")
Loader.addonName = "ChatSorter"

local opts = { out = nil, label = "offline" }
do
    local i = 1
    while arg and arg[i] do
        if arg[i] == "--out" then opts.out = arg[i + 1]; i = i + 2
        elseif arg[i] == "--label" then opts.label = arg[i + 1] or opts.label; i = i + 2
        else
            io.stderr:write("usage: lua tests/perf.lua [--out path] [--label text]\n")
            os.exit(2)
        end
    end
end

local mocks, NS = buildMocks(), {}
Loader.loadAll(Loader.libKa0sFiles(), NS, mocks)
Loader.loadAll(Loader.tocFiles("ChatSorter.toc"), NS, mocks)
local chatFilter      -- the listener's, as the client would call it for every chat window
mocks.ChatFrameUtil = { AddMessageEventFilter = function(_, fn) chatFilter = fn end, RemoveMessageEventFilter = function() end }
NS.addon:OnInitialize()
NS.db.profile.skin.pickerSeen = true
NS.addon:OnEnable()
NS.Float.Sync()      -- the frame after the login, which is floatFirstBuild below
-- the quiet moment some seconds after the login has come: the rules' index is built (modules/Listen.lua)
local idle = mocks.LibStub("LibKa0s-Stepper-1.0")
idle.__idleFrame:__fire("OnEvent", "PLAYER_ENTERING_WORLD")
while #idle.__idle.order > 0 do idle.__onIdleTimer() end

-- THE FRAME BUDGETS (performance-§13): what can take a frame here is the window's first opening, a reopening,
-- a repaint, a settings change on the open window, test mode's start and end and the diagnostics report.
-- CEILINGS: the figures measured when the scenarios were added (2026-12-30, the larger of the two client
-- profiles) plus about 2%, bytes rounded up to the next 100 and API calls up. The window's own rows were measured
-- again when the board went into it (CS-BOARD): it opens with a table, a pane and two lists, and every repaint reads
-- the rows. Its first opening grew again with the Rules tab (CS-EDIT), by that tab's button, its empty page and the board's
-- Test button; the tab itself is built when it is opened, which is a row of its own. The Tags and the Muted tab
-- added their buttons and empty pages (CS-TABS). The Rules tab's first opening grew by the Alert button (CS-NOTIFY). The side
-- of an ad (CS-SIDE) added a line to the pane, three buttons to the rule editor and a word to each suggestion, and test mode
-- files five more ads, so that every side is there. CS-RULES2 made the Rules tab lighter, so its two rows came down, and gave
-- test mode two rules to show there. The first opening moved with it: on Forever it was over since CS-BOARD2. CS-BOARD2 put a switch of three buttons, a column and the All line on
-- the board, which the first opening pays for, and has a query count what each tag would list. The rules from the chat log (CS-LOGS-FOREVER) are about
-- twice as many, with longer lists, which building the index, copying the rules for test mode and opening the Rules tab pay for in
-- memory; the time of each stayed within a third of its frame. Nine rules more, most for services that open with
-- "wts" (CS-VFY-M6F), moved the first two of these again on Forever. CS-PERF
-- measured every row again and brought down the ones that had room left over. The floating ring and ticker (CS-FLOAT) are on as they
-- come, so test mode's start and end draw them, with their size in the screen's pixels, and a notification's dot goes on each of the two; the
-- diagnostics report has a section on them. The review of 2026-12-31 (CS-REVIEW) moved four rows: a row that goes for a new one is told of now, and the
-- simulator, the settings pages, the Muted tab's opening and the fold have rows of their own. The floating buttons are built in the
-- frame after the login since CSR-FIX CS-B03, which has a row. CS-B12 times the window's opening, a tab and the fold for the debug
-- console, a table and three reads of the clock and the heap each time, which moved windowReopen, windowFold, mutedTabOpen and, by its
-- new section, reportDiagnostics. CS-B02 moved four when the fixes of that day were joined: tagsTabOpen and tagsTabDraw2000 for the save box a tag's
-- name has since CSB-02, with its edge, button and mark, and shareApply200 and floatFirstBuild for the larger set of shipped rules (G-001), which the one
-- builds into the index and the other is the first to read. CSR-VFY wrote those of them that were patterns in words, which name whole lists, and added two rules, a list and
-- words of talk: testModeToggle, rulesRebuild200, chatMenuFilter200, shareApply200 and floatFirstBuild. Its second
-- round made a phrase one table for all rules that have it, and brought six rows down: testModeToggle, rulesRebuild200, rulesTabOpen, chatMenuOpen,
-- chatMenuFilter200 and shareApply200. rulesTabOpen asks the client for a little more, since the rule it opens leaves out one list more.
-- The merge with the languages, the joined bar, the broker and the addon rules adds what those rows had grown by there: the Tags tab opens with a
-- third button for its Languages view (CS-L3), which is itself made when it is first looked at, and lists one more tag (CS-L2). So does the
-- Floating buttons page, which has a box for each tag (CS-VFY-L), and that page's two rows and the Tags tab's draw grew by the two tags for what
-- addons print (CS-R1). That page also has a fifth tab for the broker, whose title is written with every draw of the floating buttons (CS-K1). The
-- Rules tab's first opening grew by *Look at* and the strip of addons (CS-R2).
-- CS-T1 gave the page's tabs their new settings: an animation for each button, the growth direction, the ticker's side, and on the broker's the name, a
-- switch for each kind of alert, the width and the order. settingsFloatTabs draws them. CS-T2 gave each button's tab three sliders more, for the length, the
-- times and the strength of its animation, and floatBurst40 starts those itself where the client did (modules/Motion.lua); what is left in floatMotionTick is
-- the double's own record of each point that is set. The names of test mode's people are in the color of their class, which is one call more for
-- testModeToggle: a name is colored only when the label had another color.
-- A figure that has to grow moves its row in the same commit, and the commit says why.
local api = PB.countCalls(mocks)
local B = PB.new{ counters = { api = api.count } }
B:frame("windowFirstOpen", function() NS.Window.Show() end, { iters = 1, ceilings = { bytes = 1181800, api = 353 } })
B:transition("windowReopen", function() NS.Window.Hide() NS.Window.Show() end, { iters = 50, ceilings = { bytes = 4800, api = 5 } })
B:frame("windowRender", function() NS.Window.Render() end, { iters = 200, ceilings = { bytes = 3100, api = 2 } })
B:frame("windowApplySettings", function() NS.Window.ApplySettings() end, { iters = 100, ceilings = { bytes = 4000, api = 2 } })
NS.Window.Hide()
-- Turning it on fills a board of its own with made-up ads (modules/Demo.lua), on a copy of the player's rules.
B:transition("testModeToggle", function() NS.ToggleTestMode() end, { iters = 50, ceilings = { bytes = 982300, api = 140 } })
B:frame("reportDiagnostics", function() NS.DebugLog:BuildDiagnostics() end, { iters = 20, ceilings = { bytes = 89900, api = 6 } })
if NS.IsTestMode() then NS.ToggleTestMode() end
-- The simulator's panel opened and closed, and the settings pages with rows of their own: Chat with its channels by name, and
-- Floating buttons with a box for each tag. Each page's first opening, then a click on each of its tabs.
B:transition("simToggle", function() NS.ToggleSim() end, { iters = 20, ceilings = { bytes = 658300, api = 173 } })
if NS.IsSimMode() then NS.ToggleSim() end
mocks.GetChannelList = function() return 5, "Sampleroom", false, 6, "Mockroom", false end
local function openPage(key)
    local page = NS.Helpers.__panelFor(key)
    page.panel:Show()
    page.panel:__fire("OnShow")
    return page
end
local function clickTabs(page)
    local n = #page.__tabLayout.buttons
    return function()
        page.clicked = (page.clicked or 0) % n + 1
        page.__tabLayout.buttons[page.clicked]:__fire("OnClick")
    end, n
end
B:frame("settingsChatOpen", function() openPage("chat") end, { iters = 1, ceilings = { bytes = 611400, api = 9 } })
local clickChat, chatTabs = clickTabs(openPage("chat"))
B:transition("settingsChatTabs", clickChat, { iters = 4 * chatTabs, ceilings = { bytes = 500800, api = 2 } })
B:frame("settingsFloatOpen", function() openPage("floating") end, { iters = 1, ceilings = { bytes = 514800, api = 8 } })
local clickFloat, floatTabs = clickTabs(openPage("floating"))
B:transition("settingsFloatTabs", clickFloat, { iters = 4 * floatTabs, ceilings = { bytes = 515900, api = 2 } })
assert(chatTabs > 1 and floatTabs > 1, "the settings rows do not change a tab")
-- 200 rules on: the player's own beside the shipped ones, half of them starting with the words most ads share.
-- After any change to a rule, the first message pays for building the index again.
local lastRule
for i = #NS.Rules.All("rules") + 1, 200 do
    lastRule = NS.Rules.Save("rules", { name = "Sample " .. i, tags = { "goods" }, cond = NS.RuleText.Parse(
        (i % 2 == 0 and "{selling} / {buying} + " or "") .. ('sample%d / "mock %d" / other%d -{class}'):format(i, i, i)) })
end
local lastCopy = NS.Rules.Copy("rules", lastRule)
local quiet = NS.Clean.Text("anyone else see the big sample fish near the bank today, it was there for an hour")
B:frame("rulesRebuild200", function()
    NS.Rules.Save("rules", lastCopy)
    NS.Rules.Match(quiet)
end, { iters = 20, ceilings = { bytes = 2471700, api = 0 } })
-- A full board, and a search of it.
local clock = 1000000
NS.Judge.SetSeam({ watched = function() return true end, known = function() end, now = function() clock = clock + 1 return clock end })
local nextLine = 0
local function say(sender, raw)
    nextLine = nextLine + 1
    return NS.Judge.Message({ lineID = nextLine, channel = "trade", sender = sender, raw = raw, kind = "chat" })
end
for i = 1, NS.Store.MAX_ROWS do say("Mock" .. i, "wts sample gem number " .. i .. " and other things for you") end
B:frame("boardQuery2000", function() NS.Store.Query({ search = "number 19", tag = "goods" }) end,
    { iters = 20, ceilings = { bytes = 4000, api = 0 } })
B:frame("boardPrune2000", function() NS.Store.Prune(clock) end, { iters = 20, ceilings = { bytes = 100, api = 0 } })
-- The board drawn anew with all of them, which is what a burst of messages costs once: every row read, put in order by
-- price and counted, and a screen of rows painted. Then a scroll of it.
NS.Window.Show()
local adList, turn = NS.Board.CurrentView().list, 0
adList.frame:__setGeom(700, 450)
adList:Resize()
NS.Board.SortBy("price")
B:frame("boardDraw2000", function() NS.Board.Refresh() end, { iters = 20, ceilings = { bytes = 53700, api = 2 } })
local function scroll(list)
    turn = turn + 1
    list:SetOffset(turn % 2 * 40 + 20)
end
B:frame("boardScroll", function() scroll(adList) end, { iters = 100, ceilings = { bytes = 17900, api = 0 } })
assert(adList:Stats().built == 18, "boardScroll does not draw the rows it is there for")
-- The Rules tab with 200 rules: its first opening, a letter typed in a rule, which is judged, tried on the message below and
-- drawn at once, and a scroll of the list. Then all the player's rules as a string, and what it would change.
B:frame("rulesTabOpen", function() NS.Tabs.Select("rules") end, { iters = 1, ceilings = { bytes = 1726700, api = 637 } })
NS.RulesTab.TryMessage("anyone else see the big sample fish near the bank today, it was there for an hour")
local ruleList, typed = NS.Window.Frame().panes.rules.list, 0
ruleList.frame:__setGeom(230, 450)
ruleList:Resize()
B:frame("rulesTabType200", function()
    typed = typed + 1
    NS.RulesTab.Do(function(d)
        NS.Draft.SetView(d, "text")
        NS.Draft.Type(d, "{selling} / sample" .. typed % 10)
        return true
    end)
end, { iters = 20, ceilings = { bytes = 76000, api = 5 } })
for _ = 1, 2 do scroll(ruleList) end      -- each rule is checked once after a change
B:frame("rulesTabScroll", function() scroll(ruleList) end, { iters = 100, ceilings = { bytes = 5800, api = 0 } })
assert(ruleList:Stats().built > 8, "rulesTabScroll does not draw the rows it is there for")
NS.RulesTab.Undo()
-- The menu on a player's name in chat (CS-CONTEXT), when all the lines that are remembered had a speaker of their own, since
-- none of their names may become a condition: its opening, where Filter shows only when a rule can be made, and Filter pressed,
-- which makes a rule and opens it with the message below, tried on 200 rules. A rule is thrown away again, so that each is new.
local heardLast, pressFilter = 900000, nil
local function hearFrom(sender, text)
    heardLast = heardLast + 1
    chatFilter(nil, "CHAT_MSG_CHANNEL", text, sender, "", "2. Trade - Sampletown", "", "", 2, 2, "Trade - Sampletown", 0, heardLast,
        "Player-1-0000000A", 0, false)
end
local surname = NS.Compat.IsForever() and " Sampler" or "-Samplerealm"
for i = 1, 512 do
    hearFrom("Mock" .. string.char(97 + i % 26, 97 + math.floor(i / 26)) .. surname, "wts [Silver Moon Bracelet] x4 and other things from every city, 5g each, whisper me")
end
local menuRoot = { CreateDivider = function() end, CreateTitle = function() end,
    CreateButton = function(_, text, press) if text == NS.L["Filter"] then pressFilter = press end end }
local menuContext = { chatTarget = "Mockab" .. surname, chatType = "CHANNEL", lineID = tostring(heardLast) }
B:frame("chatMenuOpen", function() NS.ChatMenu.OnMenu(nil, menuRoot, menuContext) end, { iters = 20, ceilings = { bytes = 410200, api = 0 } })
assert(pressFilter, "chatMenuOpen has no Filter")
B:transition("chatMenuFilter200", function()
    pressFilter()
    NS.RulesTab.Undo()
end, { iters = 20, ceilings = { bytes = 705500, api = 33 } })
-- The suggestions page with as many as there may be, one of them written about at length: its first opening and one draw.
local tenFound, realFound = {}, NS.Learn.Suggestions
for i = 1, NS.Learn.MAX_OPEN do
    local group = { ("silver moon bracelet%d"):format(i), ("silver mooon bracelet%d"):format(i) }
    local said = ("wts silver moon bracelet%d and other things from every city, whisper me "):format(i)
    tenFound[i] = { id = "s" .. i, name = "Sample " .. i, cond = { any = { group, { "sample" .. i } }, none = {} }, newTag = "Sample " .. i,
        caught = 20 + i, players = i, alsoCatches = i % 3, examples = { said, said, said } }
end
NS.Learn.Suggestions = function() return tenFound end
B:frame("suggestOpen10", function() NS.RulesTab.SetPage("suggest") end, { iters = 1, ceilings = { bytes = 2155800, api = 872 } })
B:frame("suggestDraw10", function() NS.RulesTab.Repaint() end, { iters = 20, ceilings = { bytes = 101800, api = 0 } })
assert(NS.RulesTab.Page("suggest").cards[10]:IsShown(), "suggestDraw10 does not draw the cards it is there for")
NS.Learn.Suggestions = realFound
NS.RulesTab.SetPage("suggest")
local shared
B:frame("shareExport200", function() shared = NS.Share.Export(true) end, { iters = 5, ceilings = { bytes = 1402600, api = 0 } })
B:frame("shareImport200", function() NS.Share.Plan(NS.Share.Read(shared), true) end, { iters = 5, ceilings = { bytes = 1835500, api = 0 } })
-- What taking such a string over comes to: 200 rules saved as one change, and the index built after it.
B:frame("shareApply200", function()
    NS.Rules.Together(function(all)
        for _, rule in ipairs(NS.Rules.All("rules")) do all.Save("rules", NS.Rules.Copy("rules", rule.id)) end
    end)
    NS.Rules.Match(quiet)
end, { iters = 5, ceilings = { bytes = 3109800, api = 0 } })
-- The Tags tab over the full board: its first opening, the draw it does every two seconds for its numbers, and that draw with
-- a tag moved. Then the Muted tab with 200 players on it.
B:frame("tagsTabOpen", function() NS.Tabs.Select("tags") end, { iters = 1, ceilings = { bytes = 588200, api = 184 } })
local tagList = NS.Window.Frame().panes.tags.tags
tagList.frame:__setGeom(640, 450)
tagList:Resize()
B:frame("tagsTabDraw2000", function() NS.TagsTab.Repaint() end, { iters = 20, ceilings = { bytes = 16800, api = 0 } })
B:frame("tagsTabMove2000", function()
    turn = turn + 1
    NS.Rules.Move("junk", turn % 2 * 2 - 1)
    NS.TagsTab.Repaint()
end, { iters = 20, ceilings = { bytes = 175800, api = 17 } })
assert(tagList:Stats().built > 8, "tagsTabDraw2000 does not draw the rows it is there for")
for i = 1, 200 do NS.Store.Mute("Mocknoise" .. i) end
B:frame("mutedTabOpen", function() NS.Tabs.Select("muted") end, { iters = 1, ceilings = { bytes = 275500, api = 72 } })
local muteList = NS.Window.Frame().panes.muted.list
muteList.frame:__setGeom(640, 450)
muteList:Resize()
B:frame("mutedTabDraw200", function() NS.MutedTab.Repaint() end, { iters = 20, ceilings = { bytes = 51100, api = 0 } })
for i = 1, 200 do NS.Store.Unmute("Mocknoise" .. i) end
B:transition("windowFold", function() NS.Window.ToggleFold() end, { iters = 50, ceilings = { bytes = 24700, api = 6 } })
NS.Window.Hide()
-- The notification list with as many of three kinds as are held: its first opening, and what one more costs while it is open.
for i, row in ipairs(NS.Store.Query()) do
    if i > NS.Notify.MOST then break end
    NS.Notify.Raise("wanted", { row = row.id, tag = row.tags[1] })
    NS.Notify.Raise("warning", { row = row.id })
    NS.Notify.Raise("addon", { key = "Mock" .. i, addon = "Mock" .. i, n = i })
end
B:frame("notifyOpen150", function() NS.NotifyList.Show() end, { iters = 1, ceilings = { bytes = 350400, api = 190 } })
B:frame("notifyDraw150", function()
    NS.Notify.Raise("addon", { key = "Mock1", addon = "Mock1", n = 1 })
    NS.Notify.Sync()
end, { iters = 20, ceilings = { bytes = 12400, api = 20 } })
assert(#NS.NotifyList.Lines() == 15, "notifyDraw150 does not draw the lines it is there for")
NS.NotifyList.Hide()
NS.Notify.Clear()
-- The floating ring, ticker and tag stack: all three on the screen, and forty ads at once, which is one draw, the broker's title with it.
NS.SetByPath("float.stack.on", true)
local prune = NS.Store.Prune
NS.Store.Prune = function() end      -- the timers run too, and by the machine's clock every ad here is old
for _ = 1, 40 do mocks.__fireTimers() end      -- the library's fonts, which load in steps after the login, are done
local burst = {}
for i, row in ipairs(NS.Store.Query()) do
    if i > 40 then break end
    burst[i] = row.id
end
-- Long animations, for floatMotionTick below: one frame of them, which must leave nothing behind.
for _, key in ipairs(NS.Float.KEYS) do NS.Float.Config(key).animCount, NS.Float.Config(key).animTime = 10, 1000 end
B:frame("floatBurst40", function()
    for i = 1, #burst do NS.bus:SendMessage(NS.MSG.ROWS_CHANGED, burst[i], true) end
    mocks.__fireTimers()
end, { iters = 20, ceilings = { bytes = 11100, api = 17 } })
assert(NS.Fresh.Count() >= 40 and NS.Float.Frame("stack").lines[1]:IsShown(), "floatBurst40 does not draw what it is there for")
B:frame("floatMotionTick", function() NS.Motion.Tick(0.016) end, { iters = 200, ceilings = { bytes = 300, api = 2 } })
assert(NS.Motion.Playing(NS.Float.Frame("ring").waveRing), "floatMotionTick has nothing to move")
NS.Store.Prune = prune
NS.SetByPath("float.stack.on", false)
NS.Fresh.Seen()
local budgetsOver = B:finish(true)
print("")

-- An addon of its own in client `m`, logged in. `before(ns)` runs between the two callbacks.
local function login(m, before)
    local ns = {}
    _G.ChatSorterDB, _G.ChatSorterPerfDB = nil, nil
    Loader.loadAll(Loader.libKa0sFiles(), ns, m)
    Loader.loadAll(Loader.tocFiles("ChatSorter.toc"), ns, m)
    ns.addon:OnInitialize()
    ns.db.profile.skin.pickerSeen = true
    if before then before(ns) end
    ns.addon:OnEnable()
    return ns
end

-- What the frame after the login does (modules/Float.lua): the ring, the ticker and the tag stack built and drawn. The login's own
-- frame, a loading screen's and the end of combat's do none of it.
local fm = buildMocks()
local fNS = login(fm, function(ns) ns.db.profile.float.stack.on, ns.db.profile.float.join = true, false end)      -- joined, the ticker waits for an ad
-- Measured again when both clients had more shipped rules (the chat log runs of 2026-12-31 and 2027-01-01), which this frame, the index
-- (rulesRebuild200) and taking a string over (shareApply200) pay for in memory.
assert(fNS.Float.Frame("ring") == nil, "the login's own frame builds the floating buttons")
local FB = PB.new{ counters = { api = PB.countCalls(fm).count } }
FB:frame("floatFirstBuild", function() fNS.Float.Sync() end, { iters = 1, ceilings = { bytes = 450500, api = 122 } })
for _, key in ipairs(fNS.Float.KEYS) do assert(fNS.Float.IsShown(key), "floatFirstBuild does not build the " .. key) end
budgetsOver = budgetsOver + FB:finish(true)

-- api/iter: calls of the client's global functions (and C_* members) per iteration, through the
-- budget checks' own counter (PB.countCalls, still wrapping the mock). Frame methods are not counted.
local function measure(name, iters, fn, steady)
    collectgarbage("collect")
    if steady then collectgarbage("stop") end      -- the collector's pace is not in the bytes
    local kb0, t0, c0 = collectgarbage("count"), os.clock(), api.count()
    for _ = 1, iters do fn() end
    local ms = (os.clock() - t0) * 1000 / iters
    local bytes = math.max(0, (collectgarbage("count") - kb0) * 1024 / iters)
    if steady then collectgarbage("restart") end
    return { name = name, iters = iters, ms = ms, api = (api.count() - c0) / iters, bytes = bytes }
end

NS.Window.Show()
local cleaned = NS.Clean.Text("")
local LINE = "{rt4}WTSSummon|cffa335ee|Hitem:1::::::::60:::::|h[Sample Sword]|h|r Tanaris/Gadgetzan ★ 1,500g, whisper INV!"
local ORDINARY = NS.Regex.Compile("\\b(wts|wtb|selling)\\b.*\\b(port|portal)s?\\b")
-- JUDGING, held to its own budget (spec §4): at 200 rules, 0.2 ms for a typical message and 1 ms for the worst: a line
-- of 255 characters from a new sender, with the board full. Times the kit's machine factor, as every budget here.
local MANY = ("wts sample gems and herbs from every city, fresh today, 1.5k each, whisper me: "):rep(4):sub(1, 240)
local MIX = {}      -- lines of one sender that share a little and are never repeats
for i = 1, 200 do MIX[i] = (("wts herb%d gem%d city%d "):rep(12)):gsub("%%d", function() MIX.n = (MIX.n or 0) + 1 return MIX.n end) end
local function judged(name, iters, limit, fn)
    local row = measure(name, iters, fn)
    row.limit = limit * PB.FACTOR
    return row
end
-- Held to what it allocates and how often it calls the client, which are the same on every machine. Its time is printed alone.
local function counted(name, iters, ceilings, fn)
    local row = measure(name, iters, fn, true)
    row.ceilings = ceilings
    return row
end
local RUNAWAY, REPEATED = NS.Regex.Compile("(a+)+b"), ("a"):rep(40)
local rows = {
    -- A settings read through the seam, the shape the lock and the drag take.
    measure("settingsRead", 10000, function() return NS.GetSetting("locked") end),
    -- One repaint of the open window.
    measure("windowRender", 2000, function() NS.Window.Render() end),
    -- One chat line cleaned, filling the same table again as the judge will.
    measure("cleanMessage", 10000, function() NS.Clean.Text(LINE, cleaned) end),
    -- One message against 200 rules: one no rule matches, and one that opens like half of them and matches two.
    measure("rulesNoMatch200", 10000, function() NS.Rules.Match(quiet) end),
    measure("rulesMatch200", 10000, function() NS.Rules.Match(cleaned) end),
    -- One message judged with 200 rules on and the board full: nothing matches, a repeat, the
    -- worst, and a sender with many long ads that are all different.
    judged("judge_200_rules", 5000, 0.2, function() say("Mock7", "anyone else see the big sample fish near the bank today") end),
    judged("judge_200_repeat", 5000, 0.2, function() say("Mock7", LINE) end),
    judged("judge_200_worst", 500, 1, function() say("Mocknew" .. nextLine, MANY .. nextLine) end),
    judged("judge_200_one_sender", 200, 1, function() say("Mockbusy", MIX[nextLine % #MIX + 1]) end),
    -- The same line all the way from the client: the event, then the filter for each of three chat windows.
    judged("chat_line_3_windows", 5000, 0.2, function()
        nextLine = nextLine + 1
        for i = 1, 4 do
            chatFilter(nil, "CHAT_MSG_CHANNEL", "anyone else see the big sample fish near the bank today", "Mock7", "",
                "2. Trade - Sampletown", "", "", 2, 2, "Trade - Sampletown", 0, nextLine, "Player-1-0000000" .. i, 0, false)
        end
    end),
    -- One pattern looking through that line for nothing, and one that runs into the step limit.
    measure("regexNoMatch", 10000, function() NS.Regex.Find(ORDINARY, cleaned.text) end),
    measure("regexStepLimit", 200, function() NS.Regex.Find(RUNAWAY, REPEATED) end),
}

-- The same with the player's rules as patterns: a short line and a full one that none matches, one that opens like all
-- of them, and patterns that need nothing the line does not have, where the steps for one message are the limit.
local function patterns(form)
    for i, rule in ipairs(NS.Rules.All("rules")) do
        if not rule.shipped then
            NS.Rules.Save("rules", { id = rule.id, name = rule.name, tags = rule.tags, cond = { regex = form:format(i) } })
        end
    end
    local t0 = os.clock()
    NS.Rules.Match(quiet)
    return (os.clock() - t0) * 1000
end
local FULL = (("wts herbs 12 and gems 34 from the city "):rep(7)):sub(1, 255)
local rebuildMs = patterns("\\b(wts|selling)\\b.*\\bsample%d\\b")
rows[#rows + 1] = judged("judge_200_regex", 5000, 0.2, function() say("Mock7", "anyone else see the big sample fish near the bank today") end)
rows[#rows + 1] = judged("judge_200_regex_ad", 5000, 0.2, function() say("Mock7", "wts sample gems, whisper me") end)
rows[#rows + 1] = judged("judge_200_regex_full", 500, 1, function() say("Mocknew" .. nextLine, MANY .. nextLine) end)
patterns("\\b(wts|selling)\\b.*\\b\\d+[a-z]{%d}\\b.*\\d{9}")
rows[#rows + 1] = judged("judge_200_regex_worst", 500, 1, function() say("Mocknew" .. nextLine, FULL) end)
assert(NS.Rules.Crowded() > 0, "judge_200_regex_worst does not reach the limit it is there for")

-- LEARNING, held to its own budget: 0.1 ms to count a message, with as many messages and phrases held as there may be. The
-- traffic is a busy channel's: 60 different ads of 37 players, a third of the lines ordinary talk, all with new words. The longest line
-- there may be, from a new sender each time, takes about that long by itself, so a busy machine alone put it over (CS-B08): it is held to its
-- counts, 5706.5 bytes and one call on both clients, plus about 2% for the bytes.
local words = {}
for i = 1, 3000 do words[i] = ("%s%s%s"):format(string.char(97 + i % 26, 97 + math.floor(i / 26) % 26), string.char(97 + math.floor(i / 676)), i % 3 == 0 and "er" or "o") end
local dice = 1
local function pick(n) dice = dice * 16807 % 2147483647 return words[dice % n + 1] end
local learnMsg = { kind = "chat", channel = "trade" }
local function learnOne(i)
    local who = i % 37
    learnMsg.sender, learnMsg.guid = "Mock" .. who, "Player-1-" .. who
    if i % 3 == 0 then
        learnMsg.raw = ("anyone seen %s %s near the %s it was %s yesterday"):format(pick(3000), pick(3000), pick(3000), pick(3000))
    else
        local ad = i % 60
        learnMsg.raw = ("LF [%s %s] %s, %s %s %dg each, whisper me"):format(words[ad + 1], words[ad + 90], words[ad + 200],
            pick(100), pick(100), i % 50 + 1)
    end
    NS.Learn.See(learnMsg, NS.Clean.Text(learnMsg.raw, cleaned))
end
NS.Learn.Clear()
for i = 1, 20000 do learnOne(i) end
local status = NS.Learn.Status()
assert(#NS.Rules.Match(NS.Clean.Text(learnMsg.raw)) == 0, "learn_busy_channel has ads a rule matches")
assert(status.held == NS.Learn.MAX_HELD and status.phrases == NS.Learn.MAX_PHRASES, ("learn_busy_channel is not full: %d %d"):format(status.held, status.phrases))
local seen = 20000
rows[#rows + 1] = counted("learn_busy_longest", 500, { bytes = 5900, api = 1 }, function()
    seen = seen + 1
    learnMsg.sender, learnMsg.guid, learnMsg.raw = "Mocknew" .. seen, "Player-1-" .. seen, MANY .. seen
    NS.Learn.See(learnMsg, NS.Clean.Text(learnMsg.raw, cleaned))
end)
rows[#rows + 1] = judged("learn_busy_channel", 5000, 0.1, function() seen = seen + 1 learnOne(seen) end)
-- A whole search over that, in the steps it takes in the game. One step may run a little past its time, to the next
-- place it can stop; the longest is held to the kit's budget for a step.
mocks.debugprofilestop = function() return os.clock() * 1000 end
local SB = PB.new{}
SB:stepped("learn_search_step", function() return NS.Learn.Step(NS.Learn.STEP_MS) end)

-- OTHER ADDONS' LINES: one noted by the hook, and a hundred different ones, then a thousand, asked of the rules, filed and taken
-- out at once, in steps of STEP_MS. Each step may run past that by one line and the last one also empties the window.
local LineChat = dofile("tests/chat_client.lua")
local am = buildMocks()
LineChat.install(am)
local aNS = login(am)
am.debugprofilestop = function() return os.clock() * 1000 end
am.__stack = ("[Interface/AddOns/Blizzard_SharedXML/a.lua]:9: in function <x>\n"):rep(6)
    .. "[Interface/AddOns/MockTalker/core.lua]:4: in function <x>\n" .. ("[C]: in function `pcall'\n"):rep(8)
local addonLine = 0
local function printLine()
    addonLine = addonLine + 1
    am.DEFAULT_CHAT_FRAME:AddMessage(("|cff33ff99Mock|r: sample%d loaded with %d things and %s more, ready to go"):format(addonLine,
        addonLine, words[addonLine % 3000 + 1]))
end
aNS.AddonLines.MAX_WAITING = 5000
local noted = judged("addon_line_noted", 2000, 0.1, printLine)
repeat am.__fireTimers() until aNS.AddonLines.Status().filed >= addonLine
-- of a long burst the lines whose rows are gone again stay in chat (NS.Store.MAX_ADDON_ROWS), so a full chat says nothing of the end
for i = #am.DEFAULT_CHAT_FRAME.store, 1, -1 do am.DEFAULT_CHAT_FRAME.store[i] = nil end
local function takenOut()
    am.__fireTimers()
    return aNS.AddonLines.Status().filed >= addonLine
end
for _ = 1, 100 do printLine() end
SB:stepped("addon_burst_100_step", takenOut)
for _ = 1, 1000 do printLine() end
SB:stepped("addon_burst_1000_step", takenOut)
budgetsOver = budgetsOver + SB:finish(true)
rows[#rows + 1] = noted

-- THE SHIPPED RULES ALONE, as a new player has them, and the listener's own seam, which asks the client who is speaking. Each line
-- is new and goes all the way: the event, the filter of three windows, the judge, the board and learning. `busy_channel` is
-- ads of every kind and, a third of them, plain talk; `no_match_message` is a long line of talk with many of the rules' words in it.
-- Both are held to 0.3 ms: the 0.2 ms of judging and the 0.1 ms of learning.
local TRAFFIC = {
    "wts sample gems x%d, 5g each, whisper me", "anyone know where the sample trainer is, I am level %d",
    "LF%dM tank and healer for deadmines", "wts summon to tanaris, %dg", "has the server been slow for you too, %d minutes now",
    "enchanter lfw, your mats, crusader and fiery weapon, tip %dg", "wtb [Sample Ore] x%d, paying well",
    "the boss in there took us %d tries, great fun", "sample guild is recruiting, %d members, all welcome",
    "portals to every city %dg, whisper inv", "I had %d of those once and sold them all", "wtb portal to ironforge, tip %dg",
}
local TALK = ("the mage in our group had water and a portal to the city but the tank and the healer left before the raid was open, "
    .. "so we took the boat to the barrens and fished there "):rep(2):sub(1, 245)
local shippedLine = 2000000
-- Learning knows a player by the GUID, so each of the 2500 senders has one of their own.
local function heardInThree(text, who)
    shippedLine = shippedLine + 1
    local sender, guid = "Mock" .. who, "Player-1-" .. who
    am.__fire("CHAT_MSG_CHANNEL", text, sender, "", "2. Trade - Sampletown", "", "", 2, 2, "Trade - Sampletown", 0, shippedLine, guid, 0, false)
    for _ = 1, 3 do
        am.__filters.CHAT_MSG_CHANNEL(nil, "CHAT_MSG_CHANNEL", text, sender, "", "2. Trade - Sampletown", "", "", 2, 2, "Trade - Sampletown", 0, shippedLine,
            guid, 0, false)
    end
end
local function traffic()
    heardInThree(TRAFFIC[shippedLine % #TRAFFIC + 1]:format(shippedLine % 1000), shippedLine % 2500)
end
local caught = 0
for i, form in ipairs(TRAFFIC) do
    if #aNS.Rules.Match(aNS.Clean.Text(form:format(i))) > 0 then caught = caught + 1 end
end
assert(caught >= 6, "busy_channel has too few ads the shipped rules catch")
assert(#aNS.Rules.Match(aNS.Clean.Text(TALK .. " 1")) == 0, "no_match_message is matched by a shipped rule")
for _ = 1, 12000 do traffic() end
assert(#aNS.Store.Query({}) == aNS.Store.MAX_ROWS, "busy_channel does not fill the board")
assert(#aNS.Store.Query({ tag = aNS.Store.UNFILTERED }) == aNS.Store.MAX_LOOSE_ROWS, "busy_channel does not fill Unfiltered")
rows[#rows + 1] = judged("busy_channel", 5000, 0.3, traffic)
rows[#rows + 1] = judged("no_match_message", 2000, 0.3, function() heardInThree(TALK .. shippedLine, shippedLine % 2500) end)
-- Lines the language filter takes, each a new one of plain talk, with the full board of ads and all the rows of its own there may be.
local RUSSIAN = "кто идет сегодня в подземелье, нужен лекарь и еще два бойца, выход через %d минут от ворот города"
local function foreignTalk() heardInThree(RUSSIAN:format(shippedLine) .. " " .. ("ы"):rep(shippedLine % 40 + 1), "Foreign" .. shippedLine) end
for _ = 1, aNS.Store.MAX_LANGUAGE_ROWS + 1 do foreignTalk() end
assert(aNS.Store.Count() == aNS.Store.MAX_ROWS + aNS.Store.MAX_LANGUAGE_ROWS + aNS.Store.MAX_LOOSE_ROWS, "foreign_talk does not fill its rows")
rows[#rows + 1] = judged("foreign_talk", 2000, 0.3, foreignTalk)
assert(aNS.Listen.Status().errors == 0, "a line of busy_channel raised")

print(("Ka0s Chat Sorter — offline perf  (v%s, label '%s')"):format(NS.Version(), opts.label))
print("")
print(("%-22s %8s %12s %12s %12s"):format("scenario", "iters", "ms/iter", "api/iter", "bytes/iter"))
for _, r in ipairs(rows) do
    local over, held = false, ""
    if r.limit then
        over = r.ms > r.limit
        held = ("  %s %g ms"):format(over and "OVER" or "under", r.limit)
    elseif r.ceilings then
        over = r.bytes > r.ceilings.bytes or r.api > r.ceilings.api
        held = ("  %s %d bytes, %d call"):format(over and "OVER" or "under", r.ceilings.bytes, r.ceilings.api)
    end
    if over then budgetsOver = budgetsOver + 1 end
    print(("%-22s %8d %12.5f %12.1f %12.1f%s"):format(r.name, r.iters, r.ms, r.api, r.bytes, held))
end
print(("rules built again with 200 rules, most of them patterns: %.1f ms"):format(rebuildMs))
print(("the search for suggestions found %d"):format(#NS.Learn.Suggestions()))
print("")
print("timings are for orientation only — compare scenarios within a run, never across machines")

if opts.out then
    local parts = {}
    for i, r in ipairs(rows) do
        parts[i] = ('{"scenario":"%s","iters":%d,"msPerIter":%.6f,"apiPerIter":%.1f,"bytesPerIter":%.1f}')
            :format(r.name, r.iters, r.ms, r.api, r.bytes)
    end
    local f = assert(io.open(opts.out, "w"))
    f:write('{"label":"' .. opts.label .. '","scenarios":[' .. table.concat(parts, ",") .. "]}\n")
    f:close()
end

if budgetsOver > 0 then
    io.stderr:write(("perf: %d budget checks over\n"):format(budgetsOver))
    os.exit(1)
end
