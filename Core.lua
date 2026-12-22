if EUI_CLIENT_BLOCKED then return end
-- Notices kills, loot and currency gains, and works out which boss a Real came from.
local ADDON, ns = ...
local EUI = EllesmereUI
local L = ns.L

local DAY = 86400
local ATTRIBUTE_DELAY = 1     -- the kill event can land just after the currency
local PIECES_WINDOW = 5       -- a payout can arrive one Real at a time
local LOOT_WINDOW = 15
local KILL_WINDOW = 600
local REMIND_WINDOW = 1800
local SAME_KILL = 120         -- a death and its encounter end are one kill

local DEFAULTS = { window = true, timer = true, fontSize = 12, bgAlpha = 0.7, reminder = true, reminderSize = 40, sound = false }

local kills = {}              -- newest last: { gt, map, boss | encounter + name, remind, paid }
local lastLoot                -- { gt, id, npcs, real, paid }
local lastCredit              -- { gt, boss }
local lastQuest
local seenCorpses = {}        -- GUIDs already taken for a kill

-- The client hands some values back as secrets that throw on use. Drop them.
local function plain(v)
    if EUI.IsSecret(v) then return nil end
    return v
end

local function number(v)
    v = plain(v)
    return type(v) == "number" and v or nil
end

local function Instance()
    if not plain(IsInInstance()) then return nil end
    return number((select(8, GetInstanceInfo())))
end
ns.Instance = Instance

---------------------------------------------------------------------------
-- the day
---------------------------------------------------------------------------
function ns.SecondsToReset()
    local s = number(C_DateAndTime.GetSecondsUntilDailyReset())
    local now = time()
    if s and s > 0 then
        ns.db.nextReset = now + s
        return s
    end
    -- the game would not say: count on from the last reset it told us about
    local nextReset = ns.db.nextReset or now + DAY
    while nextReset <= now do nextReset = nextReset + DAY end
    return nextReset - now
end

function ns.From() return ns.DayStart(time(), ns.SecondsToReset()) end

---------------------------------------------------------------------------
-- the currency
---------------------------------------------------------------------------
local function ReadCurrency()
    local info = plain(C_CurrencyInfo.GetCurrencyInfo(ns.CURRENCY_ID))
    if not info then return end
    ns.char.held = number(info.quantity) or ns.char.held
    local max = number(info.maxQuantity)
    if max then ns.char.max = max > 0 and max or nil end
    ns.icon = plain(info.iconFileID) or ns.icon
end

local function Full()
    return ns.char.held and ns.char.max and ns.char.held >= ns.char.max or false
end

