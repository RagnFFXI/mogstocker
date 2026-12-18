-- mogstocker_events.lua: the game events the addon listens to. The once-a-second tick that drives every job,
-- the incoming packets (the NPC's menu and shop list during a visit, Records of Eminence, key item updates), the
-- outgoing ones (an objective set by hand for //ms unm learn), and record mode (//ms record), which writes both
-- to record.log.
-- Part of Mog Stocker: mogstocker.lua loads it last, once everything it calls exists, with a table of the names
-- below. It returns nothing; registering the events is all it does.
return function(ms)
    local char_name, click_tick, ki_count, kind_of = ms.char_name, ms.click_tick, ms.ki_count, ms.kind_of
    local observe_timer_kis, run_steps, say = ms.observe_timer_kis, ms.run_steps, ms.say
    local send_choice, send_poke, shop_buy, shop_choose = ms.send_choice, ms.send_poke, ms.shop_buy, ms.shop_choose
    local state, tick, timer_reminders, timer_reported = ms.state, ms.tick, ms.timer_reminders, ms.timer_reported
    local u32, unm, unm_tick, zone_name = ms.u32, ms.unm, ms.unm_tick, ms.zone_name
    local foes, res, roe_tick = ms.foes, ms.res, ms.roe_tick

    -- once a second: start a visit if one is needed, click a Limbus "???", keep Unity NM objectives, remind of timers
    local parts = {{'NPC visits', tick}, {'the Limbus click', click_tick}, {'Unity NMs', unm_tick},
                   {'Ambuscade primers', roe_tick}, {'Peculiar Foes', foes.tick}, {'Abyssea pops', ms.abyssea_tick}, {'timer reminders', timer_reminders}}
    local reported = {}
    local last = 0
    windower.register_event('prerender', function()
        local now = os.clock()
        if now - last < 1 then return end
        last = now
        for _, part in ipairs(parts) do
            -- each on its own, so an error in one does not stop the ones after it; the same error is said once
            local ok, err = pcall(part[2])
            if not ok and reported[part[1]] ~= err then
                reported[part[1]] = err
                say(('Error in %s (the rest keeps running): %s'):format(part[1], tostring(err)))
            end
        end
    end)

    local function log(dir, id, data)
        local f = io.open(windower.addon_path .. 'record.log', 'a')
        if not f then return end
        local p, parts = packets.parse(dir, data), {}
        if p then
            for k, v in pairs(p) do
                if type(v) ~= 'table' then parts[#parts + 1] = k .. '=' .. tostring(v) end
            end
        end
        f:write(('%s %s 0x%03X zone=%s %s\n    %s\n'):format(
            os.date('%H:%M:%S'), dir, id, tostring(zone_name()), table.concat(parts, ' '), data:hex()))
        f:close()
    end

    -- While recording: the orbs and vouchers in the bags with their extra data, written when anything about them changes.
    -- A spent orb has the same item id as a fresh one as far as is known, so the difference has to show here.
    local last_bag
    local function log_bag()
        local lines = {}
        local bag = windower.ffxi.get_items(0) or {}
        for slot = 1, 80 do
            local it = bag[slot]
            local r = type(it) == 'table' and it.id and it.id ~= 0 and res.items[it.id]
            if r and (r.en:find('Orb', 1, true) or r.en:find('Voucher', 1, true)) then
                lines[#lines + 1] = ('    slot=%d id=%d %s count=%s status=%s extdata=%s'):format(slot, it.id, r.en,
                    tostring(it.count), tostring(it.status), it.extdata and it.extdata:hex() or '')
            end
        end
        local text = table.concat(lines, '\n')
        if text == last_bag then return end
        last_bag = text
        local f = io.open(windower.addon_path .. 'record.log', 'a')
        if not f then return end
        f:write(('%s bag zone=%s\n%s\n'):format(os.date('%H:%M:%S'), tostring(zone_name()), text == '' and '    none' or text))
        f:close()
    end

    -- While recording: the name and place of whatever was clicked (every ??? and gate is only a number in the packet)
    local function log_click(p)
        local npc = windower.ffxi.get_mob_by_index and windower.ffxi.get_mob_by_index(p['Target Index'] or 0)
        local f = npc and io.open(windower.addon_path .. 'record.log', 'a')
        if not f then return end
        f:write(('%s clicked %s index=%s x=%s y=%s z=%s\n'):format(os.date('%H:%M:%S'), npc.name, tostring(npc.index),
            tostring(npc.x), tostring(npc.y), tostring(npc.z)))
        f:close()
    end

    -- While recording: a trade in words: who it was offered to, where that is, and which items
    local function log_trade(p)
        local npc = windower.ffxi.get_mob_by_index and windower.ffxi.get_mob_by_index(p['Target Index'] or p['Index'] or 0)
        local bag, items = windower.ffxi.get_items(0) or {}, {}
        for i = 1, p['Number of Items'] or 0 do
            local it = bag[p['Item Index ' .. i]]
            local r = it and res.items[it.id]
            items[i] = ('%s %s[%s]'):format(tostring(p['Item Count ' .. i]), r and r.en or '?', tostring(it and it.id))
        end
        local f = io.open(windower.addon_path .. 'record.log', 'a')
        if not f then return end
        f:write(('%s trade to %s index=%s x=%s y=%s z=%s: %s\n'):format(os.date('%H:%M:%S'), npc and npc.name or '?',
            tostring(npc and npc.index), tostring(npc and npc.x), tostring(npc and npc.y), tostring(npc and npc.z), table.concat(items, ' + ')))
        f:close()
    end

    -- the active Records of Eminence objectives
    local function read_objectives(data)
        local p = packets.parse('incoming', data)
        local set, n = {}, 0
        for i = 1, 30 do
            local q = p['RoE Quest ID ' .. i]
            if q and q ~= 0 then set[q] = true; n = n + 1 end
        end
        state.roe_active, state.roe_count, state.roe_known = set, n, true
    end
    -- the completion flags come in four packets, 1024 objectives each; Peculiar Foes are in the last (Order 3)
    local function read_flags(data)
        local p = packets.parse('incoming', data)
        if p and p['Order'] == 3 then foes.read_flags(p['RoE Quest Bitfield']) end
    end
    -- The game sends these on zoning in. After a //lua reload in the middle of a zone, read the last ones again, or
    -- nothing that depends on them would work until the next zone.
    if windower.ffxi.get_info().logged_in then
        local list, bits = windower.packets.last_incoming(0x111), windower.packets.last_incoming(0x112)
        if list then read_objectives(list) end
        if bits then read_flags(bits) end
    end

    windower.register_event('incoming chunk', function(id, data, modified, injected)
        if injected then return end
        if id == 0x111 then read_objectives(data) end
        if id == 0x112 then read_flags(data) end
        if id == 0x055 then coroutine.schedule(observe_timer_kis, 1) end
        -- 0x055 key items, 0x113/0x118 currencies, 0x110/0x111/0x112 Records of Eminence, and the NPC event
        -- packets (0x032, 0x033, 0x036, 0x052, 0x05C) so whatever an NPC does in reply is captured
        if state.recording and (id == 0x034 or id == 0x03C or id == 0x055 or id == 0x110 or id == 0x111
                          or id == 0x112 or id == 0x113 or id == 0x118
                          or id == 0x032 or id == 0x033 or id == 0x036 or id == 0x052 or id == 0x05C) then
            log('incoming', id, data)
        end
        if id == 0x034 and state.busy and not state.busy.menu then
            local p = packets.parse('incoming', data)
            if p['NPC'] == state.busy.npc.id then
                -- parameters 1 and 2 (uint32 at packet offsets 0x08 and 0x0C; Lua strings are 1-indexed)
                local params = {}
                for i = 0, 7 do params[i + 1] = u32(data, 8 + i * 4) end
                state.busy.menu = {id = p['Menu ID'], zone = p['Zone'],
                             p1 = data:byte(9) + data:byte(10) * 256,
                             p2 = data:byte(13) + data:byte(14) * 256, params = params}
                state.last_menu = {npc = state.busy.npc, menu = state.busy.menu, where = zone_name()}
                local report = state.busy.job and state.busy.job.timer and state.busy.job.timer.report_param
                if report and char_name() then
                    -- parameter `report_param` looks like a bit mask of the canteens ready (7 = three, 3 = two)
                    local mask, n = params[report], 0
                    for i = 0, 15 do
                        if math.floor(mask / 2 ^ i) % 2 == 1 then n = n + 1 end
                    end
                    timer_reported[char_name() .. ':' .. state.busy.job.timer.key] = {ready = n, at = os.time()}
                end
                if state.busy.job and state.busy.job.timer then
                    -- keep the NPC's menu parameters for timed key items: they may encode what is left
                    local f = io.open(windower.addon_path .. 'visits.log', 'a')
                    if f then
                        local ps = {}
                        for i = 0, 7 do ps[#ps + 1] = ('%X'):format(u32(data, 8 + i * 4)) end
                        f:write(('%s %s menu=%d held=%s params=%s\n'):format(
                            os.date('%Y-%m-%d %H:%M:%S'), tostring(state.busy.npc.name), p['Menu ID'],
                            tostring(ki_count(state.busy.job.name)), table.concat(ps, ' ')))
                        f:close()
                    end
                end
                local want_menu = state.busy.job and state.busy.job.menu_id
                if want_menu and p['Menu ID'] ~= want_menu then
                    -- not the recorded menu (e.g. the "???" examine dialog before the Pilgrim Moogle
                    -- spawns): close it and poke again, at most three times
                    local b = state.busy
                    b.tries = (b.tries or 0) + 1
                    if b.tries <= 3 then
                        coroutine.schedule(function()
                            if state.busy ~= b then return end
                            send_choice(0)
                            coroutine.sleep(2.5)
                            if state.busy ~= b then return end
                            b.menu = nil
                            send_poke(b.npc)
                        end, 0.3)
                    else
                        say(('Got menu %d from %s but expected %d. Aborting.'):format(
                            p['Menu ID'], tostring(b.npc.name), want_menu))
                        state.busy = nil
                    end
                    return true
                end
                -- a kind can look at the menu first (merit points, stored seals) and close it instead
                local menu = state.busy.job and kind_of(state.busy.job).menu
                if menu and menu(state.busy) then return true end
                coroutine.schedule(state.busy.shop and shop_choose or run_steps, 0.3)
                return true  -- suppress the menu; we answer it ourselves
            end
        end
        if id == 0x03C and state.busy and state.busy.shop and state.busy.menu and not state.busy.buying then
            -- the list can arrive in several packets; collect them, then buy once they stop
            local p = packets.parse('incoming', data)
            local i = 1
            while p['Item ' .. i] and p['Item ' .. i] ~= 0 do
                -- only the low byte of the slot field is real; the high byte is noise
                state.busy.live[p['Item ' .. i]] = {slot = p['Shop Slot ' .. i] % 256, price = p['Price ' .. i]}
                i = i + 1
            end
            local b = state.busy
            b.token = b.token + 1
            local t = b.token
            coroutine.schedule(function()
                if state.busy == b and b.token == t then shop_buy() end
            end, 1.0)
            return true  -- suppress the shop window
        end
    end)

    windower.register_event('outgoing chunk', function(id, data, modified, injected, blocked)
        if id == 0x029 and not blocked and ms.bag_move(packets.parse('outgoing', data), injected) then return true end
        if id == 0x10C and state.learning and not injected then
            unm.learned(packets.parse('outgoing', data)['RoE Quest'])
        end
        if id == 0x10D then foes.cancelled(packets.parse('outgoing', data)['RoE Quest']) end
        if not state.recording or injected then return end
        -- log everything but the constant position updates, so we can spot a shop-close packet
        if id ~= 0x015 then log('outgoing', id, data) end
        if id == 0x036 then log_trade(packets.parse('outgoing', data)) end
        if id == 0x01A then
            local p = packets.parse('outgoing', data)
            if p['Category'] == 0 then log_click(p) end
        end
        log_bag()
    end)

    return {}
end
