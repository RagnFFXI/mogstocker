-- commands/unity.lua: //ms unm ...: Unity NM objectives.
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local describe_unms, nearby_junction, norm, say = ms.describe_unms, ms.nearby_junction, ms.norm, ms.say
    local set_objective, settings, state, unm_data = ms.set_objective, ms.settings, ms.state, ms.unm_data
    local unm_id_of, unms_in, zone_name = ms.unm_id_of, ms.unms_in, ms.zone_name

    return function(cmd, args)
        if cmd == 'unm' then
            local sub = norm(args[1])
            local text = norm((table.concat(args, ' ', 2):gsub('"', '')))
            if sub == 'here' then
                local list = unms_in(zone_name())
                say(#list == 0 and ('No Unity NMs in ' .. tostring(zone_name()) .. '.')
                    or ('Unity NMs here: ' .. describe_unms(list)))
            elseif sub == 'find' and text ~= '' then
                local n = 0
                for _, u in ipairs(unm_data) do
                    if norm(u.name):find(text, 1, true) or norm(u.zone):find(text, 1, true) then
                        n = n + 1
                        say(('%s: %s, %d accolades, objective id %s'):format(
                            u.name, u.zone, u.accolades, tostring(unm_id_of(u))))
                    end
                end
                if n == 0 then say('No Unity NM or zone matches "' .. text .. '".') end
            elseif sub == 'learn' or sub == 'set' or sub == 'unset' then
                local hits = {}
                for _, u in ipairs(unm_data) do
                    if text ~= '' and norm(u.name):find(text, 1, true) then hits[#hits + 1] = u end
                end
                if #hits ~= 1 then
                    say('Name one Unity NM, e.g. //ms unm ' .. sub .. ' Emperor Arthro')
                elseif sub == 'learn' then
                    state.learning = hits[1].name
                    say(('Now set the Wanted objective for %s by hand in the Records of Eminence menu; '
                        .. 'I will remember its id.'):format(state.learning))
                elseif not unm_id_of(hits[1]) then
                    say('No objective id learned for ' .. hits[1].name .. ' yet. Use //ms unm learn.')
                elseif sub == 'set' then
                    set_objective(unm_id_of(hits[1]))
                    say('Set ' .. hits[1].name .. '.')
                else
                    packets.inject(packets.new('outgoing', 0x10D, {['RoE Quest'] = unm_id_of(hits[1])}))
                    say('Cancelled ' .. hits[1].name .. '.')
                end
            elseif sub == 'mode' then
                if text == 'off' or text == 'junction' or text == 'zone' then
                    settings.unm_mode = text
                    settings:save()
                    say('Unity NM objectives: ' .. text)
                else
                    say('//ms unm mode off | junction | zone')
                end
            elseif sub == 'cleanup' then
                if text == 'on' or text == 'off' or text == 'all' then
                    settings.unm_cleanup = (text ~= 'off')
                    settings.unm_cleanup_all = (text == 'all')
                    settings:save()
                    say('Objective cleanup after you zone: ' .. text)
                else
                    say('//ms unm cleanup on (ones I set) | all (any Unity NM objective) | off')
                end
            elseif sub == 'status' then
                say(('mode=%s, range=%d, active objectives: %s'):format(
                    settings.unm_mode, settings.unm_range, state.roe_known and tostring(state.roe_count) .. '/30' or 'not synced yet'))
                for _, u in ipairs(unms_in(zone_name())) do
                    local id = unm_id_of(u)
                    say(('  %s: id %s, %s'):format(u.name, tostring(id),
                        id and (state.roe_active[id] and 'active' or 'not set') or 'id not learned'))
                end
                say('Ethereal Junction within range: ' .. tostring(nearby_junction()))
                for _, m in pairs(windower.ffxi.get_mob_array()) do
                    if m.is_npc and m.name and m.distance < 400 then
                        say(('  nearby: %s (%.0f yalms)'):format(m.name, math.sqrt(m.distance)))
                    end
                end
            elseif sub == 'check' then
                local known, bad = {}, 0
                for _, z in pairs(res.zones) do known[norm(z.en)] = true end
                for _, u in ipairs(unm_data) do
                    if not known[norm(u.zone)] then bad = bad + 1; say('Zone name not in resources: ' .. u.zone) end
                end
                say(bad == 0 and (#unm_data .. ' Unity NMs; every zone name resolves.') or (bad .. ' zone name(s) unresolved.'))
            else
                say('//ms unm here | find <text> | learn|set|unset <name> | mode off|junction|zone | cleanup on|all|off | status | check')
            end
        else
            return false
        end
        return true
    end
end
