-- jobs/geas.lua: Geas Fete: which monsters the player picked, and what is held or missing for each one's key item.
-- Part of Mog Stocker: mogstocker.lua loads it with a table of the names below (see "the jobs" there). It only looks at
-- the bags and the key items. The trades themselves are not built: no trade with Affi, Dremi or Shiftrix, and no menu of
-- theirs, has been recorded yet.
return function(ms)
    local geas_data, norm, res, saved_path = ms.geas_data, ms.norm, ms.res, ms.saved_path
    local store, tradable = ms.store, ms.tradable

    local TRIBULENS, RADIALENS = 2894, 3031
    local path = saved_path('geas.lua')
    local picked = store.load(path)              -- [key item id] = true
    local function save() store.save(path, picked, {header = '-- Geas Fete monsters picked: [key item id] = true'}) end

    local function item_name(id) return res.items[id] and res.items[id].en or ('item ' .. id) end

    -- what is held right now: tradable items in the inventory (trades come from there), and key items
    local function held()
        local items, kis = {}, {}
        local bag = windower.ffxi.get_items(0) or {}
        for i = 1, bag.max or 0 do
            local it = bag[i]
            if it and it.id ~= 0 and tradable(it) then items[it.id] = (items[it.id] or 0) + it.count end
        end
        for _, id in pairs(windower.ffxi.get_key_items() or {}) do kis[id] = true end
        return items, kis
    end

    -- 'held' (the key item), 'ready' (the items for it) or 'missing', and a text saying what
    local function status(zone, tier, nm, items, kis)
        if kis[nm.ki] then return 'held', 'key item held' end
        if tier.shared then
            for _, s in ipairs(zone.shared) do
                if (items[s[1]] or 0) >= s[2] then return 'ready', ('ready: %d %s'):format(s[2], item_name(s[1])) end
            end
            return 'missing', 'needs a shared item'
        end
        local lacking = {}
        for _, s in ipairs(nm.items) do
            local short = s[2] - (items[s[1]] or 0)
            if short > 0 then lacking[#lacking + 1] = ('%d %s'):format(short, item_name(s[1])) end
        end
        if #lacking == 0 then return 'ready', 'ready to trade' end
        return 'missing', 'needs ' .. lacking[1] .. (#lacking > 1 and (' +%d more'):format(#lacking - 1) or ''),
            'needs ' .. table.concat(lacking, ', ')
    end

    -- everything the window and //ms geas show: the zones, their tiers and monsters, as they are now
    local function list()
        local items, kis = held()
        local zones = {}
        for i, z in ipairs(geas_data) do
            local zone = {zone = z.zone, npc = z.npc, at = z.at, n = 0, picked = 0, ready = 0, held = 0, shared = {}, tiers = {}}
            for j, s in ipairs(z.shared) do
                zone.shared[j] = {name = item_name(s[1]), need = s[2], have = items[s[1]] or 0}
            end
            for j, t in ipairs(z.tiers) do
                local tier = {name = t.name, shared = t.shared, nms = {}, picked = 0}
                for k, nm in ipairs(t.nms) do
                    local state, short, full = status(z, t, nm, items, kis)
                    local on = picked[nm.ki] == true
                    tier.nms[k] = {ki = nm.ki, name = nm.name, picked = on, state = state, text = short, full = full or short}
                    zone.n = zone.n + 1
                    if on then
                        tier.picked, zone.picked = tier.picked + 1, zone.picked + 1
                        if state ~= 'missing' then zone[state] = zone[state] + 1 end
                    end
                end
                zone.tiers[j] = tier
            end
            zones[i] = zone
        end
        local lens = kis[RADIALENS] and 'Radialens' or kis[TRIBULENS] and 'Tribulens' or nil
        return zones, lens
    end

    -- pick or drop monsters. nms = a list of {ki = ...} (the window's rows)
    local function pick(nms, on)
        for _, nm in ipairs(nms) do picked[nm.ki] = on or nil end
        save()
    end

    -- the monsters a typed word means: 'all', a zone, or part of a monster's name
    local function find(text)
        local hits = {}
        for _, z in ipairs(geas_data) do
            local whole = text == 'all' or norm(z.zone):gsub('[^%a]', ''):find((text:gsub('[^%a]', '')), 1, true) ~= nil
            for _, t in ipairs(z.tiers) do
                for _, nm in ipairs(t.nms) do
                    if whole or norm(nm.name):find(text, 1, true) then hits[#hits + 1] = nm end
                end
            end
        end
        return hits
    end

    return {list = list, pick = pick, find = find}
end
