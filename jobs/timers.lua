-- jobs/timers.lua: when timed key items (Moglophone, Mystical canteen) can be collected again: each collection
-- seen starts a timer, and a reminder comes when one is ready.
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there)
-- and takes back the names it returns.
return function(ms)
    local char_name, ki_count, npcs, save_timers, say = ms.char_name, ms.ki_count, ms.npcs, ms.save_timers, ms.say
    local timers = ms.timers

    -- timers: Moglophone and Mystical canteen come back a fixed time after each collection.
    -- `charges` is how many the NPC can hold (Pilgrim Moogle 1, Incantrix 3); each collection
    -- frees its charge again `hours` later. Everything is estimated from collections seen here.
    local function timer_rec(key, create)
        local c = char_name()
        if not c then return nil end
        if create then
            timers[c] = timers[c] or {}
            timers[c][key] = timers[c][key] or {taken = {}, backoff = 0}
        end
        return timers[c] and timers[c][key]
    end

    -- charges available now, and the unix time the next one returns (nil if none are waiting)
    local function timer_state(t)
        local rec = timer_rec(t.key)
        local window = (t.hours or 21) * 3600
        local now, used, soonest = os.time(), 0, nil
        for _, ts in ipairs(rec and rec.taken or {}) do
            if now < ts + window then
                used = used + 1
                soonest = soonest and math.min(soonest, ts + window) or ts + window
            end
        end
        local avail = (t.charges or 1) - used
        if rec and (rec.backoff or 0) > now then
            avail = 0
            soonest = soonest and math.min(soonest, rec.backoff) or rec.backoff
        end
        return math.max(avail, 0), soonest
    end

    local function timer_defs()
        local defs = {}
        for _, e in ipairs(npcs) do
            for _, j in ipairs(e.jobs) do
                if j.timer then
                    defs[#defs + 1] = {key = j.timer.key, t = j.timer, ki = j.name, npc = e.name, zone = e.zones[1]}
                end
            end
        end
        return defs
    end

    local function fmt_wait(secs)
        secs = math.max(secs, 0)
        return ('%dh %02dm'):format(math.floor(secs / 3600), math.floor((secs % 3600) / 60))
    end

    -- Notice a collection whenever the held count of a timed key item goes up, however it
    -- happened (this addon or by hand), and start that charge's timer.
    local timer_seen = {}
    local timer_reported = {}   -- [char:key] = what the NPC's menu last said was ready
    -- The held counts are not trusted right after the addon loads, a login or a zone change: the key item
    -- list can still be filling in, and a list that goes from empty to full must not look like a collection.
    local timer_quiet_until = os.time() + 20

    -- start the timer for one more charge of a timed key item
    local function record_take(d)
        local rec = timer_rec(d.key, true)
        rec.taken[#rec.taken + 1] = os.time()
        rec.backoff = 0
        while #rec.taken > (d.t.charges or 1) do table.remove(rec.taken, 1) end
        save_timers()
        say(('Noted: %s collected. That charge is back in %d hours.'):format(d.ki, d.t.hours or 21))
    end

    -- true if a collection was already noted in the last minute or so (the job and the watcher can both see it)
    local function recent_take(d)
        local rec = timer_rec(d.key)
        local last = rec and rec.taken[#rec.taken]
        return last ~= nil and os.time() - last < 90
    end

    -- Notice a collection whenever the held count of a timed key item goes up, however it happened
    -- (this addon or by hand), and start that charge's timer.
    local function observe_timer_kis()
        local c, info = char_name(), windower.ffxi.get_info()
        if not c or not info or not info.logged_in then return end
        local quiet = os.time() < timer_quiet_until
        for _, d in ipairs(timer_defs()) do
            local count = ki_count(d.ki)
            local seen_key = c .. ':' .. d.key
            if count ~= nil and not quiet then
                local prev = timer_seen[seen_key]
                if prev ~= nil and count > prev and not recent_take(d) then record_take(d) end
                timer_seen[seen_key] = count
            end
        end
    end

    -- Tell the player when a timed key item can be collected again: while online as it happens,
    -- and shortly after login if it came due while they were away. Only for items with some
    -- history, so a character that has never collected one is not nagged.
    local timer_notified, timer_checked, timer_observed, login_time = {}, 0, 0, os.time()
    local function timer_reminders()
        local now = os.time()
        -- keep the held counts fresh (every few seconds) so a collection is noticed the moment it happens
        if now - timer_observed >= 5 then
            timer_observed = now
            observe_timer_kis()
        end
        if now - timer_checked < 30 or now - login_time < 20 then return end
        timer_checked = now
        local info, c = windower.ffxi.get_info(), char_name()
        if not info or not info.logged_in or not c then return end
        for _, d in ipairs(timer_defs()) do
            local rec = timer_rec(d.key)
            local held = ki_count(d.ki)
            local avail = timer_state(d.t)
            local k = c .. ':' .. d.key
            if not rec or held == nil or held > 0 or avail == 0 then
                timer_notified[k] = nil
            elseif not timer_notified[k] then
                timer_notified[k] = true
                say(('%s is ready to collect from %s (%s)%s.'):format(
                    d.ki, d.npc, tostring(d.zone), avail > 1 and (', about %d waiting there'):format(avail) or ''))
            end
        end
    end

    windower.register_event('login', function()
        login_time, timer_notified, timer_seen, timer_quiet_until = os.time(), {}, {}, os.time() + 20
    end)

    windower.register_event('zone change', function()
        timer_seen, timer_quiet_until = {}, os.time() + 20   -- retake the baseline once the new zone has settled
    end)


    -- a timed key item a visit just collected: start its timer, unless the watcher above already noted it
    local function note_collected(job)
        for _, d in ipairs(timer_defs()) do
            if d.key == job.timer.key then
                if not recent_take(d) then record_take(d) end
                timer_seen[(char_name() or '') .. ':' .. d.key] = ki_count(job.name)
            end
        end
    end

    return {timer_rec = timer_rec, timer_state = timer_state, timer_defs = timer_defs, fmt_wait = fmt_wait,
            timer_reported = timer_reported, observe_timer_kis = observe_timer_kis,
            timer_reminders = timer_reminders, note_collected = note_collected}
end
