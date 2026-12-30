-- tests/test_bus.lua — the message catalog (architecture-§4).
local T = _G.CS_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

test("bus: each message is declared once, PascalCase on the wire", function()
    assertEqual(NS.MSG.TEST_MODE_CHANGED, "Ka0s_ChatSorter_TestModeChanged")
    assertEqual(NS.MSG.RULE_STOPPED, "Ka0s_ChatSorter_RuleStopped")
    assertEqual(NS.MSG.ROWS_CHANGED, "Ka0s_ChatSorter_RowsChanged")
    assertEqual(NS.MSG.SUGGESTIONS_CHANGED, "Ka0s_ChatSorter_SuggestionsChanged")
    assertEqual(NS.MSG.TAGS_CHANGED, "Ka0s_ChatSorter_TagsChanged")
    assertEqual(NS.MSG.ADDON_LINES, "Ka0s_ChatSorter_AddonLines")
end)

test("bus: the catalog is strict, so a misspelled constant raises instead of going silent", function()
    local ok = pcall(function() return NS.MSG.TEST_MODE_CHANGD end)
    assertTrue(not ok, "NS.MSG.TEST_MODE_CHANGD answered instead of raising")
end)

test("bus: a subscriber on its own target receives a published message", function()
    local target = NS.NewBusTarget()
    local got
    target:RegisterMessage(NS.MSG.TEST_MODE_CHANGED, function(_, on) got = on end)
    NS.bus:SendMessage(NS.MSG.TEST_MODE_CHANGED, true)
    assertEqual(got, true)
    target:UnregisterAllMessages()
end)
