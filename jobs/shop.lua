-- jobs/shop.lua: the Curio shop: buys the stock list one menu category at a time.
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there)
-- and takes back the names it returns.
return function(ms)
    local job_kinds, plan_order, say, send_choice = ms.job_kinds, ms.plan_order, ms.say, ms.send_choice
    local poke, settings, state = ms.poke, ms.settings, ms.state

    -- shop flow: one pass per category (menu option) that holds items we need.
    -- poke -> menu (0x034) -> choose category -> shop list (0x03C) -> buy (0x083)
    -- Both the menu and the shop list are suppressed, so no UI opens on screen.
    local shop_next_group

    local function arm_timeout(b, what)
        b.token = (b.token or 0) + 1
        local t = b.token
        coroutine.schedule(function()
            if state.busy == b and b.token == t then
                say(what .. ' Aborting. Re-run //ms record if this keeps happening.')
                state.busy = nil
            end
        end, 10)
    end

    local function shop_choose()
        local b = state.busy
        if not b or not b.group then return end
        send_choice(b.group.option)
        arm_timeout(b, 'Shop list never arrived.')
    end

    local function shop_buy()
        local b = state.busy
        if not b or not b.group then return end
        b.buying = true
        for _, it in ipairs(b.group.items) do
            local live = b.live[it.id]
            if not live then
                say(('%s is not in this shop list; skipped.'):format(it.name))
            else
                local stack = res.items[it.id].stack
                local left = it.qty
                while left > 0 do
                    local n = math.min(left, stack)
                    packets.inject(packets.new('outgoing', 0x083, {
                        ['Count'] = n, ['Shop Slot'] = live.slot,
                    }))
                    left = left - n
                    b.alive = os.time()
                    coroutine.sleep(settings.step_delay)
                end
                say(('Requested %dx %s.'):format(it.qty, it.name))
            end
        end
        coroutine.sleep(1)
        if state.busy == b then shop_next_group() end
    end

    shop_next_group = function()
        local b = state.busy
        if not b then return end
        local g = table.remove(b.groups, 1)
        if not g then
            say('Restock finished.')
            state.busy = nil
            return
        end
        b.group, b.menu, b.live, b.buying = g, nil, {}, false
        poke(b)
        arm_timeout(b, 'Shop did not respond.')
    end


    -- the Curio shop: buys the stock list, one menu category at a time (see "shop flow")
    job_kinds.shop = {
        recorded = function(entry) return entry.catalog ~= nil end,
        needed = function(entry) return #plan_order(entry).items > 0 end,
        start = function(entry, npc, job, key)
            local plan = plan_order(entry)
            for _, s in ipairs(plan.skipped) do say('Skipped: ' .. s) end
            if plan.blocked then
                state.paused = true
                say(('Order cancelled: needs %d free slot(s), only %d free. Make space, then //ms resume.')
                    :format(plan.slots, plan.free))
                return
            end
            local groups, by, parts = {}, {}, {}
            for _, it in ipairs(plan.items) do
                local g = by[it.option]
                if not g then
                    g = {option = it.option, items = {}}
                    by[it.option] = g
                    groups[#groups + 1] = g
                end
                g.items[#g.items + 1] = it
                parts[#parts + 1] = ('%dx %s'):format(it.qty, it.name)
            end
            table.sort(groups, function(a, b) return a.option < b.option end)
            say(('Buying %s for about %d gil. Hold still for a moment.')
                :format(table.concat(parts, ', '), plan.gil))
            windower.ffxi.run(false)
            state.busy = {npc = npc, job = job, entry = entry, key = key, shop = true, groups = groups, token = 0}
            shop_next_group()
        end,
    }

    return {shop_choose = shop_choose, shop_buy = shop_buy}
end
