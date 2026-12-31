-- tests/run.lua — Ka0s Chat Sorter's headless runner: the load list, the lifecycle kick and the
-- suite list, on the vendored kit (tests/_kit/). Run from the repo root, once per client profile
-- (clients-§6): `lua tests/run.lua` (Retail) and `KA0S_KIT_CLIENT=forever lua tests/run.lua`.

local Kit        = dofile("tests/_kit/framework.lua")
local Loader     = dofile("tests/_kit/loader.lua")
local buildMocks = dofile("tests/wow_mock.lua")

local mocks = buildMocks()
local NS = {}
Loader.addonName = "ChatSorter"

-- The vendored library, read out of LibKa0s.xml in XML order (the TOC reaches it through that .xml
-- file, which tocFiles cannot see); a short hand list would test stubs and stay green.
local LIB_FILES = Loader.libKa0sFiles()
-- The addon's own files come from the TOC, so the runner cannot drift from what the client loads.
local ADDON_FILES = Loader.tocFiles("ChatSorter.toc")

Loader.loadAll(LIB_FILES, NS, mocks)
Loader.loadAll(ADDON_FILES, NS, mocks)

-- Mirror the in-game lifecycle: OnInitialize builds the store, applies the skin, registers the
-- slash commands and the settings category.
NS.addon:OnInitialize()
-- The first-run skin picker turns test mode on; the suites that want it open it themselves.
NS.db.profile.skin.pickerSeen = true
NS.HideSkinPicker()
NS.db.global.welcomed = true       -- nor the first-run message (tests/test_first_run.lua has it)

-- The live halves the surface-parity cases compare each degradation stub against.
Kit.setSurfaceSource{
    ["LibKa0s-Options-1.0"]   = NS.Helpers,
    ["LibKa0s-DebugLog-1.0"]  = NS.DebugLog,
    ["LibKa0s-Slash-1.0"]     = NS.Slash,
    ["LibKa0s-Launcher-1.0"]  = NS.Launcher,
    ["LibKa0s-Lifecycle-1.0"] = NS.Lifecycle,
    ["LibKa0s-Bus-1.0"]       = mocks.LibStub("LibKa0s-Bus-1.0", true),
    ["LibKa0s-Schema-1.0"]    = mocks.LibStub("LibKa0s-Schema-1.0", true),
}

-- ---------------------------------------------------------------------------------------------
-- FRESH INSTANCES: a case that needs its own addon (its own slash tables, a reset profile) builds one in its own mock, so no state leaks into the shared instance. Each factory
-- answers (NS, mock, mock) and takes `opts.mock`, a function run on the new mock before any file loads.
-- ---------------------------------------------------------------------------------------------
local function newAddon(opts)
    opts = opts or {}
    local m, iNS = buildMocks(), {}
    if opts.mock then opts.mock(m) end
    -- The kit's AceDB fake resolves a SavedVariables NAME against the real _G.
    _G.ChatSorterDB, _G.ChatSorterPerfDB = nil, nil
    Loader.loadAll(LIB_FILES, iNS, m)
    Loader.loadAll(ADDON_FILES, iNS, m)
    return iNS, m, m
end

-- ... plus OnInitialize (ADDON_LOADED), then the one login event LibKa0s-Skin-1.0's EllesmereUI
-- retry frame hears on its own, so it is not left standing in a registration survey.
local function bootAddon(opts)
    local iNS, env, m = newAddon(opts)
    iNS.addon:OnInitialize()
    local skin = m.LibStub("LibKa0s-Skin-1.0", true)
    local retry = skin and skin.__euiEventFrame
    if retry then retry:__fire("OnEvent", "PLAYER_LOGIN") end
    return iNS, env, m
end

-- ... plus OnEnable (PLAYER_LOGIN). The first-run skin picker is marked seen first (its preview is
-- test mode, which a case would otherwise find on).
local function enableAddon(opts)
    local iNS, env, m = bootAddon(opts)
    iNS.db.profile.skin.pickerSeen = true
    iNS.db.global.welcomed = true
    iNS.addon:OnEnable()
    return iNS, env, m
end

--- The quiet moment after the login has come: what the library's idle queue holds runs now (performance-§13).
local function quietMoment(m)
    local S = m.LibStub("LibKa0s-Stepper-1.0", true)
    if not (S and S.__idleFrame) then return end
    S.__idleFrame:__fire("OnEvent", "PLAYER_ENTERING_WORLD")
    if S.__idle.timer then S.__idle.timer:Cancel() end
    local from = #m.__timers
    while #S.__idle.order > 0 do S.__onIdleTimer() end
    -- the library's fonts load a step a frame from here: every step they arm is run to the end
    local i = from
    while m.__timers[i + 1] do
        i = i + 1
        local step = m.__timers[i]
        if step.delay == 0 and step.Cancel then
            step.Cancel()      -- off the queue
            step.fn()
        end
    end
end

--- A rule of the player's under an id of the test's choosing. Rules with a pattern come from there: none ships.
local function ownRule(iNS, rule)
    iNS.db.global.content.rules[rule.id] = { own = true }
    return iNS.Rules.Save("rules", rule)
end

_G.CS_TEST = Kit.expose{
    NS = NS, mocks = mocks, Loader = Loader,
    kit = Kit,
    loadedAddonFiles = ADDON_FILES,
    loadedLibFiles   = LIB_FILES,
    -- the fresh-instance factories
    newAddon = newAddon, bootAddon = bootAddon, enableAddon = enableAddon, quietMoment = quietMoment, ownRule = ownRule,
    -- the client profile this run loads (clients-§6): both run, one per invocation.
    forever = os.getenv("KA0S_KIT_CLIENT") == "forever",
    root = ".",
    secret = Kit.secret, isSecret = Kit.isSecret,
}

