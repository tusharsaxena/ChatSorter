local addonName, NS = ...
-- modules/AddonLines.lua — what other addons print. It never passes the client's chat filters, so the chat windows are
-- post-hooked: the hook notes a line, and on the next frame the lines of that moment are filed together and, where they
-- are to be hidden, taken out in one pass a window. docs/data-flow.md, "Addon lines".
--
-- NEVER A PLAYER'S LINE OR THE GAME'S. Whatever carries a chat event or went through the game's chat handler is left
-- alone before its text is looked at; so is a line nobody clearly owns, and one that names a player as chat does.
-- BEFORE THE LOGIN other addons say that they are loaded: HearEarly listens from this addon's load on.
-- EVERY CHAT WINDOW the player has open is hooked, once, also one opened after login. A popped-out whisper's and the combat
-- log are not (NS.Compat.OpenChatFrames). NS.Constants.HIDE_ADDON_LINES switches the hiding.
--
-- THE ONE WRITER of `profile.addons` (architecture-§5): SetChat.
local AddonLines = {}
NS.AddonLines = AddonLines

local Compat, Perf = NS.Compat, NS.Perf

--- How long after a slash command what addons print stays in chat, in seconds: the player asked for it.
AddonLines.REPLY = 2
--- The most of a line that is filed, in bytes: what the board has room to show. A longer line stays in chat as well.
AddonLines.MAX_TEXT = 300
--- How long one step of filing may take, in milliseconds. The rest waits for the next frame.
AddonLines.STEP_MS = 4
--- The most lines that may wait. What comes on top of that stays in chat and is not filed.
AddonLines.MAX_WAITING = 1000

-- ---------------------------------------------------------------------------------------------
-- EACH ADDON'S CHAT SETTING
-- ---------------------------------------------------------------------------------------------

--- An addon's setting on this profile: "hide", which leaves it to the tags of a line, or "show", which counts as one more
--- tag set to Show (NS.Judge.Decide), so that only a tag that blocks takes a line of it out.
function AddonLines.Chat(addon) return NS.World.Db().profile.addons[addon] or "hide" end

--- Set it. False for anything but "show" and "hide".
function AddonLines.SetChat(addon, chat)
    if type(addon) ~= "string" or (chat ~= "show" and chat ~= "hide") then return false end
    NS.World.Db().profile.addons[addon] = chat == "show" and chat or nil
    NS.Debug("Addon", "%s: chat = %s", addon, chat)
    return true
end

