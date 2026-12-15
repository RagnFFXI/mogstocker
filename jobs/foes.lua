-- jobs/foes.lua: Peculiar Foes. Sets the zone's monthly Records of Eminence objective when you enter one of its
-- fifteen zones (foes_data.lua), and cancels it again after you leave if the addon was the one that set it.
--
-- Each objective can be completed once per version update, and nothing the addon reads says for sure which are done
-- this cycle (the completion flags in packet 0x112 may mean "ever completed"). So the game decides: the addon asks
-- at most twice per visit to the zone, and once an objective was set and then disappears (completed, or cancelled by
-- the player) it leaves it alone until the next visit.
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

    local function tick()
        if state.recording or state.paused or state.busy or not settings.enabled or not state.roe_known then return end
        if not started and char_name() then started = true; new_visit() end   -- leftovers from before a relog or reload
        if pending or not toggle_on('foes') then return end
        local info = windower.ffxi.get_info()
        if not info or not info.logged_in or info.mog_house then return end
        local f = foe_in(zone_name())
        if not f then return end
        if state.roe_active[f.id] then
            if visit.n > 0 and not ours()[f.id] then ours()[f.id] = f.number; save_active() end   -- accepted late
            visit.seen = true
            return
        end
        if visit.seen or visit.over then return end       -- completed or cancelled during this visit, or refused
        local now = os.time()
        if now - visit.at < 15 then return end
        if visit.n >= 2 then
            visit.over = true
            ours()[f.id] = nil
            save_active()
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
        if visit.n == 1 then say('Setting the objective ' .. label(f) .. '.') end
        set_objective(f.id)
    end

    return {tick = tick, foe_in = foe_in, label = label}
end
