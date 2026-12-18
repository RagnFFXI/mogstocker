-- jobs/abyssea.lua: Abyssea pops that take items: which monsters the player picked, whether their items are held, and the
-- pop itself: by //ms pop, or by walking up to the ??? of a picked monster (switch abyssea_pop, off by default).
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there).
--
-- Recorded 2026-12-17 in Abyssea - Misareaux: one item traded to a ??? (an ordinary 0x036 trade), no menu and no event, and
-- the player was fighting 4 seconds later. Not recorded: a trade of several items, and a wrong item. Every ??? has the same
-- name; which one it is comes from its x position (abyssea_data.lua), as SirPopAlot does it.
return function(ms)
    local abyssea_data, geas, norm, res = ms.abyssea_data, ms.geas, ms.norm, ms.res
    local saved_path, store = ms.saved_path, ms.store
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
        local zones = {}
        for i, z in ipairs(abyssea_data) do
            local zone = {zone = z.zone, id = z.id, n = #z.nms, picked = 0, ready = 0, nms = {}}
            for j, nm in ipairs(z.nms) do
                local lacking, names = {}, {}
                for k, id in ipairs(nm.items) do
                    names[k] = item_name(id)
                    if (items[id] or 0) < 1 then lacking[#lacking + 1] = names[k] end
                end
                local ready, on = #lacking == 0, picked[nm.name] == true
                local short = ready and 'ready' or 'needs ' .. lacking[1] .. (#lacking > 1 and (' +%d'):format(#lacking - 1) or '')
                zone.nms[j] = {name = nm.name, at = nm.at, picked = on, state = ready and 'ready' or 'missing', text = short,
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
    local function count(id) return (geas.held())[id] or 0 end

    local function my_place()
        local me = windower.ffxi.get_mob_by_target and windower.ffxi.get_mob_by_target('me')
        return me and {x = me.x, y = me.y}
    end
    local last_pop                               -- where the player stood at the last pop: {x, y}
    windower.register_event('zone change', function() last_pop = nil end)

    local function note(nm, npc, ok)             -- pops.log: to check the positions and the items against the table
        local f = io.open(windower.addon_path .. 'pops.log', 'a')
        if not f then return end
        f:write(('%s %s %s %s table x=%s ???: index=%s x=%.1f y=%.1f z=%.1f\n'):format(os.date('%Y-%m-%d %H:%M:%S'),
            ok and 'popped' or 'not taken', tostring(zone_name()), nm.name, tostring(nm.x), tostring(npc.index),
            npc.x or 0, npc.y or 0, npc.z or 0))
        f:close()
    end

    local function pop(nm, npc, stacks)
        local names, before = {}, {}
        for i, id in ipairs(nm.items) do names[i] = item_name(id); before[i] = count(id) end
        local b = {npc = npc, job = {kind = 'abyssea_pop', label = nm.name}, key = 'abyssea', alive = os.time()}
        state.busy = b
        last_pop = my_place() or {}
        windower.ffxi.run(false)
        say(('Trading %s to the ??? for %s.'):format(table.concat(names, ' + '), nm.name))
        send_trade_multi(npc, stacks)
        coroutine.schedule(function()
            if state.busy ~= b or b.menu then return end
            state.busy = nil
            local taken = true
            for i, id in ipairs(nm.items) do if count(id) >= before[i] then taken = false end end
            say(taken and ('Popped %s.'):format(nm.name)
                or ('The ??? did not take the items for %s. You still have them.'):format(nm.name))
            note(nm, npc, taken)
            if state.refresh then state.refresh() end
        end, 5)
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
        local stacks = stacks_for(nm)
        if stacks then pop(nm, npc, stacks) end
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
        local stacks = stacks_for(nm)
        if not stacks then
            local names = {}
            for i, id in ipairs(nm.items) do names[i] = item_name(id) end
            return say(('%s takes %s, and you do not have all of it in your inventory.'):format(nm.name, table.concat(names, ' + ')))
        end
        pop(nm, npc, stacks)
    end

    return {list = list, pick = pick, find = find, tick = tick, pop_now = pop_now}
end
