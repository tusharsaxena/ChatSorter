-- tests/test_diagnostics.lua — this addon's sections of the diagnostics report (debug-logging-§14).
-- The dispatcher contract is the kit's test_diagnostics_contract.
local T = _G.CS_TEST
local NS = T.NS
local test, assertTrue, assertEqual = T.test, T.assertTrue, T.assertEqual

-- Each report line is { tag, text }.
local function flat(report)
    local out = {}
    for i, line in ipairs(report.lines) do out[i] = tostring(line[1]) .. " " .. tostring(line[2]) end
    return table.concat(out, "\n")
end

test("diagnostics: the console's title is the short brand, the report's markers the full one", function()
    -- red under: a console titled "Ka0s Chat Sorter", or markers that lost the Ka0s brand
    NS.DebugLog:Show()
    local f = NS.DebugLog._frameForTest
    NS.DebugLog:Hide()
    assertTrue(f ~= nil, "the console frame was built")
    assertEqual(f.titleText:sub(1, #"Chat Sorter"), "Chat Sorter")
    assertTrue(not f.titleText:find("Ka0s", 1, true), "the console title has no Ka0s: " .. f.titleText)
    local first = NS.DebugLog:BuildDiagnostics().lines[1]
    assertTrue(tostring(first[2]):find("Ka0s Chat Sorter", 1, true) ~= nil,
        "the opening marker carries the full brand: " .. tostring(first[2]))
end)

test("diagnostics: the report carries this addon's sections and raises in none", function()
    local text = flat(NS.DebugLog:BuildDiagnostics())
    for _, needle in ipairs({ "schema stored=", "profile=", "enabled=", "window=", "skin engine=",
                              "rules: in use=", "lists: in use=", "rules stopped by the step limit", "messages with too many patterns to try=0", "board: rows=0", "muted: always=0", "chat events read", "hiding paused=false", "learning: on=true", "learning limits: same ad=4 in 3600s same phrase=5 by 3 in 86400s", "addon lines: hiding switched on=true", "addon lines: filed=0", "rejected events" }) do
        assertTrue(text:find(needle, 1, true) ~= nil, "missing '" .. needle .. "' in:\n" .. text)
    end
    assertTrue(not text:find("raised", 1, true), "a section raised:\n" .. text)
end)

test("diagnostics: docs/debug.md lists every section, in the report's order", function()
    -- red under: a section added to modules/Diagnostics.lua and not to the page, as chat menu and floating buttons were
    local f = assert(io.open("docs/debug.md", "rb"))
    local page = f:read("*a"):match("The sections, in order:(.-)\n[^%- \r\n]")
    f:close()
    local said, written = {}, {}
    for name in page:gmatch("\n%- %*%*([^*]+)%*%*") do said[#said + 1] = name end
    for i, section in ipairs(NS.Diagnostics.Sections()) do written[i] = section[1] end
    assertEqual(table.concat(said, ", "), table.concat(written, ", "))
end)

test("diagnostics: the window's opening, a tab and the fold are timed, and the report says how long they took", function()
    -- red under: an open or a switch with no timer, a timer that is never done, or one for a tab nobody sees
    local iNS = T.enableAddon()
    local function timed()
        local out = {}
        for i, one in ipairs(iNS.DebugLog:Timings()) do out[i] = one.label .. "=" .. one.count end
        return table.concat(out, " ")
    end
    iNS.Tabs.Select("rules")
    assertEqual(timed(), "", "the window is closed")
    iNS.Window.Show()
    iNS.Window.Show()
    iNS.Tabs.Select("tags")
    iNS.Window.ToggleFold()
    iNS.Tabs.Select("board")
    iNS.Window.ToggleFold()
    assertEqual(timed(), "fold=2 tab tags=1 window=1")
    local text = flat(iNS.DebugLog:BuildDiagnostics())
    assertTrue(text:find("TIMING window: 1x", 1, true) ~= nil, text)
end)

test("diagnostics: stood down, the state section says so and reads nothing else", function()
    NS.SetByPath("enabled", false)
    local text = flat(NS.DebugLog:BuildDiagnostics())
    NS.SetByPath("enabled", true)
    assertTrue(text:find("stood down: runtime state released", 1, true) ~= nil, text)
    assertTrue(text:find("window=", 1, true) == nil, "the state section read on while stood down")
end)

test("diagnostics: the integrations section names the client and the launcher", function()
    local text = flat(NS.DebugLog:BuildDiagnostics())
    for _, needle in ipairs({ "client=", "launcher: registered=" }) do
        assertTrue(text:find(needle, 1, true) ~= nil, "missing '" .. needle .. "' in:\n" .. text)
    end
end)