---------------------------------------------------------------------------
-- kills and the reminder
---------------------------------------------------------------------------
local function Killed(boss, encounter, name)
    local now, map = GetTime(), Instance()
    for _, k in ipairs(kills) do
        if boss and k.boss == boss and now - k.gt < SAME_KILL then return end
    end
    local remind = boss ~= nil and not ns.IsDone(ns.char, boss, ns.From()) and not Full()
    kills[#kills + 1] = { gt = now, map = map, boss = boss, encounter = encounter, name = name, remind = remind }
    if #kills > 20 then table.remove(kills, 1) end
    if remind and ns.db.opts.reminder and ns.db.opts.sound then PlaySound(SOUNDKIT.RAID_WARNING, "Master") end
    ns.Refresh()
end

-- The newest kill whose Real is still waiting, in the instance you are in
function ns.Reminder()
    if not ns.db.opts.reminder or Full() then return nil end
    local now, map, from = GetTime(), Instance(), ns.From()
    if not map then return nil end
    for i = #kills, 1, -1 do
        local k = kills[i]
        if k.remind and k.map == map and now - k.gt < REMIND_WINDOW and not ns.IsDone(ns.char, k.boss, from) then
            return k.boss, k
        end
    end
end

function ns.DismissReminder()
    local _, k = ns.Reminder()
    if k then k.remind = false end
    ns.Refresh()
end

-- Some bosses fire no encounter event; their death or their corpse gives them away. Not for groups, where one
-- death is not the end of the fight (Balnazzar's two forms are one boss, listed under his last).
local BALNAZZAR = 10813
local function SawDead(guid)
    guid = plain(guid)
    local npc = ns.NpcID(guid)
    local boss = ns.BossByNpc(npc)
    if not boss or seenCorpses[guid] or (#boss.npcs > 1 and npc ~= BALNAZZAR) then return end
    seenCorpses[guid] = true
    local now, map = GetTime(), Instance()
    for _, k in ipairs(kills) do
        -- the corpse of a kill its encounter already told us about
        if k.boss == boss and k.map == map and not k.corpse and now - k.gt < REMIND_WINDOW then
            k.corpse = true
            return
        end
    end
    Killed(boss)
end

local function SawUnit(unit)
    if plain(UnitIsDead(unit)) then SawDead(UnitGUID(unit)) end
end

---------------------------------------------------------------------------
-- loot
---------------------------------------------------------------------------
local function ReadLoot()
    local real, all = {}, {}
    local hasReal = false
    for slot = 1, number(GetNumLootItems()) or 0 do
        local _, _, _, currency = GetLootSlotInfo(slot)
        local isReal = number(currency) == ns.CURRENCY_ID
        hasReal = hasReal or isReal
        local src = { GetLootSourceInfo(slot) } -- guid, count, guid, count, ...
        for i = 1, #src, 2 do
            local npc = ns.NpcID(plain(src[i]))
            if npc then
                all[#all + 1] = npc
                if isReal then real[#real + 1] = npc end
            end
        end
    end
    local npcs = hasReal and real or all
    local id = table.concat(npcs, ",")
    -- LOOT_READY and LOOT_OPENED both come for one window: keep what it already paid
    if lastLoot and lastLoot.id == id and GetTime() - lastLoot.gt < LOOT_WINDOW then
        lastLoot.real = lastLoot.real or hasReal
        return
    end
    lastLoot = { gt = GetTime(), id = id, npcs = npcs, real = hasReal, paid = {} }
end

-- A corpse opened with no Real in it has nothing to remind about
local function LootClosed()
    if not lastLoot or lastLoot.real then return end
    for _, npc in ipairs(lastLoot.npcs) do
        local boss = ns.BossByNpc(npc, ns.db.learned)
        for _, k in ipairs(kills) do
            if boss and k.boss == boss then k.remind = false end
        end
    end
    ns.Refresh()
end

---------------------------------------------------------------------------
-- which boss paid
---------------------------------------------------------------------------
local function UnpaidKill(g, unknownOnly)
    for i = #kills, 1, -1 do
        local k = kills[i]
        if not k.paid and k.map == g.map and g.gt - k.gt < KILL_WINDOW and not (unknownOnly and k.boss) then return k end
    end
end

local function LearnFrom(k, npc, map)
    if k then
        k.boss = ns.Learn(ns.db.learned, -k.encounter, k.name or ("Boss " .. k.encounter), map)
        k.boss.npc = k.boss.npc or npc
        return k.boss
    end
    return ns.Learn(ns.db.learned, npc, "NPC " .. npc, map)
end

local function FromLoot(g)
    if not lastLoot or #lastLoot.npcs == 0 or g.gt - lastLoot.gt > LOOT_WINDOW then return nil end
    local last
    for _, npc in ipairs(lastLoot.npcs) do
        local boss = lastLoot.paid[npc] or ns.BossByNpc(npc, ns.db.learned)
        if not boss and lastLoot.real then boss = LearnFrom(UnpaidKill(g, true), npc, g.map) end
        if boss then
            last = boss
            if not lastLoot.paid[npc] then
                lastLoot.paid[npc] = boss
                return boss
            end
        end
    end
    return last -- every corpse here has paid: one more piece
end

local function FromKill(g)
    if not g.map then return nil end
    local newest = kills[#kills]
    if lastCredit and g.gt - lastCredit.gt < PIECES_WINDOW and not (newest and newest.gt > lastCredit.gt) then
        return lastCredit.boss
    end
    local k = UnpaidKill(g)
    return k and (k.boss or LearnFrom(k, nil, g.map))
end

local function Attribute(g)
    local boss = lastLoot and lastLoot.real and FromLoot(g)
    if not boss then
        if lastQuest and math.abs(g.gt - lastQuest) < 5 then return end
        boss = FromLoot(g) or FromKill(g)
    end
    if not boss then return end
    ns.Credit(ns.char, ns.db.learned, boss, g.n, time(), ns.From())
    for _, k in ipairs(kills) do if k.boss == boss then k.paid = true end end
    lastCredit = { gt = g.gt, boss = boss }
    ns.Refresh()
end

local function CurrencyChanged(id, quantity, change)
    if id ~= nil and number(id) ~= ns.CURRENCY_ID then return end
    local before = ns.char.held
    ReadCurrency()
    if id ~= nil then
        change = number(change) or (before and ns.char.held and ns.char.held - before)
        if change and change > 0 then
            local g = { gt = GetTime(), n = change, map = Instance() }
            C_Timer.After(ATTRIBUTE_DELAY, function() Attribute(g) end)
        end
    end
    ns.Refresh()
end

---------------------------------------------------------------------------
-- marking by hand
---------------------------------------------------------------------------
function ns.ToggleBoss(boss)
    ns.Toggle(ns.char, boss, time(), ns.From())
    ns.Refresh()
end

function ns.MarkDungeon(d, done)
    local from = ns.From()
    for _, b in ipairs(d.bosses) do
        if ns.IsDone(ns.char, b, from) ~= done then ns.Toggle(ns.char, b, time(), from) end
    end
    ns.Refresh()
end

---------------------------------------------------------------------------
-- events
---------------------------------------------------------------------------
function ns.ResetOptions()
    for k, v in pairs(DEFAULTS) do ns.db.opts[k] = v end
end

local function LoadDB()
    RealsTrackerDB = RealsTrackerDB or {}
    local db = RealsTrackerDB
    for _, k in ipairs({ "opts", "pos", "chars", "learned" }) do db[k] = db[k] or {} end
    for k, v in pairs(DEFAULTS) do if db.opts[k] == nil then db.opts[k] = v end end
    ns.db = db
end

local function Login()
    local id = EUI.CharGUID() or "unknown"
    ns.char = ns.db.chars[id] or { marks = {} }
    ns.db.chars[id] = ns.char
    ns.charID = id
    ns.char.name = plain((UnitName("player"))) or ns.char.name
    ReadCurrency()
    ns.BuildUI()
    ns.BuildOptions()
    ns.Refresh()
    C_Timer.NewTicker(20, ns.Refresh) -- the countdown, and the reset while online
end

local on = {
    PLAYER_LOGIN = Login,
    PLAYER_ENTERING_WORLD = function() ReadCurrency(); ns.Refresh() end,
    CURRENCY_DISPLAY_UPDATE = CurrencyChanged,
    ENCOUNTER_END = function(id, name, _, _, success)
        id, name = number(id), plain(name)
        if not id or number(success) ~= 1 then return end
        Killed(ns.BossByEncounter(id) or ns.BossByNpc(-id, ns.db.learned), id, name)
    end,
    UNIT_DIED = SawDead,
    PLAYER_TARGET_CHANGED = function() SawUnit("target") end,
    UPDATE_MOUSEOVER_UNIT = function() SawUnit("mouseover") end,
    LOOT_READY = ReadLoot,
    LOOT_OPENED = ReadLoot,
    LOOT_CLOSED = LootClosed,
    QUEST_TURNED_IN = function() lastQuest = GetTime() end,
}

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
for event in pairs(on) do pcall(events.RegisterEvent, events, event) end -- a client without one just goes without
events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == ADDON then LoadDB() end
    elseif ns.char or event == "PLAYER_LOGIN" then
        on[event](...)
    end
end)
