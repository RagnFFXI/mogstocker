-- commands/geas.lua: //ms geas: the Geas Fete monsters picked, and what each one's key item still needs.
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local geas, norm, say = ms.geas, ms.norm, ms.say

    return function(cmd, args)
        if cmd ~= 'geas' then return false end
        local sub, text = norm(args[1]), norm((table.concat(args, ' ', 2):gsub('"', '')))
        if sub == 'add' or sub == 'remove' then
            if not text:find('%a') then say('//ms geas add|remove <part of a name, a zone, or all>'); return true end
            local hits = geas.find(text)
            if #hits == 0 then say('No Geas Fete monster matches "' .. text .. '".'); return true end
            geas.pick(hits, sub == 'add')
            say(('%s %s.'):format(sub == 'add' and 'Picked' or 'Dropped', #hits == 1 and hits[1].name or #hits .. ' monsters'))
            return true
        end
        local zones, lens = geas.list()
        local any = false
        for _, z in ipairs(zones) do
            if z.picked > 0 then
                any = true
                say(('%s (%s, %s): %d picked, %d ready to trade, %d key items held'):format(
                    z.zone, z.npc, z.at, z.picked, z.ready, z.held))
                for _, t in ipairs(z.tiers) do
                    for _, nm in ipairs(t.nms) do
                        if nm.picked then say(('  %s: %s%s'):format(nm.name, nm.full, t.by_hand and ' (trade by hand)' or '')) end
                    end
                end
            end
        end
        if not any then say('No Geas Fete monsters picked. //ms geas add <name, zone or all>, or the Geas Fete tab of //ms ui.') end
        say('Lens: ' .. (lens or 'none held (needed to pop a monster)') .. '. Trades: ' .. (ms.toggle_on('geas_trade') and 'on' or 'off (//ms toggle geas_trade on)'))
        return true
    end
end