-- The diagnostics contract's facts (tests/_kit/test_diagnostics_contract.lua).
Kit.diagnostics = {
    brand       = NS.Constants.BRAND,
    dispatch    = function(line) NS.Slash:OnSlash(line) end,
    console     = function() return NS.DebugLog end,
    setDebug    = function(on) NS.State.debug = on and true or false end,
    setDisabled = function(off) NS.SetByPath("enabled", not off) end,
    reset       = function() NS.DebugLog:Clear() end,
}

-- The typed-value gate (skinning-§1): the meaning colors (skinning-§9) and the game's own art,
-- each with why it stays a value.
Kit.skinValues = {
    calls = { Colored = { 2, 3, 4 }, Escape = { 2, 3, 4 }, tone = { 2, 3, 4 } },
    rows  = {
        { file = "modules/NotifyDots.lua", substring = "TempPortraitAlphaMask", category = "white base for tinting",
            why = "a white disc for a notification's dot, in the color the player gave the kind, with its rim in a skin token" },
        { file = "modules/FloatTicker.lua", substring = "WHITE8X8", category = "white base for tinting",
            why = "a flat white flash for an ad that just came, tinted by Float.Wave in the color of its tag" },
        { file = "modules/FloatStack.lua", substring = "WHITE8X8", category = "white base for tinting",
            why = "a flat white flash for an ad that just came, tinted by Float.Wave in the color of its tag" },
    },
}

-- The skin-switch test (skinning-§1): every surface this addon paints.
Kit.skinSwitch = {
    owner = "ChatSorter",
    skin  = function() return mocks.LibStub("LibKa0s-Skin-1.0") end,
    surfaces = {
        { name = "the Chat Sorter window", build = function()
            NS.Window.Show()
            return NS.Window.Frame()
        end, reset = function() NS.Window.Hide() end },
        { name = "the Chat Sorter window in test mode", build = function()
            if not NS.IsTestMode() then NS.ToggleTestMode() end
            return NS.Window.Frame()
        end, reset = function() if NS.IsTestMode() then NS.ToggleTestMode() end end },
        { name = "the notification list", build = function()
            NS.Notify.Raise("suggestion", { key = "sample", text = "Sample" })
            NS.NotifyList.Show()
            return NS.NotifyList.Frame()
        end, reset = function() NS.NotifyList.Hide() NS.Notify.Clear() end },
        { name = "the floating ring", build = function()
            NS.Float.Sync()
            return NS.Float.Frame("ring")
        end },
        { name = "the ring's list", build = function()
            NS.NotifyList.Hide()      -- the ring opens no list beside it
            local ring = NS.Float.Frame("ring")
            ring:GetScript("OnEnter")(ring)
            return NS.FreshList.Frame()
        end, reset = function() NS.FreshList.Close() end },
        { name = "the ticker's ad", build = function()
            NS.AdCard.Enter(NS.Float.Frame("ticker"))
            return NS.AdCard.Frame()
        end, reset = function() NS.AdCard.Close() end },
        { name = "the floating ticker", build = function()
            NS.SetByPath("float.join", false)      -- joined to the ring it is there with an ad only
            return NS.Float.Frame("ticker")
        end, reset = function() NS.SetByPath("float.join", true) end },
        { name = "the floating tag stack", build = function()
            NS.SetByPath("float.stack.on", true)
            return NS.Float.Frame("stack")
        end, reset = function() NS.SetByPath("float.stack.on", false) end },
        { name = "the debug console", expect = "texture", build = function()
            NS.DebugLog:Show()
            return NS.DebugLog._frameForTest
        end, reset = function() NS.DebugLog:Hide() end },
    },
}

-- The missing-globals gate reads what the client loads; the chat log scripts run on a plain Lua and never ship.
Kit.clientGlobals = { skip = { "tools/" } }

Kit.run{
    dir = "tests/",
    suites = {
        "test_loadorder",
        "test_schema",
        "test_pages",
        "test_testmode",
        "test_locale",
        "test_database",
        "test_bus",
        "test_slash",
        "test_compat",
        "test_compat_chat",
        "test_launcher",
        "test_window",
        "test_keybinds",
        "test_sim",
        "test_skinsetup",
        "test_perf",
        "test_probe",
        "test_clean",
        "test_script",
        "test_regex",
        "test_rules",
        "test_side",
        "test_defaults",
        "test_chatlog_tools",
        "test_store",
        "test_judge",
        "test_listen",
        "test_learn",
        "test_addon_lines",
        "test_board",
        "test_rules_tab",
        "test_tester",
        "test_share",
        "test_tags_tab",
        "test_suggest",
        "test_notify",
        "test_float",
        "test_fresh_list",
        "test_broker",
        "test_settings",
        "test_chat_menu",
        "test_first_run",
        "test_demo",
        "test_surface_parity",
        "test_vendor_sync",
        -- slash-commands-§7: drives OnEnable and full disable/enable cycles on the shared
        -- environment, so it runs after every suite that reads a registration set.
        "test_disabled",
        "test_diagnostics",
        { name = "test_diagnostics_contract", dir = "tests/_kit/" },
        { name = "test_eol", dir = "tests/_kit/" },
        { name = "test_prose", dir = "tests/_kit/" },
        { name = "test_layout_cap", dir = "tests/_kit/" },
        { name = "test_lizard_sighted", dir = "tests/_kit/" },
        { name = "test_skin_values", dir = "tests/_kit/" },
        { name = "test_skin_switch", dir = "tests/_kit/" },
        { name = "test_client_globals", dir = "tests/_kit/" },
        { name = "test_toc_paths", dir = "tests/_kit/" },
        { name = "test_foreverdb_loads", dir = "tests/_kit/" },
    },
}
