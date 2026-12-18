-- jobs/geas.lua: Geas Fete: which monsters the player picked, what is held or missing for each one's key item, the trades
-- for those key items, and the Radialens. Part of Mog Stocker: mogstocker.lua loads it with a table of the names below
-- (see "the jobs" there). What was recorded, and what was not, is at the top of geas_data.lua. Both switches start off.
--
-- Radialens, recorded with all three NPCs on 2026-12-16 (menu 9701): options 14, 8, 9, 3, then 2308 buys it (key item 3031 came at
-- once), all automated; then option 0 with unknown1 = 16384 closes the menu. Menu parameter 2 = silt held (10382369 before,
-- 10372369 after). Not recorded: the Tribulens (two other addons use option 4), so it is not bought.
return function(ms)
    local geas_data, norm, res, saved_path = ms.geas_data, ms.norm, ms.res, ms.saved_path
    local bags, store, tradable = ms.bags, ms.store, ms.tradable
    local finish, job_kinds, last_try, say = ms.finish, ms.job_kinds, ms.last_try, ms.say
    local send_choice, send_trade_multi, state = ms.send_choice, ms.send_trade_multi, ms.state

    local TRIBULENS, RADIALENS = 2894, 3031
    local path = saved_path('geas.lua')
    local picked = store.load(path)              -- [key item id] = true
    local function save() store.save(path, picked, {header = '-- Geas Fete monsters picked: [key item id] = true'}) end

    local function item_name(id) return res.items[id] and res.items[id].en or ('item ' .. id) end

    -- what is held right now: tradable items in the inventory (trades come from there), and key items
    local function held()
        local items, kis = {}, {}
        local bag = windower.ffxi.get_items(0) or {}
        for i = 1, bag.max or 0 do
            local it = bag[i]
            if it and it.id ~= 0 and tradable(it) then items[it.id] = (items[it.id] or 0) + it.count end
        end
        for _, id in pairs(windower.ffxi.get_key_items() or {}) do kis[id] = true end
        return items, kis
    end

    -- 'held' (the key item), 'ready' (the items for it) or 'missing', and a text saying what
    -- `others` = what the other bags hold (jobs/bags.lua); it counts as held only while its switch is on
    local function status(zone, tier, nm, items, kis, others)
        local use = bags.on()
        local function extra(id) return others[id] and others[id].n or 0 end
        if kis[nm.ki] then return 'held', 'key item held' end
        if tier.shared then
            for _, s in ipairs(zone.shared) do
                if (items[s[1]] or 0) >= s[2] then return 'ready', ('ready: %d %s'):format(s[2], item_name(s[1])) end
            end
            for _, s in ipairs(use and zone.shared or {}) do
                if (items[s[1]] or 0) + extra(s[1]) >= s[2] then
                    return 'ready', ('ready: %d %s (%s)'):format(s[2], item_name(s[1]), others[s[1]].where)
                end
            end
            return 'missing', 'needs a shared item'
        end
        local lacking, first, reachable = {}, nil, use
        for _, s in ipairs(nm.items) do
            local have = items[s[1]] or 0        -- held and wanted, not the difference: 'needs 1' read as a recipe of one
            if have < s[2] then
                local more = extra(s[1])         -- (+258) = in the other bags
                first = first or ('%s %d of %d'):format(item_name(s[1]), have, s[2])
                lacking[#lacking + 1] = ('%s %d of %d%s'):format(item_name(s[1]), have, s[2], more > 0 and (' (+%d)'):format(more) or '')
                if have + more < s[2] then reachable = false end
            end
        end
        if #lacking == 0 then return 'ready', 'ready to trade' end
        if reachable then return 'ready', 'ready (other bags)' end
        return 'missing', #lacking > 1 and ('%s +%d more'):format(first, #lacking - 1) or lacking[1],
            table.concat(lacking, ', ')
    end

    -- the menu a trade for this monster opens, and the option that picks it; nothing if it was never recorded
    local function choice(tier, nm)
        if nm.choice then return nm.menu, nm.choice * 256 end
        if tier.choose then return 9702, (nm.ki - tier.choose) * 256 end
    end

    -- everything the window and //ms geas show: the zones, their tiers and monsters, as they are now
    local function list()
        local items, kis = held()
        local others = bags.others()
        local function where(id) return others[id] and ('+%d %s'):format(others[id].n, others[id].where) end
        local zones = {}
        for i, z in ipairs(geas_data) do
            local zone = {zone = z.zone, npc = z.npc, at = z.at, n = 0, picked = 0, ready = 0, held = 0, shared = {}, tiers = {}}
            for j, s in ipairs(z.shared) do
                zone.shared[j] = {name = item_name(s[1]), need = s[2], have = items[s[1]] or 0, more = where(s[1])}
            end
            for j, t in ipairs(z.tiers) do
                local tier = {name = t.name, shared = t.shared, by_hand = t.asks and not choice(t, t.nms[1]), nms = {}, picked = 0}
                for k, nm in ipairs(t.nms) do
                    local state, short, full = status(z, t, nm, items, kis, others)
                    local on = picked[nm.ki] == true
                    local each                   -- still to gather, and several items: the window lists them once ticked
                    local away = false           -- some of what is short is in another bag: say where, even for one item
                    for _, s in ipairs(not t.shared and nm.items or {}) do
                        if (items[s[1]] or 0) < s[2] and others[s[1]] then away = true end
                    end
                    if state ~= 'held' and not t.shared and (away or state == 'missing' and #nm.items > 1) then
                        each = {}
                        for m, s in ipairs(nm.items) do each[m] = {name = item_name(s[1]), need = s[2], have = items[s[1]] or 0, more = where(s[1])} end
                    end
                    tier.nms[k] = {ki = nm.ki, name = nm.name, picked = on, state = state, text = short, full = full or short, items = each}
                    zone.n = zone.n + 1
                    if on then
                        tier.picked, zone.picked = tier.picked + 1, zone.picked + 1
                        if state ~= 'missing' then zone[state] = zone[state] + 1 end
                    end
                end
                zone.tiers[j] = tier
            end
            zones[i] = zone
        end
        local lens = kis[RADIALENS] and 'Radialens' or kis[TRIBULENS] and 'Tribulens' or nil
        return zones, lens
    end

    -- pick or drop monsters. nms = a list of {ki = ...} (the window's rows)
    local function pick(nms, on)
        for _, nm in ipairs(nms) do picked[nm.ki] = on or nil end
        save()
    end

    -- the monsters a typed word means: 'all', a zone, or part of a monster's name
    local function find(text)
        local hits = {}
        for _, z in ipairs(geas_data) do
            local whole = text == 'all' or norm(z.zone):gsub('[^%a]', ''):find((text:gsub('[^%a]', '')), 1, true) ~= nil
            for _, t in ipairs(z.tiers) do
                for _, nm in ipairs(t.nms) do
                    if whole or norm(nm.name):find(text, 1, true) then hits[#hits + 1] = nm end
                end
            end
        end
        return hits
    end

    ------------------------------------------------------------------
    -- the trades
    ------------------------------------------------------------------
    local RETRY = 900
    local failed = {}                            -- [key item id] = when a trade for it did not work
    local unanswered = {}                        -- [key item id] = true: one trade for it got no answer
    windower.register_event('zone change', function() failed, unanswered = {}, {} end)

    local function has(ki)
        for _, id in pairs(windower.ffxi.get_key_items() or {}) do if id == ki then return true end end
        return false
    end
    local function wait_for(ki, seconds)
        for _ = 1, seconds do
            if has(ki) then return true end
            coroutine.sleep(1)
        end
        return has(ki)
    end

    -- the bag slots to hand over for a recipe, exactly as many as it takes; nil if the inventory falls short
    local function stacks_for(recipe)
        local bag, stacks = windower.ffxi.get_items(0) or {}, {}
        for _, r in ipairs(recipe) do
            local need = r[2]
            for i = 1, bag.max or 0 do
                local it = bag[i]
                if need > 0 and it and it.id == r[1] and it.count > 0 and tradable(it) then
                    local n = math.min(need, it.count)
                    stacks[#stacks + 1] = {slot = i, count = n}
                    need = need - n
                end
            end
            if need > 0 then return nil end
        end
        return #stacks <= 8 and stacks or nil
    end

    -- the first picked monster of this zone, in list order, whose key item is missing and whose items are held
    local function next_pop(zone_name)
        for _, z in ipairs(geas_data) do
            if z.zone == zone_name then
                for _, t in ipairs(z.tiers) do
                    if not t.asks or choice(t, t.nms[1]) then
                        for _, nm in ipairs(t.nms) do
                            if picked[nm.ki] and not has(nm.ki) and os.time() - (failed[nm.ki] or 0) >= RETRY then
                                local recipes = {nm.items}
                                if t.shared then
                                    recipes = {}
                                    for i, s in ipairs(z.shared) do recipes[i] = {s} end
                                end
                                for _, recipe in ipairs(recipes) do
                                    local stacks = stacks_for(recipe)
                                    if stacks then return {nm = nm, tier = t, recipe = recipe, stacks = stacks} end
                                end
                                for _, recipe in ipairs(recipes) do      -- or with what the other bags hold
                                    if bags.can_supply(recipe, nm.name) then return {nm = nm, tier = t, recipe = recipe} end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    local function result(b)
        local nm = b.pop.nm
        if wait_for(nm.ki, 4) then
            unanswered[nm.ki] = nil
            say(('Got the key item for %s.'):format(nm.name))
            last_try[b.key] = 0                  -- the next one right away
            coroutine.sleep(1)
        elseif not b.menu and not unanswered[nm.ki] then
            -- Neither a menu nor the key item: the trade may just have been lost (seen once, 2026-12-16 14:41, and the same
            -- trade worked the next day). One more try is safe even if the first was only slow: the NPC refuses a trade
            -- for a key item already held (seen by the player with Dremi), and so does next_pop.
            unanswered[nm.ki] = true
            failed[nm.ki] = os.time() - RETRY + 10
            last_try[b.key] = 0
            say(('No answer from %s about %s. Trying once more in a few seconds.'):format(b.npc.name, nm.name))
        else
            failed[nm.ki] = os.time()
            unanswered[nm.ki] = nil
            last_try[b.key] = 0
            say(('%s did not give the key item for %s. Not trying it again for now. You may have to beat another '
                .. 'monster first; if not, please send a //ms record of the trade.'):format(b.npc.name, nm.name))
        end
        if state.refresh then state.refresh() end
        finish(b)
    end

    local function trade(b)
        local words = {}
        for i, r in ipairs(b.pop.recipe) do words[i] = ('%d %s'):format(r[2], item_name(r[1])) end
        say(('Trading %s to %s for %s. Hold still for a moment.'):format(table.concat(words, ' + '), b.npc.name, b.pop.nm.name))
        send_trade_multi(b.npc, b.pop.stacks)
        coroutine.schedule(function()        -- no menu: the key item came at once, or he refused
            if state.busy == b and not b.menu then result(b) end
        end, 3)
    end

    job_kinds.geas_pop = {
        recorded = function() return true end,
        needed = function(entry) return next_pop(entry.zones[1]) ~= nil and bags.settled('the trade') end,
        open = function(b)
            b.pop = next_pop(b.entry.zones[1])
            bags.protect(b, b.pop.recipe)
            if b.pop.stacks then return trade(b) end
            bags.fetch(b.pop.recipe, function(ok)
                if state.busy ~= b then return end
                b.pop.stacks = ok and stacks_for(b.pop.recipe) or nil
                if b.pop.stacks then return trade(b) end
                failed[b.pop.nm.ki] = os.time()
                say(('The items for %s did not all reach your inventory, so nothing was traded.'):format(b.pop.nm.name))
                finish(b)
            end)
        end,
        menu = function(b)
            coroutine.schedule(function()
                if state.busy ~= b then return end
                local menu, option = choice(b.pop.tier, b.pop.nm)
                if menu == b.menu.id then
                    send_choice(option)
                else                             -- not a menu we know: leave it without choosing
                    say(('%s opened a menu that was not expected (%d); closing it.'):format(b.npc.name, b.menu.id))
                    send_choice(0, 16384)
                end
                result(b)
            end, 0.5)
            return true
        end,
    }

    ------------------------------------------------------------------
    -- the Radialens
    ------------------------------------------------------------------
    job_kinds.radialens = {
        needed = function() return not has(RADIALENS) end,
        menu = function(b)
            local silt = b.menu.params[2]
            if silt >= b.job.cost then return false end
            say(('Not enough silt for a Radialens (have %d, need %d).'):format(silt, b.job.cost))
            coroutine.schedule(function()
                if state.busy == b then send_choice(0, 16384); finish(b) end
            end, 0.3)
            return true
        end,
        after = function(b)
            if wait_for(RADIALENS, 4) then
                say(('Radialens bought for %d silt (%d left). It lasts one hour, or until you leave the zone.'):format(
                    b.job.cost, b.menu.params[2] - b.job.cost))
            else
                say('The Radialens did not arrive. Please send a //ms record of buying one by hand.')
            end
        end,
    }

    return {list = list, pick = pick, find = find, held = held}
end
