local _, NS = ...
-- modules/Regex.lua — a small regex engine for advanced rules: compile a pattern, find its first match, stop at
-- a step limit. Pure: no client call and no frame. What it supports and the choices made: docs/data-flow.md, "Regex conditions".
--
-- A pattern is parsed to a tree, and the tree becomes one function per part. Each takes a position and calls the
-- part after it, so trying again elsewhere is just returning nil. A match builds no table: every pattern reads
-- the same decoded copy of the text, kept until a different text comes.
local Regex = {}
NS.Regex = Regex

local L = NS.L
local INF = math.huge

--- How many steps one Find may take on one message (spec §5), and how long a pattern may be, in characters.
Regex.MAX_STEPS = 5000
Regex.MAX_LENGTH = 500

-- ---------------------------------------------------------------------------------------------
-- CHARACTERS: text as a list of code points, so "." and a class take a whole character
-- ---------------------------------------------------------------------------------------------

-- A byte that is no part of a character keeps a code of its own, above every real one.
local STRAY = 0x110000
-- Before the first character and after the last one: a code no pattern can hold.
local EDGE = -1

-- The code point at byte `i` outside ASCII, and its length in bytes.
local function wide(s, i, lead)
    local len = lead >= 0xF0 and 4 or lead >= 0xE0 and 3 or 2
    if lead < 0xC2 or lead > 0xF4 then return STRAY + lead, 1 end
    local code = lead % (len == 2 and 32 or len == 3 and 16 or 8)
    for k = i + 1, i + len - 1 do
        local b = s:byte(k)
        if not b or b < 0x80 or b > 0xBF then return STRAY + lead, 1 end
        code = code * 64 + b - 0x80
    end
    return code, len
end

