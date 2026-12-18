-- jobs/abyssea.lua: Abyssea pops that take items: which monsters the player picked, whether their items are held, and the
-- pop itself: by //ms pop, or by walking up to the ??? of a picked monster (switch abyssea_pop, off by default).
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there).
--
-- Recorded 2026-12-17 in Abyssea - Misareaux: one item traded to a ??? (an ordinary 0x036 trade), no menu and no event, and
-- the player was fighting 4 seconds later. Done by the addon the same day: Avalerion (//ms pop, then
-- walking up) and Karkatakam (two items in one trade, walking up), each ??? at the x of the table. Not seen: three items,
-- and a wrong item. Every ??? has the same name; which one it is comes from its x position (abyssea_data.lua), as SirPopAlot does it.
return function(ms)
    local abyssea_data, geas, norm, res = ms.abyssea_data, ms.geas, ms.norm, ms.res
    local bags, saved_path, store = ms.bags, ms.saved_path, ms.store
    local finish, job_kinds, say, send_choice = ms.finish, ms.job_kinds, ms.say, ms.send_choice
    local send_trade_multi, settings, state = ms.send_trade_multi, ms.settings, ms.state
    local toggle_on, tradable, zone_name = ms.toggle_on, ms.tradable, ms.zone_name

    local path = saved_path('abyssea.lua')
    local picked = store.load(path)              -- [monster's name] = true
    local function save() store.save(path, picked, {header = '-- Abyssea monsters picked (pops that take items): [name] = true'}) end

    local function item_name(id) return res.items[id] and res.items[id].en or ('item ' .. id) end

    -- everything the window and //ms abyssea show. state = 'ready' (every item in the inventory) or 'missing'
    local function list()
        local items, kis = geas.held()
        local others, use = bags.others(), bags.on()
        local zones = {}
        for i, z in ipairs(abyssea_data) do
            local zone = {zone = z.zone, id = z.id, n = #z.nms, picked = 0, ready = 0, nms = {}}
            for j, nm in ipairs(z.nms) do
                local lacking, names, each, reachable = {}, {}, {}, use
                for k, id in ipairs(nm.items) do
                    names[k] = item_name(id)
                    each[k] = {name = names[k], held = (items[id] or 0) >= 1}
                    if not each[k].held then
                        each[k].where = others[id] and others[id].where
                        lacking[#lacking + 1] = names[k] .. (each[k].where and (' (in %s)'):format(each[k].where) or '')
                        if not others[id] then reachable = false end
                    end
                end
                local ready, on = #lacking == 0 or reachable, picked[nm.name] == true
                local short = #lacking == 0 and 'ready' or ready and 'ready (other bags)' or #names == 1 and 'needs ' .. names[1]
                    or ('have %d of %d items:'):format(#names - #lacking, #names)      -- the window lists them below
                zone.nms[j] = {name = nm.name, at = nm.at, picked = on, state = ready and 'ready' or 'missing', text = short, items = each,
                               full = ready and 'ready: ' .. table.concat(names, ' + ') or 'needs ' .. table.concat(lacking, ', '),
                               ki_held = nm.gives ~= nil and kis[nm.gives] == true}
                if on then zone.picked = zone.picked + 1 end
                if ready then zone.ready = zone.ready + 1 end
            end
            zones[i] = zone
        end
        return zones
    end

    -- pick or drop monsters. nms = a list of {name = ...} (the window's rows)
    local function pick(nms, on)
        for _, nm in ipairs(nms) do picked[nm.name] = on or nil end
        save()
    end

    -- the monsters a typed word means: 'all', a zone, or part of a monster's name
    local function find(text)
        local hits = {}
        for _, z in ipairs(abyssea_data) do
            local whole = text == 'all' or norm(z.zone):gsub('^abyssea %- ', ''):find(text, 1, true) ~= nil
            for _, nm in ipairs(z.nms) do
                if whole or norm(nm.name):find(text, 1, true) then hits[#hits + 1] = nm end
            end
        end
        return hits
    end

    ------------------------------------------------------------------
    -- the pop
    ------------------------------------------------------------------
    local WEAKNESS = 1                           -- the status effect's id in the game's resources
    local REARM = 20                             -- yalms to walk away before the same spot is popped again by itself

    local function here()
        local zone = norm(zone_name() or '')
        for _, z in ipairs(abyssea_data) do if norm(z.zone) == zone then return z end end
    end

    -- the nearest ??? within reach
    local function nearest()
        local best
        for _, m in pairs(windower.ffxi.get_mob_array()) do
            if m.name == '???' and m.is_npc and m.valid_target and math.sqrt(m.distance) <= settings.range
               and (not best or m.distance < best.distance) then best = m end
        end
        return best
    end

    -- the monster whose ??? this is, or nil. No two in a zone are at the same x.
    local function monster_at(zone, npc)
        local x = math.floor(npc.x or 1e9)
        for _, nm in ipairs(zone.nms) do if nm.x == x then return nm end end
        for _, nm in ipairs(zone.nms) do if nm.x and math.abs(nm.x - x) == 1 then return nm end end
    end

    -- one of each item, as bag slots; nil if one is missing
    local function stacks_for(nm)
        local bag, stacks = windower.ffxi.get_items(0) or {}, {}
        for _, id in ipairs(nm.items) do
            local slot
            for i = 1, bag.max or 0 do
                local it = bag[i]
                if not slot and it and it.id == id and it.count > 0 and tradable(it) then slot = i end
            end
            if not slot then return nil end
            stacks[#stacks + 1] = {slot = slot, count = 1}
        end
        return stacks
    end
    local function recipe_for(nm)
        local recipe = {}
        for i, id in ipairs(nm.items) do recipe[i] = {id, 1} end
        return recipe
    end
    local function count(id) return (geas.held())[id] or 0 end
    -- in any bag that opens here: an item that was only put away (by Steward, say) was not taken by the ???
    local function anywhere(id)
        local o = bags.others()[id]
        return count(id) + (o and o.n or 0)
    end

    local function my_place()
        local me = windower.ffxi.get_mob_by_target and windower.ffxi.get_mob_by_target('me')
        return me and {x = me.x, y = me.y}
    end
    local last_pop                               -- where the player stood at the last pop: {x, y}
    windower.register_event('zone change', function() last_pop = nil end)

    local function note(nm, npc, how)           -- pops.log: to check the positions and the items against the table
        local f = io.open(windower.addon_path .. 'pops.log', 'a')
        if not f then return end
        f:write(('%s %s %s %s table x=%s ???: index=%s x=%.1f y=%.1f z=%.1f (%s)\n'):format(os.date('%Y-%m-%d %H:%M:%S'),
            how and 'popped' or 'not confirmed', tostring(zone_name()), nm.name, tostring(nm.x), tostring(npc.index),
            npc.x or 0, npc.y or 0, npc.z or 0, how or 'no monster seen, items still held'))
        f:close()
    end

    -- Did it work? Normally the items leave the bag within a second (two pops, 2026-12-17). On the first pop the item was
    -- still there after 5 seconds and gone within about a minute; the connection had dropped around then. So: wait for the monster or for the items to go, whichever is first.
    local FREE, GIVE_UP = 5, 60                  -- seconds: let other visits go on; stop watching
    local watching                               -- the pop being watched; a newer one replaces it
    local function is_up(name)
        for _, m in pairs(windower.ffxi.get_mob_array()) do
            if m.valid_target and (m.hpp or 0) > 0 and norm(m.name or '') == norm(name) then return true end
        end
    end
    local function watch(b, nm, npc, before)
        local start, zone, left = os.time(), zone_name(), {}
        watching = b
        local function look()
            if watching ~= b or b.menu then return end
            local waited = os.time() - start
            if state.busy == b and waited >= FREE then state.busy = nil end
            if zone_name() ~= zone then watching = nil; return end
            local gone = true
            for i, id in ipairs(nm.items) do
                local n = anywhere(id)                           -- against the last look: a new one may be picked up meanwhile
                if n < before[i] then left[i] = true end
                before[i] = n
                if not left[i] then gone = false end
            end
            local how = gone and 'items gone' or is_up(nm.name) and 'monster seen'
            if not how and waited < GIVE_UP then coroutine.schedule(look, 1); return end
            watching = nil
            if state.busy == b then state.busy = nil end
            say(how and ('Popped %s.'):format(nm.name)
                or ('Could not confirm the pop of %s: no monster seen, and you still have its items.'):format(nm.name))
            note(nm, npc, how and ('%s after %d s'):format(how, waited))
            if state.refresh then state.refresh() end
        end
        coroutine.schedule(look, 1)
    end

    local function pop(nm, npc, stacks)
        local names, before = {}, {}
        for i, id in ipairs(nm.items) do names[i] = item_name(id); before[i] = anywhere(id) end
        local b = {npc = npc, job = {kind = 'abyssea_pop', label = nm.name}, key = 'abyssea', alive = os.time()}
        state.busy = b
        bags.protect(b, recipe_for(nm))
        last_pop = my_place() or {}
        windower.ffxi.run(false)
        say(('Trading %s to the ??? for %s.'):format(table.concat(names, ' + '), nm.name))
        send_trade_multi(npc, stacks)
        watch(b, nm, npc, before)
    end
    job_kinds.abyssea_pop = {
        recorded = function() return true end,
        menu = function(b)                       -- none was seen; if one comes, leave it without choosing
            coroutine.schedule(function()
                if state.busy ~= b then return end
                say(('The ??? opened a menu that was not expected (%d); closing it.'):format(b.menu.id))
                send_choice(0, 16384)
                finish(b)
            end, 0.5)
            return true
        end,
    }

    -- pop it with what the inventory holds, or move the rest there first (switch other_bags); false if the items are not there
    local function start(nm, npc)
        local stacks = stacks_for(nm)
        if not stacks and not bags.can_supply(recipe_for(nm), nm.name) then return false end
        if not bags.settled('the pop') then return true end
        if stacks then pop(nm, npc, stacks); return true end
        local b = {npc = npc, job = {kind = 'abyssea_pop', label = nm.name}, key = 'abyssea', alive = os.time()}
        state.busy = b
        last_pop = my_place() or {}              -- whatever happens, not again by itself before the player walks away
        bags.protect(b, recipe_for(nm))
        bags.fetch(recipe_for(nm), function(ok)
            if state.busy ~= b then return end
            state.busy = nil
            local now, got = nearest(), ok and stacks_for(nm)
            if not got then return say(('The items for %s did not all reach your inventory, so nothing was traded.'):format(nm.name)) end
            if not now or now.id ~= npc.id then return say(('The items for %s are in your inventory now, but its ??? is out of reach.'):format(nm.name)) end
            pop(nm, now, got)
        end)
        return true
    end

    -- once a second: the ??? of a picked monster, walked up to with its items in the bag
    local function tick()
        if os.time() < state.hold or state.busy or state.recording or state.paused or not settings.enabled then return end
        if not toggle_on('abyssea_pop') then return end
        local zone = here()
        if not zone then return end
        if last_pop then
            local me = my_place()
            if not me or not last_pop.x or (me.x - last_pop.x) ^ 2 + (me.y - last_pop.y) ^ 2 < REARM ^ 2 then return end
            last_pop = nil
        end
        local info, player = windower.ffxi.get_info(), windower.ffxi.get_player()
        if not info.logged_in or not player or player.status ~= 0 or info.menu_open or info.chat_open then return end
        for _, buff in pairs(player.buffs or {}) do if buff == WEAKNESS then return end end
        local npc = nearest()
        local nm = npc and monster_at(zone, npc)
        if not nm or not picked[nm.name] then return end
        start(nm, npc)
    end

    -- //ms pop [name]: picked or not, and whatever the switch says
    local function pop_now(text)
        local zone = here()
        if not zone then return say('//ms pop works in the nine Abyssea zones.') end
        if state.recording then return say('Recording is on: //ms record off first.') end
        if state.busy then return say('Busy; try again in a moment.') end
        local npc = nearest()
        if not npc then return say('No ??? within reach.') end
        local nm = monster_at(zone, npc)
        if text ~= '' then
            local hits = {}
            for _, n in ipairs(zone.nms) do if norm(n.name):find(text, 1, true) then hits[#hits + 1] = n end end
            if #hits ~= 1 then
                return say((#hits == 0 and 'No monster here popped with items matches "%s".' or 'More than one matches "%s".'):format(text))
            end
            if nm and nm ~= hits[1] then return say(('This is the ??? for %s, not %s.'):format(nm.name, hits[1].name)) end
            nm = hits[1]
        end
        if not nm then
            return say('This ??? is not one I know. If it is a pop that takes items: //ms pop <monster>.')
        end
        if start(nm, npc) then return end
        local names, others = {}, bags.others()
        for i, id in ipairs(nm.items) do
            names[i] = item_name(id) .. (count(id) < 1 and others[id] and (' (in your %s)'):format(others[id].where) or '')
        end
        say(('%s takes %s, and you do not have all of it in your inventory.%s'):format(nm.name, table.concat(names, ' + '),
            bags.on() and '' or ' To use your other bags too: //ms toggle other_bags on'))
    end

    return {list = list, pick = pick, find = find, tick = tick, pop_now = pop_now}
end
