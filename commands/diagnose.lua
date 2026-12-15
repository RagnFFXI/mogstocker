-- commands/diagnose.lua: //ms why, status and selftest.
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local delve_slots_ok, expand_jobs, find_npc, gem_data = ms.delve_slots_ok, ms.expand_jobs, ms.find_npc, ms.gem_data
    local gem_slots_ok, in_list, item_id, job_label = ms.gem_slots_ok, ms.in_list, ms.item_id, ms.job_label
    local job_needed, ki_list, last_try, norm = ms.job_needed, ms.ki_list, ms.last_try, ms.norm
    local npcs, orb_data, say, settings = ms.npcs, ms.orb_data, ms.say, ms.settings
    local foes_data, roe_data = ms.foes_data, ms.roe_data
    local state, unm_data, unm_id_of, zone_name = ms.state, ms.unm_data, ms.unm_id_of, ms.zone_name

    return function(cmd, args)
        if cmd == 'why' then
            local player = windower.ffxi.get_player()
            local zone = zone_name()
            say(('zone=%s status=%s busy=%s paused=%s recording=%s enabled=%s'):format(
                tostring(zone), tostring(player and player.status), tostring(state.busy ~= nil),
                tostring(state.paused), tostring(state.recording), tostring(settings.enabled)))
            for _, e in ipairs(npcs) do
                if in_list(e.zones, zone) then
                    local npc = find_npc(e)
                    if not npc then
                        say(e.name .. ': NOT FOUND (the name must match exactly). NPCs within 10 yalms:')
                        for _, m in pairs(windower.ffxi.get_mob_array()) do
                            if m.is_npc and m.name and m.distance < 100 then say('  ' .. m.name) end
                        end
                    else
                        say(('%s: found at %.1f yalms (range %.1f)'):format(e.name, math.sqrt(npc.distance), settings.range))
                        for _, j in ipairs(expand_jobs(e)) do
                            local key = e.name .. ':' .. job_label(j)
                            local wait = math.max(0, settings.retry - (os.time() - (last_try[key] or 0)))
                            say(('  %s: needed=%s, retry wait %ds'):format(job_label(j), tostring(job_needed(e, j)), wait))
                        end
                    end
                end
            end
        elseif cmd == 'selftest' then
            -- Checks that need the game's own data: that every name, id and zone the tables refer to exists
            -- there, and that the recorded steps and the safety checks are in place. Run it after an update.
            local checks, problems = 0, 0
            local function check(ok, msg)
                checks = checks + 1
                if not ok then problems = problems + 1; say('PROBLEM: ' .. msg) end
            end
            local zone_names = {}
            for _, z in pairs(res.zones) do zone_names[norm(z.en)] = true end
            for _, r in ipairs(roe_data) do
                check(ki_list(r.reward) ~= nil, 'key item not in the game data: ' .. r.reward)
                local o = res.roe_objectives and res.roe_objectives[r.objective]
                if res.roe_objectives then
                    check(o ~= nil, ('Records of Eminence objective %d is not in the game data'):format(r.objective))
                end
            end
            for _, e in ipairs(npcs) do
                check(type(e.zones) == 'table' and #e.zones > 0, tostring(e.name) .. ': no zones')
                for _, z in ipairs(e.zones or {}) do
                    check(zone_names[norm(z)], 'zone not in the game data: ' .. z)
                end
                for _, j in ipairs(e.jobs) do
                    if j.kind == 'ki' then
                        check(ki_list(j.name) ~= nil, 'key item not in the game data: ' .. tostring(j.name))
                        if j.requires then
                            check(ki_list(j.requires) ~= nil, 'key item not in the game data: ' .. j.requires)
                        end
                        check(j.steps and #j.steps > 0, tostring(j.name) .. ': no recorded steps')
                    elseif j.kind == 'ki_set' then
                        for _, n in ipairs(j.names) do
                            check(ki_list(n) ~= nil, 'key item not in the game data: ' .. n)
                        end
                        check(j.steps and #j.steps > 0, tostring(j.name) .. ': no recorded steps')
                    elseif j.kind == 'seal_deposit' then
                        check(j.steps and #j.steps > 0, 'Shami deposit: no recorded steps')
                    end
                    if j.kind == 'voucher_store' then check(ms.item_id('Silver Voucher') ~= nil, 'item not in the game data: Silver Voucher') end
                    if j.kind == 'spent_orb' then
                        for _, n in ipairs(j.names) do check(ms.item_id(n) ~= nil, 'item not in the game data: ' .. n) end
                    end
                    if j.timer then
                        check(j.timer.key ~= nil and j.timer.hours ~= nil, tostring(j.name) .. ': incomplete timer')
                    end
                end
                if e.catalog then
                    local missing = 0
                    for id in pairs(e.catalog) do
                        if not res.items[id] then missing = missing + 1 end
                    end
                    check(missing == 0, missing .. ' Curio item id(s) not in the game data')
                end
            end
            for _, name in ipairs(orb_data.stores) do check(item_id(name), 'seal or crest not found: ' .. name) end
            for _, o in ipairs(orb_data.orbs) do check(item_id(o.name), 'orb not found: ' .. o.name) end
            for slot, g in pairs(gem_data.gems) do
                check(res.key_items[g.ki], ('gem slot %d: key item %d not found'):format(slot, g.ki))
            end
            check(gem_slots_ok(), 'the gem table does not match the recordings (//ms gem verify)')
            check(delve_slots_ok(), 'Delve rocks and planchettes do not match the recordings (//ms delve verify)')
            for _, u in ipairs(unm_data) do
                check(zone_names[norm(u.zone)], 'Unity zone not in the game data: ' .. u.zone)
                check(unm_id_of(u) ~= nil, 'Unity NM without an objective id: ' .. u.name)
            end
            for _, f in ipairs(foes_data) do
                check(zone_names[norm(f.zone)], 'Peculiar Foes zone not in the game data: ' .. f.zone)
                local o = res.roe_objectives and res.roe_objectives[f.id]
                if res.roe_objectives then
                    check(o and o.en == ('Peculiar Foes %s (M)'):format(f.number),
                        ('objective %d is not Peculiar Foes %s in the game data'):format(f.id, f.number))
                end
            end
            say(('Self-test: %d checks, %d problem(s).'):format(checks, problems))
        elseif cmd == 'status' then
            say(('enabled=%s paused=%s recording=%s range=%.1f zone=%s'):format(
                tostring(settings.enabled), tostring(state.paused), tostring(state.recording), settings.range, tostring(zone_name())))
        else
            return false
        end
        return true
    end
end
