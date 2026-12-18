-- commands/abyssea.lua: //ms abyssea: the Abyssea monsters that can be popped with what is in the bags, and the ones
-- picked. //ms pop: pop the one whose ??? the player is at.
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local abyssea, norm, say, toggle_on = ms.abyssea, ms.norm, ms.say, ms.toggle_on

    return function(cmd, args)
        if cmd == 'pop' then abyssea.pop_now(norm((table.concat(args, ' '):gsub('"', '')))); return true end
        if cmd ~= 'abyssea' then return false end
        local sub, text = norm(args[1]), norm((table.concat(args, ' ', 2):gsub('"', '')))
        if sub == 'add' or sub == 'remove' then
            if not text:find('%a') then say('//ms abyssea add|remove <part of a name, a zone, or all>'); return true end
            local hits = abyssea.find(text)
            if #hits == 0 then say('No Abyssea monster popped with items matches "' .. text .. '".'); return true end
            abyssea.pick(hits, sub == 'add')
            say(('%s %s.'):format(sub == 'add' and 'Picked' or 'Dropped', #hits == 1 and hits[1].name or #hits .. ' monsters'))
            return true
        end
        local any = false
        for _, z in ipairs(abyssea.list()) do
            if z.picked > 0 or z.ready > 0 then
                any = true
                say(('%s: %d ready, %d picked'):format(z.zone, z.ready, z.picked))
                for _, nm in ipairs(z.nms) do
                    if nm.picked or nm.state == 'ready' then
                        say(('  %s %s (%s): %s%s'):format(nm.picked and '[x]' or '[ ]', nm.name, nm.at, nm.full,
                            nm.ki_held and ' (its key item is held)' or ''))
                    end
                end
            end
        end
        if not any then say('No pop items held, and no Abyssea monsters picked. //ms abyssea add <name, zone or all>, or the Abyssea tab of //ms ui.') end
        say('At a ???: //ms pop. Popping the picked ones by walking up to them: '
            .. (toggle_on('abyssea_pop') and 'on' or 'off (//ms toggle abyssea_pop on)'))
        return true
    end
end
