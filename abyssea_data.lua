-- The Abyssea monsters that are popped by trading items to a ??? (103), one of each item, all in one trade.
-- items = item ids; at = map square; gives = the key item it can give, where SirPopAlot names one;
-- x = the ???'s x position rounded down, from SirPopAlot: every ??? has the same name, so this tells them apart. NOT verified.
-- Pops that use key items are left out on purpose: the player wants those to stay a click by hand.
--
-- Sources, read 2026-12-17: BG Wiki's zone pages (FFXIclopedia for Uleguerand and the Misareaux squares), and SirPopAlot
-- (230140c). The items agree for all 102 pops SirPopAlot has; it lacks Toppling Tuber. Karkatakam, Nonno and
-- Nehebkau (Misareaux) are named by the player (2026-12-17; Nehebkau "I believe"): the wikis read gave only the kind. EmpyPopTracker puts Sirrush at I-11, FFXIclopedia at J-11.
-- Popped in the game by the addon (2026-12-17): Avalerion (??? at x=41.5) and Karkatakam (x=201.3). None of the others yet.
return {
    {id = 15, zone = 'Abyssea - Konschtat', nms = {
        {name = 'Alkonost', at = 'H-6', items = {2912}, x = 54, gives = 1464},   -- Gt. Bugard Tusk
        {name = 'Arimaspi', at = 'K-6', items = {2913}, x = 438, gives = 1466},   -- Clouded Lens
        {name = 'Ashtaerh the Gallvexed', at = 'J-11', items = {2914}, x = 360},   -- Murmuring Glob
        {name = 'Bloodguzzler', at = 'G-5', items = {2903}, x = -156},   -- Eft Blood
        {name = 'Bombadeel', at = 'F-9', items = {2909}, x = -359},   -- Snakeskin Moss
        {name = 'Clingy Clare', at = 'J-8', items = {2907}, x = 150},   -- Tiny Morbol Vine
        {name = 'Fear Gorta', at = 'L-5/6', items = {2905}, x = 630},   -- Moonglow Cloth
        {name = 'Hexenpilz', at = 'G-8', items = {2908}, x = -183},   -- Oblivispore
        {name = 'Keratyrannos', at = 'G-6', items = {2910}, x = -135, gives = 1465},   -- Arm. Dragonhorn
        {name = 'Lentor', at = 'F-6', items = {2904}, x = -249},   -- G. Slug Eyestalk
        {name = 'Sarcophilus', at = 'G-9', items = {2911}, x = -236},   -- Ripped Eft Skin
        {name = 'Siranpa-kamuy', at = 'J-8', items = {2906}, x = 370},   -- Rotting Eyeball
    }},
    {id = 132, zone = 'Abyssea - La Theine', nms = {
        {name = 'Adamastor', at = 'C-4', items = {2894}, x = -717, gives = 1482},   -- Trophy Shield
        {name = 'Baba Yaga', at = 'H-7', items = {2898}, x = -74, gives = 1486},   -- Piceous Scale
        {name = 'Dozing Dorian', at = 'L-6', items = {2891}, x = 696},   -- Dried Chigoe
        {name = 'Grandgousier', at = 'F-10', items = {2896}, x = -399, gives = 1484},   -- Massive Armband
        {name = 'Lugarhoo', at = 'H-11', items = {2902}, x = -87},   -- Filthy Gnole Claw
        {name = 'La Theine Liege', at = 'I-7', items = {2897}, x = 81, gives = 1485},   -- Tr. Insect Wing
        {name = 'Megantereon', at = 'C-7', items = {2893}, x = -765, gives = 1479},   -- G. Blk. Tiger Fang
        {name = 'Nguruvilu', at = 'I-12', items = {2899}, x = 309},   -- Winter Puk Egg
        {name = 'Pantagruel', at = 'F-7', items = {2895}, x = -358, gives = 1483},   -- Oversized Sock
        {name = 'Poroggo Dom Juan', at = 'J-11', items = {2900}, x = 405},   -- Bug-eaten Hat
        {name = 'Toppling Tuber', at = 'F-7', items = {2901}},   -- Giant Agaricus
        {name = 'Trudging Thomas', at = 'J-8', items = {2892}, x = 279, gives = 1478},   -- R. Mutton Chop
    }},
    {id = 45, zone = 'Abyssea - Tahrongi', nms = {
        {name = 'Abas', at = 'K-10', items = {2922}, x = 403},   -- Eft Egg
        {name = 'Alectryon', at = 'H-8', items = {2923, 2949}, x = -41, gives = 1472},   -- Ctrice. Tailmeat + Quiv. Eft Egg
        {name = 'Cannered Noz', at = 'F-6', items = {2918}, x = -355},   -- Baleful Skull
        {name = 'Gancanagh', at = 'H-8', items = {2920}, x = 71},   -- Alkaline Humus
        {name = 'Halimede', at = 'G-12', items = {2915}, x = -235},   -- H.Q. Cli. Wing
        {name = 'Hedetet', at = 'F-7', items = {2921, 2948}, x = -281, gives = 1470},   -- V. Scorp. Stinger + Acidic Humus
        {name = 'Lachrymater', at = 'G-10', items = {2926}, x = -219},   -- Moaning Vestige
        {name = 'Muscaliet', at = 'J-6', items = {2925, 2950}, x = 247, gives = 1474},   -- Resilient Mane + Smooth Whisker
        {name = 'Ophanim', at = 'G-9', items = {2917, 2945, 2946}, x = -196, gives = 1468},   -- Bl. Hecteye + Shriveled Wing + Tarnished Pincer
        {name = 'Tefenet', at = 'G-6', items = {2924}, x = -129},   -- Shk. Whisker
        {name = 'Treble Noctules', at = 'I-9', items = {2919, 2947}, x = 184, gives = 1469},   -- Bloody Fang + Exorcised Skull
        {name = 'Vetehinen', at = 'H-10', items = {2916}, x = 74},   -- H.Q. Lim. Pincer
    }},
    {id = 215, zone = 'Abyssea - Attohwa', nms = {
        {name = 'Berstuk', at = 'G-9', items = {3080}, x = -281},   -- Ext. Eyestalk
        {name = 'Blazing Eruca', at = 'J-10', items = {3073}, x = 233, gives = 1489},   -- Eruca Egg
        {name = 'Drekavac', at = 'G-7', items = {3077}, x = -159, gives = 1495},   -- Wailing Rags
        {name = 'Gaizkin', at = 'H-8/9', items = {3075}, x = -133, gives = 1493},   -- Undying Ooze
        {name = 'Granite Borer', at = 'K-10', items = {3072}, x = 401, gives = 1488},   -- Withered Cocoon
        {name = 'Kampe', at = 'F-10', items = {3079}, x = -402},   -- Gory Pincer
        {name = 'Kharon', at = 'F-7', items = {3076}, x = 403, gives = 1494},   -- Bone Chips
        {name = 'Maahes', at = 'J-9', items = {3081}, x = 214},   -- Coeurl Round
        {name = 'Mielikki', at = 'K-8', items = {3084}, x = 481},   -- Great Root
        {name = 'Nightshade', at = 'K-8', items = {3082}, x = 410},   -- Withered Bud
        {name = 'Pallid Percy', at = 'J-7', items = {3074}, x = 281, gives = 1491},   -- Blanched Silver
        {name = 'Svarbhanu', at = 'E-9', items = {3078}, x = -546, gives = 1497},   -- Cracked Drgscale.
        {name = 'Wherwetrice', at = 'I-8', items = {3083}, x = 198},   -- Mngl. Ck. Skin
    }},
    {id = 216, zone = 'Abyssea - Misareaux', nms = {
        {name = 'Avalerion', at = 'G-8', items = {3092}, x = 41},   -- Mocking Beak
        {name = 'Cep-Kamuy', at = 'F-4', items = {3089}, x = -162, gives = 1504},   -- Orbn. Cheekmeat
        {name = 'Funereal Apkallu', at = 'H-7', items = {3087}, x = 180, gives = 1501},   -- Apkallu Down
        {name = 'Ironclad Observer', at = 'F-8', items = {3090}, x = -199, gives = 1506},   -- Spheroid Plate
        {name = 'Karkatakam', at = 'I-5', items = {3093, 3094}, x = 201},   -- H.Q. Crab Meat + H.Q. Rock Salt
        {name = 'Manohra', at = 'H-9', items = {3088}, x = 120, gives = 1502},   -- Avian Remex
        {name = 'Minax Bugard', at = 'K-10', items = {3085}, x = 521, gives = 1498},   -- Bewitching Tusk
        {name = 'Nehebkau', at = 'I-11', items = {3091}, x = 321},   -- Hd. Raptor Skin
        {name = 'Nonno', at = 'L-11', items = {3095}, x = 718},   -- Worm-Eaten Bud
        {name = 'Npfundlwa', at = 'J-8', items = {3097}, x = 411},   -- Blk. Rabbit Tail
        {name = 'Sirrush', at = 'J-11', items = {3086}, x = 346, gives = 1499},   -- Molt Scraps
        {name = 'Tuskertrap', at = 'G-4', items = {3096}, x = -123},   -- Spotted Flyfrond
    }},
    {id = 217, zone = 'Abyssea - Vunkerl', nms = {
        {name = 'Armillaria', at = 'F-7', items = {3107}, x = -397},   -- Shockshroom
        {name = 'Chhir Batti', at = 'F-6', items = {3106}, x = -396},   -- Djinn Ashes
        {name = 'Dvalinn', at = 'D-11', items = {3101}, x = -640},   -- Dented Skull
        {name = 'Gnawtooth Gary', at = 'F-12', items = {3109}, x = -345},   -- H.Q. Rabbit Hide
        {name = 'Iku-Turso', at = 'J-7', items = {3100}, x = 242, gives = 1511},   -- Moonbeam Clam
        {name = 'Kadraeth the Hatespawn', at = 'E-10', items = {3102}, x = -476},   -- Stiff. Tentacle
        {name = 'Khalkotaur', at = 'H-10', items = {3098}, x = -116, gives = 1508},   -- Gnr. Taurus Horn
        {name = 'Pascerpot', at = 'G-12', items = {3108}, x = -215},   -- Crwl. Floatstone
        {name = 'Quasimodo', at = 'F/G-11', items = {3099}, x = -279, gives = 1509},   -- Gargouille Stone
        {name = 'Rakshas', at = 'G-8', items = {3103}, x = -204},   -- Black Whisker
        {name = 'Seps', at = 'G-13', items = {3104}, x = -240},   -- Opaque Wing
        {name = 'Xan', at = 'E-7', items = {3105}, x = 120},   -- Fortune Wing
    }},
    {id = 218, zone = 'Abyssea - Altepa', nms = {
        {name = 'Amarok', at = 'E-6', items = {3238, 3232, 3231}, x = -559, gives = 1520},   -- H.Q. Dhalmel Hide + Tiger King Hide + Sharabha Hide
        {name = 'Bugul Noz', at = 'E-10', items = {3243}, x = -609},   -- Sabulous Clay
        {name = 'Chickcharney', at = 'I-9', items = {3240}, x = 36},   -- H.Q. Cktrice. Skin
        {name = 'Emperador de Altepa', at = 'F-11', items = {3234, 3244}, x = -492},   -- Oasis Water + Giant Mistletoe
        {name = 'Ironclad Smiter', at = 'D-12', items = {3230, 3236}, x = -745, gives = 1518},   -- Tablilla Mercury + Smoldering Arm
        {name = 'Sharabha', at = 'G-5', items = {3237}, x = -315},   -- Sand-caked Fang
        {name = 'Shaula', at = 'H-5', items = {3242, 3233}, x = -72},   -- H.Q. Scorpn. Claw + Vadleany Fluid
        {name = 'Tablilla', at = 'C-11', items = {3235}, x = -878},   -- Sandy Shard
        {name = 'Vadleany', at = 'H-6', items = {3241}, x = -57},   -- Ladybird Leaf
        {name = 'Waugyl', at = 'F-9', items = {3239}, x = -409},   -- Puppet's Blood
    }},
    {id = 253, zone = 'Abyssea - Uleguerand', nms = {
        {name = 'Anemic Aloysius', at = 'J-7', items = {3255}, x = 457},   -- Whiteworm Clay
        {name = 'Audumbla', at = 'J-10', items = {3258}, x = 336},   -- H.Q. Buffalo Horn
        {name = 'Blanga', at = 'D-9', items = {3248, 3257}, x = -616},   -- Rimed Wing + Benumbed Eye
        {name = 'Chillwing Hwitti', at = 'E-9', items = {3256}, x = -481},   -- Imp Sentry's Horn
        {name = 'Dhorme Khimaira', at = 'G-7', items = {3253, 3247, 3246}, x = -282, gives = 1525},   -- H.Q. Marid Hide + Sisyphus Fragment + Snow God Core
        {name = 'Ironclad Triturator', at = 'H-8', items = {3245, 3251}, x = -16, gives = 1523},   -- Bevel Gear + Gear Fluid
        {name = 'Koghatu', at = 'G-8', items = {3250}, x = -116},   -- Helical Gear
        {name = 'Upas-Kamuy', at = 'G-5', items = {3252}, x = -214},   -- Gelid Arm
        {name = 'Veri Selen', at = 'H-5', items = {3254}, x = 0},   -- Ice Wyvern Scale
        {name = 'Yaguarogui', at = 'K-11', items = {3259, 3249}, x = 427},   -- H.Q. B. Tiger Hide + Audumbla Hide
    }},
    {id = 254, zone = 'Abyssea - Grauberg', nms = {
        {name = 'Bomblix Flamefinger', at = 'J/K-11', items = {3274, 3264}, x = 556},   -- Goblin Oil + Goblin Gunpowder
        {name = 'Burstrox Powderpate', at = 'I/J-12', items = {3273}, x = 397},   -- Goblin Rope
        {name = 'Ika-Roa', at = 'H-10', items = {3270}, x = 158},   -- H.Q. Pugil Scale
        {name = 'Ironclad Sunderer', at = 'J-6', items = {3260, 3266}, x = 502, gives = 1528},   -- Teekess. Fragment + Darkflame Arm
        {name = 'Lorelei', at = 'F-6', items = {3271}, x = -193},   -- Fay Teardrop
        {name = 'Minaruja', at = 'I-10', items = {3267}, x = 340},   -- Pursuer's Wing
        {name = 'Ningishzida', at = 'I/J-7', items = {3262, 3261, 3268}, x = 379},   -- Jaculus Wing + Minaruja Skull + H.Q. Wivre Hide
        {name = 'Teekesselchen', at = 'I-5', items = {3265}, x = 320},   -- Bubbling Oil
        {name = 'Teugghia', at = 'G-5', items = {3263, 3272}, x = -69},   -- Naiad's Lock + Unseelie Eye
        {name = 'Xibalba', at = 'D-8', items = {3269}, x = -488},   -- Decaying Molar
    }},
}
