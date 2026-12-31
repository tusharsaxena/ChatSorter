-- tests/test_chatlog_tools.lua — the scripts that read a chat log (tools/chatlog/): that only public lines come out, without
-- a name, that the figures are right and that a leak is found. The log is made up, as is everybody in it. The folders these
-- cases work in are made beside the system's temporary files and taken away again.
local T = _G.CS_TEST
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local Lib = dofile("tools/chatlog/lib.lua")
local Extract = assert(loadfile("tools/chatlog/extract.lua"))("module")
local Measure = assert(loadfile("tools/chatlog/measure.lua"))("module")
local Leak = assert(loadfile("tools/chatlog/leakcheck.lua"))("module")

-- ---------------------------------------------------------------------------------------------
-- THE MADE-UP LOG
-- ---------------------------------------------------------------------------------------------

local AT = "12/30 14:05:12.345  "

-- Every line that is nobody else's business holds this word, so that one search shows whether any came through.
local SECRET = "zzsecret"

local PUBLIC = {
    "[2. Trade - Sampletown] Samplebob-Mockrealm: WTS |cff1eff00|Hitem:123:Player-1-ABCDEF:0|h[Sample Blade]|h|r 5g",
    "|Hchannel:channel:1|h[1. General - Sampletown]|h |Hplayer:Mockanna:12:CHANNEL|h[Mockanna]|h: anyone seen samplebob today",
    "[1. General - Sampletown] Mockanna: hello there",
    "[4. LookingForGroup] [Mock Stonefoot]: LFM Sample Deep, need tank",
    "[3. Trade (Services) - City] <Away>Samplebob-Mockrealm: LF tailor, my mats",
    "[1. General] |TInterface\\Icon:0|tMockanna: Mock Stonefoot sells it, ask stonefoot or friend#12345 at discord.gg/abcdef",
    "[2. Trade - Sampletown] Summon: any summon to Sampletown?",
}

-- Every other form there is, and some that try to look like a public one.
local OTHERS = {
    "Mockanna whispers: zzsecret one",
    "To Mockanna: zzsecret two",
    "To [Mockanna]: zzsecret three",
    "|Hplayer:Mockanna:1:WHISPER|h[Mockanna]|h whispers: zzsecret",
    "Mockanna whispers: [2. Trade - Sampletown] Samplebob: zzsecret",
    "To Mockanna: [2. Trade - Sampletown] Samplebob: zzsecret",
    "|HBNplayer:|Kq1|k:1:2:BN_WHISPER:|Kq1|k|h[|Kq1|k]|h whispers: zzsecret",
    "To |Kq1|k: zzsecret",
    "|Kq1|k has come online. zzsecret",
    "|Hchannel:GUILD|h[Guild]|h Mockanna: zzsecret",
    "[Guild] Mockanna: zzsecret",
    "Guild Message of the Day: zzsecret",
    "|Hchannel:OFFICER|h[Officer]|h Mockanna: zzsecret",
    "|Hchannel:PARTY|h[Party]|h Mockanna: zzsecret",
    "[Party Leader] Mockanna: zzsecret",
    "|Hchannel:RAID|h[Raid]|h Mockanna: zzsecret",
    "[Raid Leader] Mockanna: zzsecret",
    "[Raid Warning] Mockanna: zzsecret",
    "|Hchannel:INSTANCE_CHAT|h[Instance]|h Mockanna: zzsecret",
    "[Instance Leader] Mockanna: zzsecret",
    "Mockanna says: zzsecret",
    "Mockanna yells: zzsecret",
    "[Mockanna] says: zzsecret",
    "Mockanna waves at you. zzsecret",
    "You receive loot: zzsecret",
    "Quest accepted: zzsecret",
    "[5. Sample Friends] Mockanna: zzsecret",
    "|Hchannel:channel:6|h[6. Sample Community - General]|h Mockanna: zzsecret",
    "[7. tradesecrets] Mockanna: zzsecret",
    "[8. General Friends] Mockanna: zzsecret",
    "[8. General (Sample Friends)] Mockanna: zzsecret",
    "[8. Trade (Sample Friends) - Sampletown] Mockanna: zzsecret",
    "[8. LookingForGroup (Sample Friends)] Mockanna: zzsecret",
    "[22. LocalDefense - Sampletown] zzsecret is under attack!",
    "[2. Trade - Sampletown] Owner changed to zzsecret",
    "[2. Trade - Sampletown] 12:30 zzsecret: no name",
    "[2. Trade - Sampletown] Some thing the game says: zzsecret",
    "Joined Channel: [2. Trade - Sampletown] zzsecret",
    "|cffff0000Sample Addon|r: zzsecret",
}

