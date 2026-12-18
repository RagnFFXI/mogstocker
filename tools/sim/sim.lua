-- A stand-in for Windower and the game, so mogstocker.lua can run outside the game under LuaJIT.
--
-- It fakes only what the addon calls: the clock, coroutine.schedule/sleep, chat, events, packets, the
-- mob list, bags and key items, and the resources. Every packet the addon sends and every chat line it
-- writes goes into a transcript, so two versions of the addon can be compared line by line.
--
-- THE RESOURCES HERE ARE INVENTED. Key item and item ids and names are made up for the simulation
-- (except where the addon's own data tables fix them, such as the gem and Delve anchors). Nothing in
-- this folder is a source for the addon's data: see CLAUDE.md, "Never guess a packet".
--
-- This is not the game. NPC replies are scripted by each scenario, so a scenario can only show that the
-- addon reacts the same way to the same replies; whether the game replies that way is for the recordings.

local sim = {}

local real_time, real_date = os.time, os.date
local T0 = 1765400000                  -- the simulated unix time at the start of every scenario

------------------------------------------------------------------------ transcript
local lines, now = {}, 0
local function note(fmt, ...) lines[#lines + 1] = ('[%7.2f] '):format(now) .. fmt:format(...) end
sim.note = note

local function fields_text(f)
    local keys = {}
    for k in pairs(f) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do
        local v = f[k]
        if v == nil then v = f[tonumber(k)] end
        parts[#parts + 1] = k .. '=' .. tostring(v)
    end
    return table.concat(parts, ' ')
end

------------------------------------------------------------------------ clock and coroutines
local tasks, seq = {}, 0
local function spawn(fn, delay, ...)
    seq = seq + 1
    tasks[#tasks + 1] = {at = now + (delay or 0), seq = seq, co = coroutine.create(fn), args = {...}}
end

local function resume(t)
    local ok, ret = coroutine.resume(t.co, unpack(t.args))
    t.args = {}
    if not ok then
        note('LUA ERROR: %s', tostring(ret))
    elseif coroutine.status(t.co) == 'suspended' then
        seq = seq + 1
        t.at, t.seq = now + (tonumber(ret) or 0), seq
        tasks[#tasks + 1] = t
    end
    return ok and ret
end

local function run_due()
    while true do
        local best, bi
        for i, t in ipairs(tasks) do
            if t.at <= now + 1e-9 and (not best or t.at < best.at or (t.at == best.at and t.seq < best.seq)) then
                best, bi = t, i
            end
        end
        if not best then return end
        table.remove(tasks, bi)
        resume(best)
    end
end

os.time = function(t) if t then return real_time(t) end return math.floor(T0 + now) end
os.clock = function() return now end
os.date = function(fmt, t) return real_date(fmt, t or os.time()) end
coroutine.schedule = function(fn, delay) spawn(fn, delay) end
coroutine.sleep = function(s) coroutine.yield(s or 0) end
string.hex = function(s) return (s:gsub('.', function(c) return ('%02X'):format(c:byte()) end)) end

------------------------------------------------------------------------ the world
local world = {zone = nil, mobs = {}, kis = {}, bags = {}, gil = 0, player = 'Simtester'}
sim.world = world
local res = {key_items = {}, items = {}, zones = {}}
sim.res = res
local ki_by_name, item_by_name, zone_by_name = {}, {}, {}

local function add_ki(id, name) res.key_items[id] = {id = id, en = name}; ki_by_name[name:lower()] = ki_by_name[name:lower()] or id end
local function add_item(id, name, stack)
    res.items[id] = {id = id, en = name, enl = name:lower(), stack = stack or 12}
    item_by_name[name:lower()] = id
end
local function add_zone(id, name) res.zones[id] = {id = id, en = name}; zone_by_name[name] = id end

-- Builds the invented resources from the addon's own data tables (see the header).
function sim.build_resources(root, opts)
    opts = opts or {}
    local function data(name) return dofile(root .. '/' .. name .. '.lua') end
    package.path = root .. '/?.lua;' .. package.path
    local npcs, gem, delve, orb = data('npc_data'), data('gem_data'), data('delve_data'), data('orb_data')
    local cat = data('curio_catalog')
    local next_ki, next_item, zone_id = 60000, 70000, 1
    local function ki(name)
        if not ki_by_name[name:lower()] then add_ki(next_ki, name); next_ki = next_ki + 1 end
    end
    for _, e in ipairs(npcs) do
        for _, z in ipairs(e.zones) do
            if not zone_by_name[z] then add_zone(zone_id, z); zone_id = zone_id + 1 end
        end
        for _, j in ipairs(e.jobs) do
            if j.kind == 'ki' and j.name == 'Moglophone II' then
                for id = 3234, 3236 do add_ki(id, j.name) end       -- one id per copy held (npc_data.lua)
            elseif j.kind == 'ki' and j.name == opts.no_ki then      -- a name the game does not know
            elseif j.kind == 'ki' then ki(j.name)
            elseif j.kind == 'trade_now' then ki(j.gives); if not item_by_name[j.item:lower()] then add_item(next_item, j.item, 1); next_item = next_item + 1 end
            elseif j.kind == 'ki_set' then for _, n in ipairs(j.names) do ki(n) end
            end
        end
        if e.item then add_item(next_item, e.item, 1); next_item = next_item + 1 end
    end
    if not opts.no_gems then
        local anchor_at = {}
        for name, slot in pairs(gem.anchors) do anchor_at[slot] = name end
        for slot, g in pairs(gem.gems) do add_ki(g.ki, anchor_at[slot] or ('Sim gem ' .. slot)) end
    end
    for _, r in ipairs(data('roe_data')) do ki(r.reward) end     -- the Records of Eminence rewards (invented ids)
    for i, color in ipairs(delve.colors) do                      -- anchors: 8755 -> 2529, 8756 -> 2530
        add_item(8754 + i, color .. ' Yggrete rock', 12)
        add_ki(2528 + i, color .. ' yantric planchette')
    end
    for i, name in ipairs(orb.stores) do add_item(71000 + i, name, 99) end
    for _, o in ipairs(orb.orbs) do add_item(next_item, o.name, 1); next_item = next_item + 1 end
    for _, name in ipairs({'Silver Voucher', 'Mars Orb', 'Venus Orb'}) do add_item(next_item, name, name == 'Silver Voucher' and 99 or 1); next_item = next_item + 1 end
    for id in pairs(cat) do add_item(id, 'Sim item ' .. id, 12) end
    for _, u in ipairs(data('unm_data')) do
        if not zone_by_name[u.zone] then add_zone(zone_id, u.zone); zone_id = zone_id + 1 end
    end
    add_zone(zone_id, 'Sim nowhere')
    res.roe_objectives = {}
    for _, r in ipairs(data('roe_data')) do res.roe_objectives[r.objective] = {id = r.objective, en = r.label,
        endesc = 'Vanquish experience-yielding sim ' .. r.toggle .. ' in non-Legion areas.'} end
    for _, z in ipairs(data('abyssea_data')) do zone_id = zone_id + 1; add_zone(zone_id, z.zone) end
    for _, f in ipairs(data('foes_data')) do
        if not zone_by_name[f.zone] then zone_id = zone_id + 1; add_zone(zone_id, f.zone) end
        res.roe_objectives[f.id] = {id = f.id, en = 'Peculiar Foes ' .. f.number .. ' (M)'}
    end
end

sim.add_item = add_item
function sim.ki_id(name) return ki_by_name[name:lower()] end
function sim.item_id(name) return item_by_name[name:lower()] end

function sim.give_ki(name, id)
    id = id or sim.ki_id(name)
    for _, k in ipairs(world.kis) do if k == id then return end end
    world.kis[#world.kis + 1] = id
    note('world: key item %s (%d) received', name, id)
end
-- the next free copy of a multi-id key item (Moglophone II)
function sim.give_ki_copy(name)
    for id, k in pairs(res.key_items) do
        if k.en == name then
            local held = false
            for _, h in ipairs(world.kis) do if h == id then held = true end end
            if not held then return sim.give_ki(name, id) end
        end
    end
end

-- the player uses up (or otherwise loses) a key item
function sim.take_ki(name)
    for i, id in ipairs(world.kis) do
        if res.key_items[id].en == name then
            table.remove(world.kis, i)
            note('world: key item %s (%d) gone', name, id)
            return
        end
    end
end

-- an NPC or other mob moves to `dist` yalms from the player
function sim.move(m, dist)
    m.distance = dist ^ 2
    note('world: %s now %s yalms away', m.name, tostring(dist))
end

local function bag(b)
    world.bags[b] = world.bags[b] or {}
    return world.bags[b]
end
function sim.put_item(name, count, b)
    local id = assert(sim.item_id(name), 'no such sim item: ' .. name)
    local slots = bag(b or 0)
    for i = 1, 80 do
        if not slots[i] then slots[i] = {id = id, count = count}; return i end
    end
end
function sim.take_slot(slot, count, b)
    local s = bag(b or 0)[slot]
    if not s then return end
    s.count = s.count - count
    if s.count <= 0 then bag(b or 0)[slot] = nil end
end

function sim.add_mob(m)
    m.is_npc = m.is_npc ~= false
    m.valid_target = m.valid_target ~= false
    m.distance = (m.dist or 3) ^ 2
    world.mobs[m.index] = m
    return m
end

------------------------------------------------------------------------ Windower
local handlers = {}
local function dispatch(name, ...)
    local result
    for _, h in ipairs(handlers[name] or {}) do
        local co = coroutine.create(h)
        local ok, ret = coroutine.resume(co, ...)
        if not ok then note('LUA ERROR in %s: %s', name, tostring(ret))
        elseif coroutine.status(co) == 'suspended' then
            seq = seq + 1
            tasks[#tasks + 1] = {at = now + (tonumber(ret) or 0), seq = seq, co = co, args = {}}
        elseif ret then result = ret end
    end
    return result
end
sim.dispatch = dispatch

local parsed, packet_n = {}, 0
sim.last_in = {}        -- [packet id] = the latest one, as Windower keeps them
-- an incoming packet: `fields` is what packets.parse returns, `params` the eight uint32 menu parameters
function sim.incoming(id, fields, params, injected)
    packet_n = packet_n + 1
    local bytes = {}
    for i = 0, 3 do bytes[#bytes + 1] = math.floor(packet_n / 256 ^ i) % 256 end
    for _ = 5, 8 do bytes[#bytes + 1] = 0 end
    for i = 1, 8 do
        local v = (params or {})[i] or 0
        for b = 0, 3 do bytes[#bytes + 1] = math.floor(v / 256 ^ b) % 256 end
    end
    for _ = #bytes + 1, 0x40 do bytes[#bytes + 1] = 0 end
    local data = string.char(unpack(bytes))
    parsed[data] = fields
    sim.last_in[id] = data
    note('in  0x%03X %s%s%s', id, fields.note or fields_text(fields), params and (' params=' .. table.concat(params, ',')) or '',
         injected and ' (injected)' or '')
    local blocked = dispatch('incoming chunk', id, data, data, injected or false)
    if blocked then note('    (the addon suppressed it)') end
end

sim.on_outgoing = function() end        -- set by the scenario: the NPC's scripted replies

-- a packet the player's own client sends (the player acting by hand, not the addon): the addon sees it uninjected
function sim.outgoing(id, fields)
    packet_n = packet_n + 1
    local data = ('player-%d'):format(packet_n)
    parsed[data] = fields
    note('player out 0x%03X %s', id, fields_text(fields))
    dispatch('outgoing chunk', id, data, data, false, false)
end

-- another addon puts an inventory slot away (as Steward does: an injected 0x029); false if our addon blocked it
function sim.other_addon_puts(slot, to_bag)
    local s = bag(0)[slot]
    if not s then return end
    local id, count = s.id, s.count
    packet_n = packet_n + 1
    local data = ('other-%d'):format(packet_n)
    parsed[data] = {['Count'] = count, ['Bag'] = 0, ['Target Bag'] = to_bag, ['Current Index'] = slot, ['Target Index'] = 0x52}
    local blocked = dispatch('outgoing chunk', 0x029, data, data, true, false) == true
    note('other addon: puts %d %s in bag %d%s', count, res.items[id].en, to_bag, blocked and ': BLOCKED' or '')
    if blocked then return false end
    coroutine.schedule(function()
        if bag(0)[slot] and bag(0)[slot].id == id then sim.take_slot(slot, count); sim.put_item(res.items[id].en, count, to_bag) end
    end, 0.2)
    return true
end
-- one that sorts everything out of the inventory, a slot every `every` seconds, until sim.world.sorting is off
function sim.other_addon_sorts(every, to_bag)
    sim.world.sorting = true
    local function step()
        if not sim.world.sorting then return end
        for i = 1, 80 do if bag(0)[i] then sim.other_addon_puts(i, to_bag); break end end
        coroutine.schedule(step, every)
    end
    coroutine.schedule(step, every)
end

-- the player logs in (again): the addon gets its login event
function sim.login()
    note('login')
    dispatch('login', world.player)
end

-- the player zones: the world moves to `name` and the addon gets its zone change event
function sim.zone_to(name)
    world.zone = name
    note('zone change: %s', name)
    dispatch('zone change', zone_by_name[name], 0)
end

local packets = {
    new = function(dir, id, fields) return {dir = dir, id = id, fields = fields or {}} end,
    inject = function(p)
        note('out 0x%03X %s', p.id, fields_text(p.fields))
        sim.on_outgoing(p.id, p.fields)
        -- as in Windower, an injected outgoing packet also reaches the addon's own outgoing chunk event, marked injected
        packet_n = packet_n + 1
        local data = ('injected-%d'):format(packet_n)
        parsed[data] = p.fields
        dispatch('outgoing chunk', p.id, data, data, true, false)   -- (id, original, modified, injected, blocked)
    end,
    parse = function(dir, data) return parsed[data] or {} end,
}

local function settings_lib()
    return {load = function(defaults)
        local s = {}
        for k, v in pairs(defaults) do s[k] = v end
        s.save = function() note('settings saved') end
        return s
    end}
end

-- Lua does not fix the order `pairs` walks a table in, and it can change when unrelated code changes. The game does
-- not care, but a transcript compared line by line does, so the simulation walks every table in sorted key order.
local raw_pairs = pairs
local function key_order(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    if ta == 'number' or ta == 'string' then return a < b end
    return tostring(a) < tostring(b)
end
local function sorted_pairs(t)
    local keys = {}
    for k in raw_pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, key_order)
    local i = 0
    return function()
        while true do                      -- skip keys removed during the walk
            i = i + 1
            local k = keys[i]
            if k == nil then return nil end
            local v = rawget(t, k)
            if v ~= nil then return k, v end
        end
    end, t, nil
end

function sim.install(addon_dir)
    pairs = sorted_pairs
    _addon = {}
    windower = {
        packets = {last_incoming = function(id) return sim.last_in[id] end, inject_incoming = function(id, data) note('to the client 0x%03X %s', id, data:hex()) end},
        addon_path = addon_dir .. '/',
        add_to_chat = function(_, msg) note('chat: %s', msg) end,
        register_event = function(name, fn)
            handlers[name] = handlers[name] or {}
            table.insert(handlers[name], fn)
        end,
        ffxi = {
            get_info = function() return {logged_in = true, zone = zone_by_name[world.zone], mog_house = false,
                                          menu_open = world.menu_open, chat_open = world.chat_open} end,
            get_player = function() return {name = world.player, status = world.status or 0, buffs = world.buffs or {}} end,
            get_key_items = function()
                local t = {}
                for i, k in ipairs(world.kis) do t[i] = k end
                return t
            end,
            get_items = function(b)
                if b == nil then return {gil = world.gil} end
                local slots, t, n = bag(b), {max = 80}, 0
                for i = 1, 80 do
                    local s = slots[i]
                    t[i] = s and {id = s.id, count = s.count, status = s.status or 0} or {id = 0, count = 0, status = 0}
                    if s then n = n + 1 end
                end
                t.count = n
                return t
            end,
            -- a move out of a bag: into a free slot, after world.move_delay seconds; lost when world.moves_lost
            get_item = function(b, slot, count)
                note('move: %d from bag %d slot %d', count, b, slot)
                if world.moves_lost then return end
                coroutine.schedule(function()
                    local s, inv = bag(b)[slot], bag(0)
                    for i = 1, 80 do
                        if s and not inv[i] then inv[i] = {id = s.id, count = count}; sim.take_slot(slot, count, b); return end
                    end
                end, world.move_delay or 1)
            end,
            get_mob_by_target = function(t) if t == 'me' then return world.me or {x = 0, y = 0} end end,
            get_mob_array = function()
                local t = {}
                for i, m in pairs(world.mobs) do t[i] = m end
                return t
            end,
            run = function(on) note('run %s', tostring(on)) end,
        },
    }
    package.preload['luau'] = function() return true end
    package.preload['packets'] = function() return packets end
    package.preload['resources'] = function() return res end
    package.preload['config'] = settings_lib
    package.preload['mogstocker_ui'] = function() error('no window in the simulator', 0) end
    package.preload['mogstocker_nui'] = function() error('no window in the simulator', 0) end
end

------------------------------------------------------------------------ running
function sim.load_addon(path)
    local chunk = assert(loadfile(path))
    local ok, err = pcall(chunk)
    if not ok then note('LUA ERROR while loading: %s', tostring(err)) end
end

-- advance the clock, firing the prerender event every quarter second
function sim.run(seconds)
    local stop = now + seconds
    while now < stop - 1e-9 do
        now = now + 0.25
        run_due()
        dispatch('prerender')
        run_due()
    end
end

function sim.command(line)
    note('command: //ms %s', line)
    local args = {}
    for w in line:gmatch('%S+') do args[#args + 1] = w end
    dispatch('addon command', unpack(args))
    run_due()
end

function sim.transcript() return table.concat(lines, '\n') .. '\n' end

return sim
