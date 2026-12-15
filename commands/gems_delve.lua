-- commands/gems_delve.lua: //ms gem ... and //ms delve ...: the phantom gem and Delve planchette lists.
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local delve_data, delve_pairs, delve_slots_ok, delves = ms.delve_data, ms.delve_pairs, ms.delve_slots_ok, ms.delves
    local find_item, gem_data, gem_slot_of, gem_slots = ms.find_item, ms.gem_data, ms.gem_slot_of, ms.gem_slots
    local gem_slots_ok, gems, has_ki, in_list = ms.gem_slots_ok, ms.gems, ms.has_ki, ms.in_list
    local norm, save_delves, save_gems, say = ms.norm, ms.save_delves, ms.save_gems, ms.say
    local toggle_on = ms.toggle_on

    return function(cmd, args)
        if cmd == 'gem' then
            local sub = norm(args[1])
            local text = norm((table.concat(args, ' ', 2):gsub('"', '')))
            if sub == 'add' and text ~= '' then
                local hits = {}
                for name in pairs(gem_slots()) do
                    if norm(name):find(text, 1, true) then hits[#hits + 1] = name end
                end
                table.sort(hits)
                if #hits == 0 then
                    say('No known gem matches "' .. text .. '". //ms gem known lists them.')
                elseif #hits > 1 then
                    say('Several match, be more specific: ' .. table.concat(hits, ', '))
                elseif in_list(gems, hits[1]) then
                    say(hits[1] .. ' is already on the list.')
                else
                    gems[#gems + 1] = hits[1]
                    save_gems()
                    say('Keeping stocked: ' .. hits[1])
                end
            elseif sub == 'remove' and text ~= '' then
                for i = #gems, 1, -1 do
                    if norm(gems[i]):find(text, 1, true) then say('Removed ' .. table.remove(gems, i)) end
                end
                save_gems()
            elseif sub == 'list' then
                if #gems == 0 then say('No gems designated. //ms gem add <name>') end
                for i, name in ipairs(gems) do
                    say(('%d. %s [%s]'):format(i, name, has_ki(name) and 'held' or 'missing'))
                end
            elseif sub == 'known' then
                local list = {}
                for name, g in pairs(gem_slots()) do list[#list + 1] = {name = name, slot = g.slot, id = g.id, cost = g.cost} end
                table.sort(list, function(a, b) return a.slot < b.slot end)
                say(#list .. ' phantom gems the NPCs sell, in menu order (slot: name, merit cost):')
                for _, g in ipairs(list) do say(('%d: %s, %d merits'):format(g.slot, g.name, g.cost)) end
            elseif sub == 'verify' then
                for name, want in pairs(gem_data.anchors) do
                    local got = gem_slot_of(name)
                    say(('%s: table slot %s, recorded slot %d -> %s'):format(
                        name, tostring(got), want, got == want and 'OK' or 'MISMATCH'))
                end
                local bad = 0
                for slot, g in pairs(gem_data.gems) do
                    if g.oi ~= slot * 256 + 2 then bad = bad + 1; say(('Slot %d: option %d is not slot*256+2'):format(slot, g.oi)) end
                    if not res.key_items[g.ki] then bad = bad + 1; say(('Slot %d: key item id %d is not in resources'):format(slot, g.ki)) end
                end
                if bad > 0 then say(bad .. ' problem(s) in gem_data.lua.') end
                say(gem_slots_ok() and 'Slots match the recordings.'
                    or 'Slots do NOT match the recordings; gem buying stays off.')
            else
                say('//ms gem add|remove <name> | list | known | verify')
            end
        elseif cmd == 'delve' then
            local sub = norm(args[1])
            local text = norm((table.concat(args, ' ', 2):gsub('"', '')))
            if sub == 'add' and text ~= '' then
                local hits = {}
                for _, c in ipairs(delve_data.colors) do
                    if norm(c):find(text, 1, true) then hits[#hits + 1] = c end
                end
                if #hits ~= 1 then
                    say('Pick one color: ' .. table.concat(delve_data.colors, ', '))
                elseif in_list(delves, hits[1]) then
                    say(hits[1] .. ' is already on the list.')
                else
                    delves[#delves + 1] = hits[1]
                    save_delves()
                    say('Keeping stocked: ' .. hits[1] .. ' yantric planchette')
                    if not toggle_on('delve') then
                        say('Delve trading is switched off, so nothing is traded yet: //ms toggle delve on')
                    end
                end
            elseif sub == 'remove' and text ~= '' then
                for i = #delves, 1, -1 do
                    if norm(delves[i]):find(text, 1, true) then say('Removed ' .. table.remove(delves, i)) end
                end
                save_delves()
            elseif sub == 'list' then
                if #delves == 0 then say('No colors designated. //ms delve add <color>') end
                local map = delve_pairs()
                for i, color in ipairs(delves) do
                    local m = map[color]
                    local rocks = 0
                    if m.rock then
                        local _, c = find_item(m.rock.name)
                        rocks = c or 0
                    end
                    say(('%d. %s planchette [%s], rocks in inventory: %d'):format(
                        i, color, has_ki(m.ki_name) and 'held' or 'missing', rocks))
                end
            elseif sub == 'verify' then
                local map = delve_pairs()
                for _, color in ipairs(delve_data.colors) do
                    local m = map[color]
                    say(('%s: rock %s, planchette key item %s'):format(color,
                        m.rock and ('%s (%d)'):format(m.rock.name, m.rock.id) or 'NOT FOUND',
                        m.ki_id and tostring(m.ki_id) or 'NOT FOUND'))
                end
                say(delve_slots_ok() and 'Matches the recorded trades (rock 8755 to 2529, rock 8756 to 2530).'
                    or 'Does NOT match the recorded trades; delve trading stays off.')
            else
                say('//ms delve add|remove <color> | list | verify')
            end
        else
            return false
        end
        return true
    end
end
