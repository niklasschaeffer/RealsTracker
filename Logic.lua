if EUI_CLIENT_BLOCKED then return end
-- Pure logic, no game calls: tests/logic_test.lua drives it.
local _, ns = ...

local DAY = 86400

local byNpc, byEncounter, byMap = {}, {}, {}
for _, d in ipairs(ns.DUNGEONS) do
    -- a map shared by several wings cannot tell which one a new boss belongs to
    byMap[d.map] = byMap[d.map] == nil and d or false
    for _, b in ipairs(d.bosses) do
        for _, id in ipairs(b.npcs) do byNpc[id] = b end
        for _, id in ipairs(b.encounters) do byEncounter[id] = b end
    end
end

-- Resets fall on a quarter hour; rounding there gives the same day whatever the clocks drift.
function ns.DayStart(now, secondsLeft)
    return math.floor((now + secondsLeft + 450) / 900) * 900 - DAY
end

function ns.NpcID(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

function ns.BossByNpc(id, learned)
    if not id then return nil end
    if byNpc[id] or not learned then return byNpc[id] end
    if learned[id] and learned[id].name then return learned[id] end
    -- a boss learned from its encounter is stored under that; its corpse is noted on it
    for _, l in pairs(learned) do if l.npc == id then return l end end
end

function ns.BossByEncounter(id) return byEncounter[id] end

-- learned[key] holds the highest payout seen; a boss that is not in Data.lua also has its name and map there.
function ns.Learn(learned, npc, name, map)
    learned[npc] = learned[npc] or { key = npc, name = name, map = map }
    return learned[npc]
end

function ns.Payout(boss, learned)
    local known, seen = boss.n or 0, learned[boss.key] and learned[boss.key].n or 0
    local n = math.max(known, seen)
    return n > 0 and n or nil
end

function ns.IsDone(char, boss, from)
    local m = char.marks[boss.key]
    return m ~= nil and m.t >= from
end

function ns.Toggle(char, boss, now, from)
    if ns.IsDone(char, boss, from) then char.marks[boss.key] = nil
    else char.marks[boss.key] = { t = now, n = 0, manual = true } end
end

function ns.Credit(char, learned, boss, n, now, from)
    local m = char.marks[boss.key]
    if m and m.t >= from and not m.manual then m.n = m.n + n
    else m = { t = now, n = n }; char.marks[boss.key] = m end
    if m.n > (ns.Payout(boss, learned) or 0) then
        local l = learned[boss.key] or { key = boss.key }
        l.n = m.n
        learned[boss.key] = l
    end
end

-- Every dungeon with its bosses, learned ones included. The click list and the totals both use this.
function ns.List(learned)
    local out, extra, other = {}, {}, {}
    for _, l in pairs(learned) do
        if l.name then
            local d = byMap[l.map]
            local t = other
            if d then t = extra[d.key] or {}; extra[d.key] = t end
            t[#t + 1] = l
        end
    end
    local function byName(a, b) return a.name < b.name end
    for i, d in ipairs(ns.DUNGEONS) do
        local bosses = {}
        for j, b in ipairs(d.bosses) do bosses[j] = b end
        if extra[d.key] then
            table.sort(extra[d.key], byName)
            for _, b in ipairs(extra[d.key]) do bosses[#bosses + 1] = b end
        end
        out[i] = { key = d.key, map = d.map, en = d.en, de = d.de, bosses = bosses }
    end
    if #other > 0 then
        table.sort(other, byName)
        out[#out + 1] = { key = "other", en = "Other", de = "Andere", bosses = other }
    end
    return out
end

-- Reals the open bosses of one dungeon still pay, how many open ones are unconfirmed, and how many are done
function ns.DungeonLeft(d, char, learned, from)
    local left, unsure, done = 0, 0, 0
    for _, b in ipairs(d.bosses) do
        if ns.IsDone(char, b, from) then done = done + 1
        else
            local n = ns.Payout(b, learned)
            if n then left = left + n else unsure = unsure + 1 end
        end
    end
    return left, unsure, done
end

function ns.Remaining(char, learned, from)
    local left, unsure = 0, 0
    for _, d in ipairs(ns.List(learned)) do
        local l, u = ns.DungeonLeft(d, char, learned, from)
        left, unsure = left + l, unsure + u
    end
    return left, unsure
end

function ns.Lootable(left, held, max)
    if not (held and max) then return left end
    return math.max(0, math.min(left, max - held))
end

function ns.Duration(s)
    local m = math.max(0, math.ceil(s / 60))
    if m >= 60 then return ("%dh %02dm"):format(math.floor(m / 60), m % 60) end
    return m .. "m"
end
