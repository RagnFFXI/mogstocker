-- jobs/abyssea.lua: Abyssea pops that take items: which monsters the player picked, and whether their items are held.
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there). It only looks at
-- the bags. The trades are not built: no trade to an Abyssea ??? has been recorded yet.
return function(ms)
    local abyssea_data, geas, norm, res = ms.abyssea_data, ms.geas, ms.norm, ms.res
    local saved_path, store = ms.saved_path, ms.store

    local path = saved_path('abyssea.lua')
    local picked = store.load(path)              -- [monster's name] = true
    local function save() store.save(path, picked, {header = '-- Abyssea monsters picked (pops that take items): [name] = true'}) end

    local function item_name(id) return res.items[id] and res.items[id].en or ('item ' .. id) end

    -- everything the window and //ms abyssea show. state = 'ready' (every item in the inventory) or 'missing'
    local function list()
        local items, kis = geas.held()
        local zones = {}
        for i, z in ipairs(abyssea_data) do
            local zone = {zone = z.zone, id = z.id, n = #z.nms, picked = 0, ready = 0, nms = {}}
            for j, nm in ipairs(z.nms) do
                local lacking, names = {}, {}
                for k, id in ipairs(nm.items) do
                    names[k] = item_name(id)
                    if (items[id] or 0) < 1 then lacking[#lacking + 1] = names[k] end
                end
                local ready, on = #lacking == 0, picked[nm.name] == true
                local short = ready and 'ready' or 'needs ' .. lacking[1] .. (#lacking > 1 and (' +%d'):format(#lacking - 1) or '')
                zone.nms[j] = {name = nm.name, at = nm.at, picked = on, state = ready and 'ready' or 'missing', text = short,
                               full = ready and 'ready: ' .. table.concat(names, ' + ') or 'needs ' .. table.concat(lacking, ', '),
                               ki_held = nm.gives ~= nil and kis[nm.gives] == true}
                if on then zone.picked = zone.picked + 1 end
                if ready then zone.ready = zone.ready + 1 end
            end
            zones[i] = zone
        end
        return zones
    end

    -- pick or drop monsters. nms = a list of {name = ...} (the window's rows)
    local function pick(nms, on)
        for _, nm in ipairs(nms) do picked[nm.name] = on or nil end
        save()
    end

    -- the monsters a typed word means: 'all', a zone, or part of a monster's name
    local function find(text)
        local hits = {}
        for _, z in ipairs(abyssea_data) do
            local whole = text == 'all' or norm(z.zone):gsub('^abyssea %- ', ''):find(text, 1, true) ~= nil
            for _, nm in ipairs(z.nms) do
                if whole or norm(nm.name):find(text, 1, true) then hits[#hits + 1] = nm end
            end
        end
        return hits
    end

    return {list = list, pick = pick, find = find}
end
