-- NPC / job table for Mog Stocker.
-- kind = 'ki'    : request a key item through the NPC menu
-- kind = 'trade' : trade `item` to the NPC, expecting key item `gives`
-- kind = 'shop'  : standard vendor buy (not implemented yet)
-- steps = { {option = N, unk1 = M}, ... } menu choices, filled in from
--         record.log (//ms record). Empty steps = job is skipped with a notice.

-- Dimmian's first menu choice restocks every missing Wildskeeper entry item.
-- Steps are from record.log. The automated packets in the recordings (13, 14, 12) varied
-- from visit to visit; sending only the confirmed pick (14) worked in testing.
-- `names` only decides WHEN to trigger (any one missing). Run //ms check to confirm
-- every name resolves.
local dimmian = {
    {kind = 'ki_set', name = 'Wildskeeper entry items', toggle = 'wildskeeper',
     names = {'Brier-proof net', 'Compass of transference', 'Magma mitigation set',
              'Resurrection retardant axe', 'Insulator tablet', 'Anti-glaciation gear'},
     steps = {{option = 14}}},
}

-- sold by Affi, Dremi and Shiftrix (see their entries)
local radialens = {kind = 'radialens', label = 'a Radialens', toggle = 'radialens', cost = 10000, menu_id = 9701,
    steps = {{option = 14, auto = true}, {option = 8, auto = true}, {option = 9, auto = true}, {option = 3, auto = true},
             {option = 2308, auto = true}, {option = 0, unk1 = 16384}}}

return {
    -- item id -> {option, slot, price}, decoded from the Port Bastok shop log (Windurst matched it)
    {name = 'Curio Vendor Moogle', zones = {'Port Windurst', 'Port Bastok'},
     jobs = {{kind = 'shop', toggle = 'curio'}}, catalog = require('curio_catalog')},
    {name = 'Curio Vendor Moogle', zones = {"Port San d'Oria"},
     jobs = {{kind = 'shop', toggle = 'curio'}}, catalog = require('curio_catalog'),
     assumed = 'assumed to have the same catalog and menu as the Port Windurst and Port Bastok ones'},

    -- The Pilgrim Moogle shows up as "???" until examined, so match that name too. Index 151 is the
    -- entity both recordings poked, which keeps this from matching any other "???" in Rabao.
    {name = 'Pilgrim Moogle', names = {'???', 'Pilgrim Moogle'}, index = 151, zones = {'Rabao'},
     -- Both step lists replay a recorded visit exactly, automated packets included: in the
     -- Moglophone II log the key item arrived right after an AUTOMATED packet (268), so
     -- automated choices can carry real actions here.
     jobs = {
         -- Moglophone: recorded as option 1 (auto) then option 4. The log was taken while already
         -- holding one, so what each of the two does is not yet confirmed.
         {kind = 'ki', name = 'Moglophone', toggle = 'moglophone', steps = {{option = 1, auto = true}, {option = 4}}, menu_id = 2001,
          timer = {key = 'moglophone', hours = 21, charges = 1}},
         -- Moglophone II: one key item id per copy held (3234-3236); up to 3, 3,000 segments each.
         -- Recorded purchase: 11 (auto), 268 (auto; key item arrived right after), 267 (auto),
         -- then 0 to close.
         {kind = 'ki', name = 'Moglophone II', toggle = 'moglophone2', want = 3, menu_id = 2001,
          steps = {{option = 11, auto = true, wait = 1.0},
                   {option = 268, auto = true, wait = 1.5},
                   {option = 267, auto = true},
                   {option = 0}}},
     }},

    {name = 'Incantrix', zones = {'Reisenjima'},
     -- record.log: option 2 (auto), then option 3. Replayed in full, since automated
     -- packets can carry real actions (see Pilgrim Moogle).
     jobs = {{kind = 'ki', name = 'Mystical canteen', toggle = 'canteen', steps = {{option = 2, auto = true}, {option = 3}},
              -- Incantrix holds up to 3; each one taken comes back 21 hours later. Menu parameter 8 reads 7 with all
              -- three ready and 3 at an earlier visit, so it looks like a bit mask of the canteens ready (unconfirmed).
              timer = {key = 'canteen', hours = 21, charges = 3, report_param = 8}}}},

    {name = 'Malobra', zones = {"Ra'Kaznar Inner Court"},
     -- record.log: 1 (auto), 2 (auto), then 2; the key item arrived right after the last one
     jobs = {{kind = 'ki', name = 'Macabre simulacrum', toggle = 'sinister',
              steps = {{option = 1, auto = true, wait = 1.0}, {option = 2, auto = true, wait = 1.0}, {option = 2}}}}},

    {name = 'Dimmian', zones = {'Eastern Adoulin'}, jobs = dimmian},

    -- Geas Fete: the key items for the monsters picked in the window (jobs/geas.lua, geas_data.lua), and the Radialens.
    -- The Radialens was recorded with all three (2026-12-16): same menu 9701, same options.
    {name = 'Affi', zones = {"Escha - Zi'Tah"},
     jobs = {{kind = 'geas_pop', label = 'Geas Fete key items', toggle = 'geas_trade'},
             radialens}},
    {name = 'Dremi', zones = {"Escha - Ru'Aun"},
     jobs = {{kind = 'geas_pop', label = 'Geas Fete key items', toggle = 'geas_trade'}, radialens}},
    {name = 'Shiftrix', zones = {'Reisenjima'},
     jobs = {{kind = 'geas_pop', label = 'Geas Fete key items', toggle = 'geas_trade'}, radialens}},

    -- Rytaal (Aht Urhgan Whitegate) hands out the Imperial Army I.D. tag for Assaults. He keeps up to four and
    -- restocks them on a timer the player calls negligible in today's game, so the timer is not tracked: the tag
    -- is fetched whenever none is held, and an empty-handed visit just waits the normal retry. Recorded 2026-12-11
    -- (recordings/2026-12-11-whitegate-imperial-army-id-tag.log, NPC id 16982171, index 155): poke, menu 268,
    -- option 1 (not automated), then key item 787 in the next key item update. A poke a few seconds before that
    -- got only a line of dialogue (0x036, message 6200) and no menu; if that happens, the visit times out after
    -- 15 seconds and is tried again at the next approach.
    {name = 'Rytaal', zones = {'Aht Urhgan Whitegate'},
     jobs = {{kind = 'ki', name = 'Imperial Army I.D. tag', toggle = 'assault', menu_id = 268, steps = {{option = 1}}}}},

    -- Sorrowful Sage (Aht Urhgan Whitegate) exchanges an Imperial Army I.D. tag (from Rytaal, above) for the Nyzul
    -- Isle Assault orders. Recorded 2026-12-11 (recordings/2026-12-11-whitegate-nyzul-isle-orders.log and
    -- ...-neo-nyzul-isle-orders.log; NPC id 16982179, index 163): poke, menu 278, then option 817 for Nyzul Isle or
    -- 833 for Neo Nyzul Isle (the menu's "Nyzul Isle" and "Nyzul Island Uncharted", in that order, says the player),
    -- not automated. The tag went and key item 878 came in the next key item update. Both modes give that same key
    -- item, so the addon cannot tell which mode held orders are for: it asks only when none are held and a tag is
    -- (`requires`), and only one of the two switches can be on. Both start off. (The Neo log shows the choice
    -- twice, byte for byte with the same sequence number: one packet logged twice, so it is sent once.)
    {name = 'Sorrowful Sage', zones = {'Aht Urhgan Whitegate'},
     jobs = {{kind = 'ki', name = 'Nyzul Isle Assault orders', label = 'Nyzul Isle orders', toggle = 'nyzul',
              requires = 'Imperial Army I.D. tag', menu_id = 278, steps = {{option = 817}}},
             {kind = 'ki', name = 'Nyzul Isle Assault orders', label = 'Neo Nyzul Isle orders', toggle = 'neo_nyzul',
              requires = 'Imperial Army I.D. tag', menu_id = 278, steps = {{option = 833}}}}},

    -- Phantom gem key items for the high-tier battlefields (merit points). The three NPCs sell the
    -- same stock; which gems to buy comes from the player's list (//ms gem add), and the menu slot
    -- for each gem comes from gem_data.lua. Recorded at Mimble-Pimble; Trisvain worked with the same menu
    -- choices in game (2026-12-11, phantom gem of rage); Raving Opossum is still assumed to.
    {name = 'Trisvain',       zones = {"Northern San d'Oria"}, jobs = {{kind = 'gems', toggle = 'gems'}}},
    {name = 'Raving Opossum', zones = {'Port Bastok'},         jobs = {{kind = 'gems', toggle = 'gems'}},
     assumed = 'assumed to use the same menu choices as Mimble-Pimble'},
    {name = 'Mimble-Pimble',  zones = {'Port Windurst'},       jobs = {{kind = 'gems', toggle = 'gems'}}},

    -- Trades a Yggrete rock for the matching yantric planchette. Which colors to keep stocked comes
    -- from the player's list (//ms delve add <color>); see delve_data.lua for the recorded trades.
    {name = 'Anomaly Expert', zones = {'Eastern Adoulin'}, jobs = {{kind = 'delve', toggle = 'delve'}}},

    -- The Odyssean Passage (Leafallia, H-8) turns a Befouled Water into the key item that lets a party leader enter
    -- Vagary. Recorded 2026-12-17 (NPC id 17928265, index 73): one Befouled Water traded, no menu and no event, and the
    -- prototype sigil pearl (key item 2641) in the key item update of the same second. Not recorded: a trade while a pearl
    -- is held, and the passage's other turn-ins (fabricated pearls and wards), which the addon leaves alone.
    {name = 'Odyssean Passage', zones = {'Leafallia'},
     jobs = {{kind = 'trade_now', item = 'Befouled Water', gives = 'prototype sigil pearl', label = 'the Vagary pearl',
              toggle = 'vagary_pearl'}}},

    -- The "???" NPCs in the Limbus zones are clicked when you walk past (settings.click, //ms click).
    -- Each gives its Code item once a real-life week (only one can be held), so the click is skipped while
    -- the item is held or for a week after receiving it. Only the click itself was recorded (Apollyon index
    -- 649, Temenos index 501); a menu in reply is just closed and anything else is left to the game.
    {name = '???', names = {'???'}, zones = {'Apollyon'}, click = true, toggle = 'limbus', range = 6, item = 'Apollyon Code', jobs = {}},
    {name = '???', names = {'???'}, zones = {'Temenos'},  click = true, toggle = 'limbus', range = 6, item = 'Temenos Code', jobs = {}},

    -- Shami (Port Jeuno, H-8) stores seals and crests and sells orbs for them. Deposits are one trade
    -- answered by menu 321, closed with option 0; orbs come from the player's list (//ms orb add).
    -- See orb_data.lua for the recording.
    {name = 'Shami', zones = {'Port Jeuno'},
     jobs = {{kind = 'seal_deposit', toggle = 'deposit', steps = {{option = 0}}}, {kind = 'orbs', toggle = 'orbs'}}},

    -- Greyson (Lower Jeuno, G-11): Silver A.M.A.N. Vouchers and the Mars and Venus Orbs. Recorded 2026-12-15; what was
    -- seen, and what was not, is at the top of jobs/greyson.lua.
    {name = 'Greyson', zones = {'Lower Jeuno'},
     jobs = {{kind = 'voucher_store', label = 'Silver Vouchers', toggle = 'vouchers', menu_id = 20085, steps = {{option = 0}}},
             {kind = 'spent_orb', label = 'spent orb', names = {'Mars Orb', 'Venus Orb'}, toggle = 'spent_orbs', steps = {{option = 0}}},
             {kind = 'voucher_buy', label = 'a Silver Voucher', toggle = 'voucher_buy', menu_id = 20084, steps = {{option = 3}}},
             {kind = 'voucher_orb', item = 'Venus Orb', cost = 10, toggle = 'venus_orb',
              menu_id = 20084, steps = {{option = 2}}}}},
}
