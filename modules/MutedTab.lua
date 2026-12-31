local _, NS = ...
-- modules/MutedTab.lua — NS.MutedTab, the Muted tab: the players whose messages are neither shown nor listed, for this
-- session or always, how many were stopped, and a way back. The list itself is modules/Store.lua's.
--
-- WHEN IT DRAWS. When the player does something, and every few seconds while it is on the screen (modules/Tabs.lua): a
-- message that is stopped tells nobody.
--
-- LOAD ORDER. After modules/Tabs.lua, which it registers into at FILE SCOPE.
local Tab = {}
NS.MutedTab = Tab

local L = NS.L
local UI, Store = NS.UI, NS.Store

local EVERY_S = 2
local BAR_BOTTOM, HEADER_H, ROW_H = 34, 22, 28
local PAD, GAP, BAR_W = 10, 8, 20
local LONG_W, STOPPED_W, UNDO_W = 100, 130, 80

local HOW_LONG = {
    { "session", L["This session"], L["Until you log out or reload."] },
    { "always", L["Always"], L["On all your characters, until you take it off here."] },
}

local mutes = {}
local newLong = "always"   -- how long the next one that is added is muted
local note                 -- why the last press did nothing, or what it did
local noteOf               -- who was muted when it was said, as one string: it is about them
local pane

NS.World.HoldPage(function(to)
    local was = { note = note, noteOf = noteOf }
    note, noteOf = to and to.note, to and to.noteOf
    return was
end)

local function whoIsMuted()
    local out = {}
    for i, mute in ipairs(Store.Mutes()) do out[i] = mute.key .. (mute.session and "\1" or "\2") end
    table.sort(out)
    return table.concat(out, "\3")
end

-- Say something beside the box, or with nil take it back. It stands until somebody else is muted or not any more, or the
-- tab is left.
local function say(words)
    note, noteOf = words, words and whoIsMuted()
end

-- ── drawing ─────────────────────────────────────────────────────────────────────────────────

local function paintRow(row)
    if row.who then UI.ListRow(row, row.index % 2 == 1, false) end
end

local function createRow(row)
    row.undo = UI.Button(row, UNDO_W, L["Unmute"], function() Tab.Unmute(row.key, row.who) end,
        { tip = L["Their ads are listed again, also those of today."] })
    row.undo:SetPoint("RIGHT", row, "RIGHT", -PAD, 0)
    row.stopped = UI.Label(row, "muted", { justify = "RIGHT" })
    row.stopped:SetPoint("RIGHT", row.undo, "LEFT", -GAP * 2, 0)
    row.stopped:SetWidth(STOPPED_W)
    row.long = UI.Choice(row, HOW_LONG, LONG_W, function(long)
        Store.Mute(row.key, long == "session")
        say(nil)
        Tab.Repaint()
    end)
    row.long:SetPoint("RIGHT", row.stopped, "LEFT", -GAP, 0)
    row.name = UI.Label(row, "heading")
    row.name:SetPoint("LEFT", row, "LEFT", PAD, 0)
    row.name:SetPoint("RIGHT", row.long, "LEFT", -GAP, 0)
    UI.HotRow(row, paintRow)
end

local function bindRow(row, index)
    local mute = mutes[index]
    row.key, row.who, row.index = mute and mute.key, mute and mute.name, index
    if not mute then return end
    UI.SetName(row.name, mute.name, Store.MutedClass(mute.key))
    row.long:Set(mute.session and "session" or "always")
    row.stopped:SetText(tostring(mute.stopped))
    paintRow(row)
end