--- Every addon with a row on the board or a setting of its own, by name: { { name, chat, rows } }.
function AddonLines.List()
    local rows, out = NS.Store.Addons(), {}
    for name in pairs(NS.World.Db().profile.addons) do rows[name] = rows[name] or 0 end
    for name, n in pairs(rows) do out[#out + 1] = { name = name, chat = AddonLines.Chat(name), rows = n } end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- ---------------------------------------------------------------------------------------------
-- THE HOOK: note a line, touch nothing but this file's own data
-- ---------------------------------------------------------------------------------------------

local on = false
local ready = false              -- whether lines are filed yet: not before the login
local waiting = {}               -- { frame, addon, text, stored, at }, in the order they came
local commandAt = -math.huge     -- when the player last typed a command
local counts = { filed = 0, taken = 0, dropped = 0, errors = 0 }
local stepper                    -- below

-- A person's or a channel's link: this is chat, whoever wrote it into the window, a whisper that a chat addon
-- brings back among it.
local function isChat(text)
    return text:find("|HB?N?player") ~= nil or text:find("|Hchannel:", 1, true) ~= nil
end

-- The line as the window has it now, which is what has to be found again; nil when it holds something else.
local function storedAs(frame, text)
    local stored, event = Compat.NewestChatLine(frame)
    if Compat.IsSecret(stored) or Compat.IsSecret(event) or type(stored) ~= "string" or event ~= nil then return nil end
    return stored:find(text, 1, true) and stored or nil
end

local function wait(frame, addon, text, stored)
    if #waiting >= AddonLines.MAX_WAITING then counts.dropped = counts.dropped + 1 return end
    waiting[#waiting + 1] = { frame = frame, addon = addon, text = text, stored = stored, at = GetTime() }
    if ready then stepper:Start() end
end

local function note(frame, text, stack)
    if Compat.IsSecret(text) or type(text) ~= "string" then return end
    local addon, handler, relayed = Compat.StackOwner(stack)
    if handler or relayed or not addon or addon == addonName then return end
    if Compat.IsCommandStack(stack) then commandAt = GetTime() return end
    if isChat(text) or not text:find("%S") or not Compat.IsOpenChatFrame(frame) then return end
    wait(frame, addon, text, storedAs(frame, text))
end

-- After an error the line stays in chat, and the client's error display is told once a session.
local function guarded(fn, ...)
    local ok, answer = pcall(fn, ...)
    if ok then return answer end
    counts.errors = counts.errors + 1
    NS.Debug("Addon", "a line was left in chat: %s", answer)
    if counts.errors == 1 then Compat.ReportError(answer) end
end

-- Asked before a line's stack is read. The game gives its chat lines an event and a chat history id.
local function armed(event, accessID)
    if not on then return false end
    local isSecret = Compat.IsSecret
    return not (isSecret(event) or isSecret(accessID) or event ~= nil or accessID ~= nil)
end

-- What an open window holds from before it was hooked. There is no stack to go by, so a line is taken only when it begins
-- with the name of an addon.
local function noteEarlier(frame, ownerOf)
    Compat.EachChatLine(frame, function(text, _, _, _, event, accessID)
        if not armed(event, accessID) or isChat(text) then return end
        local addon = ownerOf(text)
        if addon and addon ~= addonName then wait(frame, addon, text, text) end
    end)
end

local function onLine(frame, text, _, stack)
    local t0 = Perf.on and debugprofilestop()
    guarded(note, frame, text, stack)
    if t0 then Perf.Note("addonLine", debugprofilestop() - t0) end
end

-- ---------------------------------------------------------------------------------------------
-- THE NEXT FRAME: file what came, then take out what is to be hidden
-- ---------------------------------------------------------------------------------------------

-- At most MAX_TEXT bytes, never half a letter and never an open link or color.
local function cut(text)
    if #text <= AddonLines.MAX_TEXT then return text end
    local s = text:sub(1, AddonLines.MAX_TEXT):gsub("[\194-\244][\128-\191]*$", "")
    for _, code in ipairs({ { "|H", "^|H.-|h.-|h" }, { "|T", "^|T.-|t" }, { "|A", "^|A.-|a" }, { "|K", "^|K.-|k" } }) do
        local at = s:match(".*()" .. code[1])
        if at and not s:find(code[2], at) then s = s:sub(1, at - 1) end
    end
    s = s:gsub("|cn[^:|]*$", ""):gsub("|[cC]%x*$", ""):gsub("|+$", "")
    return s .. "...|r"
end

local function isReply(line)
    return line.at >= commandAt and line.at - commandAt <= AddonLines.REPLY
end

local msg = { kind = "addon" }   -- filled again for every line; nobody keeps it

-- Whatever its tags say, and its row says so. A line that cannot be found again stays, and one whose end is not on the board.
local function staysInChat(line)
    return not NS.Constants.HIDE_ADDON_LINES or NS.World.Db().profile.paused == true or not line.stored
        or #line.text > AddonLines.MAX_TEXT
end

local function judge(line)
    if isReply(line) then return false end
    msg.addon, msg.raw = line.addon, cut(line.text)
    return NS.Judge.AddonLine(msg, staysInChat(line))
end

-- A demo's lines are not counted among the player's (core/World.lua).
NS.World.Hold(function(to)
    local was = counts
    counts = to or { filed = 0, taken = 0, dropped = 0, errors = 0 }
    return was
end)

-- The lines at hand: { lines, next, times, verdicts, hides, rows, seen, errors, out }. `hides` is what is to be taken out, a list of
-- { line, row }, and `out` how many hidden lines each row had.
local batch

local function newBatch(lines)
    return { lines = lines, next = 1, times = {}, verdicts = {}, hides = {}, rows = {}, seen = {}, errors = {}, out = {} }
end

local function addVerdict(b, verdict)
    if not verdict.filed then return end
    counts.filed = counts.filed + 1
    if not b.seen[verdict.row] then
        b.seen[verdict.row] = true
        b.rows[#b.rows + 1] = verdict.row
    end
    b.errors[verdict.row] = NS.Notify.LooksLikeError(msg.raw) or nil     -- the row shows this line now
    if verdict.hidden then b.out[verdict.row] = (b.out[verdict.row] or 0) + 1 end
end

-- The same line in several windows is one line: the second time it comes in one window is another.
local function settle(b, line)
    local key = line.addon .. "\n" .. line.text
    local times = b.times[line.frame] or {}
    b.times[line.frame] = times
    times[key] = (times[key] or 0) + 1
    key = key .. "\n" .. times[key]
    if b.verdicts[key] == nil then
        b.verdicts[key] = false          -- should judging raise, the copies in the other windows stay as well
        b.verdicts[key] = judge(line)
        if b.verdicts[key] then addVerdict(b, b.verdicts[key]) end
    end
    if not (b.verdicts[key] and b.verdicts[key].hidden and line.stored) then return end
    b.hides[#b.hides + 1] = { line = line, row = b.verdicts[key].row }
end

-- A long burst pushes its own first rows off the board (NS.Store.MAX_ADDON_ROWS). Their lines stay in chat, or they could be
-- read nowhere, and nobody is told of the rows.
local function forgetLostRows(b)
    local rows = {}
    for _, id in ipairs(b.rows) do
        if NS.Store.Get(id) then rows[#rows + 1] = id else b.out[id], b.errors[id] = nil, nil end
    end
    b.rows = rows
end

-- What goes from each window: window -> the line as it is stored -> how many of it.
local function wantsOf(b)
    local all = {}
    for _, hide in ipairs(b.hides) do
        if b.out[hide.row] then
            local wants = all[hide.line.frame] or {}
            all[hide.line.frame] = wants
            wants[hide.line.stored] = (wants[hide.line.stored] or 0) + 1
        end
    end
    return all
end

local function finish(b)
    forgetLostRows(b)
    for frame, wants in pairs(wantsOf(b)) do guarded(Compat.RemoveNewestLines, frame, wants) end
    local taken = 0
    for _, n in pairs(b.out) do taken = taken + n end
    counts.taken = counts.taken + taken
    if #b.rows > 0 then NS.bus:SendMessage(NS.MSG.ADDON_LINES, { taken = taken, rows = b.rows, lines = b.out, errors = b.errors }) end
end

local function clock() return debugprofilestop and debugprofilestop() or 0 end

local function step(budget)
    if not batch then batch, waiting = newBatch(waiting), {} end
    local b, stop = batch, clock() + budget
    repeat
        local line = b.lines[b.next]
        if line then guarded(settle, b, line) end
        b.next = b.next + 1
    until b.next > #b.lines or clock() >= stop
    if b.next <= #b.lines then return end
    batch = nil
    finish(b)
end

--- For the simulator (modules/SimScenario.lua): file lines as if these addons had printed them, and tell of it. `said` is
--- { { addon, text } }. They stand in no window; one that would be hidden counts as taken out.
function AddonLines.Simulate(said)
    local b, nowhere = newBatch({}), {}
    for _, line in ipairs(said) do
        settle(b, { frame = nowhere, addon = line[1], text = line[2], stored = line[2], at = -math.huge })
    end
    finish(b)
end

-- In a fight as well, or the lines would stand in chat until its end.
stepper = NS.NewStepper("addon lines", AddonLines.STEP_MS, function(budget)
    local t0 = Perf.on and debugprofilestop()
    NS.World.Live(step, budget)
    if t0 then Perf.Note("addonBatch", debugprofilestop() - t0) end
    return not batch and #waiting == 0
end, "run")

-- ---------------------------------------------------------------------------------------------
-- ON AND OFF. A hook cannot be taken out, so while the addon is off it asks `on` and returns.
-- ---------------------------------------------------------------------------------------------

local hooked = setmetatable({}, { __mode = "k" })
local owner = {}                 -- who the typed commands are announced to
local commands = false           -- whether the client announces them
local following = false          -- whether the client tells when it opens a window; asked for once

--- For the diagnostics report, and for the settings to say whether hiding is switched on at all.
function AddonLines.Status()
    local windows = 0
    for _, done in pairs(hooked) do if done then windows = windows + 1 end end
    return { hiding = NS.Constants.HIDE_ADDON_LINES, windows = windows, commands = commands, filed = counts.filed,
             taken = counts.taken, dropped = counts.dropped, errors = counts.errors }
end

-- Hook the open windows that are not hooked yet. A window keeps its hook when it is closed, so one that is opened again is
-- heard as before.
local function hookWindows()
    for _, frame in ipairs(Compat.OpenChatFrames()) do
        if not hooked[frame] then hooked[frame] = Compat.HookChatLines(frame, armed, onLine) end
    end
end

local function onWindowOpened() if on then hookWindows() end end

-- The client sets its windows up from what it saved, which can come after the login. A window that is not docked is only
-- told of here.
NS.addon.OnChatWindows = onWindowOpened
for _, event in ipairs({ "UPDATE_CHAT_WINDOWS", "UPDATE_FLOATING_CHAT_WINDOWS" }) do
    NS.FEATURE_EVENTS[#NS.FEATURE_EVENTS + 1] = { event, "OnChatWindows" }
end

--- Hear chat from the moment this addon is loaded (its ADDON_LOADED): many addons say that they are loaded before the
--- login. Those the client loaded earlier still have said it before, so what the windows hold by now is gone over, this
--- once. All of it is filed when the addon stands up at the login.
function AddonLines.HearEarly()
    if on or NS.GetSetting("enabled") == false then return end
    on = true
    local ownerOf = Compat.NamedOwner()
    for _, frame in ipairs(Compat.OpenChatFrames()) do guarded(noteEarlier, frame, ownerOf) end
    hookWindows()
end

NS.STAND_UP[#NS.STAND_UP + 1] = function()
    hookWindows()
    following = following or Compat.OnChatWindowOpened(onWindowOpened)
    commands = Compat.OnTypedCommand(owner, function() commandAt = GetTime() end)
    on, ready = true, true
    if #waiting > 0 then stepper:Start() end
end

-- What still waits stays in chat.
NS.STAND_DOWN[#NS.STAND_DOWN + 1] = function()
    stepper:Cancel()
    on, ready, waiting, batch, commandAt = false, false, {}, nil, -math.huge
    Compat.OnTypedCommand(owner, nil)
end
