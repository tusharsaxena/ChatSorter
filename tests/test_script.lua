-- tests/test_script.lua — modules/Script.lua: which script a message is in, from its raw text and the profile's settings. Every
-- line, name and link here is made up.
local T = _G.CS_TEST
local NS = T.NS
local test, assertEqual = T.test, T.assertEqual

-- The settings as they come, with what a case changes: conf{ share = 0.1, chinese = false }.
local function conf(change)
    local out = { cyrillic = true, chinese = true, korean = true, japanese = true, share = 0.5 }
    for key, value in pairs(change or {}) do out[key] = value end
    return out
end

-- rows of { raw, expected, what is set otherwise }
local function each(rows)
    for _, r in ipairs(rows) do assertEqual(NS.Script.Of(r[1], conf(r[3])), r[2], ("%q"):format(r[1])) end
end

local function link(name) return "|cffa335ee|Hitem:19019::::::::60:::::|h[" .. name .. "]|h|r" end

test("script: plain English, accents, emoji and numbers are none", function()
    each({
        { "", nil },
        { "WTS summon to Sampletown, 2g {rt1} |cffff0000now|r", nil },
        { "Grüße, où est la forêt? ¿Señor? Çà, straße", nil },
        { "WTS 𝐒𝐚𝐦𝐩𝐥𝐞 → 🙂🙂🙂 ★★★", nil },
        { "1234567 !!! ，。！？（）【】１２３", nil },
        -- letters, and of none of the four
        { "Καλημέρα σας", nil },
        { "สวัสดี ครับ", nil },
        { "ＷＴＳ Ｓａｍｐｌｅ", nil },
        -- the invisible Hangul filler, and marks that stand on a letter
        { "\227\133\164\227\133\164\227\133\164\227\133\164", nil },
        { "e\204\129e\204\129e\204\129e\204\129", nil },
    })
    -- the numbers, signs and emoji are no letters, so they take nothing from the share
    each({
        { "привет 1234567890 !!! 🙂🙂🙂🙂🙂🙂🙂🙂 {star}{skull}{rt8} ，，，，", "cyrillic", { share = 1 } },
        { "|cffff0000привет|r|TInterface\\Icons\\Sample:0|t |cnIQ4:всем|r", "cyrillic", { share = 1 } },
    })
end)

test("script: each of the four is told, in text alone and among English", function()
    each({
        { "продам меч недорого", "cyrillic" },
        { "WTS ПРОДАМ меч", "cyrillic" },
        { "їжак ґанок єдність", "cyrillic" },
        { "出售长剑便宜", "chinese" },
        { "WTS 出售长剑", "chinese" },
        { "판매합니다 싸게", "korean" },
        { "WTS 판매합니다", "korean" },
        { "ㅋㅋㅋㅋ", "korean" },
        { "うります やすいよ", "japanese" },
        { "ﾃｽﾄﾃﾞｽ", "japanese" },
        { "WTS サンプル", "japanese" },
        -- four bytes long, and the characters kept for older text
        { "𠀀𠀁𠀂", "chinese" },
        { "豈更車", "chinese" },
        -- the largest of them, when there is more than one
        { "출출출 продам меч", "cyrillic" },
        { "출출출출출출 продам", "korean" },
    })
end)

test("script: at the share it counts, just under it does not", function()
    local nine, ten = ("a"):rep(27), ("a"):rep(28)
    each({
        { "абв" .. nine, "cyrillic", { share = 0.1 } },
        { "абв" .. ten, nil, { share = 0.1 } },
        { "абвг abcd", "cyrillic" },
        { "абвг abcde", nil },
        { "абвг", "cyrillic", { share = 1 } },
        { "абвг a", nil, { share = 1 } },
    })
    -- the scripts that are on count together, and the answer is the largest
    each({
        { "абвг 출 abcdef", "cyrillic" },
        { "абвг abcdef", nil },
    })
    -- a share a slider reached by adding steps, a hair over the number it stands for
    assertEqual(NS.Script.Of("абв" .. ("a"):rep(17), conf({ share = 0.1 + 0.05 })), "cyrillic")
end)

test("script: a link's name counts only with a letter of the four", function()
    local sword = link("Sample Sword of the Mock Bear")
    each({
        { "出售 " .. sword .. " 便宜", "chinese", { share = 1 } },
        { sword .. sword, nil, { share = 0.1 } },
        { link("Пример задания") .. " " .. link("Другое задание"), "cyrillic" },
        -- an English message with a Chinese player's link stays under the share
        { "WTS " .. link("示例长剑") .. " cheap, whisper me", nil },
        -- a name with such a letter counts whole, its Latin letters too
        { "абвг " .. link("я abcde"), "cyrillic" },
        { "абвг " .. link("я abcdef"), nil },
        -- the codes of a link are no letters, and one that is broken raises nothing
        { "|Hitem:1:abcdefghijklmnop|h[абвг]|h", "cyrillic", { share = 1 } },
        { "продам меч |Hitem:1", "cyrillic" },
    })
    -- the sender's own words have to reach the share as well, when there are any
    each({
        { "WTS " .. link("Меч тысячи истин") .. " 5k", nil },
        { "WTB " .. link("示例长剑") .. " pst", nil },
        { "LF enchanter " .. link("示例长剑") .. " " .. link("示例披风"), nil },
        { "WTS " .. link("示例长剑之王者归来") .. " cheap, whisper me", nil, { share = 0.1 } },
        -- red under: one look-alike letter among them
        { "WTS sаmple " .. link("示例长剑之王者归来"), nil },
        { "абв " .. link("示例长剑") .. " abc", "chinese" },
        { "абв " .. link("示例长剑") .. " abcd", nil },
        -- a price or an icon is no word
        { link("示例长剑") .. " 500 {star}!", "chinese" },
        -- with kana in a link the sender's Han is Japanese too
        { "長剣 " .. link("サンプル"), "japanese", { chinese = false } },
    })
    -- that it is one of the four is enough, on or not
    each({
        { "абвг " .. link("示例"), "cyrillic", { chinese = false } },
        { "абвг " .. link("示例长"), nil, { chinese = false } },
    })
end)

