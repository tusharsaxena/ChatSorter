local _, NS = ...
-- settings/Pages.lua — the feature pages between General and Profiles: Chat (what is read, who is never hidden, learning),
-- Notifications and Window. Their rows are settings/PageRows.lua's. Rules, tags and muted players are changed in the window
-- itself, so the pages only lead there.
--
-- LOAD-BEARING: after settings/General.lua and before settings/Profiles.lua, because page order is registration order.
local H = NS.Helpers
local L = NS.L
local PR = NS.PageRows

NS.RegisterSchemaRows(PR.rows)

-- Every AceGUI widget made here, painted for this addon's skin (skinning-§3).
local function acquire(kind, label, width)
    local w = H.AceGUI:Create(kind)
    NS.SkinPaintAce(w)
    if kind == "Button" then w:SetText(label) else w:SetLabel(label) end
    w:SetRelativeWidth(width or H.BUTTON_PAIR_REL)
    return w
end

local function line(...)
    local l = H.AceGUI:Create("SimpleGroup")
    l:SetLayout("Flow")
    l:SetFullWidth(true)
    for _, w in ipairs({ ... }) do l:AddChild(w) end
    return l
end

local function says(...)
    local lines = { ... }
    return function(ctx)
        for _, text in ipairs(lines) do H.TextRow(ctx, text, { gapBelow = true }) end
    end
end

local LINKS = {
    board = { L["Open board"], L["Open the window on the board."] },
    rules = { L["Open rules"], L["Open the window on the Rules tab."] },
    tags  = { L["Open tags"], L["Open the window on the Tags tab."] },
    muted = { L["Open muted players"], L["Open the window on the Muted tab."] },
}

local function link(key)
    return { text = LINKS[key][1], tooltip = LINKS[key][2], onClick = function() NS.Tabs.Open(key) end }
end

-- ── Chat > Watched chat: the channels by name ────────────────────────────────────────────────

local refused      -- why the last name was not added

local function change(ctx, fn)
    fn()
    H.RefreshPanel(ctx, true)
end

local function addBox(ctx)
    local label = L["Add a channel by name"]
    local box = acquire("EditBox", label)
    box:SetCallback("OnEnterPressed", function(_, _, text)
        if type(H.RefuseInCombat) == "function" and H.RefuseInCombat("write", "watch.channels") then return end
        local _, why = PR.AddChannel(text)
        refused = why
        H.RefreshPanel(ctx, true)
    end)
    H.AttachTooltip(box, label, L["Type a channel's name and press Enter. It gets a switch of its own, which starts as the opposite of Player channels: with those on it is left out, with those off it is the one that is read."])
    return line(box)
end

local function channelLine(ctx, name, on)
    local function locked() return type(H.RefuseInCombat) == "function" and H.RefuseInCombat("write", "watch.channels") end
    local box = acquire("CheckBox", name)
    box:SetValue(on)
    box:SetCallback("OnValueChanged", function(_, _, value)
        if locked() then box:SetValue(on) return end
        change(ctx, function() PR.SetChannel(name, value and true or false) end)
    end)
    H.AttachTooltip(box, name, L["Sorts what is said in this channel."])
    local remove = acquire("Button", L["Remove"], 0.24)
    remove:SetCallback("OnClick", function()
        if locked() then return end
        change(ctx, function() PR.SetChannel(name, nil) end)
    end)
    H.AttachTooltip(remove, L["Remove"], L["Let this channel go by Player channels again."])
    return line(box, remove)
end

local function channelsByName(ctx)
    local scroll = H.EnsureScroll(ctx)
    if not scroll then return end
    H.Section(ctx, L["Channels by name"])
    scroll:AddChild(addBox(ctx))
    if refused then H.TextRow(ctx, refused) end
    refused = nil      -- said once
    local channels, names = NS.Listen.Channels(), {}
    for name in pairs(channels) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do scroll:AddChild(channelLine(ctx, name, channels[name])) end
    if #names == 0 then H.TextRow(ctx, L["No channel has a switch of its own."], { fontObject = "GameFontDisable" }) end
