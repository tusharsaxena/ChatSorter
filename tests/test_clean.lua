-- tests/test_clean.lua — modules/Clean.lua: one chat line in, clean text, words and price out. Every line and
-- name here is made up.
local T = _G.CS_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local function text(raw) return NS.Clean.Text(raw).text end
local function price(raw) return NS.Clean.Text(raw).price end

-- rows of { raw, expected }
local function each(rows, fn)
    for _, r in ipairs(rows) do assertEqual(fn(r[1]), r[2], ("%q"):format(r[1])) end
end

test("clean_strips_icons_colors", function()
    each({
        { "{rt4}SUMMON", "summon" },
        { "{RT4}SUMMON{Star}tanaris{skull}", "summon tanaris" },
        -- only the game's own icon names go: anything else in braces is a word
        { "{summon} {rt9}", "summon rt9" },
        { "|cffff0000W|r|CFF00FF00TS|R summon", "wts summon" },
        { "|cnIQ4:WTS|r summon", "wts summon" },
        { "WTS|TInterface\\Icons\\Sample:0|tsummon|A:Sample-Atlas:17:15|anow", "wts summon now" },
        { "one||two|nthree", "one two three" },
    }, text)
end)

test("clean_link_name_kept", function()
    each({
        { "WTS |cffa335ee|Hitem:19019::::::::60:::::|h[Sample Sword]|h|r cheap", "wts sample sword cheap" },
        { "WTS|cnIQ4:|Hitem:19019|h[Sample Sword]|h|r2g", "wts sample sword 2g" },
        { "|Hitem:1|h[Sample Ore |A:Sample-Tier3:17:15::1|a]|h|Hitem:2|h[Mock Bar]|h", "sample ore mock bar" },
        -- a broken link loses nothing after it
        { "wts |Hitem:1 sword", "wts hitem 1 sword" },
    }, text)
    -- the link's own numbers are not an amount
    assertEqual(price("|Hitem:50g:2k|h[Sample Sword]|h"), nil)
end)

test("clean_punctuation_to_spaces", function()
    each({
        { "  WTS:::summon!!!  Tanaris/Gadgetzan...", "wts summon tanaris gadgetzan" },
        { "WTS summon, 1.5k. Now", "wts summon 1.5k now" },
        { "1,234,567g and 1,5k", "1234567g and 1.5k" },
    }, text)
    local c = NS.Clean.Text("WTS summon summon")
    assertEqual(table.concat(c.words, "|"), "wts|summon|summon")
    assertTrue(c.set.wts and c.set.summon, "the set holds each word")
end)

test("clean_glued_opening", function()
    each({
        { "WTSGreenhammer 218g", "wts greenhammer 218g" },
        { "wtbore WTTmockbar", "wtb ore wtt mockbar" },
        { "LFTank LFMTank LFGuild LFMage LFGDungeon", "lf tank lfm tank lf guild lf mage lfg dungeon" },
        -- whole words that only start like one
        { "wts wtss lfg lfm lf2m LFR LFGs", "wts wtss lfg lfm lf2m lfr lfgs" },
        { "wtsell WTSelling wtbuying wttrade WTTrading", "wtsell wtselling wtbuying wttrade wttrading" },
        -- red under: a thing whose first letters look like the rest of "selling", "buying" or "trading"
        { "WTSElixir WTSElemental wtselixir", "wts elixir wts elemental wts elixir" },
        { "WTBUyen WTTRare", "wtb uyen wtt rare" },
    }, text)
end)

test("clean_prices", function()
    each({
        { "summon 2g", "2g" }, { "summon 2 G", "2g" }, { "sword 1.5k", "1.5k" }, { "sword 1,5k", "1.5k" },
        { "sword 50g", "50g" }, { "[Sample Sword]50g!", "50g" }, { "sword 50 gold", "50g" },
        { "sword 1,234,567g", "1234567g" }, { "sword 2k gold", "2k" }, { "water 50 silver", "50s" },
        { "port 2g50s", "2g50s" }, { "port 5-10g", "10g" }, { "first 3g then 9g", "3g" },
        { "8% off", nil }, { "8% gold", nil }, { "in 2h", nil }, { "30 min", nil }, { "lvl 20 mage", nil },
        { "LF 5 - gold run", nil }, { "3 good sellers", nil }, { "mock2g", nil }, { "no price", nil },
        { "2.5k rio", nil }, { "need 3k+ score, 40g", "40g" }, { "3.5k gs", nil }, { "3.5k gearscore, 20g", "20g" },
    }, price)
end)