test("script: Han, kana and Hangul weigh double", function()
    each({
        { "长剑长 abcdef", "chinese" },
        { "长剑长 abcdefg", nil },
        { "サンプ abcdef", "japanese" },
        { "サンプ abcdefg", nil },
        { "판매합 abcdef", "korean" },
        { "판매합 abcdefg", nil },
        { "абв abc", "cyrillic" },
        { "абв abcd", nil },
    })
end)

test("script: under three letters is none, a look-alike letter too", function()
    each({
        { "аб", nil },
        { "абв", "cyrillic" },
        { "长剑", nil },
        { "长剑长", "chinese" },
        -- two scripts that are on make the three together
        { "аб출", "cyrillic" },
        -- one Cyrillic letter that looks like a Latin one
        { "WTS sаmple", nil, { share = 0.1 } },
    })
end)

test("script: a face drawn with letters of the four is no word", function()
    each({
        { "gz (ﾉ◕ヮ◕)ﾉ*:･ﾟ✧", nil },
        { "nice (ノಠ益ಠ)ノ彡┻━┻", nil },
        { "nice (ノಠ益ಠ)ノ彡┻━┻ (ノಠ益ಠ)ノ彡┻━┻", nil },
        { "lol ヽ(ﾟДﾟ)ﾉ", nil },
        { "ヽ(ﾟДﾟ)ﾉ ヽ(ﾟДﾟ)ﾉ", nil },
        { "¯\\_(ツ)_/¯ no idea", nil, { share = 0.1 } },
        -- beside real words it changes nothing
        { "продам меч ヽ(ﾟДﾟ)ﾉ", "cyrillic" },
        -- words that are short, or have a mark between them, are words
        { "出售，便宜", "chinese" },
        { "出售，长", nil },
    })
end)

test("script: with kana the Han is Japanese, without it Chinese", function()
    each({
        { "長剣販売中", "chinese" },
        { "長剣を販売中", "japanese" },
        { "長剣を販売中", nil, { japanese = false } },
        { "長剣を販売中", "japanese", { chinese = false } },
        { "長剣販売中", nil, { chinese = false } },
        -- the dot between names is no kana
        { "示例・长剑", "chinese" },
    })
end)

test("script: one that is off counts as other letters", function()
    each({
        { "продам меч", nil, { cyrillic = false } },
        { "продам меч 판매합니다", nil, { korean = false, share = 1 } },
        { "абвг 판매", "cyrillic", { korean = false } },
        { "абвг 판매합", nil, { korean = false } },
        { "продам 出售长剑 판매 サン", nil, { cyrillic = false, chinese = false, korean = false, japanese = false, share = 0.1 } },
    })
end)

test("script: broken bytes raise nothing", function()
    each({
        { "\208", nil },
        { "\240\159", nil },
        { "\255\254\253\252", nil },
        { "abc \228\184 \237\160\128 \128\191", nil },
        { "\208продам\228\184 меч\240", "cyrillic", { share = 1 } },
    })
    -- a line cut anywhere
    local line = "продам 出售长剑 판매 サンプル 𠀀 " .. link("Пример")
    for i = 0, #line do NS.Script.Of(line:sub(1, i), conf()) NS.Script.Of(line:sub(i + 1), conf()) end
    assertEqual(NS.Script.Of(nil, conf()), nil)
end)

test("script: a game client's own script", function()
    local own = { ruRU = "cyrillic", zhCN = "chinese", zhTW = "chinese", koKR = "korean" }
    for locale, key in pairs(own) do assertEqual(NS.Script.OwnKey(locale), key, locale) end
    for _, locale in ipairs({ "enUS", "deDE", "esMX", "" }) do assertEqual(NS.Script.OwnKey(locale), nil, locale) end
    assertEqual(NS.Script.OwnKey(nil), nil)
    assertEqual(table.concat(NS.Script.KEYS, " "), "cyrillic chinese korean japanese")
end)

test("script: a message with none of it leaves nothing behind", function()
    -- red under: a table or a string built for a message in plain English
    local settings, line = conf(), "anyone else see the big sample fish near the bank, où?"
    NS.Script.Of(line, settings)
    collectgarbage("collect")
    collectgarbage("stop")
    local before = collectgarbage("count")
    for _ = 1, 500 do NS.Script.Of(line, settings) end
    local grown = collectgarbage("count") - before
    collectgarbage("restart")
    T.assertTrue(grown < 1, ("500 messages left %.1f KB behind"):format(grown))
end)
