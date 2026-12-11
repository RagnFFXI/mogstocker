-- commands/timers_orbs.lua: //ms timer ... (Moglophone and canteen cooldowns) and //ms orb ... (Shami).
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local char_name, fmt_wait, held_count, in_list = ms.char_name, ms.fmt_wait, ms.held_count, ms.in_list
    local item_id, ki_count, norm, orb_data = ms.item_id, ms.ki_count, ms.norm, ms.orb_data
    local orbs, save_orbs, save_timers, say = ms.orbs, ms.save_orbs, ms.save_timers, ms.say
    local seal_balances, timer_defs, timer_rec, timer_reported = ms.seal_balances, ms.timer_defs, ms.timer_rec, ms.timer_reported
    local timer_state = ms.timer_state

    return function(cmd, args)
        if cmd == 'timer' then
            local sub = norm(args[1])
            local function find_def(key)
                for _, d in ipairs(timer_defs()) do
                    if d.key == norm(key) then return d end
                end
            end
            if sub == 'set' and args[2] then
                local d = find_def(args[2])
                local hours = {}
                for i = 3, #args do
                    local h = tonumber(args[i])
                    if h then hours[#hours + 1] = h end
                end
                if not d then
                    say('Timers: moglophone, canteen')
                elseif #hours == 0 then
                    say('//ms timer set <name> <hours until a charge is ready> [one number per charge in use]')
                else
                    local rec = timer_rec(d.key, true)
                    if not rec then
                        say('Log in first.')
                    else
                        rec.taken, rec.backoff = {}, 0
                        local window = (d.t.hours or 21) * 3600
                        for _, h in ipairs(hours) do
                            if #rec.taken < (d.t.charges or 1) then
                                rec.taken[#rec.taken + 1] = os.time() + h * 3600 - window
                            end
                        end
                        save_timers()
                        say(d.ki .. ' timer updated.')
                    end
                end
            elseif sub == 'clear' and args[2] then
                local d = find_def(args[2])
                local rec = d and timer_rec(d.key, true)
                if rec then
                    rec.taken, rec.backoff = {}, 0
                    save_timers()
                    say(d.ki .. ' marked as ready.')
                else
                    say('Timers: moglophone, canteen')
                end
            else
                for _, d in ipairs(timer_defs()) do
                    local rec = timer_rec(d.key)
                    local avail, soonest = timer_state(d.t)
                    local held = ki_count(d.ki)
                    local line
                    if not rec then
                        line = 'no history yet (assumed ready)'
                    elseif avail == 0 then
                        line = 'none ready, next in ' .. fmt_wait((soonest or os.time()) - os.time())
                    else
                        line = ('%d of %d ready'):format(avail, d.t.charges or 1)
                        if soonest then line = line .. ', next charge back in ' .. fmt_wait(soonest - os.time()) end
                    end
                    say(('%s at %s (%s): %s%s'):format(d.ki, d.npc, tostring(d.zone), line,
                        (held or 0) > 0 and ' [you hold one]' or ''))
                    local rep = timer_reported[(char_name() or '') .. ':' .. d.key]
                    if rep then
                        say(('    last menu reading: %d of %d ready (unconfirmed decoding)'):format(rep.ready, d.t.charges or 1))
                    end
                end
                say('Estimates come from collections seen on this character, not read from the NPC.')
            end
        elseif cmd == 'orb' then
            local sub = norm(args[1])
            local text = norm((table.concat(args, ' ', 2):gsub('"', '')))
            if sub == 'add' and text ~= '' then
                local hits = {}
                for _, o in ipairs(orb_data.orbs) do
                    if norm(o.name):find(text, 1, true) then hits[#hits + 1] = o.name end
                end
                if #hits == 0 then
                    say('No orb matches "' .. text .. '". //ms orb known lists them.')
                elseif #hits > 1 then
                    say('Several match, be more specific: ' .. table.concat(hits, ', '))
                elseif in_list(orbs, hits[1]) then
                    say(hits[1] .. ' is already on the list.')
                else
                    orbs[#orbs + 1] = hits[1]
                    save_orbs()
                    say('Keeping stocked: ' .. hits[1])
                end
            elseif sub == 'remove' and text ~= '' then
                for i = #orbs, 1, -1 do
                    if norm(orbs[i]):find(text, 1, true) then say('Removed ' .. table.remove(orbs, i)) end
                end
                save_orbs()
            elseif sub == 'known' then
                for _, o in ipairs(orb_data.orbs) do
                    say(('%d: %s, %d %ss'):format(o.option, o.name, o.cost, orb_data.stores[o.store]))
                end
            elseif sub == 'seals' or sub == 'list' then
                if sub == 'list' then
                    if #orbs == 0 then say('No orbs designated. //ms orb add <name>') end
                    for i, name in ipairs(orbs) do
                        local id = item_id(name)
                        say(('%d. %s [%s]'):format(i, name, (id and held_count(id) > 0) and 'held' or 'missing'))
                    end
                end
                local bal = seal_balances[char_name() or '']
                if bal then
                    for i, name in ipairs(orb_data.stores) do say(('  stored %ss: %d'):format(name, bal[i])) end
                else
                    say('Stored balances are read when the NPC next opens its menu (not seen yet).')
                end
            elseif sub == 'verify' then
                for _, name in ipairs(orb_data.stores) do
                    say(('%s: %s'):format(name, item_id(name) and 'resolves' or 'NOT FOUND'))
                end
                local bad = 0
                for _, o in ipairs(orb_data.orbs) do
                    if not item_id(o.name) then bad = bad + 1; say('Orb not found in resources: ' .. o.name) end
                end
                say(bad == 0 and 'All orb names resolve.' or (bad .. ' orb name(s) unresolved.'))
            else
                say('//ms orb add|remove <name> | list | known | seals | verify')
            end
        else
            return false
        end
        return true
    end
end
