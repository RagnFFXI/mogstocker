-- jobs/limbus.lua: the weekly "???" click in Apollyon and Temenos.
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there)
-- and takes back the names it returns.
return function(ms)
    local char_name, held_count, in_list, item_id = ms.char_name, ms.held_count, ms.in_list, ms.item_id
    local limbus, norm, npcs, save_limbus, say = ms.limbus, ms.norm, ms.npcs, ms.save_limbus, ms.say
    local send_poke, settings, state, toggle_on = ms.send_poke, ms.settings, ms.state, ms.toggle_on
    local warned, zone_name = ms.warned, ms.zone_name

    -- Walk-up clicking for NPCs marked `click = true` in npc_data (the "???" in Apollyon and Temenos).
    -- Each one gives an item (Apollyon Code / Temenos Code) once a week, and only one can be held. So per
    -- character and zone: skip if the code is already held, skip for a week after receiving it, and if a
    -- click brings nothing back (already clicked this week) wait an hour before trying again. If a menu
    -- opens in reply it is closed with option 0; anything else the NPC does is left to the game.
    local clicked = {}   -- [mob id] = time of the last click, so one NPC is not clicked twice in a row

    local function limbus_rec(zone, create)
        local c = char_name()
        if not c then return nil end
        if create then
            limbus[c] = limbus[c] or {}
            limbus[c][zone] = limbus[c][zone] or {received = 0, backoff = 0}
        end
        return limbus[c] and limbus[c][zone]
    end

    local function click_tick()
        if state.busy or state.recording or state.paused or not settings.enabled then return end
        local info, player = windower.ffxi.get_info(), windower.ffxi.get_player()
        if not info.logged_in or not player or player.status ~= 0 or info.mog_house then return end
        if info.menu_open or info.chat_open then return end   -- the player is in a menu or typing: wait
        local zone, now = zone_name(), os.time()
        for _, entry in ipairs(npcs) do
            if entry.click and toggle_on(entry.toggle) and in_list(entry.zones, zone) then
                local rec = limbus_rec(zone)
                local cid = entry.item and item_id(entry.item)
                if entry.item and not cid and not warned[entry.item] then
                    warned[entry.item] = true
                    say('Unknown item name: ' .. entry.item .. ' (clicks will be limited by time only)')
                end
                local week = (entry.days or 7) * 86400
                local blocked = (rec and (now < (rec.received or 0) + week or now < (rec.backoff or 0)))
                    or (cid and held_count(cid) > 0)
                if not blocked then
                    local want = {}
                    for _, n in ipairs(entry.names or {entry.name}) do want[norm(n)] = true end
                    local limit = (entry.range or settings.range) ^ 2
                    for _, m in pairs(windower.ffxi.get_mob_array()) do
                        if m.is_npc and m.name and m.valid_target and want[norm(m.name)] and m.distance <= limit
                           and now - (clicked[m.id] or 0) >= 600 then
                            clicked[m.id] = now
                            local b = {npc = m, entry = entry, key = zone .. ':click',
                                       job = {kind = 'click', name = m.name, steps = {{option = 0}}}}
                            state.busy = b
                            local before = cid and held_count(cid) or 0
                            say(('Clicking %s in %s.'):format(m.name, zone))
                            send_poke(m)
                            coroutine.schedule(function() if state.busy == b then state.busy = nil end end, 6)
                            coroutine.schedule(function()
                                local r = limbus_rec(zone, true)
                                if not cid then
                                    r.received = os.time()
                                elseif held_count(cid) > before then
                                    r.received, r.backoff = os.time(), 0
                                    say('Received ' .. entry.item .. '.')
                                else
                                    r.backoff = os.time() + 3600
                                    say(('No %s received (probably already clicked this week). Trying again in an hour.')
                                        :format(entry.item))
                                end
                                save_limbus()
                            end, 7)
                            return
                        end
                    end
                end
            end
        end
    end

    return {limbus_rec = limbus_rec, click_tick = click_tick}
end