local WITHOUT_TIME = { "[2. Trade - Sampletown] Mockanna: zzsecret", "zzsecret", "", "12/30 [2. Trade] Mockanna: zzsecret" }

local function theLog()
    local lines = {}
    for i = 1, math.max(#PUBLIC, #OTHERS) do      -- mixed, as they come
        if OTHERS[i] then lines[#lines + 1] = AT .. OTHERS[i] end
        if PUBLIC[i] then lines[#lines + 1] = AT .. PUBLIC[i] end
        if WITHOUT_TIME[i] then lines[#lines + 1] = WITHOUT_TIME[i] end
    end
    return table.concat(lines, "\r\n") .. "\r\n"
end

-- ---------------------------------------------------------------------------------------------
-- FOLDERS AND COMMANDS
-- ---------------------------------------------------------------------------------------------

local function newFolder()
    local name = os.tmpname()
    os.remove(name)
    name = name .. "-cs-chatlog"
    assert(select(2, Lib.Capture("mkdir -p " .. Lib.Quote(name))), "no folder for the case")
    return name
end

local function write(path, text)
    local f = assert(io.open(path, "wb"))
    f:write(text)
    f:close()
end

local function read(path)
    local f = io.open(path, "rb")
    local text = f and f:read("*a")
    if f then f:close() end
    return text
end

-- Runs a case in a folder { log, out, repo } of its own and takes it away whatever happens.
local function inFolder(run)
    local top = newFolder()
    write(top .. "/made-up.txt", theLog())
    local ok, err = pcall(run, { log = top .. "/made-up.txt", out = newFolder(), top = top })
    os.execute("rm -rf " .. Lib.Quote(top))
    if not ok then error(err, 0) end
end

-- A script's answer and all it printed, as one text.
local function call(tool, args, ...)
    local said = {}
    local code = tool.Main(args, function(line) said[#said + 1] = line end, ...)
    return code, table.concat(said, "\n")
end

local function shippedFor(client)
    local iNS = T.newAddon()
    iNS.Compat.ClientKey = function() return client end
    iNS.addon:OnInitialize()
    return iNS
end

-- ---------------------------------------------------------------------------------------------
-- THE EXTRACT
-- ---------------------------------------------------------------------------------------------

test("chatlog: no line but a public channel's comes out", function()
    for _, body in ipairs(OTHERS) do assertEqual(Extract.Line(AT .. body), nil, body) end
    for _, line in ipairs(WITHOUT_TIME) do assertEqual(Extract.Line(line), nil, line) end
    for _, body in ipairs(PUBLIC) do assertTrue(Extract.Line(AT .. body) ~= nil, body) end
    inFolder(function(f)
        local code, said = call(Extract, { f.log, f.out })
        assertEqual(code, 0, said)
        local rows = Lib.Read(f.out, "extract", 3)
        assertEqual(#rows, #PUBLIC, "the public lines and nothing else")
        for name in pairs(Lib.FILES) do
            assertTrue(not (read(Lib.Path(f.out, name)) or ""):lower():find(SECRET, 1, true), name .. " holds a private line")
        end
        assertTrue(said:find("kept " .. #PUBLIC .. " lines", 1, true) ~= nil, said)
        assertTrue(said:find("dropped " .. #OTHERS + #WITHOUT_TIME .. " lines", 1, true) ~= nil, said)
        os.execute("rm -rf " .. Lib.Quote(f.out))
    end)
end)

test("chatlog: every player is a number, where they speak and where they are named", function()
    inFolder(function(f)
        local _, said = call(Extract, { f.log, f.out })
        local rows = Lib.Read(f.out, "extract", 3)
        local all = (read(Lib.Path(f.out, "extract")) .. read(Lib.Path(f.out, "names")) .. said):lower()
        for _, name in ipairs({ "samplebob", "mockanna", "stonefoot", "mockrealm", "player-1", "friend#", "abcdef" }) do
            assertTrue(not all:find(name, 1, true), name .. " is still there")
        end
        assertEqual(rows[1][1], rows[5][1], "one player, one number")
        assertTrue(rows[1][1] ~= rows[2][1])
        assertTrue(rows[2][3]:find(rows[1][1], 1, true) ~= nil, "a name in the text becomes the sender's number")
        local stonefoot = rows[4][1]
        assertEqual(select(2, rows[6][3]:gsub(stonefoot, "")), 2, "a name of two words, whole and in part")
        assertEqual(rows[7][3], "any summon to Sampletown?", "a word the rules ship stays, though somebody is called that")
        assertEqual(table.concat({ rows[1][2], rows[2][2], rows[4][2], rows[5][2] }, " "), "trade general lfg services")
        os.execute("rm -rf " .. Lib.Quote(f.out))
    end)
end)

test("chatlog: a custom channel is read only when it is named", function()
    local line = AT .. "[5. Sampleworld] Mockanna: hello"
    assertEqual(Extract.Line(line), nil)
    assertEqual(select(2, Extract.Line(line, { sampleworld = true })), "#sampleworld")
end)

test("chatlog: a numbered copy of a game's channel is that channel, and a name that only looks like one is not", function()
    local function key(name) return (select(2, Extract.Line(AT .. "[5. " .. name .. "] Mockanna: hello"))) end
    assertEqual(key("LookingForGroup 6"), "lfg")
    assertEqual(key("Trade 2 - Sampletown"), "trade")
    for _, name in ipairs({ "LookingForGroup6", "LookingForGroup six", "Trade 2 Friends", "General 3x" }) do
        assertEqual(Extract.Line(AT .. "[5. " .. name .. "] Mockanna: hello"), nil, name)
    end
end)

local function linesOf(list)
    local i = 0
    return function()
        i = i + 1
        return list[i] and AT .. list[i]
    end
end

test("chatlog: a raid icon stays one, though somebody has its name", function()
    -- red under: "{star}" turned into a player's number
    local rows = Extract.Lines(linesOf({ "[2. Trade - Sampletown] Star: {star} for star", "[2. Trade - Sampletown] Mockanna: {Star}star {star" }))
    assertEqual(rows[1][3], "{star} for p1")
    assertEqual(rows[2][3], "{Star}p1 {p1")
end)

test("chatlog: a channel that is dropped is told by its players too, in every form of line", function()
    local _, _, counts = Extract.Lines(linesOf({
        "|Hchannel:channel:5|h[5. Sampleworld]|h |Hplayer:Samplebob:1:CHANNEL|h[Samplebob]|h: one",
        "|Hchannel:channel:5|h[5. Sampleworld]|h |Hplayer:Mockanna:2:CHANNEL|h[Mockanna]|h: two",
        "[5. Sampleworld] <Away>Mockanna: three",
        "[5. Sampleworld] [Mock Stonefoot]: four",
        "[5. Sampleworld] Owner changed to Mockanna",
    }))
    assertEqual(counts.others.Sampleworld.lines, 5)
    assertEqual(counts.others.Sampleworld.players, 3)
end)

test("chatlog: a name is found beside any mark, and when it opens like an ad", function()
    local rows = Extract.Lines(linesOf({
        "[1. General] Samplebob: hello",
        "[1. General] Wtsmocka: hello",
        "[1. General] Mockanna: Samplebob\226\128\153s shop, samplebob\226\128\148scammer, \226\128\156SAMPLEBOB\226\128\157 and wtsmocka",
    }))
    assertEqual(rows[3][3], "p1\226\128\153s shop, p1\226\128\148scammer, \226\128\156p1\226\128\157 and p2")
end)

test("chatlog: an invite to somebody's server is taken out, however it is written", function()
    for _, invite in ipairs({ "discord.gg/MockCode1", "DISCORD.GG/MockCode1", "https://Discord.com/invite/MockCode1",
        "discordapp.com/invite/MockCode1", "discord . gg / MockCode1" }) do
        local rows = Extract.Lines(linesOf({ "[1. General] Mockanna: join " .. invite .. " today" }))
        assertTrue(not rows[1][3]:find("MockCode1", 1, true), invite)
        assertTrue(rows[1][3]:find("^join .* today$") ~= nil, rows[1][3])
    end
end)

test("chatlog: a short name cannot be read back from its fingerprint", function()
    local seen = {}
    for _, name in ipairs({ "mocka", "mockb", "moc", "samplebob", "" }) do
        local print = Lib.NamePrint(name)
        assertEqual(Lib.NamePrint(name), print)
        assertTrue(not seen[print], "two names, one fingerprint")
        seen[print] = true
        local h, back = tonumber(print:match("%d+")), ""
        while h >= 1 do
            local byte = h % 257
            back, h = (byte < 256 and string.char(byte) or "") .. back, (h - byte) / 257
        end
        assertTrue(name == "" or not back:find(name, 1, true), "it is the name in another base")
    end
end)

test("chatlog: no extract goes in a repo or beside the log, and nothing is left behind there", function()
    inFolder(function(f)
        local root = Lib.Capture("pwd -P"):match("[^\n]+")
        for _, folder in ipairs({ root .. "/chatlog-extract", root .. "/docs/a/b", f.top, f.top .. "/deeper", "relative" }) do
            local code, said = call(Extract, { f.log, folder })
            assertEqual(code, 2, folder .. ": " .. said)
        end
        assertTrue(not select(2, Lib.Capture("ls -d chatlog-extract docs/a")), "a refused folder was made")
        assertEqual((call(Extract, { f.top .. "/none.txt", f.out })), 2, "no such log")
        assertEqual((call(Extract, { f.log, f.out, "--everything" })), 2, "no such option")
        os.execute("rm -rf " .. Lib.Quote(f.out))
    end)
end)

test("chatlog: a folder that git cannot tell about is refused", function()
    for _, entry in ipairs({ "gitdir: /nowhere/at/all\n", "no form that git knows\n" }) do
        inFolder(function(f)
            write(f.out .. "/.git", entry)
            os.execute("mkdir " .. Lib.Quote(f.out .. "/sub"))
            local code, said = call(Extract, { f.log, f.out .. "/sub" })
            os.execute("rm -rf " .. Lib.Quote(f.out))
            assertEqual(code, 2, said)
        end)
    end
end)

test("chatlog: a folder with somebody's own files is refused, and nothing in it is touched", function()
    inFolder(function(f)
        write(f.out .. "/names.txt", "mine")
        os.execute("chmod 755 " .. Lib.Quote(f.out))
        local first, said = call(Extract, { f.log, f.out })
        local second = call(Extract, { "--clear", f.out })
        local kept, mode = read(f.out .. "/names.txt"), Lib.Capture("ls -ld " .. Lib.Quote(f.out)):sub(1, 10)
        os.execute("rm -rf " .. Lib.Quote(f.out))
        assertEqual(first, 2, said)
        assertEqual(second, 2)
        assertEqual(kept, "mine")
        assertEqual(mode, "drwxr-xr-x")
    end)
end)

test("chatlog: a second run takes the place of the first in the same folder", function()
    inFolder(function(f)
        assertEqual((call(Extract, { f.log, f.out })), 0)
        assertEqual((call(Extract, { f.log, f.out })), 0)
        assertEqual(#Lib.Read(f.out, "extract", 3), #PUBLIC)
        os.execute("rm -rf " .. Lib.Quote(f.out))
    end)
end)

test("chatlog: an error says where, never what was read", function()
    inFolder(function(f)
        local was = Extract.Lines
        Extract.Lines = function() error(SECRET .. " in the text") end
        local code, said = call(Extract, { f.log, f.out })
        Extract.Lines = was
        assertEqual(code, 1)
        assertTrue(not said:find(SECRET, 1, true), said)
        os.execute("rm -rf " .. Lib.Quote(f.out))
    end)
end)

test("chatlog: clearing takes a run's files and leaves a stranger's", function()
    inFolder(function(f)
        call(Extract, { f.log, f.out })
        write(f.out .. "/mine.txt", "x")
        assertEqual((call(Extract, { "--clear", f.out })), 1, "it says that something is left")
        assertEqual(read(Lib.Path(f.out, "extract")), nil)
        assertEqual(read(f.out .. "/mine.txt"), "x")
        os.remove(f.out .. "/mine.txt")
        assertEqual((call(Extract, { "--clear", f.out })), 0)
        assertTrue(not select(2, Lib.Capture("ls -d " .. Lib.Quote(f.out))), "the folder is gone")
    end)
end)

-- ---------------------------------------------------------------------------------------------
-- THE MEASURE
-- ---------------------------------------------------------------------------------------------

test("chatlog: neither a player nor a wording is in both parts, and the parts stay the same", function()
    local rows = {}
    for i = 1, 60 do
        rows[#rows + 1] = { "p" .. i, "trade", "WTS sample number " .. i }
        rows[#rows + 1] = { "p" .. i, "trade", "WTS SAMPLE number " .. (i % 20 == 0 and i - 1 or i) .. "!" }
    end
    local wordings, again = Measure.Wordings(rows), Measure.Wordings(rows)
    Measure.Split(wordings)
    Measure.Split(again)
    local at, held = {}, 0
    for i, w in ipairs(wordings) do
        assertEqual(w.held, again[i].held)
        held = held + (w.held and 1 or 0)
        for player in pairs(w.by) do
            assertTrue(at[player] == nil or at[player] == w.held, player .. " is in both parts")
            at[player] = w.held
        end
    end
    assertEqual(wordings[1].lines, 2, "the same words are one wording")
    assertTrue(held > 10 and held < 50, "both parts have some: " .. held)
end)

test("chatlog: the shares are those of the shipped rules", function()
    inFolder(function(f)
        call(Extract, { f.log, f.out })
        local NS = shippedFor("forever")
        local code, said = call(Measure, { f.out, "--client=forever", "--before" }, function() return NS end)
        assertEqual(code, 0, said)
        assertTrue(said:find("all: tagged 4 of 7", 1, true) ~= nil, said)
        assertTrue(not said:lower():find("sample", 1, true), "it prints no message")
        local written = #Lib.Read(f.out, "untagged", 3) + #Lib.Read(f.out, "tagged", 4)
        assertTrue(written < 7, "the held-out wordings are not shown")
        assertEqual(#Lib.Read(f.out, "before", 2), 7)
        assertEqual((call(Measure, { f.out, "--client=classic" })), 2)
        os.execute("rm -rf " .. Lib.Quote(f.out))
    end)
end)

test("chatlog: the addon the command loads has the rules of the client asked for", function()
    for _, client in ipairs({ "forever", "retail" }) do
        local real, stand = Measure.Addon(client), shippedFor(client)
        assertEqual(real.Compat.ClientKey(), client)
        local ids, want = {}, {}
        for i, rule in ipairs(real.Rules.All("rules")) do ids[i] = rule.id end
        for i, rule in ipairs(stand.Rules.All("rules")) do want[i] = rule.id end
        assertTrue(#ids > 0)
        assertEqual(table.concat(ids, " "), table.concat(want, " "))
    end
end)

-- Held-out wordings { text, was, tags, rules }.
local function heldOut(list)
    local out = {}
    for i, w in ipairs(list) do
        out[i] = { text = w[1], was = w[2], tags = w[3], rules = { w[4] and { id = w[4], tags = { w[3] } } }, held = true, lines = 1 }
    end
    return out
end

test("chatlog: the judges' word counts when both say a tag is wrong", function()
    local wordings = heldOut({
        { "a", "goods", "goods", "goods" }, { "b", "goods", "goods", "goods" }, { "c", "", "groups", "lfg" },
        { "d", "", "groups", "lfg" }, { "e", "", "", nil }, { "f", "", "goods", "goods" },
    })
    local good, bad, group = { goods = true }, {}, { groups = true }
    local a = { a = good, b = bad, c = group, d = bad, e = good }
    local b = { a = good, b = bad, c = group, d = group, e = good }
    local s, rules, unjudged = Measure.Score(wordings, a, b)
    assertEqual(s.now.same.wrong, 1)
    assertEqual(s.now.changed.wrong, 0)
    assertEqual(s.now.changed.disputed, 1)
    assertEqual(s.now.same.missed, 1)
    assertEqual(s.before.changed.missed, 1, "c was missed before")
    assertEqual(rules.goods, 1)
    assertEqual(rules.lfg, nil)
    assertEqual(unjudged, 1, "f changed and nobody judged it")
    assertEqual(string.format("%.0f", s.now.share), "20", "one of five")
    assertEqual(string.format("%.0f", s.before.share), "50", "one of two")
end)

test("chatlog: judges who reject different tags do not agree, and only the rule behind a wrong tag is named", function()
    local function score(a, b)
        local w = { text = "a", was = "goods,services", tags = "goods,services", held = true, lines = 1,
            rules = { { id = "sells", tags = { "goods" } }, { id = "crafts", tags = { "services" } } } }
        return Measure.Score({ w }, { a = a }, { a = b })
    end
    local s, rules = score({ goods = true }, { services = true })
    assertEqual(s.now.same.wrong, 0)
    assertEqual(s.now.same.disputed, 1)
    assertEqual(next(rules), nil)
    s, rules = score({ goods = true }, { goods = true, groups = true })
    assertEqual(s.now.same.wrong, 1)
    assertEqual(s.now.same.disputed, 0)
    assertEqual(rules.crafts, 1)
    assertEqual(rules.sells, nil)
end)

test("chatlog: the judges get every wording that changed, and not what the rules said", function()
    local list = {}
    for i = 1, 40 do list[i] = { "sample " .. i, "", i <= 5 and "goods" or "", "goods" } end
    local sample, changed = Measure.Sample(heldOut(list), 12), 0
    assertEqual(#sample, 12)
    for _, w in ipairs(sample) do changed = changed + (w.tags ~= "" and 1 or 0) end
    assertEqual(changed, 5)
    assertEqual(#Measure.Sample(heldOut(list), 3), 5, "all that changed, though it is more than was asked for")
end)

test("chatlog: before, the judges' sample and the score, one after the other", function()
    inFolder(function(f)
        call(Extract, { f.log, f.out })
        local NS = shippedFor("forever")
        local function addon() return NS end
        assertEqual((call(Measure, { f.out, "--client=forever", "--sample=5" }, addon)), 1, "nothing to compare with yet")
        call(Measure, { f.out, "--client=forever", "--before" }, addon)
        assertEqual((call(Measure, { f.out, "--client=forever", "--sample=5" }, addon)), 0)
        local rows = Lib.Read(f.out, "sample", 2)
        assertTrue(#rows > 0)
        local said = {}
        for _, row in ipairs(Lib.Read(f.out, "extract", 3)) do said[row[3]] = true end
        for i, row in ipairs(rows) do
            assertEqual(#row, 2)
            assertEqual(row[1], tostring(i))
            assertTrue(said[row[2]], "the judges see more than the message")
        end
        assertEqual((call(Measure, { f.out, "--client=forever", "--score" }, addon)), 1, "nobody has judged yet")
        local labels = {}
        for i in ipairs(rows) do labels[i] = { i, "none" } end
        Lib.Write(f.out, "labelsA", labels)
        Lib.Write(f.out, "labelsB", labels)
        local code, printed = call(Measure, { f.out, "--client=forever", "--score" }, addon)
        assertEqual(code, 0, printed)
        assertTrue(printed:find("0 wordings changed and are not judged", 1, true) ~= nil, printed)
        os.execute("rm -rf " .. Lib.Quote(f.out))
    end)
end)

-- ---------------------------------------------------------------------------------------------
-- THE LEAK CHECK
-- ---------------------------------------------------------------------------------------------

local SAID = "zebra crossing sells purple lampshades nightly"      -- somebody's words, in the log

-- A repo of its own with one commit, and an extract that holds SAID by a player called Mockanna.
local function withRepo(run)
    inFolder(function(f)
        local repo = f.top .. "/repo"
        local git = Lib.Git(repo) .. "-c user.name=Sample -c user.email=sample@example.invalid -c commit.gpgsign=false -c core.hooksPath=/dev/null "
        os.execute("mkdir -p " .. Lib.Quote(repo))
        write(f.log, AT .. "[1. General] Mockanna: " .. SAID .. "\n" .. AT .. "[1. General] Mockanna: the usual words of an ad\n")
        call(Extract, { f.log, f.out })
        local function commit(message, text)
            if text then write(repo .. "/rules.txt", text) end
            write(f.top .. "/message", message)
            local out, ok = Lib.Capture(git .. "add -A && " .. git .. "commit -q --allow-empty -F " .. Lib.Quote(f.top .. "/message"))
            assert(ok, "the commit failed " .. out)
        end
        assert(select(2, Lib.Capture(git .. "init -q -b main")), "git init failed")
        commit("start", "the usual words of an ad\n")
        run(repo, commit, function(range, allowed) return call(Leak, { f.out, range }, repo, allowed) end, git, f)
        os.execute("rm -rf " .. Lib.Quote(f.out))
    end)
end

test("chatlog: the leak check passes made-up lines and what the repo had already", function()
    withRepo(function(_, commit, check)
        commit("rules\n\nCo-Authored-By: Mockanna <sample@example.invalid>", "the usual words of an ad\nWTS Sample Blade\nsaid again: the usual words of an ad\n")
        local code, said = check("HEAD~1..HEAD")
        assertEqual(code, 0, said)
    end)
end)

test("chatlog: the leak check finds a sentence, a broken one, a name, a message, a note, and what a later commit took out", function()
    withRepo(function(_, commit, check, git)
        commit("one", "the usual words of an ad\nx\n-- a zebra, crossing\n-- with PURPLE things\n")
        assertEqual((check("HEAD~1..HEAD")), 0, "three words in a row are none")
        commit("two", "the usual words of an ad\nx\n-- as in zebra crossing\n-- SELLS purple lampshades\n")
        local code, said = check("HEAD~1..HEAD")
        assertEqual(code, 1)
        assertTrue(said:find("rules.txt:4", 1, true) ~= nil, said)
        assertTrue(not said:lower():find("zebra", 1, true), "it says where, not what")
        commit("three", "the usual words of an ad\n")
        assertEqual((check("HEAD~1..HEAD")), 0)
        assertEqual((check("HEAD~2..HEAD")), 1, "it is still in the commits")
        commit("four", "ask mockanna\n")
        code, said = check("HEAD~1..HEAD")
        assertEqual(code, 1)
        assertTrue(said:find("rules.txt:1", 1, true) ~= nil and said:find("a player's name", 1, true) ~= nil, said)
        commit("five\n\nas in " .. SAID)
        assertEqual((check("HEAD~1..HEAD")), 1, "in the message")
        commit("six")
        assertEqual((check("HEAD~1..HEAD")), 0)
        Lib.Capture(git .. "notes --ref=sample-review add -m " .. Lib.Quote(SAID) .. " HEAD")
        code, said = check("HEAD~1..HEAD")
        assertEqual(code, 1)
        assertTrue(said:find("note of", 1, true) ~= nil, said)
    end)
end)

test("chatlog: the leak check lets through what stands in the allow list, and no comment of it", function()
    withRepo(function(_, commit, check, _, f)
        local allowed = f.top .. "/allow.txt"
        commit("rules", "zebra crossing sells purple\n")
        write(allowed, "# zebra crossing sells purple\n")
        assertEqual((check("HEAD~1..HEAD", allowed)), 1, "a comment allows nothing")
        write(allowed, "zebra crossing sells purple\n")
        assertEqual((check("HEAD~1..HEAD", allowed)), 0)
        commit("more", "zebra crossing sells purple lampshades\n")
        assertEqual((check("HEAD~1..HEAD", allowed)), 1, "only the run that is allowed")
    end)
end)

test("chatlog: the leak check reads what is staged, and is never clean when it cannot look", function()
    withRepo(function(repo, _, check, git)
        assertEqual((check("--staged")), 0)
        write(repo .. "/new.txt", "++ b/other.txt\n" .. SAID .. "\n")
        Lib.Capture(git .. "add -A")
        local code, said = check("--staged")
        assertEqual(code, 1)
        assertTrue(said:find("new.txt:2", 1, true) ~= nil, said)
        assertEqual((check("nowhere..HEAD")), 2)
        assertEqual((check("HEAD")), 2)
    end)
    inFolder(function(f)
        assertEqual((call(Leak, { f.out, "HEAD~1..HEAD" })), 2, "no extract")
        os.execute("rm -rf " .. Lib.Quote(f.out))
    end)
end)
