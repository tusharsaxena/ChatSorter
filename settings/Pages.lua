local _, NS = ...
-- settings/Pages.lua — the feature pages between General and Profiles: Chat (what is read, who is never hidden, learning),
-- Notifications and Floating buttons. Their rows are settings/PageRows.lua's and settings/FloatRows.lua's. Rules, tags and muted players are changed in the window
-- itself, so the settings only lead there.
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

-- ── Chat > Watched chat: the channels by name ────────────────────────────────────────────────

local refused      -- why the last name was not added

local function change(ctx, fn)
    fn()
    H.RefreshPanel(ctx, true)
end

local function addBox(ctx)
    local label = L["Add a channel by name"]
    local box = acquire("EditBox", label)
    -- a name that is not added yet, or was refused, is there again when the page is drawn again; the library refuses in combat
    H.SaveBox(box, { add = true, draftKey = "watch.channels", word = L["Add"], savedWord = L["Added"], onSave = function(text)
        local added, why = PR.AddChannel(text)
        refused = why
        H.RefreshPanel(ctx, true)
        return added
    end })
    H.AttachTooltip(box, label, L["Type a channel's name. Enter or Add adds it, Escape takes it back. It gets a switch of its own, which starts as the opposite of Player channels: with those on it is left out, with those off it is the one that is read."])
    return line(box)
end

-- `own` is whether the channel has a switch of its own already. One the player is only in goes by Player channels until
-- its box is clicked.
local function channelLine(ctx, name, on, own)
    local function locked() return type(H.RefuseInCombat) == "function" and H.RefuseInCombat("write", "watch.channels") end
    local box = acquire("CheckBox", name)
    box:SetValue(on)
    box:SetCallback("OnValueChanged", function(_, _, value)
        if locked() then box:SetValue(on) return end
        change(ctx, function() PR.SetChannel(name, value and true or false) end)
    end)
    H.AttachTooltip(box, name, L["Sorts what is said in this channel."])
    if not own then return line(box) end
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
    H.TextRow(ctx, L["The player channels you are in, and those you added. Untick one to leave it out."], { gapBelow = true })
    local own, all, names = NS.Listen.Channels(), NS.GetSetting("watch.custom"), {}
    local reads = {}
    for _, name in ipairs(NS.Listen.Joined()) do reads[name] = all end
    for name, on in pairs(own) do reads[name] = on end
    for name in pairs(reads) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do scroll:AddChild(channelLine(ctx, name, reads[name], own[name] ~= nil)) end
    if #names == 0 then H.TextRow(ctx, L["You are in no player channel, and have added none."], { fontObject = "GameFontDisable" }) end
end

-- ── Floating buttons: which tags count, a button on each one's tab, and the broker ───────────────────────

local function tagBox(ctx, tag)
    local box = acquire("CheckBox", tag.name)
    box:SetValue(NS.Fresh.Counts(tag.id))
    box:SetCallback("OnValueChanged", function(_, _, value)
        if type(H.RefuseInCombat) == "function" and H.RefuseInCombat("write", "float.skip") then
            box:SetValue(NS.Fresh.Counts(tag.id))
            return
        end
        change(ctx, function() PR.SetTagCounts(tag.id, value and true or false) end)
    end)
    H.AttachTooltip(box, tag.name, L["Counts ads with this tag, and shows them on the floating buttons and the broker."])
    return box
end

-- Draw the tab again when what `read` answers has changed since, as it can from the window, the menu or a command. LOAD-BEARING: the
-- tab's last refresher, since a drawing lets go of the widgets of the others.
local function redrawWhen(ctx, read)
    local was = read()
    ctx.refreshers[#ctx.refreshers + 1] = function()
        if read() ~= was then H.RefreshPanel(ctx, true) end
    end
end

-- The tags that can count, and all of what their boxes say as one text.
local function countable()
    local tags, said = {}, {}
    for _, tag in ipairs(NS.Rules.All("tags")) do
        if not NS.Judge.OnlyAddons(tag.id) then
            tags[#tags + 1] = tag
            said[#said + 1] = tag.id .. " " .. tag.name
        end
    end
    return tags, table.concat(said, "\n")
end

local function tagsThatCount(ctx)
    local scroll = H.EnsureScroll(ctx)
    if not scroll then return end
    H.Section(ctx, L["Tags that count"])
    H.TextRow(ctx, L["An ad counts when one of its tags is ticked. A tag set to Block never does. What other addons print never counts, so a tag that only their lines have is not listed."], { gapBelow = true })
    local tags = countable()
    for i = 1, #tags, 2 do
        scroll:AddChild(tags[i + 1] and line(tagBox(ctx, tags[i]), tagBox(ctx, tags[i + 1])) or line(tagBox(ctx, tags[i])))
    end
    redrawWhen(ctx, function() return (select(2, countable())) end)
end

local function floatPage()
    local before = { [PR.GENERAL] = says(PR.PROFILE_LINE,
        L["Three small buttons for the screen that show what comes in. A left click opens the board, a right click the menu, and you can drag them where you want."]) }
    before[PR.BROKER] = says(PR.PROFILE_LINE,
        L["Titan Panel, ElvUI and other bars can show what is new too. Turn it on in the bar addon, where it is called %s. Tags that count, under General, holds for it as well."]:format(
            L["%s: Ads"]:format(NS.Constants.BRAND)))
    local after = { [PR.GENERAL] = tagsThatCount }
    for tab, key in pairs(PR.FLOAT_TABS) do
        before[tab] = says(PR.PROFILE_LINE)
        after[tab] = function(ctx)
            if key == "ticker" then redrawWhen(ctx, NS.Float.IsJoined) end
            if key == "ticker" and NS.Float.IsJoined() then
                return H.TextRow(ctx, L["The ticker is joined to the ring and moves with it."])
            end
            H.InlineButtonPair(ctx, { text = L["Reset position"], tooltip = L["Moves it back to where it started."],
                onClick = function() NS.Float.ResetPosition(key) end }, nil)
        end
    end
    return before, after
end
local floatBefore, floatAfter = floatPage()

-- ── Chat's Defaults asks first (options-ui-§13): it empties the list of channels, which the player built ─────────

local chatCtx

local function defaultsRefused()
    return type(H.RefuseInCombat) == "function" and H.RefuseInCombat("defaults", "chat") == true
end

StaticPopupDialogs.CHATSORTER_CHAT_DEFAULTS = {
    text         = L["Restore every Chat setting to its default? Your channels by name are removed, the language filter on the window's Tags tab goes back to how it came, and the learning settings change for every profile."],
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
      tip = L["Restore every Chat setting to its default, after a confirmation: the watched chat and the channels by name (removed), who is never hidden, the language filter on the window's Tags tab, and the learning settings, which every profile shares."],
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
          H.InlineButtonPair(ctx, PR.Link("tags"), PR.Link("rules"))
      end } },
    { key = "floating", name = L["Floating buttons"],
      tip = L["Restore every Floating buttons setting on this profile to its default: which of them are on, how they look, when they show, which tags count and what the broker says. They stay where you dragged them."],
      before = floatBefore, after = floatAfter },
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
        -- Shown again, a page keeps what it drew. Which tags count and whether the ticker is joined can have changed since (redrawWhen).
        if page.key == "floating" then ctx.panel:HookScript("OnShow", function() H.RefreshPanel(ctx, false) end) end
        return Settings.RegisterCanvasLayoutSubcategory(mainCategory, ctx.panel, page.name)
    end
end

for _, page in ipairs(NS.FEATURE_PAGES) do
    NS.RegisterOptionsPage(page.key, page.name, builder(page))
end
