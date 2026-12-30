local addonName, NS = ...
-- modules/Probe.lua — `/cs probe`: what this client does with chat, asked before the code that hides chat
-- is written. The owner runs it once on each client (docs/forever-probes.md, docs/retail-probes.md) and the
-- record is read out of the saved file.
--
--   /cs probe           step 1: the client, the loaded chat addons, the channels, which functions exist
--   /cs probe lines     step 2: writes five test lines, takes them out again, then asks if any is still seen
--   /cs probe seen yes  the answer to that question (or no)
--   /cs probe watch     step 3: ten minutes of ordinary play; counts what kind of line each one was
--
-- WHAT IS NEVER KEPT. The watch keeps counts only: no text, no sender, and a whisper is counted as
-- "private" and nothing more. The test lines are this addon's own. A secret value is saved as the word
-- "secret".
--
-- WHERE IT LIVES. ChatSorterDB.global.probe = { main, lines, watch }, each a short list, newest last
-- (debug-logging-§15). A profile reset does not touch it. Every record is in the store from its first
-- moment and filled in place, so a /reload half way through keeps what there was; `state` says how far
-- it got.

NS.Probe = {}
local P = NS.Probe
local L = NS.L
local Compat = NS.Compat

local KEEP = 5                 -- records kept per list
local STACK_KEPT = 1500        -- characters of a test line's call stack
local ERRORS_KEPT = 20         -- a watch could raise on every line
P.WATCH_SECONDS = 600

-- ── Turning an answer into something that can be saved ─────────────────────────────────────────

--- `v` as saved: a secret as the word "secret", nil as "nil", anything that is not a plain string, number
--- or boolean as its type in brackets.
function P.Clean(v)
    if Compat.IsSecret(v) then return "secret" end
    local kind = type(v)
    if kind == "string" or kind == "boolean" then return v end
    if kind == "number" then return (v ~= v or v == math.huge or v == -math.huge) and "not a number" or v end
    return kind == "nil" and "nil" or "<" .. kind .. ">"
end
local clean = P.Clean

local function cleanList(...)
    local out = {}
    for i = 1, select("#", ...) do out[i] = clean((select(i, ...))) end
    return out
end

local function cleanFields(t)
    if type(t) ~= "table" then return clean(t) end
    local out = {}
    for k, v in pairs(t) do
        if not Compat.IsSecret(k) and type(k) == "string" then out[k] = clean(v) end
    end
    return out
end

-- What a client function answers, as a list; "absent" or { error = message } instead of one.
local function answer(name, ...)
    local fn = Compat.Resolve(name)
    if type(fn) ~= "function" then return "absent" end
    local function take(ok, ...)
        if ok then return cleanList(...) end
        return { error = clean((...)) }
    end
    return take(pcall(fn, ...))
end

-- ── The store ──────────────────────────────────────────────────────────────────────────────────

local function records(list)
    local g = NS.db.global
    g.probe = g.probe or {}
    g.probe[list] = g.probe[list] or {}
    return g.probe[list]
end

