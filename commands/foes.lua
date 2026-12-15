-- commands/foes.lua: //ms foes: the fifteen Peculiar Foes objectives, and which of them are set.
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local foe_in, foes_data, foe_label, say = ms.foe_in, ms.foes_data, ms.foe_label, ms.say
    local state, toggle_on, zone_name = ms.state, ms.toggle_on, ms.zone_name

    return function(cmd)
        if cmd ~= 'foes' then return false end
        say(('Peculiar Foes: %s (//ms toggle foes on|off)%s'):format(toggle_on('foes') and 'on' or 'off',
            state.roe_known and '' or ', objective list not received yet'))
        local here = foe_in(zone_name())
        for _, f in ipairs(foes_data) do
            say(('  %s%s%s'):format(foe_label(f), state.roe_active[f.id] and ': set' or '',
                f == here and '   <- you are here' or ''))
        end
        return true
    end
end
