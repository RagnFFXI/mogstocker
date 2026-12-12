-- mogstocker_unm.lua: Unity NMs. Keeps the zone's Records of Eminence objectives set (near an Ethereal
-- Junction, or anywhere in the zone), cancels them after you leave, and says which NMs a zone has.
-- Part of Mog Stocker: mogstocker.lua loads it with a table of what it needs (the names below) and gets back
-- the functions the rest of the addon uses. Its two saved files, unm_ids.lua and unm_active.lua, live here.
return function(ms)
    local char_name, norm, saved_path, say = ms.char_name, ms.norm, ms.saved_path, ms.say
    local settings, state, store, unm_data, zone_name = ms.settings, ms.state, ms.store, ms.unm_data, ms.zone_name

    -- Records of Eminence objective ids learned for each Unity NM: unm_ids['Emperor Arthro'] = 825
    local unm_ids_path = saved_path('unm_ids.lua')
    local unm_ids = store.load(unm_ids_path)
    local function save_unm_ids() store.save(unm_ids_path, unm_ids) end

    -- an NM's objective id: a learned/overridden one wins, otherwise the id built into unm_data.lua
    local function unm_id_of(u) return unm_ids[u.name] or u.id end

    -- the active Records of Eminence objectives, from the latest Eminence Update packet (0x111)
    -- objectives this addon set itself, per character, kept on disk so cleanup still works after a
    -- reload or relog: unm_active_all[character][objective id] = NM name
    local unm_active_path = saved_path('unm_active.lua')
    local unm_active_all = store.load(unm_active_path)
    local function save_unm_active() store.save(unm_active_path, unm_active_all) end

    local function unms_in(zone)
        local list = {}
        for _, u in ipairs(unm_data) do
            if zone and norm(u.zone) == norm(zone) then list[#list + 1] = u end
        end
        return list
    end

    local function describe_unms(list)
        local parts = {}
        for _, u in ipairs(list) do
            parts[#parts + 1] = ('%s (lv %d, %d accolades, Wanted %d, junctions %s, Unity Warp %s)'
                ):format(u.name, u.level, u.accolades, u.category, u.junctions, u.warp or '?')
        end
        return table.concat(parts, '; ')
    end

    local function unm_ours()
        local c = char_name()
        if not c then return {} end
        unm_active_all[c] = unm_active_all[c] or {}
        return unm_active_all[c]
    end

    -- Cancel Unity NM objectives that do not belong to this zone: the ones this addon set, and, with
    -- 'cleanup all', any Unity NM objective. Run inside a coroutine (it pauses between cancels).
    local function unm_cleanup(zone_en)
        if not settings.unm_cleanup or not state.roe_known then return end
        local keep = {}
        for _, u in ipairs(unms_in(zone_en)) do
            if unm_id_of(u) then keep[unm_id_of(u)] = true end
        end
        local ours, victims = unm_ours(), {}
        for id, name in pairs(ours) do
            if not keep[id] then victims[#victims + 1] = {id = id, name = name} end
        end
        if settings.unm_cleanup_all then
            for _, u in ipairs(unm_data) do
                local id = unm_id_of(u)
                if id and not keep[id] and not ours[id] then victims[#victims + 1] = {id = id, name = u.name} end
            end
        end
        for _, v in ipairs(victims) do
            ours[v.id] = nil
            if state.roe_active[v.id] then
                packets.inject(packets.new('outgoing', 0x10D, {['RoE Quest'] = v.id}))
                say('Cleared the objective for ' .. v.name .. ' (not in this zone).')
                coroutine.sleep(0.5)
            end
        end
        save_unm_active()
    end

    -- true from a zone change (or login) until that zone's cleanup has run: the tick sets nothing meanwhile, so the
    -- old zone's objectives are cancelled before the new zone's are set (with 29 of 30 slots used, setting first
    -- would hit the slot limit)
    local cleanup_pending = false

    -- On entering a zone that has Unity NMs, say so, and remind about recording while their
    -- Records of Eminence objective ids are still unknown.
    windower.register_event('zone change', function(new_zone)
        cleanup_pending = true
        coroutine.schedule(function()
            local z = res.zones[new_zone]
            local list = unms_in(z and z.en)
            unm_cleanup(z and z.en)
            cleanup_pending = false
            if #list == 0 then return end
            say(('Unity NMs in %s: %s'):format(z.en, describe_unms(list)))
            local missing = {}
            for _, u in ipairs(list) do
                if not unm_id_of(u) then missing[#missing + 1] = u.name end
            end
            if #missing > 0 then
                say(('Objective id not learned yet for: %s. Run //ms unm learn <name>, then set that Wanted '
                    .. 'objective by hand in the Records of Eminence menu (Unity, Wanted).')
                    :format(table.concat(missing, ', ')))
            end
        end, 5)
    end)

    local function set_objective(id)
        packets.inject(packets.new('outgoing', 0x10C, {['RoE Quest'] = id}))
    end

    local function nearby_junction()
        for _, m in pairs(windower.ffxi.get_mob_array()) do
            if m.is_npc and m.name and norm(m.name):find('ethereal junction', 1, true)
               and m.distance < settings.unm_range ^ 2 then
                return true
            end
        end
        return false
    end

    -- Keep the zone's Unity NM objectives set: on a timer, in 'zone' mode anywhere in the zone, in
    -- 'junction' mode only near an Ethereal Junction. One packet per tick, at most one try a minute
    -- per objective, and nothing once all 30 objective slots are used.
    local unm_last_set, unm_full_warned, unm_startup_done = {}, 0, false
    windower.register_event('login', function() unm_startup_done = false end)
    local function tick()
        if state.recording or state.paused or state.busy or not settings.enabled or settings.unm_mode == 'off' then return end
        if not unm_startup_done and state.roe_known and char_name() then
            -- once per login, once the objective list has arrived: clear leftovers from another zone
            unm_startup_done = true
            cleanup_pending = true
            coroutine.schedule(function() unm_cleanup(zone_name()); cleanup_pending = false end, 5)
        end
        if cleanup_pending then return end
        local player, info = windower.ffxi.get_player(), windower.ffxi.get_info()
        if not player or not info.logged_in or info.mog_house then return end
        local list = unms_in(zone_name())
        if #list == 0 then return end
        if settings.unm_mode == 'junction' and not nearby_junction() then return end
        local now = os.time()
        for _, u in ipairs(list) do
            local id = unm_id_of(u)
            if id and not state.roe_active[id] and now - (unm_last_set[id] or 0) >= 60 then
                if state.roe_known and state.roe_count >= 30 then
                    if now - unm_full_warned >= 300 then
                        unm_full_warned = now
                        say('All 30 Records of Eminence slots are in use, so ' .. u.name .. ' was not set.')
                    end
                    return
                end
                unm_last_set[id] = now
                unm_ours()[id] = u.name
                save_unm_active()
                say(('Setting the Records of Eminence objective for %s.'):format(u.name))
                set_objective(id)
                return
            end
        end
    end

    -- //ms unm learn: the objective the player just set by hand (outgoing 0x10C) becomes that NM's id
    local function learned(q)
        unm_ids[state.learning] = q
        save_unm_ids()
        say(('Learned %s = objective %d.'):format(state.learning, q))
        state.learning = nil
    end

    return {unm_id_of = unm_id_of, unms_in = unms_in, describe_unms = describe_unms, set_objective = set_objective,
            nearby_junction = nearby_junction, tick = tick, learned = learned}
end
