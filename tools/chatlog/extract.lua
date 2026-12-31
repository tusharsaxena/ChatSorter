-- tools/chatlog/extract.lua — the only thing that ever opens a WoWChatLog.txt. It keeps what was said in the game's own
-- public channels, with a number for every player, and drops every other line unseen. It prints counts, never text.
--
--   lua tools/chatlog/extract.lua <chat log> <outside folder> [--channel=<name>]...
--   lua tools/chatlog/extract.lua --clear <outside folder>
--
-- What is kept, and what never is: docs/chatlog-rules.md.
local Lib = dofile("tools/chatlog/lib.lua")
local Extract = {}

-- ---------------------------------------------------------------------------------------------
-- ONE LINE. A line is kept only when all of it is in the form of a public channel's; anything else is dropped.
-- ---------------------------------------------------------------------------------------------

-- The game's channels that the addon reads, by their English names (modules/Listen.lua), the longer name first.
local CHANNELS = {
    { "trade (services)", "services" }, { "general", "general" }, { "trade", "trade" }, { "services", "services" },
    { "lookingforgroup", "lfg" },
}

-- The key of a channel, or nil for one that is not public as far as anyone can tell: a custom channel or a community,
-- which may be a few friends. `extra` holds custom ones the caller vouches for.
local function channelKey(name, extra)
    name = name:lower()
    local bare = name:match("^(.-) %- ") or name
    if extra[name] or extra[bare] then return "#" .. (extra[name] and name or bare) end
    for _, row in ipairs(CHANNELS) do
        local after = name:sub(#row[1] + 1)
        after = after:gsub("^ %d+", "", 1)      -- a numbered copy, such as "LookingForGroup 6"
        if name:sub(1, #row[1]) == row[1] and (after == "" or after:sub(1, 3) == " - ") then return row[2] end
    end
end

-- What stands in a line for the eye only. A link keeps its name; what is behind it may hold a player's id.
local function plain(s)
    return (s:gsub("|[cC]%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|[rR]", "")
        :gsub("|T.-|t", " "):gsub("|A.-|a", " "):gsub("|K.-|k", " ")
        :gsub("|H.-|h", " "):gsub("|[hnN]", " "))
end

-- The channel's head of a line without its time, and what follows it.
local function splitChannel(line)
    local name, rest = line:match("^|Hchannel:[^|]*|h%[%d+%. ([^%]]+)%]|h (.*)$")
    if not name then name, rest = line:match("^%[%d+%. ([^%]]+)%] (.*)$") end
    return name, rest
end

-- "<Away>" and icons come before the name.
local function skipMarks(s)
    local n
    repeat
        s, n = s:gsub("^%s*<%a+>", "", 1)
        local m
        s, m = s:gsub("^%s*|[TA].-|[ta]", "", 1)
    until n + m == 0
    return (s:gsub("^%s+", ""))
end

local function splitSender(s)
    s = skipMarks(s)
    local name, text = s:match("^|Hplayer:[^|]*|h(.-)|h: ?(.*)$")
    if not name then name, text = s:match("^%[([^%]:]+)%]: ?(.*)$") end
    if not name then name, text = s:match("^([^:%[]+): ?(.*)$") end
    if not name then return nil end
    name = plain(name):gsub("[%[%]]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    -- a name is letters, up to three words, and may have a realm: "the game said" of a notice is none
    if #name > 80 or not name:find("^[%a\128-\255][%w\128-\255%-' ]*$") or select(2, name:gsub(" ", "")) > 2 then return nil end
    return name, text
end

--- What a line of the log says: sender, channel key, text. Nothing for a line that is not a public channel's; for one from
--- a numbered channel that is not on the list, nil, the channel's name and its sender, which are counted and never shown.
function Extract.Line(line, extra)
    local body = line:match("^%d+/%d+[%d/]* %d+:%d+:%d+[%.%d]*%s+(.*)$")
    if not body then return nil end
    local name, rest = splitChannel(body)
    if not name then return nil end
    local key = channelKey(name, extra or {})
    local sender, text = splitSender(rest)
    if not key then return nil, name, sender end
    if not sender or not text:find("%S") then return nil end
    return sender, key, text
end

-- ---------------------------------------------------------------------------------------------
-- NAMES. Every sender gets a number, "p12", and so does the name of a sender where somebody writes it.
-- ---------------------------------------------------------------------------------------------

-- Words the repo ships already. A player who is called one of them is not told apart by it, and without it "summon"
-- would become a number in every ad once somebody is called Summon.
local VOCABULARY = { "defaults/Rules_Shared.lua", "defaults/Rules_Forever.lua", "defaults/Rules_Retail.lua", "modules/Learn.lua", "modules/Side.lua" }

local function vocabulary()
    local known = {}
    for _, path in ipairs(VOCABULARY) do
        for line in io.lines(path) do
            for _, word in ipairs(Lib.Words(line)) do known[word] = true end
        end
    end
    return known
end

-- A typographic mark parts words, as the addon's own cleaning has it; a letter outside ASCII does not.
local marks = {}
local function maskMark(char)
    if marks[char] == nil then marks[char] = #Lib.Words("a" .. char .. "a") > 1 and (" "):rep(#char) end
    return marks[char]
end

local folds = {}
local function fold(word)
    if not folds[word] then folds[word] = table.concat(Lib.Words(word), " ") end
    return folds[word]
end

-- The words of a text as they are written, each in the form the rules see, and where each begins and ends. "Wtsmocka" is one
-- word here, though the rules see two.
local function writtenWords(text)
    local folded, from, to = {}, {}, {}
    for a, b in text:gsub("[\194-\244][\128-\191]+", maskMark):gmatch("()[%w\128-\255]+()") do
        folded[#folded + 1], from[#from + 1], to[#to + 1] = fold(text:sub(a, b - 1)), a, b
    end
    return folded, from, to
end

-- What a name may be written as: the whole of it without the realm, and each part of a name of several words.
local function formsOf(name)
    local words = writtenWords(name:match("^[^%-]+"))
    local forms = { table.concat(words, " ") }
    if #words > 1 then
        for _, word in ipairs(words) do if #word > 2 then forms[#forms + 1] = word end end
    end
    return forms, #words
end

local function newPeople()
    return { count = 0, number = {}, words = {}, phrases = {}, prints = {}, known = vocabulary() }
end

local function meet(people, name)
    if people.number[name] then return people.number[name] end
    local forms, parts = formsOf(name)
    people.count = people.count + 1
    local number = "p" .. people.count
    people.number[name] = number
    for i, form in ipairs(forms) do
        people.prints[Lib.NamePrint(form)] = true
        if i == 1 and parts > 1 then
            people.phrases[form] = people.phrases[form] or number
            people.longest = math.max(people.longest or 0, parts)
        elseif form ~= "" and not people.known[form] then
            people.words[form] = people.words[form] or number
        end
    end
    return number
end

-- The number for the name that begins at word i, and how many words it takes.
local function nameAt(people, folded, i)
    for n = people.longest or 0, 2, -1 do
        if folded[i + n - 1] then
            local number = people.phrases[table.concat(folded, " ", i, i + n - 1)]
            if number then return number, n end
        end
    end
    return people.words[folded[i]], 1
end

-- The words of the raid icons, "{star}". One of them in its brackets is no name, though somebody is called Star.
local ICONS = {}
for word in ("star circle diamond triangle moon square cross x skull"):gmatch("%S+") do ICONS[word] = true end

local function isIcon(text, word, from, to) return ICONS[word] and text:sub(from - 1, from - 1) == "{" and text:sub(to, to) == "}" end

local function withoutNames(people, text)
    local folded, from, to = writtenWords(text)
    local out, at, i = {}, 1, 1
    while i <= #folded do
        local number, n
        if not isIcon(text, folded[i], from[i], to[i]) then number, n = nameAt(people, folded, i) end
        if number then
            out[#out + 1] = text:sub(at, from[i] - 1) .. number
            at = to[i + n - 1]
            i = i + n
        else
            i = i + 1
        end
    end
    return table.concat(out) .. text:sub(at)
end

local function anyCase(pattern)
    return (pattern:gsub("%a", function(c) return "[" .. c .. c:upper() .. "]" end))
end

-- An invite to a Discord server, up to its code. "~" stands for spaces, which people put in to get past filters.
local INVITES = {}
for i, invite in ipairs({ "discord~.~gg~/~", "discord~.~com~/~invite~/~", "discordapp~.~com~/~invite~/~" }) do
    INVITES[i] = "(" .. anyCase(invite):gsub("%.", "%%."):gsub("~", "%%s*") .. ")%S+"
end

-- Handles that lead to a person and tell a rule nothing.
local function withoutHandles(text)
    text = text:gsub("[^%s#]+#%d%d%d%d+", "tag"):gsub("[%w%._%-]+@[%w%-]+%.[%w%.]+", "mail")
    for _, invite in ipairs(INVITES) do text = text:gsub(invite, "%1") end
    return text
end

-- Lines and speakers of a channel that is not on the list, so that the caller can tell a busy one from a few friends'.
local function noteOther(others, name, sender)
    local other = others[name] or { lines = 0, players = 0, by = {} }
    others[name], other.lines = other, other.lines + 1
    if sender and not other.by[sender] then other.by[sender], other.players = true, other.players + 1 end
end

-- ---------------------------------------------------------------------------------------------
-- THE LOG
-- ---------------------------------------------------------------------------------------------

--- Read a log's lines, from an iterator. Answers the rows { number, channel, text }, the names' fingerprints and
--- { kept, dropped, numbered }, the last being dropped lines of numbered channels that are not on the list.
function Extract.Lines(lines, extra)
    local people, said = newPeople(), {}
    local counts = { kept = 0, dropped = 0, numbered = 0, people = 0, others = {} }
    for line in lines do
        local sender, key, text = Extract.Line(line:gsub("\r$", ""):gsub("^\239\187\191", ""), extra)
        if sender then
            counts.kept = counts.kept + 1
            said[counts.kept] = { meet(people, sender), key, (withoutHandles(plain(text)):gsub("%c", " ")) }
        else
            counts.dropped = counts.dropped + 1
            if key then      -- the channel's name, and for the text its sender
                counts.numbered = counts.numbered + 1
                noteOther(counts.others, key, text)
            end
        end
    end
    -- only now is every name known
    for _, row in ipairs(said) do row[3] = withoutNames(people, row[3]) end
    counts.people = people.count
    local prints = {}
    for print in pairs(people.prints) do prints[#prints + 1] = { print } end
    table.sort(prints, function(a, b) return a[1] < b[1] end)
    return said, prints, counts
end

local function byChannel(rows)
    local n, keys = {}, {}
    for _, row in ipairs(rows) do
        local key = row[2]:sub(1, 1) == "#" and "named" or row[2]
        if not n[key] then keys[#keys + 1] = key end
        n[key] = (n[key] or 0) + 1
    end
    table.sort(keys)
    for i, key in ipairs(keys) do keys[i] = key .. " " .. n[key] end
    return table.concat(keys, ", ")
end

-- The busiest first, by their figures alone: the name of a channel may be somebody's own.
local function sayOthers(others, say)
    local list = {}
    for _, other in pairs(others) do list[#list + 1] = other end
    table.sort(list, function(a, b) return a.lines > b.lines end)
    for i = 1, math.min(#list, 5) do
        say(string.format("  channel %d not on the list: %d lines by %d players", i, list[i].lines, list[i].players))
    end
end

local function extract(log, folder, channels, say)
    local real, why = Lib.OutsideFolder(folder, log)
    if not real then say("refused: " .. why) return 2 end
    local file = io.open(log, "rb")
    if not file then say("there is no chat log at that path") return 2 end
    local extra = {}
    for _, name in ipairs(channels or {}) do extra[name:lower()] = true end
    Lib.Clear(real)      -- nothing of an earlier run is mixed in
    Lib.Claim(real)
    local rows, prints, counts = Extract.Lines(file:lines(), extra)
    file:close()
    Lib.Write(real, "extract", rows)
    Lib.Write(real, "names", prints)
    say(string.format("kept %d lines of public channels by %d players (%s)", counts.kept, counts.people, byChannel(rows)))
    say(string.format("dropped %d lines unseen, %d of them from numbered channels that are not known to be public", counts.dropped, counts.numbered))
    sayOthers(counts.others, say)
    return 0
end

local function clear(folder, say)
    local real, why = Lib.OutsideFolder(folder)
    if not real then say("refused: " .. why) return 2 end
    local left = Lib.Clear(real)
    say(left == 0 and "deleted: nothing is left" or left .. " files are left that this script did not write")
    return left == 0 and 0 or 1
end

--- The command. `say` takes a line for the caller. Answers the exit code.
function Extract.Main(args, say)
    say = say or print
    local options, rest = Lib.Options(args, { channel = "many", clear = true })
    if not options then say(rest) return 2 end
    if options.clear and #rest == 1 then return clear(rest[1], say) end
    if options.clear or #rest ~= 2 then
        say("usage: lua tools/chatlog/extract.lua <chat log> <outside folder> [--channel=<name>]... | --clear <outside folder>")
        return 2
    end
    -- an error's own words could hold a piece of the log
    local ok, code = pcall(extract, rest[1], rest[2], options.channel, say)
    if ok then return code end
    say("failed at " .. (tostring(code):match("^[^:]+:%d+") or "an unknown place") .. "; the text of the error is held back")
    return 1
end

if ... ~= "module" then os.exit(Extract.Main(arg)) end
return Extract
