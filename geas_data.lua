-- The Geas Fete monsters that are popped with a key item traded for (84), with what each NPC takes for it.
-- `ki` = the key item's id (the game's resources, category Geas Fete); items = {{item id, how many}, ...}, all of them in
-- one trade. Tier I: any ONE entry of the zone's `shared` list, and the NPC then asks which monster.
--
-- Sources of the recipes, read 2026-12-15: BG Wiki (Vorseals page, the NPCs' tables) for
-- everything; and the addons SirPopAlot, Trader, QuickTrade and Steward, compared recipe by recipe. They agree except:
--   * Zi'Tah Tier II: SirPopAlot trades 1 item; BG Wiki, Trader and Steward say 5. 5 is used.
--   * Schah: SirPopAlot lists Bztavian Stinger and "Leafslit" (not an item name in the game); BG Wiki and Trader say
--     Leisure Table and Trump Card Case, used here.
--   * Fish Mithkabob: Trader trades 2; BG Wiki, SirPopAlot and Steward say 6, used here.
--   * Reisenjima Tier I: Steward also takes a Venom Knife; nobody else lists it, so it is left out.
--
-- Recorded with Affi on 2026-12-16 (the player's record.log):
--   * asks = the NPC answers the trade with menu 9702 and the player chooses. Option 256 gave Wepwawet's tooth (2895), the
--     first of the twelve, and option 3072 Vyala's prey (2906), the last: (key item id - 2894) * 256. `choose` = that
--     2894; the ten between follow the same order but are not recorded, so the key item is checked after each trade.
--   * Zi'Tah Tier II asks with its own menus, three monsters each: 9703 for Ayapec's Shell (option 256 = Ionos) and 9704
--     for Ethereal Incense (256 = Sensual Sandy, 768 = Umdhlebi). `choice` * 256 = the option. Brittlis (2, between the
--     two recorded) and Nosoi and Kamohoalii (2 and 3) follow the same order but are not recorded.
--   * Dremi (2026-12-16), menu 9702 again: options 256, 3072, 1536 and 2560 gave Bia (2927), Sava Savanovic (2938), Khun
--     (2932) and Asida (2936), so (key item id - 2926) * 256. Menu parameter 3 is a bit mask of the Tier I key items held,
--     in the same order: bit 4 was set from the start with Met's ring (2931) held. Each trade took 2 Steel Ingot.
--   * Shiftrix (2026-12-16), menu 9702: options 256, 3072 and 2048 gave Crom Dubh (2991), Oryx (3002) and Selkit (2998), so
--     (key item id - 2990) * 256. Parameter 3 had bits 5 and 10 set from the start, with Belphegor's crown (2996) and
--     Zduhac's talon (3001) held. Each trade took 2 of a stack: that fits Ancient Lumber.
--   * The Radialens left the key items between Ru'Aun and Reisenjima (bought 14:31, gone 14:37): zoning ends it.
--   * A tier that asks and has neither `choose` nor `choice` would be one not recorded: the addon does not trade for it.
--   * Without `asks` the key item comes at once, with no menu: seen for Pazuzu and Shockmaw. The others are from the sources above.
--   * The first trade offered a stack of 12 of one shared item, and 6 were left: that fits 6 Fish Mithkabob.
-- Not here: Warder of Courage, popped with the ten nazars (key items), not with traded items.
return {
    {zone = "Escha - Zi'Tah", npc = 'Affi', at = 'F-10',
     shared = {{654, 2}, {717, 3}, {829, 2}, {1629, 2}, {745, 2}, {13091, 1}, {16564, 1}, {16581, 1}, {4398, 6}},   -- 2 Darksteel Ingot, 3 Mahogany Lbr., 2 Silk Cloth, 2 Buffalo Leather, 2 Gold Ingot, 1 Carapace Gorget, 1 Flame Blade, 1 Holy Sword, 6 Fish Mithkabob
     tiers = {
        {name = 'Tier I', shared = true, asks = true, choose = 2894, nms = {
            {ki = 2895, name = 'Wepwawet'},
            {ki = 2896, name = 'Lustful Lydia'},
            {ki = 2897, name = 'Aglaophotis'},
            {ki = 2898, name = 'Tangata Manu'},
            {ki = 2899, name = 'Vidala'},
            {ki = 2900, name = 'Gestalt'},
            {ki = 2901, name = 'Angrboda'},
            {ki = 2902, name = 'Cunnast'},
            {ki = 2903, name = 'Revetaur'},
            {ki = 2904, name = 'Ferrodon'},
            {ki = 2905, name = 'Gulltop'},
            {ki = 2906, name = 'Vyala'},
        }},
        {name = 'Tier II', asks = true, nms = {
            {ki = 2911, name = 'Ionos', menu = 9703, choice = 1, items = {{9057, 5}}},   -- 5 Ayapec's Shell
            {ki = 2912, name = 'Sensual Sandy', menu = 9704, choice = 1, items = {{9060, 5}}},   -- 5 Ethereal Incense
            {ki = 2913, name = 'Nosoi', menu = 9703, choice = 2, items = {{9057, 5}}},   -- 5 Ayapec's Shell
            {ki = 2914, name = 'Brittlis', menu = 9704, choice = 2, items = {{9060, 5}}},   -- 5 Ethereal Incense
            {ki = 2915, name = 'Kamohoalii', menu = 9703, choice = 3, items = {{9057, 5}}},   -- 5 Ayapec's Shell
            {ki = 2916, name = 'Umdhlebi', menu = 9704, choice = 3, items = {{9060, 5}}},   -- 5 Ethereal Incense
        }},
        {name = 'Tier III', nms = {
            {ki = 2917, name = 'Fleetstalker', items = {{4061, 5}}},   -- 5 Riftborn Boulder
            {ki = 2918, name = 'Shockmaw', items = {{4060, 5}}},   -- 5 Beitetsu
            {ki = 2919, name = 'Urmahlullu', items = {{4059, 5}}},   -- 5 Pluton
        }},
        {name = 'HELM', nms = {
            {ki = 2907, name = 'Blazewing', items = {{9077, 1}, {9076, 1}}},   -- 1 Duskcrawler, 1 Gravewood Log
            {ki = 2908, name = 'Alpluachra, Bucca & Puca', items = {{9078, 1}, {9076, 1}}},   -- 1 Ashweed, 1 Gravewood Log
            {ki = 2909, name = 'Pazuzu', items = {{9078, 1}, {9077, 1}}},   -- 1 Ashweed, 1 Duskcrawler
            {ki = 2910, name = 'Wrathare', items = {{9078, 1}, {9077, 1}, {9076, 1}}},   -- 1 Ashweed, 1 Duskcrawler, 1 Gravewood Log
        }},
    }},
    {zone = "Escha - Ru'Aun", npc = 'Dremi', at = 'H-11',
     shared = {{652, 2}, {719, 2}, {2288, 2}, {2124, 2}, {746, 2}, {931, 2}, {13981, 1}, {4563, 1}, {4479, 1}},   -- 2 Steel Ingot, 2 Ebony Lumber, 2 Karakul Cloth, 2 Catobl. Leather, 2 Platinum Ingot, 2 Cermet Chunk, 1 Turtle Bangles, 1 Pamama Tart, 1 Bhefhel Marlin
     tiers = {
        {name = 'Tier I', shared = true, asks = true, choose = 2926, nms = {
            {ki = 2927, name = 'Bia'},
            {ki = 2928, name = 'Ruea'},
            {ki = 2929, name = 'Ma'},
            {ki = 2930, name = 'Khon'},
            {ki = 2931, name = 'Met'},
            {ki = 2932, name = 'Khun'},
            {ki = 2933, name = 'Wasserspeier'},
            {ki = 2934, name = 'Emputa'},
            {ki = 2935, name = 'Peirithoos'},
            {ki = 2936, name = 'Asida'},
            {ki = 2937, name = 'Tenodera'},
            {ki = 2938, name = 'Sava Savanovic'},
        }},
        {name = 'Tier II', nms = {
            {ki = 2939, name = 'Palila', items = {{9103, 5}}},   -- 5 Vidmapire's Claw
            {ki = 2940, name = 'Hanbi', items = {{9059, 5}}},   -- 5 Azrael's Eye
            {ki = 2941, name = 'Yilan', items = {{9104, 5}}},   -- 5 Centurio's Armor
            {ki = 2942, name = 'Amymone', items = {{9097, 5}}},   -- 5 Mhuufya's Beak
            {ki = 2943, name = 'Naphula', items = {{9051, 5}}},   -- 5 Camahueto's Fur
            {ki = 2944, name = 'Kammavaca', items = {{9031, 5}}},   -- 5 Vedrfolnir's Wing
        }},
        {name = 'Tier III', nms = {
            {ki = 2945, name = 'Pakecet', items = {{4013, 1}}},   -- 1 Waktza Crest
            {ki = 2946, name = 'Duke Vepar', items = {{4015, 1}}},   -- 1 Yggdreant Root
            {ki = 2947, name = "Vir'ava", items = {{8754, 1}}},   -- 1 Cehuetzi Pelt
        }},
        {name = 'Heavenly beasts', nms = {
            {ki = 2948, name = 'Byakko', items = {{3278, 3}}},   -- 3 Byakko Scrap
            {ki = 2949, name = 'Genbu', items = {{3275, 3}}},   -- 3 Genbu Scrap
            {ki = 2950, name = 'Seiryu', items = {{3277, 3}}},   -- 3 Seiryu Scrap
            {ki = 2951, name = 'Suzaku', items = {{3276, 3}}},   -- 3 Suzaku Scrap
            {ki = 2952, name = 'Kirin', items = {{3278, 5}, {3275, 5}, {3277, 5}, {3276, 5}}},   -- 5 Byakko Scrap, 5 Genbu Scrap, 5 Seiryu Scrap, 5 Suzaku Scrap
        }},
        {name = 'Ark Angels', nms = {
            {ki = 2953, name = 'Ark Angel HM', items = {{917, 1}, {1408, 1}, {9078, 1}, {9076, 1}}},   -- 1 Parchment, 1 Illuminink, 1 Ashweed, 1 Gravewood Log
            {ki = 2954, name = 'Ark Angel TT', items = {{917, 1}, {1408, 1}, {9076, 1}, {9077, 1}}},   -- 1 Parchment, 1 Illuminink, 1 Gravewood Log, 1 Duskcrawler
            {ki = 2955, name = 'Ark Angel MR', items = {{917, 1}, {1408, 1}, {9077, 1}, {9146, 1}}},   -- 1 Parchment, 1 Illuminink, 1 Duskcrawler, 1 Ashen Crayfish
            {ki = 2956, name = 'Ark Angel EV', items = {{917, 1}, {1408, 1}, {9078, 1}, {9146, 1}}},   -- 1 Parchment, 1 Illuminink, 1 Ashweed, 1 Ashen Crayfish
            {ki = 2957, name = 'Ark Angel GK', items = {{917, 1}, {1408, 1}, {9146, 1}, {9076, 1}}},   -- 1 Parchment, 1 Illuminink, 1 Ashen Crayfish, 1 Gravewood Log
        }},
    }},
    {zone = 'Reisenjima', npc = 'Shiftrix', at = 'F-12',
     shared = {{12302, 1}, {720, 2}, {13206, 1}, {862, 1}, {13983, 1}, {17601, 1}, {4418, 1}, {4471, 1}},   -- 1 Darksteel Buckler, 2 Ancient Lumber, 1 Gold Obi, 1 Behem. Leather, 1 Gold Bangles, 1 Demon's Knife, 1 Turtle Soup, 1 Bladefish
     tiers = {
        {name = 'Tier I', shared = true, asks = true, choose = 2990, nms = {
            {ki = 2991, name = 'Crom Dubh'},
            {ki = 2992, name = 'Golden Kist'},
            {ki = 2993, name = 'Mauve-wristed Gomberry'},
            {ki = 2994, name = 'Dazzling Dolores'},
            {ki = 2995, name = 'Taelmoth the Diremaw'},
            {ki = 2996, name = 'Belphegor'},
            {ki = 2997, name = 'Kabandha'},
            {ki = 2998, name = 'Selkit'},
            {ki = 2999, name = 'Sang Buaya'},
            {ki = 3000, name = 'Sabotender Royal'},
            {ki = 3001, name = 'Zduhac'},
            {ki = 3002, name = 'Oryx'},
        }},
        {name = 'Tier II', nms = {
            {ki = 3003, name = 'Strophadia', items = {{6286, 2}}},   -- 2 Ym. Gr. Coffer
            {ki = 3004, name = 'Gajasimha', items = {{6288, 2}}},   -- 2 Ig. Gr. Coffer
            {ki = 3005, name = 'Ironside', items = {{6290, 2}}},   -- 2 Du. Gr. Coffer
            {ki = 3006, name = 'Sarsaok', items = {{6292, 2}}},   -- 2 Tr. Gr. Coffer
            {ki = 3007, name = 'Old Shuck', items = {{6294, 2}}},   -- 2 Li. Gr. Coffer
            {ki = 3008, name = 'Bashmu', items = {{6296, 1}}},   -- 1 Gr. Gr. Coffer
        }},
        {name = 'Tier III', nms = {
            {ki = 3009, name = 'Maju', items = {{9151, 1}}},   -- 1 Sovereign's Hide
            {ki = 3010, name = 'Yakshi', items = {{9149, 1}}},   -- 1 Hidhaegg's Scale
            {ki = 3011, name = 'Neak', items = {{9150, 1}}},   -- 1 Tolba's Shell
        }},
        {name = 'HELM', nms = {
            {ki = 3012, name = 'Teles', items = {{9214, 3}, {9216, 3}, {1313, 1}, {5074, 1}}},   -- 3 Void Crystal, 3 Voidsnapper, 1 Siren's Hair, 1 Maiden's Virelai
            {ki = 3013, name = 'Zerde', items = {{9215, 3}, {9146, 3}, {2175, 10}, {5552, 1}}},   -- 3 Void Grass, 3 Ashen Crayfish, 10 Flan Meat, 1 Black Pudding
            {ki = 3014, name = 'Vinipata', items = {{9214, 3}, {9077, 3}, {880, 10}, {687, 1}}},   -- 3 Void Crystal, 3 Duskcrawler, 10 Bone Chip, 1 Scarletite Ingot
            {ki = 3015, name = 'Schah', items = {{9216, 3}, {9076, 3}, {419, 1}, {5870, 1}}},   -- 3 Voidsnapper, 3 Gravewood Log, 1 Leisure Table, 1 Trump Card Case
            {ki = 3016, name = 'Albumen', items = {{9078, 3}, {9215, 3}, {17894, 1}, {3990, 1}}},   -- 3 Ashweed, 3 Void Grass, 1 Vermihumus, 1 Coalition Humus
            {ki = 3017, name = 'Onychophora', items = {{9214, 3}, {9215, 3}, {3523, 10}, {1831, 1}}},   -- 3 Void Crystal, 3 Void Grass, 10 Titanite, 1 Worm Mulch
            {ki = 3018, name = 'Erinys', items = {{9216, 3}, {9078, 3}, {5265, 1}, {4816, 1}}},   -- 3 Voidsnapper, 3 Ashweed, 1 Mistmelt, 1 Tornado
        }},
    }},
}
