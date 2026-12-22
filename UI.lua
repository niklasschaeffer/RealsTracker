if EUI_CLIENT_BLOCKED then return end
-- The small window, the boss list and the loot reminder. None can be dragged directly: EUI's Unlock Mode moves them.
local ADDON, ns = ...
local EUI = EllesmereUI
local L = ns.L

local GREEN, ORANGE, GREY, WHITE = { 0.35, 0.9, 0.45 }, { 1, 0.65, 0.2 }, { 0.55, 0.55, 0.55 }, { 1, 1, 1 }
local LIST_W, SIDE_W, ROW_H, HEAD_H, FOOT_H, PAD = 470, 200, 20, 30, 30, 8
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_Coin_01"

local window, list, reminder
local unlocked = false        -- an Unlock Mode session is open
local selected                -- key of the dungeon the list shows
local frames = {}             -- mover key -> frame
local DEFAULT_POS = {
    RealsTracker_Window = { point = "CENTER", relPoint = "CENTER", x = 0, y = 300 },
    RealsTracker_List = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 },
    RealsTracker_Reminder = { point = "CENTER", relPoint = "CENTER", x = 0, y = 180 },
}

local function Color(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end

local function Text(parent, size, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    EUI.ApplyModuleFont(fs, nil, size)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

local function Panel(name, strata, kind)
    local f = CreateFrame(kind or "Frame", name, UIParent)
    f:SetFrameStrata(strata)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.06, 0.08, 0.92)
    EUI.PP.CreateBorder(f, 1, 1, 1, 0.15)
    return f
end

---------------------------------------------------------------------------
-- positions
---------------------------------------------------------------------------
local function Place(key)
    local p, f = ns.db.pos[key] or DEFAULT_POS[key], frames[key]
    f:ClearAllPoints()
    f:SetPoint(p.point, UIParent, p.relPoint, p.x, p.y)
end

local function Mover(key, order, label, isHidden)
    return EUI.MakeUnlockElement({
        key = key, label = label, group = "Reals Tracker", order = order,
        getFrame = function() return frames[key] end,
        getSize = function() return frames[key]:GetSize() end,
        savePos = function(_, point, relPoint, x, y)
            ns.db.pos[key] = { point = point, relPoint = relPoint, x = x, y = y }
            Place(key)
        end,
        loadPos = function() return ns.db.pos[key] end,
        clearPos = function() ns.db.pos[key] = nil end,
        applyPos = function() Place(key) end,
        isHidden = isHidden,
        noResize = true, noSpecLayout = true,
        elementOptions = { module = EUI.GetPluginModuleKey(ADDON, "General"), page = L("Settings", "Einstellungen") },
    })
end

function ns.RegisterMovers()
    EUI:RegisterUnlockElements({
        Mover("RealsTracker_Window", 1, "Reals Tracker", function() return not ns.db.opts.window end),
        Mover("RealsTracker_Reminder", 2, L("Reals: Loot Reminder", "Reals: Loot-Erinnerung"),
            function() return not ns.db.opts.reminder end),
        -- only while the list is open, so it does not cover the screen
        Mover("RealsTracker_List", 3, L("Reals: Boss List", "Reals: Bossliste"), function() return not list:IsShown() end),
    }, ADDON)
    EUI:RegisterUnlockModeListener(ADDON, function(active) unlocked = active; ns.Refresh() end)
end

---------------------------------------------------------------------------
-- the small window
---------------------------------------------------------------------------
local function Totals()
    local open, unsure = ns.Remaining(ns.char, ns.db.learned, ns.From())
    return ns.Lootable(open, ns.char.held, ns.char.max), open, unsure
end

local function ShowTooltip()
    local lootable, open, unsure = Totals()
    local lines = {
        "Tarnished Undermine Reals",
        (L("Still lootable today: %d", "Heute noch lootbar: %d")):format(lootable),
    }
    if lootable < open then
        lines[#lines + 1] = (L("Open bosses would pay %d, but the cap leaves room for %d.",
            "Offene Bosse geben %d, bis zum Limit passen aber nur %d.")):format(open, lootable)
    end
    if unsure > 0 then
        lines[#lines + 1] = (L("+ %d bosses whose drop is unconfirmed", "+ %d Bosse, deren Drop nicht bestätigt ist")):format(unsure)
    end
    lines[#lines + 1] = L("Daily reset in ", "Täglicher Reset in ") .. ns.Duration(ns.SecondsToReset())
    local alts = {}
    for id, c in pairs(ns.db.chars) do
        if id ~= ns.charID and c.name and c.held then alts[#alts + 1] = c.name .. ": " .. c.held end
    end
    if #alts > 0 then
        table.sort(alts)
        lines[#lines + 1] = "\n" .. L("Other characters", "Andere Charaktere")
        for _, a in ipairs(alts) do lines[#lines + 1] = a end
    end
    EUI.ShowWidgetTooltip(window, table.concat(lines, "\n"), { footer = L("Left-click: boss list. Right-click: settings.",
        "Linksklick: Bossliste. Rechtsklick: Einstellungen.") })
end

local function BuildWindow()
    window = Panel("RealsTrackerFrame", "MEDIUM", "Button")
    window:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    window.icon = window:CreateTexture(nil, "ARTWORK")
    window.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    window.icon:SetPoint("LEFT", PAD, 0)
    window.held, window.left, window.timer = Text(window, 12), Text(window, 12), Text(window, 10)
    Color(window.timer, GREY)
    window:SetScript("OnClick", function(_, button)
        if button == "RightButton" then EUI.OpenPlugin(ADDON) else ns.ToggleList() end
    end)
    window:SetScript("OnEnter", ShowTooltip)
    window:SetScript("OnLeave", function() EUI.HideWidgetTooltip() end)
    frames.RealsTracker_Window = window
end

local function RefreshWindow()
    local o = ns.db.opts
    window:SetShown(o.window)
    if not o.window then return end
    local lootable, open, unsure = Totals()
    local size = o.fontSize
    window.bg:SetColorTexture(0.05, 0.06, 0.08, o.bgAlpha)
    window.icon:SetTexture(ns.icon or FALLBACK_ICON)
    local held = tostring(ns.char.held or "?")
    if ns.char.max then held = held .. " / " .. ns.char.max end
    window.held:SetText("Reals: " .. held)
    window.left:SetText((L("Left today: %d%s", "Heute noch: %d%s")):format(lootable, unsure > 0 and "+" or ""))
    Color(window.left, (lootable < open and ORANGE) or (open + unsure == 0 and GREEN) or WHITE)
    window.timer:SetText(o.timer and ("Reset: " .. ns.Duration(ns.SecondsToReset())) or "")

    local line, width, y = size + 4, 0, -6
    local iconSize = 2 * line
    for _, fs in ipairs({ window.held, window.left, window.timer }) do
        EUI.ApplyModuleFont(fs, nil, fs == window.timer and size - 2 or size)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", PAD + iconSize + PAD, y)
        y = y - line
        width = math.max(width, fs:GetStringWidth() or 0)
    end
    window.icon:SetSize(iconSize, iconSize)
    local w = math.ceil((iconSize + width + 3 * PAD) / 10) * 10 -- in steps, so a digit more does not make it jump
    local h = (o.timer and 3 or 2) * line + 12
    local oldW, oldH = window:GetSize()
    if math.abs(oldW - w) > 0.5 or math.abs(oldH - h) > 0.5 then
        window:SetSize(w, h)
        EUI.NotifyElementResized("RealsTracker_Window")
    end
end

---------------------------------------------------------------------------
-- the boss list: dungeons on the left, the chosen one's bosses on the right
---------------------------------------------------------------------------
local function Row(parent, x, w, i)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(w, ROW_H)
    r:SetPoint("TOPLEFT", x, -(HEAD_H + (i - 1) * ROW_H))
    r.hover = r:CreateTexture(nil, "HIGHLIGHT")
    r.hover:SetAllPoints()
    r.hover:SetColorTexture(1, 1, 1, 0.08)
    r.info = Text(r, 11, "RIGHT")
    r.info:SetPoint("RIGHT", -6, 0)
    r.name = Text(r, 11)
    return r
end

local function DungeonRow(i)
    local r = list.dungeons[i]
    if r then return r end
    r = Row(list, 1, SIDE_W, i)
    r.name:SetPoint("LEFT", 8, 0)
    r.name:SetPoint("RIGHT", r.info, "LEFT", -4, 0)
    r.sel = r:CreateTexture(nil, "BACKGROUND")
    r.sel:SetAllPoints()
    r:SetScript("OnClick", function(self) selected = self.key; ns.Refresh() end)
    list.dungeons[i] = r
    return r
end

local function BossRow(i)
    local r = list.rows[i]
    if r then return r end
    r = Row(list, SIDE_W + PAD, LIST_W - SIDE_W - PAD - 1, i)
    r.box = r:CreateTexture(nil, "ARTWORK")
    r.box:SetSize(12, 12)
    r.box:SetPoint("LEFT", 4, 0)
    r.box:SetColorTexture(1, 1, 1, 0.15)
    r.tick = r:CreateTexture(nil, "OVERLAY")
    r.tick:SetSize(16, 16)
    r.tick:SetPoint("CENTER", r.box, "CENTER")
    r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    r.name:SetPoint("LEFT", r.box, "RIGHT", 7, 0)
    r.name:SetPoint("RIGHT", r.info, "LEFT", -4, 0)
    r:SetScript("OnClick", function(self) ns.ToggleBoss(self.boss) end)
    list.rows[i] = r
    return r
end

local function Button(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 20)
    EUI.MakeStyledButton(b, text, 10, EUI.WB_COLOURS, onClick)
    return b
end

local function BuildList()
    list = Panel("RealsTrackerList", "HIGH")
    list:Hide()
    list.dungeons, list.rows = {}, {}
    list.title = Text(list, 13)
    list.title:SetPoint("TOPLEFT", 8, -8)
    list.title:SetText(L("Reals: bosses looted today", "Reals: heute gelootete Bosse"))
    list.close = Button(list, "X", 20, function() ns.ToggleList() end)
    list.close:SetPoint("TOPRIGHT", -5, -5)
    list.none = Button(list, L("Clear", "Leeren"), 65, function() ns.MarkDungeon(list.dungeon, false) end)
    list.none:SetPoint("BOTTOMRIGHT", -6, 6)
    list.all = Button(list, L("Mark all", "Alle"), 65, function() ns.MarkDungeon(list.dungeon, true) end)
    list.all:SetPoint("RIGHT", list.none, "LEFT", -6, 0)
    list.foot = Text(list, 10)
    list.foot:SetPoint("BOTTOMLEFT", 8, 10)
    Color(list.foot, GREY)
    frames.RealsTracker_List = list
end

local function LeftText(left, unsure)
    if left == 0 and unsure > 0 then return "?" end
    return left .. (unsure > 0 and "+" or "")
end

local function RefreshList()
    if not list:IsShown() then return end
    local from, learned = ns.From(), ns.db.learned
    local all = ns.List(learned)
    list.dungeon = all[1]
    for _, d in ipairs(all) do if d.key == selected then list.dungeon = d end end
    local r, g, b = EUI.GetAccentColor()

    for i, d in ipairs(all) do
        local row = DungeonRow(i)
        local left, unsure, done = ns.DungeonLeft(d, ns.char, learned, from)
        local finished = done == #d.bosses
        row.key = d.key
        row.name:SetText(ns.Name(d))
        row.info:SetText(finished and L("done", "fertig") or LeftText(left, unsure))
        Color(row.name, finished and GREY or WHITE)
        Color(row.info, finished and GREEN or WHITE)
        row.sel:SetColorTexture(r, g, b, d.key == list.dungeon.key and 0.25 or 0)
        row:Show()
    end
    for i = #all + 1, #list.dungeons do list.dungeons[i]:Hide() end

    local bosses = list.dungeon.bosses
    for i, boss in ipairs(bosses) do
        local row = BossRow(i)
        local done, n = ns.IsDone(ns.char, boss, from), ns.Payout(boss, learned)
        row.boss = boss
        row.name:SetText(ns.Name(boss))
        row.info:SetText(n and tostring(n) or "?")
        row.tick:SetShown(done)
        Color(row.name, done and GREY or WHITE)
        Color(row.info, done and GREY or WHITE)
        row:Show()
    end
    for i = #bosses + 1, #list.rows do list.rows[i]:Hide() end

    list.foot:SetText(L("Click = looted.  ? = unconfirmed.  Reset: ", "Klick = gelootet.  ? = unbestätigt.  Reset: ")
        .. ns.Duration(ns.SecondsToReset()))
    list:SetSize(LIST_W, HEAD_H + math.max(#all, #bosses) * ROW_H + FOOT_H)
end

function ns.ToggleList()
    if list:IsShown() then list:Hide() return end
    -- open on the dungeon you are in, unless one of its wings is already chosen
    local map, here = ns.Instance(), nil
    for _, d in ipairs(ns.List(ns.db.learned)) do
        if map and d.map == map and (not here or d.key == selected) then here = d.key end
    end
    selected = here or selected
    if EUI.RegisterEscapeClose and not list.escape then -- EUI defines it at PLAYER_LOGIN, maybe after us
        list.escape = true
        EUI.RegisterEscapeClose(list)
    end
    list:Show()
    ns.Refresh()
end

---------------------------------------------------------------------------
-- the reminder
---------------------------------------------------------------------------
local function BuildReminder()
    reminder = CreateFrame("Button", "RealsTrackerReminder", UIParent)
    reminder:SetFrameStrata("HIGH")
    reminder:SetClampedToScreen(true)
    reminder:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    reminder:Hide()
    reminder.icon = reminder:CreateTexture(nil, "ARTWORK")
    reminder.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    reminder.icon:SetPoint("LEFT", 0, 0)
    reminder.title, reminder.boss = Text(reminder, 18), Text(reminder, 13)
    reminder.title:SetPoint("BOTTOMLEFT", reminder.icon, "RIGHT", 8, 1)
    reminder.boss:SetPoint("TOPLEFT", reminder.icon, "RIGHT", 8, -2)
    Color(reminder.title, ORANGE)

    local pulse = reminder:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.45)
    fade:SetDuration(0.6)
    reminder:SetScript("OnShow", function() pulse:Play() end)
    reminder:SetScript("OnHide", function() pulse:Stop() end)
    reminder:SetScript("OnClick", ns.DismissReminder)
    reminder:SetScript("OnEnter", function()
        EUI.ShowWidgetTooltip(reminder, L("Click to dismiss", "Klicken zum Ausblenden"))
    end)
    reminder:SetScript("OnLeave", function() EUI.HideWidgetTooltip() end)
    frames.RealsTracker_Reminder = reminder
end

local function RefreshReminder()
    local boss = ns.Reminder()
    local size = ns.db.opts.reminderSize
    local sure = not boss or ns.Payout(boss, ns.db.learned)
    reminder.icon:SetTexture(ns.icon or FALLBACK_ICON)
    reminder.icon:SetSize(size, size)
    EUI.ApplyModuleFont(reminder.title, nil, math.floor(size * 0.45))
    EUI.ApplyModuleFont(reminder.boss, nil, math.floor(size * 0.32))
    reminder.title:SetText(sure and L("Loot your Real!", "Real looten!") or L("Loot: maybe a Real", "Looten: evtl. ein Real"))
    reminder.boss:SetText(boss and ns.Name(boss) or L("Boss name", "Bossname"))
    local text = math.max(reminder.title:GetStringWidth() or 0, reminder.boss:GetStringWidth() or 0)
    reminder:SetSize(size + 8 + math.ceil(text), size) -- also while hidden: its mover needs a size
    reminder:SetShown(boss ~= nil or (unlocked and ns.db.opts.reminder))
end

---------------------------------------------------------------------------
function ns.BuildUI()
    BuildWindow()
    BuildList()
    BuildReminder()
    for key in pairs(frames) do Place(key) end
end

function ns.Refresh()
    RefreshWindow()
    RefreshList()
    RefreshReminder()
end
