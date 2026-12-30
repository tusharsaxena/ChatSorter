local _, NS = ...
-- settings/Pages.lua — the feature pages between General and Profiles: Chat, Notifications and Window. Each
-- is a shell: one tab saying what the page will hold, with no setting that does nothing.
--
-- LOAD-BEARING: after settings/General.lua and before settings/Profiles.lua, because page order is
-- registration order.
local H = NS.Helpers
local L = NS.L

--- The feature pages in the order the panel lists them: the page key (its rows' `page`), its name and
--- the sentence its one tab shows.
NS.FEATURE_PAGES = {
    { key = "chat",          name = L["Chat"],
      about = L["Which chat is read, and who is never hidden."] },
    { key = "notifications", name = L["Notifications"],
      about = L["What the minimap button tells you about, and how."] },
    { key = "window",        name = L["Window"],
      about = L["How the Chat Sorter window lists messages."] },
}

local function renderShell(page)
    return function(ctx)
        H.TextRow(ctx, page.about)
        H.TextRow(ctx, L["There is nothing to set here in this version yet."])
    end
end

local function builder(page)
    local tabs = { tabs = { { key = "General", label = L["General"], render = renderShell(page) } } }
    return function(mainCategory)
        local ctx = H.CreatePanel("ChatSorter" .. page.key .. "Panel", page.name, {
            pageKey = page.key, defaultsButton = false,
        })
        H.SetRenderer(ctx, function(c)
            H.ClearScroll(c)
            H.RenderTabbedSchema(c, page.key, nil, nil, tabs)
        end)
        return Settings.RegisterCanvasLayoutSubcategory(mainCategory, ctx.panel, page.name)
    end
end

for _, page in ipairs(NS.FEATURE_PAGES) do
    NS.RegisterOptionsPage(page.key, page.name, builder(page))
end
