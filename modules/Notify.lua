local _, NS = ...
-- modules/Notify.lua — NS.Notify, what the player is told about: warnings, things they want, addon messages and new
-- suggestions. It holds them, counts what is new and tells what shows them: the dots on the minimap button
-- (modules/NotifyDots.lua), the list (modules/NotifyList.lua), the toast (modules/NotifyToast.lua), the launcher's text and the broker's (modules/Broker.lua).
-- docs/data-flow.md, "Notifications".
--
-- RAISING IS LIGHT. It may come from inside the client's chat code, so it only notes the line and starts a timer; everything
-- that came until it fires is one draw.
--
-- Nothing is saved: it lasts for the session. The switches and colors are `profile.notify`.
--
-- LOAD ORDER. After core/Bus.lua (its bus target) and core/ChatSorter.lua (NS.STAND_UP, NS.STAND_DOWN), at FILE SCOPE.
local Notify = {}
NS.Notify = Notify

local L = NS.L

--- The kinds, in the order the list shows them.
Notify.KINDS = { "warning", "wanted", "addon", "suggestion" }
Notify.NAMES = {
    warning = L["Warnings"], wanted = L["Things you want"], addon = L["Addon messages"], suggestion = L["Suggestions"],
}

--- How long the same ad raises nothing more, in seconds.
Notify.AGAIN_S = 30 * 60
Notify.DRAW_S = 0.2     -- how long what was raised waits, so that a burst is one draw
Notify.MOST = 50        -- how many of a kind are held; the oldest goes first

-- kind -> key -> { kind, key, seq, new, n, row, rule, tag, suggestion, addon, text, color }. `new` is how much of it the
-- player has not seen, `n` how much there was in all. `mark` is the demo it is from, nil for a real one.
local held = { warning = {}, wanted = {}, addon = {}, suggestion = {} }
local seq = 0
local alerted, alertedCount = {}, 0      -- a wanted entry's key -> when it was raised
local toasts = {}                        -- the wanted entries of this moment
local timer

-- Each world has its own (core/World.lua). `toasts` is for both: a real ad that comes during a demo still shows.
NS.World.Hold(function(to)
    local was = { held = held, alerted = alerted, alertedCount = alertedCount }
    to = to or { held = { warning = {}, wanted = {}, addon = {}, suggestion = {} }, alerted = {}, alertedCount = 0 }
    held, alerted, alertedCount = to.held, to.alerted, to.alertedCount
    return was
end)

-- ---------------------------------------------------------------------------------------------
-- THE SWITCHES
-- ---------------------------------------------------------------------------------------------

function Notify.IsOn(kind) return NS.db.profile.notify[kind] == true end

--- A kind's color.
--- @return number, number, number
function Notify.Color(kind)
    local c = NS.db.profile.notify[kind .. "Color"]
    return c[1], c[2], c[3]
end

--- An entry's own color: what it was raised with, else its tag's, else its kind's.
--- @return number, number, number
function Notify.ColorOf(entry)
    if entry.color then return entry.color[1], entry.color[2], entry.color[3] end
    local tag = entry.tag and NS.Rules.Get("tags", entry.tag)
    if tag then return NS.UI.TagColor(tag) end
    return Notify.Color(entry.kind)
end

-- ---------------------------------------------------------------------------------------------
-- COUNTING
-- ---------------------------------------------------------------------------------------------

--- How many of a kind the player has not seen. Addon messages count each message, the others each line.
function Notify.Count(kind)
    local n = 0
    for _, entry in pairs(held[kind]) do n = n + entry.new end
    return n
end

function Notify.Total()
    local n = 0
    for _, kind in ipairs(Notify.KINDS) do n = n + Notify.Count(kind) end
    return n
end

-- Whether what an entry is about is not there any more: the ad, the player who was muted, the rule, the suggestion.
local function isGone(entry, open)
    if entry.row then
        local row = NS.Store.Get(entry.row)
        return row == nil or (row.sender ~= nil and NS.Store.IsMuted(row.sender))
    end
    if entry.suggestion then return not open[entry.suggestion] end
    return entry.rule ~= nil and NS.Rules.Get("rules", entry.rule) == nil
end

-- A kind that is off holds nothing. It is asked here, at every draw, since it may have been switched off while a demo or
-- the addon's own switch kept what it held out of reach.
local function tidy(kind)
    if not Notify.IsOn(kind) then held[kind] = {} return end
    local open = {}
    if kind == "suggestion" and next(held.suggestion) then
        for _, s in ipairs(NS.Learn.Suggestions()) do open[s.id] = true end
    end
    for key, entry in pairs(held[kind]) do
        if isGone(entry, open) then held[kind][key] = nil end
    end
end

local function newestFirst(a, b) return a.seq > b.seq end

