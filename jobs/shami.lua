-- jobs/shami.lua: Shami: deposits seals and crests, and buys the chosen orbs with the stored balances.
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there)
-- and takes back the names it returns.
return function(ms)
    local char_name, decline, held_count, item_id = ms.char_name, ms.decline, ms.held_count, ms.item_id
    local job_kinds, last_try, orb_data, say, warned = ms.job_kinds, ms.last_try, ms.orb_data, ms.say, ms.warned
    local tradable = ms.tradable

    -- Shami: deposit seals and crests, buy designated orbs with the stored balances
    local seal_balances = {}   -- [character] = {Beastmen's, Kindred's, Kindred's Crest, High, Sacred}

    -- see orb_data.lua for how the balances are packed into the menu parameters
    local function decode_seals(params)
        return {params[1] % 65536, math.floor(params[1] / 65536),
                params[2] % 65536, math.floor(params[2] / 65536), params[3] % 65536}
    end

    local seal_item_ids
    local function seal_ids()
        if not seal_item_ids then
            seal_item_ids = {}
            for _, name in ipairs(orb_data.stores) do
                local id = item_id(name)
                if id then seal_item_ids[id] = true end
            end
        end
        return seal_item_ids
    end

    -- inventory stacks of seals and crests, up to the 8 slots one trade can hold
    local function deposit_stacks()
        local stacks, ids = {}, seal_ids()
        local bag = windower.ffxi.get_items(0)
        for i = 1, bag.max do
            local it = bag[i]
            if it and ids[it.id] and it.count > 0 and tradable(it) then
                stacks[#stacks + 1] = {slot = i, count = it.count}
                if #stacks == 8 then break end
            end
        end
        return stacks
    end

    local function send_trade_multi(npc, stacks)
        local fields = {['Target'] = npc.id, ['Target Index'] = npc.index, ['Number of Items'] = #stacks}
        for i, st in ipairs(stacks) do
            fields['Item Count ' .. i] = st.count
            fields['Item Index ' .. i] = st.slot
        end
        packets.inject(packets.new('outgoing', 0x036, fields))
    end

    -- Shami: hand over every stack of seals and crests in one trade
    job_kinds.seal_deposit = {
        needed = function() return #deposit_stacks() > 0 end,
        open = function(b)
            local stacks = deposit_stacks()
            b.deposit_n = #stacks
            say(('Depositing %d stack(s) of seals and crests with %s. Hold still for a moment.'):format(#stacks, b.npc.name))
            send_trade_multi(b.npc, stacks)
        end,
        after = function(b)
            local key, dep_n = b.key, b.deposit_n
            if not dep_n then return end
            coroutine.sleep(2)
            local left = #deposit_stacks()
            seal_balances[char_name()] = nil   -- the stored balances changed: re-read them at the next visit
            for k in pairs(last_try) do
                if k:find('^Shami:') and k ~= key then last_try[k] = nil end
            end
            if left > 0 and left < dep_n then last_try[key] = 0 end   -- more stacks waiting: go again
            say(left < dep_n and 'Deposit done.' or 'The deposit does not seem to have gone through.')
        end,
    }

    -- one designated orb from Shami, paid from the stored balances
    job_kinds.orb = {
        needed = function(_, job)
            local id = item_id(job.name)
            if not id then
                if not warned[job.name] then warned[job.name] = true; say('Unknown orb name: ' .. job.name) end
                return false
            end
            if held_count(id) > 0 then return false end          -- orbs are Rare/Ex: one at a time
            local bal = seal_balances[char_name()]
            return not bal or bal[job.orb.store] >= job.orb.cost  -- balances are learned at the first visit
        end,
        -- Shami's menu carries the stored balances: read them, and do not try what we cannot pay
        menu = function(b)
            local o = b.job.orb
            local bal = decode_seals(b.menu.params)
            seal_balances[char_name()] = bal
            if bal[o.store] >= o.cost then return false end
            say(('Not enough stored %ss for %s (have %d, need %d).'):format(
                orb_data.stores[o.store], o.name, bal[o.store], o.cost))
            decline(b)
            return true
        end,
        after = function(b, replayed)
            if not replayed then return end
            local job = b.job
            coroutine.sleep(2)
            local id = item_id(job.name)
            if id and held_count(id) > 0 then
                local bal = seal_balances[char_name()]
                if bal then bal[job.orb.store] = bal[job.orb.store] - job.orb.cost end
                say('Bought ' .. job.name .. '.')
            else
                say(job.name .. ' did not arrive. Try //ms why, or record it with //ms record.')
            end
        end,
    }

    return {seal_balances = seal_balances, send_trade_multi = send_trade_multi}
end