local function paint()
    if note and noteOf ~= whoIsMuted() then say(nil) end
    mutes = Store.Mutes()
    pane.note:SetText(note or "")
    pane.long:Set(newLong)
    pane.none:SetShown(#mutes == 0 or pane.list == nil)
    if pane.list then pane.list:SetCount(#mutes) end
end

--- Draw the tab again if it is on the screen.
function Tab.Repaint()
    if pane and NS.Tabs.OnScreen("muted") then NS.Tabs.Paint() end
end

-- ── what the player does ────────────────────────────────────────────────────────────────────

--- Mute a player by the name that was typed, for good, or with `brief` for this session. False when it is no name.
--- @param name string
--- @param brief boolean|nil
--- @return boolean
function Tab.Mute(name, brief)
    local ok = Store.Mute((name:gsub("|", " ")), brief == true) and true or false
    if ok then say(nil) end
    Tab.Repaint()
    return ok
end

--- Unmute one of the list, by the mute's key; `name` is for saying so.
function Tab.Unmute(key, name)
    local class = Store.MutedClass(key)
    if Store.Unmute(key) then say(L["%s is not muted any more."]:format(UI.NameWords(name, class))) end
    Tab.Repaint()
end

--- Open the tab with a player's name in the box. Nobody is muted until the player presses Mute.
function Tab.Prefill(name)
    NS.Tabs.Open("muted")
    if not pane then return end
    say(L["Pick how long, then press Mute."])
    pane.name:Fill(name)
    Tab.Repaint()
end

-- ── the tab ─────────────────────────────────────────────────────────────────────────────────

local function buildBar(p)
    local function mute()
        if not p.name.value:find("%S") then return end
        -- for as long as the buttons beside it say
        if Tab.Mute(p.name.value, newLong == "session") then return p.name:Fill("") end
        -- a name that is refused stays, to be put right
        say(L["That is no player's name."])
        Tab.Repaint()
    end
    p.name = UI.Edit(p, { hint = L["Player's name"], onEnter = mute, tip = L["Add the realm after a dash for someone of another realm."] })
    p.name:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -6)
    p.name:SetWidth(200)
    p.mute = UI.Button(p, 60, L["Mute"], mute, { tip = L["Hide everything this player says, in chat and here."] })
    p.long = UI.Choice(p, HOW_LONG, LONG_W, function(long)
        newLong = long
        Tab.Repaint()
    end)
    p.long:SetPoint("LEFT", p.name, "RIGHT", 6, 0)
    p.mute:SetPoint("LEFT", p.long, "RIGHT", 6, 0)
    p.note = UI.Label(p, "muted")
    p.note:SetPoint("LEFT", p.mute, "RIGHT", 10, 0)
    p.note:SetPoint("RIGHT", p, "RIGHT", 0, 0)
end

local function buildHeader(p)
    local head = CreateFrame("Frame", nil, p)
    head:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -BAR_BOTTOM)
    head:SetPoint("TOPRIGHT", p, "TOPRIGHT", -BAR_W, -BAR_BOTTOM)
    head:SetHeight(HEADER_H)
    local texts = {}
    local function word(text, x, width)
        local fs = head:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetWordWrap(false)
        fs:SetText(text)
        fs:SetJustifyH(width == STOPPED_W and "RIGHT" or "LEFT")
        if width then
            fs:SetWidth(width)
            fs:SetPoint("RIGHT", head, "RIGHT", -x, 0)
        else
            fs:SetPoint("LEFT", head, "LEFT", x, 0)
        end
        texts[#texts + 1] = fs
    end
    word(L["Player"], PAD)
    word(L["Messages stopped"], PAD + UNDO_W + GAP * 2, STOPPED_W)
    word(L["How long"], PAD + UNDO_W + GAP * 3 + STOPPED_W, #HOW_LONG * LONG_W)
    NS.Skin.SortHeaderBar(head, { texts = texts, arrows = {} })
end

local function build(p)
    pane = p
    p:HookScript("OnHide", function() say(nil) end)
    buildBar(p)
    buildHeader(p)
    local host = CreateFrame("Frame", nil, p)
    host:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -BAR_BOTTOM - HEADER_H)
    host:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
    p.list = NS.MakeList(host, { rowHeight = ROW_H, create = createRow, bind = bindRow })
    p.none = UI.Label(host, "muted", { font = "GameFontHighlight", justify = "CENTER", wrap = true })
    p.none:SetPoint("LEFT", host, "LEFT", 20, 0)
    p.none:SetPoint("RIGHT", host, "RIGHT", -20, 0)
    p.none:SetText(p.list and L["Nobody is muted. Press Mute beside an ad on the board, or type a name above."]
        or L["%s, so the muted players cannot be listed."]:format(NS.LIBKA0S_MISSING))
end

local function footer()
    local stopped = 0
    for _, mute in ipairs(mutes) do stopped = stopped + mute.stopped end
    return #mutes == 1 and L["1 player muted"] or L["%d players muted"]:format(#mutes),
        stopped == 1 and L["1 message stopped"] or L["%d messages stopped"]:format(stopped)
end

NS.Tabs.Register("muted", {
    label = L["Muted"], tip = L["Players whose messages you do not want to see at all."],
    build = build, paint = paint, footer = footer, every = EVERY_S,
})
