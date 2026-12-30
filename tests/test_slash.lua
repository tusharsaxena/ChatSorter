-- tests/test_slash.lua — NS.COMMANDS and the dispatcher (slash-commands).
local T = _G.CS_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue
local loadDegraded = dofile("tests/degraded_env.lua")

local function names()
    local out = {}
    for i, e in ipairs(NS.COMMANDS) do out[i] = e[1] end
    return out
end

local function indexOf(verb)
    for i, e in ipairs(NS.COMMANDS) do if e[1] == verb then return i end end
end

test("slash: every entry is a positional triple", function()
    for _, e in ipairs(NS.COMMANDS) do
        assertTrue(type(e[1]) == "string" and type(e[2]) == "string" and type(e[3]) == "function",
            "malformed entry " .. tostring(e[1]))
    end
end)

test("slash: the reserved verbs and the window's are all present, `skin` directly after `config`", function()
    for _, verb in ipairs({ "help", "config", "skin", "get", "set", "list", "reset", "resetall",
        "version", "debug", "perf", "diagnostics", "enable", "disable", "show", "hide", "toggle", "lock", "unlock", "test", "sim", "probe" }) do
        assertTrue(indexOf(verb) ~= nil, "missing verb " .. verb .. ": " .. table.concat(names(), ","))
    end
    assertEqual(indexOf("skin"), indexOf("config") + 1, "skin follows config (skinning-§3)")
    assertTrue(indexOf("diag") == nil and indexOf("dump") == nil, "no diagnostics alias (debug-logging-§14)")
end)

test("slash: the stub's one library string is pinned to the live major", function()
    local NS2 = loadDegraded()
    T.assertLibraryConstant(NS2.Slash.__disabledLineFormat, "LibKa0s-Slash-1.0", "DISABLED_LINE_FORMAT")
end)

test("slash: on a library-absent load, /cs enable still lands through writeThrough", function()
    local NS2 = loadDegraded()
    NS2.addon:OnInitialize()
    NS2.Slash:OnSlash("disable")
    assertTrue(NS2.db.profile.enabled == false, "disable wrote through the hollow seam")
    NS2.Slash:OnSlash("enable")
    assertTrue(NS2.db.profile.enabled == true, "enable wrote through the hollow seam")
end)

test("slash: /cs test flips test mode", function()
    NS.Slash:OnSlash("test")
    assertTrue(NS.IsTestMode(), "on")
    NS.Slash:OnSlash("test")
    assertTrue(not NS.IsTestMode(), "off")
end)

test("slash: show, hide and toggle drive the window, lock and unlock the setting", function()
    NS.Window.Hide()
    NS.Slash:OnSlash("show")
    assertTrue(NS.Window.IsShown(), "show")
    NS.Slash:OnSlash("hide")
    assertTrue(not NS.Window.IsShown(), "hide")
    NS.Slash:OnSlash("toggle")
    assertTrue(NS.Window.IsShown(), "toggle shows")
    NS.Slash:OnSlash("toggle")
    assertTrue(not NS.Window.IsShown(), "toggle hides")
    NS.Slash:OnSlash("lock")
    assertEqual(NS.GetSetting("locked"), true)
    NS.Slash:OnSlash("unlock")
    assertEqual(NS.GetSetting("locked"), false)
end)

