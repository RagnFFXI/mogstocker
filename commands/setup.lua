-- commands/setup.lua: //ms setup: what is free, what costs something, and which of it is on. Also the welcome a new
-- player gets once, a few seconds after the first login with the addon.
-- Part of Mog Stocker: mogstocker.lua loads it with the shared table `ms` (see "commands" there) and
-- asks the returned function about every command; it returns true when it handled the command.
return function(ms)
    local char_name, new_player, npcs, nui_ok = ms.char_name, ms.new_player, ms.npcs, ms.nui_ok
    local nui_ui, say, settings, spending = ms.nui_ui, ms.say, ms.settings, ms.spending
    local toggle_on, ui, ui_ok = ms.toggle_on, ms.ui, ms.ui_ok
    local lists = {gems = ms.gems, orbs = ms.orbs}

    local function open_window()
        local b
        if settings.ui_backend ~= 'texts' and nui_ok and type(nui_ui) == 'table' and nui_ui.available
           and not nui_ui.dead() then
            b = nui_ui
        elseif ui_ok and type(ui) == 'table' and ui.show then
            b = ui
        end
        return b ~= nil and (pcall(b.show))
    end

    local function show()
        local names, free = {}, {}
        for name in pairs(spending) do names[#names + 1] = name end
        table.sort(names)
        say('These cost something, so they run only while switched on:')
        for _, name in ipairs(names) do
            local mark = toggle_on(name) and 'on ' or 'off'
            if toggle_on(name) and lists[name] and #lists[name] == 0 then mark = ' - ' end   -- on, but nothing picked
            say(('  [%s] %-12s %s%s'):format(mark, name, spending[name].cost, mark == ' - ' and ' (none picked)' or ''))
        end
        local function note(t)
            if t and not spending[t] and not free[t] then free[t] = true; free[#free + 1] = t end
        end
        for _, e in ipairs(npcs) do
            note(e.toggle)
            for _, job in ipairs(e.jobs) do note(job.toggle) end
        end
        table.sort(free)
        local parts = {}
        for _, t in ipairs(free) do parts[#parts + 1] = t .. (toggle_on(t) and '' or ' (off)') end
        say('Free, on from the start: ' .. table.concat(parts, ', '))
        say('Switch any of them with //ms toggle <name> on|off, or click it in the window (//ms ui).')
    end

    -- once, for a player who has never had the addon: after login, when chat is readable
    local greeted = not new_player
    local function greet()
        if greeted or not char_name() then return end
        greeted = true
        say(new_player == 'damaged'
            and 'Your saved switches (toggles.lua) could not be read, so everything that costs something is off.'
            or 'Welcome to Mog Stocker. Nothing is spent or traded until you switch it on.')
        show()
        if not open_window() then say('Type //ms setup to see this list again.') end
    end
    if not greeted then
        coroutine.schedule(greet, 5)                                        -- loaded while already logged in
        windower.register_event('login', function() coroutine.schedule(greet, 10) end)
    end

    return function(cmd)
        if cmd ~= 'setup' then return false end
        show()
        open_window()
        return true
    end
end