--- A new record, saved at once: the callers go on filling this same table.
local function newRecord(list)
    local at = answer("date", "%Y-%m-%d %H:%M:%S")
    local record = {
        at = type(at) == "table" and at[1] or at,
        addon = NS.Version(),
        client = Compat.ClientKey() or "unknown",
        build = answer("GetBuildInfo"),
        inInstance = Compat.IsInInstance(),
        inCombat = Compat.InCombatLockdown(),
        state = "running",
        errors = {},
    }
    local rows = records(list)
    rows[#rows + 1] = record
    while #rows > KEEP do table.remove(rows, 1) end
    return record
end

-- Run one part. A part that raises is saved as its error, and the rest still run.
local function guarded(record, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and #record.errors < ERRORS_KEPT then record.errors[#record.errors + 1] = clean(err) end
end

-- ── Step 1: /cs probe ──────────────────────────────────────────────────────────────────────────

-- Addons that draw chat, change it or want /cs, whose names do not have the word in them.
local CHAT_ADDONS = {
    ["Prat-3.0"] = true, WIM = true, Glass = true, ElvUI = true, EllesmereUI = true, CombatStatus = true,
    Chattynator = true, ls_Glass = true,
}

local function chatAddons()
    local out = {}
    for _, addon in ipairs(Compat.LoadedAddOns()) do
        local name = clean(addon.name)
        if CHAT_ADDONS[name] or tostring(name):lower():find("chat", 1, true) then out[name] = clean(addon.version) end
    end
    return out
end

local function channels()
    local joined = Compat.JoinedChannels()
    if joined == nil then return "absent" end
    local out = {}
    for i, c in ipairs(joined) do
        local id = clean(c.id)
        out[i] = { id = id, name = clean(c.name), disabled = clean(c.disabled), info = cleanFields(c.info),
                   shown = type(id) == "number" and answer("GetChannelName", id) or "not asked" }
    end
    return out
end

-- Everything the addon is planned to call, so a missing one is known before the code that needs it.
local FUNCTIONS = {
    "hooksecurefunc", "debugstack", "issecretvalue", "canaccessvalue", "EnumerateFrames",
    "FCF_IsChatWindowIndexActive", "GetChannelList", "GetChannelName", "EnumerateServerChannels", "IsGuildMember",
    "UnitInParty", "UnitInRaid", "UnitIsUnit", "GetPlayerInfoByGUID", "PlaySound",
    "ChatFrameUtil.AddMessageEventFilter", "ChatFrameUtil.RemoveMessageEventFilter",
    "ChatFrameUtil.ImportAllListsToHash", "ChatFrameUtil.SendTell", "ChatFrameUtil.OpenChat",
    "C_ChatInfo.GetChannelInfoFromIdentifier", "C_ChatInfo.IsChatLineCensored", "C_ChatInfo.InChatMessagingLockdown",
    "C_PartyInfo.InviteUnit", "C_FriendList.IsFriend", "C_BattleNet.GetAccountInfoByGUID", "C_Timer.After",
}
local FRAME_METHODS = { "AddMessage", "GetNumMessages", "GetMessageInfo", "RemoveMessagesByPredicate" }

local function presence()
    local out = {}
    for _, name in ipairs(FUNCTIONS) do
        out[name] = type(Compat.Resolve(name)) == "function" and "present" or "absent"
    end
    local frame = Compat.DefaultChatFrame()
    for _, method in ipairs(FRAME_METHODS) do
        out["ChatFrame:" .. method] = frame and type(frame[method]) == "function" and "present" or "absent"
    end
    return out
end

local MAIN = {
    { "chatAddons", chatAddons },
    { "channels", channels },
    { "serverChannels", function() return answer("EnumerateServerChannels") end },
    { "openWindows", function() return #Compat.OpenChatFrames() end },
    { "functions", presence },
}

local function mainReport(record)
    return function(out)
        out(("client=%s build=%s"):format(record.client, type(record.build) == "table" and tostring(record.build[1]) or record.build))
        for name, version in pairs(record.chatAddons or {}) do out(("chat addon: %s %s"):format(name, tostring(version))) end
        out(("channels joined: %s"):format(type(record.channels) == "table" and #record.channels or "unknown"))
        for name, state in pairs(record.functions or {}) do
            if state == "absent" then out("absent: " .. name) end
        end
        for _, err in ipairs(record.errors) do out("error: " .. tostring(err)) end
    end
end

local function runMain()
    local record = newRecord("main")
    for _, section in ipairs(MAIN) do
        guarded(record, function() record[section[1]] = section[2]() end)
    end
    record.state = "finished"
    NS.DebugLog:Report("Probe", "probe", mainReport(record))
    NS.Print(L["Step 1 of 3 is saved, and /reload writes it to disk. Next, type /cs probe lines"])
end

-- ── The hook both later steps listen through ───────────────────────────────────────────────────

local run       -- the test lines in progress: { record, frame, copies, mark, emitting, index }
local watch     -- the watch in progress: { record, index, endsAt }
local hooked = setmetatable({}, { __mode = "k" })

local function armed() return run ~= nil or watch ~= nil end

local onTestLine, onWatchedLine

local function onLine(frame, text, event, stack)
    if run and run.emitting and frame == run.frame then guarded(run.record, onTestLine, run, stack) end
    if watch then guarded(watch.record, onWatchedLine, watch, text, event, stack) end
end

-- One hook per window for the session. Answers how many windows are heard.
local function listenTo(frames)
    local n = 0
    for _, frame in ipairs(frames) do
        if not hooked[frame] then hooked[frame] = Compat.HookChatLines(frame, armed, onLine) end
        if hooked[frame] then n = n + 1 end
    end
    return n
end

-- ── Step 2: /cs probe lines ────────────────────────────────────────────────────────────────────
-- The five lines, in the order they are written. The second and third have the same text, so taking one
-- out must leave the other, older one.

local HOW = { "print", "AddMessage", "AddMessage, same text", "from a timer", "late" }
local NUMBER = { 1, 2, 2, 3, 4 }
local OLDER_BLUE, NEWER_BLUE = 1, 0.5    -- what tells the two equal lines apart in the window

local function textOf(r, i)
    return L[">>> test line %d %s"]:format(NUMBER[i], r.mark)
end

-- A stack as saved. The body of a /run or a macro is part of a stack, so it is left out.
local function cleanStack(stack)
    local s = clean(stack)
    return (tostring(s):gsub('%[string "[^@].-"%]', "[string]"):sub(1, STACK_KEPT))
end

function onTestLine(r, stack)
    local line = r.record.lines[r.emitting]
    line.addon, line.handler = Compat.StackOwner(stack)
    line.addon = line.addon or "none"
    line.stack = cleanStack(stack)
end

local function emit(r, i, write)
    r.record.lines[i] = { how = HOW[i], stack = "not heard" }
    r.emitting = i
    guarded(r.record, write, textOf(r, i))
    r.emitting = nil
end

local function writeTo(r, blue)
    return function(text) r.frame:AddMessage(text, 1, 1, blue) end
end

-- This run's lines in one window, oldest first.
local function marked(frame, r)
    local out = {}
    Compat.EachChatLine(frame, function(text, _, _, blue)
        if text:find(r.mark, 1, true) then out[#out + 1] = { text = text, blue = blue } end
    end)
    return out
end

-- How many of the test lines the game's window and every other message window hold now.
local function count(r, moment)
    local copies = 0
    for _, frame in ipairs(r.copies) do
        local ok, lines = pcall(marked, frame, r)
        if ok then copies = copies + #lines end
    end
    r.record.counts[moment] = { game = #marked(r.frame, r), otherWindows = copies }
end

-- Whether line i is in the window as written, or with something added to it (a timestamp, say).
local function storedAs(r, lines, i)
    local text, exact, changed = textOf(r, i), 0, 0
    for _, line in ipairs(lines) do
        if line.text == text then exact = exact + 1
        elseif line.text:find(text, 1, true) then changed = changed + 1 end
    end
    local nth = i == 3 and 2 or 1
    if exact >= nth then return "as written" end
    return exact + changed >= nth and "changed" or "missing"
end

local function noteStored(r, first, last)
    local lines = marked(r.frame, r)
    for i = first, last do r.record.lines[i].stored = storedAs(r, lines, i) end
end

local function remove(r, wants)
    local n = Compat.RemoveNewestLines(r.frame, wants)
    if n == nil then r.record.removed = "absent" return end
    r.record.removed = r.record.removed + n
end

-- Take one of the two equal lines out and see which one stayed.
local function removeOneOfTwo(r)
    local text = textOf(r, 2)
    local function twins()
        local out = {}
        for _, line in ipairs(marked(r.frame, r)) do
            if line.text:find(text, 1, true) then out[#out + 1] = line end
        end
        return out
    end
    local lines = twins()
    local newest = lines[#lines]
    if not newest then r.record.ofTwoEqual = "not in the window" return end
    remove(r, { [newest.text] = 1 })
    lines = twins()
    if #lines ~= 1 then r.record.ofTwoEqual = #lines .. " left" return end
    r.record.ofTwoEqual = lines[1].blue == OLDER_BLUE and "older left" or "newer left"
end

local function removeMarked(r)
    local wants = {}
    for _, line in ipairs(marked(r.frame, r)) do wants[line.text] = (wants[line.text] or 0) + 1 end
    if next(wants) then remove(r, wants) end
end

local function firstPass(r)
    noteStored(r, 1, 4)
    count(r, "1 written")
    removeOneOfTwo(r)
    if r.record.removed ~= "absent" then removeMarked(r) end
    count(r, "2 taken out")
end

local function lateLine(r)
    -- nothing else was written meanwhile unless somebody spoke, so a copy that waits for a new line shows here
    count(r, "3 two seconds later")
    emit(r, 5, writeTo(r, OLDER_BLUE))
end

local function latePass(r)
    noteStored(r, 5, 5)
    if r.record.removed ~= "absent" then removeMarked(r) end
    count(r, "4 late line taken out")
end

local function ask(r)
    count(r, "5 before the question")
    r.record.state = "asked"
    NS.Print(L["Saved, and /reload writes it to disk. One question: can you still see a numbered test line in your chat? They start with >>>"])
    NS.Print(L["Type /cs probe seen yes or /cs probe seen no"])
end

-- Each stage and how long after the one before it. One that raises is noted and the next still runs, so the
-- question always comes.
local STAGES = {
    { 0.5, function(r) emit(r, 4, writeTo(r, OLDER_BLUE)) end },
    { 2, firstPass },
    { 2, lateLine },
    { 0.1, latePass },
    { 2, ask },
    { 1, function(r) count(r, "6 after the question") end },
}

local function schedule(r, i)
    local stage = STAGES[i]
    if not stage then run = nil return end
    NS.addon:ScheduleTimer(function()
        if run ~= r then return end
        guarded(r.record, stage[2], r)
        schedule(r, i + 1)
    end, stage[1])
end

local function runLines()
    if run then NS.Print(L["The test lines are still running. Wait for the question."]) return end
    local record = newRecord("lines")
    record.lines, record.counts, record.removed = {}, {}, 0
    local frame = Compat.DefaultChatFrame()
    if not frame then
        record.state = "no chat window"
        NS.Print(L["There is no chat window to test. That is saved. Type /cs probe watch"])
        return
    end
    local r = { record = record, frame = frame, copies = {}, mark = ("(T%d)"):format(GetTime() * 10) }
    guarded(record, function() r.copies = Compat.OtherMessageFrames() end)
    record.otherWindows = #r.copies
    NS.Print(L["Watch your chat for eight seconds. Five numbered test lines appear and should go away by themselves. Then you get one question."])
    run = r
    record.windowsHeard = listenTo({ frame })
    emit(r, 1, function(text) print(text) end)
    emit(r, 2, writeTo(r, OLDER_BLUE))
    emit(r, 3, writeTo(r, NEWER_BLUE))
    schedule(r, 1)
end

local ANSWERS = { yes = "yes", y = "yes", no = "no", n = "no" }

local function answerSeen(word)
    local rows = records("lines")
    local record = rows[#rows]
    if not record or (record.state ~= "asked" and record.state ~= "finished") then
        NS.Print(run and L["The test lines are still running. Wait for the question."]
            or L["There is no question to answer yet. Type /cs probe lines"])
        return
    end
    if not ANSWERS[word] then NS.Print(L["Type /cs probe seen yes or /cs probe seen no"]) return end
    record.seen, record.state = ANSWERS[word], "finished"
    NS.Print(L["Step 2 of 3 is saved, and /reload writes it to disk. Next, type /cs probe watch"])
end

-- ── Step 3: /cs probe watch ────────────────────────────────────────────────────────────────────

-- What a line's event is saved as. A whisper's says only that it was private, and a word that is not a
-- chat event's name is not kept: another addon can pass anything there, a name in capitals too. The game's own
-- lines carry a CHAT_MSG_ event or none.
local function eventWord(event)
    if Compat.IsSecret(event) then return "secret" end
    if event == nil then return "none" end
    if type(event) ~= "string" or not event:find("^CHAT_MSG_[%u%d_]+$") then return "other" end
    if event:find("WHISPER", 1, true) or event:find("_BN_", 1, true) then return "private" end
    return event
end

function onWatchedLine(w, text, event, stack)
    local addon, handler = Compat.StackOwner(stack)
    local row = { event = eventWord(event), handler = handler, addon = addon or "none",
                  hidden = Compat.IsSecret(text), lines = 0 }
    local key = ("%s|%s|%s|%s"):format(row.event, tostring(row.handler), row.addon, tostring(row.hidden))
    if not w.index[key] then
        w.index[key] = row
        w.record.rows[#w.record.rows + 1] = row
    end
    row = w.index[key]
    row.lines = row.lines + 1
end

-- A filter that lets everything through, on as long as the watch is, so ten minutes of play also show
-- whether having one breaks anything. It reads nothing.
local FILTERED = { "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL" }
local function passThrough()
    if watch then watch.record.filterCalls = watch.record.filterCalls + 1 end
    return false
end

local function setFilters(on)
    local done = true
    for _, event in ipairs(FILTERED) do
        local act = on and Compat.AddChatFilter or Compat.RemoveChatFilter
        done = act(event, passThrough) and done
    end
    return done
end

local ears = {}    -- this module's own event target: the client's "action blocked" reports
LibStub("AceEvent-3.0"):Embed(ears)

function ears:OnBlocked(_, addon, what)
    if not watch then return end
    local b = watch.record.blocked
    if clean(addon) ~= addonName then b.others = b.others + 1 return end
    b.ours[#b.ours + 1] = clean(what)
end

--- What the rows add up to: every line, the game's, those an addon would be named for, those with no clear
--- owner, and how many of all were hidden from addons.
function P.WatchTotals(record)
    local t = { lines = 0, game = 0, addons = 0, unclear = 0, hidden = 0 }
    for _, row in ipairs(record.rows) do
        local kind = (row.event ~= "none" or row.handler) and "game" or row.addon ~= "none" and "addons" or "unclear"
        t.lines, t[kind] = t.lines + row.lines, t[kind] + row.lines
        if row.hidden then t.hidden = t.hidden + row.lines end
    end
    return t
end

local function endWatch(state)
    local w = watch
    watch = nil
    if not w then return end
    ears:UnregisterAllEvents()
    guarded(w.record, setFilters, false)
    w.record.state, w.record.totals = state, P.WatchTotals(w.record)
end

local function finishWatch(w)
    if watch ~= w then return end
    endWatch("finished")
    local t = w.record.totals
    NS.Print(L["Step 3 of 3 is saved: %d lines, %d from the game, %d from addons, %d unclear, %d hidden from addons."]
        :format(t.lines, t.game, t.addons, t.unclear, t.hidden))
    NS.Print(L["Type /reload now to write it all to disk. That was the last step."])
end

local function runWatch()
    if watch then
        NS.Print(L["Already watching. About %d minutes are left, and what is counted so far is saved."]
            :format(math.max(1, math.ceil((watch.endsAt - GetTime()) / 60))))
        return
    end
    local record = newRecord("watch")
    record.seconds, record.rows, record.filterCalls = P.WATCH_SECONDS, {}, 0
    record.blocked = { ours = {}, others = 0 }
    local w = { record = record, index = {}, endsAt = GetTime() + P.WATCH_SECONDS }
    watch = w
    guarded(record, function() record.windowsHeard = listenTo(Compat.OpenChatFrames()) end)
    guarded(record, function() record.filter = setFilters(true) and "on" or "absent" end)
    for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
        NS.SafeRegisterEvent(ears, event, "OnBlocked", NS.rejectedEvents)
    end
    NS.addon:ScheduleTimer(function() finishWatch(w) end, P.WATCH_SECONDS)
    NS.Print(L["Watching for 10 minutes. Play as usual. If you can, send a whisper and answer one, and talk in guild. Only counts are kept, never what was said or by whom."])
    NS.Print(L["It is saved as it goes. A /reload writes it to disk but ends the watch, so wait for the last message if you can."])
end

-- ── The verb and the stand-down ────────────────────────────────────────────────────────────────

--- Drop whatever runs, keeping what it has recorded. The stand-down's step.
function P.StandDown()
    if run and run.record.state == "running" then run.record.state = "stopped" end
    run = nil
    endWatch("stopped")
end
NS.STAND_DOWN[#NS.STAND_DOWN + 1] = P.StandDown

local ACTS = { [""] = runMain, lines = runLines, seen = answerSeen, watch = runWatch }

--- `/cs probe [lines | seen yes|no | watch]`. Refused while the addon is off.
function P.Verb(rest)
    local word, arg = (rest or ""):lower():match("^%s*(%S*)%s*(%S*)")
    local act = ACTS[word]
    if not act then
        NS.Print(L["Usage: /cs probe, then /cs probe lines, then /cs probe watch"])
        return
    end
    local refusal = NS.StoodDownRefusal()
    if refusal then NS.Print(refusal) return end
    act(arg)
end
