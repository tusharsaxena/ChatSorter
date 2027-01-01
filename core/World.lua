local _, NS = ...
-- core/World.lua — NS.World: the player's own board, rules and learning, and, while test mode or a simulation is on, a
-- second set beside them that is made up and never saved. docs/data-flow.md, "Two worlds".
--
-- WHO USES IT. The modules that keep what the player sees and changes (modules/Rules.lua, Store.lua, Judge.lua, Learn.lua,
-- AddonLines.lua, Share.lua and the seam of Listen.lua) read NS.World.Db() where they would read NS.db, and hand their own
-- tables over to Hold. A setting of the addon is no part of it: NS.db as ever.
--
-- REAL CHAT GOES ON. What comes from the client during a demo is done through Live, in the player's own world: hidden by
-- their own rules, filed and saved.
--
-- LOAD ORDER. After core/Database.lua and before every module, which register with it at FILE SCOPE.
local World = {}
NS.World = World

-- Long enough that no made-up ad runs out while it is looked at.
local KEEP = 7 * 86400

local holds, pages = {}, {}            -- the swap functions of Hold and HoldPage
local parked = {}                      -- swap -> what it holds of the world that is not on
local demo, scratch                    -- "test" or "sim", and its data in the form of NS.db
local aside = false                    -- in Live: the player's own world is on for a moment
local turn = 0

--- What runs right before a demo comes or goes, in the world that is on until then: take in what was just typed, stop what
--- was going to be done to it.
World.BEFORE_TURN = {}
--- What runs once the other world is on: draw it.
World.AFTER_TURN = {}

--- The saved data of the world that is on: NS.db, or a demo's made-up one with the same parts.
function World.Db()
    if demo and not aside then return scratch end
    return NS.db
end

--- "test" or "sim" when the world that is on is made up, else nil. In Live it is nil.
function World.Kind() return not aside and demo or nil end

--- The same, also from within Live.
function World.Demo() return demo end

--- The mark of the demo that is on, another one for each; nil in the player's own world. For At.
function World.Mark() return World.Kind() and turn or nil end

--- How often a demo has come or gone, for what must not reach from one world into the other.
function World.Turn() return turn end

-- ---------------------------------------------------------------------------------------------
-- SWAPPING. `swap(to)` puts in `to`, which an earlier call answered, or with nil a fresh start, and answers what was there.
-- ---------------------------------------------------------------------------------------------

--- Tables that belong to the world: what is counted, filed or remembered.
function World.Hold(swap) holds[#holds + 1] = swap end

--- What a page of the window has open or picked. It is not needed for a chat line, so Live leaves it alone.
function World.HoldPage(swap) pages[#pages + 1] = swap end

local function exchange(list)
    for _, swap in ipairs(list) do parked[swap] = swap(parked[swap]) end
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

-- Test mode starts from the player's rules, tags and settings; a simulation tells the same story to everyone, so it starts
-- from what is shipped. Neither has anything of the player's board.
local function newScratch(kind)
    local first, own = NS.defaults, kind == "test" and NS.db or NS.defaults
    local profile = {
        tags = copy(own.profile.tags), rules = copy(own.profile.rules), addons = copy(own.profile.addons),
        languages = copy(own.profile.languages), watch = copy(first.profile.watch), neverHide = copy(first.profile.neverHide), paused = false,
    }
    local board = { rows = {}, lastRow = 0 }
    return {
        profile = profile, factionrealm = board, keys = NS.db.keys,
        global = { content = copy(own.global.content), learned = copy(first.global.learned), learn = copy(first.global.learn),
                   mutes = {}, keep = KEEP },
        sv = { profiles = { demo = profile }, factionrealm = { demo = board } },
    }
end

-- One that raises does not keep the others from running, nor a demo from ending.
local function runAll(steps, ...)
    for _, fn in ipairs(steps) do
        local ok, err = pcall(fn, ...)
        if not ok then NS.Debug("Test", "a step raised: %s", err) end
    end
end

--- Put a demo in place of the player's own: "test" or "sim". `fill(db)` puts in what it starts with. False when there is
--- one already.
function World.Enter(kind, fill)
    if demo then return false end
    runAll(World.BEFORE_TURN)
    scratch = newScratch(kind)
    demo, turn = kind, turn + 1
    exchange(holds)
    exchange(pages)
    if fill then runAll({ fill }, scratch) end
    runAll(World.AFTER_TURN)
    return true
end

--- The player's own again. Everything of the demo is forgotten.
function World.Leave()
    if not demo then return end
    runAll(World.BEFORE_TURN)
    exchange(pages)
    exchange(holds)
    demo, scratch, parked, turn = nil, nil, {}, turn + 1
    runAll(World.AFTER_TURN)
end

--- Do something in the player's own world, whichever is on, with the client's own answers. Up to two values come back.
function World.Live(fn, ...)
    if not demo or aside then return fn(...) end
    aside = true
    exchange(holds)
    local ok, a, b = pcall(NS.SimSeam.Live, NS.SimSeam, fn, ...)
    exchange(holds)
    aside = false
    if not ok then error(a, 0) end
    return a, b
end

--- Do something in the world a mark is from; false when that was a demo that is over.
function World.At(mark, fn, ...)
    if mark == nil then return World.Live(fn, ...) end
    if mark ~= World.Mark() then return false end
    return fn(...)
end

-- A menu or a question that is open is about the world that goes.
World.BEFORE_TURN[1] = function()
    NS.CloseMenu()
    if StaticPopup_Hide then
        StaticPopup_Hide("CHATSORTER_NAME")
        StaticPopup_Hide("CHATSORTER_ASK")
    end
end
