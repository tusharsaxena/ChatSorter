local ownName, NS = ...
-- modules/RuleMenu.lua — NS.RuleMenu, what is under More on the Rules tab: everything about a rule or a list that is rarely
-- needed, and under a line the pages and lists beside the rules. It also has the menus of the rule's tags, channels and addons.
--
-- LOAD ORDER. After modules/RulesTab.lua and modules/RuleDraft.lua, which it takes at FILE SCOPE.
local Menu = {}
NS.RuleMenu = Menu

local Tab, Draft = NS.RulesTab, NS.Draft
local L = NS.L

-- What each part of the rule's sentence begins with, `addon` in place of `first` after the addons it looks at.
local CAPTIONS = { first = L["If it says any of"], addon = L["and says any of"], more = L["and any of"], none = L["but not"] }

--- What a row of words begins with: `row` is its number or "none".
function Menu.CaptionOf(d, row)
    if row == "none" then return CAPTIONS.none end
    return row > 1 and CAPTIONS.more or d.item.source and CAPTIONS.addon or CAPTIONS.first
end

-- A row that changes the open draft; `fn(d)` as for Tab.Do.
local function doing(fn) return function() Tab.Do(fn) end end

-- ── ready-made lists ────────────────────────────────────────────────────────────────────────

--- Whether a word of a rule names this list, or the price, however it is typed: a rule finds a list the same way.
function Menu.Names(term, id)
    local name = NS.RuleText.ListName(term)
    if not name then return false end
    if NS.Rules.MeansPrice(name) then return id == NS.Rules.PRICE end
    local list = NS.Rules.Get("lists", name)
    return list ~= nil and list.id == id
end

-- The place of a list in a row of the open draft, or nil.
local function placeOf(row, id)
    local d = Tab.Current()
    for i, word in ipairs(d and Draft.Row(d, row) or {}) do if Menu.Names(word, id) then return i end end
end

local function listRow(row, id, tip)
    return { value = id, label = id, keepOpen = true, tooltip = tip,
        selected = function() return placeOf(row, id) ~= nil end,
        onClick = doing(function(d)
            local at = placeOf(row, id)
            if at then Draft.RemoveWord(d, row, at) else Draft.AddWord(d, row, "{" .. id .. "}") end
            return true
        end) }
end

