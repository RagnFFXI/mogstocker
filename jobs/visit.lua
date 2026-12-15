-- jobs/visit.lua: a visit to an NPC: the packets that poke it, trade to it and answer its menu; replaying the
-- recorded steps; and the once-a-second check that starts a visit when a job is needed. The kinds'
-- own parts are in the other files here (see job_kinds in mogstocker.lua).
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there)
-- and takes back the names it returns.
return function(ms)
    local approached, expand_jobs, find_npc, in_list = ms.approached, ms.expand_jobs, ms.find_npc, ms.in_list
    local job_label, kind_of, last_try, npcs, reminded = ms.job_label, ms.kind_of, ms.last_try, ms.npcs, ms.reminded
    local say, settings, state, toggle_on, zone_name = ms.say, ms.settings, ms.state, ms.toggle_on, ms.zone_name

    -- packets  (field names marked VERIFY should be confirmed in game)
    local function send_poke(npc)           -- VERIFY 0x01A fields
        packets.inject(packets.new('outgoing', 0x01A, {
            ['Target'] = npc.id, ['Target Index'] = npc.index,
            ['Category'] = 0, ['Param'] = 0,
        }))
    end

    -- Poke the visit's NPC, and ask again if no menu comes: a poke is easily lost to lag. Up to three more times,
    -- 2.5 s apart, and only while the player is still beside the NPC and free to talk. Trades are never repeated:
    -- one that was only slow would hand over the items twice.
    local function poke(b)
        send_poke(b.npc)
        b.poke = (b.poke or 0) + 1
        local this = b.poke
        local function again(left)
            coroutine.schedule(function()
                if state.busy ~= b or b.menu or b.poke ~= this then return end
                local npc, player = find_npc(b.entry), windower.ffxi.get_player()
                if not npc or math.sqrt(npc.distance) > settings.range or not player or player.status ~= 0 then return end
                if left == 3 then say(('No answer from %s yet; asking again.'):format(b.npc.name)) end
                send_poke(b.npc)
                if left > 1 then again(left - 1) end
            end, 2.5)
        end
        again(3)
    end

    local function send_trade(npc, slot, count)   -- VERIFY 0x036 fields
        packets.inject(packets.new('outgoing', 0x036, {
            ['Target'] = npc.id, ['Target Index'] = npc.index,
            ['Item Count 1'] = count, ['Item Index 1'] = slot,
            ['Number of Items'] = 1,
        }))
    end

    local function send_choice(option, unk1, auto) -- 0x05B fields confirmed by record.log
        local b = state.busy
        b.alive = os.time()
        packets.inject(packets.new('outgoing', 0x05B, {
            ['Target'] = b.npc.id, ['Target Index'] = b.npc.index,
            ['Option Index'] = option, ['_unknown1'] = unk1 or 0,
            ['Automated Message'] = auto or false,
            ['Zone'] = b.menu.zone, ['Menu ID'] = b.menu.id,
        }))
    end

    -- labels of the jobs at this NPC that still have nothing recorded to replay
    local function has_steps(_, job) return job.steps ~= nil and #job.steps > 0 end

    local function unrecorded_jobs(entry)
        local list = {}
        for _, job in ipairs(entry.jobs) do
            if not (kind_of(job).recorded or has_steps)(entry, job) then list[#list + 1] = job_label(job) end
        end
        return list
    end

    local function job_needed(entry, job)
        local needed = kind_of(job).needed
        if not needed then return false end
        return needed(entry, job)
    end

    -- The visit is over. If the game still has the player in an event a few seconds later, with no menu on screen
    -- and no new visit running, the menu did not close: say how to get free.
    local function finish(b)
        if state.busy ~= b then return end
        state.busy = nil
        coroutine.schedule(function()
            local player = windower.ffxi.get_player()
            if not state.busy and player and player.status == 4 and not windower.ffxi.get_info().menu_open then
                say('You still seem to be in the conversation with ' .. b.npc.name .. '. If you cannot move: //ms reset')
            end
        end, 4)
    end

    local function run_steps()
        local b = state.busy
        if not b then return end
        local steps = b.job.steps
        if steps and #steps > 0 then
            for _, s in ipairs(steps) do
                send_choice(s.option == 'param2' and b.menu.p2 or s.option, s.unk1, s.auto)
                coroutine.sleep(s.wait or settings.step_delay)
            end
        else
            say(('No recorded menu steps for %s yet. Use //ms record.'):format(job_label(b.job)))
            last_try[b.key] = os.time() + 3600  -- do not nag
            send_choice(0, 16384)  -- nothing recorded: close the menu (values confirmed by record.log)
        end
        -- the kind's follow-up (did the key item arrive? the balances?) runs while the visit still counts as busy,
        -- so the next visit cannot start halfway through it (a Shami deposit's follow-up once undid the orb visit
        -- after it). Guarded, so an error in it cannot leave the addon stuck as busy.
        local after = kind_of(b.job).after
        if after then
            local ok, err = pcall(after, b, steps ~= nil and #steps > 0)
            if not ok then say('Error after the visit: ' .. tostring(err)) end
        end
        finish(b)
    end

    local function request(b)
        say(('Requesting %s from %s. Hold still for a moment.'):format(job_label(b.job), b.npc.name))
        poke(b)
    end

    -- close a menu we will not answer, and end the visit
    local function decline(b)
        coroutine.schedule(function()
            if state.busy == b then send_choice(0); finish(b) end
        end, 0.3)
    end

    local function begin(entry, npc, job, key)
        last_try[key] = os.time()
        local kind = kind_of(job)
        if kind.start then return kind.start(entry, npc, job, key) end
        state.busy = {npc = npc, job = job, entry = entry, key = key}
        windower.ffxi.run(false)
        local b = state.busy;
        (kind.open or request)(b)
        coroutine.schedule(function()   -- no menu yet after 15 s (a visit that got its menu ends by itself)
            if state.busy == b and not b.menu then say('Timed out waiting for ' .. npc.name); state.busy = nil end
        end, 15)
    end

    -- A visit that has done nothing for a minute has broken (an error part-way, say): drop it, so the addon does
    -- not stay busy, and silent, until the next reload.
    local function drop_broken_visit()
        local b, now = state.busy, os.time()
        if not b then return end
        b.alive = b.alive or now
        -- still beside this NPC: without this, a visit of over 30 s would count as leaving and coming back
        if b.entry then approached[b.entry.name .. '@' .. tostring(zone_name())] = now end
        if now - b.alive < 60 then return end
        say(('The visit to %s stopped part-way, so it was dropped. If you cannot move: //ms reset'):format(b.npc.name))
        state.busy = nil
    end

    local function tick()
        drop_broken_visit()
        if os.time() < state.hold then return end
        if state.busy or state.recording or state.paused or not settings.enabled then return end
        local info, player = windower.ffxi.get_info(), windower.ffxi.get_player()
        if not info.logged_in or not player or player.status ~= 0 or info.mog_house then return end
        if info.menu_open or info.chat_open then return end   -- the player is in a menu or typing: wait
        local zone = zone_name()
        for _, entry in ipairs(npcs) do
            if in_list(entry.zones, zone) then
                local npc = find_npc(entry)
                local near = npc and math.sqrt(npc.distance) <= settings.range
                if near then
                    -- Coming back to an NPC (or finishing a fight beside it) starts a fresh check of everything
                    -- it provides, so a key item used up in a fight is replaced at the next visit instead of
                    -- after the retry delay. Standing next to it does not: the retry delay still applies then.
                    local akey, now = entry.name .. '@' .. zone, os.time()
                    if entry.fresh_on_approach ~= false and (not approached[akey] or now - approached[akey] > 30) then
                        for _, job in ipairs(expand_jobs(entry)) do
                            last_try[entry.name .. ':' .. job_label(job)] = nil
                        end
                    end
                    approached[akey] = now
                    local todo = unrecorded_jobs(entry)
                    if #todo > 0 and os.time() - (reminded[entry.name] or 0) >= 600 then
                        reminded[entry.name] = os.time()
                        say(('%s has nothing recorded yet for: %s. Run //ms record, do it by hand once, '
                            .. 'then //ms record off and share addons/mogstocker/record.log.')
                            :format(entry.name, table.concat(todo, ', ')))
                    end
                    if entry.assumed and os.time() - (reminded[entry.name .. ':assumed'] or 0) >= 600 then
                        reminded[entry.name .. ':assumed'] = os.time()
                        say(('%s is untested here: %s. If it misbehaves, run //ms record, do it by hand once, '
                            .. 'then //ms record off and share addons/mogstocker/record.log.')
                            :format(entry.name, entry.assumed))
                    end
                    for _, job in ipairs(expand_jobs(entry)) do
                        local key = entry.name .. ':' .. job_label(job)
                        if toggle_on(job.toggle) and os.time() - (last_try[key] or 0) >= settings.retry
                           and job_needed(entry, job) then
                            begin(entry, npc, job, key)
                            return
                        end
                    end
                end
            end
        end
    end

    return {send_poke = send_poke, poke = poke, send_trade = send_trade, send_choice = send_choice,
            unrecorded_jobs = unrecorded_jobs, job_needed = job_needed, finish = finish, run_steps = run_steps,
            request = request, decline = decline, begin = begin, tick = tick}
end
