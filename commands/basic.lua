-- commands/basic.lua: //ms on, off, resume, now, record, chatlog, check, ki, and the Curio stock list (stock add/remove/list).
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local gem_data, item_id, job_label, ki_list = ms.gem_data, ms.item_id, ms.job_label, ms.ki_list
    local last_try, norm, npcs, save_stock = ms.last_try, ms.norm, ms.npcs, ms.save_stock
    local say, settings, sorted_stock_names, state = ms.say, ms.settings, ms.sorted_stock_names, ms.state
    local stock, toggle_on = ms.stock, ms.toggle_on

    return function(cmd, args)
        if cmd == 'on' or cmd == 'off' then
            settings.enabled = (cmd == 'on'); settings:save()
            say('Auto-restock ' .. cmd)
        elseif cmd == 'record' then
            state.recording = (norm(args[1]) ~= 'off')
            say('Recording ' .. (state.recording and 'ON (automation paused). Do the transaction by hand.' or 'OFF')
                .. ' Log: addons/mogstocker/record.log')
        elseif cmd == 'chatlog' then
            local sub = norm(args[1])
            if sub == 'on' or sub == 'off' then
                settings.chat_log = (sub == 'on'); settings:save()
                say('Chat log ' .. sub:upper() .. (sub == 'on' and ': every Mog Stocker line also goes to'
                    .. ' addons/mogstocker/chat.log' or ''))
            else
                say('Chat log: ' .. (settings.chat_log and 'on' or 'off') .. '. //ms chatlog on | off')
            end
        elseif cmd == 'check' then
            local bad = 0
            for _, e in ipairs(npcs) do
                for _, j in ipairs(e.jobs) do
                    if j.kind == 'ki_set' then
                        for _, n in ipairs(j.names) do
                            if not ki_list(n) then bad = bad + 1; say('Unresolved: ' .. n) end
                        end
                    elseif (j.kind == 'ki' and not ki_list(j.name))
                    or (j.kind == 'trade' and (not ki_list(j.gives) or not item_id(j.item))) then
                        bad = bad + 1; say('Unresolved: ' .. e.name .. ' / ' .. job_label(j))
                    end
                end
            end
            for name in pairs(gem_data.anchors) do
                if not ki_list(name) then bad = bad + 1; say('Unresolved gem name: ' .. name) end
            end
            say(bad == 0 and 'All names resolve.' or (bad .. ' unresolved name(s).'))
        elseif cmd == 'resume' then
            state.paused = false
            say('Resumed.')
        elseif cmd == 'now' then
            for k in pairs(last_try) do last_try[k] = nil end
            state.paused = false
            say('Retry timers cleared; jobs will run again when you are near their NPCs.')
        elseif cmd == 'stock' or cmd == 'add' or cmd == 'remove' or cmd == 'list' then
            if cmd ~= 'stock' then table.insert(args, 1, cmd) end
            local sub = norm(args[1])
            if sub == 'add' and #args >= 3 then
                local n = tonumber(args[#args])
                local name = (table.concat(args, ' ', 2, #args - 1):gsub('"', ''))
                if not n or n < 1 then
                    say('Usage: //ms stock add <item name> <stacks>')
                elseif not item_id(name) then
                    say('Unknown item: ' .. name)
                else
                    name = res.items[item_id(name)].en  -- store the proper in-game name
                    stock[name] = {enabled = true, stacks = math.floor(n)}
                    save_stock()
                    say(('Keeping %d stack(s) of %s.'):format(math.floor(n), name))
                    if not toggle_on('curio') then
                        say('The Curio shop is switched off, so nothing is bought yet: //ms toggle curio on (or the Curio tab of //ms ui).')
                    end
                end
            elseif sub == 'remove' and args[2] then
                local want = norm((table.concat(args, ' ', 2):gsub('"', '')))
                for k in pairs(stock) do
                    if norm(k) == want then stock[k] = nil end
                end
                save_stock()
                say('Removed ' .. want)
            elseif sub == 'list' then
                local names = sorted_stock_names()
                if #names == 0 then say('Stock list is empty.') end
                for _, name in ipairs(names) do
                    say(('[%s] %s: %d stack(s)'):format(stock[name].enabled ~= false and 'x' or ' ', name, stock[name].stacks))
                end
            else
                say('//ms stock add <item name> <stacks> | remove <item name> | list')
            end
        elseif cmd == 'ki' and args[1] then
            local want = norm((table.concat(args, ' '):gsub('"', '')))
            local found = 0
            for _, id in ipairs(windower.ffxi.get_key_items()) do
                local k = res.key_items[id]
                if k and norm(k.en):find(want, 1, true) then
                    found = found + 1
                    say(('Held key item %d: %s'):format(id, k.en))
                end
            end
            if found == 0 then say('No held key item matches "' .. want .. '"') end
        else
            return false
        end
        return true
    end
end
