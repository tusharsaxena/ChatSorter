-- tests/test_regex.lua — modules/Regex.lua: the pattern subset of docs/data-flow.md, "Regex conditions", its errors and its step limit.
-- Every line and name here is made up.
local T = _G.CS_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local function find(pattern, text, maxSteps)
    local prog, err = NS.Regex.Compile(pattern)
    assertTrue(prog ~= nil, ("%s does not compile: %s"):format(pattern, tostring(err)))
    return NS.Regex.Find(prog, text, maxSteps)
end

-- rows of { pattern, text, first, last }, in bytes; no first for no match, and last = first - 1 for a match of nothing
local function spans(rows)
    for _, r in ipairs(rows) do
        local first, last, why = find(r[1], r[2])
        -- what a match needs is in every text that has one
        if first and not r[2]:find("[A-Z\195\208]") then
            assertTrue(NS.Regex.MayMatch(NS.Regex.Compile(r[1]), r[2]), ("/%s/ on %q"):format(r[1], r[2]))
        end
        local got = ("%s-%s %s"):format(tostring(first), tostring(last), tostring(why))
        assertEqual(got, ("%s-%s nil"):format(tostring(r[3]), tostring(r[4])), ("/%s/ on %q"):format(r[1], r[2]))
    end
end

test("regex_table", function()
    spans({
        -- plain characters
        { "summon", "wts summon 2g", 5, 10 }, { "summon", "wts summom 2g" }, { "a", "" }, { "g 2", "wtg 2g", 3, 5 },
        { "ab", "aab", 2, 3 }, { "-", "a-b", 2, 2 }, { "]", "a]", 2, 2 }, { "}", "a}", 2, 2 },
        -- any character
        { "s.m", "wts sum", 5, 7 }, { ".", "" }, { "a.b", "ab a b", 4, 6 }, { "a.b", "a\nb" }, { "...", "abcd", 1, 3 },
        -- classes
        { "[abc]", "xxb", 3, 3 }, { "[a-c]+", "xxabcd", 3, 5 }, { "[^a-c]", "abcd", 4, 4 }, { "[]a]", "x]", 2, 2 },
        { "[^]a]", "]ab", 3, 3 }, { "[a-]", "x-", 2, 2 }, { "[-a]", "x-", 2, 2 }, { "[\\d.]+", "at 1.5k", 4, 6 },
        { "[\\w-]+", "+ a-b", 3, 5 }, { "[\\]\\\\]+", "a]\\", 2, 3 }, { "[a^]", "x^", 2, 2 }, { "[.*+?(|]", "ab+", 3, 3 },
        { "[^\\s]+", " ab ", 2, 3 }, { "[^\\D]", "ab7", 3, 3 }, { "[+--]", "a,", 2, 2 },
        -- short classes
        { "\\d+", "sword 218g", 7, 9 }, { "\\w+", "  ab_1 c", 3, 6 }, { "\\s", "ab c", 3, 3 }, { "\\D+", "12ab3", 3, 4 },
        { "\\W", "ab c", 3, 3 }, { "\\S+", " ab c", 2, 3 },
        -- word edges
        { "\\bport\\b", "sport port", 7, 10 }, { "\\bport\\b", "ports" }, { "port\\b", "sport", 2, 5 },
        { "\\Bport", "port sport", 7, 10 }, { "\\b", "" }, { "\\b", " ab", 2, 1 }, { "\\bg", "2g g", 4, 4 },
        -- ends
        { "^wts", "wts port", 1, 3 }, { "^port", "wts port" }, { "port$", "port port", 6, 9 }, { "^$", "", 1, 0 },
        { "^a|b$", "cab", 3, 3 }, { "$", "ab", 3, 2 }, { "a^b", "ab" }, { "$a", "a" },
        -- groups and choices
        { "(wts|selling) port", "now selling port", 5, 16 }, { "wts|port", "port wts", 1, 4 }, { "a|ab", "ab", 1, 1 },
        { "(a|ab)c", "abc", 1, 3 }, { "(a|ab)(c|bcd)d", "abcd", 1, 4 }, { "(?:ab)+", "xababa", 2, 5 }, { "a(b|)c", "ac", 1, 2 },
        { "x|", "a", 1, 0 }, { "()a", "ba", 2, 2 }, { "((a)(b(c)))", "xabc", 2, 4 }, { "|a", "a", 1, 0 },
        -- repeats
        { "ab?c", "ac abc", 1, 2 }, { "ab*c", "abbbc", 1, 5 }, { "ab+c", "ac abc", 4, 6 }, { "a{2}", "aaa", 1, 2 },
        { "a{2,3}", "aaaa", 1, 3 }, { "a{2,}", "a aaaa", 3, 6 }, { "a{,2}b", "aaab", 2, 4 }, { "a{0}b", "ab", 2, 2 },
        { "(ab){2}", "ab abab", 4, 7 }, { "(ab?){2,3}c", "aabac", 1, 5 }, { "a*", "baa", 1, 0 }, { "a*a", "aaa", 1, 3 },
        { "a.*b", "xaxbxbx", 2, 6 }, { "(a|b)*c", "xabac", 2, 5 }, { "\\d{1,3}g", "1234g", 2, 5 }, { "[ab]{2}c", "babc", 2, 4 },
        -- a { that holds no numbers is a character
        { "a{", "a{", 1, 2 }, { "a{}", "a{}", 1, 3 }, { "{b}", "a{b}", 2, 4 }, { "a{1,b", "a{1,b", 1, 5 },
        -- a repeat of something that can take nothing ends
        { "(a*)*b", "aab", 1, 3 }, { "(a*)+$", "baa", 2, 3 }, { "(a?){3}b", "aab", 1, 3 }, { "(|a)*b", "aab", 1, 3 },
        { "(|a)+b", "aab", 1, 3 }, { "(\\b)*a", "a", 1, 1 }, { "((a|b)*c)*d", "acbcd", 1, 5 }, { "((a{1,2}b)*c){2}", "xabcaabc", 2, 8 },
        -- escapes
        { "1\\.5k", "1.5k", 1, 4 }, { "1\\.5k", "1x5k" }, { "\\(\\)\\[\\{\\|\\*\\+\\?\\^\\$\\\\", "()[{|*+?^$\\", 1, 11 },
        -- where a match may start is worked out from the pattern, and must lose none
        { ".*port", "wts port, port!", 1, 14 }, { ".*b", "a\nab", 3, 4 }, { "(.*a|^b)c", "xbac", 1, 4 }, { "(.*a|b)c", "a bc", 3, 4 },
        { "a?b", "cb", 2, 2 }, { "(a|\\b)c", "b c", 3, 3 }, { "(ab)?c", "xc", 2, 2 },
    })
end)

test("regex_whole_characters", function()
    spans({
        { "м.ч", "wts меч", 5, 10 }, { "^.$", "剑", 1, 3 }, { "[а-я]+", "wts меч 2g", 5, 10 }, { "é+", "éé", 1, 4 },
        { "\\w+", "épée 2g", 1, 6 }, { "\\bмеч\\b", "меч", 1, 6 }, { "[^a]", "剑", 1, 3 }, { "[éa]b", "éb", 1, 3 },
        -- a byte that is no character is taken alone
        { "a.b", "a\195b", 1, 3 }, { ".", "\255", 1, 1 }, { "a.b", "a\195\169b", 1, 4 }, { "é", "\195" },
    })
end)

test("regex_ignores_case", function()
    spans({
        { "WTS (Port|SUMMON)", "wts summon", 1, 10 }, { "wts", "WTS", 1, 3 }, { "[A-C]+", "xabc", 2, 4 },
        { "[a-c]+", "xABC", 2, 4 }, { "[^A-C]", "abcD", 4, 4 }, { "[Z-_]", "az", 2, 2 }, { "A{2}", "aA", 1, 2 },
        { "ÉPÉE", "épée", 1, 6 }, { "[А-Я]+Ё", "мечё", 1, 8 }, { "меч", "МЕЧ", 1, 6 }, { "×÷", "÷×" },
        -- the letter after a backslash keeps its case: \W is not \w
        { "\\W", "ab" },
    })
end)

-- rows of { pattern, a piece of the message }
test("regex_bad_patterns_explained", function()
    local rows = {
        { "", "empty" }, { "wts (port", "( at character 5 is never closed" }, { "((a)", "( at character 1 is never closed" },
        { "port)", ") at character 5 closes nothing" }, { "a|b)c", ") at character 4 closes nothing" },
        { "wts [abc", "[ at character 5 is never closed" }, { "[]", "[ at character 1 is never closed" },
        { "[^]", "[ at character 1 is never closed" }, { "[a-", "[ at character 1 is never closed" },
        { "*a", "* at character 1 has nothing" }, { "a|+", "+ at character 3 has nothing" }, { "(?", "(? at character 1" },
        { "(*)", "* at character 2 has nothing" }, { "{2}", "{2} at character 1 has nothing" }, { "^*", "* at character 2 has nothing" },
        { "\\b+", "+ at character 3 has nothing" }, { "a**", "* at character 3 follows another repeat" },
        { "a+?", "? at character 3 follows another repeat" }, { "a{2}{3}", "{ at character 5 follows another repeat" },
        { "a{3,2}", "{3,2} at character 2: the first number is larger" },
        { "a(?=b)", "(?= at character 2: looking ahead or behind" }, { "(?!b)", "(?! at character 1: looking ahead" },
        { "(?<=b)", "(?<= at character 1: looking ahead" }, { "(?<!b)", "(?<! at character 1: looking ahead" },
        { "(?i)a", "(? at character 1 is not supported" }, { "(?P<x>a)", "(? at character 1 is not supported" },
        { "(a)\\1", "\\1 at character 4: referring back" }, { "[\\1]", "\\1 at character 2: referring back" },
        { "\\q", "\\q at character 1 is not supported" }, { "a\\", "ends in a lone \\" }, { "[a\\", "ends in a lone \\" },
        { "[\\b]", "\\b at character 2 does not work inside" }, { "[z-a]", "z-a at character 2 is not a range" },
        { "[a-\\d]", "a-\\d at character 2 is not a range" }, { "[\\w-a]", "\\w-a at character 2 is not a range" },
        { ("a"):rep(501), "longer than 500" },
        -- positions count characters, not bytes
        { "меч)", ") at character 4" },
    }
    for _, r in ipairs(rows) do
        local ok, prog, err = pcall(NS.Regex.Compile, r[1])
        assertTrue(ok, r[1] .. " raised: " .. tostring(prog))
        assertEqual(prog, nil, r[1])
        assertTrue(type(err) == "string" and err:find(r[2], 1, true) ~= nil, r[1] .. " -> " .. tostring(err))
    end
    assertEqual((NS.Regex.Compile(nil)), nil)
    assertEqual((NS.Regex.Compile(42)), nil)
    -- the longest and deepest pattern allowed neither raises when compiled nor when run
    assertEqual(find(("("):rep(249) .. "a" .. (")"):rep(249), "ba"), 2)
end)

test("regex_step_limit", function()
    assertEqual(NS.Regex.MAX_STEPS, 5000)
    local text = ("a"):rep(40)
    -- red under: no limit, where this tries more than a trillion ways
    for _, limit in ipairs({ 5000, false }) do
        local first, last, why = find("(a+)+b", text, limit or nil)
        assertEqual(first, nil)
        assertEqual(last, nil)
        assertEqual(why, "steps")
    end
    -- the limit is the caller's, a small one stops a search a larger one finishes, and the next search starts afresh
    local _, _, why = find("a+b", text, 100)
    assertEqual(why, "steps")
    local first, last, none = find("a+b", text .. "b", 100)
    assertEqual(("%s-%s %s"):format(first, last, tostring(none)), "1-41 nil")
    -- a repeat of nothing, thousands of times, is steps too and not a stack overflow
    _, _, why = find("(){99999}a", "a", 5000)
    assertEqual(why, "steps")
end)

test("regex_ordinary_rules_stay_under_the_limit", function()
    -- red under: a leading .* that is tried again from every character
    local line = ("sample words for a long line "):rep(9):sub(1, 255)
    for _, pattern in ipairs({ ".*summon.*port", "(wts|selling).*(summon|port)", "\\b(wts|wtb|lf\\d?m?)\\b.*\\b\\d+g\\b",
        "(.*summon|.*port)", "\\w+ing summon" }) do
        local first, _, why = find(pattern, line)
        assertEqual(first, nil, pattern)
        assertEqual(why, nil, pattern)
    end
end)

test("regex_knows_what_it_needs", function()
    for _, r in ipairs({
        { "\\b(wts|selling)\\b.*\\bsample7\\b", "wts sample7", "wts sample8" },
        { "\\b(WTS|selling)\\b.*\\bsample7\\b", "selling sample7", "buying sample7" },
        { "(port|(sum|x)mon(er)?)", "summon", "sum" },
        { "ab?c+", "ac", "ab" },
        { "(gem){2,}", "gemgem", "ge" },
        { "\195\137p\195\169e", "\195\169p\195\169e", "epee" },
        -- what may be left out is not needed, nor a choice with a way that needs nothing
        { "(gem)*\\d", "7" }, { "gem|\\d", "7" }, { "[gx]m?", "g" }, { "(gem|)", "" },
    }) do
        local prog = NS.Regex.Compile(r[1])
        assertEqual(NS.Regex.MayMatch(prog, r[2]), true, r[1] .. " on " .. r[2])
        if r[3] then assertEqual(NS.Regex.MayMatch(prog, r[3]), false, r[1] .. " on " .. r[3]) end
    end
end)

test("regex_one_pattern_many_texts", function()
    -- red under: a repeat that keeps its count from the last search, found or given up
    local prog = NS.Regex.Compile("^((ab?){2}c)+$")
    for _ = 1, 2 do
        assertEqual(NS.Regex.Find(prog, "abacaac"), 1)
        assertEqual(NS.Regex.Find(prog, "abc"), nil)
        assertEqual(select(3, NS.Regex.Find(prog, "abacaac", 4)), "steps")
    end
end)

test("regex_no_garbage", function()
    -- red under: a table or string built per search
    local progs = {}
    for i, pattern in ipairs({ "(wts|wtb).*port", "(a|b)+c", "[x-z]{2}" }) do progs[i] = NS.Regex.Compile(pattern) end
    local texts = { "wts summon in the sample city", "abab and more sample words" }
    for _, s in ipairs(texts) do NS.Regex.Find(progs[1], s) end
    collectgarbage("collect")
    collectgarbage("stop")
    local before = collectgarbage("count")
    for i = 1, 200 do
        for k = 1, #progs do NS.Regex.Find(progs[k], texts[i % 2 + 1]) end
    end
    local grown = collectgarbage("count") - before
    collectgarbage("restart")
    assertTrue(grown < 1, ("600 searches left %.1f KB behind"):format(grown))
end)
