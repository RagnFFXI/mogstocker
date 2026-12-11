_addon.name     = 'mogstocker'
_addon.author   = 'RagnAsura'
_addon.version  = '0.2.2'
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
--   roe_active / roe_count / roe_known  the active Records of Eminence objectives (from packet 0x111)
local state = {busy = nil, recording = false, paused = false, learning = nil,
               roe_active = {}, roe_count = 0, roe_known = false}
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
-- Everything is on unless switched off, except the Curio shop, which starts off.
local toggles_path = saved_path('toggles.lua')
local toggles = store.load(toggles_path)
local function save_toggles() store.save(toggles_path, toggles) end

local function toggle_on(name)
    if not name then return true end
    local v = toggles[name]
    if v == nil then return name ~= 'curio' end
    return v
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

-- returns bag slot, count (nil if name unresolved or not held)
local function find_item(name)
    local id = item_id(name)
    if not id then return nil end
    local bag = windower.ffxi.get_items(0)
    for i = 1, bag.max do
        local it = bag[i]
        if it and it.id == id and it.count > 0 then return i, it.count end
    end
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

local function job_label(job) return job.name or job.item or job.kind end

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
    job_kinds = job_kinds, plan_order = plan_order, say = say, send_choice = send_choice, send_poke = send_poke,
    settings = settings, state = state})
local shop_choose, shop_buy = shop.shop_choose, shop.shop_buy

local seal_balances = require('jobs.shami')({
    char_name = char_name, decline = decline, held_count = held_count, item_id = item_id, job_kinds = job_kinds,
    last_try = last_try, orb_data = orb_data, say = say, warned = warned}).seal_balances

require('jobs.key_items')({
    decline = decline, delve_jobs = delve_jobs, find_item = find_item, gem_jobs = gem_jobs, gem_slots = gem_slots,
    has_ki = has_ki, job_kinds = job_kinds, ki_count = ki_count, last_try = last_try,
    note_collected = timer_jobs.note_collected, orb_jobs = orb_jobs, request = request, save_timers = save_timers,
    say = say, send_trade = send_trade, timer_rec = timer_rec, timer_state = timer_state, warned = warned})

local limbus_jobs = require('jobs.limbus')({
    char_name = char_name, held_count = held_count, in_list = in_list, item_id = item_id, limbus = limbus,
    norm = norm, npcs = npcs, save_limbus = save_limbus, say = say, send_poke = send_poke, settings = settings,
    state = state, toggle_on = toggle_on, warned = warned, zone_name = zone_name})
local limbus_rec, click_tick = limbus_jobs.limbus_rec, limbus_jobs.click_tick

local unm_tick   -- set from mogstocker_unm.lua below

local last = 0
windower.register_event('prerender', function()
    local now = os.clock()
    if now - last < 1 then return end
    last = now
    tick()
    click_tick()
    unm_tick()
    timer_reminders()
end)

