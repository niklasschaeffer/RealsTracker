-- Loads the whole addon against a fake WoW + EllesmereUI API and fires real event sequences.
-- Unknown frame methods raise, so a misspelt API call fails here. Run: lua5.1 tests/addon_test.lua
local SECRET = {}
local clock, resetIn, held, cap, map, dead, targetGuid, loot, timers, listener, plugin, movers
local loaded

local METHODS = {}
for m in ([[SetPoint ClearAllPoints SetAllPoints SetFrameStrata SetFrameLevel SetClampedToScreen EnableMouse
  RegisterForClicks SetTexture SetColorTexture SetVertexColor SetTexCoord SetTextColor SetJustifyH SetWordWrap SetFont
  SetAlpha SetLooping SetFromAlpha SetToAlpha SetDuration SetSmoothing Play Stop SetAtlas SetDesaturated Enable Disable
  SetShadowOffset SetShadowColor]]):gmatch("%S+") do
    METHODS[m] = function(self) self[m .. "_called"] = true end
end
function METHODS:SetSize(w, h) self.w, self.h = w, h end
function METHODS:SetWidth(w) self.w = w end
function METHODS:SetHeight(h) self.h = h end
function METHODS:GetSize() return self.w or 0, self.h or 0 end
function METHODS:GetWidth() return self.w or 0 end
function METHODS:GetHeight() return self.h or 0 end
function METHODS:SetText(t) self.text = t end
function METHODS:GetText() return self.text end
function METHODS:GetStringWidth() return #(self.text or "") * 6 end
function METHODS:SetScript(n, f) self.scripts[n] = f end
function METHODS:HookScript(n, f) self.scripts[n] = f end
function METHODS:RegisterEvent(e) self.events[e] = true end
function METHODS:Show() local was = self.shown; self.shown = true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
function METHODS:Hide() self.shown = false end
function METHODS:SetShown(v) if v then self:Show() else self:Hide() end end
function METHODS:IsShown() return self.shown end
function METHODS:GetParent() return self.parent end
local frames
local function widget(parent)
    local w = setmetatable({ scripts = {}, events = {}, shown = true, parent = parent }, { __index = function(_, k)
        if METHODS[k] then return METHODS[k] end
        if type(k) == "string" and k:match("^[A-Z]") then error("unknown widget method " .. k, 2) end
    end })
    frames[#frames + 1] = w
    return w
end
function METHODS:CreateTexture() return widget(self) end
function METHODS:CreateFontString() return widget(self) end
function METHODS:CreateAnimationGroup() return widget(self) end
function METHODS:CreateAnimation() return widget(self) end

local ns
local function boot(db, opts)
    opts = opts or {}
    frames, timers, movers, loot = {}, {}, {}, {}
    clock, resetIn, held, cap, map = 1800000000, 36000, 84, 250, 230
    dead, targetGuid, listener, plugin = false, nil, nil, nil
    RealsTrackerDB = db
    UIParent = widget()
    SlashCmdList = {}
    time = function() return clock end
    GetTime = function() return clock end
    GetLocale = function() return opts.locale or "deDE" end
    CreateFrame = function(_, name, parent) local f = widget(parent); if name then _G[name] = f end; return f end
    C_DateAndTime = { GetSecondsUntilDailyReset = function() return resetIn end }
    C_CurrencyInfo = { GetCurrencyInfo = function(id) assert(id == 3469)
        return { quantity = held, maxQuantity = cap, iconFileID = 1 } end }
    C_Timer = { After = function(_, f) timers[#timers + 1] = f end, NewTicker = function(_, f) loaded.tick = f end }
    IsInInstance = function() return map ~= nil end
    GetInstanceInfo = function() return "x", "party", 1, "", 5, 0, false, map end
    UnitGUID = function(u) if u == "target" then return targetGuid end end
    UnitName = function(u) return u == "player" and "Tester" or "Leiche" end
    UnitClass = function() return "Schamane", "SHAMAN" end
    UnitIsDead = function() return dead end
    GetNumLootItems = function() return #loot end
    GetLootSlotInfo = function(i) return 1, "x", 1, loot[i].currency end
    GetLootSourceInfo = function(i) return unpack(loot[i].src) end
    PlaySound = function() end
    SOUNDKIT = { RAID_WARNING = 1 }
    GameTooltip = widget()
    EllesmereUI = {
        IsSecret = function(v) return v == SECRET end,
        CharGUID = function() return "Player-1-A" end,
        GetAccentColor = function() return 0, 1, 1 end,
        RegAccent = function() end,
        ApplyModuleFont = function(fs) fs.font = true end,
        PP = { CreateBorder = function() end, Size = function(f, w, h) f:SetSize(w, h) end,
            Point = function(f, ...) f:SetPoint(...) end },
        WB_COLOURS = {},
        MakeStyledButton = function(b, t, _, _, click) b.label = t; b:SetScript("OnClick", click)
            return widget(b), widget(b), widget(b) end,
        ShowWidgetTooltip = function(_, t) loaded.tooltip = t end, HideWidgetTooltip = function() end,
        RegisterEscapeClose = not opts.noEscape and function() end or nil,
        RegisterUnlockModeListener = function(_, owner, fn) assert(owner == "RealsTracker"); listener = fn end,
        MakeUnlockElement = function(o) return o end,
        RegisterUnlockElements = function(_, list, folder) assert(folder == "RealsTracker")
            for _, e in ipairs(list) do movers[e.key] = e end end,
        NotifyElementResized = function() end,
        RegisterPlugin = function(id, spec) assert(id == "RealsTracker"); plugin = spec; return true end,
        GetPluginModuleKey = function(id, k) return plugin and "plugin:" .. id .. ":" .. k end,
        OpenPlugin = function() end, OpenUnlockMode = function() end, RegisterOnHide = function() end,
        IsSearchPrebuild = function() return true end, RefreshPage = function() end,
        BlankRowCfg = function() return { type = "label", text = "" } end,
        Widgets = {
            SectionHeader = function(_, _, t) assert(type(t) == "string"); return nil, 30 end,
            DualRow = function(_, _, _, l, r)
                for _, c in ipairs({ l, r }) do
                    assert(c.type and c.text)
                    if c.type == "toggle" or c.type == "slider" then c.setValue(c.getValue()) end
                end
                assert(r, "right half missing"); return nil, 40
            end,
        },
    }
    ns, loaded = {}, {}
    for line in io.lines("RealsTracker.toc") do
        if line:match("%.lua$") then assert(loadfile(line))("RealsTracker", ns) end
    end
    loaded.fire = function(e, ...)
        for _, f in ipairs(frames) do if f.events[e] and f.scripts.OnEvent then f.scripts.OnEvent(f, e, ...) end end
    end
    loaded.fire("ADDON_LOADED", "RealsTracker")
    loaded.fire("PLAYER_LOGIN")
    loaded.fire("PLAYER_ENTERING_WORLD")
end
local function fire(...) loaded.fire(...) end
local function flush() local t = timers; timers = {}; for _, f in ipairs(t) do f() end end
local function wait(s) clock = clock + s; resetIn = resetIn - s; if resetIn <= 0 then resetIn = resetIn + 86400 end end
local function gain(n) held = held + n; fire("CURRENCY_DISPLAY_UPDATE", 3469, held, n); flush() end
local function kill(enc, ok, name) fire("ENCOUNTER_END", enc, name or "x", 1, 5, ok == nil and 1 or ok) end
local function corpse(npc) return "Creature-0-1-230-5-" .. npc .. "-0000ABCDEF" end
local function open(real, ...) loot = { { currency = real and 3469 or nil, src = { ... } } }; fire("LOOT_READY"); fire("LOOT_OPENED") end
local function done(npc) return ns.IsDone(ns.char, ns.BossByNpc(npc, ns.db.learned), ns.From()) end
local function reminder() return RealsTrackerReminder:IsShown() end

local passed, failed = 0, 0
local function test(name, fn, db, opts)
    local ok, err = xpcall(function() boot(db, opts); fn() end, debug.traceback)
    if ok then passed = passed + 1 else failed = failed + 1; print("FAIL " .. name .. "\n   " .. tostring(err)) end
end
local function eq(a, b, w) if a ~= b then error((w or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end

test("window shows held, cap and what is left today", function()
    local left = ns.Remaining(ns.char, ns.db.learned, ns.From())
    assert(RealsTrackerFrame.held:GetText():find("84 / 250", 1, true))
    assert(RealsTrackerFrame.left:GetText():find(left .. "+", 1, true), RealsTrackerFrame.left:GetText())
end)
test("window moves only through Unlock Mode and keeps its place", function()
    eq(RealsTrackerFrame.scripts.OnDragStart, nil)
    local m = movers.RealsTracker_Window
    eq(m.getFrame(), RealsTrackerFrame)
    m.savePos(m.key, "CENTER", "CENTER", 12, -34)
    local p = m.loadPos(m.key)
    eq(p.x, 12); eq(p.y, -34); eq(p.point, "CENTER"); eq(p.relPoint, "CENTER")
    m.clearPos(m.key); eq(m.loadPos(m.key), nil)
    assert(movers.RealsTracker_List and movers.RealsTracker_Reminder)
    eq(m.elementOptions.module, "plugin:RealsTracker:General")
end)
test("clicking a boss in the list ticks it and lowers the total; clicking again undoes it", function()
    RealsTrackerFrame.scripts.OnClick(RealsTrackerFrame, "LeftButton")
    eq(RealsTrackerList:IsShown(), true)
    local before, row = RealsTrackerFrame.left:GetText(), RealsTrackerList.rows[1]
    eq(row.name:GetText(), "Lord Incendius", "opens on the dungeon you are in:")
    row.scripts.OnClick(row); eq(done(9017), true)
    assert(RealsTrackerFrame.left:GetText() ~= before)
    row.scripts.OnClick(row); eq(done(9017), false)
    eq(RealsTrackerFrame.left:GetText(), before)
end)
test("mark all and clear work on the shown dungeon", function()
    ns.ToggleList()
    RealsTrackerList.all.scripts.OnClick(RealsTrackerList.all)
    eq(done(9017), true); eq(done(9019), true); eq(done(10363), false)
    RealsTrackerList.none.scripts.OnClick(RealsTrackerList.none)
    eq(done(9017), false)
end)
test("kill, loot, gain: reminder shows, then the boss is ticked by itself", function()
    kill(232); eq(reminder(), true)
    assert(RealsTrackerReminder.boss:GetText():find("Lord Incendius", 1, true))
    open(true, corpse(9017), 1); gain(1); fire("LOOT_CLOSED")
    eq(done(9017), true); eq(reminder(), false)
    assert(RealsTrackerFrame.held:GetText():find("85 / 250", 1, true))
end)
test("a gain without a loot window goes to the boss just killed", function()
    kill(232); gain(1); eq(done(9017), true)
end)
test("looting an older corpse ticks that boss, not the newest", function()
    kill(232); wait(60); kill(236)
    open(true, corpse(9017), 1); gain(1)
    eq(done(9017), true); eq(done(9033), false); eq(reminder(), true)
end)
test("two corpses in one loot window are both ticked", function()
    kill(232); kill(236)
    open(true, corpse(9017), 1, corpse(9033), 1); gain(1); gain(1)
    eq(done(9017), true); eq(done(9033), true)
end)
test("three Reals in pieces belong to one boss", function()
    map = 229; kill(275); kill(274); open(true, corpse(9568), 1)
    gain(1); gain(1); gain(1)
    eq(ns.char.marks[9568].n, 3); eq(done(10220), false)
end)
test("pieces without a loot window stay on one boss", function()
    map = 229; kill(274); wait(30); kill(275); gain(1); gain(1); gain(1)
    eq(ns.char.marks[9568].n, 3); eq(done(10220), false)
end)
test("a wipe brings no reminder", function() kill(232, 0); eq(reminder(), false) end)
test("a boss already looted today brings no reminder", function()
    kill(232); gain(1); wait(3600); kill(232); eq(reminder(), false)
end)
test("ticking the boss by hand ends its reminder", function()
    kill(232); ns.ToggleBoss(ns.BossByNpc(9017)); eq(reminder(), false)
end)
test("an opened corpse without a Real ends the reminder and ticks nothing", function()
    kill(232); open(false, corpse(9017), 1); fire("LOOT_CLOSED")
    eq(reminder(), false); eq(done(9017), false)
end)
test("closing the loot with the Real still in it keeps the reminder", function()
    kill(232); open(true, corpse(9017), 1); fire("LOOT_CLOSED"); eq(reminder(), true)
end)
test("a click dismisses the reminder", function()
    kill(232); RealsTrackerReminder.scripts.OnClick(RealsTrackerReminder); eq(reminder(), false)
end)
test("the reminder hides outside the instance", function()
    kill(232); map = nil; fire("PLAYER_ENTERING_WORLD"); eq(reminder(), false)
end)
test("at the cap there is no reminder", function()
    held = 250; fire("CURRENCY_DISPLAY_UPDATE"); kill(232); eq(reminder(), false)
end)
test("the reminder can be turned off", function()
    ns.db.opts.reminder = false; kill(232); eq(reminder(), false)
end)
test("Unlock Mode previews the reminder", function()
    local w, h = movers.RealsTracker_Reminder.getSize()
    assert(w > 40 and h > 0, "the mover needs a size before the preview shows")
    listener(true); eq(reminder(), true)
    listener(false, "save"); eq(reminder(), false)
end)
test("a boss without an encounter is noticed by its death or its corpse", function()
    map = 229; fire("UNIT_DIED", corpse(10264)); eq(reminder(), true)
    open(true, corpse(10264), 1); gain(1); eq(done(10264), true)
    targetGuid, dead = corpse(10899), true
    fire("PLAYER_TARGET_CHANGED"); eq(reminder(), true)
end)
test("Reals from a quest tick no boss", function()
    kill(232); fire("QUEST_TURNED_IN", 1); gain(1); eq(done(9017), false)
end)
test("spending Reals ticks no boss", function()
    kill(232); gain(-50); eq(done(9017), false)
end)
test("an unlisted boss is learned from its drop and listed", function()
    map = 2974; kill(9999, 1, "Neuer Boss"); eq(reminder(), false)
    open(true, corpse(555), 1); gain(1)
    local found
    for _, d in ipairs(ns.List(ns.db.learned)) do for _, b in ipairs(d.bosses) do if b.name == "Neuer Boss" then found = b end end end
    assert(found, "not listed"); eq(ns.IsDone(ns.char, found, ns.From()), true)
    wait(86400); kill(9999, 1, "Neuer Boss"); eq(reminder(), true)
    open(true, corpse(555), 1); gain(1)
    eq(ns.IsDone(ns.char, found, ns.From()), true); eq(reminder(), false)
    local count = 0
    for _, l in pairs(ns.db.learned) do if l.name then count = count + 1 end end
    eq(count, 1, "learned entries:")
end)
test("seeing the same corpse again does not bring the reminder back", function()
    map = 229; fire("UNIT_DIED", corpse(10264)); open(false, corpse(10264), 1); fire("LOOT_CLOSED")
    wait(200); targetGuid, dead = corpse(10264), true; fire("PLAYER_TARGET_CHANGED"); eq(reminder(), false)
end)
test("the corpse of a boss known from its encounter does not bring a dismissed reminder back", function()
    kill(232); ns.DismissReminder()
    wait(200); targetGuid, dead = corpse(9017), true; fire("PLAYER_TARGET_CHANGED"); eq(reminder(), false)
end)
test("a listed boss whose encounter never fires is still noticed by its death", function()
    fire("UNIT_DIED", corpse(9016)); eq(reminder(), true)
    map = 329; fire("UNIT_DIED", corpse(10813)); eq(reminder(), true)
end)
test("one of the Seven dying is not the boss dying", function()
    fire("UNIT_DIED", corpse(9034)); eq(reminder(), false)
end)
test("logs in without RegisterEscapeClose, which EUI defines at its own login", function()
    assert(RealsTrackerReminder and plugin); ns.ToggleList(); eq(RealsTrackerList:IsShown(), true)
end, nil, { noEscape = true })
test("the daily reset opens every boss again, also while online", function()
    local fresh = RealsTrackerFrame.left:GetText()
    kill(232); gain(1); ns.ToggleBoss(ns.BossByNpc(9019))
    assert(RealsTrackerFrame.left:GetText() ~= fresh)
    wait(36000 + 60); loaded.tick()
    eq(done(9017), false); eq(done(9019), false); eq(RealsTrackerFrame.left:GetText(), fresh)
end)
test("marks survive a relog the same day", function()
    kill(232); gain(1); local db = RealsTrackerDB
    boot(db); eq(done(9017), true)
end)
test("secret values raise no errors", function()
    fire("ENCOUNTER_END", SECRET, SECRET, SECRET, SECRET, SECRET)
    fire("CURRENCY_DISPLAY_UPDATE", SECRET, SECRET, SECRET); fire("UNIT_DIED", SECRET)
    loot = { { currency = SECRET, src = { SECRET, SECRET } } }; fire("LOOT_OPENED"); fire("LOOT_CLOSED")
    targetGuid, dead = SECRET, SECRET; fire("PLAYER_TARGET_CHANGED"); fire("UPDATE_MOUSEOVER_UNIT")
    held, cap, map = SECRET, SECRET, SECRET; fire("CURRENCY_DISPLAY_UPDATE"); fire("PLAYER_ENTERING_WORLD"); flush()
end)
test("settings page builds; English client gets English", function()
    for _, m in ipairs(plugin.modules) do for _, p in ipairs(m.pages) do assert(m.buildPage(p, UIParent, -10) > 0) end end
    assert(RealsTrackerFrame.left:GetText():find("today", 1, true))
end, nil, { locale = "enUS" })
test("tooltip lists other characters", function()
    RealsTrackerFrame.scripts.OnEnter(RealsTrackerFrame)
    assert(loaded.tooltip:find("Twink", 1, true) and loaded.tooltip:find("42", 1, true))
end, { chars = { ["Player-1-B"] = { name = "Twink", held = 42, marks = {} } } })

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
