local _, NS = ...
-- modules/Tester.lua — NS.Tester: what the rules make of one message, or of one line an addon printed, and why. No frame and no client call; the Rules
-- tab draws it (modules/RuleEditor.lua). It files nothing, and a pattern that is too slow for the message is not held
-- against its rule.
local Tester = {}
NS.Tester = Tester

local L = NS.L

-- The rule that is being edited, as it stands and saved or not.
local function tryEdited(rule, c, out)
    local works = NS.Rules.Compile(rule.cond, rule.source)
    if not works then return end
    local why, stopped = NS.Rules.Test(works, c)
    if stopped then out.slow = true end
    if not why then return end
    local on = rule.enabled ~= false and (#rule.tags > 0 or rule.newTag ~= nil)
    table.insert(out.matches, 1, { rule = rule, why = why, edited = true, off = not on })
    -- the tag it gets when it is saved starts on hide, which every other setting wins over
    if on and rule.newTag then out.show = out.addon and NS.AddonLines.Chat(out.addon) == "show" and "show" or "hide" end
end

local function tagsOf(matches, script)
    local found, tags = { [NS.Judge.LANGUAGE_TAG] = script and true or nil }, {}
    for _, match in ipairs(matches) do
        for _, id in ipairs(match.off and {} or match.rule.tags) do found[id] = true end
    end
    for _, tag in ipairs(NS.Rules.All("tags")) do
        if found[tag.id] then tags[#tags + 1] = tag.id end
    end
    return tags
end

--- The addon a rule for addon lines is tried as: the one that printed the line when the rule looks at it, else the first the rule
--- names; nil for any.
function Tester.PrinterOf(rule, addon)
    local named = rule.addons or {}
    if #named == 0 then return addon end
    for _, name in ipairs(named) do if name == addon then return addon end end
    return named[1]
end

--- Try a message against every rule that is on, and against `edited` in place of its saved form. Answers
--- { empty, matches = { { rule, why, edited, off } }, slow (true when that rule's pattern ran into the step limit),
---   partly (true when another pattern was too slow, so a rule may be missing), script (the one the language filter
---   catches it for, a key of NS.Script.KEYS, or nil), addon, tags, show }.
--- `off` is a match that does not count because the rule is off or has no tag; `show` is the chat setting that wins, nil
--- when no tag is given. A rule's own channels are not looked at. When `edited` is for addon lines, the message is one that the
--- first addon it names (`addon`) printed, or any addon when it names none, and only the rules for those are asked. `from` is the addon
--- that did print it, when that is known (PrinterOf). With it and an `edited` for players that one is not tried, since it is never
--- asked about such a line; the rules for addon lines are, as they are saved.
function Tester.Explain(raw, edited, from)
    local c, addon = NS.Clean.Text(raw), from
    local printed = edited ~= nil and edited.source == "addon"
    if printed then addon = Tester.PrinterOf(edited, from) elseif from then printed, edited = true, nil end
    local out = { empty = #c.words == 0, matches = {}, tags = {}, addon = addon }
    if out.empty then return out end
    local ask = printed and NS.Rules.MatchAddon or NS.Rules.Match
    local hits, partly = ask(c, out.addon, true)
    out.partly = partly
    for _, hit in ipairs(hits) do
        if not (edited and edited.id == hit.rule.id) then out.matches[#out.matches + 1] = { rule = hit.rule, why = hit.why } end
    end
    if edited then tryEdited(edited, c, out) end
    if not printed then out.script = NS.Judge.ScriptOf(raw) end
    out.tags = tagsOf(out.matches, out.script)
    out.show = #out.tags > 0 and NS.Judge.Decide(out.tags, out.addon) or out.show
    return out
end

--- The names of the rules that are on and catch a message said in this channel, in the rules' order; without a channel the
--- rules' own are not looked at. Last the language filter, when it does too. With `addon` the same for a line that addon printed, of
--- the rules for those.
function Tester.CaughtBy(raw, channel, addon)
    local out, c = {}, NS.Clean.Text(raw)
    local hits = addon and NS.Rules.MatchAddon(c, addon, true) or NS.Rules.Match(c, channel, true)
    for i, hit in ipairs(hits) do out[i] = hit.rule.name end
    if not addon and NS.Judge.ScriptOf(raw) then out[#out + 1] = L["the language filter"] end
    return out
end

local IN_CHAT = {
    show  = L["Chat shows it, and the board lists it."],
    once  = L["Chat shows it once, and again after 30 quiet minutes. The board lists it."],
    hide  = L["Chat hides it, and the board lists it."],
    block = L["Chat hides it. The board lists it only under a tag that blocks."],
}

--- What the rule that is being edited makes of the message, in one line, and its color; nil for a message without words.
--- @param found table Explain's answer for that rule
--- @param rule table
function Tester.Verdict(found, rule)
    if found.empty then return nil end
    if found.addon and not rule.source then return L["This rule looks at what players say, and an addon printed this line."], "muted" end
    if found.slow then return L["Its pattern took too long on this message, so it counts as no match."], "sem.bad" end
    local match = found.matches[1]
    if not (match and match.edited) then return L["This rule does not catch it."], "muted" end
    if rule.enabled == false then return L["This rule would catch it, but it is off."], "sem.statusWarn" end
    if match.off then return L["This rule would catch it, but it has no tag."], "sem.statusWarn" end
    if NS.Rules.IsTooSlow(rule) then return L["This rule would catch it, but it was stopped for being too slow."], "sem.statusWarn" end
    local where = rule.channels
    if where and #where > 0 then return L["This rule catches it, but only in %s."]:format(NS.Board.ChannelNames(where)), "sem.good" end
    if rule.addons and #rule.addons > 0 then return L["This rule catches it, but only from %s."]:format(table.concat(rule.addons, ", ")), "sem.good" end
    return L["This rule catches it."], "sem.good"
end

-- That a rule matches, and for which words. One for addon lines may have none.
local function reason(match)
    local name, why = match.rule.name ~= "" and match.rule.name or L["This rule"], {}
    for i, word in ipairs(match.why) do why[i] = L["\226\128\156%s\226\128\157"]:format(word) end
    if #why == 0 then return L["%s matches every line"]:format(name) end
    return L["%s matches because of %s"]:format(name, table.concat(why, L[" and "]))
end

-- Where a rule counts, when that is not everywhere: " (only in Trade)".
local function limit(rule)
    if rule.channels and #rule.channels > 0 then return " " .. L["(only in %s)"]:format(NS.Board.ChannelNames(rule.channels)) end
    if rule.addons and #rule.addons > 0 then return " " .. L["(only from %s)"]:format(table.concat(rule.addons, ", ")) end
    return ""
end

local function matchLine(match)
    local text = reason(match)
    local side = NS.Side.ALL[match.rule.cond.side]
    if side then text = text .. " (" .. side.only .. ")" end
    text = text .. limit(match.rule)
    if match.off then text = text .. " " .. (match.rule.enabled == false and L["(the rule is off)"] or L["(the rule has no tag)"]) end
    return { text = text, color = match.off and "muted" or "sem.good", tags = match.rule.tags }
end

--- The same in words: { { text, color (a text role or token), tags } }, what chat does with it first.
function Tester.Lines(found)
    if found.empty then return { { text = L["Paste a message to see what the rules make of it."], color = "muted" } } end
    local lines = { found.show and { text = IN_CHAT[found.show], color = "body", tags = found.tags }
        or { text = #found.matches > 0 and L["This message stays in chat."] or L["No rule matches, so this message stays in chat."], color = "muted" } }
    if found.slow then
        lines[#lines + 1] = { text = L["This pattern took too long on this message and was stopped, so it counts as no match."], color = "sem.bad" }
    end
    if found.script then
        lines[#lines + 1] = { text = L["The language filter catches it: enough of its letters are %s."]:format(NS.Script.NAMES[found.script]),
            color = "sem.good", tags = { NS.Judge.LANGUAGE_TAG } }
    end
    for _, match in ipairs(found.matches) do lines[#lines + 1] = matchLine(match) end
    if found.partly and not found.slow then
        lines[#lines + 1] = { text = L["A pattern was too slow for this message, so a rule may be missing here."], color = "sem.statusWarn" }
    end
    return lines
end