-- The ready-made lists and the price, each a tick that adds it to the row or takes it out.
local function listRows(row)
    local out = { listRow(row, NS.Rules.PRICE, NS.UI.PRICE_TIP) }
    for _, list in ipairs(NS.Rules.All("lists")) do
        if not NS.Rules.MeansPrice(list.id) then out[#out + 1] = listRow(row, list.id, table.concat(list.words, ", ")) end
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

-- Which part of the sentence the list goes to. Two that begin alike are told apart by their first word.
local function partRows(d)
    local out = {}
    local function part(row)
        local word, caption = Draft.Row(d, row)[1], Menu.CaptionOf(d, row)
        out[#out + 1] = { value = row, label = word and ("%s %s"):format(caption, word) or caption, submenu = listRows(row) }
    end
    if d.view == "builder" then
        for i = 1, Draft.Rows(d) do part(i) end
    end
    part("none")
    return out
end

-- ── tags, channels and addons ───────────────────────────────────────────────────────────────

--- The tags as ticks, a suggestion's that is still to be made first, and a way to make one under them.
function Menu.TagRows()
    local d = Tab.Current()
    if not d then return {} end
    local out, tags = {}, {}
    if d.offered then tags[1] = Draft.NewTag(d.offered) end
    for _, tag in ipairs(NS.Rules.All("tags")) do tags[#tags + 1] = tag end
    for i, tag in ipairs(tags) do
        local r, g, b = NS.UI.TagColor(tag)
        out[i] = { value = tag.id, label = tag.name, keepOpen = true, color = { r, g, b },
            selected = function()
                local now = Tab.Current()
                return now ~= nil and Draft.HasTag(now, tag.id)
            end,
            onClick = doing(function(now) Draft.FlipTag(now, tag.id) return true end) }
    end
    -- another rule may be open by the time it has a name
    return NS.TagsTab.AddNewRow(out, function(id)
        Tab.Do(function(now)
            if now.key == d.key and not Draft.HasTag(now, id) then Draft.FlipTag(now, id) end
            return true
        end)
    end)
end

-- Whether a value stands in a list of the open rule's, its channels or its addons.
local function holds(field, value)
    local d = Tab.Current()
    for _, v in ipairs(d and d.item[field] or {}) do if v == value then return true end end
    return false
end

--- The channels as ticks, everywhere first.
function Menu.ChannelRows()
    local d = Tab.Current()
    if not d then return {} end
    local out = { { value = "all", label = L["All watched channels"], radio = true, keepOpen = true,
        selected = function()
            local now = Tab.Current()
            return now ~= nil and now.item.channels == nil
        end,
        onClick = doing(function(now) Draft.FlipChannel(now, nil) return true end) } }
    for _, key in ipairs(NS.Board.ChannelKeys(d.item.channels)) do
        out[#out + 1] = { value = key, label = NS.Board.ChannelNames({ key }), keepOpen = true,
            selected = function() return holds("channels", key) end,
            onClick = doing(function(now) Draft.FlipChannel(now, key) return true end) }
    end
    return out
end

--- The most addons one menu lists by itself; more go into menus of so many each, since a menu does not scroll.
Menu.MOST = 20

-- The folders of the addons that are loaded, of those with lines on the board and of those the rule names, by name.
local function addonNames(d)
    local out, has = {}, { [ownName] = true }
    local function take(name)
        if name and not has[name] then out[#out + 1], has[name] = name, true end
    end
    for _, addon in ipairs(NS.Compat.LoadedAddOns()) do take(addon.name) end
    for name in pairs(NS.Store.Addons()) do take(name) end
    for _, name in ipairs(d.item.addons or {}) do take(name) end
    table.sort(out, function(a, b)
        local x, y = a:lower(), b:lower()
        if x ~= y then return x < y end
        return a < b
    end)
    return out
end

--- The addons as ticks, any of them first.
function Menu.AddonRows()
    local d = Tab.Current()
    if not d then return {} end
    local out = { { value = "any", label = L["Any addon"], radio = true, keepOpen = true,
        selected = function()
            local now = Tab.Current()
            return now ~= nil and now.item.addons == nil
        end,
        onClick = doing(function(now) Draft.FlipAddon(now, nil) return true end) } }
    local names, into = addonNames(d), out
    for i, name in ipairs(names) do
        if #names > Menu.MOST and i % Menu.MOST == 1 then
            into = {}
            out[#out + 1] = { value = i, label = L["%s to %s"]:format(name, names[math.min(i + Menu.MOST - 1, #names)]), submenu = into }
        end
        into[#into + 1] = { value = name, label = name, keepOpen = true,
            selected = function() return holds("addons", name) end,
            onClick = doing(function(now) Draft.FlipAddon(now, name) return true end) }
    end
    return out
end

-- ── the rule that is open ───────────────────────────────────────────────────────────────────

-- Asking for the pattern of a rule of words makes one; it is not saved yet, and until then the way back is open.
local function setView(view)
    Tab.Do(function(d)
        local isRegex = d.item.cond.regex ~= nil
        if view == "regex" and not isRegex then return Draft.ToRegex(d) end
        if view ~= "regex" and isRegex then
            local ok, err = Draft.ToWords(d)
            if not ok then return nil, err end
        end
        Draft.SetView(d, view)
        return true
    end)
end

local VIEWS = {
    { "builder", L["Edit as words"], L["Click the rule together."] },
    { "text", L["Edit as text"], L["The same rule as one line of text."] },
    { "regex", L["Edit as regex"], L["A pattern, for what words cannot say. A rule of words is turned into one; after you save it there is no way back."] },
}

local function rename()
    Tab.Do(function(d) d.naming = true return true end)
    local p = Tab.Page("edit")
    if p then p.name:SetFocus() end
end

-- What only a rule for players has: channels, and an alert.
local function playerRows(out, d)
    out[#out + 1] = { value = "where", label = L["Only in some channels"], submenu = Menu.ChannelRows(), tooltip = L["The channels this rule looks at."] }
    local id = d.item.id
    out[#out + 1] = { value = "alert", label = L["Alert me"], keepOpen = true, disabled = d.new ~= nil,
        tooltip = L["Tell me about ads this rule matches. It works at once, for a rule that is saved."],
        selected = function() return id ~= nil and NS.Judge.RuleAlert(id) == true end,
        onClick = function() NS.Judge.SetRuleAlert(id, not NS.Judge.RuleAlert(id)) end }
end

local function ruleRows(out, d)
    for _, view in ipairs(VIEWS) do
        if view[1] ~= d.view then
            out[#out + 1] = { value = view[1], label = view[2], tooltip = view[3], onClick = function() setView(view[1]) end }
        end
    end
    if d.view == "builder" then
        out[#out + 1] = { value = "row", label = L["Add a row: and any of"], tooltip = L["Another row of words. The message has to have one of each row."],
            onClick = doing(function(now) Draft.AddRow(now) return true end) }
    end
    if d.view ~= "text" then
        out[#out + 1] = { value = "list", label = L["Use a word list"], submenu = partRows(d),
            tooltip = L["Add a ready-made list, with short names and misspellings in it."] }
    end
    if not d.item.source then playerRows(out, d) end
    if not (d.new or d.naming) then
        out[#out + 1] = { value = "rename", label = L["Rename"], tooltip = L["Give this rule another name."], onClick = rename }
    end
end

local function savedRows(out, d)
    local item = not d.new and NS.Rules.Get(d.kind, d.item.id)
    if not item then return end
    if item.shipped and item.changed then
        out[#out + 1] = { value = "reset", label = L["Reset to default"], tooltip = L["Put it back to how it came with the addon."], onClick = Tab.Reset }
    end
    out[#out + 1] = { value = "remove", label = d.kind == "lists" and L["Remove list"] or L["Remove rule"], tooltip = L["Take it out of the list."],
        onClick = Tab.Remove }
end

-- ── beside the rules ────────────────────────────────────────────────────────────────────────

local function removedRows()
    local out = {}
    for i, item in ipairs(NS.Rules.Removed(Tab.Kind())) do
        out[i] = { value = item.id, label = Tab.NameOf(item), onClick = function() Tab.PutBack(item.id) end }
    end
    return out
end

local function pageRow(name, label, tip)
    return { value = name, label = label, tooltip = tip, onClick = function() Tab.SetPage(name) end }
end

local function otherRows(out)
    if #out > 0 then out[#out + 1] = { divider = true } end
    local removed = removedRows()
    if #removed > 0 then
        out[#out + 1] = { value = "removed", label = L["Put back"], submenu = removed, tooltip = L["What came with the addon and you removed."] }
    end
    if Tab.Kind() == "rules" then
        out[#out + 1] = { value = "lists", label = L["Word lists"], onClick = function() Tab.SetKind("lists") end,
            tooltip = L["The ready-made lists: words that mean the same, with short names and misspellings. A rule uses one by its name."] }
    end
    out[#out + 1] = pageRow("suggest", L["Suggestions"], L["Messages that keep coming and that no rule matches, each with a rule that would."])
    out[#out + 1] = pageRow("import", L["Import rules"], L["Take over rules, tags and lists from a string. You see what will change first."])
    out[#out + 1] = pageRow("export", L["Export rules"], L["Your rules, tags and lists as one string, to keep or to give away."])
end

--- What stands under More right now, as NS.ContextMenu's rows.
function Menu.Rows()
    local out, d = {}, Tab.Current()
    if d then
        if d.kind == "rules" then ruleRows(out, d) end
        savedRows(out, d)
    end
    otherRows(out)
    return out
end

function Menu.Open(button) NS.ContextMenu(button, Menu.Rows()) end
function Menu.OpenTags(button) NS.ContextMenu(button, Menu.TagRows()) end
function Menu.OpenChannels(button) NS.ContextMenu(button, Menu.ChannelRows()) end
function Menu.OpenAddons(button) NS.ContextMenu(button, Menu.AddonRows()) end
