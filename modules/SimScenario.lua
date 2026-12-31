local _, NS = ...
-- modules/SimScenario.lua — the simulator's two scenarios (preview-mode, *The in-game simulator*). modules/Sim.lua is the
-- session around them.
--
--   chat    a busy trade channel, from the first ad to a suggested rule
--   empty   the window with nothing on the board yet
--
-- THE PRINCIPLE. A step invents what the client would hand over, a line with its sender, never what comes of it: the line
-- goes to modules/Listen.lua as the client's own do, and the real judge, rules, board, notifications and learning do the
-- rest, in a world of their own (core/World.lua). A step's detail is what came of it.
--
-- THE LINES are modules/Demo.lua's, the people the library's.
local Host = NS.SimHost
local L = NS.L
local SAID = NS.Demo.SAID

local SC = Host.SCENARIOS or { names = {}, defs = {} }
Host.SCENARIOS = SC

-- ── who and what ────────────────────────────────────────────────────────────────────────────

local GUID = "sim-"          -- how a made-up player's id begins; no real one does
local FRIEND = GUID .. "friend"

-- The client knows nothing of a made-up player: one is a friend, the rest are strangers.
NS.SimSeam:SetProvider("KnownSender", function(live, guid, counts)
    if type(guid) ~= "string" or guid:sub(1, #GUID) ~= GUID then return live(guid, counts) end
    return guid == FRIEND and not (counts and counts.friend == false) and "friend" or nil
end)

NS.SimSeam:SetProvider("ClassOf", function(live, guid)
    if type(guid) ~= "string" or guid:sub(1, #GUID) ~= GUID then return live(guid) end
    local who = NS.Demo.People(12)[guid == FRIEND and 5 or tonumber(guid:sub(#GUID + 1))]
    return who and who.classFile
end)

-- One of the made-up people, by number.
local function person(session, i)
    session.csPeople = session.csPeople or NS.Demo.People(12)
    return session.csPeople[i]
end

-- Somebody says `text` in the trade channel, with everything the client hands over. Counted in `tally`.
local function say(session, tally, i, text, guid)
    session.csLine = (session.csLine or 0) + 1
    NS.Sim:Fire("CHAT_MSG_CHANNEL", text, person(session, i).fullName, "", "2. Trade", "", "", 2, 2, "Trade", 0, session.csLine,
        guid or GUID .. i, 0, false)
    tally.said = tally.said + 1
    if session.csHidden then tally.hidden = tally.hidden + 1 end
end

-- What a step says of itself: how many lines there were, and how many of them chat does not show.
local function told(tally) return L["%d said, %d hidden from chat"]:format(tally.said, tally.hidden) end

-- ── the steps of the busy channel: op -> what it does, answering the step's detail ───────────

local PLAY = {}

local function saying(fn)
    return function(session)
        local tally = { said = 0, hidden = 0 }
        fn(session, tally)
        return told(tally)
    end
end

PLAY.ads = saying(function(session, tally) for i, text in ipairs(SAID.ads) do say(session, tally, i, text) end end)
PLAY.again = saying(function(session, tally)
    say(session, tally, 1, SAID.ads[1])
    say(session, tally, 1, SAID.ads[1])
end)
PLAY.group = saying(function(session, tally)
    say(session, tally, 4, SAID.group)
    say(session, tally, 4, SAID.group)
end)
PLAY.friend = saying(function(session, tally) say(session, tally, 5, SAID.friend, FRIEND) end)
PLAY.junk = saying(function(session, tally) say(session, tally, 6, SAID.junk) end)
PLAY.wanted = saying(function(session, tally)
    NS.Judge.SetTagAlert("enchanting", true)
    say(session, tally, 7, SAID.wanted)
end)

function PLAY.addon()
    NS.AddonLines.Simulate(SAID.addon)
    return L["%d messages from an addon"]:format(#SAID.addon)
end

PLAY.mute = saying(function(session, tally)
    NS.Store.Mute(person(session, 8).fullName, true)
    say(session, tally, 8, SAID.muted)
end)
PLAY.unknown = saying(function(session, tally)
    for i, text in ipairs(SAID.unknown) do say(session, tally, 9 + i % 4, text) end
end)

-- The search is a matter of moments with so few lines; a pattern of the player's cannot be in it.
local LOOKS = 500

-- The suggestions page, when it can be shown without changing how the window stands.
local function showSuggestions()
    if NS.Window.IsShown() and not NS.Window.IsFolded() then NS.RulesTab.OpenPage("suggest") end
end

function PLAY.suggest()
    for _ = 1, LOOKS do if NS.Learn.Step(NS.Learn.STEP_MS) then break end end
    local found = NS.Learn.Suggestions()[1]
    if not found then return L["Nothing was suggested."] end
    showSuggestions()
    return L["Suggested: %s"]:format(found.name)
end

function PLAY.show() end

--- One step's play, the window put up again first when the player closed it. Answers the step's detail.
function Host.Play(step, session)
    NS.Window.Show()
    return PLAY[step.op](session)
end

-- ── the scenarios ───────────────────────────────────────────────────────────────────────────

local STEPS = {
    { "ads", L["Three ads in the trade channel"], L["The rules know them, so they leave chat and go on the board. The Side column says which are offers and which are wanted, and the switch over it shows one side alone."] },
    { "again", L["The first ad, twice more"], L["The same ad stays one line on the board, with how often it was said."] },
    { "group", L["A dungeon group, said twice"], L["The Groups tag is set to Show once: chat shows it the first time only."] },
    { "friend", L["A friend sells something"], L["A friend's ad goes on the board, and stays in chat too."] },
    { "junk", L["A gold site"], L["The Junk tag is set to Block: it is gone from chat, and on the board only when you click Junk."] },
    { "wanted", L["An ad you asked for"], L["The alert of the Enchanting tag is switched on for this. The minimap button counts it, and a message shows if you have those on."] },
    { "addon", L["Two messages from an addon"], L["Both go under the Addons tag. One leaves chat, and the blue dot counts it. The other looks like an error, so it stays in chat and is a warning."] },
    { "mute", L["A player is muted"], L["What they say after that is hidden and does not go on the board."] },
    { "unknown", L["Something no rule knows"], L["Several players keep asking for the same thing. Chat shows all of it, and learning counts it."] },
    { "suggest", L["A rule is suggested"], L["Learning looks at what it counted and suggests a rule, for wanted ads only, as nobody offered any. The line on top of the Rules tab says so. Try its buttons: nothing here is kept."] },
}

SC.names[#SC.names + 1] = "chat"
SC.defs.chat = {
    label = L["A busy trade channel"],
    timeline = function()
        local out = {}
        for i, step in ipairs(STEPS) do out[i] = { kind = step[1], op = step[1], label = step[2], tip = { step[3] } } end
        return out
    end,
}

SC.names[#SC.names + 1] = "empty"
SC.defs.empty = {
    label = L["The empty window"],
    timeline = function()
        return { { kind = "show", op = "show", label = L["Show the window"], tip = { L["Shows the window with nothing on the board yet."] } } }
    end,
}
