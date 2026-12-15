-- jobs/foes.lua: Peculiar Foes. Sets the zone's monthly Records of Eminence objective when you enter one of its
-- fifteen zones (foes_data.lua), and cancels it again after you leave if the addon was the one that set it.
--
-- Each objective can be completed once per version update. The game decides whether it can be set: the addon asks at
-- most twice per visit to the zone, and once an objective was set and then disappears (completed, or cancelled by the
-- player) it leaves it alone until the next visit.
--
-- It also keeps a list of what is done this cycle (foes_done.lua, per character), from three signs: the objective left
-- the list in its zone without being cancelled (won), the game refused to set it (refused), or the player said so
-- (marked). An objective marked done that the game accepts again means a version update has passed, so everything
-- marked up to then is cleared; nothing is kept longer than 40 days. The completion flags the game sends on zoning in
-- (0x112) may mean "ever completed", so a set flag only adds a "?" to an entry. Changes in those flags, wins and
-- refusals are written to foes.log, to find out what the flags really mean.
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there)
-- and takes back the names it returns.
return function(ms)
    local char_name, foes_data, norm, saved_path = ms.char_name, ms.foes_data, ms.norm, ms.saved_path
    local say, set_objective, settings, state = ms.say, ms.set_objective, ms.settings, ms.state
    local store, toggle_on, zone_name = ms.store, ms.toggle_on, ms.zone_name

    -- objectives this addon set, per character, kept on disk so cleanup still works after a reload or relog:
    -- active_all[character][objective id] = 'XI'
    local active_path = saved_path('foes_active.lua')
    local active_all = store.load(active_path)
    local function save_active() store.save(active_path, active_all) end
    local function ours()
        local c = char_name()
        if not c then return {} end
        active_all[c] = active_all[c] or {}
        return active_all[c]
    end

    local function foe_in(zone)
        for _, f in ipairs(foes_data) do
            if zone and norm(f.zone) == norm(zone) then return f end
        end
    end

    local function label(f) return ('Peculiar Foes %s (%s, %s)'):format(f.number, f.zone, f.at) end

    -- done_all[character][objective id] = {at = unix time, how = 'won' | 'refused' | 'marked'}
    local done_path = saved_path('foes_done.lua')
    local done_all = store.load(done_path)
    local function done()
        local c = char_name()
        if not c then return {} end
        done_all[c] = done_all[c] or {}
        return done_all[c]
    end
    local function changed()
        store.save(done_path, done_all, {header = '-- per character: [objective id] = {at = unix time, how = won, refused or marked}'})
        if state.refresh then state.refresh() end        -- redraw the window
    end

    local function note(text)
        local f = io.open(windower.addon_path .. 'foes.log', 'a')
        if not f then return end
        f:write(('%s %s zone=%s %s\n'):format(os.date('%Y-%m-%d %H:%M:%S'), tostring(char_name()), tostring(zone_name()), text))
        f:close()
    end

    local function drop_old()
        local d, n = done(), 0
        for id, e in pairs(d) do
            if os.time() - (e.at or 0) > 40 * 86400 then d[id] = nil; n = n + 1 end
        end
        if n > 0 then changed() end
    end

    local function mark(f, how)
        done()[f.id] = how and {at = os.time(), how = how} or nil
        if how ~= 'marked' and how then note(('%s %s (%d)'):format(how, f.number, f.id)) end
        changed()
    end

    -- the game accepted an objective that was down as done: a version update has passed since
    local function accepted(f)
        local d = done()
        local old = d[f.id]
        if not old then return end
        d[f.id] = nil
        if old.how == 'won' then
            for id, e in pairs(d) do if e.at <= old.at then d[id] = nil end end
        end
        note(('accepted again %s (%d), was %s'):format(f.number, f.id, old.how))
        changed()
    end

    -- the completion flags for objectives 3072 to 4095 (0x112, Order 3): flags[objective id] = true or false
    local flags, last_bits = {}, nil
    local function read_flags(bits)
        if type(bits) ~= 'string' or #bits < 128 then return end
        local text = {}
        for i, f in ipairs(foes_data) do
            local n = f.id - 3072
            flags[f.id] = math.floor(bits:byte(math.floor(n / 8) + 1) / 2 ^ (n % 8)) % 2 == 1
            text[i] = flags[f.id] and '1' or '0'
        end
        local s = table.concat(text)
        if s ~= last_bits then last_bits = s; note('flags ' .. s); if state.refresh then state.refresh() end end
    end

    -- what //ms foes and the window list: still to do first. maybe = completed at some time, not known when
    local function list()
        drop_old()
        local todo, finished, d = {}, {}, done()
        for _, f in ipairs(foes_data) do
            local row = {foe = f, done = d[f.id] ~= nil, how = d[f.id] and d[f.id].how,
                         maybe = not d[f.id] and flags[f.id] == true, set = state.roe_active[f.id] == true}
            local to = row.done and finished or todo
            to[#to + 1] = row
        end
        return todo, finished
    end

    -- this visit to the zone: n = tries, at = last try, seen = the objective was set at some point
    local visit = {n = 0, at = 0}
    local full_warned = 0
    local pending, started = false, false    -- pending: the old zone's objective is not cleaned up yet

    local function cleanup()
        if not state.roe_known then return end
        local mine, here = ours(), foe_in(zone_name())
        local leave = {}
        for id in pairs(mine) do
            if not here or here.id ~= id then leave[#leave + 1] = id end
        end
        if #leave == 0 then return end
        for _, id in ipairs(leave) do
            local number = mine[id]
            mine[id] = nil
            if state.roe_active[id] then
                packets.inject(packets.new('outgoing', 0x10D, {['RoE Quest'] = id}))
                say(('Cleared the objective Peculiar Foes %s (not in this zone).'):format(number))
                coroutine.sleep(0.5)
            end
        end
        save_active()
    end

    local function new_visit()
        visit = {n = 0, at = 0}
        pending = true
        coroutine.schedule(function() cleanup(); pending = false end, 5)
    end
    windower.register_event('zone change', new_visit)
    windower.register_event('login', function() started = false end)

    -- Watches the zone's objective whatever the switches say (a win counts even while recording, or with the
    -- objective set by hand). Gone for two ticks running, and nobody cancelled it: it was completed.
    local function watch()
        if not state.roe_known or pending then return end
        local f = foe_in(zone_name())
        if not f then return end
        if state.roe_active[f.id] then
            if not visit.seen then accepted(f) end
            visit.seen, visit.gone, visit.cancelled = true, nil, nil
        elseif visit.seen and not visit.cancelled and not visit.won then
            visit.gone = (visit.gone or 0) + 1
            if visit.gone >= 2 then
                visit.won = true
                ours()[f.id] = nil
                save_active()
                mark(f, 'won')
                local todo = list()
                say(('%s is done until the next version update. %d left.'):format(label(f), #todo))
            end
        end
    end

    -- an objective is being cancelled (0x10D), by the player or any addon
    local function cancelled(id)
        local f = foe_in(zone_name())
        if f and f.id == id then visit.cancelled = true end
    end

    local function tick()
        if not started and state.roe_known and char_name() then started = true; new_visit() end   -- leftovers from before a relog or reload
        watch()
        if state.recording or state.paused or state.busy or not settings.enabled or not state.roe_known then return end
        if pending or not toggle_on('foes') then return end
        local info = windower.ffxi.get_info()
        if not info or not info.logged_in or info.mog_house then return end
        local f = foe_in(zone_name())
        if not f then return end
        if state.roe_active[f.id] then
            if visit.n > 0 and not ours()[f.id] then ours()[f.id] = f.number; save_active() end   -- accepted late
            return
        end
        if visit.seen or visit.over then return end       -- completed or cancelled during this visit, or refused
        local now = os.time()
        if now - visit.at < 15 then return end
        local known = done()[f.id]              -- down as done: still ask once, quietly, in case an update has passed
        if visit.n >= (known and 1 or 2) then
            visit.over = true
            ours()[f.id] = nil
            save_active()
            if known then return end
            mark(f, 'refused')
            say(('%s was not accepted: probably already done since the last version update.'):format(label(f)))
            return
        end
        if state.roe_count >= 30 then
            if now - full_warned >= 300 then
                full_warned = now
                say('All 30 Records of Eminence slots are in use, so ' .. label(f) .. ' was not set.')
            end
            return
        end
        visit.n, visit.at = visit.n + 1, now
        ours()[f.id] = f.number
        save_active()
        if visit.n == 1 and not known then say('Setting the objective ' .. label(f) .. '.') end
        set_objective(f.id)
    end

    -- one line on the zone the player is in, for //ms foes
    local function here()
        local f = foe_in(zone_name())
        if not f then return 'You are not in one of the fifteen zones.' end
        local why
        if state.roe_active[f.id] then why = 'the objective is set' .. (ours()[f.id] and '' or ' (not by Mog Stocker)')
        elseif not state.roe_known then why = 'waiting for the game to send your objective list (zone once)'
        elseif not toggle_on('foes') or not settings.enabled then why = 'not set: switched off'
        elseif state.recording then why = 'not set: recording'
        elseif visit.won then why = 'done'
        elseif visit.cancelled then why = 'not set: it was cancelled during this visit'
        elseif visit.over then why = 'the game did not accept it, so it is probably done'
        elseif state.roe_count >= 30 then why = 'not set: all 30 objective slots are in use'
        else why = 'about to be set' end
        return ('Here: %s: %s.'):format(label(f), why)
    end

    return {tick = tick, foe_in = foe_in, label = label, list = list, mark = mark, here = here,
            cancelled = cancelled, read_flags = read_flags}
end
