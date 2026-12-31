-- tests/test_pages.lua — the settings pages: the five of the design, in order, each one drawn.
local T = _G.CS_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- Show page `key` and answer its ctx (the library's suite seam).
local function showPage(key)
    local ctx = NS.Helpers.__panelFor(key)
    assertTrue(ctx ~= nil, "page " .. key .. " was built")
    ctx.panel:Show()
    ctx.panel:__fire("OnShow")
    return ctx
end

-- The mock's Hide fires no script, and the library lets go of the combat events on OnHide.
local function hidePage(ctx)
    ctx.panel:Hide()
    ctx.panel:__fire("OnHide")
end

test("pages: the panel lists its pages in the design's order", function()
    local names = {}
    for _, page in ipairs(NS.Helpers.__pages()) do names[#names + 1] = page.name end
    -- red under: a page file moved in the TOC, or a page left out of NS.FEATURE_PAGES
    assertEqual(table.concat(names, "|"), "General|Chat|Notifications|Floating buttons|Profiles")
end)

-- Each of a page's tabs opened in turn, joined.
local function tabsOf(key)
    local ctx = showPage(key)
    local tabs = {}
    for _, b in ipairs(ctx.__tabLayout.buttons) do
        b:__fire("OnClick")
        tabs[#tabs + 1] = ctx.activeTab
    end
    hidePage(ctx)
    return table.concat(tabs, "|")
end

test("pages: each feature page draws its tabs, in order", function()
    -- red under: a row whose group is misspelled, which opens a tab of its own
    assertEqual(tabsOf("chat"), "Watched chat|Never hidden|Learning")
    assertEqual(tabsOf("notifications"), "General")
    assertEqual(tabsOf("floating"), "General|Ring|Ticker|Tag stack|Broker")
end)

test("pages: General draws Master controls, Ads, Window, Skin and, last, Keybindings", function()
    assertEqual(tabsOf("general"), "Master controls|Ads|Window|Appearance|Keybindings")
end)

test("pages: the fonts of the pickers and of the skin picker wait for a quiet moment after the login", function()
    -- red under: a descriptor without the two idle settings, so that the first page or picker shown starts loading every font
    local _, _, m = T.newAddon()
    local idle = m.LibStub("LibKa0s-Stepper-1.0")
    assertEqual(idle.IdleState("LibKa0s-Options.fonts"), "queued")
    assertEqual(idle.IdleState("LibKa0s-Options.skinPicker"), "queued")
end)
