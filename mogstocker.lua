-- Mog Stocker. Copyright (c) 2026, RagnAsura. BSD 3-Clause License: see LICENSE.
_addon.name     = 'mogstocker'
_addon.author   = 'RagnAsura'
_addon.version  = '0.11.0'
_addon.commands = {'mogstocker', 'ms', 'restock', 'rs'}

require('luau')
packets = require('packets')
res     = require('resources')
config  = require('config')

local npcs = require('npc_data')
local gem_data = require('gem_data')
local delve_data = require('delve_data')
local unm_data = require('unm_data')
local orb_data = require('orb_data')
local foes_data = require('foes_data')       -- the fifteen Peculiar Foes objectives, one per zone
local spending = require('spending')         -- what each switch can cost; those start switched off
local roe_data = require('roe_data')         -- Records of Eminence objectives kept set (Ambuscade primers)
local ui_ok, ui = pcall(require, 'mogstocker_ui')        -- the clickable window, plain (texts library); optional
local nui_ok, nui_ui = pcall(require, 'mogstocker_nui')  -- the same window in the game's own style; needs libs/_mogstocker.dll

local defaults = {
    enabled    = true,
    range      = 5.5,   -- yalms
    retry      = 900,   -- seconds before re-trying the same job
    step_delay = 0.7,   -- seconds between menu choices
    bags       = {0},   -- bags counted toward stock (0 inventory, 5 satchel, 6 sack, 7 case)
    unm_mode   = 'junction',  -- Unity NM objectives: 'off', 'junction' (near an Ethereal Junction) or 'zone'
    unm_range  = 30,    -- yalms from an Ethereal Junction that counts as near
    unm_cleanup = true, -- cancel objectives this addon set once you leave that NM's zone
    unm_cleanup_all = false, -- also cancel Unity NM objectives you set by hand for other zones
    ui_x = 200,         -- position of the //ms ui window (drag its title bar)
    ui_y = 150,
    ui_rows = 18,       -- the plain window's size: rows of text and characters per row (drag the corner grip)
    ui_cols = 66,
    ui_w = 520,         -- the nui window's size in pixels (drag the corner)
    ui_h = 460,
    ui_backend = 'auto', -- 'auto': the nui window if it is built, else the plain one; 'texts': always the plain one
    chat_log   = false,  -- also write every Mog Stocker chat line, and each //ms command typed, to chat.log
}
local settings = config.load(defaults)

