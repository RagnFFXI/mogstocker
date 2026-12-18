-- Scripted visits for tools/sim/run.lua. Each scenario sets up the world (zone, one NPC, bags, key items,
-- saved lists), scripts how the NPC replies, then lets the addon run. The replies are modelled on the
-- recordings described in the data files, but they are scripts: see the header of sim.lua.

local scenarios = {}
local function add(name, fn) scenarios[#scenarios + 1] = {name = name, run = fn} end

-- the NPC answers a poke or a trade with menu `menu` (parameters from `params`, a table or a function)
local function replies(sim, npc, o)
    sim.on_outgoing = function(id, f)
        if (id == 0x01A or id == 0x036) and f['Target'] == npc.id then
            if id == 0x036 and o.on_trade then o.on_trade(f) end
            if id == 0x01A and o.on_poke then o.on_poke(f) end
            local menu = (id == 0x036 and o.trade_menu) or o.menu
            if menu then
                coroutine.schedule(function()
                    local params = type(o.params) == 'function' and o.params() or o.params
                    sim.incoming(0x034, {['NPC'] = npc.id, ['Menu ID'] = menu, ['Zone'] = 77}, params)
                end, 0.5)
            end
        elseif id == 0x05B and o.on_choice then o.on_choice(f)
        elseif id == 0x083 and o.on_buy then o.on_buy(f) end
    end
end

local function lists(files) return files end

add('malobra_ki', function(sim)
    sim.world.zone = "Ra'Kaznar Inner Court"
    local npc = sim.add_mob({id = 17900001, index = 101, name = 'Malobra', dist = 3})
    replies(sim, npc, {menu = 500, on_choice = function(f)
        if f['Option Index'] == 2 and not f['Automated Message'] then sim.give_ki('Macabre simulacrum') end
    end})
    sim.start()
    sim.run(40)
end)

add('pilgrim_moogle_both', function(sim)
    sim.world.zone = 'Rabao'
    local npc = sim.add_mob({id = 17800151, index = 151, name = '???', dist = 3})
    replies(sim, npc, {menu = 2001, on_choice = function(f)
        if f['Option Index'] == 4 then sim.give_ki('Moglophone') end
        if f['Option Index'] == 268 then sim.give_ki_copy('Moglophone II') end
    end})
    sim.start()
    sim.run(120)
end)

add('moglophone_on_cooldown', function(sim)
    sim.world.zone = 'Rabao'
    for _ = 1, 3 do sim.give_ki_copy('Moglophone II') end
    local npc = sim.add_mob({id = 17800151, index = 151, name = '???', dist = 3})
    replies(sim, npc, {menu = 2001})
    sim.start()
    sim.run(40)
end)

add('pilgrim_moogle_wrong_menu', function(sim)
    sim.world.zone = 'Rabao'
    for _ = 1, 3 do sim.give_ki_copy('Moglophone II') end
    local npc = sim.add_mob({id = 17800151, index = 151, name = '???', dist = 3})
    replies(sim, npc, {menu = 9999})
    sim.start()
    sim.run(40)
end)

add('incantrix_canteen', function(sim)
    sim.world.zone = 'Reisenjima'
    local npc = sim.add_mob({id = 17700001, index = 201, name = 'Incantrix', dist = 3})
    replies(sim, npc, {menu = 600, params = {0, 0, 0, 0, 0, 0, 0, 7}, on_choice = function(f)
        if f['Option Index'] == 3 then sim.give_ki('Mystical canteen') end
    end})
    sim.start()
    sim.run(40)
    sim.command('timer')                                          -- shows what the NPC's menu reported
end)

-- Rytaal: the Assault I.D. tag, replies modelled on the 2026-12-11 recording (menu 268, option 1); fetched again
-- once it is used up and the player comes back
add('rytaal_assault_tag', function(sim)
    sim.world.zone = 'Aht Urhgan Whitegate'
    local npc = sim.add_mob({id = 16982171, index = 155, name = 'Rytaal', dist = 3})
    replies(sim, npc, {menu = 268, on_choice = function(f)
        if f['Option Index'] == 1 then sim.give_ki('Imperial Army I.D. tag') end
    end})
    sim.start()
    sim.run(20)                                                   -- one visit, then nothing: the tag is held
    sim.take_ki('Imperial Army I.D. tag')                         -- used for an Assault
    sim.move(npc, 50)
    sim.run(40)
    sim.move(npc, 3)
    sim.run(20)
end)

-- Sorrowful Sage: Nyzul Isle orders for an I.D. tag, replies modelled on the 2026-12-11 recordings (menu 278,
-- option 817 Nyzul Isle, 833 Neo Nyzul Isle; the tag goes, key item 878 comes). Both switches start off; only one
-- can be on; nothing is asked without a tag or while orders are held.
add('sorrowful_sage_nyzul', function(sim)
    sim.world.zone = 'Aht Urhgan Whitegate'
    local npc = sim.add_mob({id = 16982179, index = 163, name = 'Sorrowful Sage', dist = 3})
    sim.add_mob({id = 16982171, index = 155, name = 'Rytaal', dist = 20})     -- out of range
    local function has(name)
        for _, id in ipairs(sim.world.kis) do if sim.res.key_items[id].en == name then return true end end
    end
    replies(sim, npc, {menu = 278, on_choice = function(f)
        if (f['Option Index'] == 817 or f['Option Index'] == 833) and has('Imperial Army I.D. tag') then
            sim.take_ki('Imperial Army I.D. tag')
            sim.give_ki('Nyzul Isle Assault orders')
            sim.note('world: orders for %s', f['Option Index'] == 817 and 'Nyzul Isle' or 'Neo Nyzul Isle')
        end
    end})
    sim.give_ki('Imperial Army I.D. tag')
    sim.start()
    sim.run(5)                                                    -- both switches off: nothing
    sim.command('toggle nyzul on')
    sim.run(20)                                                   -- Nyzul Isle orders, the tag is taken
    sim.command('toggle neo_nyzul on')                            -- turns Nyzul Isle off
    sim.run(5)                                                    -- orders held: nothing
    sim.take_ki('Nyzul Isle Assault orders')                      -- used
    sim.move(npc, 50)
    sim.run(40)
    sim.move(npc, 3)
    sim.run(20)                                                   -- no tag yet: nothing
    sim.give_ki('Imperial Army I.D. tag')                         -- from Rytaal
    sim.run(5)                                                    -- Neo Nyzul Isle orders
    sim.command('toggle')
end)

-- Ambuscade primers (roe_data.lua): an objective is kept set while its primer is not held. Scripted server: it accepts
-- Vol. 1's objective (3998) and answers with an updated objective list, and silently refuses Vol. 2's (3999), as it
-- would before Ambuscade is unlocked: three tries a minute apart, one warning, then every 30 minutes.
add('ambuscade_primers', function(sim)
    sim.world.zone = 'Port Jeuno'
    local active = {4001}
    local function send_list()
        local f = {}
        for i, id in ipairs(active) do f['RoE Quest ID ' .. i] = id end
        sim.incoming(0x111, f)
    end
    sim.on_outgoing = function(id, f)
        if id == 0x10C and f['RoE Quest'] == 3998 then
            active[#active + 1] = 3998
            coroutine.schedule(send_list, 0.5)
        end
    end
    sim.files({['toggles.lua'] = 'return {primer1 = true}'})
    sim.start()
    sim.run(5)                                                    -- objective list not known yet: nothing
    send_list()
    sim.run(70)                                                   -- sets Vol. 1 once; it is accepted
    sim.command('toggle primer2 on')
    sim.run(250)                                                  -- Vol. 2: three tries, then one warning
    sim.run(1800)                                                 -- one quiet retry after 30 minutes
    active = {4001}                                               -- Vol. 1 completed: objective gone, primer held
    sim.give_ki('Ambuscade Primer Volume One')
    send_list()
    sim.run(70)                                                   -- primer held: Vol. 1 not set again
    sim.take_ki('Ambuscade Primer Volume One')                    -- lost on an Ambuscade victory
    sim.command('record')
    sim.run(70)                                                   -- recording pauses it: nothing
    sim.command('record off')
    sim.run(70)                                                   -- set again
    sim.command('toggle primer2 off')
    sim.command('toggle primer1 off')
end)

add('dimmian_ki_set', function(sim)
    sim.world.zone = 'Eastern Adoulin'
    for _, n in ipairs({'Brier-proof net', 'Compass of transference', 'Magma mitigation set',
                        'Resurrection retardant axe', 'Insulator tablet'}) do sim.give_ki(n) end
    local npc = sim.add_mob({id = 17600001, index = 301, name = 'Dimmian', dist = 3})
    replies(sim, npc, {menu = 700, on_choice = function(f)
        if f['Option Index'] == 14 then sim.give_ki('Anti-glaciation gear') end
    end})
    sim.start()
    sim.run(40)
end)

local function gem_npc(sim, name, merits, files)
    sim.world.zone = ({['Trisvain'] = "Northern San d'Oria", ['Raving Opossum'] = 'Port Bastok'})[name] or 'Port Windurst'
    sim.files(files or lists({['gems.lua'] = 'return {"Avatar phantom gem", "Feared One phantom gem", "Sim gem 16"}'}))
    local gem = dofile(sim.root .. '/gem_data.lua')
    local npc = sim.add_mob({id = 17500001, index = 401, name = name, dist = 3})
    replies(sim, npc, {menu = 800, params = function() return {0, 0, merits} end, on_choice = function(f)
        for _, g in pairs(gem.gems) do
            if g.oi == f['Option Index'] and merits >= g.cost then
                merits = merits - g.cost
                sim.give_ki(sim.res.key_items[g.ki].en, g.ki)
            end
        end
    end})
    sim.start()
    sim.run(60)
end
add('gems_buy', function(sim) gem_npc(sim, 'Mimble-Pimble', 25) end)
add('gems_no_merits_assumed_npc', function(sim) gem_npc(sim, 'Raving Opossum', 5) end)
add('gems_switched_off', function(sim)
    gem_npc(sim, 'Mimble-Pimble', 25, {['gems.lua'] = 'return {"Avatar phantom gem"}', ['toggles.lua'] = 'return {gems = false}'})
end)
add('gems_unrecorded', function(sim) gem_npc(sim, 'Mimble-Pimble', 25) end)   -- run with no gem key items

add('delve_trade', function(sim)
    sim.world.zone = 'Eastern Adoulin'
    local slots = {}
    slots[sim.put_item('Alizarin Yggrete rock', 3)] = 'Alizarin'
    slots[sim.put_item('Zaffre Yggrete rock', 3)] = 'Zaffre'
    local npc = sim.add_mob({id = 17600002, index = 302, name = 'Anomaly Expert', dist = 3})
    local last_ki = 0
    replies(sim, npc, {trade_menu = 6003, params = function() return {0, last_ki} end, on_trade = function(f)
        local color = slots[f['Item Index 1']]
        sim.take_slot(f['Item Index 1'], f['Item Count 1'])
        last_ki = sim.ki_id(color .. ' yantric planchette')
        sim.give_ki(color .. ' yantric planchette')
    end})
    sim.start()
    sim.run(60)
end)

add('shami_deposit_and_orbs', function(sim)
    sim.world.zone = 'Port Jeuno'
    sim.files({['orbs.lua'] = 'return {"Cloudy Orb", "Phobos Orb", "Themis Orb"}'})
    local orb = dofile(sim.root .. '/orb_data.lua')
    local bal = {10, 40, 15, 0, 0}
    local store_of = {}
    for i, name in ipairs(orb.stores) do store_of[sim.item_id(name)] = i end
    sim.put_item("Beastmen's Seal", 50)
    sim.put_item("Kindred's Crest", 20)
    local npc = sim.add_mob({id = 17400001, index = 501, name = 'Shami', dist = 3})
    replies(sim, npc, {menu = orb.menu_id, trade_menu = 321,
        params = function() return {bal[1] + bal[2] * 65536, bal[3] + bal[4] * 65536, bal[5]} end,
        on_trade = function(f)
            for i = 1, f['Number of Items'] do
                local slot = f['Item Index ' .. i]
                local s = sim.world.bags[0][slot]
                bal[store_of[s.id]] = bal[store_of[s.id]] + f['Item Count ' .. i]
                sim.take_slot(slot, f['Item Count ' .. i])
            end
            sim.note('world: Shami balances %s', table.concat(bal, ','))
        end,
        on_choice = function(f)
            for _, o in ipairs(orb.orbs) do
                if o.option == f['Option Index'] and bal[o.store] >= o.cost then
                    bal[o.store] = bal[o.store] - o.cost
                    sim.put_item(o.name, 1)
                    sim.note('world: %s handed over', o.name)
                end
            end
        end})
    sim.start()
    sim.run(90)
    sim.command('orb seals')                                      -- balances after the purchases
end)

-- ten single seals (two trades of up to 8), a balance exactly at the cost, one short, one that never arrives
add('shami_edges', function(sim)
    sim.world.zone = 'Port Jeuno'
    sim.files({['orbs.lua'] = 'return {"Cloudy Orb", "Atropos Orb", "Microcosmic Orb"}'})
    local orb = dofile(sim.root .. '/orb_data.lua')
    local bal = {10, 29, 0, 0, 50}
    local store_of = {}
    for i, name in ipairs(orb.stores) do store_of[sim.item_id(name)] = i end
    for _ = 1, 10 do sim.put_item("Beastmen's Seal", 1) end
    local npc = sim.add_mob({id = 17400001, index = 501, name = 'Shami', dist = 3})
    replies(sim, npc, {menu = orb.menu_id, trade_menu = 321,
        params = function() return {bal[1] + bal[2] * 65536, bal[3] + bal[4] * 65536, bal[5]} end,
        on_trade = function(f)
            for i = 1, f['Number of Items'] do
                local slot = f['Item Index ' .. i]
                local s = sim.world.bags[0][slot]
                bal[store_of[s.id]] = bal[store_of[s.id]] + f['Item Count ' .. i]
                sim.take_slot(slot, f['Item Count ' .. i])
            end
            sim.note('world: Shami balances %s', table.concat(bal, ','))
        end,
        on_choice = function(f)
            for _, o in ipairs(orb.orbs) do
                if o.option == f['Option Index'] and o.name ~= 'Microcosmic Orb' and bal[o.store] >= o.cost then
                    bal[o.store] = bal[o.store] - o.cost
                    sim.put_item(o.name, 1)
                    sim.note('world: %s handed over', o.name)
                end
            end
        end})
    sim.start()
    sim.run(90)
end)

-- an orb the stored balance cannot pay for, at the first visit (no balance known yet): Shami's menu shows the
-- balance, so the addon closes the menu and says why; afterwards the known balance keeps it from asking again
add('shami_orb_short', function(sim)
    sim.world.zone = 'Port Jeuno'
    sim.files({['orbs.lua'] = 'return {"Atropos Orb"}'})
    local orb = dofile(sim.root .. '/orb_data.lua')
    local npc = sim.add_mob({id = 17400001, index = 501, name = 'Shami', dist = 3})
    replies(sim, npc, {menu = orb.menu_id, params = {29 * 65536, 0, 0}})
    sim.start()
    sim.run(30)
    sim.command('orb seals')
end)

add('curio_shop_bags_full', function(sim)
    sim.world.zone = 'Port Bastok'
    sim.world.gil = 100000
    sim.files({['toggles.lua'] = 'return {curio = true}',
               ['stock.lua'] = 'return {["Sim item 4112"] = {stacks = 1}, ["No such item"] = {stacks = 1}}'})
    for _ = 1, 80 do sim.put_item('Sim item 4116', 12) end
    sim.add_mob({id = 17300001, index = 601, name = 'Curio Vendor Moogle', dist = 3})
    sim.start()
    sim.run(10)
    sim.command('status')                                         -- paused by the cancelled order
    sim.run(30)                                                   -- and stays paused: no new attempt
    sim.command('resume')
    sim.run(3)
end)

add('curio_shop', function(sim)
    sim.world.zone = 'Port Bastok'
    sim.world.gil = 100000
    local cat = dofile(sim.root .. '/curio_catalog.lua')
    -- three menu categories, whose names sort 1, 3, 2: the visit still goes category 1, 2, 3
    local opt2, opt3
    for id, c in pairs(cat) do
        if c.option == 2 and (not opt2 or id > opt2) then opt2 = id end
        if c.option == 3 and (not opt3 or id < opt3) then opt3 = id end
    end
    sim.files({['toggles.lua'] = 'return {curio = true}',
               ['stock.lua'] = ('return {["Sim item 4112"] = {enabled = true, stacks = 1}, ["Sim item %d"] = {stacks = 2},'
                   .. ' ["Sim item %d"] = {stacks = 1}}'):format(opt2, opt3)})
    local npc = sim.add_mob({id = 17300001, index = 601, name = 'Curio Vendor Moogle', dist = 3})
    local live = {}
    replies(sim, npc, {menu = 900,
        on_choice = function(f)
            local fields, i = {}, 0
            local ids = {}
            for id, c in pairs(cat) do if c.option == f['Option Index'] then ids[#ids + 1] = id end end
            table.sort(ids)
            for _, id in ipairs(ids) do
                i = i + 1
                fields['Item ' .. i], fields['Shop Slot ' .. i], fields['Price ' .. i] = id, cat[id].slot + 512, cat[id].price
                live[cat[id].slot] = id
            end
            coroutine.schedule(function() sim.incoming(0x03C, fields) end, 0.4)
        end,
        on_buy = function(f)
            local id = live[f['Shop Slot']]
            sim.world.gil = sim.world.gil - cat[id].price * f['Count']
            sim.put_item('Sim item ' .. id, f['Count'])
        end})
    sim.start()
    sim.run(60)
end)

add('limbus_click', function(sim)
    sim.world.zone = 'Apollyon'
    local npc = sim.add_mob({id = 17200649, index = 649, name = '???', dist = 3})
    replies(sim, npc, {on_poke = function() sim.put_item('Apollyon Code', 1) end})
    sim.start()
    sim.run(20)
end)

add('commands', function(sim)
    sim.world.zone = 'Port Jeuno'
    sim.files({['orbs.lua'] = 'return {"Cloudy Orb"}', ['gems.lua'] = 'return {"Avatar phantom gem"}'})
    sim.put_item("Beastmen's Seal", 5)
    sim.add_mob({id = 17400001, index = 501, name = 'Shami', dist = 30})
    sim.start()
    sim.run(2)
    for _, c in ipairs({'why', 'check', 'selftest', 'status', 'toggles', 'list', 'orb list', 'gem list', 'delve list'}) do
        sim.command(c)
    end
end)

-- Malobra again: a used key item is replaced at once when the player comes back to the NPC, but not while they
-- stay beside it (the retry wait applies then)
add('malobra_fresh_approach', function(sim)
    sim.world.zone = "Ra'Kaznar Inner Court"
    local npc = sim.add_mob({id = 17900001, index = 101, name = 'Malobra', dist = 3})
    replies(sim, npc, {menu = 500, on_choice = function(f)
        if f['Option Index'] == 2 and not f['Automated Message'] then sim.give_ki('Macabre simulacrum') end
    end})
    sim.start()
    sim.run(20)
    sim.take_ki('Macabre simulacrum')
    sim.run(60)                                                   -- still beside it: no new request
    sim.move(npc, 50)
    sim.run(40)
    sim.move(npc, 3)
    sim.run(20)                                                   -- back again: asks at once
end)

-- the player has a game menu open, then is typing in chat: no visit starts until both are closed; then Malobra opens
-- her menu but the key item never comes, which is reported
add('busy_in_menu_then_no_key_item', function(sim)
    sim.world.zone = "Ra'Kaznar Inner Court"
    local npc = sim.add_mob({id = 17900001, index = 101, name = 'Malobra', dist = 3})
    replies(sim, npc, {menu = 500})
    sim.world.menu_open = true
    sim.start()
    sim.run(10)                                                   -- menu open: nothing
    sim.world.menu_open, sim.world.chat_open = false, true
    sim.note('world: menu closed, chat line open')
    sim.run(10)                                                   -- typing: nothing
    sim.world.chat_open = false
    sim.note('world: chat closed')
    sim.run(20)                                                   -- the visit, and no key item
end)

-- a slow NPC: the Pilgrim Moogle's menu comes 6 s after the poke and the Moglophone II never arrives (out of
-- segments, say), so the visit runs past 15 s; it ends with "did not arrive", not a false "Timed out waiting"
add('slow_menu_long_visit', function(sim)
    sim.world.zone = 'Rabao'
    sim.give_ki('Moglophone')
    local npc = sim.add_mob({id = 17800151, index = 151, name = '???', dist = 3})
    local asked = false
    sim.on_outgoing = function(id, f)
        if id == 0x01A and f['Target'] == npc.id and not asked then   -- one conversation, however often it is asked
            asked = true
            coroutine.schedule(function()
                sim.incoming(0x034, {['NPC'] = npc.id, ['Menu ID'] = 2001, ['Zone'] = 77})
            end, 6)
        end
    end
    sim.start()
    sim.run(30)
end)

-- the Limbus click waits while a game menu is open
add('limbus_waits_for_menu', function(sim)
    sim.world.zone = 'Apollyon'
    local npc = sim.add_mob({id = 17200649, index = 649, name = '???', dist = 3})
    replies(sim, npc, {on_poke = function() sim.put_item('Apollyon Code', 1) end})
    sim.world.menu_open = true
    sim.start()
    sim.run(10)                                                   -- menu open: no click
    sim.world.menu_open = false
    sim.note('world: menu closed')
    sim.run(10)
end)

-- an NPC that never answers the poke, and a Curio shop that never answers either
add('npc_silent', function(sim)
    sim.world.zone = "Ra'Kaznar Inner Court"
    sim.add_mob({id = 17900001, index = 101, name = 'Malobra', dist = 3})
    sim.start()
    sim.run(3)
    sim.incoming(0x034, {['NPC'] = 17900099, ['Menu ID'] = 500, ['Zone'] = 77})        -- another NPC's menu: ignored
    sim.incoming(0x034, {['NPC'] = 17900001, ['Menu ID'] = 500, ['Zone'] = 77}, nil, true)  -- injected: ignored
    sim.run(27)
end)
add('curio_silent', function(sim)
    sim.world.zone = 'Port Bastok'
    sim.world.gil = 100000
    sim.files({['toggles.lua'] = 'return {curio = true}', ['stock.lua'] = 'return {["Sim item 4112"] = {stacks = 1}}'})
    sim.add_mob({id = 17300001, index = 601, name = 'Curio Vendor Moogle', dist = 3})
    sim.start()
    sim.run(30)
end)

-- a job whose key item name the game does not know: one warning, no visit
add('unknown_key_item', function(sim)
    sim.world.zone = "Ra'Kaznar Inner Court"
    sim.add_mob({id = 17900001, index = 101, name = 'Malobra', dist = 3})
    sim.start()
    sim.run(30)
end)

-- Limbus: a click that brings nothing waits an hour; a code already held means no click at all
add('limbus_nothing', function(sim)
    sim.world.zone = 'Apollyon'
    local npc = sim.add_mob({id = 17200649, index = 649, name = '???', dist = 3})
    replies(sim, npc, {})
    sim.start()
    sim.run(20)
    sim.run(1200)                                                 -- past the 10-minute click guard: still waiting
    sim.run(2500)                                                 -- past the hour: clicks again
end)
add('limbus_code_held', function(sim)
    sim.world.zone = 'Apollyon'
    sim.put_item('Apollyon Code', 1)
    sim.add_mob({id = 17200649, index = 649, name = '???', dist = 3})
    sim.start()
    sim.run(20)
end)

-- timed key items collected by hand, away from the NPC: each collection is noticed and starts its timer; a key
-- item list that empties and refills after a zone change or a login is not taken for a collection; the canteen
-- keeps only its last three collections, and two noticed within 90 s count once; a reminder comes once a used item can be collected again
add('timers_by_hand', function(sim)
    sim.world.zone = 'Rabao'
    sim.start()
    sim.run(25)                                                   -- past the quiet time after loading
    sim.give_ki('Mystical canteen')
    sim.run(12)
    sim.give_ki('Moglophone')
    sim.incoming(0x055, {})                                       -- the key item list update: noticed within a second
    sim.run(8)
    local function flicker()                                     -- the list is empty for a moment, then refills
        local kis = sim.world.kis
        sim.world.kis = {}
        sim.run(3)
        sim.world.kis = kis
        sim.run(30)
    end
    sim.run(100)                                                  -- past the 90 s guard, so it cannot hide a mistake
    sim.zone_to('Rabao')
    flicker()
    sim.login()
    flicker()
    for i, gap in ipairs({100, 20, 100, 100}) do                  -- more canteens, each used first; the one 20 s
        sim.take_ki('Mystical canteen')                           -- after the last is within the 90 s guard
        sim.run(gap)
        sim.give_ki('Mystical canteen')
        sim.run(10)
    end
    sim.command('timer')
    sim.take_ki('Moglophone')
    sim.run(20 * 3600)
    sim.command('timer')                                          -- about an hour left
    sim.run(3600)                                                 -- ready: one reminder
    sim.command('timer')
end)

-- record mode: automation pauses, and a visit done by hand goes to record.log (NPC packets in, the player's
-- packets out, but not position updates or unrelated packets)
add('record_mode', function(sim)
    sim.world.zone = "Ra'Kaznar Inner Court"
    sim.add_mob({id = 17900001, index = 101, name = 'Malobra', dist = 3})
    sim.start()
    sim.command('record')
    sim.run(5)                                                    -- paused: no visit
    sim.outgoing(0x01A, {['Target'] = 17900001, ['Target Index'] = 101, ['Category'] = 0})
    sim.incoming(0x034, {['NPC'] = 17900001, ['Menu ID'] = 500, ['Zone'] = 77}, {0, 0, 3})
    sim.incoming(0x00D, {['Player'] = 1})                         -- not an NPC packet: not logged
    sim.outgoing(0x015, {['X'] = 1})                              -- a position update: not logged
    sim.outgoing(0x05B, {['Option Index'] = 2, ['Menu ID'] = 500})
    sim.incoming(0x055, {})
    sim.incoming(0x052, {['Type'] = 1})
    sim.command('record off')
    sim.incoming(0x034, {['NPC'] = 17900001, ['Menu ID'] = 500, ['Zone'] = 77})  -- recording is off: not logged
    sim.run(1)
end)

-- every command in the README, so moving the command code can be checked line by line
-- Unity NMs: set the zone's objective near a junction, cancel it after zoning (before setting the new zone's, so 29
-- of 30 slots in use is enough), warn when all 30 slots are used,
-- and learn an objective id from one the player sets by hand. Objective ids are those in unm_data.lua.
add('unity_nm', function(sim)
    sim.world.zone = 'East Ronfaure'
    sim.add_mob({id = 17100001, index = 701, name = 'Ethereal Junction', dist = 8})
    -- a scripted server: 28 objectives already set; it accepts 0x10C / 0x10D and answers with the new list
    local active = {}
    for i = 1, 28 do active[i] = 5100 + i end
    local reacting = true
    local function send_list()
        local f = {}
        for i, id in ipairs(active) do f['RoE Quest ID ' .. i] = id end
        sim.incoming(0x111, f)
    end
    sim.on_outgoing = function(id, f)
        if not reacting then return end
        if id == 0x10C then active[#active + 1] = f['RoE Quest']; coroutine.schedule(send_list, 0.5)
        elseif id == 0x10D then
            for i, q in ipairs(active) do if q == f['RoE Quest'] then table.remove(active, i); break end end
            coroutine.schedule(send_list, 0.5)
        end
    end
    sim.start()
    send_list()
    sim.run(10)                                                   -- after the startup cleanup: sets Hugemaw Harold (817)
    sim.run(70)                                                   -- already active (29 of 30): nothing more
    sim.zone_to('South Gustaberg')
    sim.run(8)                                                    -- clears 817 first, then sets 818: no slot-limit warning
    reacting = false
    local full = {}
    for i = 1, 30 do full['RoE Quest ID ' .. i] = 5000 + i end
    sim.incoming(0x111, full)
    sim.run(65)                                                   -- 818 dropped and no free slot: one warning
    sim.incoming(0x111, {['RoE Quest ID 1'] = 4001})
    sim.command('unm mode off')
    sim.command('unm learn Bounding Belinda')
    sim.outgoing(0x10C, {['RoE Quest'] = 900})                     -- the player sets it by hand
    sim.outgoing(0x10C, {['RoE Quest'] = 4002})                    -- a later one by hand is not learned
    sim.run(1)
    sim.command('unm mode junction')
    sim.run(2)                                                    -- now sets 900, the learned id
    sim.command('unm learn Bounding Belinda')
    sim.incoming(0x111, {['RoE Quest ID 1'] = 4001})
    sim.run(65)                                                   -- the addon sets 900 again: not taken as the answer
    sim.outgoing(0x10C, {['RoE Quest'] = 901})
    sim.run(1)
end)

-- a first install: nothing that costs anything happens until it is switched on
local function beside_dimmian_and_expert(sim)
    sim.world.zone = 'Eastern Adoulin'
    sim.put_item('Alizarin Yggrete rock', 3)
    local dimmian = sim.add_mob({id = 17600001, index = 301, name = 'Dimmian', dist = 3})
    sim.add_mob({id = 17600002, index = 302, name = 'Anomaly Expert', dist = 3})
    replies(sim, dimmian, {menu = 700, on_choice = function(f)
        if f['Option Index'] == 14 then
            for _, n in ipairs({'Brier-proof net', 'Compass of transference', 'Magma mitigation set',
                                'Resurrection retardant axe', 'Insulator tablet', 'Anti-glaciation gear'}) do sim.give_ki(n) end
        end
    end})
end
add('new_player_spends_nothing', function(sim)
    sim.fresh = true
    beside_dimmian_and_expert(sim)
    sim.start()
    sim.run(60)                                                   -- the welcome, and no packet at all
    sim.command('delve add aster')
    sim.command('toggle wildskeeper on')                          -- names the cost
    sim.run(20)                                                   -- only now
end)
add('new_player_free_job', function(sim)
    sim.fresh = true
    sim.world.zone = 'Rabao'
    local npc = sim.add_mob({id = 17800151, index = 151, name = '???', dist = 3})
    replies(sim, npc, {menu = 2001, on_choice = function(f)
        if f['Option Index'] == 4 then sim.give_ki('Moglophone') end
        if f['Option Index'] == 268 then sim.give_ki_copy('Moglophone II') end
    end})
    sim.start()
    sim.run(60)                                                   -- Moglophone (free) comes, Moglophone II does not
end)
add('unreadable_switches_spend_nothing', function(sim)
    beside_dimmian_and_expert(sim)
    sim.files({['toggles.lua'] = 'return {["deposit"] = tr'})     -- cut short, as after a crash
    sim.start()
    sim.run(30)
end)
add('upgrade_keeps_switches', function(sim)
    beside_dimmian_and_expert(sim)
    sim.files({['toggles.lua'] = 'return {["deposit"] = false}'})
    sim.start()
    sim.run(40)                                                   -- an existing player: as before, deposit stays off
end)

add('peculiar_foes', function(sim)
    sim.world.zone = 'Qufim Island'
    local active, accept = {4001}, true
    local function send_list()
        local f = {}
        for i, id in ipairs(active) do f['RoE Quest ID ' .. i] = id end
        sim.incoming(0x111, f)
    end
    local function drop(q)
        for i, id in ipairs(active) do if id == q then table.remove(active, i); return end end
    end
    sim.on_outgoing = function(id, f)
        if id == 0x10C and accept then active[#active + 1] = f['RoE Quest']; coroutine.schedule(send_list, 0.5)
        elseif id == 0x10D then drop(f['RoE Quest']); coroutine.schedule(send_list, 0.5) end
    end
    sim.start()
    sim.run(10)                                                   -- objective list not known yet: nothing
    send_list()
    sim.run(30)                                                   -- sets XI (3799) once
    sim.command('foes')
    sim.zone_to('Sim nowhere')
    sim.run(40)                                                   -- left without the fight: cleared
    sim.zone_to('Xarcabard')
    sim.run(20)                                                   -- sets XV (3803)
    drop(3803); send_list()
    sim.run(120)                                                  -- won: gone from the list, not set again
    accept = false
    sim.zone_to('Sim nowhere')
    sim.run(10)                                                   -- nothing left to clear
    sim.zone_to('Xarcabard')
    sim.run(120)                                                  -- already done this cycle: two tries, then one line
    accept = true
    sim.zone_to('Batallia Downs')
    active = {4001, 3798}; send_list()                            -- the player set X by hand
    sim.run(20)
    sim.zone_to('Sim nowhere')
    sim.run(20)                                                   -- set by hand: left alone
    active = {}
    for i = 1, 30 do active[i] = 5000 + i end
    send_list()
    sim.zone_to('Qufim Island')
    sim.run(60)                                                   -- no free slot: one warning
    active = {4001}; send_list()
    sim.command('toggle foes off')
    sim.run(30)                                                   -- switched off: nothing
    sim.command('toggle foes on')
    sim.run(10)                                                   -- set
    sim.login()
    sim.run(20)                                                   -- relog in the same zone: kept
end)

add('npc_answers_late', function(sim)
    sim.world.zone = "Ra'Kaznar Inner Court"
    local npc = sim.add_mob({id = 17700001, index = 101, name = 'Malobra', dist = 3})
    local pokes = 0
    sim.on_outgoing = function(id, f)
        if id == 0x01A then
            pokes = pokes + 1
            if pokes == 3 then                                    -- the first two are lost
                coroutine.schedule(function()
                    sim.incoming(0x034, {NPC = npc.id, ['Menu ID'] = 1, Zone = 276}, {0, 0, 0, 0, 0, 0, 0, 0})
                end, 0.5)
            end
        elseif id == 0x05B then
            sim.give_ki('Macabre simulacrum')
        end
    end
    sim.start()
    sim.run(40)                                                   -- asked three times, answered, no more pokes
end)

add('npc_silent_walk_away', function(sim)
    sim.world.zone = "Ra'Kaznar Inner Court"
    local npc = sim.add_mob({id = 17700001, index = 101, name = 'Malobra', dist = 3})
    sim.start()
    sim.run(2)
    sim.move(npc, 20)                                             -- walked off: not asked again
    sim.run(30)
end)

add('stuck_then_reset', function(sim)
    sim.world.zone = "Ra'Kaznar Inner Court"
    local npc = sim.add_mob({id = 17700001, index = 101, name = 'Malobra', dist = 3})
    replies(sim, npc, {menu = 1, on_choice = function() sim.world.status = 4 end})   -- the event never ends
    sim.start()
    sim.run(40)                                                   -- says so once
    sim.command('reset')                                          -- closes our menu and frees the client
    sim.world.status = 0
    sim.run(5)
    sim.command('reset')                                          -- nothing of ours left open: client release only
end)

add('trade_item_in_bazaar', function(sim)
    sim.world.zone = 'Eastern Adoulin'
    local slot = sim.put_item('Alizarin Yggrete rock', 3)
    sim.world.bags[0][slot].status = 25                           -- for sale in the bazaar
    local npc = sim.add_mob({id = 17600002, index = 302, name = 'Anomaly Expert', dist = 3})
    sim.start()
    sim.run(30)                                                   -- says why once, trades nothing
    sim.world.bags[0][slot].status = 0
    sim.run(5)                                                    -- traded
end)

-- the error is deliberate (preflight lets "simulated failure" through): the addon must recover from it
add('visit_breaks', function(sim)
    sim.world.zone = "Ra'Kaznar Inner Court"
    local npc = sim.add_mob({id = 17700001, index = 101, name = 'Malobra', dist = 3})
    local broken = true
    sim.on_outgoing = function(id)
        if id == 0x01A then
            coroutine.schedule(function()
                sim.incoming(0x034, {NPC = npc.id, ['Menu ID'] = 1, Zone = 276}, {0, 0, 0, 0, 0, 0, 0, 0})
            end, 0.5)
        elseif id == 0x05B and broken then
            broken = false
            error('simulated failure while answering the menu', 0)
        end
    end
    sim.start()
    sim.run(90)                                                   -- gives up on the broken visit after a minute
    sim.command('status')
end)

add('one_part_breaks', function(sim)
    sim.world.zone = 'Qufim Island'
    sim.start()
    sim.incoming(0x111, {['RoE Quest ID 1'] = 4001})
    local real = windower.ffxi.get_mob_array
    windower.ffxi.get_mob_array = function() error('simulated failure in the mob list', 0) end
    sim.run(20)                                                   -- reported once; Peculiar Foes still runs
    windower.ffxi.get_mob_array = real
end)

-- Greyson: vouchers, the five a month, and an orb that is first fresh and then spent
local function greyson(sim, w)
    sim.world.zone = 'Lower Jeuno'
    local npc = sim.add_mob({id = 17781000, index = 264, name = 'Greyson', dist = 3})
    sim.on_outgoing = function(id, f)
        if id == 0x036 then
            local first = sim.world.bags[0][f['Item Index 1']].id
            if first == sim.item_id('Silver Voucher') then
                for i = 1, f['Number of Items'] do
                    w.held = w.held + f['Item Count ' .. i]
                    sim.take_slot(f['Item Index ' .. i], f['Item Count ' .. i])
                end
                w.menu = 20085
            elseif w.spent then sim.take_slot(f['Item Index 1'], 1); sim.note('world: orb taken'); return
            else sim.note('world: orb refused'); return end
        elseif id == 0x01A then w.menu = 20084
        elseif id == 0x05B then
            if f['Menu ID'] == 20084 and f['Option Index'] == 3 and w.bought < 5 and not w.no_sale then
                w.bought, w.held, sim.world.gil = w.bought + 1, w.held + 1, sim.world.gil - 100000
            elseif f['Menu ID'] == 20084 and f['Option Index'] == 2 and w.held >= 10 then
                w.held = w.held - 10; sim.put_item('Venus Orb', 1); sim.note('world: Venus Orb handed over')
            end
            return
        else return end
        coroutine.schedule(function()
            sim.incoming(0x034, {['NPC'] = npc.id, ['Menu ID'] = w.menu, ['Zone'] = 245}, {w.held, w.bought, sim.world.gil})
        end, 0.5)
    end
    return npc
end
add('greyson_off_by_default', function(sim)
    greyson(sim, {held = 0, bought = 0})
    sim.world.gil = 9000000
    sim.put_item('Silver Voucher', 3); sim.put_item('Mars Orb', 1)
    sim.start()
    sim.run(60)
end)
add('greyson', function(sim)
    local w = {held = 0, bought = 1}
    sim.files({['toggles.lua'] = 'return {_spending_off = true, vouchers = true, voucher_buy = true, spent_orbs = true}'})
    greyson(sim, w)
    sim.world.gil = 950000
    sim.put_item('Silver Voucher', 1); sim.put_item('Silver Voucher', 6); sim.put_item('Mars Orb', 1)
    sim.start()
    sim.run(80)                                                   -- 7 handed over, fresh orb refused, 4 bought
    sim.note('world: gil %d', sim.world.gil)
    sim.run(1000)                                                 -- standing there: nothing more
    sim.zone_to('Sim nowhere'); w.spent = true
    sim.run(60)
    sim.zone_to('Lower Jeuno')
    sim.run(30)                                                   -- the spent orb goes
end)
add('greyson_edges', function(sim)
    local w = {held = 13, bought = 5}
    sim.files({['toggles.lua'] = 'return {_spending_off = true, voucher_buy = true}'})
    local npc = greyson(sim, w)
    sim.world.gil = 50000
    sim.start()
    sim.run(30)                                                   -- too little gil: does not ask
    sim.world.gil = 500000
    sim.run(30)                                                   -- already five: closes the menu
    sim.zone_to('Sim nowhere'); sim.run(60); sim.zone_to('Lower Jeuno')
    sim.run(30)                                                   -- does not ask again
end)
add('greyson_venus', function(sim)
    local w = {held = 4, bought = 5}
    sim.files({['toggles.lua'] = 'return {_spending_off = true, vouchers = true, spent_orbs = true, venus_orb = true}'})
    greyson(sim, w)
    sim.start()
    sim.run(30)                                                   -- 4 stored: too few
    sim.put_item('Silver Voucher', 19)
    sim.run(40)                                                   -- 23 stored, but just asked: waits for the next approach
    sim.zone_to('Sim nowhere'); sim.run(60); sim.zone_to('Lower Jeuno')
    sim.run(40)                                                   -- gets one, and does not offer it straight back
    sim.zone_to('Sim nowhere'); w.spent = true; sim.run(60); sim.zone_to('Lower Jeuno')
    sim.run(5); w.spent = false
    sim.run(40)                                                   -- the spent one goes, a new one comes
end)
add('greyson_one_of_each', function(sim)
    local w = {held = 25, bought = 5}
    sim.files({['toggles.lua'] = 'return {_spending_off = true, spent_orbs = true, venus_orb = true}'})
    greyson(sim, w)
    sim.put_item('Venus Orb', 1)
    sim.start()
    sim.run(40)                                                   -- his refusal leaves the orb: no new one
    sim.zone_to('Sim nowhere')
    sim.world.bags[0] = {}; sim.put_item('Mars Orb', 1)
    sim.run(60); sim.zone_to('Lower Jeuno')
    sim.run(40)                                                   -- a Mars Orb held: still gets a Venus Orb
    sim.zone_to('Sim nowhere')
    sim.world.bags[0] = {}; sim.put_item('Venus Orb', 1, 5)
    sim.run(60); sim.zone_to('Lower Jeuno')
    sim.run(40)                                                   -- one in the satchel: no new one
end)
add('greyson_sale_fails', function(sim)
    sim.files({['toggles.lua'] = 'return {_spending_off = true, voucher_buy = true}'})
    greyson(sim, {held = 0, bought = 0, no_sale = true})
    sim.world.gil = 500000
    sim.start()
    sim.run(100)                                                  -- says so once and stops
end)

-- Affi as recorded: Tier I asks with menu 9702, the rest give the key item at once; menu 9701 sells the Radialens
local function affi(sim, w)
    for id, name in pairs({[9078] = 'Ashweed', [9077] = 'Duskcrawler', [654] = 'Darksteel Ingot', [4398] = 'Fish Mithkabob',
                           [4061] = 'Riftborn Boulder', [9057] = "Ayapec's Shell", [9060] = 'Ethereal Incense'}) do sim.add_item(id, name, 12) end
    sim.world.zone = "Escha - Zi'Tah"
    local npc = sim.add_mob({id = 17957449, index = 585, name = 'Affi', dist = 3})
    local function take(f)
        for i = 1, f['Number of Items'] do sim.take_slot(f['Item Index ' .. i], f['Item Count ' .. i]) end
    end
    sim.on_outgoing = function(id, f)
        local menu
        if id == 0x036 then
            local first = sim.world.bags[0][f['Item Index 1']].id
            if first == 654 or first == 4398 then w.trade = f; menu = 9702
            elseif first == 9057 then w.trade = f; menu = 9703
            elseif first == 9060 then w.trade = f; menu = 9704
            elseif w.refuse then sim.note('world: refused, items kept')
            elseif (w.lose or 0) > 0 then w.lose = w.lose - 1; sim.note('world: trade lost')
            else take(f); table.insert(sim.world.kis, first == 4061 and 2917 or 2909) end
        elseif id == 0x01A then menu = 9701
        elseif id == 0x05B and f['Menu ID'] == 9702 and f['_unknown1'] == 0 then
            take(w.trade); table.insert(sim.world.kis, 2894 + f['Option Index'] / 256)
        elseif id == 0x05B and (f['Menu ID'] == 9703 or f['Menu ID'] == 9704) and f['_unknown1'] == 0 then
            take(w.trade); table.insert(sim.world.kis, f['Menu ID'] - 9703 + 2909 + 2 * f['Option Index'] / 256)
        elseif id == 0x05B and f['Option Index'] == 2308 then
            w.silt = w.silt - 10000; table.insert(sim.world.kis, 3031)
        end
        if menu then
            coroutine.schedule(function()
                sim.incoming(0x034, {['NPC'] = npc.id, ['Menu ID'] = menu, ['Zone'] = 288}, {2096138, w.silt, 0})
            end, 0.5)
        end
    end
end
add('geas_off_by_default', function(sim)
    affi(sim, {silt = 500000})
    sim.files({['geas.lua'] = 'return {[2895] = true, [2909] = true}'})
    sim.put_item('Fish Mithkabob', 12); sim.put_item('Ashweed', 5); sim.put_item('Duskcrawler', 1)
    sim.start()
    sim.run(40)
end)
add('geas_trades', function(sim)
    local w = {silt = 25000}
    affi(sim, w)
    sim.files({['geas.lua'] = 'return {[2895] = true, [2906] = true, [2900] = true, [2909] = true, [2917] = true, [2911] = true}',
               ['toggles.lua'] = 'return {_spending_off = true, geas_trade = true, radialens = true}'})
    sim.put_item('Fish Mithkabob', 12); sim.put_item('Ashweed', 5); sim.put_item('Duskcrawler', 1)
    sim.put_item('Riftborn Boulder', 3); sim.put_item('Riftborn Boulder', 4); sim.put_item("Ayapec's Shell", 5)
    sim.start()
    sim.run(90)                                                   -- Wepwawet, Gestalt (Vyala has no items left), Pazuzu, Fleetstalker; then a lens
    sim.command('geas')
    sim.run(1000)                                                 -- nothing more while he stands there
    for i, k in ipairs(sim.world.kis) do if k == 3031 then table.remove(sim.world.kis, i); break end end
    sim.run(1000)                                                 -- the lens ran out: a new one
end)
add('geas_tier2', function(sim)
    affi(sim, {silt = 0})
    sim.files({['geas.lua'] = 'return {[2911] = true, [2912] = true, [2913] = true, [2914] = true, [2915] = true, [2916] = true}',
               ['toggles.lua'] = 'return {_spending_off = true, geas_trade = true}'})
    sim.put_item("Ayapec's Shell", 12); sim.put_item("Ayapec's Shell", 3)
    sim.put_item('Ethereal Incense', 12); sim.put_item('Ethereal Incense', 3)
    sim.start()
    sim.run(60)                                                   -- all six, by their own menus
end)
add('geas_dremi', function(sim)
    for id, name in pairs({[652] = 'Steel Ingot', [4013] = 'Waktza Crest'}) do sim.add_item(id, name, 12) end
    sim.world.zone = "Escha - Ru'Aun"
    local npc = sim.add_mob({id = 17961711, index = 751, name = 'Dremi', dist = 3})
    local silt, trade = 12000, nil
    sim.on_outgoing = function(id, f)
        local menu
        if id == 0x036 and sim.world.bags[0][f['Item Index 1']].id == 652 then trade = f; menu = 9702
        elseif id == 0x036 then sim.take_slot(f['Item Index 1'], 1); table.insert(sim.world.kis, 2945)
        elseif id == 0x01A then menu = 9701
        elseif id == 0x05B and f['Menu ID'] == 9702 then
            sim.take_slot(trade['Item Index 1'], trade['Item Count 1']); table.insert(sim.world.kis, 2926 + f['Option Index'] / 256)
        elseif id == 0x05B and f['Option Index'] == 2308 then silt = silt - 10000; table.insert(sim.world.kis, 3031) end
        if menu then
            coroutine.schedule(function()
                sim.incoming(0x034, {['NPC'] = npc.id, ['Menu ID'] = menu, ['Zone'] = 289}, {0, silt, 0})
            end, 0.5)
        end
    end
    sim.files({['geas.lua'] = 'return {[2927] = true, [2934] = true, [2938] = true, [2945] = true, [2895] = true}',
               ['toggles.lua'] = 'return {_spending_off = true, geas_trade = true, radialens = true}'})
    sim.put_item('Steel Ingot', 12); sim.put_item('Waktza Crest', 1)
    sim.start()
    sim.run(60)                                                   -- Bia, Emputa, Sava Savanovic, Pakecet, then the lens
end)
add('geas_shiftrix', function(sim)
    sim.add_item(720, 'Ancient Lumber', 12)
    sim.world.zone = 'Reisenjima'
    local npc = sim.add_mob({id = 17969977, index = 825, name = 'Shiftrix', dist = 3})
    local trade
    sim.on_outgoing = function(id, f)
        if id == 0x036 then
            trade = f
            coroutine.schedule(function()
                sim.incoming(0x034, {['NPC'] = npc.id, ['Menu ID'] = 9702, ['Zone'] = 291}, {0, 0, 0})
            end, 0.5)
        elseif id == 0x05B then
            sim.take_slot(trade['Item Index 1'], trade['Item Count 1']); table.insert(sim.world.kis, 2990 + f['Option Index'] / 256)
        end
    end
    sim.files({['geas.lua'] = 'return {[2991] = true, [2998] = true, [3002] = true}',
               ['toggles.lua'] = 'return {_spending_off = true, geas_trade = true}'})
    sim.put_item('Ancient Lumber', 12)
    sim.start()
    sim.run(30)                                                   -- Crom Dubh, Selkit, Oryx
end)
add('bags_geas', function(sim)                                    -- items for the trades in the sack and the case
    affi(sim, {silt = 0})
    sim.files({['geas.lua'] = 'return {[2911] = true, [2917] = true}', ['toggles.lua'] = 'return {_spending_off = true, geas_trade = true}'})
    sim.put_item("Ayapec's Shell", 4); sim.put_item("Ayapec's Shell", 12, 6)
    sim.put_item('Riftborn Boulder', 3, 6); sim.put_item('Riftborn Boulder', 4, 7)
    sim.put_item("Ayapec's Shell", 99, 1)                         -- the Mog Safe: never counted
    sim.start()
    sim.run(20); sim.command('geas')                              -- the switch is off: says where they are, moves nothing
    sim.command('toggle other_bags on'); sim.command('geas')
    sim.run(60)                                                   -- 1 shell moved and 5 traded; 4 + 1 boulders from two bags
    for b = 0, 7 do for i, s in pairs(sim.world.bags[b] or {}) do sim.note('world: bag %d slot %d: %d of %s', b, i, s.count, sim.res.items[s.id].en) end end
end)
add('bags_full', function(sim)
    affi(sim, {silt = 0})
    sim.files({['geas.lua'] = 'return {[2917] = true}', ['toggles.lua'] = 'return {_spending_off = true, geas_trade = true, other_bags = true}'})
    for _ = 1, 80 do sim.put_item('Ashweed', 12) end
    sim.put_item('Riftborn Boulder', 12, 6)
    sim.start()
    sim.run(100)                                                  -- no room: said once, nothing moved
    sim.world.bags[0][80] = nil
    sim.run(30)                                                   -- one free slot is enough
end)
add('bags_move_lost', function(sim)
    affi(sim, {silt = 0})
    sim.files({['geas.lua'] = 'return {[2917] = true}', ['toggles.lua'] = 'return {_spending_off = true, geas_trade = true, other_bags = true}'})
    sim.put_item('Riftborn Boulder', 12, 6)
    sim.world.moves_lost = true
    sim.start()
    sim.run(100)                                                  -- the items never come: no trade, said once
end)
add('bags_sorter_geas', function(sim)                             -- another addon sorts while the trades want to run
    affi(sim, {silt = 0})
    sim.files({['geas.lua'] = 'return {[2911] = true, [2917] = true}', ['toggles.lua'] = 'return {_spending_off = true, geas_trade = true, other_bags = true}'})
    sim.put_item("Ayapec's Shell", 12, 6); sim.put_item('Riftborn Boulder', 12, 6)
    for _ = 1, 4 do sim.put_item('Ashweed', 12) end
    sim.start()
    sim.run(0.9)
    sim.world.move_delay = 2
    sim.other_addon_sorts(0.7, 5)                                 -- starts just as the first trade does
    sim.run(40)
    sim.put_item('Ashweed', 12); sim.run(1); sim.world.sorting = false
    sim.run(60)
end)
add('bags_sorter_abyssea', function(sim)                          -- the ??? does not take the item, and a sorter puts it away
    sim.add_item(2923, 'Ctrice. Tailmeat', 1); sim.add_item(2949, 'Quiv. Eft Egg', 1)
    sim.world.zone = 'Abyssea - Tahrongi'
    local x
    for _, z in ipairs(dofile(arg[1] .. '/abyssea_data.lua')) do for _, nm in ipairs(z.nms) do if nm.name == 'Alectryon' then x = nm.x end end end
    sim.add_mob({id = 16961001, index = 601, name = '???', dist = 3, x = x + 0.4, y = 10, z = 0})
    sim.files({['abyssea.lua'] = 'return {["Alectryon"] = true}', ['toggles.lua'] = 'return {_spending_off = true, abyssea_pop = true}'})
    sim.put_item('Ctrice. Tailmeat', 1); sim.put_item('Quiv. Eft Egg', 1)
    sim.start()
    sim.run(3)
    sim.other_addon_sorts(1, 6)
    sim.run(90)                                                   -- put away is not popped
end)
add('bags_abyssea', function(sim)
    sim.add_item(2923, 'Ctrice. Tailmeat', 1); sim.add_item(2949, 'Quiv. Eft Egg', 1)
    sim.world.zone = 'Abyssea - Tahrongi'
    local x
    for _, z in ipairs(dofile(arg[1] .. '/abyssea_data.lua')) do for _, nm in ipairs(z.nms) do if nm.name == 'Alectryon' then x = nm.x end end end
    local spot = sim.add_mob({id = 16961001, index = 601, name = '???', dist = 3, x = x + 0.4, y = 10, z = 0})
    sim.on_outgoing = function(id, f)
        if id ~= 0x036 then return end
        for i = 1, f['Number of Items'] do sim.take_slot(f['Item Index ' .. i], f['Item Count ' .. i]) end
        spot.valid_target = false
        sim.note('world: a monster appears')
    end
    sim.files({['abyssea.lua'] = 'return {["Alectryon"] = true}', ['toggles.lua'] = 'return {_spending_off = true, abyssea_pop = true}'})
    sim.put_item('Ctrice. Tailmeat', 1); sim.put_item('Quiv. Eft Egg', 1, 6)
    sim.start()
    sim.run(10); sim.command('pop'); sim.command('abyssea')       -- off: says where the egg is
    sim.command('toggle other_bags on')
    sim.run(20)                                                   -- walks up: moved, then popped
    sim.put_item('Ctrice. Tailmeat', 1, 5); sim.put_item('Quiv. Eft Egg', 1, 6); spot.valid_target = true; sim.world.move_delay = 3
    sim.command('pop'); sim.run(1.5); sim.move(spot, 30)
    sim.run(20)                                                   -- left before the items came: not traded
end)
add('geas_trade_lost', function(sim)
    affi(sim, {silt = 0, lose = 1})
    sim.files({['geas.lua'] = 'return {[2909] = true}', ['toggles.lua'] = 'return {_spending_off = true, geas_trade = true}'})
    sim.put_item('Ashweed', 2); sim.put_item('Duskcrawler', 2)
    sim.start()
    sim.run(60)                                                   -- the first is lost, the second works
end)
add('geas_refused', function(sim)
    local w = {silt = 9000, refuse = true}
    affi(sim, w)
    sim.files({['geas.lua'] = 'return {[2909] = true}',
               ['toggles.lua'] = 'return {_spending_off = true, geas_trade = true, radialens = true}'})
    sim.put_item('Ashweed', 1); sim.put_item('Duskcrawler', 1)
    sim.start()
    sim.run(120)                                                  -- refused twice, then left alone; too little silt, said once
end)

add('vagary_pearl', function(sim)
    sim.world.zone = 'Leafallia'
    local npc = sim.add_mob({id = 17928265, index = 73, name = 'Odyssean Passage', dist = 3})
    local takes = true
    sim.on_outgoing = function(id, f)
        if id ~= 0x036 then return end
        if not takes then sim.note('world: not taken'); return end
        sim.take_slot(f['Item Index 1'], f['Item Count 1'])
        sim.give_ki('prototype sigil pearl')
        sim.note('world: pearl given')
    end
    sim.put_item('Befouled Water', 1)
    sim.start()
    sim.run(10)                                                   -- off: nothing
    sim.command('toggle vagary_pearl on')
    sim.run(20)                                                   -- traded
    sim.put_item('Befouled Water', 1)
    sim.run(20)                                                   -- pearl held: nothing
    sim.take_ki('prototype sigil pearl'); takes = false
    sim.move(npc, 50); sim.run(40); sim.move(npc, 3)
    sim.run(40)                                                   -- refused: said once, item kept
end)
add('abyssea_pop', function(sim)
    for id, name in pairs({[2923] = 'Ctrice. Tailmeat', [2949] = 'Quiv. Eft Egg', [2922] = 'Eft Egg'}) do sim.add_item(id, name, 1) end
    sim.world.zone = 'Abyssea - Tahrongi'
    local data = dofile(arg[1] .. '/abyssea_data.lua')
    local x = {}
    for _, z in ipairs(data) do for _, nm in ipairs(z.nms) do x[nm.name] = nm.x end end
    local spot = sim.add_mob({id = 16961001, index = 601, name = '???', dist = 3, x = x.Alectryon + 0.4, y = 10, z = 0})
    local takes, monster = true, false
    sim.on_outgoing = function(id, f)
        if id ~= 0x036 then return end
        if not takes then sim.note('world: not taken'); return end
        -- as in the game on 2026-12-17: the monster is there at once, the items leave the bag only later
        coroutine.schedule(function()
            for i = 1, f['Number of Items'] do sim.take_slot(f['Item Index ' .. i], f['Item Count ' .. i]) end
            sim.note('world: the items leave the bag')
        end, 12)
        spot.valid_target = false
        if monster then sim.add_mob({id = 16961002, index = 602, name = 'Alectryon', dist = 4, is_npc = true, hpp = 100}) end
        monster = false
        sim.note('world: a monster appears')
    end
    sim.files({['abyssea.lua'] = 'return {["Alectryon"] = true}'})
    sim.put_item('Ctrice. Tailmeat', 1); sim.put_item('Quiv. Eft Egg', 1)
    sim.start()
    sim.run(20)                                                   -- the switch is off: nothing
    sim.command('toggle abyssea_pop on')
    sim.world.buffs = {1}
    sim.run(10)                                                   -- weakened: waits
    sim.world.buffs = {}
    sim.run(10)                                                   -- pops
    spot.valid_target = true
    sim.put_item('Ctrice. Tailmeat', 1); sim.put_item('Quiv. Eft Egg', 1)
    sim.run(60)                                                   -- back, but the player never left: nothing
    sim.world.me = {x = 40, y = 0}; spot.valid_target = false
    sim.run(5)
    sim.world.me = {x = 0, y = 0}; spot.valid_target = true; takes = false
    sim.run(90)                                                   -- walked up again; not taken: said once
    takes, monster = true, true
    sim.command('pop gancanagh')                                  -- wrong spot
    sim.command('pop')                                            -- by hand
    sim.run(30)
    sim.command('pop')                                            -- no ??? now
    spot.valid_target = true
    sim.command('pop')                                            -- no items now
    spot.x = 9999
    sim.command('pop'); sim.put_item('Eft Egg', 1); sim.command('pop abas')
    sim.run(30)
    sim.zone_to('Sim nowhere'); sim.command('pop')
end)
add('abyssea_list', function(sim)
    for id, name in pairs({[2923] = 'Ctrice. Tailmeat', [2949] = 'Quiv. Eft Egg', [2908] = 'Oblivispore'}) do sim.add_item(id, name, 1) end
    sim.world.zone = 'Sim nowhere'
    sim.start()
    sim.command('abyssea')
    sim.put_item('Quiv. Eft Egg', 1); sim.put_item('Oblivispore', 1)
    sim.command('abyssea add alectryon')
    sim.command('abyssea')                                        -- Alectryon lacks one, Hexenpilz is ready
    sim.put_item('Ctrice. Tailmeat', 1); table.insert(sim.world.kis, 1472)
    sim.command('abyssea')
    sim.command('abyssea add grauberg'); sim.command('abyssea add nobody'); sim.command('abyssea remove all'); sim.command('abyssea')
end)
add('geas_list', function(sim)
    for id, name in pairs({[9078] = 'Ashweed', [9077] = 'Duskcrawler', [654] = 'Darksteel Ingot', [4061] = 'Riftborn Boulder'}) do
        sim.add_item(id, name, 12)
    end
    sim.world.zone = 'Sim nowhere'
    sim.put_item('Ashweed', 1); sim.put_item('Darksteel Ingot', 1); sim.put_item('Riftborn Boulder', 7)
    sim.start()
    sim.command('geas')
    sim.command('geas add pazuzu')
    sim.command('geas add fleetstalker')
    sim.command('geas add wepwawet')
    sim.command('geas')                                           -- one lacks a Duskcrawler, one ready, one lacks a shared item
    sim.put_item('Duskcrawler', 1); sim.put_item('Darksteel Ingot', 1)
    table.insert(sim.world.kis, 2917); table.insert(sim.world.kis, 3031)
    sim.command('geas')                                           -- two ready, one key item held, Radialens
    sim.command('geas add nobody'); sim.command('geas add'); sim.command('geas add reisenjima')
    sim.command('geas remove all'); sim.command('geas')
end)

-- the list of what is done: each way an entry gets on it and off it again
local function foes_server(sim)
    local s = {active = {4001}, refuse = {}}
    function s.send()
        local f = {}
        for i, id in ipairs(s.active) do f['RoE Quest ID ' .. i] = id end
        sim.incoming(0x111, f)
    end
    function s.drop(q)
        for i, id in ipairs(s.active) do if id == q then table.remove(s.active, i); return end end
    end
    function s.flags(ids)                                         -- 0x112, Order 3: objectives 3072 to 4095
        local bytes = {}
        for i = 1, 128 do bytes[i] = 0 end
        for _, id in ipairs(ids) do
            local n = id - 3072
            bytes[math.floor(n / 8) + 1] = bytes[math.floor(n / 8) + 1] + 2 ^ (n % 8)
        end
        sim.incoming(0x112, {Order = 3, ['RoE Quest Bitfield'] = string.char(unpack(bytes)), note = 'flags for ' .. table.concat(ids, ' ')})
    end
    sim.on_outgoing = function(id, f)
        local q = f['RoE Quest']
        if id == 0x10C and not s.refuse[q] then s.active[#s.active + 1] = q; coroutine.schedule(s.send, 0.5)
        elseif id == 0x10D then s.drop(q); coroutine.schedule(s.send, 0.5) end
    end
    return s
end
add('foes_done_list', function(sim)
    sim.world.zone = 'Wajaom Woodlands'
    local s = foes_server(sim)
    s.send()                                                      -- sent before the addon loads: a reload mid-zone
    s.flags({3789, 3799})
    sim.start()
    sim.run(10)                                                   -- sets I (3789) all the same
    sim.command('foes')                                           -- I and XI: maybe done
    sim.command('record')
    s.drop(3789); s.send()
    sim.run(5)                                                    -- won while recording: counts
    sim.command('record off')
    sim.zone_to('Mount Zhayolm')
    sim.run(10)                                                   -- sets II (3790)
    s.drop(3790); sim.outgoing(0x10D, {['RoE Quest'] = 3790}); s.send()
    sim.run(40)                                                   -- cancelled by hand: not done, not set again
    s.refuse[3799] = true
    sim.zone_to('Qufim Island')
    sim.run(50)                                                   -- refused: down as done
    sim.command('foes done XV')
    sim.command('foes todo XV')
    sim.command('foes done')
    sim.command('foes')
    sim.zone_to('Wajaom Woodlands')                               -- accepted again: a new cycle, the list starts over
    s.flags({3799})
    sim.run(10)
    sim.command('foes')
    sim.command('foes done XII')
end)

add('commands_all', function(sim)
    sim.world.zone = 'East Ronfaure'
    sim.add_mob({id = 17100001, index = 701, name = 'Ethereal Junction', dist = 8})
    sim.start()
    sim.incoming(0x111, {['RoE Quest ID 1'] = 817, ['RoE Quest ID 2'] = 4001})
    sim.run(2)
    for _, c in ipairs({
        'bogus', 'off', 'status', 'on', 'resume', 'now', 'why', 'ki moglo', 'ki no such thing', 'record', 'record off',
        'chatlog', 'chatlog on', 'status', 'chatlog', 'chatlog off', 'chatlog nonsense',
        'stock add Sim item 4112 2', 'stock add Sim item 4116 0', 'add "Sim item 4120" 1', 'stock list', 'list',
        'stock remove Sim item 4112', 'remove Sim item 4120', 'stock list',
        'gem add avatar', 'gem add feared', 'gem add nothing like it', 'gem list', 'gem known', 'gem verify',
        'gem remove avatar', 'gem list',
        'delve remove aster', 'delve add aster', 'delve add plaid', 'delve list', 'delve verify',
        'unm here', 'unm find harold', 'unm status', 'unm check', 'unm set Hugemaw Harold', 'unm unset Hugemaw Harold',
        'unm learn Hugemaw Harold', 'unm mode zone', 'unm mode off', 'unm mode junction', 'unm cleanup off',
        'unm cleanup on', 'unm',
        'orb add cloudy', 'orb add atropos', 'orb remove cloudy', 'orb list', 'orb known', 'orb seals', 'orb verify',
        'click off', 'click on', 'toggle', 'toggle gems off', 'toggles', 'toggle gems on', 'toggle nonsense on',
        'ui', 'ui status', 'ui backend texts', 'ui backend auto',
        'timer', 'timer set moglophone 5', 'timer', 'timer clear moglophone', 'timer set canteen 2', 'timer',
        'foes', 'reset', 'setup', 'selftest',
    }) do
        sim.command(c)
        sim.run(0.5)
    end
end)

return scenarios
