-- commands/foes.lua: //ms foes: which of the fifteen Peculiar Foes are still to do this version update.
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local foes, foes_data, norm, say = ms.foes, ms.foes_data, ms.norm, ms.say
    local toggle_on = ms.toggle_on

    return function(cmd, args)
        if cmd ~= 'foes' then return false end
        local sub, which = norm(args[1]), norm(args[2])
        if sub == 'done' or sub == 'todo' then
            for _, f in ipairs(foes_data) do
                if which == 'all' or which == norm(f.number) then
                    foes.mark(f, sub == 'done' and 'marked' or nil)
                    say(('%s: %s'):format(foes.label(f), sub == 'done' and 'marked done' or 'to do'))
                end
            end
            if which == '' then say('//ms foes done|todo <number, e.g. XI> | all') end
            return true
        end
        local todo, finished = foes.list()
        say(('Peculiar Foes: %d to do, %d done since the last version update.%s'):format(#todo, #finished,
            toggle_on('foes') and '' or ' Setting objectives is off: //ms toggle foes on'))
        for _, r in ipairs(todo) do
            say(('  [ ] %-5s %s (%s)%s%s'):format(r.foe.number, r.foe.zone, r.foe.at, r.maybe and ' ?' or '',
                r.set and '  set now' or ''))
        end
        if #finished > 0 then
            local names = {}
            for _, r in ipairs(finished) do names[#names + 1] = r.foe.number .. ' ' .. r.foe.zone end
            say('  Done: ' .. table.concat(names, ', '))
        end
        say(foes.here())
        say('? = done before, maybe already this update. Wrong? //ms foes done XI, //ms foes todo XI, or click it in the window.')
        return true
    end
end