-- Flags and state shared by every part of the addon (and, after stage 4, by its modules):
--   busy       the visit in progress (nil when idle)       paused     an order was cancelled; //ms resume
--   recording  //ms record is on                           learning   Unity NM name waiting for an objective set by hand
--   last_menu  the latest NPC menu the addon answered, {npc, menu}, so //ms reset can close it
--   hold       no NPC visit starts before this time (a minute after //ms reset)
--   roe_active / roe_count / roe_known  the active Records of Eminence objectives (from packet 0x111)
local state = {busy = nil, recording = false, paused = false, learning = nil,
               roe_active = {}, roe_count = 0, roe_known = false, last_menu = nil, hold = 0}
local last_try, warned, reminded = {}, {}, {}
local approached = {}   -- [npc@zone] = the last time we saw the player within range of it

-- Saved lists live in plain Lua files next to the addon (mogstocker_store.lua reads and writes them): the
-- config library writes XML, and item names with spaces/apostrophes cannot be XML element names.
local store = require('mogstocker_store')
local function saved_path(file) return windower.addon_path .. file end

-- stock[name] = {enabled = true, stacks = 2}
local stock_path = saved_path('stock.lua')
local stock = store.load(stock_path)
local function save_stock() store.save(stock_path, stock, {inline_at = 1}) end

local function sorted_stock_names()
    local names = {}
    for name in pairs(stock) do names[#names + 1] = name end
    table.sort(names)
    return names
end

-- Phantom gems the player wants kept stocked, in priority order: {'Avatar phantom gem', ...}
local gems_path = saved_path('gems.lua')
local gems = store.load(gems_path)
local function save_gems() store.save(gems_path, gems) end

-- Delve planchette colors the player wants kept stocked: {'Celadon', 'Zaffre', ...}; on the first run every color is on
local delves_path = saved_path('delves.lua')
local delves = store.load(delves_path, function()
    local all = {}
    for _, c in ipairs(delve_data.colors) do all[#all + 1] = c end
    return all
end)
local function save_delves() store.save(delves_path, delves) end

-- When timed key items (Moglophone, Mystical canteen) were collected, per character:
-- timers[name][key] = {taken = {unix times}, backoff = unix time}
local timers_path = saved_path('timers.lua')
local timers = store.load(timers_path)
local function save_timers()
    store.save(timers_path, timers,
        {header = '-- per character: [name][timer key] = {taken = {unix times collected}, backoff = unix time}'})
end

-- Weekly Limbus ??? clicks, per character and zone: limbus[name][zone] = {received = unix, backoff = unix}
local limbus_path = saved_path('limbus.lua')
local limbus = store.load(limbus_path)
local function save_limbus()
    store.save(limbus_path, limbus,
        {header = '-- per character and zone: when the weekly code was last received, and a retry-after time'})
end

-- On/off switches for each automatic job (set in the //ms ui window), kept in toggles.lua.
-- What is free is on unless switched off; what costs something (spending.lua) is off until switched on.
local toggles_path = saved_path('toggles.lua')
local toggles = store.load(toggles_path)
local function save_toggles() store.save(toggles_path, toggles) end
local off_by_default = {primer1 = true, primer2 = true}
for name, s in pairs(spending) do if not s.listed then off_by_default[name] = true end end

-- Before 0.3.0 five of the spending switches started on. A saved switch file from then (it has no `_spending_off`
-- mark) belongs to someone already using them, so they are written down as on and nothing changes for that player.
-- No file, or one that cannot be read, is treated as a new player: everything that spends stays off.
local new_player = false     -- or 'new', or 'damaged' when the file is there but cannot be read
if not toggles._spending_off then
    if loadfile(toggles_path) then
        for _, name in ipairs({'moglophone2', 'wildskeeper', 'sinister', 'delve', 'deposit'}) do
            if toggles[name] == nil then toggles[name] = true end
        end
    else
        local f = io.open(toggles_path)
        new_player = f and 'damaged' or 'new'
        if f then f:close() end
    end
    toggles._spending_off = true
    save_toggles()
end
-- Switches of which only one may be on: turning one on turns the other off. Both Nyzul Isle modes give the
-- same key item, so the addon could not keep both stocked.
local exclusive = {nyzul = 'neo_nyzul', neo_nyzul = 'nyzul'}

local function toggle_on(name)
    if not name then return true end
    local v = toggles[name]
    if v == nil then return not off_by_default[name] end
    return v
end

-- set a switch (the window and //ms toggle both come here); returns the switch it turned off with it, if any
local function set_toggle(name, on)
    toggles[name] = on
    local other, was_on = on and exclusive[name], false
    if other then was_on = toggle_on(other); toggles[other] = false end
    save_toggles()
    return was_on and other or nil
end

-- Orbs to keep stocked from Shami: {'Cloudy Orb', 'Atropos Orb', ...}
local orbs_path = saved_path('orbs.lua')
local orbs = store.load(orbs_path)
local function save_orbs() store.save(orbs_path, orbs) end

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------
-- //ms chatlog on: a copy of what the addon says goes to chat.log, so a test run can be read back exactly.
local function chat_log(line)
    if not settings.chat_log then return end
    local f = io.open(windower.addon_path .. 'chat.log', 'a')
    if not f then return end
    f:write(os.date('%Y-%m-%d %H:%M:%S '), line, '\n')
    f:close()
end
local function say(msg)
    windower.add_to_chat(207, '[Mog Stocker] ' .. msg)
    chat_log(msg)
end
local function norm(s) return (s or ''):lower() end
-- uint32 at a 0-based packet offset
local function u32(data, off)
    return data:byte(off + 1) + data:byte(off + 2) * 256 + data:byte(off + 3) * 65536
        + data:byte(off + 4) * 16777216
end
local function in_list(list, v) for _, x in ipairs(list) do if x == v then return true end end end

local ki_ids, item_ids
-- name -> list of key item ids. Some temporary key items share a name across
-- several ids, one per copy held (Moglophone II is 3234, 3235 and 3236).
local function ki_list(name)
    if not ki_ids then
        ki_ids = {}
        for id, k in pairs(res.key_items) do
            local n = norm(k.en)
            ki_ids[n] = ki_ids[n] or {}
            table.insert(ki_ids[n], id)
        end
    end
    return ki_ids[norm(name)]
end
local function item_id(name)
    if not item_ids then
        item_ids = {}
        for id, i in pairs(res.items) do
            item_ids[norm(i.en)] = id
            item_ids[norm(i.enl)] = id
        end
    end
    return item_ids[norm(name)]
end

-- copies of a key item held (nil if the name does not resolve in resources)
local function ki_count(name)
    local ids = ki_list(name)
    if not ids then return nil end
    local wanted, n = {}, 0
    for _, id in ipairs(ids) do wanted[id] = true end
    for _, v in ipairs(windower.ffxi.get_key_items()) do
        if wanted[v] then n = n + 1 end
    end
    return n
end

-- true / false, or nil if the name does not resolve in resources
local function has_ki(name)
    local c = ki_count(name)
    if c == nil then return nil end
    return c > 0
end

-- Can this inventory entry be traded? Status 0 is an ordinary item; anything else is equipped or in the bazaar.
local function tradable(it) return (it.status or 0) == 0 end

-- returns bag slot, count (nil if name unresolved or not held). Only items that can be traded count; when every
-- one held is equipped or in the bazaar the result is nil, nil, true.
local function find_item(name)
    local id = item_id(name)
    if not id then return nil end
    local bag = windower.ffxi.get_items(0)
    local in_use
    for i = 1, bag.max do
        local it = bag[i]
        if it and it.id == id and it.count > 0 then
            if tradable(it) then return i, it.count end
            in_use = true
        end
    end
    return nil, nil, in_use
end

-- how many of an item are held across the given bags (default: settings.bags)
local function held_count(id, bag_ids)
    local total = 0
    for _, b in ipairs(bag_ids or settings.bags) do
        local bag = windower.ffxi.get_items(b)
        if bag and bag.max then
            for i = 1, bag.max do
                local it = bag[i]
                if it and it.id == id then total = total + it.count end
            end
        end
    end
    return total
end

-- Work out what a shop visit would buy. Gil caps quantities (in list order);
-- if the result needs more free inventory slots than exist, the whole order is
-- cancelled (plan.blocked) rather than partially filled.
local function plan_order(entry)
    local plan = {items = {}, skipped = {}, slots = 0, gil = 0, free = 0, blocked = false}
    local gil = windower.ffxi.get_items().gil
    local inv = windower.ffxi.get_items(0)
    plan.free = inv.max - inv.count

    for _, name in ipairs(sorted_stock_names()) do
        local s = stock[name]
        if s.enabled ~= false then
            local id = item_id(name)
            local cat = id and entry.catalog and entry.catalog[id]
            local price = cat and cat.price
            if not id then
                plan.skipped[#plan.skipped + 1] = name .. ' (unknown item)'
            elseif not price then
                plan.skipped[#plan.skipped + 1] = name .. ' (not sold here)'
            else
                local stack = res.items[id].stack
                local want = s.stacks * stack - held_count(id)
                if want > 0 then
                    local qty = math.min(want, math.floor(gil / price))
                    if qty < want then
                        plan.skipped[#plan.skipped + 1] = ('%s (short %d, not enough gil)'):format(name, want - qty)
                    end
                    if qty > 0 then
                        local inv_have = held_count(id, {0})
                        local slots = math.ceil((inv_have + qty) / stack) - math.ceil(inv_have / stack)
                        plan.items[#plan.items + 1] = {name = name, id = id, qty = qty, price = price, slots = slots, option = cat.option}
                        plan.slots = plan.slots + slots
                        plan.gil = plan.gil + qty * price
                        gil = gil - qty * price
                    end
                end
            end
        end
    end
    plan.blocked = #plan.items > 0 and plan.slots > plan.free
    return plan
end

local function zone_name()
    local z = res.zones[windower.ffxi.get_info().zone]
    return z and z.en
end

-- An entry matches by `names` (or just `name`), and optionally by exact mob `index`.
-- Some NPCs appear under another name first (the Pilgrim Moogle is "???" until examined).
local function find_npc(entry)
    local names = {}
    for _, n in ipairs(entry.names or {entry.name}) do names[norm(n)] = true end
    for _, m in pairs(windower.ffxi.get_mob_array()) do
        if m.name and m.is_npc and m.valid_target and names[norm(m.name)]
           and (not entry.index or m.index == entry.index) then
            return m
        end
    end
end

local function job_label(job) return job.label or job.name or job.item or job.kind end

-- Menu slot, key item and merit cost of every phantom gem the three NPCs sell, from gem_data.lua. The
-- menu order is not the key item id order (slots 1 and 2 are swapped), so the table is used as given.
-- Keyed by the key item's name in the game's resources.
local gem_slot_cache, gem_ok
local function gem_slots()
    if not gem_slot_cache then
        gem_slot_cache = {}
        for slot, g in pairs(gem_data.gems) do
            local k = res.key_items[g.ki]
            if k then gem_slot_cache[k.en] = {slot = slot, id = g.ki, cost = g.cost, option = g.oi} end
        end
    end
    return gem_slot_cache
end

local function gem_info(name)
    for n, g in pairs(gem_slots()) do
        if norm(n) == norm(name) then return g end
    end
end

local function gem_slot_of(name)
    local g = gem_info(name)
    return g and g.slot
end

-- true only if every recorded anchor lands on its recorded slot
local function gem_slots_ok()
    if gem_ok == nil then
        gem_ok = true
        for name, want in pairs(gem_data.anchors) do
            if gem_slot_of(name) ~= want then gem_ok = false end
        end
    end
    return gem_ok
end

-- One key item job per designated gem. Each purchase is its own visit, so after one lands
-- the next tick starts the next gem.
local function gem_jobs()
    local jobs = {}
    if #gems > 0 and not gem_slots_ok() then
        if not warned.gems then
            warned.gems = true
            say('Gem slot numbers do not match the recordings, so gem buying is off. Run //ms gem verify.')
        end
        return jobs
    end
    for _, name in ipairs(gems) do
        local info = gem_info(name)
        local slot = info and info.slot
        if slot then
            -- the page size is only known to lie in a range, so a gem whose page depends on
            -- where in that range it falls is skipped rather than guessed
            local lo = gem_data.page_size or gem_data.page_size_min
            local hi = gem_data.page_size or gem_data.page_size_max
            local page = math.floor(slot / hi)
            if page ~= math.floor(slot / lo) or page > 1 then
                if not warned[name] then
                    warned[name] = true
                    say(('%s is slot %d, whose menu page is not confirmed yet; skipping it.'):format(name, slot))
                end
            else
                local steps = {}
                if page > 0 then steps[#steps + 1] = {option = page * 256 + 3, auto = true, wait = 1.0} end
                steps[#steps + 1] = {option = info.option}
                jobs[#jobs + 1] = {kind = 'ki', name = name, steps = steps, gem_cost = info.cost}
            end
        end
    end
    return jobs
end

-- The Yggrete rock for a color: an item whose name has the color and "yggrete" but is not a shard.
local function find_rock(color)
    local c, hits = norm(color), {}
    for id, i in pairs(res.items) do
        local n = norm(i.en)
        if n:find(c, 1, true) and n:find('yggrete', 1, true) and not n:find('shard', 1, true) then
            hits[#hits + 1] = {id = id, name = i.en}
        end
    end
    if #hits == 1 then return hits[1] end
    for _, h in ipairs(hits) do          -- several candidates: take the one we have a recording for
        if delve_data.anchors[h.id] then return h end
    end
end

local function delve_pairs()
    local map = {}
    for _, color in ipairs(delve_data.colors) do
        local ki_name = color .. ' yantric planchette'
        local ids = ki_list(ki_name)
        map[color] = {rock = find_rock(color), ki_name = ki_name, ki_id = ids and ids[1]}
    end
    return map
end

-- true only if the resolved rocks and planchettes reproduce every recorded trade
local delve_ok
local function delve_slots_ok()
    if delve_ok == nil then
        delve_ok = true
        local by_rock = {}
        for _, m in pairs(delve_pairs()) do
            if m.rock and m.ki_id then by_rock[m.rock.id] = m.ki_id end
        end
        for rock_id, ki in pairs(delve_data.anchors) do
            if by_rock[rock_id] ~= ki then delve_ok = false end
        end
    end
    return delve_ok
end

-- One trade job per designated color. The planchette is granted by the trade; the menu that
-- follows is answered with its parameter 2 (the planchette key item id).
local function delve_jobs()
    local jobs = {}
    if #delves > 0 and not delve_slots_ok() then
        if not warned.delves then
            warned.delves = true
            say('Delve rocks and planchettes do not match the recordings, so trading is off. Run //ms delve verify.')
        end
        return jobs
    end
    local map = delve_pairs()
    for _, color in ipairs(delves) do
        local m = map[color]
        if m and m.rock and m.ki_id then
            jobs[#jobs + 1] = {kind = 'trade', item = m.rock.name, gives = m.ki_name,
                               steps = {{option = 'param2'}}}
        end
    end
    return jobs
end

-- the orbs the player chose, as jobs (the orbs kind in job_kinds expands into these)
local function orb_jobs()
    local jobs = {}
    for _, name in ipairs(orbs) do
        for _, o in ipairs(orb_data.orbs) do
            if norm(o.name) == norm(name) then
                jobs[#jobs + 1] = {kind = 'orb', name = o.name, orb = o, menu_id = orb_data.menu_id,
                                   steps = {{option = o.option}}}
            end
        end
    end
    return jobs
end

-- job kinds: everything that differs between kinds of job, one entry per kind. The files in jobs/ fill it in.
-- npc_data.lua gives each job a kind. The list kinds (gems, delve, orbs) stand for one job per item the
-- player chose, of kind ki, trade or orb. Every field is optional:
--   expand(job)          the jobs a list kind stands for
--   recorded(entry, job) false while there is nothing recorded to replay (default: the job has steps)
--   needed(entry, job)   true when the job should run now (default: never)
--   start(entry, npc, job, key)  runs the whole visit itself (the Curio shop has its own flow)
--   open(b)              starts the visit (default: say "Requesting ..." and poke the NPC)
--   menu(b)              sees the NPC's menu first; true means it closed the menu and the visit is over
--   after(b, replayed)   runs after the recorded steps; replayed is false if there were none to send
-- A kind not listed here (the Limbus click) uses the defaults.
local job_kinds = {}
local function kind_of(job) return job_kinds[job.kind] or {} end

-- an NPC entry's jobs, with each list kind (gems, delve, orbs) replaced by one job per item the player chose
local function expand_jobs(entry)
    local jobs = {}
    for _, job in ipairs(entry.jobs) do
        local expand = kind_of(job).expand
        if expand then
            for _, j in ipairs(expand(job)) do j.toggle = job.toggle; jobs[#jobs + 1] = j end
        else
            jobs[#jobs + 1] = job
        end
    end
    return jobs
end

----------------------------------------------------------------------
-- the jobs (jobs/*.lua). Each file gets a table of the names it needs and returns what the rest of the addon
-- uses; the job kinds add themselves to `job_kinds` (above). Loaded in this order because each one needs names
-- the ones before it return.
----------------------------------------------------------------------
local function char_name()
    local p = windower.ffxi.get_player()
    return p and p.name
end

local visit = require('jobs.visit')({
    approached = approached, expand_jobs = expand_jobs, find_npc = find_npc, in_list = in_list, job_label = job_label,
    kind_of = kind_of, last_try = last_try, npcs = npcs, reminded = reminded, say = say, settings = settings,
    state = state, toggle_on = toggle_on, zone_name = zone_name})
local send_poke, send_trade, send_choice = visit.send_poke, visit.send_trade, visit.send_choice
local run_steps, request, decline, job_needed, tick = visit.run_steps, visit.request, visit.decline, visit.job_needed,
    visit.tick

local timer_jobs = require('jobs.timers')({
    char_name = char_name, ki_count = ki_count, npcs = npcs, save_timers = save_timers, say = say, timers = timers})
local timer_rec, timer_state, timer_defs = timer_jobs.timer_rec, timer_jobs.timer_state, timer_jobs.timer_defs
local fmt_wait, timer_reported = timer_jobs.fmt_wait, timer_jobs.timer_reported
local observe_timer_kis, timer_reminders = timer_jobs.observe_timer_kis, timer_jobs.timer_reminders

local shop = require('jobs.shop')({
    job_kinds = job_kinds, plan_order = plan_order, say = say, send_choice = send_choice, poke = visit.poke,
    settings = settings, state = state})
local shop_choose, shop_buy = shop.shop_choose, shop.shop_buy

local shami = require('jobs.shami')({
    char_name = char_name, decline = decline, held_count = held_count, item_id = item_id, job_kinds = job_kinds,
    last_try = last_try, orb_data = orb_data, say = say, tradable = tradable,
    warned = warned})
local seal_balances = shami.seal_balances

require('jobs.greyson')({
    char_name = char_name, decline = decline, find_item = find_item, held_count = held_count, item_id = item_id, job_kinds = job_kinds,
    last_try = last_try, poke = visit.poke, saved_path = saved_path, say = say, send_trade = send_trade,
    send_trade_multi = shami.send_trade_multi, state = state, store = store, tradable = tradable})

require('jobs.key_items')({
    decline = decline, delve_jobs = delve_jobs, find_item = find_item, finish = visit.finish, state = state,
    gem_jobs = gem_jobs, gem_slots = gem_slots,
    has_ki = has_ki, job_kinds = job_kinds, ki_count = ki_count, last_try = last_try,
    note_collected = timer_jobs.note_collected, orb_jobs = orb_jobs, request = request, save_timers = save_timers,
    say = say, send_trade = send_trade, timer_rec = timer_rec, timer_state = timer_state, warned = warned})

local limbus_jobs = require('jobs.limbus')({
    char_name = char_name, held_count = held_count, in_list = in_list, item_id = item_id, limbus = limbus,
    norm = norm, npcs = npcs, save_limbus = save_limbus, say = say, send_poke = send_poke, settings = settings,
    state = state, toggle_on = toggle_on, warned = warned, zone_name = zone_name})
local limbus_rec, click_tick = limbus_jobs.limbus_rec, limbus_jobs.click_tick

----------------------------------------------------------------------
-- Unity NMs (mogstocker_unm.lua)
----------------------------------------------------------------------
local unm = require('mogstocker_unm')({char_name = char_name, norm = norm, saved_path = saved_path, say = say,
    settings = settings, state = state, store = store, unm_data = unm_data, zone_name = zone_name})
local unm_id_of, unms_in, describe_unms = unm.unm_id_of, unm.unms_in, unm.describe_unms
local set_objective, nearby_junction = unm.set_objective, unm.nearby_junction

-- Records of Eminence objectives kept set while their reward is not held (jobs/roe.lua, roe_data.lua)
local primers = require('jobs.roe')({
    has_ki = has_ki, roe_data = roe_data, say = say, set_objective = set_objective, settings = settings,
    state = state, toggle_on = toggle_on})

-- Geas Fete: the monsters picked and what each key item needs (jobs/geas.lua, geas_data.lua)
local bags = require('jobs.bags')({res = res, say = say, state = state, toggle_on = toggle_on, tradable = tradable})
local geas = require('jobs.geas')({bags = bags, geas_data = require('geas_data'), norm = norm, res = res, saved_path = saved_path,
    store = store, tradable = tradable, finish = visit.finish, job_kinds = job_kinds, last_try = last_try, say = say,
    send_choice = send_choice, send_trade_multi = shami.send_trade_multi, state = state})

-- Abyssea: pops that take items (jobs/abyssea.lua, abyssea_data.lua)
local abyssea = require('jobs.abyssea')({bags = bags, abyssea_data = require('abyssea_data'), geas = geas, norm = norm, res = res,
    saved_path = saved_path, store = store, finish = visit.finish, job_kinds = job_kinds, say = say, send_choice = send_choice,
    send_trade_multi = shami.send_trade_multi, settings = settings, state = state, toggle_on = toggle_on, tradable = tradable,
    zone_name = zone_name})

-- Peculiar Foes: the zone's monthly objective, set on entering and cleared after leaving (jobs/foes.lua, foes_data.lua)
local foes = require('jobs.foes')({
    char_name = char_name, foes_data = foes_data, norm = norm, saved_path = saved_path, say = say,
    set_objective = set_objective, settings = settings, state = state, store = store, toggle_on = toggle_on,
    zone_name = zone_name})

----------------------------------------------------------------------
-- the game events (mogstocker_events.lua): the tick, the packets, record mode. Loaded last: it calls all of the above.
----------------------------------------------------------------------
require('mogstocker_events')({
    char_name = char_name, click_tick = click_tick, kind_of = kind_of, ki_count = ki_count,
    observe_timer_kis = observe_timer_kis, run_steps = run_steps, say = say, send_choice = send_choice,
    send_poke = send_poke, shop_buy = shop_buy, shop_choose = shop_choose, state = state, tick = tick,
    timer_reminders = timer_reminders, timer_reported = timer_reported, u32 = u32, unm = unm, unm_tick = unm.tick,
    roe_tick = primers.tick, foes = foes, abyssea_tick = abyssea.tick, bag_move = bags.moving, res = res, zone_name = zone_name})

----------------------------------------------------------------------
-- commands
----------------------------------------------------------------------
local function refresh_ui()
    for _, b in ipairs({ui, nui_ui}) do
        if type(b) == 'table' and b.refresh then pcall(b.refresh) end
    end
end

state.refresh = refresh_ui       -- for the parts loaded before it (jobs/foes.lua)

-- `ms`: what the command files (commands/*.lua) are handed. Each takes the names it needs from it, under
-- the same names as here. Only values that are never replaced go in; flags that change live in `state`.
local ms = {
    char_name = char_name, delve_data = delve_data, delve_pairs = delve_pairs, delve_slots_ok = delve_slots_ok,
    delves = delves, describe_unms = describe_unms, expand_jobs = expand_jobs, find_item = find_item,
    find_npc = find_npc, fmt_wait = fmt_wait, gem_data = gem_data, gem_slot_of = gem_slot_of,
    gem_slots = gem_slots, gem_slots_ok = gem_slots_ok, gems = gems, geas = geas, abyssea = abyssea, has_ki = has_ki,
    held_count = held_count, in_list = in_list, item_id = item_id, job_label = job_label,
    job_needed = job_needed, ki_count = ki_count, ki_list = ki_list, last_try = last_try,
    limbus_rec = limbus_rec, nearby_junction = nearby_junction, norm = norm, npcs = npcs,
    nui_ok = nui_ok, nui_ui = nui_ui, orb_data = orb_data, orbs = orbs,
    save_delves = save_delves, save_gems = save_gems, save_orbs = save_orbs, save_stock = save_stock,
    save_timers = save_timers, save_toggles = save_toggles, say = say, seal_balances = seal_balances,
    set_objective = set_objective, settings = settings, sorted_stock_names = sorted_stock_names, state = state,
    stock = stock, timer_defs = timer_defs, timer_rec = timer_rec, timer_reported = timer_reported,
    timer_state = timer_state, toggle_on = toggle_on, toggles = toggles, set_toggle = set_toggle, ui = ui,
    ui_ok = ui_ok, unm_data = unm_data, unm_id_of = unm_id_of, unms_in = unms_in,
    spending = spending, new_player = new_player, refresh_ui = refresh_ui,
    roe_data = roe_data, foes_data = foes_data, foes = foes,
    zone_name = zone_name,
}

-- The commands, in groups: one function may only refer to 60 outer variables, and a single handler for every
-- command went over that. Each group returns true if it handled the command; they are asked in this order.
local command_groups = {
    require('commands.basic')(ms),
    require('commands.gems_delve')(ms),
    require('commands.unity')(ms),
    require('commands.reset')(ms),
    require('commands.setup')(ms),
    require('commands.foes')(ms),
    require('commands.geas')(ms),
    require('commands.abyssea')(ms),
    require('commands.timers_orbs')(ms),
    require('commands.switches')(ms),
    require('commands.diagnose')(ms),
}

windower.register_event('addon command', function(cmd, ...)
    local args = {...}
    chat_log('> //ms ' .. table.concat({cmd or '', ...}, ' '))
    cmd = norm(cmd ~= nil and cmd or 'status')
    local handled = false
    for _, group in ipairs(command_groups) do
        if group(cmd, args) then handled = true; break end
    end
    if not handled then
            say('//ms setup|on|off|resume|reset|now|status|why|check|ki <name>|record [off]|chatlog on|off|stock add|remove|list|gem add|remove|list|known|verify|delve add|remove|list|verify|orb add|remove|list|known|seals|verify|click on|off|toggle|ui|selftest|timer|unm here|find|check|foes|geas|abyssea|pop')
    end
    refresh_ui()
end)

-- The clickable windows (//ms ui): the plain one and the nui one share this api. They edit the same
-- lists and settings the commands do.
local ui_api = {
        res = res, norm = norm, say = say, settings = settings,
        toggle_get = toggle_on, spending = spending,
        is_paused = function() return state.paused end,
        resume = function() state.paused = false end,
        toggle_set = function(k, v) set_toggle(k, v) end,
        stock = stock, save_stock = save_stock,
        curio_catalog = (function()
            for _, e in ipairs(npcs) do
                if e.catalog then return e.catalog end
            end
            return {}
        end)(),
        gems = gems, save_gems = save_gems,
        delves = delves, save_delves = save_delves, delve_colors = delve_data.colors,
        foes_list = foes.list, foes_mark = foes.mark,
        geas_list = geas.list, geas_pick = geas.pick,
        abyssea_list = abyssea.list, abyssea_pick = abyssea.pick,
        primer_label = function(i) return primers.label(roe_data[i]) end,
        orbs = orbs, save_orbs = save_orbs, orb_list = orb_data.orbs,
        gem_label = function(name)
            local g = gem_info(name)
            return g and ('%s   (%d merits)'):format(name, g.cost) or name
        end,
        gem_names = function()
            local list = {}
            for name, g in pairs(gem_slots()) do list[#list + 1] = {name = name, slot = g.slot} end
            table.sort(list, function(a, b) return a.slot < b.slot end)
            local names = {}
            for _, g in ipairs(list) do names[#names + 1] = g.name end
            return names
        end,
}
for _, backend in ipairs({ui, nui_ui}) do
    if type(backend) == 'table' and backend.init then
        local ok, err = pcall(backend.init, ui_api)
        if not ok then say('Window setup failed: ' .. tostring(err)) end
    end
end
