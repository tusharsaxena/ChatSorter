-- tests/test_perf.lua — the perf harness is wired, and every declared bucket is reached by a real
-- bracket (performance).
local T = _G.CS_TEST
local NS = T.NS
local test, assertTrue, assertEqual = T.test, T.assertTrue, T.assertEqual

test("perf: the perf window's title is the short brand", function()
    -- red under: a perf window titled "Ka0s Chat Sorter"
    assertEqual(NS.Perf.title, "Chat Sorter")
end)

test("perf: no bucket is declared before a hot path exists to bracket", function()
    -- red under: a bucket added to core/PerfSetup.lua with no case here that reaches it
    local n = 0
    for _ in pairs(NS.Perf.__buckets()) do n = n + 1 end
    assertEqual(n, 0)
    assertTrue(#NS.Perf.OnCommand("") > 0, "/cs perf still answers with its steps")
end)
