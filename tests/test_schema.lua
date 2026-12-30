-- tests/test_schema.lua — the schema, the single write seam and the minimap row's inversion.
local T = _G.CS_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

test("schema: every row resolves against the defaults tree", function()
    assertEqual(NS.ValidateSchema(), 0)
end)

test("schema: a row may name every page the panel has, and no other", function()
    local row = NS.FindSchemaRow("scale")
    local own = row.page
    local function errorsOn(page)
        row.page = page
        local ok, count = pcall(NS.ValidateSchema)
        row.page = own
        assertTrue(ok, tostring(count))
        return count
    end
    local pages = { "general", "profiles" }
    for _, page in ipairs(NS.FEATURE_PAGES) do pages[#pages + 1] = page.key end
    for _, page in ipairs(pages) do assertEqual(errorsOn(page), 0, page .. " is a page") end
    -- red under: a page list left over from another addon, which hides a setting no page draws
    for _, page in ipairs({ "lines", "summary", "stats", "comparison", "upgrade", "mock", "window" }) do
        assertEqual(errorsOn(page), 1, page .. " is not a page")
    end
end)

test("schema: every row carries a group, a label and a desc (options-ui-§13)", function()
    for _, row in ipairs(NS.Schema) do
        assertTrue(type(row.group) == "string", tostring(row.path) .. " has no group")
        assertTrue(type(row.label) == "string", tostring(row.path) .. " has no label")
        -- a function tooltip (LibKa0s v1.129.0, Options 40) counts when it answers a non-empty string
        local tip = row.tooltip
        if type(tip) == "function" then tip = tip(row) end
        assertTrue(type(row.desc) == "string" or (type(tip) == "string" and tip ~= ""), tostring(row.path) .. " has no desc")
    end
end)

test("schema: the Master controls come first, with no General visibility row (options-ui-§15)", function()
    local paths = {}
    for i, row in ipairs(NS.Schema) do paths[row.path] = i end
    assertEqual(paths.enabled, 1, "Enable Ka0s Chat Sorter opens the General page")
    -- red under: a visibility row on a window only the player opens
    assertTrue(paths.visibility == nil, "no General visibility row")
    for _, path in ipairs({ "scale", "alpha", "locked", "state.testMode", NS.Constants.MINIMAP_PATH, "general.fade" }) do
        assertTrue(paths[path] ~= nil, path .. " has a row")
    end
end)

test("schema: a write through the seam lands in the profile", function()
    NS.SetByPath("scale", 1.25)
    assertEqual(NS.db.profile.scale, 1.25)
    assertEqual(NS.GetSetting("scale"), 1.25)
    NS.SetByPath("scale", 1)
end)

test("schema: the minimap row says SHOWN while LibDBIcon's stored key says hidden (launcher-§3)", function()
    NS.SetByPath(NS.Constants.MINIMAP_PATH, false)
    assertTrue(NS.db.global.minimap.hide == true, "hide stored")
    assertFalse(NS.GetSetting(NS.Constants.MINIMAP_PATH))
    assertTrue(NS.db.global.minimap.shown == nil, "no `shown` twin is stored")
    NS.SetByPath(NS.Constants.MINIMAP_PATH, true)
    assertFalse(NS.db.global.minimap.hide)
end)

test("schema: the reset-all veto keeps the minimap row and every profile row out of the walk", function()
    NS.SetByPath(NS.Constants.MINIMAP_PATH, false)
    NS.SetByPath("scale", 1.25)
    NS.Helpers.RestoreAllDefaults()
    -- The reset re-arms the first-run picker, whose preview is test mode: close it quietly.
    NS.db.profile.skin.pickerSeen = true
    NS.HideSkinPicker()
    if NS.IsTestMode() then NS.ToggleTestMode() end
    assertTrue(NS.db.global.minimap.hide == true, "the minimap row survived Reset all settings")
    assertEqual(NS.GetSetting("scale"), 1, "the profile reset restored `scale`")
    NS.SetByPath(NS.Constants.MINIMAP_PATH, true)
end)

-- options-ui-§2 (LibKa0s v1.130.0, Options 41): the Reset all settings confirmation is a StaticPopup
-- at DIALOG, above the page's combat cover, so its press and its OnAccept each ask the library's
-- O.RefuseInCombat; a refused act writes nothing, and the library prints its gray notice once.
test("schema: Reset all settings refuses in combat on the press and on the accept, through the library", function()
    local iNS, m = T.enableAddon()
    local popup = m.StaticPopupDialogs.CHATSORTER_RESET_ALL
    iNS.SetByPath("scale", 1.25)
    local realCombat = m.InCombatLockdown
    m.InCombatLockdown = function() return true end
    m.__resetPrinted()
    m.__popups = {}
    iNS.ConfirmResetAll()
    -- red under: a press that shows the confirmation in combat
    assertEqual(#m.__popups, 0, "no confirmation in combat")
    popup.OnAccept()
    -- red under: an accept that resets the profile mid-combat, past the library's lock
    assertEqual(iNS.GetSetting("scale"), 1.25, "the accept wrote nothing")
    local notice, notices = m.LibStub("LibKa0s-Options-1.0").STRINGS.COMBAT_LOCKED_NOTICE, 0
    for _, line in ipairs(m.__printed()) do
        if line:find(notice, 1, true) then notices = notices + 1 end
        assertTrue(not line:find(iNS.L["All settings reset to defaults."], 1, true), "no reset line")
    end
    assertEqual(notices, 1, "the library's notice (through the addon's printer), once for both refusals")
    -- out of combat the same press and accept run
    m.InCombatLockdown = realCombat
    iNS.ConfirmResetAll()
    assertEqual(m.__popups[1], "CHATSORTER_RESET_ALL", "the confirmation shows")
    popup.OnAccept()
    assertEqual(iNS.GetSetting("scale"), 1, "the accept reset the profile")
end)
