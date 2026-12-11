-- jobs/key_items.lua: the job kinds that fetch key items: from a menu (ki, also each phantom gem), several from one
-- choice (ki_set), by trade (each Delve color), and the list kinds the player fills in (gems, delve, orbs).
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there)
-- and takes back the names it returns.
return function(ms)
    local decline, delve_jobs, find_item, gem_jobs = ms.decline, ms.delve_jobs, ms.find_item, ms.gem_jobs
    local gem_slots, has_ki, job_kinds, ki_count = ms.gem_slots, ms.has_ki, ms.job_kinds, ms.ki_count
    local last_try, note_collected, orb_jobs, request = ms.last_try, ms.note_collected, ms.orb_jobs, ms.request
    local save_timers, say, send_trade, timer_rec = ms.save_timers, ms.say, ms.send_trade, ms.timer_rec
    local timer_state, warned = ms.timer_state, ms.warned

    local function always() return true end

    -- a key item from the NPC's menu (also each designated phantom gem, with gem_cost)
    job_kinds.ki = {
        needed = function(_, job)
            local c = ki_count(job.name)
            if c == nil and not warned[job.name] then
                warned[job.name] = true
                say('Unknown key item name: ' .. job.name .. ' (run //ms check)')
            end
            return c ~= nil and c < (job.want or 1) and (not job.timer or timer_state(job.timer) > 0)
                and (not job.requires or has_ki(job.requires) == true)   -- e.g. the I.D. tag the Nyzul orders take
        end,
        open = function(b)
            b.before = ki_count(b.job.name)
            request(b)
        end,
        -- the gem NPCs' menu shows the merit points (parameter 3): do not try a gem we cannot pay for
        menu = function(b)
            local job, merits = b.job, b.menu.params[3]
            if not job.gem_cost or merits >= job.gem_cost then return false end
            say(('Not enough merit points for %s (have %d, need %d).'):format(job.name, merits, job.gem_cost))
            decline(b)
            return true
        end,
        after = function(b, replayed)
            local job, key, before = b.job, b.key, b.before
            if not (before and replayed) then return end
            -- multi-copy jobs (e.g. Moglophone II, want = 3): if that purchase added a copy and we
            -- are still short, clear the retry timer so the next tick buys another. No progress
            -- (out of segments, say) leaves the normal retry delay in place.
            if job.want then
                coroutine.sleep(1.5)
                local now = ki_count(job.name)
                if now and now > before and now < job.want then last_try[key] = 0 end
            end
            -- A timed key item: the NPC answers a moment before the key item list updates, so wait for it (up to
            -- ~8 s) instead of judging after a fixed pause. Arrived: start its timer. Not arrived: it is probably
            -- still on cooldown, so wait an hour.
            if job.timer then
                local got = false
                for _ = 1, 16 do
                    coroutine.sleep(0.5)
                    local now = ki_count(job.name)
                    if now and now > before then got = true; break end
                end
                if got then
                    note_collected(job)        -- start its timer (jobs/timers.lua)
                else
                    local rec = timer_rec(job.timer.key, true)
                    rec.backoff = os.time() + 3600
                    save_timers()
                    say(('%s was not received, so it is probably still on cooldown. Trying again in an hour. '
                        .. 'If you know the time left: //ms timer set %s <hours>'):format(job.name, job.timer.key))
                end
            end
        end,
    }

    -- several key items from one menu choice: runs when any one of `names` is missing
    job_kinds.ki_set = {
        needed = function(_, job)
            for _, n in ipairs(job.names) do
                local h = has_ki(n)
                if h == nil and not warned[n] then
                    warned[n] = true
                    say('Unknown key item name: ' .. n .. ' (run //ms check)')
                end
                if h == false then return true end
            end
            return false
        end,
    }

    -- trade `item` to the NPC for key item `gives` (each designated Delve color)
    job_kinds.trade = {
        needed = function(_, job)
            local h = has_ki(job.gives)
            local slot = find_item(job.item)
            return h == false and slot ~= nil
        end,
        open = function(b)
            local slot, count = find_item(b.job.item)
            say(('Trading %s to %s. Hold still for a moment.'):format(b.job.item, b.npc.name))
            send_trade(b.npc, slot, math.min(b.job.count or 1, count))
        end,
    }

    -- the list kinds: one job per item on the player's list
    job_kinds.gems  = {expand = gem_jobs,   recorded = function() return next(gem_slots()) ~= nil end}
    job_kinds.delve = {expand = delve_jobs, recorded = always}
    job_kinds.orbs  = {expand = orb_jobs,   recorded = always}

    return {}
end
