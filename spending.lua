-- What each switch can cost the player. Every switch listed here is OFF until the player turns it on, so nothing is
-- ever spent, traded or handed over by walking past an NPC on a fresh install. A new job that costs anything must be
-- added here (tools/preflight.py checks that the names are real switches).
--
-- Silver Voucher price: Greyson's menu, recorded 2026-12-15.
-- Costs: segments, merits, seals and gil from the recordings and data tables; bayld from BG Wiki (Dimmian,
-- Macabre simulacrum), read 2026-12-15. `listed` = it also needs a list the player fills in, which starts empty,
-- so the switch itself can start on: nothing is bought until something is picked. `short` = the cost as the window
-- shows it, where a row has room for about 60 characters.
return {
    moglophone2 = {cost = '3,000 Odyssey segments each, up to 3', short = '3,000 segments each'},
    wildskeeper = {cost = '7,500 to 30,000 bayld per item, up to 6', short = 'up to 30,000 bayld each'},
    sinister    = {cost = '5,000 bayld', short = '5,000 bayld'},
    delve       = {cost = 'a Yggrete rock per planchette'},
    deposit     = {cost = 'stores every seal and crest you carry', short = 'all you carry'},
    vouchers    = {cost = 'stores every Silver Voucher you carry with Greyson', short = 'all you carry'},
    voucher_buy = {cost = '100,000 gil each, up to 5 a month', short = '500,000 gil'},
    spent_orbs  = {cost = 'your spent Mars or Venus Orb, for a random item', short = 'gives a random item'},
    venus_orb   = {cost = '10 stored Silver Vouchers each time', short = '10 stored vouchers'},
    geas_trade  = {cost = 'the items for each Geas Fete monster you picked', short = 'takes the items'},
    radialens   = {cost = '10,000 silt each time you have none (it lasts an hour, or until you zone)', short = '10,000 silt each time'},
    abyssea_pop = {cost = 'the pop items of each Abyssea monster you picked; the monster appears at once', short = 'takes the items'},
    vagary_pearl = {cost = 'a Befouled Water, when you hold no prototype sigil pearl', short = 'takes a Befouled Water'},
    other_bags  = {cost = 'nothing by itself: moves items from your satchel, sack and case for the Geas Fete and Abyssea trades you switched on', short = 'satchel, sack, case'},
    nyzul       = {cost = 'your Imperial Army I.D. tag', short = 'takes an I.D. tag'},
    neo_nyzul   = {cost = 'your Imperial Army I.D. tag', short = 'takes an I.D. tag'},
    curio       = {cost = 'gil, for the items on your list'},
    gems        = {cost = 'merit points, for the gems you pick', listed = true},
    orbs        = {cost = 'stored seals, for the orbs you pick', listed = true},
}