--- The entries of a kind, the newest first, without those that lead nowhere any more.
function Notify.Entries(kind)
    tidy(kind)
    local out = {}
    for _, entry in pairs(held[kind]) do out[#out + 1] = entry end
    table.sort(out, newestFirst)
    return out
end

-- ---------------------------------------------------------------------------------------------
-- SHOWING
-- ---------------------------------------------------------------------------------------------

local function paintCounts()
    NS.NotifyDots.Paint()
    NS.Float.PaintAlerts()
    NS.Broker.Paint()
    local object = NS.Launcher:Object()
    if not object then return end
    local n = NS.IsStoodDown() and 0 or Notify.Total()
    local text = n > 0 and tostring(n) or nil
    if object.text ~= text then object.text = text end
end

local function draw()
    for _, kind in ipairs(Notify.KINDS) do tidy(kind) end
    paintCounts()
    NS.NotifyList.Repaint()
end

local function onTimer()
    timer = nil
    draw()
    local now = toasts
    toasts = {}
    for _, entry in ipairs(now) do NS.NotifyToast.Offer(entry) end
end

local function drawSoon()
    if not timer then timer = NS.addon:ScheduleTimer(onTimer, Notify.DRAW_S) end
end

NS.World.AFTER_TURN[#NS.World.AFTER_TURN + 1] = draw

--- The player has seen a kind: its dot goes. Its lines stay in the list.
function Notify.Seen(kind)
    if Notify.Count(kind) == 0 then return end
    for _, entry in pairs(held[kind]) do entry.new = 0 end
    paintCounts()
end

--- The player has the board before them: what addons print counts as seen there, as the ads do (modules/Fresh.lua). With
--- `rows`, only the addons among them, which is what another pick on the open board lists.
function Notify.SeenOnBoard(rows)
    if Notify.Count("addon") == 0 then return end
    if not rows then return Notify.Seen("addon") end
    local any = false
    for _, row in ipairs(rows) do
        local entry = row.addon and held.addon[row.addon]
        if entry and entry.new > 0 then entry.new, any = 0, true end
    end
    if any then paintCounts() end
end

--- Take everything out.
function Notify.Clear()
    for _, kind in ipairs(Notify.KINDS) do held[kind] = {} end
    toasts = {}
    draw()
end

--- Go by the switches and colors as they are now. Called after one of them or the profile changed.
function Notify.Sync()
    if NS.IsStoodDown() then return end
    if not Notify.IsOn("wanted") then toasts = {} end
    NS.NotifyToast.Sync()
    draw()
end

-- ---------------------------------------------------------------------------------------------
-- RAISING
-- ---------------------------------------------------------------------------------------------

-- Whether this may alert again, and the note that it does.
local function isDue(key)
    local now = NS.Compat.ServerTime()
    local last = alerted[key]
    if last and now - last < Notify.AGAIN_S then return false end
    if not last then alertedCount = alertedCount + 1 end
    alerted[key] = now
    if alertedCount > 500 then
        alertedCount = 0
        for other, at in pairs(alerted) do
            if now - at >= Notify.AGAIN_S then alerted[other] = nil else alertedCount = alertedCount + 1 end
        end
    end
    return true
end

local function dropOldest(kind)
    local n, oldest = 0, nil
    for _, entry in pairs(held[kind]) do
        n = n + 1
        if not oldest or entry.seq < oldest.seq then oldest = entry end
    end
    if n > Notify.MOST then held[kind][oldest.key] = nil end
end

local FIELDS = { "row", "rule", "suggestion", "addon", "tag", "text", "color" }

-- Enter it as a new line, or as more of one there is, on top of the others.
local function note(kind, key, what)
    local n = what.n or 1
    local new = what.seen and 0 or n
    local entry = held[kind][key]
    if entry then
        entry.new = what.n and entry.new + new or new
        entry.n = entry.n + n
    else
        entry = { kind = kind, key = key, new = new, n = n, mark = NS.World.Mark() }
        held[kind][key] = entry
    end
    for _, field in ipairs(FIELDS) do entry[field] = what[field] end
    seq = seq + 1
    entry.seq = seq
    return entry
end

--- Tell the player about something. `what` is { key, n } and what it is about: { row } an ad's id, { rule }, { suggestion }
--- or { addon }, with { tag } or { color = { r, g, b } } for a color of its own and { text } where the rest says nothing.
--- With { seen = true } it goes into the list and is not counted as new.
--- The same `key` is the same line. False while the kind or the addon is off, or for an ad that alerted a short while ago.
function Notify.Raise(kind, what)
    if NS.IsStoodDown() or not Notify.IsOn(kind) then return false end
    local key = what.key or what.row or what.text
    if kind == "wanted" and not isDue(key) then return false end
    local entry = note(kind, key, what)
    dropOldest(kind)
    if kind == "wanted" then toasts[#toasts + 1] = entry end
    drawSoon()
    return true
end

--- An ad with a tag or rule the player asked for (modules/Listen.lua). `verdict` is the judge's.
function Notify.Wanted(verdict)
    Notify.Raise("wanted", { row = verdict.row, tag = verdict.alert, rule = verdict.alertRule })
end

-- What an addon says when something went wrong, in English; and what it says when nothing did, which is taken out first.
local ERRORS = { "%f[%a]errors?%f[%A]", "%f[%a]failed%f[%A]", "%f[%a]failures?%f[%A]", "%f[%a]exception%f[%A]", "could not",
                 "couldn't", "unable to", "attempt to %a+ ", "nil value", "%.lua:%d+", "stack traceback" }
local FINE = { "%f[%w]no errors?%f[%A]", "%f[%w]0 errors?%f[%A]", "without errors?%f[%A]", "without any errors?%f[%A]",
               "%f[%w]0 failed%f[%A]", "%f[%w]no failures?%f[%A]", "%f[%w]0 failures?%f[%A]" }

--- Whether a line an addon printed looks like an error. It reads English words and Lua's own. modules/AddonLines.lua asks it
--- within a frame's time, since a batch may be long.
function Notify.LooksLikeError(raw)
    local text = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", ""):lower()
    for _, words in ipairs(FINE) do text = text:gsub(words, " ") end
    for _, words in ipairs(ERRORS) do
        if text:find(words) then return true end
    end
    return false
end

-- A line that looks like an error is a warning and nothing else, whether it went out of chat or not.
-- With the board on the screen it is seen as it comes, but for one that shows a demo's rows and not these.
local function onAddonLines(_, batch)
    local behind = NS.World.Demo() and not NS.World.Kind()
    local seen = not behind and NS.Board.OnScreen()
    for _, id in ipairs(batch.rows) do
        local row, taken = NS.Store.Get(id), batch.lines[id]
        if row and batch.errors[id] then
            Notify.Raise("warning", { row = id })
        elseif row and taken then
            Notify.Raise("addon", { key = row.addon, addon = row.addon, n = taken, seen = seen })
        end
    end
end

local function onRuleStopped(_, id) Notify.Raise("warning", { key = "rule " .. id, rule = id }) end

local function onSuggestions(_, id)
    if id then
        Notify.Raise("suggestion", { key = id, suggestion = id })
    elseif next(held.suggestion) then
        drawSoon()      -- one may have been answered
    end
end

-- More than one row changed, as when a player was muted or old ads were taken out, or one is gone.
local function onRowsChanged(_, id)
    if (not id or not NS.Store.Get(id)) and (next(held.wanted) or next(held.warning)) then drawSoon() end
end

Notify.__ev = NS.NewBusTarget()
if Notify.__ev then
    Notify.__ev:RegisterMessage(NS.MSG.ADDON_LINES, onAddonLines)
    Notify.__ev:RegisterMessage(NS.MSG.RULE_STOPPED, onRuleStopped)
    Notify.__ev:RegisterMessage(NS.MSG.SUGGESTIONS_CHANGED, onSuggestions)
    Notify.__ev:RegisterMessage(NS.MSG.ROWS_CHANGED, onRowsChanged)
end

-- ---------------------------------------------------------------------------------------------
-- WHAT AN ENTRY SAYS AND WHERE IT LEADS
-- ---------------------------------------------------------------------------------------------

local function suggestionName(id)
    for _, s in ipairs(NS.Learn.Suggestions()) do if s.id == id then return s.name end end
end

--- An entry in words.
function Notify.Words(entry)
    if entry.row then
        local row = NS.Store.Get(entry.row)
        if not row then return "" end
        local look = NS.Board.Look(row)
        return NS.UI.NameWords(look.name, NS.UI.ClassOf(row)) .. ": " .. look.line
    end
    if entry.addon then
        return (entry.n == 1 and L["%s: 1 message"] or L["%s: %d messages"]):format(entry.addon, entry.n)
    end
    if entry.suggestion then return suggestionName(entry.suggestion) or "" end
    local rule = entry.rule and NS.Rules.Get("rules", entry.rule)
    if rule then return L["%s was switched off: its pattern is too slow"]:format(rule.name) end
    return entry.text or ""
end

--- Open what an entry is about: the ad on the board, the addon's lines, the rule, or the suggestions.
function Notify.Open(entry)
    if entry.row then
        if not NS.Board.Reveal(entry.row) then NS.Print(L["That message is not on the board any more."]) end
    elseif entry.addon then
        NS.Board.ShowAddon(entry.addon)
    elseif entry.suggestion then
        NS.Suggest.SetView("open")
        NS.RulesTab.OpenPage("suggest")
    elseif entry.rule then
        NS.RulesTab.OpenRule(entry.rule)
    end
end

--- The broker's tooltip: a line for each kind with something new (core/LauncherSetup.lua).
function Notify.TooltipLines(tt)
    for _, kind in ipairs(Notify.KINDS) do
        local n = Notify.Count(kind)
        if n > 0 then tt:AddLine(L["%s: %d"]:format(Notify.NAMES[kind], n), Notify.Color(kind)) end
    end
end

-- ---------------------------------------------------------------------------------------------
-- ON AND OFF. What was held stays for the session and is shown again.
-- ---------------------------------------------------------------------------------------------

NS.STAND_UP[#NS.STAND_UP + 1] = function()
    if Notify.Total() > 0 then drawSoon() end
end

-- The dots, the list and the toasts are taken down by their own files' steps. The timer goes with the stand-down's.
NS.STAND_DOWN[#NS.STAND_DOWN + 1] = function()
    timer, toasts = nil, {}
    paintCounts()
end
