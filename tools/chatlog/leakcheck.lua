-- tools/chatlog/leakcheck.lua — nothing of a chat log may get into the repo. It holds what commits add, their messages and
-- their notes against an extract (tools/chatlog/extract.lua): a run of four words that stands in the log, or a player's
-- name, fails. It prints where, never what.
--
--   lua tools/chatlog/leakcheck.lua <outside folder> <from>..<to>      every commit of the range, before a push
--   lua tools/chatlog/leakcheck.lua <outside folder> --staged          what is staged, before the commit
--
-- What stood in the repo before the range is not looked at again, and tools/chatlog/allow.txt holds what a person has
-- read and found to be nobody's words. More: docs/chatlog-rules.md.
local Lib = dofile("tools/chatlog/lib.lua")
local Leak = {}

local RUN = 4
local ALLOWED = "tools/chatlog/allow.txt"

-- Calls take(run, i) for every run of RUN words that ends at word i. A run of numbers alone says nothing.
local function eachRun(words, take)
    for i = RUN, #words do
        local run = table.concat(words, " ", i - RUN + 1, i)
        if run:find("[a-z\128-\255]") then take(run, i) end
    end
end

-- Calls take(name, i) for every word, and every two or three in a row, that could be a name and ends at word i.
local function eachName(words, take)
    for i = 1, #words do
        for n = 0, 2 do
            if words[i - n] then take(table.concat(words, " ", i - n, i), i) end
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- WHAT IS ADDED, as pieces { where = { a place per word }, words }. Lines that stand together are one piece, so a message
-- broken over two lines of a comment is found too.
-- ---------------------------------------------------------------------------------------------

