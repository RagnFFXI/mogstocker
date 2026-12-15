-- Records of Eminence objectives Mog Stocker keeps set while their reward key item is not held (one switch each in
-- the window, off by default). Setting an objective does not give the key item: the player still has to complete it.
--
-- Ids, names and rewards from Windower's own resources (res/roe_objectives.lua, res/key_items.lua), read 2026-12-11:
--   objective 3998 "Ambuscade Primer Vol. 1": repeatable; vanquish experience-yielding Mamool Ja outside Legion and
--     Abyssea; special reward Ambuscade Primer Volume One (key item 3052)
--   objective 3999 "Ambuscade Primer Vol. 2": repeatable; the same with birds; reward Ambuscade Primer Volume Two (3053)
--   "You may only have one of these items at any given time."
-- The monsters change with version updates, so what to defeat is read from the resources at run time (jobs/roe.lua).
-- (3758 and 3759 are the daily versions, not repeatable; not used here.) BG Wiki adds that a primer is lost only on
-- an Ambuscade victory, and that Ambuscade is unlocked by speaking with Gorpa-Masorpa in Mhaura (G-9).
return {
    {toggle = 'primer1', objective = 3998, label = 'Ambuscade Primer Vol. 1',
     reward = 'Ambuscade Primer Volume One'},
    {toggle = 'primer2', objective = 3999, label = 'Ambuscade Primer Vol. 2',
     reward = 'Ambuscade Primer Volume Two'},
}