-- Fills `codes` and `at` (each character's first byte) from a string; answers how many characters it holds.
local function decode(s, codes, at)
    local n, i, size = 0, 1, #s
    while i <= size do
        local code, len = s:byte(i), 1
        if code >= 128 then code, len = wide(s, i, code) end
        n = n + 1
        codes[n], at[n] = code, i
        i = i + len
    end
    codes[0], codes[n + 1], at[n + 1] = EDGE, EDGE, size + 1
    return n
end

-- Lower and upper case of the letters modules/Clean.lua lowers: ASCII, accented Latin and Cyrillic.
local function lower(c)
    if c < 65 then return c end
    if c <= 90 then return c + 32 end
    if c >= 0xC0 and c <= 0xDE and c ~= 0xD7 then return c + 32 end
    if c >= 0x410 and c <= 0x42F then return c + 32 end
    if c >= 0x400 and c <= 0x40F then return c + 80 end
    return c
end

local function upper(c)
    if c < 97 then return c end
    if c <= 122 then return c - 32 end
    if c >= 0xE0 and c <= 0xFE and c ~= 0xF7 then return c - 32 end
    if c >= 0x430 and c <= 0x44F then return c - 32 end
    if c >= 0x450 and c <= 0x45F then return c - 80 end
    return c
end

-- ---------------------------------------------------------------------------------------------
-- SETS: a character class as a table that answers set[code]. ASCII is worked out when the pattern is
-- compiled, and anything above it on asking.
-- ---------------------------------------------------------------------------------------------

local function within(ranges, c)
    for i = 1, #ranges, 2 do
        if c >= ranges[i] and c <= ranges[i + 1] then return true end
    end
    return false
end

-- `ranges` is a flat list of first and last codes. The text is lower case by the time it is asked about, so a
-- letter is in the set when either of its cases is.
local function newSet(ranges, negated)
    local function has(_, c)
        if c == EDGE then return false end
        return (within(ranges, c) or within(ranges, upper(c))) ~= negated
    end
    local set = setmetatable({}, { __index = has })
    for c = EDGE, 127 do set[c] = has(nil, c) end
    return set
end

-- Every character outside ASCII counts as a letter: cleaning leaves only letters there.
local SHORT = {
    d = { 48, 57 },
    D = { 0, 47, 58, INF },
    w = { 48, 57, 65, 90, 95, 95, 97, 122, 128, INF },
    W = { 0, 47, 58, 64, 91, 94, 96, 96, 123, 127 },
    s = { 9, 13, 32, 32 },
    S = { 0, 8, 14, 31, 33, INF },
}
local SHORT_SET = {}
for letter, ranges in pairs(SHORT) do SHORT_SET[letter] = newSet(ranges, false) end
local WORD = SHORT_SET.w
local ANY = newSet({ 10, 10 }, true)

-- ---------------------------------------------------------------------------------------------
-- PARSING. Every parse function answers its node, or nil and a message the player can act on. Nodes:
--   { "char", code }  { "set", set }  { "assert", "^" | "$" | "b" | "B" }
--   { "seq", node, ... }  { "alt", seq, ... }  { "rep", node, min, max }
-- `p` is the pattern being read: its codes, where each starts, their count, and the position reached.
-- ---------------------------------------------------------------------------------------------

local parseAlt

local function charAt(p, i)
    if i > p.n then return "" end
    return p.src:sub(p.at[i], p.at[i + 1] - 1)
end

local function parseEscape(p)
    local from = p.i
    local c = charAt(p, from + 1)
    p.i = from + 2
    if c == "" then return nil, L["The pattern ends in a lone \\. To find a \\, type it twice."] end
    if SHORT[c] then return { "set", SHORT_SET[c], ranges = SHORT[c] } end
    if c == "b" or c == "B" then return { "assert", c } end
    if c:find("^%d") then
        return nil, L["\\%s at character %d: referring back to a group is not supported."]:format(c, from)
    end
    if c:find("^%a") then
        return nil, L["\\%s at character %d is not supported. Use \\b, \\d, \\w or \\s."]:format(c, from)
    end
    return { "char", p.codes[from + 1] }
end

-- One end of a range, or one member, of a class: its code, or nil and the ranges of a \d, \w or \s.
local function classMember(p)
    if charAt(p, p.i) ~= "\\" then
        p.i = p.i + 1
        return p.codes[p.i - 1]
    end
    local from = p.i
    local node, err = parseEscape(p)
    if not node then return nil, nil, err end
    if node[1] == "assert" then
        return nil, nil, L["\\%s at character %d does not work inside [ ]."]:format(node[2], from)
    end
    return node[1] == "char" and node[2] or nil, node.ranges
end

-- Reads one member or range of a class into `ranges`; answers an error or nil.
local function parseClassItem(p, ranges)
    local from = p.i
    local lo, short, err = classMember(p)
    if err then return err end
    local hi = lo
    if charAt(p, p.i) == "-" and p.i < p.n and charAt(p, p.i + 1) ~= "]" then
        p.i = p.i + 1
        hi, _, err = classMember(p)
        if err then return err end
        if not (lo and hi and lo <= hi) then
            return L["%s at character %d is not a range: put the lower end first."]
                :format(p.src:sub(p.at[from], p.at[p.i] - 1), from)
        end
    end
    if short and lo == nil then
        for _, c in ipairs(short) do ranges[#ranges + 1] = c end
    else
        ranges[#ranges + 1], ranges[#ranges + 2] = lo, hi
    end
end

local function parseClass(p)
    local from = p.i
    p.i = from + 1
    local negated = charAt(p, p.i) == "^"
    if negated then p.i = p.i + 1 end
    local first, ranges = p.i, {}
    -- a ] right after the opening is a member, as in Python
    while p.i == first or charAt(p, p.i) ~= "]" do
        if p.i > p.n then return nil, L["The [ at character %d is never closed."]:format(from) end
        local err = parseClassItem(p, ranges)
        if err then return nil, err end
    end
    p.i = p.i + 1
    return { "set", newSet(ranges, negated) }
end

-- What stands after "(?", when it is not the plain "(?:".
local function groupError(p, from)
    local two, one = charAt(p, from + 2) .. charAt(p, from + 3), charAt(p, from + 2)
    if one == "=" or one == "!" or two == "<=" or two == "<!" then
        return L["The (?%s at character %d: looking ahead or behind is not supported."]
            :format(one == "<" and two or one, from)
    end
    return L["The (? at character %d is not supported. A group is just ( and )."]:format(from)
end

local function parseGroup(p)
    local from = p.i
    p.i = from + 1
    if charAt(p, p.i) == "?" then
        if charAt(p, p.i + 1) ~= ":" then return nil, groupError(p, from) end
        p.i = p.i + 2
    end
    local node, err = parseAlt(p)
    if not node then return nil, err end
    if charAt(p, p.i) ~= ")" then return nil, L["The ( at character %d is never closed."]:format(from) end
    p.i = p.i + 1
    return node
end

-- The repeat standing at the position: its least, its most and the position after it; nil for none. A { that
-- does not hold numbers is an ordinary character.
local FIXED = { ["*"] = { 0, INF }, ["+"] = { 1, INF }, ["?"] = { 0, 1 } }
local function readRepeat(p)
    local c = charAt(p, p.i)
    local fixed = FIXED[c]
    if fixed then return fixed[1], fixed[2], p.i + 1 end
    if c ~= "{" then return nil end
    local all, min, comma, max = p.src:match("^({(%d*)(,?)(%d*)})", p.at[p.i])
    if not all or all == "{}" then return nil end
    if comma == "" then max = min end
    return tonumber(min) or 0, tonumber(max) or INF, p.i + #all
end

local function nothingToRepeat(p, after)
    return L["%s at character %d has nothing in front of it to repeat. To find the character itself, put \\ before it."]
        :format(p.src:sub(p.at[p.i], p.at[after] - 1), p.i)
end

-- The repeat after a node, if there is one.
local function parseRepeat(p, node)
    local min, max, after = readRepeat(p)
    if not min then return node end
    if node[1] == "assert" then return nil, nothingToRepeat(p, after) end
    if min > max then
        return nil, L["%s at character %d: the first number is larger than the second."]
            :format(p.src:sub(p.at[p.i], p.at[after] - 1), p.i)
    end
    p.i = after
    if readRepeat(p) then
        return nil, L["%s at character %d follows another repeat. One is enough."]:format(charAt(p, after), after)
    end
    return { "rep", node, min, max }
end

local ATOM = { ["("] = parseGroup, ["["] = parseClass, ["\\"] = parseEscape }
local function parseAtom(p)
    local c = charAt(p, p.i)
    if ATOM[c] then return ATOM[c](p) end
    local _, _, after = readRepeat(p)
    if after then return nil, nothingToRepeat(p, after) end
    p.i = p.i + 1
    if c == "." then return { "set", ANY } end
    if c == "^" or c == "$" then return { "assert", c } end
    return { "char", p.codes[p.i - 1] }
end

local function parseSeq(p)
    local seq = { "seq" }
    while p.i <= p.n do
        local c = charAt(p, p.i)
        if c == "|" or c == ")" then break end
        local node, err = parseAtom(p)
        if node then node, err = parseRepeat(p, node) end
        if not node then return nil, err end
        seq[#seq + 1] = node
    end
    return seq
end

function parseAlt(p)
    local alt = { "alt" }
    repeat
        local seq, err = parseSeq(p)
        if not seq then return nil, err end
        alt[#alt + 1] = seq
        local more = charAt(p, p.i) == "|"
        if more then p.i = p.i + 1 end
    until not more
    return alt
end

-- ---------------------------------------------------------------------------------------------
-- MATCHING. The text being searched and the steps left are shared by every compiled pattern: one Find runs at a
-- time. A part is a function from a position to the position after the whole match, or nil. Each call is a step,
-- and so is each character a repeat takes. Once none are left every part answers nil at once.
-- ---------------------------------------------------------------------------------------------

local text                       -- the decoded text
local codes, at, n = {}, {}, 0   -- its characters in lower case, where each starts, and how many
local steps = 0

local function finish(i) return i end

local build = {}

-- A run of plain characters, seq[from] to seq[to].
local function run(seq, from, to, nxt)
    local want, len = {}, to - from + 1
    for i = 1, len do want[i] = lower(seq[from + i - 1][2]) end
    local head = want[1]
    return function(i)
        steps = steps - 1
        if steps < 0 or codes[i] ~= head then return nil end
        for k = 2, len do
            if codes[i + k - 1] ~= want[k] then return nil end
        end
        return nxt(i + len)
    end
end

function build.seq(seq, nxt)
    local i = #seq
    while i > 1 do
        local from = i
        if seq[i][1] == "char" then
            while from > 2 and seq[from - 1][1] == "char" do from = from - 1 end
            nxt = run(seq, from, i, nxt)
        else
            nxt = build[seq[i][1]](seq[i], nxt)
        end
        i = from - 1
    end
    return nxt
end

function build.alt(alt, nxt)
    if #alt == 2 then return build.seq(alt[2], nxt) end
    local ways = {}
    for i = 2, #alt do ways[i - 1] = build.seq(alt[i], nxt) end
    return function(i)
        steps = steps - 1
        for w = 1, #ways do
            if steps < 0 then return nil end
            local e = ways[w](i)
            if e then return e end
        end
    end
end

function build.set(node, nxt)
    local set = node[2]
    return function(i)
        steps = steps - 1
        if steps < 0 or not set[codes[i]] then return nil end
        return nxt(i + 1)
    end
end

local HOLDS = {
    ["^"] = function(i) return i == 1 end,
    ["$"] = function(i) return i == n + 1 end,
    b = function(i) return WORD[codes[i - 1]] ~= WORD[codes[i]] end,
    B = function(i) return WORD[codes[i - 1]] == WORD[codes[i]] end,
}
function build.assert(node, nxt)
    local holds = HOLDS[node[2]]
    return function(i)
        steps = steps - 1
        if steps < 0 or not holds(i) then return nil end
        return nxt(i)
    end
end

-- A repeat of one character: take as many as there are, then give them back one at a time.
local function repeatSet(set, min, max, nxt)
    return function(i)
        local last, e = i + max, i
        while e < last and set[codes[e]] do e = e + 1 end
        steps = steps - 1 - (e - i)
        for stop = e, i + min, -1 do
            if steps < 0 then return nil end
            local found = nxt(stop)
            if found then return found end
        end
    end
end

-- A repeat of a group. `count` is how many rounds are done and `start` where the last optional one began: a
-- round that took nothing is not repeated. Both are put back whenever a way fails, because the same repeat can be
-- inside another one and be entered again.
local function repeatGroup(node, min, max, nxt)
    local count, start = 0, nil
    local body
    local function round(i)
        steps = steps - 1
        if steps < 0 then return nil end
        local c, s = count, start
        if c < min or (c < max and i ~= s) then
            count = c + 1
            if c >= min then start = i end
            local e = body(i)
            if e then return e end
            count, start = c, s
            if c < min then return nil end
        end
        return nxt(i)
    end
    body = build[node[1]](node, round)
    return function(i)
        local c, s = count, start
        count, start = 0, nil
        local e = round(i)
        if e then return e end
        count, start = c, s
    end
end

function build.rep(node, nxt)
    local inner, min, max = node[2], node[3], node[4]
    if inner[1] == "set" then return repeatSet(inner[2], min, max, nxt) end
    if inner[1] == "char" then
        local code = lower(inner[2])
        return repeatSet(newSet({ code, code }, false), min, max, nxt)
    end
    return repeatGroup(inner, min, max, nxt)
end

-- ---------------------------------------------------------------------------------------------
-- WHERE A MATCH CAN START. Both answers only save steps: they never change what is found.
-- ---------------------------------------------------------------------------------------------

-- Marks in `first` every ASCII code a match of the node can begin with. True when the node can take nothing, so
-- that what follows it can begin the match too.
local addFirst = {}

function addFirst.char(node, first)
    first[lower(node[2])] = true
    return false
end

function addFirst.set(node, first)
    for c = 0, 127 do first[c] = first[c] or node[2][c] end
    return false
end

function addFirst.assert() return true end

function addFirst.rep(node, first)
    return addFirst[node[2][1]](node[2], first) or node[3] == 0
end

function addFirst.seq(seq, first)
    for i = 2, #seq do
        if not addFirst[seq[i][1]](seq[i], first) then return false end
    end
    return true
end

function addFirst.alt(alt, first)
    local nothing = false
    for i = 2, #alt do nothing = addFirst.seq(alt[i], first) or nothing end
    return nothing
end

-- True when a match that starts anywhere also starts at the beginning of its line: every way in begins with ^, or
-- with a . repeated without end. Without this ".*summon" would look through the whole line once per character.
local function fromLineStart(node)
    if node[1] == "assert" then return node[2] == "^" end
    if node[1] == "rep" then return node[2][2] == ANY and node[4] == INF end
    if node[1] == "seq" then return node[2] ~= nil and fromLineStart(node[2]) end
    if node[1] ~= "alt" then return false end
    for i = 2, #node do
        if not fromLineStart(node[i]) then return false end
    end
    return true
end

-- ---------------------------------------------------------------------------------------------
-- WHAT A MATCH NEEDS: pieces of plain text without which the pattern cannot match, so that most texts are turned
-- away by a plain search. A need is a list of pieces, one of which has to be there.
-- ---------------------------------------------------------------------------------------------

-- The bytes of a character as decode read it.
local function encode(c)
    if c >= STRAY then return string.char(c - STRAY) end
    if c < 0x80 then return string.char(c) end
    local tail, lead = "", c < 0x800 and 0xC0 or c < 0x10000 and 0xE0 or 0xF0
    for _ = 1, c < 0x800 and 1 or c < 0x10000 and 2 or 3 do
        tail = string.char(0x80 + c % 64) .. tail
        c = math.floor(c / 64)
    end
    return string.char(lead + c) .. tail
end

local function shortest(need)
    local least = INF
    for _, piece in ipairs(need) do least = math.min(least, #piece) end
    return least
end

-- The one likelier to be missing: longer pieces, then fewer of them.
local function rarer(a, b)
    local x, y = shortest(a), shortest(b)
    if x ~= y then return x > y end
    return #a < #b
end

-- Adds the needs of a node to a list.
local addNeeds = {}

function addNeeds.char(node, needs) needs[#needs + 1] = { encode(lower(node[2])) } end
function addNeeds.set() end
function addNeeds.assert() end

function addNeeds.rep(node, needs)
    if node[3] > 0 then addNeeds[node[2][1]](node[2], needs) end
end

function addNeeds.seq(seq, needs)
    local piece = ""
    for i = 2, #seq + 1 do
        local node = seq[i]
        if node and node[1] == "char" then
            piece = piece .. encode(lower(node[2]))
        else
            if piece ~= "" then needs[#needs + 1] = { piece } end
            piece = ""
            if node then addNeeds[node[1]](node, needs) end
        end
    end
end

-- Several ways need one piece of any of them, when each has one.
function addNeeds.alt(alt, needs)
    if #alt == 2 then return addNeeds.seq(alt[2], needs) end
    local any = {}
    for i = 2, #alt do
        local way = {}
        addNeeds.seq(alt[i], way)
        if #way == 0 then return end
        table.sort(way, rarer)
        for _, piece in ipairs(way[1]) do any[#any + 1] = piece end
    end
    needs[#needs + 1] = any
end

local function holdsOne(s, need)
    for i = 1, #need do
        if s:find(need[i], 1, true) then return true end
    end
    return false
end

-- ---------------------------------------------------------------------------------------------
-- THE CALLS
-- ---------------------------------------------------------------------------------------------

-- What was compiled, kept until memory is wanted: a change to one rule compiles them all again. Nothing writes to one.
local progs = setmetatable({}, { __mode = "v" })

--- Compile a pattern. Answers the compiled pattern, or nil and a sentence saying what is wrong with it.
function Regex.Compile(pattern)
    if type(pattern) ~= "string" or pattern == "" then return nil, L["The pattern is empty."] end
    local prog = progs[pattern]
    if prog then return prog end
    local p = { src = pattern, codes = {}, at = {}, i = 1 }
    p.n = decode(pattern, p.codes, p.at)
    if p.n > Regex.MAX_LENGTH then
        return nil, L["The pattern is longer than %d characters."]:format(Regex.MAX_LENGTH)
    end
    local tree, err = parseAlt(p)
    if not tree then return nil, err end
    if p.i <= p.n then return nil, L["The ) at character %d closes nothing."]:format(p.i) end
    local first = {}
    if addFirst.alt(tree, first) then first = nil end
    local needs = {}
    addNeeds.alt(tree, needs)
    table.sort(needs, rarer)
    prog = { match = build.alt(tree, finish), first = first, lineStart = fromLineStart(tree), needs = needs }
    progs[pattern] = prog
    return prog
end

--- Whether a text could hold a match at all: false when plain text the pattern needs is not in it. Far cheaper than
--- Find. `s` is in lower case, as NS.Clean.Text leaves it.
function Regex.MayMatch(prog, s)
    for i = 1, #prog.needs do
        if not holdsOne(s, prog.needs[i]) then return false end
    end
    return true
end

local function read(s)
    n = decode(s, codes, at)
    for i = 1, n do codes[i] = lower(codes[i]) end
    text = s
end

local function canStart(prog, i)
    local before, c = codes[i - 1], codes[i]
    if prog.lineStart and before ~= EDGE and before ~= 10 then return false end
    return not prog.first or c >= 128 or prog.first[c]
end

local spent = 0

--- What the last Find cost: its steps, and one for each place it looked at, which takes about as long.
function Regex.Spent() return spent end

--- The first match of a compiled pattern in `s`: its first and last byte, as string.find gives them (a match of
--- nothing ends one before it starts), or nil. A third answer of "steps" means the search was given up after
--- `maxSteps` (Regex.MAX_STEPS by default) without finding out.
function Regex.Find(prog, s, maxSteps)
    if s ~= text then read(s) end
    local most = maxSteps or Regex.MAX_STEPS
    steps = most
    local match = prog.match
    for i = 1, n + 1 do
        if canStart(prog, i) then
            local e = match(i)
            spent = most - steps + i
            if e then return at[i], at[e] - 1 end
            if steps < 0 then return nil, nil, "steps" end
        end
    end
    spent = most - steps + n + 1
    return nil
end