local function newPiece(pieces)
    local piece = { words = {}, where = {} }
    pieces[#pieces + 1] = piece
    return piece
end

local function addLine(piece, text, where)
    for _, word in ipairs(Lib.Words(text)) do
        piece.words[#piece.words + 1], piece.where[#piece.where + 1] = word, where
    end
end

-- The added lines of a diff made with no lines around the changes. A hunk says how long it is, so a line of text that looks
-- like the head of a file is never taken for one.
local function readDiff(diff, name, pieces)
    local path, line, minus, plus, piece = "?", 0, 0, 0, nil
    for text in diff:gmatch("([^\n]*)\n") do
        local first = text:sub(1, 1)
        if plus > 0 and first == "+" then
            addLine(piece, text:sub(2), path .. ":" .. line .. name)
            line, plus = line + 1, plus - 1
        elseif minus > 0 and first == "-" then
            minus = minus - 1
        elseif text:sub(1, 6) == "+++ b/" then
            path = text:sub(7)
        else
            local gone, at, come = text:match("^@@ %-%d+,?(%d*) %+(%d+),?(%d*) @@")
            if at then
                line, minus, plus = tonumber(at), tonumber(gone) or 1, tonumber(come) or 1
                piece = newPiece(pieces)
            end
        end
    end
end

-- A trailer names the tool that wrote the commit, not a player.
local function readMessage(text, name, pieces)
    local piece, n = newPiece(pieces), 0
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        n = n + 1
        if not line:find("^[%w%-]+%-[Bb]y: ") and not line:find("^Claude%-Session: ") then addLine(piece, line, name .. ":" .. n) end
    end
end

-- What is vendored comes from another repo, byte for byte (tests/test_vendor_sync.lua).
local PATHS = " -- . ':(exclude)libs' ':(exclude)tests/_kit'"
local DIFF = " -U0 --no-color --no-ext-diff --no-textconv --no-renames "

-- Of a merge only what the merge itself changed is read; the rest is in its commits.
local function readCommit(git, commit, pieces)
    local short = commit:sub(1, 7)
    local diff, ok = Lib.Capture(git .. "show --remerge-diff --format=" .. DIFF .. commit .. PATHS)
    local message, fine = Lib.Capture(git .. "log -1 --format=%B " .. commit)
    if not ok or not fine then return false end
    readDiff(diff, " in " .. short, pieces)
    readMessage(message, "message of " .. short, pieces)
    -- every kind of note, the review's among them; a commit without one is no fault
    local refs = Lib.Capture(git .. "for-each-ref --format='%(refname)' refs/notes")
    for ref in refs:gmatch("[^\n]+") do
        local note, has = Lib.Capture(git .. "notes --ref=" .. Lib.Quote(ref) .. " show " .. commit)
        if has then readMessage(note, "note of " .. short, pieces) end
    end
    return true
end

-- The pieces of a range or of what is staged, the commit they are held against, and how many commits; or nil and why not.
local function readAdded(git, range)
    local pieces = {}
    if not range then
        local diff, ok = Lib.Capture(git .. "diff --cached" .. DIFF .. PATHS)
        if not ok then return nil, "git cannot show what is staged" end
        readDiff(diff, "", pieces)
        return pieces, "HEAD", 0
    end
    local from, to = range:match("^([%w][%w%._/~^%-]-)%.%.([%w][%w%._/~^%-]*)$")
    if not from then return nil, "give the range as <from>..<to>" end
    local base, ok = Lib.Capture(git .. "merge-base " .. Lib.Quote(from) .. " " .. Lib.Quote(to))
    if not ok then return nil, "git does not know that range" end
    local n = 0
    for commit in Lib.Capture(git .. "rev-list " .. Lib.Quote(range)):gmatch("%x+") do
        n = n + 1
        if not readCommit(git, commit, pieces) then return nil, "git cannot show a commit of the range" end
    end
    return pieces, base:match("%x+"), n
end

-- ---------------------------------------------------------------------------------------------
-- HOLDING THEM AGAINST THE LOG
-- ---------------------------------------------------------------------------------------------

local function readLog(folder)
    local rows, prints = Lib.Read(folder, "extract", 3), Lib.Read(folder, "names", 1)
    if not rows or not prints or #rows == 0 or #prints == 0 then return nil end
    local log = { runs = {}, names = {} }
    for _, row in ipairs(rows) do eachRun(Lib.Words(row[3]), function(run) log.runs[run] = true end) end
    for _, row in ipairs(prints) do log.names[row[1]] = true end
    return log
end

local function findHits(pieces, log)
    local hits, runs, names = {}, {}, {}
    for _, piece in ipairs(pieces) do
        eachRun(piece.words, function(run, i)
            if log.runs[run] then hits[#hits + 1], runs[run] = { "words", run, piece.where[i] }, true end
        end)
        eachName(piece.words, function(name, i)
            if log.names[Lib.NamePrint(name)] then hits[#hits + 1], names[name] = { "name", name, piece.where[i] }, true end
        end)
    end
    return hits, { words = runs, name = names }
end

-- Strikes out what a text holds already.
local function strike(text, sought)
    local words = Lib.Words(text)
    eachRun(words, function(run) sought.words[run] = nil end)
    eachName(words, function(name) sought.name[name] = nil end)
end

local function strikeKnown(git, base, sought, list)
    local before, ok = Lib.Capture(git .. "grep -h -I -e '' " .. base .. PATHS)
    if ok then for line in before:gmatch("[^\n]+") do strike(line, sought) end end
    local allowed = io.open(list or ALLOWED, "rb")
    if not allowed then return end
    for line in allowed:lines() do if line:sub(1, 1) ~= "#" then strike(line, sought) end end
    allowed:close()
end

--- The places where something of the log stands, sorted, or nil and why it cannot be told. The second answer is how many
--- commits were looked at. `list` stands in for the allow list.
function Leak.Check(folder, repo, range, list)
    local git = Lib.Git(repo)
    local log = readLog(folder)
    if not log then return nil, "there is no extract in that folder" end
    local pieces, base, commits = readAdded(git, range)
    if not pieces then return nil, base end
    local hits, sought = findHits(pieces, log)
    if #hits > 0 then strikeKnown(git, base, sought, list) end
    local places, seen = {}, {}
    for _, hit in ipairs(hits) do
        local place = hit[3] .. (hit[1] == "name" and " holds a player's name" or " holds words of the log")
        if sought[hit[1]][hit[2]] and not seen[place] then places[#places + 1], seen[place] = place, true end
    end
    table.sort(places)
    return places, commits
end

--- The command. `say` takes a line for the caller, `repo` is where the commits are, `list` another allow list. 0 for clean, 1 for a leak, 2 when it
--- cannot be told.
function Leak.Main(args, say, repo, list)
    say = say or print
    local options, rest = Lib.Options(args, { staged = true })
    if not options then say(rest) return 2 end
    if #rest ~= (options.staged and 1 or 2) then
        say("usage: lua tools/chatlog/leakcheck.lua <outside folder> <from>..<to> | --staged")
        return 2
    end
    local real, why = Lib.OutsideFolder(rest[1])
    if not real then say("refused: " .. why) return 2 end
    local places, commits = Leak.Check(real, repo or ".", rest[2], list)
    if not places then say("cannot check: " .. commits) return 2 end
    for _, place in ipairs(places) do say(place) end
    say(string.format("%d places with something of the log, in %s", #places, rest[2] and commits .. " commits" or "what is staged"))
    return #places == 0 and 0 or 1
end

if ... ~= "module" then os.exit(Leak.Main(arg)) end
return Leak
