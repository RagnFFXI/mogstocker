-- jobs/greyson.lua: Greyson (Lower Jeuno, G-11): hands him Silver Vouchers, buys the five a month he sells, and trades
-- him a spent Mars or Venus Orb. Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see
-- "the jobs" there). Everything here starts switched off (spending.lua).
--
-- From the recording of 2026-12-15 (NPC id 17781000, index 264):
--   * Talking to him opens menu 20084. Its parameters: 1 = vouchers he holds, 2 = bought this month, 3 = your gil.
--     Read over four visits: 0, 0, 30717526; then (option 3) 1, 1, 30617526; then (option 4, and 7 traded) 13, 5.
--   * Option 3 bought one (100,000 gil) straight into his store. Option 4 bought the four that were left; what it does
--     with another number left is not known, so only option 3 is used, once per voucher, and the gil is checked.
--   * Trading vouchers (one stack, then two stacks at once) opens menu 20085, closed with option 0; its parameter 1
--     is the new total.
--   * A fresh Mars Orb was refused with a line of dialogue and no menu, and stayed in the bag. The spent one was
--     taken, also without a menu. The spent orb had the same id, status and (empty) extra data as the fresh one, so
--     the bag cannot tell them apart: it is simply offered, at most once after each zone change.
-- Not recorded: getting a new orb (Mars 6 vouchers, Venus 10, says the player), and trading a spent Venus Orb.
return function(ms)
    local char_name, decline, find_item, item_id = ms.char_name, ms.decline, ms.find_item, ms.item_id
    local job_kinds, last_try, poke, say = ms.job_kinds, ms.last_try, ms.poke, ms.say
    local saved_path, send_trade, send_trade_multi = ms.saved_path, ms.send_trade, ms.send_trade_multi
    local state, store, tradable = ms.state, ms.store, ms.tradable

    local PRICE, PER_MONTH = 100000, 5

    -- all_rec[character] = {bought = this month, month = 'YYYY-MM' (Japan), at = unix time it was read}
    local path = saved_path('vouchers.lua')
    local all_rec = store.load(path)
    local function japan_month() return os.date('!%Y-%m', os.time() + 9 * 3600) end
    local function set_bought(n)
        all_rec[char_name()] = {bought = n, month = japan_month(), at = os.time()}
        store.save(path, all_rec, {header = '-- per character: Silver Vouchers bought from Greyson this month'})
    end
    -- All five bought: do not ask again before the month changes in Japan. When exactly he starts over is not known,
    -- so if he still says five after that, look again a week later.
    local function month_done()
        local r = all_rec[char_name()]
        return r ~= nil and r.bought >= PER_MONTH and r.month == japan_month() and os.time() - r.at < 7 * 86400
    end

    local function voucher_stacks()
        local stacks, id, bag = {}, item_id('Silver Voucher'), windower.ffxi.get_items(0)
        for i = 1, bag.max do
            local it = bag[i]
            if it and id and it.id == id and it.count > 0 and tradable(it) and #stacks < 8 then
                stacks[#stacks + 1] = {slot = i, count = it.count}
            end
        end
        return stacks
    end

    job_kinds.voucher_store = {
        needed = function() return #voucher_stacks() > 0 end,
        open = function(b)
            local stacks, n = voucher_stacks(), 0
            for _, s in ipairs(stacks) do n = n + s.count end
            b.handed = n
            say(('Handing %d Silver Voucher(s) to %s. Hold still for a moment.'):format(n, b.npc.name))
            send_trade_multi(b.npc, stacks)
        end,
        after = function(b) say(('%s now holds %d Silver Vouchers for you.'):format(b.npc.name, b.menu.params[1])) end,
    }

    local function gil() return (windower.ffxi.get_items() or {}).gil or 0 end
    job_kinds.voucher_buy = {
        needed = function() return not month_done() and gil() >= PRICE end,
        open = function(b)
            say(('Buying a Silver Voucher from %s. Hold still for a moment.'):format(b.npc.name))
            poke(b)
        end,
        -- his menu says how many were bought this month: stop there when that is all of them
        menu = function(b)
            b.bought, b.gil = b.menu.params[2], gil()
            set_bought(b.bought)
            if b.bought < PER_MONTH then return false end
            say(('All %d Silver Vouchers for this month are bought. %s holds %d for you.'):format(
                PER_MONTH, b.npc.name, b.menu.params[1]))
            decline(b)
            return true
        end,
        after = function(b)
            coroutine.sleep(2)
            local spent = b.gil - gil()
            if spent == PRICE then
                set_bought(b.bought + 1)
                say(('Bought a Silver Voucher for 100,000 gil (%d of %d this month).'):format(b.bought + 1, PER_MONTH))
                last_try[b.key] = 0                      -- the next one right away
            else
                say(('The purchase did not go as recorded (%d gil spent). Not trying again for now; please send a '
                    .. '//ms record of it.'):format(spent))
            end
        end,
    }

    -- refused[orb name] = he did not take it since the last zone change (an orb is used up in a battlefield, so there
    -- is a zone change before it can be spent)
    local refused = {}
    windower.register_event('zone change', function() refused = {} end)
    local function spent_orb(job)
        for _, name in ipairs(job.names) do
            if not refused[name] then
                local slot = find_item(name)
                if slot then return name, slot end
            end
        end
    end
    job_kinds.spent_orb = {
        needed = function(_, job) return spent_orb(job) ~= nil end,
        open = function(b)
            local name, slot = spent_orb(b.job)
            refused[name] = true                         -- one offer, whatever comes of it
            send_trade(b.npc, slot, 1)
            coroutine.schedule(function()                -- no menu comes, taken or not
                if state.busy ~= b or b.menu then return end
                state.busy = nil
                if find_item(name) then
                    say(('%s did not take your %s: it is not spent yet. You still have it.'):format(b.npc.name, name))
                else
                    say(('Traded your spent %s to %s.'):format(name, b.npc.name))
                end
            end, 4)
        end,
    }
end
