if EUI_CLIENT_BLOCKED then return end
local _, ns = ...

local german = GetLocale() == "deDE"

-- L(english, german)
function ns.L(en, de) return german and de or en end

-- A dungeon or boss: ours carry both names, learned bosses the one the game gave.
function ns.Name(x) return x.name or (german and x.de) or x.en end
