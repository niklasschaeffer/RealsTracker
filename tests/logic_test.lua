-- Pure logic, no game API. Run from the repo root: lua5.1 tests/logic_test.lua
local ns = {}
for _, f in ipairs({ "Data.lua", "Logic.lua" }) do
    local chunk = loadfile(f)
    if chunk then chunk("RealsTracker", ns) end
end

local passed, failed = 0, 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1 else failed = failed + 1; print("FAIL " .. name .. "\n     " .. tostring(err)) end
end
local function eq(got, want, what)
    if got ~= want then error((what or "value") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

local NOW = 1800000000
local FROM = NOW - 3600
local function char(marks) return { marks = marks or {} } end

test("day starts 24h before the next reset", function()
    eq(ns.DayStart(1000 * 900, 900), 1001 * 900 - 86400)
end)
test("a second of clock drift gives the same day", function()
    eq(ns.DayStart(1000 * 900 + 1, 900), ns.DayStart(1000 * 900, 900))
end)
test("a boss is found by any of its NPC or encounter IDs", function()
    eq(ns.BossByNpc(5722), ns.BossByNpc(5719))
    eq(ns.BossByEncounter(3585), ns.BossByNpc(5719))
    eq(ns.BossByEncounter(490), ns.BossByNpc(5719))
    eq(ns.BossByNpc(1), nil)
end)
test("no NPC or encounter ID belongs to two bosses", function()
    local seen = {}
    for _, d in ipairs(ns.DUNGEONS) do
        for _, b in ipairs(d.bosses) do
            for _, id in ipairs(b.npcs) do eq(seen["n" .. id], nil, "npc " .. id); seen["n" .. id] = true end
            for _, id in ipairs(b.encounters) do eq(seen["e" .. id], nil, "encounter " .. id); seen["e" .. id] = true end
        end
    end
end)
test("a mark counts today and expires at the reset", function()
    local b = ns.BossByNpc(9017)
    local c = char({ [b.key] = { t = NOW, n = 0, manual = true } })
    eq(ns.IsDone(c, b, FROM), true)
    eq(ns.IsDone(c, b, FROM + 86400), false)
end)
test("toggling marks and unmarks", function()
    local b, c = ns.BossByNpc(9017), char()
    ns.Toggle(c, b, NOW, FROM); eq(ns.IsDone(c, b, FROM), true)
    ns.Toggle(c, b, NOW, FROM); eq(ns.IsDone(c, b, FROM), false)
end)
test("toggling yesterday's mark marks it for today", function()
    local b = ns.BossByNpc(9017)
    local c = char({ [b.key] = { t = FROM - 10, n = 1 } })
    ns.Toggle(c, b, NOW, FROM)
    eq(ns.IsDone(c, b, FROM), true)
end)
test("remaining drops by a boss's payout once it is done", function()
    local c, learned = char(), {}
    local before = ns.Remaining(c, learned, FROM)
    ns.Toggle(c, ns.BossByNpc(10363), NOW, FROM) -- Drakkisath pays 3
    eq(ns.Remaining(c, learned, FROM), before - 3)
end)
test("open unconfirmed bosses are counted apart", function()
    local c = char()
    local _, unsure = ns.Remaining(c, {}, FROM)
    ns.Toggle(c, ns.BossByNpc(10264), NOW, FROM) -- Solakar, unconfirmed
    local _, after = ns.Remaining(c, {}, FROM)
    eq(after, unsure - 1)
end)
test("every counted boss is on the clickable list", function()
    local c = char()
    for _, d in ipairs(ns.List({})) do
        for _, b in ipairs(d.bosses) do ns.Toggle(c, b, NOW, FROM) end
    end
    local left, unsure = ns.Remaining(c, {}, FROM)
    eq(left, 0); eq(unsure, 0)
end)
test("remaining is held back by the room under the cap", function()
    eq(ns.Lootable(40, 240, 250), 10)
    eq(ns.Lootable(40, 100, 250), 40)
    eq(ns.Lootable(40, 100, nil), 40)
    eq(ns.Lootable(40, 260, 250), 0)
end)
test("a credit replaces a manual mark and learns an unconfirmed payout", function()
    local b, c, learned = ns.BossByNpc(10264), char(), {}
    ns.Toggle(c, b, NOW, FROM)
    ns.Credit(c, learned, b, 2, NOW, FROM)
    eq(c.marks[b.key].manual, nil); eq(c.marks[b.key].n, 2)
    eq(ns.Payout(b, learned), 2)
end)
test("a payment in pieces adds up", function()
    local b, c, learned = ns.BossByNpc(10363), char(), {}
    for _ = 1, 3 do ns.Credit(c, learned, b, 1, NOW, FROM) end
    eq(c.marks[b.key].n, 3); eq(ns.Payout(b, learned), 3)
end)
test("a payment cut short by the cap does not lower the payout", function()
    local b, learned = ns.BossByNpc(10363), {}
    ns.Credit(char(), learned, b, 1, NOW, FROM)
    eq(ns.Payout(b, learned), 3)
end)
test("yesterday's payment is not added to today's", function()
    local b, c = ns.BossByNpc(9017), char()
    c.marks[b.key] = { t = FROM - 100, n = 1 }
    ns.Credit(c, {}, b, 1, NOW, FROM)
    eq(c.marks[b.key].n, 1)
end)
test("a learned boss joins its dungeon, is found by NPC and counts", function()
    local learned = {}
    local before = ns.Remaining(char(), learned, FROM)
    local b = ns.Learn(learned, 777, "Neuer Boss", 2974)
    ns.Credit(char(), learned, b, 1, NOW, FROM)
    eq(ns.BossByNpc(777, learned).key, b.key)
    eq(ns.Remaining(char(), learned, FROM), before + 1)
    local found
    for _, d in ipairs(ns.List(learned)) do
        for _, x in ipairs(d.bosses) do if x.key == b.key then found = d.key end end
    end
    eq(found, "bmh")
end)
test("a learned boss in an instance shared by wings goes under Other", function()
    local learned = {}
    ns.Learn(learned, 778, "X", 429)
    local l = ns.List(learned)
    eq(l[#l].key, "other"); eq(#l[#l].bosses, 1)
end)
test("NPC IDs come out of creature GUIDs only", function()
    eq(ns.NpcID("Creature-0-1-230-5-9017-0000ABCDEF"), 9017)
    eq(ns.NpcID("Vehicle-0-1-230-5-9017-0000ABCDEF"), 9017)
    eq(ns.NpcID("Player-1-000000"), nil)
    eq(ns.NpcID(nil), nil)
end)
test("durations", function()
    eq(ns.Duration(3660), "1h 01m"); eq(ns.Duration(59), "1m"); eq(ns.Duration(600), "10m")
end)
print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
