-- commands/reset.lua: //ms reset: gets the player out of an NPC conversation that did not close.
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
--
-- Two sides can be waiting. The server: close the last menu the addon answered, with the option 0 / 16384 that
-- record.log shows the game sending when a menu is cancelled. The client: an NPC release (incoming 0x052), as the
-- server sends at the end of a conversation. Layout from Windower's packet fields: a type byte after the four header
-- bytes (0 standard, 1 event, 2 event skipped followed by the menu id). The idea of doing both is superwarp's.
return function(ms)
    local say, state, zone_name = ms.say, ms.state, ms.zone_name

    local function release(kind, menu_id)
        menu_id = menu_id or 0
        windower.packets.inject_incoming(0x052,
            string.char(0, 0, 0, 0, kind, menu_id % 256, math.floor(menu_id / 256) % 256, 0))
    end

    return function(cmd)
        if cmd ~= 'reset' then return false end
        state.busy = nil
        state.hold = os.time() + 60      -- or standing beside the NPC would start the same visit again at once
        local last = state.last_menu
        state.last_menu = nil
        if last and last.where == zone_name() then
            packets.inject(packets.new('outgoing', 0x05B, {
                ['Target'] = last.npc.id, ['Target Index'] = last.npc.index,
                ['Option Index'] = 0, ['_unknown1'] = 16384, ['Automated Message'] = false,
                ['Zone'] = last.menu.zone, ['Menu ID'] = last.menu.id,
            }))
            release(2, last.menu.id)
        end
        release(0)
        release(1)
        say('Reset: the visit is cancelled and the conversation closed. NPC visits wait a minute. If you still cannot move, zone or relog.')
        return true
    end
end