test("clean: a price with spaces, dots or a comma in it", function()
    -- red under: only the last part of the number read
    each({
        { "sword 20 000g", "20000g" }, { "sword 1 500 000g", "1500000g" }, { "sword 2.500.000g", "2500000g" }, { "sword 20.000g", "20000g" },
        { "sword 1 500 gold", "1500g" }, { "(20 000 g)", "20000g" }, { "20 000k", "20000k" }, { "sword 1,5g", "1.5g" }, { "sword 1,25 gold", "1.25g" },
        { "sword 1.500k", "1.500k" }, { "sword 1.5g", "1.5g" }, { "1,5 k", "1.5k" },
        { "port 2g 50s", "2g50s" }, { "port 2 gold 50 silver", "2g50s" }, { "port 2g 50 stacks", "2g" }, { "port 2g, 50s cast", "2g" },
        -- two numbers, not one
        { "sword x20 200g", "200g" }, { "boost lvl 60 100g", "100g" }, { "boost 1 to 60 100g", "100g" }, { "boost 1-60 100g", "100g" },
        { "20 stacks 200g", "200g" }, { "1 60 100g", "100g" }, { "ore 20 20g", "20g" }, { "ports 1,2,3g", "3g" }, { "sword 0 500g", "500g" },
        -- 000 is no number of its own, whatever stands in front
        { "offers up to 20 000g", "20000g" }, { "robe down to 20 000g", "20000g" }, { "wts 5 x 20 000g", "20000g" }, { "offers up to 1 500 000g", "1500000g" },
        { "lvl 60 100 000g", "100000g" }, { "boost 1 to 60 500 000g", "500000g" }, { "offers 10-20 000g", "20000g" }, { "robe to 2.500.000g", "2500000g" },
        { "robe,20 000g", "20000g" }, { "robe,20 500g", "20500g" },
        -- a key's level or a count before a price in k
        { "wts key 10 500k", "500k" }, { "wts key 12 100k and 13 150k", "100k" }, { "wts 2 200k", "200k" }, { "wts sample 1,2,3 500g", "500g" },
        { "wts sample 1.2.3 500g", "500g" },
        -- the end of a level range, a key's level, or a number glued to a letter or a sign. red under: 000g, or both numbers as one
        { "wts boost 1-60 20 000g", "20000g" }, { "wts boost 1-60 1 500 000g", "1500000g" }, { "wts boost 1 - 60 20 000g", "20000g" },
        { "wts +10 20 000g", "20000g" }, { "wts +15 100 000g", "100000g" }, { "wts +2 100 000g", "100000g" }, { "wts 3v3 100 000g", "100000g" },
        { "wts 4/4 100 000g", "100000g" }, { "wts sample x2 1 500 000g", "1500000g" }, { "wts sample,x20 000g", "20000g" },
        { "wts sample 1 60 20 000g", "20000g" }, { "wts 2 10 20 000g", "20000g" },
        { "wts sample 1, 2, 3 500g", "500g" }, { "wts sample 1,2,3 100 000g", "100000g" }, { "wts sample 1, 2, 3 100 000g", "100000g" },
        -- an amount all the same: after a dash or a slash that no count stands before, in a range of prices, and after one number and a comma
        { "robe -1 500 000g", "1500000g" }, { "robe/1 500 000g", "1500000g" }, { "robe 2-1 500 000g", "1500000g" }, { "offers 500 000-1 500 000g", "1500000g" },
        { "offers 500000/20 500 000g", "20500000g" }, { "lvl 60, 20 500g", "20500g" }, { "lvl 60, 1 500 000g", "1500000g" }, { "robe -20 500g", "500g" },
        { "wts sample 10-20.000g", "20000g" },
    }, price)
    -- the words agree with the price, so a rule or a search finds it
    assertEqual(text("WTS sword 20 000g or 2.500.000 gold, 1,5g"), "wts sword 20000g or 2500000 gold 1.5g")
    assertEqual(text("wts key 10 500k"), "wts key 10 500k")
    assertEqual(text("LF 2 300 raiders, version 1.234"), "lf 2 300 raiders version 1.234")
end)

