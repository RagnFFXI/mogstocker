-- jobs/bags.lua: items in the bags that open anywhere (satchel, sack, case): how many are there, and moving what a trade is
-- short of into the inventory, because the game only trades from there. Switch other_bags, off by default; with it off the
-- window still says where the items are, but nothing is moved.
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there).
--
-- The move is Windower's own windower.ffxi.get_item(bag, slot, count), as its craft addon uses it (there with whole stacks).
-- Other addons move items too (Steward sorts the bags whenever the player stands idle), so:
--   * settled(): no trade starts until nobody else has moved an item for QUIET seconds;
--   * protect(): while a trade is under way, another addon's move of one of its items out of the inventory is blocked.
--     Only moves marked as injected: what the player moves by hand always goes through.
--
-- A recipe here is a list of {item id, how many}. Safe, storage and locker only open in a Mog House; wardrobes hold gear.
return function(ms)
    local res, say, state, toggle_on, tradable = ms.res, ms.say, ms.state, ms.toggle_on, ms.tradable

    local BAGS = {{id = 6, name = 'sack'}, {id = 5, name = 'satchel'}, {id = 7, name = 'case'}}
    local QUIET = 3                              -- Steward's moves are 0.6 to 3 seconds apart
    local PATIENCE = 6                           -- seconds to wait for moved items to arrive (a visit times out after 15)

    local function on() return toggle_on('other_bags') == true end

    local function each_item(bag_id, f)
        local bag = windower.ffxi.get_items(bag_id)
        if not bag or bag.enabled == false then return end
        for i = 1, bag.max or 0 do
            local it = bag[i]
            if it and it.id ~= 0 and it.count > 0 and tradable(it) then f(i, it) end
        end
    end

    local function carried(id)
        local n = 0
        each_item(0, function(_, it) if it.id == id then n = n + it.count end end)
        return n
    end

    -- [item id] = {n = how many in the other bags, where = 'sack' or 'sack, case'}
    local function others()
        local t = {}
        for _, b in ipairs(BAGS) do
            local here = {}
            each_item(b.id, function(_, it) here[it.id] = (here[it.id] or 0) + it.count end)
            for id, n in pairs(here) do
                local o = t[id]
                t[id] = {n = n + (o and o.n or 0), where = o and o.where .. ', ' .. b.name or b.name}
            end
        end
        return t
    end

    -- what to move so the inventory holds the recipe: {{bag, slot, id, count}, ...}, biggest stacks first; nil if it is not
    -- all there. Second result true: it is all there, but the inventory has too few free slots (one per move).
    local function plan(recipe)
        local moves = {}
        for _, r in ipairs(recipe) do
            local need = r[2] - carried(r[1])
            if need > 0 then
                local found = {}
                for k, b in ipairs(BAGS) do
                    each_item(b.id, function(i, it)
                        if it.id == r[1] then found[#found + 1] = {bag = b, slot = i, id = it.id, count = it.count, order = k * 100 + i} end
                    end)
                end
                table.sort(found, function(x, y)
                    if x.count ~= y.count then return x.count > y.count end
                    return x.order < y.order
                end)
                for _, f in ipairs(found) do
                    if need > 0 then
                        f.count = math.min(need, f.count)
                        need = need - f.count
                        moves[#moves + 1] = f
                    end
                end
                if need > 0 then return nil end
            end
        end
        local inv = windower.ffxi.get_items(0) or {}
        if (inv.max or 0) - (inv.count or 0) < #moves then return nil, true end
        return moves
    end

    -- can the other bags supply it now? False with the switch off. A full inventory is said, at most every five minutes.
    local warned = 0
    local function can_supply(recipe, what)
        if not on() then return false end
        local moves, full = plan(recipe)
        if full and os.time() - warned >= 300 then
            warned = os.time()
            say(('The items for %s are in your other bags, but your inventory has no room for them.'):format(what))
        end
        return moves ~= nil
    end

    local ours = {}                              -- ['bag:slot'] = when we asked for a move out of it
    local other_move, told = -QUIET, -60         -- os.clock() of the last move that was not ours; when the player was told
    local guarded                                -- {visit, ids = {[item id] = true}}

    local function protect(visit, recipe)
        local ids = {}
        for _, r in ipairs(recipe) do ids[r[1]] = true end
        guarded = {visit = visit, ids = ids}
    end

    -- true when the bags have been left alone long enough; if not, the player is told why the trade waits (once a minute)
    local function settled(what)
        local now = os.clock()
        if now - other_move >= QUIET then return true end
        if now - told >= 60 then
            told = now
            say(('Something else is moving items between your bags; %s waits until it is done.'):format(what))
        end
        return false
    end

    -- every move the game is asked for (0x029), whoever asked. Returns true to block it.
    local function moving(p, injected)
        local bag, slot = p['Bag'], p['Current Index']
        local key = tostring(bag) .. ':' .. tostring(slot)
        if ours[key] and os.clock() - ours[key] < 2 then ours[key] = nil; return false end
        other_move = os.clock()
        if not injected or bag ~= 0 or not guarded or state.busy ~= guarded.visit then return false end
        local it = (windower.ffxi.get_items(0) or {})[slot]
        if not it or not guarded.ids[it.id] then return false end
        if not guarded.said then
            guarded.said = true
            local item = res.items[it.id]
            say(('Kept %s in your inventory: another addon wanted to put it away during the trade.'):format(item and item.en or 'an item'))
        end
        return true
    end

    -- move what is missing, then call done(true) once it has arrived, or done(false) after PATIENCE seconds
    local function fetch(recipe, done)
        coroutine.schedule(function()
            local function complete()
                for _, r in ipairs(recipe) do if carried(r[1]) < r[2] then return false end end
                return true
            end
            for _, m in ipairs(plan(recipe) or {}) do
                local item, there = res.items[m.id], (windower.ffxi.get_items(m.bag.id) or {})[m.slot]
                if there and there.id == m.id then       -- the player may have sorted that bag since
                    say(('Moving %d %s from your %s.'):format(m.count, item and item.en or 'item ' .. m.id, m.bag.name))
                    ours[m.bag.id .. ':' .. m.slot] = os.clock()
                    windower.ffxi.get_item(m.bag.id, m.slot, m.count)
                    coroutine.sleep(0.5)
                end
            end
            local waited = 0
            while not complete() and waited < PATIENCE do
                coroutine.sleep(0.5)
                waited = waited + 0.5
            end
            if state.refresh then state.refresh() end
            done(complete())
        end, 0)
    end

    return {on = on, others = others, can_supply = can_supply, fetch = fetch, protect = protect, settled = settled, moving = moving}
end
