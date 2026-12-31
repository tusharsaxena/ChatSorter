-- tools/chatlog/measure.lua — how well the shipped rules do on an extract (tools/chatlog/extract.lua). It runs the addon's
-- own cleaning and matching over it and prints shares and counts, never a message.
--
--   lua tools/chatlog/measure.lua <outside folder> --client=forever|retail            shares, and the working part's wordings
--       --before        keep the tags of now, to compare with after the rules change
--       --sample=<n>    write up to n wordings of the held-out part for the judges
--       --score         hold the rules against what the two judges said
--
-- The two parts, the judges and the figures: docs/chatlog-rules.md.
local Lib = dofile("tools/chatlog/lib.lua")
local Measure = {}

-- ---------------------------------------------------------------------------------------------
-- THE ADDON, headless, with what ships for one client and none of a player's changes
-- ---------------------------------------------------------------------------------------------

function Measure.Addon(client)
    local Loader = dofile("tests/_kit/loader.lua")
    local mocks, NS = dofile("tests/wow_mock.lua")(), {}
    Loader.addonName = "ChatSorter"
    Loader.loadAll(Loader.libKa0sFiles(), NS, mocks)
    Loader.loadAll(Loader.tocFiles("ChatSorter.toc"), NS, mocks)
    NS.Compat.ClientKey = function() return client end
    NS.addon:OnInitialize()
    return NS
end

-- ---------------------------------------------------------------------------------------------
-- WORDINGS: messages with the same clean text are one, { text, channel, lines, players }
-- ---------------------------------------------------------------------------------------------

