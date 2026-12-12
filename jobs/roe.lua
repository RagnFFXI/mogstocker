-- jobs/roe.lua: keeps the Records of Eminence objectives listed in roe_data.lua set while their reward key item is
-- not held (the Ambuscade primers). Works anywhere; one objective packet per tick, at most one try a minute, and
-- after three tries the objective still has not appeared it says so once and tries only every 30 minutes.
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there)
-- and takes back the names it returns.
return function(ms)
    local has_ki, roe_data, say, set_objective = ms.has_ki, ms.roe_data, ms.say, ms.set_objective
    local settings, state, toggle_on = ms.settings, ms.state, ms.toggle_on

    local tried = {}    -- [objective id] = {at = last try, n = tries since it was last seen set, warned, full}

    local function tick()
        if state.recording or state.paused or state.busy or not settings.enabled or not state.roe_known then return end
        local info = windower.ffxi.get_info()
        if not info or not info.logged_in then return end
        local now = os.time()
        for _, r in ipairs(roe_data) do
            local id = r.objective
            if not toggle_on(r.toggle) or state.roe_active[id] or has_ki(r.reward) ~= false then
                tried[id] = nil     -- switched off, already set, or the reward is held (or unknown): nothing to do
            else
                local t = tried[id] or {at = 0, n = 0}
                tried[id] = t
                if t.n >= 3 and not t.warned and now - t.at >= 60 then
                    t.warned = true
                    say(('The objective %s was not accepted after 3 tries. Is Ambuscade unlocked (Gorpa-Masorpa in '
                        .. 'Mhaura)? Trying again every 30 minutes.'):format(r.label))
                end
                if now - t.at >= (t.n >= 3 and 1800 or 60) then
                    if state.roe_count >= 30 then
                        if now - (t.full or 0) >= 300 then
                            t.full = now
                            say('All 30 Records of Eminence slots are in use, so ' .. r.label .. ' was not set.')
                        end
                        return
                    end
                    t.at, t.n = now, t.n + 1
                    if t.n <= 3 then say(('Setting the Records of Eminence objective %s.'):format(r.label)) end
                    set_objective(id)
                    return
                end
            end
        end
    end

    return {tick = tick}
end