----------------------------------------------------------------------
-- packet events + record mode
----------------------------------------------------------------------
local function log(dir, id, data)
    local f = io.open(windower.addon_path .. 'record.log', 'a')
    if not f then return end
    local p, parts = packets.parse(dir, data), {}
    if p then
        for k, v in pairs(p) do
            if type(v) ~= 'table' then parts[#parts + 1] = k .. '=' .. tostring(v) end
        end
    end
    f:write(('%s %s 0x%03X zone=%s %s\n    %s\n'):format(
        os.date('%H:%M:%S'), dir, id, tostring(zone_name()), table.concat(parts, ' '), data:hex()))
    f:close()
end

windower.register_event('incoming chunk', function(id, data, modified, injected)
    if injected then return end
    if id == 0x111 then
        local p = packets.parse('incoming', data)
        local set, n = {}, 0
        for i = 1, 30 do
            local q = p['RoE Quest ID ' .. i]
            if q and q ~= 0 then set[q] = true; n = n + 1 end
        end
        state.roe_active, state.roe_count, state.roe_known = set, n, true
    end
    if id == 0x055 then coroutine.schedule(observe_timer_kis, 1) end
    -- 0x055 key items, 0x113/0x118 currencies, 0x110/0x111 Records of Eminence, and the NPC event
    -- packets (0x032, 0x033, 0x036, 0x052, 0x05C) so whatever an NPC does in reply is captured
    if state.recording and (id == 0x034 or id == 0x03C or id == 0x055 or id == 0x110 or id == 0x111
                      or id == 0x113 or id == 0x118
                      or id == 0x032 or id == 0x033 or id == 0x036 or id == 0x052 or id == 0x05C) then
        log('incoming', id, data)
    end
    if id == 0x034 and state.busy and not state.busy.menu then
        local p = packets.parse('incoming', data)
        if p['NPC'] == state.busy.npc.id then
            -- parameters 1 and 2 (uint32 at packet offsets 0x08 and 0x0C; Lua strings are 1-indexed)
            local params = {}
            for i = 0, 7 do params[i + 1] = u32(data, 8 + i * 4) end
            state.busy.menu = {id = p['Menu ID'], zone = p['Zone'],
                         p1 = data:byte(9) + data:byte(10) * 256,
                         p2 = data:byte(13) + data:byte(14) * 256, params = params}
            local report = state.busy.job and state.busy.job.timer and state.busy.job.timer.report_param
            if report and char_name() then
                -- parameter `report_param` looks like a bit mask of the canteens ready (7 = three, 3 = two)
                local mask, n = params[report], 0
                for i = 0, 15 do
                    if math.floor(mask / 2 ^ i) % 2 == 1 then n = n + 1 end
                end
                timer_reported[char_name() .. ':' .. state.busy.job.timer.key] = {ready = n, at = os.time()}
            end
            if state.busy.job and state.busy.job.timer then
                -- keep the NPC's menu parameters for timed key items: they may encode what is left
                local f = io.open(windower.addon_path .. 'visits.log', 'a')
                if f then
                    local ps = {}
                    for i = 0, 7 do ps[#ps + 1] = ('%X'):format(u32(data, 8 + i * 4)) end
                    f:write(('%s %s menu=%d held=%s params=%s\n'):format(
                        os.date('%Y-%m-%d %H:%M:%S'), tostring(state.busy.npc.name), p['Menu ID'],
                        tostring(ki_count(state.busy.job.name)), table.concat(ps, ' ')))
                    f:close()
                end
            end
            local want_menu = state.busy.job and state.busy.job.menu_id
            if want_menu and p['Menu ID'] ~= want_menu then
                -- not the recorded menu (e.g. the "???" examine dialog before the Pilgrim Moogle
                -- spawns): close it and poke again, at most three times
                local b = state.busy
                b.tries = (b.tries or 0) + 1
                if b.tries <= 3 then
                    coroutine.schedule(function()
                        if state.busy ~= b then return end
                        send_choice(0)
                        coroutine.sleep(2.5)
                        if state.busy ~= b then return end
                        b.menu = nil
                        send_poke(b.npc)
                    end, 0.3)
                else
                    say(('Got menu %d from %s but expected %d. Aborting.'):format(
                        p['Menu ID'], tostring(b.npc.name), want_menu))
                    state.busy = nil
                end
                return true
            end
            -- a kind can look at the menu first (merit points, stored seals) and close it instead
            local menu = state.busy.job and kind_of(state.busy.job).menu
            if menu and menu(state.busy) then return true end
            coroutine.schedule(state.busy.shop and shop_choose or run_steps, 0.3)
            return true  -- suppress the menu; we answer it ourselves
        end
    end
    if id == 0x03C and state.busy and state.busy.shop and state.busy.menu and not state.busy.buying then
        -- the list can arrive in several packets; collect them, then buy once they stop
        local p = packets.parse('incoming', data)
        local i = 1
        while p['Item ' .. i] and p['Item ' .. i] ~= 0 do
            -- only the low byte of the slot field is real; the high byte is noise
            state.busy.live[p['Item ' .. i]] = {slot = p['Shop Slot ' .. i] % 256, price = p['Price ' .. i]}
            i = i + 1
        end
        local b = state.busy
        b.token = b.token + 1
        local t = b.token
        coroutine.schedule(function()
            if state.busy == b and b.token == t then shop_buy() end
        end, 1.0)
        return true  -- suppress the shop window
    end
end)

----------------------------------------------------------------------
-- Unity NMs (mogstocker_unm.lua)
----------------------------------------------------------------------
local unm = require('mogstocker_unm')({char_name = char_name, norm = norm, saved_path = saved_path, say = say,
    settings = settings, state = state, store = store, unm_data = unm_data, zone_name = zone_name})
local unm_id_of, unms_in, describe_unms = unm.unm_id_of, unm.unms_in, unm.describe_unms
local set_objective, nearby_junction = unm.set_objective, unm.nearby_junction
unm_tick = unm.tick

windower.register_event('outgoing chunk', function(id, data, modified, injected)
    if id == 0x10C and state.learning and not injected then
        unm.learned(packets.parse('outgoing', data)['RoE Quest'])
    end
    if not state.recording or injected then return end
    -- log everything but the constant position updates, so we can spot a shop-close packet
    if id ~= 0x015 then log('outgoing', id, data) end
end)


----------------------------------------------------------------------
-- commands
----------------------------------------------------------------------
local function refresh_ui()
    for _, b in ipairs({ui, nui_ui}) do
        if type(b) == 'table' and b.refresh then pcall(b.refresh) end
    end
end

-- `ms`: what the command files (commands/*.lua) are handed. Each takes the names it needs from it, under
-- the same names as here. Only values that are never replaced go in; flags that change live in `state`.
local ms = {
    char_name = char_name, delve_data = delve_data, delve_pairs = delve_pairs, delve_slots_ok = delve_slots_ok,
    delves = delves, describe_unms = describe_unms, expand_jobs = expand_jobs, find_item = find_item,
    find_npc = find_npc, fmt_wait = fmt_wait, gem_data = gem_data, gem_slot_of = gem_slot_of,
    gem_slots = gem_slots, gem_slots_ok = gem_slots_ok, gems = gems, has_ki = has_ki,
    held_count = held_count, in_list = in_list, item_id = item_id, job_label = job_label,
    job_needed = job_needed, ki_count = ki_count, ki_list = ki_list, last_try = last_try,
    limbus_rec = limbus_rec, nearby_junction = nearby_junction, norm = norm, npcs = npcs,
    nui_ok = nui_ok, nui_ui = nui_ui, orb_data = orb_data, orbs = orbs,
    save_delves = save_delves, save_gems = save_gems, save_orbs = save_orbs, save_stock = save_stock,
    save_timers = save_timers, save_toggles = save_toggles, say = say, seal_balances = seal_balances,
    set_objective = set_objective, settings = settings, sorted_stock_names = sorted_stock_names, state = state,
    stock = stock, timer_defs = timer_defs, timer_rec = timer_rec, timer_reported = timer_reported,
    timer_state = timer_state, toggle_on = toggle_on, toggles = toggles, ui = ui,
    ui_ok = ui_ok, unm_data = unm_data, unm_id_of = unm_id_of, unms_in = unms_in,
    zone_name = zone_name,
}

-- The commands, in groups: one function may only refer to 60 outer variables, and a single handler for every
-- command went over that. Each group returns true if it handled the command; they are asked in this order.
local command_groups = {
    require('commands.basic')(ms),
    require('commands.gems_delve')(ms),
    require('commands.unity')(ms),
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
            say('//ms on|off|resume|now|status|why|check|ki <name>|record [off]|chatlog on|off|stock add|remove|list|gem add|remove|list|known|verify|delve add|remove|list|verify|orb add|remove|list|known|seals|verify|click on|off|toggle|ui|selftest|timer|unm here|find|check')
    end
    refresh_ui()
end)

-- The clickable windows (//ms ui): the plain one and the nui one share this api. They edit the same
-- lists and settings the commands do.
local ui_api = {
        res = res, norm = norm, say = say, settings = settings,
        toggle_get = toggle_on,
        is_paused = function() return state.paused end,
        resume = function() state.paused = false end,
        toggle_set = function(k, v) toggles[k] = v; save_toggles() end,
        stock = stock, save_stock = save_stock,
        curio_catalog = (function()
            for _, e in ipairs(npcs) do
                if e.catalog then return e.catalog end
            end
            return {}
        end)(),
        gems = gems, save_gems = save_gems,
        delves = delves, save_delves = save_delves, delve_colors = delve_data.colors,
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
