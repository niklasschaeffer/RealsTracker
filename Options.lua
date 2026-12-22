if EUI_CLIENT_BLOCKED then return end
-- The page in EllesmereUI's options, and the slash command.
local ADDON, ns = ...
local EUI = EllesmereUI
local L = ns.L

local function Option(kind, key, text, extra)
    local cfg = extra or {}
    cfg.type, cfg.text = kind, text
    cfg.getValue = function() return ns.db.opts[key] end
    cfg.setValue = function(v) ns.db.opts[key] = v; ns.Refresh() end
    return cfg
end

local function BuildPage(_, parent, yOffset)
    local W, y = EUI.Widgets, yOffset
    local function Header(text) local _, h = W:SectionHeader(parent, text, y); y = y - h end
    local function Pair(left, right) local _, h = W:DualRow(parent, y, left, right); y = y - h end

    Header(L("SMALL WINDOW", "KLEINES FENSTER"))
    Pair(Option("toggle", "window", L("Show Window", "Fenster anzeigen")),
        Option("toggle", "timer", L("Show Reset Timer", "Reset-Timer anzeigen")))
    Pair(Option("slider", "fontSize", L("Font Size", "Schriftgröße"), { min = 9, max = 24, step = 1 }),
        Option("slider", "bgAlpha", L("Background Opacity", "Hintergrund-Deckkraft"), { min = 0, max = 1, step = 0.05 }))
    Pair({ type = "labeledButton", text = L("Bosses Looted Today", "Heute gelootete Bosse"),
            buttonText = L("Open List", "Liste öffnen"), onClick = function() ns.ToggleList() end },
        { type = "labeledButton", text = L("Move Windows", "Fenster verschieben"),
            buttonText = "Unlock Mode", onClick = function() EUI:OpenUnlockMode() end })

    Header(L("LOOT REMINDER", "LOOT-ERINNERUNG"))
    Pair(Option("toggle", "reminder", L("Remind Me to Loot", "Ans Looten erinnern"),
            { tooltip = L("Shows after a boss dies that can still pay you a Real today, until you loot it.",
                "Erscheint, wenn ein Boss stirbt, der dir heute noch einen Real geben kann, bis du ihn gelootet hast.") }),
        Option("toggle", "sound", L("Play a Sound", "Ton abspielen")))
    Pair(Option("slider", "reminderSize", L("Size", "Größe"), { min = 24, max = 96, step = 2 }), EUI.BlankRowCfg())
    return math.abs(y)
end

function ns.BuildOptions()
    EUI.RegisterPlugin(ADDON, {
        label = "Reals Tracker",
        modules = { {
            key = "General",
            title = "Reals Tracker",
            description = L("Tarnished Undermine Reals: held, still lootable today, and a loot reminder.",
                "Tarnished Undermine Reals: Bestand, heute noch lootbar und eine Loot-Erinnerung."),
            pages = { L("Settings", "Einstellungen") },
            buildPage = BuildPage,
            onReset = function() ns.ResetOptions(); ns.Refresh() end,
        } },
    })
    ns.RegisterMovers()
    EUI:RegisterOnHide(ns.Refresh) -- the player may have changed EUI's font
end

SLASH_REALSTRACKER1, SLASH_REALSTRACKER2 = "/realstracker", "/rtr"
SlashCmdList.REALSTRACKER = function() if ns.char then ns.ToggleList() end end
