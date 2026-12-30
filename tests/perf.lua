-- tests/perf.lua — offline perf scenarios (performance-§9) and the frame-budget checks
-- (performance-§13). OUTSIDE the green gate: timings are for orientation within one run, never
-- across machines. Run: lua tests/perf.lua [--out path.json] [--label text] (either client profile).

local Loader     = dofile("tests/_kit/loader.lua")
local PB         = dofile("tests/_kit/perf_budget.lua")
local buildMocks = dofile("tests/wow_mock.lua")
Loader.addonName = "ChatSorter"

local opts = { out = nil, label = "offline" }
do
    local i = 1
    while arg and arg[i] do
        if arg[i] == "--out" then opts.out = arg[i + 1]; i = i + 2
        elseif arg[i] == "--label" then opts.label = arg[i + 1] or opts.label; i = i + 2
        else
            io.stderr:write("usage: lua tests/perf.lua [--out path] [--label text]\n")
            os.exit(2)
        end
    end
end

local mocks, NS = buildMocks(), {}
Loader.loadAll(Loader.libKa0sFiles(), NS, mocks)
Loader.loadAll(Loader.tocFiles("ChatSorter.toc"), NS, mocks)
NS.addon:OnInitialize()
NS.db.profile.skin.pickerSeen = true
NS.addon:OnEnable()

-- THE FRAME BUDGETS (performance-§13): what can take a frame here is the window's first opening, a reopening,
-- a repaint, a settings change on the open window, test mode's start and end and the diagnostics report.
-- CEILINGS: the figures measured when the scenarios were added (2026-12-30, the larger of the two client
-- profiles) plus about 2%, bytes rounded up to the next 100 and API calls up. A figure that has to grow moves
-- its row in the same commit, and the commit says why.
local api = PB.countCalls(mocks)
local B = PB.new{ counters = { api = api.count } }
B:frame("windowFirstOpen", function() NS.Window.Show() end, { iters = 1, ceilings = { bytes = 276500, api = 79 } })
B:transition("windowReopen", function() NS.Window.Hide() NS.Window.Show() end, { iters = 50, ceilings = { bytes = 1200, api = 0 } })
B:frame("windowRender", function() NS.Window.Render() end, { iters = 200, ceilings = { bytes = 100, api = 0 } })
B:frame("windowApplySettings", function() NS.Window.ApplySettings() end, { iters = 100, ceilings = { bytes = 1700, api = 0 } })
NS.Window.Hide()
B:transition("testModeToggle", function() NS.ToggleTestMode() end, { iters = 50, ceilings = { bytes = 1100, api = 2 } })
B:frame("reportDiagnostics", function() NS.DebugLog:BuildDiagnostics() end, { iters = 20, ceilings = { bytes = 167500, api = 6 } })
if NS.IsTestMode() then NS.ToggleTestMode() end
-- 200 rules on: the player's own beside the shipped ones, half of them starting with the words most ads share.
-- After any change to a rule, the first message pays for building the index again.
local lastRule
for i = #NS.Rules.All("rules") + 1, 200 do
    lastRule = NS.Rules.Save("rules", { name = "Sample " .. i, tags = { "selling" }, cond = NS.RuleText.Parse(
        (i % 2 == 0 and "{selling} / {buying} + " or "") .. ('sample%d / "mock %d" / other%d -{class}'):format(i, i, i)) })
end
local lastCopy = NS.Rules.Copy("rules", lastRule)
local quiet = NS.Clean.Text("anyone else see the big sample fish near the bank today, it was there for an hour")
B:frame("rulesRebuild200", function()
    NS.Rules.Save("rules", lastCopy)
    NS.Rules.Match(quiet)
end, { iters = 20, ceilings = { bytes = 1220000, api = 0 } })
local budgetsOver = B:finish(true)
print("")

-- api/iter: calls of the client's global functions (and C_* members) per iteration, through the
-- budget checks' own counter (PB.countCalls, still wrapping the mock). Frame methods are not counted.
local function measure(name, iters, fn)
    collectgarbage("collect")
    local kb0, t0, c0 = collectgarbage("count"), os.clock(), api.count()
    for _ = 1, iters do fn() end
    local ms = (os.clock() - t0) * 1000 / iters
    local bytes = math.max(0, (collectgarbage("count") - kb0) * 1024 / iters)
    return { name = name, iters = iters, ms = ms, api = (api.count() - c0) / iters, bytes = bytes }
end

NS.Window.Show()
local cleaned = NS.Clean.Text("")
local LINE = "{rt4}WTSSummon|cffa335ee|Hitem:1::::::::60:::::|h[Sample Sword]|h|r Tanaris/Gadgetzan ★ 1,500g, whisper INV!"
local ORDINARY = NS.Regex.Compile("\\b(wts|wtb|selling)\\b.*\\b(port|portal)s?\\b")
local RUNAWAY, REPEATED = NS.Regex.Compile("(a+)+b"), ("a"):rep(40)
local rows = {
    -- A settings read through the seam, the shape the lock and the drag take.
    measure("settingsRead", 10000, function() return NS.GetSetting("locked") end),
    -- One repaint of the open window.
    measure("windowRender", 2000, function() NS.Window.Render() end),
    -- One chat line cleaned, filling the same table again as the judge will.
    measure("cleanMessage", 10000, function() NS.Clean.Text(LINE, cleaned) end),
    -- One message against 200 rules: one no rule matches, and one that opens like half of them and matches two.
    measure("rulesNoMatch200", 10000, function() NS.Rules.Match(quiet) end),
    measure("rulesMatch200", 10000, function() NS.Rules.Match(cleaned) end),
    -- One pattern looking through that line for nothing, and one that runs into the step limit.
    measure("regexNoMatch", 10000, function() NS.Regex.Find(ORDINARY, cleaned.text) end),
    measure("regexStepLimit", 200, function() NS.Regex.Find(RUNAWAY, REPEATED) end),
}

print(("Ka0s Chat Sorter — offline perf  (v%s, label '%s')"):format(NS.Version(), opts.label))
print("")
print(("%-22s %8s %12s %12s %12s"):format("scenario", "iters", "ms/iter", "api/iter", "bytes/iter"))
for _, r in ipairs(rows) do
    print(("%-22s %8d %12.5f %12.1f %12.1f"):format(r.name, r.iters, r.ms, r.api, r.bytes))
end
print("")
print("timings are for orientation only — compare scenarios within a run, never across machines")

if opts.out then
    local parts = {}
    for i, r in ipairs(rows) do
        parts[i] = ('{"scenario":"%s","iters":%d,"msPerIter":%.6f,"apiPerIter":%.1f,"bytesPerIter":%.1f}')
            :format(r.name, r.iters, r.ms, r.api, r.bytes)
    end
    local f = assert(io.open(opts.out, "w"))
    f:write('{"label":"' .. opts.label .. '","scenarios":[' .. table.concat(parts, ",") .. "]}\n")
    f:close()
end

if budgetsOver > 0 then
    io.stderr:write(("perf: %d frame-budget checks over\n"):format(budgetsOver))
    os.exit(1)
end