function Measure.Wordings(rows)
    local all, byText = {}, {}
    for _, row in ipairs(rows) do
        local text = table.concat(Lib.Words(row[3]), " ")
        local w = byText[text]
        if not w and text ~= "" then
            w = { text = text, raw = row[3], channel = row[2], lines = 0, players = 0, by = {}, first = row[1] }
            all[#all + 1], byText[text] = w, w
        end
        if w then
            w.lines = w.lines + 1
            if not w.by[row[1]] then w.by[row[1]], w.players = true, w.players + 1 end
        end
    end
    return all
end

local function rootOf(parent, x)
    while parent[x] ~= x do
        parent[x] = parent[parent[x]]
        x = parent[x]
    end
    return x
end

--- Split the wordings in a working and a held-out part. Players who said the same thing go together, so neither a player nor
--- a wording is in both. Which part a set of players is in depends on its first player only, so it is the same every time.
function Measure.Split(wordings)
    local parent = {}
    for _, w in ipairs(wordings) do
        parent[w.first] = parent[w.first] or w.first
        local root = rootOf(parent, w.first)
        for player in pairs(w.by) do
            parent[player] = parent[player] or player
            local other = rootOf(parent, player)
            -- the smaller number leads, whatever order the players come in
            if tonumber(other:sub(2)) < tonumber(root:sub(2)) then root, other = other, root end
            parent[other] = root
        end
    end
    for _, w in ipairs(wordings) do
        w.held = tonumber(Lib.Fingerprint("half " .. rootOf(parent, w.first))) % 2 == 1
    end
end

--- Give every wording its tags, "a,b" in the board's order, and the rules behind them, each { id, tags }.
function Measure.Judge(NS, wordings)
    for _, w in ipairs(wordings) do
        local has, tags, rules = {}, {}, {}
        for _, hit in ipairs(NS.Rules.Match(NS.Clean.Text(w.raw), w.channel)) do
            rules[#rules + 1] = hit.rule
            for _, id in ipairs(hit.rule.tags) do has[id] = true end
        end
        for _, tag in ipairs(NS.Rules.All("tags")) do
            if has[tag.id] then tags[#tags + 1] = tag.id end
        end
        w.tags, w.rules = table.concat(tags, ","), rules
    end
end

-- ---------------------------------------------------------------------------------------------
-- WHAT IS PRINTED AND WRITTEN
-- ---------------------------------------------------------------------------------------------

local function share(n, of) return string.format("%d of %d (%.1f%%)", n, of, of > 0 and 100 * n / of or 0) end

local function part(wordings, held)
    local out = {}
    for _, w in ipairs(wordings) do if held == nil or w.held == held then out[#out + 1] = w end end
    return out
end

local function sayShares(name, wordings, say)
    local tagged, lines, taggedLines = 0, 0, 0
    for _, w in ipairs(wordings) do
        lines = lines + w.lines
        if w.tags ~= "" then tagged, taggedLines = tagged + 1, taggedLines + w.lines end
    end
    say(string.format("%s: tagged %s wordings, %s lines", name, share(tagged, #wordings), share(taggedLines, lines)))
end

local function sayTags(NS, wordings, say)
    for _, tag in ipairs(NS.Rules.All("tags")) do
        local n = { [false] = 0, [true] = 0 }
        for _, w in ipairs(wordings) do
            if ("," .. w.tags .. ","):find("," .. tag.id .. ",", 1, true) then n[w.held] = n[w.held] + 1 end
        end
        say(string.format("  %s: %d working, %d held-out", tag.id, n[false], n[true]))
    end
end

local function oftenFirst(a, b)
    if a.lines ~= b.lines then return a.lines > b.lines end
    return a.text < b.text
end

local function writeWorking(folder, wordings)
    local tagged, untagged = {}, {}
    for _, w in ipairs(part(wordings, false)) do table.insert(w.tags == "" and untagged or tagged, w) end
    for file, list in pairs({ untagged = untagged, tagged = tagged }) do
        table.sort(list, oftenFirst)
        for i, w in ipairs(list) do
            list[i] = file == "tagged" and { w.lines, w.players, w.tags, w.raw } or { w.lines, w.players, w.raw }
        end
        Lib.Write(folder, file, list)
    end
end

local function writeTags(NS, folder)
    local rows = {}
    -- the addon gives these two by itself, so no rule may
    for _, tag in ipairs(NS.Rules.All("tags")) do
        if tag.id ~= "addons" and tag.id ~= "languages" then rows[#rows + 1] = { tag.id, tag.name } end
    end
    Lib.Write(folder, "tags", rows)
end

-- ---------------------------------------------------------------------------------------------
-- BEFORE AND AFTER
-- ---------------------------------------------------------------------------------------------

local function writeBefore(folder, wordings)
    local rows = {}
    for i, w in ipairs(wordings) do rows[i] = { w.tags, w.text } end
    Lib.Write(folder, "before", rows)
end

-- Gives each wording the tags it had, `was`. Whether there is anything to compare with.
local function readBefore(folder, wordings)
    local rows = Lib.Read(folder, "before", 2)
    if not rows then return false end
    local was = {}
    for _, row in ipairs(rows) do was[row[2]] = row[1] end
    for _, w in ipairs(wordings) do w.was = was[w.text] or "" end
    return true
end

local function byChance(a, b) return a.chance < b.chance end

--- The held-out wordings for the judges: every one whose tags changed, and others up to `most`, in an order that says nothing.
function Measure.Sample(wordings, most)
    local changed, others = {}, {}
    for _, w in ipairs(part(wordings, true)) do
        w.chance = tonumber(Lib.Fingerprint("sample " .. w.text))
        table.insert(w.was ~= nil and w.was ~= w.tags and changed or others, w)
    end
    table.sort(others, byChance)
    for i = 1, math.max(0, math.min(#others, most - #changed)) do changed[#changed + 1] = others[i] end
    table.sort(changed, byChance)
    return changed
end

-- What a judge said, by the wording's text: a set of tag ids, empty for one that is no ad.
local function readLabels(folder, file, texts)
    local out, n = {}, 0
    for _, row in ipairs(Lib.Read(folder, file, 2) or {}) do
        local text = texts[tonumber(row[1])]
        if text and row[2] then
            local set = {}
            for id in row[2]:gmatch("[%w_]+") do if id ~= "none" then set[id] = true end end
            if not out[text] then n = n + 1 end
            out[text] = set
        end
    end
    return out, n
end

-- The tags in "a,b" that both judges say do not fit, as a set, and whether there is one that only one of them rejects.
local function wrongTags(tags, a, b)
    local wrong, disputed = {}, false
    for id in tags:gmatch("[^,]+") do
        if not a[id] and not b[id] then wrong[id] = true elseif not a[id] or not b[id] then disputed = true end
    end
    return wrong, disputed
end

local function newTally() return { n = 0, tagged = 0, wrong = 0, disputed = 0, missed = 0 } end

local function count(tally, tags, a, b)
    tally.n = tally.n + 1
    if tags == "" then
        if next(a) and next(b) then tally.missed = tally.missed + 1 end
        return
    end
    tally.tagged = tally.tagged + 1
    local wrong, disputed = wrongTags(tags, a, b)
    if next(wrong) then tally.wrong = tally.wrong + 1 elseif disputed then tally.disputed = tally.disputed + 1 end
end

-- Counts, by id, every rule of a wording that gave one of its wrong tags.
local function blame(rules, w, a, b)
    local wrong = wrongTags(w.tags, a, b)
    for _, rule in ipairs(w.rules) do
        for _, tag in ipairs(rule.tags) do
            if wrong[tag] then
                rules[rule.id] = (rules[rule.id] or 0) + 1
                break
            end
        end
    end
end

-- The wrong share of the whole held-out part. All that changed was judged, the rest only as a sample, so each wrong one of
-- the rest stands for as many as were left out.
local function wrongShare(held, tally, field)
    local rest, tagged = 0, 0
    for _, w in ipairs(held) do
        if w.was == w.tags then rest = rest + 1 end
        if w[field] ~= "" then tagged = tagged + 1 end
    end
    local weight = tally.same.n > 0 and rest / tally.same.n or 0
    return tagged > 0 and 100 * (tally.changed.wrong + tally.same.wrong * weight) / tagged or 0
end

--- Hold the rules of before and of now against the judges. Answers { before, now }, each { same, changed, share }, then the rules
--- of now that gave a wrong tag, by id, and how many changed wordings nobody judged.
function Measure.Score(wordings, labelsA, labelsB)
    local held, rules, unjudged, out = part(wordings, true), {}, 0, {}
    for i, field in ipairs({ "was", "tags" }) do
        local tally = { same = newTally(), changed = newTally() }
        for _, w in ipairs(held) do
            local a, b, kind = labelsA[w.text], labelsB[w.text], w.was == w.tags and "same" or "changed"
            if a and b then
                count(tally[kind], w[field], a, b)
                if field == "tags" then blame(rules, w, a, b) end
            elseif field == "tags" and kind == "changed" then
                unjudged = unjudged + 1
            end
        end
        tally.share = wrongShare(held, tally, field)
        out[i] = tally
    end
    return { before = out[1], now = out[2] }, rules, unjudged
end

local function sayTally(name, t, say)
    local n = t.same.tagged + t.changed.tagged
    say(string.format("%s, judged: %d tagged, %d wrong, %d the judges do not agree on, %d ads missed; about %.1f%% of the tagged held-out part is wrong",
        name, n, t.same.wrong + t.changed.wrong, t.same.disputed + t.changed.disputed, t.same.missed + t.changed.missed, t.share))
    say(string.format("  of the %d whose tags changed: %d tagged, %d wrong", t.changed.n, t.changed.tagged, t.changed.wrong))
end

local function score(folder, wordings, say)
    if not readBefore(folder, wordings) then say("nothing to compare with: run it with --before first") return 1 end
    local texts = {}
    for _, row in ipairs(Lib.Read(folder, "sample", 2) or {}) do
        texts[tonumber(row[1])] = table.concat(Lib.Words(row[2] or ""), " ")
    end
    local a, nA = readLabels(folder, "labelsA", texts)
    local b, nB = readLabels(folder, "labelsB", texts)
    if #texts == 0 or nA < #texts or nB < #texts then
        say(string.format("not judged yet: %d and %d of %d labels", nA, nB, #texts))
        return 1
    end
    local s, rules, unjudged = Measure.Score(wordings, a, b)
    sayTally("before", s.before, say)
    sayTally("now", s.now, say)
    local ids = {}
    for id, n in pairs(rules) do ids[#ids + 1] = id .. " " .. n end
    table.sort(ids)
    say("rules behind a wrong tag now: " .. (#ids > 0 and table.concat(ids, ", ") or "none"))
    say(unjudged .. " wordings changed and are not judged")
    return 0
end

local function sample(folder, wordings, most, say)
    if not readBefore(folder, wordings) then say("nothing to compare with: run it with --before first") return 1 end
    local rows = {}
    for i, w in ipairs(Measure.Sample(wordings, most)) do rows[i] = { i, w.raw } end
    Lib.Write(folder, "sample", rows)
    say(#rows .. " held-out wordings are written for the judges, of " .. #part(wordings, true))
    return 0
end

-- ---------------------------------------------------------------------------------------------
-- THE COMMAND
-- ---------------------------------------------------------------------------------------------

local CLIENTS = { forever = true, retail = true }

local function readArgs(args)
    local options, rest = Lib.Options(args, { client = true, before = true, sample = true, score = true })
    if not options then return nil, rest end
    if #rest ~= 1 or not CLIENTS[options.client] or options.sample and not tonumber(options.sample) then
        return nil, "usage: lua tools/chatlog/measure.lua <outside folder> --client=forever|retail [--before | --sample=<n> | --score]"
    end
    return options, rest[1]
end

local function measure(NS, folder, options, wordings, say)
    if options.score then return score(folder, wordings, say) end
    if options.sample then return sample(folder, wordings, tonumber(options.sample), say) end
    sayShares("all", wordings, say)
    sayShares("working", part(wordings, false), say)
    sayShares("held-out", part(wordings, true), say)
    sayTags(NS, wordings, say)
    writeWorking(folder, wordings)
    writeTags(NS, folder)
    if options.before then writeBefore(folder, wordings) end
    return 0
end

--- The command. `say` takes a line for the caller; `addon` stands in for Measure.Addon. Answers the exit code.
function Measure.Main(args, say, addon)
    say = say or print
    local options, folder = readArgs(args)
    if not options then say(folder) return 2 end
    local real, why = Lib.OutsideFolder(folder)
    if not real then say("refused: " .. why) return 2 end
    local rows = Lib.Read(real, "extract", 3)
    if not rows then say("there is no extract in that folder") return 2 end
    local NS = (addon or Measure.Addon)(options.client)
    local wordings = Measure.Wordings(rows)
    Measure.Split(wordings)
    Measure.Judge(NS, wordings)
    return measure(NS, real, options, wordings, say)
end

if ... ~= "module" then os.exit(Measure.Main(arg)) end
return Measure