test("clean: 50s is silver where something is sold or bought", function()
    each({
        { "wts sample ore 50s", "50s" }, { "i want to buy sample sword 50s", "50s" }, { "sample ore for sale, 80s each", "80s" }, { "selling water 5s a stack", "5s" },
        { "wts port 1g or 50s", "1g" }, { "wtb ore 50 s", "50s" },
        -- seconds, levels and years
        { "LFM, starting in 30s", nil }, { "back in 30s, wts summons", nil }, { "wts sample trinket, 45s cooldown", nil }, { "wts boost lvl 50s", nil },
        { "LFG any 50s dungeon", nil }, { "songs of the 80s for sale", nil }, { "wts 100s of herbs", nil }, { "wts sample trinket, 30s cd, 5g", "5g" },
    }, price)
end)

test("clean_utf8_kept", function()
    each({
        { "WTS Épée Élégante 2g", "wts épée élégante 2g" },
        { "ПРОДАМ Меч Ёлка summon", "продам меч ёлка summon" },
        { "出售 summon 剑", "出售 summon 剑" },
        -- typographic marks, symbols and emoji are punctuation; a character of no width is nothing
        { "WTS★summon★“now”—2g，ok😀yes", "wts summon now 2g ok yes" },
        { "su\226\128\139mmon", "summon" },
        { "WTS\194\160summon", "wts summon" },
    }, text)
    -- bytes that are no character neither raise nor reach into their neighbors
    assertEqual(text("wts \195 \255\128 summon"), "wts \195 \255\128 summon")
end)

test("clean: a message is shown without the signs that would be empty boxes", function()
    local shown = T.NS.Clean.Shown
    assertEqual(shown("\226\150\186 WTS \226\151\132 \226\150\172 SAMPLE RUN \226\150\172 now \240\159\148\165"), "WTS SAMPLE RUN now")
    assertEqual(shown("go\226\128\139ld"), "gold")
    assertEqual(shown("ilvl \226\137\165 680, 10g \226\134\146 5g"), "ilvl >= 680, 10g -> 5g")
    assertEqual(shown("|cffffffff\226\152\133|r"), "|cffffffff\226\152\133|r", "only a star, in color")
    -- letters, dashes, quotes, the bullet and a link stay
    for _, line in ipairs({ "plain  text", "Mock\195\169 \226\128\148 \226\128\156sample\226\128\157 \226\128\162 5\226\130\172", "|cffffffff|Hitem:1|h[Sample]|h|r",
        "\208\159\209\128\208\184" }) do assertEqual(shown(line), line) end
    assertEqual(shown("\226\150\186"), "\226\150\186", "nothing else in it")
end)

test("clean_empty", function()
    for _, raw in ipairs({ "", "   ", "!!! ...", "{rt1}{rt2}", "|r", "★★" }) do
        local c = NS.Clean.Text(raw)
        assertEqual(c.text, "", raw)
        assertEqual(#c.words, 0, raw)
        assertEqual(next(c.set), nil, raw)
        assertEqual(c.price, nil, raw)
    end
    assertEqual(NS.Clean.Text(nil).text, "")
end)

test("clean_reuses_a_table", function()
    -- red under: an answer that leaves the last message's words behind
    local c = NS.Clean.Text("WTS summon tanaris 2g")
    local words, set = c.words, c.set
    assertTrue(NS.Clean.Text("hello there", c) == c, "the table handed in is the answer")
    assertTrue(c.words == words and c.set == set, "and so are its own tables")
    assertEqual(c.text, "hello there")
    assertEqual(table.concat(c.words, "|"), "hello|there")
    assertEqual(c.set.wts, nil)
    assertEqual(c.price, nil)
end)