end

-- ── Chat's Defaults asks first (options-ui-§13): it empties the list of channels, which the player built ─────────

local chatCtx

local function defaultsRefused()
    return type(H.RefuseInCombat) == "function" and H.RefuseInCombat("defaults", "chat") == true
end

StaticPopupDialogs.CHATSORTER_CHAT_DEFAULTS = {
    text         = L["Restore every Chat setting to its default? Your channels by name are removed, and the learning settings change for every profile."],
    button1      = YES,
    button2      = NO,
    timeout      = 0,
    whileDead    = true,
    hideOnEscape = true,
    OnAccept     = function()
        if not defaultsRefused() then H.RestoreDefaults("chat", chatCtx) end
    end,
}

local function confirmChatDefaults()
    if not defaultsRefused() then StaticPopup_Show("CHATSORTER_CHAT_DEFAULTS") end
end

-- ── the pages ────────────────────────────────────────────────────────────────────────────────

--- The feature pages in the order the panel lists them: the page key (its rows' `page`), its name, what its Defaults says,
--- and what its tabs draw besides their rows.
NS.FEATURE_PAGES = {
    { key = "chat", name = L["Chat"],
      tip = L["Restore every Chat setting to its default, after a confirmation: the watched chat and the channels by name (removed), who is never hidden, and the learning settings, which every profile shares."],
      defaults = confirmChatDefaults,
      before = {
          [PR.WATCHED]  = says(PR.PROFILE_LINE, L["Whispers are never read."]),
          [PR.NEVER]    = says(PR.PROFILE_LINE, L["What these players say stays in chat. Your own messages are never hidden."]),
          [PR.LEARNING] = says(PR.ACCOUNT_LINE, L["Chat Sorter looks for public messages that repeat and that no rule matches, and suggests rules for them on the window's Rules tab."]),
      },
      after = { [PR.WATCHED] = channelsByName } },
    { key = "notifications", name = L["Notifications"],
      tip = L["Restore every Notifications setting on this profile to its default: what is shown, the colors, the message on the screen and the sound."],
      before = { [PR.GENERAL] = says(PR.PROFILE_LINE) },
      after = { [PR.GENERAL] = function(ctx)
          H.TextRow(ctx, L["Pick what you want to be told about on the window's Tags and Rules tabs."], { gapBelow = true })
          H.InlineButtonPair(ctx, link("tags"), link("rules"))
      end } },
    { key = "window", name = L["Window"],
      tip = L["Restore every Window setting on this profile to its default: the window's size."],
      before = { [PR.GENERAL] = says(PR.PROFILE_LINE) },
      after = { [PR.GENERAL] = function(ctx)
          H.Section(ctx, L["In the window"])
          H.TextRow(ctx, L["Rules, tags and muted players are changed in the window. They are account-wide: every profile shares them. What chat does with a tag goes with your profile."], { gapBelow = true })
          H.InlineButtonPair(ctx, link("board"), link("rules"))
          H.InlineButtonPair(ctx, link("tags"), link("muted"))
      end } },
}

local function builder(page)
    return function(mainCategory)
        local ctx = H.CreatePanel("ChatSorter" .. page.key .. "Panel", page.name, {
            pageKey = page.key, defaultsButton = true, defaultsTooltip = page.tip,
        })
        if page.key == "chat" then chatCtx = ctx end
        ctx.panel.defaultsOnClick = page.defaults or function() H.RestoreDefaults(page.key, ctx) end
        H.SetRenderer(ctx, function(c)
            H.ClearScroll(c)
            H.RenderTabbedSchema(c, page.key, page.after, nil, { beforeGroup = page.before })
        end)
        return Settings.RegisterCanvasLayoutSubcategory(mainCategory, ctx.panel, page.name)
    end
end

for _, page in ipairs(NS.FEATURE_PAGES) do
    NS.RegisterOptionsPage(page.key, page.name, builder(page))
end