-- ── /cs and /chatsorter (the owner's ruling: Chat Sorter takes /cs) ─────────────────────────────

local ACE_CS = "ACECONSOLE_CS"

-- The client's side of a typed command, as Blizzard_ChatFrameBase's ChatFrameUtil and SlashCommands do it on
-- both clients. SlashCmdList is a proxy: a new key waits in it until the next import, which files every
-- SLASH_<KEY><n> of the waiting keys in hash_SlashCmdList, over whatever held that command, keeps the handler
-- behind the proxy and empties it. The import reads the waiting keys in no order the addons control, so
-- `rivalLast` names a key it reads last, the worst case for the others. A typed command imports, then looks in
-- the hash.
local function slashClient(rivalLast)
    return function(m)
        local kept, hash = {}, {}
        m.SlashCmdList = setmetatable({}, { __index = kept })
        m.hash_SlashCmdList = hash
        m.ChatFrameUtil = m.ChatFrameUtil or {}
        m.ChatFrameUtil.ImportAllListsToHash = function()
            local keys = {}
            for key in pairs(m.SlashCmdList) do if key ~= rivalLast then keys[#keys + 1] = key end end
            table.sort(keys)
            if rawget(m.SlashCmdList, rivalLast or "") then keys[#keys + 1] = rivalLast end
            for _, key in ipairs(keys) do
                local fn, i = rawget(m.SlashCmdList, key), 1
                while type(m["SLASH_" .. key .. i]) == "string" do
                    hash[m["SLASH_" .. key .. i]:upper()] = fn
                    i = i + 1
                end
                kept[key] = fn
            end
            for key in pairs(m.SlashCmdList) do m.SlashCmdList[key] = nil end
        end
        m.__type = function(command, rest)
            m.ChatFrameUtil.ImportAllListsToHash()
            local fn = hash[command:upper()]
            if not fn then return "unknown" end
            fn(rest or "")
            return "ran"
        end
    end
end

-- Another addon's /cs, registered the way a client addon does it at file load.
local function rival(m, key, heard)
    m["SLASH_" .. key .. "1"], m["SLASH_" .. key .. "2"] = "/" .. key:lower(), "/cs"
    m.SlashCmdList[key] = function() heard[#heard + 1] = key end
end

local function versionBy(m, command)
    m.__resetPrinted()
    m.__type(command, "version")
    return table.concat(m.__printed(), "\n"):find("0.1.0", 1, true) ~= nil
end

test("slash_both_registered: /cs and /chatsorter both reach the dispatcher", function()
    local _, m = T.enableAddon{ mock = slashClient() }
    -- red under: a command registered onto anything but the dispatcher
    assertTrue(versionBy(m, "/cs"), "/cs version answered")
    assertTrue(versionBy(m, "/chatsorter"), "/chatsorter version answered")
    assertTrue(versionBy(m, "/CS"), "in any case, as the client files it")
end)

test("slash_claim_wins_over_earlier: a pending /cs and an imported one both lose to ours at login", function()
    local heard = {}
    -- one rival was typed or imported before the login; its /cs is already in the client's hash
    local iNS, m = T.bootAddon{ mock = function(mock)
        slashClient("MOCKRIVALB")(mock)
        rival(mock, "MOCKRIVALA", heard)
        mock.ChatFrameUtil.ImportAllListsToHash()
        -- the other still waits, and is the last the next import reads
        rival(mock, "MOCKRIVALB", heard)
    end }
    iNS.db.profile.skin.pickerSeen = true
    assertTrue(rawget(m.SlashCmdList, "MOCKRIVALB") ~= nil, "precondition: a rival's /cs is still waiting at login")
    iNS.addon:OnEnable()
    -- red under: no claim at OnEnable, or one that registers /cs without importing the waiting lists first
    assertTrue(versionBy(m, "/cs"), "/cs is ours")
    assertTrue(versionBy(m, "/cs"), "and stays ours the second time it is typed")
    assertEqual(#heard, 0, "no rival heard it")
    assertEqual(m.__type("/mockrivala"), "ran", "a rival's own long command is left alone")
    assertEqual(m.__type("/mockrivalb"), "ran")
    assertEqual(table.concat(heard, ","), "MOCKRIVALA,MOCKRIVALB")
end)

test("slash_claim: it is made while the addon is off too, so /cs enable reaches it", function()
    local heard = {}
    local iNS, m = T.bootAddon{ mock = function(mock)
        slashClient("MOCKRIVALB")(mock)
        rival(mock, "MOCKRIVALB", heard)
    end }
    iNS.db.profile.skin.pickerSeen = true
    iNS.db.profile.enabled = false
    iNS.addon:OnEnable()
    m.__type("/cs", "enable")
    -- red under: a claim held back with the runtime registrations
    assertEqual(iNS.db.profile.enabled, true)
    assertEqual(#heard, 0)
end)

test("slash_claim: a client without the import still registers both commands", function()
    local real = ACE_CS
    local iNS, m = T.enableAddon{ mock = function(mock) mock.SlashCmdList, mock.hash_SlashCmdList = {}, {} end }
    assertTrue(m.SlashCmdList[real] ~= nil and m.SlashCmdList.ACECONSOLE_CHATSORTER ~= nil, "both registered")
    -- red under: an unguarded ChatFrameUtil read
    assertEqual(iNS.Compat.ImportSlashCommands(), false)
end)
