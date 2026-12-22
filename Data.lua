if EUI_CLIENT_BLOCKED then return end
-- Which bosses drop Tarnished Undermine Reals. Bosses are matched by NPC and encounter ID, never by name, so any
-- client language works. n is the payout; nil means unconfirmed (shown as "?") until the addon sees one drop.
local _, ns = ...

ns.CURRENCY_ID = 3469
ns.ICON_ITEM = 226404

local function B(n, npcs, encounters, en, de)
    return { key = npcs[1], n = n, npcs = npcs, encounters = encounters, en = en, de = de or en }
end

ns.DUNGEONS = {
    { key = "bmh", map = 2974, en = "Blackmaw Hold", de = "Schwarzschlundfeste", bosses = {
        B(1, { 247195 }, { 3315 }, "Withermaw", "Welkschlund"),
        B(1, { 247206 }, { 3316 }, "Impaan the Imprisoner", "Impaan der Kerkermeister"),
        B(1, { 247209 }, { 3327 }, "Elder Shaman Bloodmane", "Schamanenältester Bloodmane"),
        B(1, { 247198 }, { 3322 }, "Bonesnout the Unbroken", "Knochenschnauze der Ungebrochene"),
        B(1, { 247234 }, { 3334 }, "Varrox Bleakhoof"),
        B(1, { 247207 }, { 3323 }, "Blackmaw Behemoth", "Behemoth des Schwarzschlunds"),
        B(1, { 247231 }, { 3336 }, "Unbound Spirit", "Ungebundener Geist"),
    } },
    { key = "brd", map = 230, en = "Blackrock Depths", de = "Schwarzfelstiefen", bosses = {
        B(1, { 9017 }, { 232 }, "Lord Incendius"),
        B(1, { 9056 }, { 234 }, "Fineous Darkvire"),
        B(1, { 9016 }, { 235 }, "Bael'Gar"),
        B(1, { 9033 }, { 236 }, "General Angerforge", "General Zornesschmied"),
        B(1, { 8983 }, { 237 }, "Golem Lord Argelmach", "Golemlord Argelmach"),
        B(1, { 9537 }, { 238 }, "Hurley Blackbreath", "Hurley Pestatem"),
        B(1, { 9502 }, { 239 }, "Phalanx"),
        B(1, { 9156 }, { 242 }, "Ambassador Flamelash", "Botschafter Flammenschlag"),
        B(nil, { 9039, 9034, 9035, 9036, 9037, 9038, 9040 }, { 243 }, "The Seven", "Die Sieben"),
        B(1, { 9938 }, { 244 }, "Magmus"),
        B(2, { 9019 }, { 2790, 245 }, "Emperor Dagran Thaurissan", "Imperator Dagran Thaurissan"),
    } },
    { key = "lbrs", map = 229, en = "Lower Blackrock Spire", de = "Untere Schwarzfelsspitze", bosses = {
        B(1, { 9196 }, { 267 }, "Highlord Omokk", "Hochlord Omokk"),
        B(1, { 9236 }, { 268 }, "Shadow Hunter Vosh'gajin", "Schattenjägerin Vosh'gajin"),
        B(1, { 9237 }, { 269 }, "War Master Voone", "Kriegsmeister Voone"),
        B(1, { 10596 }, { 270 }, "Mother Smolderweb", "Mutter Glimmernetz"),
        B(1, { 10584 }, { 271 }, "Urok Doomhowl", "Urok Schreckensbote"),
        B(nil, { 9736 }, { 272 }, "Quartermaster Zigris", "Rüstmeister Zigris"),
        B(1, { 10220 }, { 274 }, "Halycon"),
        B(1, { 10268 }, { 273 }, "Gizrul the Slavener", "Gizrul der Geifernde"),
        B(3, { 9568 }, { 275 }, "Overlord Wyrmthalak", "Oberanführer Wyrmthalak"),
    } },
    { key = "ubrs", map = 229, en = "Upper Blackrock Spire", de = "Obere Schwarzfelsspitze", bosses = {
        B(1, { 9816 }, { 3062 }, "Pyroguard Emberseer", "Feuerwache Glutseher"),
        B(nil, { 10264 }, {}, "Solakar Flamewreath", "Solakar Feuerkrone"),
        B(nil, { 10899 }, {}, "Goraluk Anvilcrack", "Goraluk Hammerbruch"),
        B(nil, { 10339 }, {}, "Gyth"),
        B(1, { 10429 }, { 3063 }, "Warchief Rend Blackhand", "Kriegshäuptling Rend Blackhand"),
        B(1, { 10430 }, { 3068 }, "The Beast", "Die Bestie"),
        B(3, { 10363 }, { 3069 }, "General Drakkisath"),
    } },
    { key = "dme", map = 429, en = "Dire Maul East", de = "Düsterbruch Ost", bosses = {
        B(1, { 14354 }, { 2792 }, "Pusillin"),
        B(1, { 11490 }, { 343 }, "Zevrim Thornhoof", "Zevrim Dornhuf"),
        B(1, { 13280 }, { 344 }, "Hydrospawn", "Hydrobrut"),
        B(1, { 14327 }, { 345 }, "Lethtendris"),
        B(1, { 11492 }, { 346 }, "Alzzin the Wildshaper", "Alzzin der Wildformer"),
    } },
    { key = "dmn", map = 429, en = "Dire Maul North", de = "Düsterbruch Nord", bosses = {
        B(nil, { 14326 }, { 362 }, "Guard Mol'dar", "Wache Mol'dar"),
        B(nil, { 14322 }, { 363 }, "Stomper Kreeg", "Stampfer Kreeg"),
        B(nil, { 14321 }, { 364 }, "Guard Fengus", "Wache Fengus"),
        B(nil, { 14323 }, { 365 }, "Guard Slip'kik", "Wache Slip'kik"),
        B(nil, { 14325 }, { 366 }, "Captain Kromcrush"),
        B(nil, { 14324 }, { 367 }, "Cho'Rush the Observer", "Cho'Rush der Beobachter"),
        B(3, { 11501 }, { 368 }, "King Gordok", "König Gordok"),
    } },
    { key = "dmw", map = 429, en = "Dire Maul West", de = "Düsterbruch West", bosses = {
        B(1, { 11489 }, { 350 }, "Tendris Warpwood", "Tendris Wucherborke"),
        B(1, { 11488 }, { 347 }, "Illyanna Ravenoak", "Illyanna Rabeneiche"),
        B(1, { 11487 }, { 348 }, "Magister Kalendris"),
        B(1, { 11496 }, { 349 }, "Immol'thar"),
        B(1, { 11486 }, { 361 }, "Prince Tortheldrin", "Prinz Tortheldrin"),
    } },
    { key = "scholo", map = 289, en = "Scholomance", bosses = {
        B(1, { 10506 }, { 2805 }, "Kirtonos the Herald", "Kirtonos der Herold"),
        B(1, { 10503 }, { 2804 }, "Jandice Barov"),
        B(1, { 11622 }, { 2811 }, "Rattlegore", "Blutrippe"),
        B(1, { 10433 }, { 2809 }, "Marduk Blackpool"),
        B(1, { 10432 }, { 2813 }, "Vectus"),
        B(1, { 10508 }, { 2810 }, "Ras Frostwhisper", "Ras Frostraunen"),
        B(1, { 10505 }, { 2803 }, "Instructor Malicia", "Instrukteurin Malicia"),
        B(1, { 11261 }, { 2802 }, "Doctor Theolen Krastinov", "Doktor Theolen Krastinov"),
        B(1, { 10901 }, { 2808 }, "Lorekeeper Polkelt", "Hüter des Wissens Polkelt"),
        B(1, { 10507 }, { 2812 }, "The Ravenian", "Der Ravenier"),
        B(1, { 10504 }, { 2807 }, "Lord Alexei Barov"),
        B(1, { 10502 }, { 2806 }, "Lady Illucia Barov"),
        B(1, { 1853 }, { 2801 }, "Darkmaster Gandling", "Dunkelmeister Gandling"),
    } },
    { key = "shaper", map = 3001, en = "Shaper's Terrace", de = "Terrasse des Formers", bosses = {
        B(1, { 253201 }, { 3498 }, "Titanosaur", "Titanosaurus"),
        B(1, { 261813 }, { 3501 }, "Venomridge", "Giftkamm"),
        B(1, { 261812 }, { 3500 }, "Thunderhoof"),
        B(1, { 262127 }, { 3507 }, "Direhorn Matriarch", "Terrorhornmatriarchin"),
        B(1, { 253218 }, { 3499 }, "Izha'Rel and Tor'Rel", "Izha'Rel und Tor'Rel"),
        B(1, { 261809 }, { 3502 }, "Nanaya"),
    } },
    { key = "stratl", map = 329, en = "Stratholme (Living)", de = "Stratholme (Lebende)", bosses = {
        B(1, { 10516 }, { 472 }, "The Unforgiven", "Der Unverziehene"),
        B(1, { 10808 }, { 474 }, "Timmy the Cruel", "Timmy der Grausame"),
        B(1, { 11032 }, { 476 }, "Malor the Zealous", "Malor der Eifrige"),
        B(1, { 11143 }, { 2798, 1885 }, "Postmaster Malown", "Postmeister Malown"),
        B(1, { 11058 }, { 2797 }, "Ezra Grimm"),
        B(1, { 10997 }, { 475 }, "Cannon Master Willey", "Kanonenmeister Willey"),
        B(1, { 10811 }, { 477 }, "Archivist Galford", "Archivar Galford"),
        B(nil, { 10813, 10812 }, { 478 }, "Balnazzar"), -- 10812: Dathrohan, his first form
    } },
    { key = "stratu", map = 329, en = "Stratholme (Undead)", de = "Stratholme (Untote)", bosses = {
        B(1, { 10437 }, { 480 }, "Nerub'enkan"),
        B(1, { 10436 }, { 479 }, "Baroness Anastari"),
        B(1, { 10438 }, { 481 }, "Maleki the Pallid", "Maleki der Leichenblasse"),
        B(1, { 10435 }, { 482 }, "Magistrate Barthilas", "Magistrat Barthilas"),
        B(1, { 10439 }, { 483 }, "Ramstein the Gorger", "Ramstein der Verschlinger"),
        B(2, { 10440 }, { 484 }, "Baron Rivendare"),
    } },
    -- Most guides start at level 55 and leave this one out, so its payouts stay unconfirmed.
    { key = "st", map = 109, en = "Sunken Temple", de = "Versunkener Tempel", bosses = {
        B(nil, { 8580 }, { 3582, 2814 }, "Atal'alarion"),
        B(nil, { 5721, 5720 }, { 3588, 486, 3587, 487 }, "Dreamscythe & Weaver", "Traumsense & Wirker"),
        B(nil, { 5710, 5711 }, { 3589, 488 }, "Jammal'an & Ogom"),
        B(nil, { 5719, 5722 }, { 3586, 490, 3585, 491 }, "Morphaz & Hazzas"),
        B(nil, { 8443 }, { 3583, 492 }, "Avatar of Hakkar", "Avatar von Hakkar"),
        B(nil, { 5709 }, { 3584, 493 }, "Shade of Eranikus", "Eranikus' Schemen"),
    } },
}
