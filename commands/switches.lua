-- commands/switches.lua: //ms toggle(s), click and ui: the on/off switches and the window.
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local limbus_rec, norm, npcs, nui_ok = ms.limbus_rec, ms.norm, ms.npcs, ms.nui_ok
    local nui_ui, save_toggles, say, set_toggle = ms.nui_ui, ms.save_toggles, ms.say, ms.set_toggle
    local settings, toggle_on, toggles, ui, ui_ok = ms.settings, ms.toggle_on, ms.toggles, ms.ui, ms.ui_ok
    local roe_data, spending = ms.roe_data, ms.spending

    return function(cmd, args)
        if cmd == 'toggle' or cmd == 'toggles' then
            -- every on/off switch the window has, by name
            local names, known = {}, {}
            local function note(n) if n and not known[n] then known[n] = true; names[#names + 1] = n end end
            for _, e in ipairs(npcs) do
                note(e.toggle)
                for _, j in ipairs(e.jobs) do note(j.toggle) end
            end
            for _, r in ipairs(roe_data) do note(r.toggle) end
            note('foes')                                    -- Peculiar Foes (jobs/foes.lua)
            note('other_bags')                              -- items from the satchel, sack and case (jobs/bags.lua)
            note('abyssea_pop')                             -- Abyssea pops (jobs/abyssea.lua)
            local which, state = norm(args[1]), norm(args[2])
            if known[which] and (state == 'on' or state == 'off') then
                local other = set_toggle(which, state == 'on')
                local s = spending[which]
                say(('%s: %s%s'):format(which, state, state == 'on' and s and ' (costs: ' .. s.cost .. ')' or ''))
                if other then say(('%s: off (only one of the two can be on)'):format(other)) end
            else
                for _, n in ipairs(names) do say(('  %-12s %s'):format(n, toggle_on(n) and 'on' or 'off')) end
                say('//ms toggle <name> on|off')
            end
        elseif cmd == 'click' then
            local sub = norm(args[1])
            if sub == 'on' or sub == 'off' then
                toggles.limbus = (sub == 'on')        -- the same switch as the window's Limbus row
                save_toggles()
                say('Clicking the listed "???" NPCs: ' .. sub)
            else
                say(('Clicking "???" NPCs: %s. //ms click on | off'):format(toggle_on('limbus') and 'on' or 'off'))
                for _, e in ipairs(npcs) do
                    if e.click then
                        local z = e.zones[1]
                        local rec = limbus_rec(z)
                        local when = 'no click recorded yet'
                        if rec and (rec.received or 0) > 0 then
                            when = os.date('last received %a %d %b %H:%M, next after ', rec.received)
                                .. os.date('%a %d %b %H:%M', rec.received + (e.days or 7) * 86400)
                        end
                        say(('  %s (%s): %s'):format(z, tostring(e.item), when))
                    end
                end
            end
        elseif cmd == 'ui' then
            local function backend()
                if settings.ui_backend ~= 'texts' and nui_ok and type(nui_ui) == 'table' and nui_ui.available
                   and not nui_ui.dead() then
                    return nui_ui, 'nui'
                end
                if ui_ok and type(ui) == 'table' and ui.toggle then return ui, 'texts' end
            end
            local sub = norm(args[1])
            local b, which = backend()
            if sub == 'backend' then
                if args[2] == 'auto' or args[2] == 'texts' then
                    settings.ui_backend = args[2]
                    settings:save()
                    say('Window style: ' .. args[2] .. '. Close and reopen the window (//ms ui) to switch.')
                else
                    say('//ms ui backend auto | texts')
                end
            elseif sub == 'status' then
                say(('window: %s (setting: %s)'):format(which or 'none', tostring(settings.ui_backend)))
                if nui_ok and type(nui_ui) == 'table' then
                    if nui_ui.available then
                        local st = nui_ui.status()
                        say('  nui: ' .. tostring(st.describe or st.message))
                    else
                        say('  nui not available (build libs/_mogstocker.dll, see plugin/README.md): ' .. tostring(nui_ui.reason))
                    end
                else
                    say('  nui module failed to load: ' .. tostring(nui_ui))
                end
                if not ui_ok then say('  plain window failed to load: ' .. tostring(ui)) end
            elseif not b then
                say('No window could be loaded: ' .. tostring(ui))
            else
                for _, other in ipairs({ui, nui_ui}) do                -- only one window at a time
                    if other ~= b and type(other) == 'table' and other.hide then pcall(other.hide) end
                end
                local ok, err
                if sub == 'pos' and tonumber(args[2]) and tonumber(args[3]) then
                    settings.ui_x, settings.ui_y = tonumber(args[2]), tonumber(args[3])
                    settings:save()
                    ok, err = pcall(b.refresh)
                elseif sub == 'off' or sub == 'close' then
                    ok, err = pcall(b.hide)
                elseif sub == 'on' or sub == 'open' then
                    ok, err = pcall(b.show)
                else
                    ok, err = pcall(b.toggle)
                end
                if not ok then say('Window error: ' .. tostring(err)) end
            end
        else
            return false
        end
        return true
    end
end
