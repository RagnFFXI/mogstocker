-- What the Mog Stocker window shows, independent of how it is drawn.
--
-- Both backends (mogstocker_ui.lua, drawn with Windower's `texts`, and mogstocker_nui.lua, drawn with
-- the nui library) ask this module for rows and draw them. A row is
--     {s = 'text of the whole row', segs = {{from, to, fn}, ...}, parts = {...}, color = {r, g, b}}
-- `s` and `segs` (character ranges that react to a click) serve the monospace backend. `parts` serve
-- the pixel backend: each part is {text, fn, col = start column, rcol = right-edge column, n = text
-- for the pixel backend}, with columns counted in character cells, so the two backends lay out the
-- same rows. Clicking a part calls fn(); the backend then asks for the rows again.
local M = {}

M.C = {
    on   = {130, 255, 150},
    off  = {175, 175, 175},
    head = {255, 220, 120},
    dim  = {130, 130, 150},
    warn = {255, 150, 120},
}
local C = M.C

local function line(parts, color)
    local s, segs = '', {}
    for _, p in ipairs(parts) do
        local from = #s
        s = s .. p[1]
        if p[2] then segs[#segs + 1] = {from, #s, p[2]} end
    end
    return {s = s, segs = segs, parts = parts, color = color}
end
M.line = line

local function check(on) return on and '[x] ' or '[ ] ' end

-- st: {tab, expanded = {}, cat, page}: what the player has opened or selected in the window
function M.new(api, st)
    local R = {}

    local function member(list, name)
        for i, n in ipairs(list) do
            if api.norm(n) == api.norm(name) then return i end
        end
    end

    local function toggle_member(list, name, save)
        local i = member(list, name)
        if i then table.remove(list, i) else list[#list + 1] = name end
        save()
    end

    ------------------------------------------------------------------
    -- Automation tab
    ------------------------------------------------------------------
    -- costs = true: say after the label what it costs (spending.lua)
    local function toggle_row(key, label, costs)
        local on = api.toggle_get(key)
        local f = function() api.toggle_set(key, not on) end
        if costs then label = ('%s (%s)'):format(label, api.spending[key].short) end
        return line({{check(on), f}, {label, f}}, on and C.on or C.off)
    end

    -- a master toggle plus a collapsible list of choices (gems, orbs, Delve colors)
    local function list_rows(rows, key, title, names, list, save, label_of)
        local on = api.toggle_get(key)
        local flip = function() api.toggle_set(key, not on) end
        local open = st.expanded[key]
        local expand = function() st.expanded[key] = not open end
        rows[#rows + 1] = line({{check(on), flip}, {title, flip},
            {('  (%d chosen)  '):format(#list)}, {open and '[-] hide' or '[+] choose', expand}},
            on and C.on or C.off)
        if open then
            for _, name in ipairs(names) do
                local chosen = member(list, name) ~= nil
                local f = function() toggle_member(list, name, save) end
                rows[#rows + 1] = line({{'      '}, {check(chosen), f}, {label_of and label_of(name) or name, f}},
                chosen and C.on or C.off)
            end
        end
    end

    function R.auto()
        local rows = {}
        local enabled = api.settings.enabled
        local ef = function() api.settings.enabled = not enabled; api.settings:save() end
        rows[#rows + 1] = line({{check(enabled), ef}, {'Mog Stocker automation (//ms on, //ms off)', ef},
            {enabled and '' or '   (off: nothing is fetched)'}}, enabled and C.on or C.warn)
        if api.is_paused() then
            rows[#rows + 1] = line({{'[Resume]', function() api.resume() end},
                {'  paused (a Curio order needed room in your bag)'}}, C.warn)
        end
        local orb_names = {}
        for _, o in ipairs(api.orb_list) do orb_names[#orb_names + 1] = o.name end
        rows[#rows + 1] = line({{'FREE: done automatically when you are near'}}, C.head)
        rows[#rows + 1] = toggle_row('moglophone',  'Moglophone: Pilgrim Moogle, Rabao (every 21 h)')
        rows[#rows + 1] = toggle_row('canteen',     'Mystical canteen: Incantrix, Reisenjima (3 stored)')
        rows[#rows + 1] = toggle_row('assault',     'Assault: Imperial Army I.D. tag, Rytaal (Whitegate)')
        rows[#rows + 1] = toggle_row('limbus',      'Limbus ???: weekly Apollyon / Temenos Code')
        rows[#rows + 1] = line({{'COSTS SOMETHING: only what you switch on'}}, C.head)
        rows[#rows + 1] = toggle_row('moglophone2', 'Moglophone II: keep 3', true)
        rows[#rows + 1] = toggle_row('wildskeeper', 'Wildskeeper items, Dimmian', true)
        rows[#rows + 1] = toggle_row('sinister',    'Sinister Reign entry, Malobra', true)
        rows[#rows + 1] = toggle_row('deposit',     'Shami: deposit seals and crests', true)
        rows[#rows + 1] = toggle_row('voucher_buy', 'Greyson: buy 5 vouchers a month', true)
        rows[#rows + 1] = toggle_row('vouchers',    'Greyson: store Silver Vouchers', true)
        rows[#rows + 1] = toggle_row('spent_orbs',  'Greyson: trade in a spent orb', true)
        rows[#rows + 1] = toggle_row('venus_orb',   'Greyson: keep a Venus Orb', true)
        rows[#rows + 1] = toggle_row('nyzul',       'Nyzul Isle orders: Sorrowful Sage', true)
        rows[#rows + 1] = toggle_row('neo_nyzul',   'Neo Nyzul Isle orders, or this', true)
        rows[#rows + 1] = toggle_row('vagary_pearl', 'Vagary pearl, Leafallia', true)
        list_rows(rows, 'delve', 'Delve planchettes (trades a rock)', api.delve_colors, api.delves, api.save_delves)
        list_rows(rows, 'gems', 'Phantom gems (merit points)', api.gem_names(), api.gems, api.save_gems, api.gem_label)
        list_rows(rows, 'orbs', 'Shami orbs (stored seals)', orb_names, api.orbs, api.save_orbs)
        rows[#rows + 1] = line({{'RECORDS OF EMINENCE: sets objectives only, spends nothing'}}, C.head)
        rows[#rows + 1] = toggle_row('primer1',     api.primer_label(1))
        rows[#rows + 1] = toggle_row('primer2',     api.primer_label(2))
        local mode = api.settings.unm_mode
        local parts = {{'Unity NM objectives:  '}}
        for _, m in ipairs({'junction', 'zone', 'off'}) do
            parts[#parts + 1] = {(mode == m and '[*%s*]' or '[ %s ]'):format(m),
                                 function() api.settings.unm_mode = m; api.settings:save() end}
            parts[#parts + 1] = {' '}
        end
        rows[#rows + 1] = line(parts, mode == 'off' and C.off or C.on)
        local cleanup = api.settings.unm_cleanup
        local cf = function() api.settings.unm_cleanup = not cleanup; api.settings:save() end
        rows[#rows + 1] = line({{'      '}, {check(cleanup), cf}, {'cancel those objectives again after you zone', cf}},
            cleanup and C.on or C.off)
        -- Peculiar Foes: the switch, and a list of what is still to do (click one to correct it)
        local todo, finished = api.foes_list()
        local foes_on, open = api.toggle_get('foes'), st.expanded.foes
        local flip = function() api.toggle_set('foes', not foes_on) end
        rows[#rows + 1] = line({{check(foes_on), flip}, {'Peculiar Foes objectives', flip},
            {('  (%d of %d to do)  '):format(#todo, #todo + #finished)},
            {open and '[-] hide' or '[+] list', function() st.expanded.foes = not open end}}, foes_on and C.on or C.off)
        if open then
            rows[#rows + 1] = line({{'      [x] done this update   ? done before, maybe this update'}}, C.dim)
            for _, group in ipairs({todo, finished}) do
                for _, r in ipairs(group) do
                    local f = function() api.foes_mark(r.foe, not r.done and 'marked' or nil) end
                    rows[#rows + 1] = line({{'      '}, {check(r.done), f},
                        {('%-5s %s (%s)%s'):format(r.foe.number, r.foe.zone, r.foe.at,
                            (r.maybe and ' ?' or '') .. (r.set and '  set now' or '')), f}}, r.done and C.off or C.on)
                end
            end
        end
        return rows
    end

    ------------------------------------------------------------------
    -- Geas Fete tab: zones, their tiers, and a tick per monster with what its key item still needs
    ------------------------------------------------------------------
    local function all_none(parts, nms, pick)
        parts[#parts + 1] = {'[all]', function() pick(nms, true) end}
        parts[#parts + 1] = {' '}
        parts[#parts + 1] = {'[none]', function() pick(nms, false) end}
        return parts
    end
    local function opener(key, default)
        local open = st.expanded[key]
        if open == nil then open = default end
        return open, {open and '[-] ' or '[+] ', function() st.expanded[key] = not open end}
    end

    function R.geas()
        local rows = {}
        local zones, lens = api.geas_list()
        rows[#rows + 1] = line({{'GEAS FETE: tick the monsters you farm  '}, {'[Refresh]', function() end}}, C.head)
        rows[#rows + 1] = line({{'Lens: ' .. (lens or 'none held (needed to pop a monster)')}}, lens and C.on or C.warn)
        rows[#rows + 1] = toggle_row('geas_trade', 'Trade for the monsters ticked below', true)
        rows[#rows + 1] = toggle_row('other_bags', 'Use items from my other bags', true)
        rows[#rows + 1] = toggle_row('radialens', 'Keep a Radialens', true)
        for i, z in ipairs(zones) do
            local every = {}
            for _, t in ipairs(z.tiers) do for _, nm in ipairs(t.nms) do every[#every + 1] = nm end end
            local open, button = opener('geas' .. i, false)
            rows[#rows + 1] = line(all_none({button, {z.zone, button[2]},
                {('  %s (%s)  %d of %d  '):format(z.npc, z.at, z.picked, z.n)}}, every, api.geas_pick), C.head)
            if open then
                local show, shared_button = opener('geas_shared' .. i, false)
                rows[#rows + 1] = line({{'  '}, shared_button, {'shared items: any one set gives any Tier I', shared_button[2]}}, C.dim)
                if show then
                    for _, s in ipairs(z.shared) do
                        rows[#rows + 1] = line({{('        %d %-18s have %d %s'):format(s.need, s.name, s.have, s.more or '')}},
                            s.have >= s.need and C.on or C.off)
                    end
                end
                for _, t in ipairs(z.tiers) do
                    rows[#rows + 1] = line(all_none({{('  %s  (%d of %d)%s  '):format(t.name, t.picked, #t.nms, t.by_hand and '  trade by hand' or '')}}, t.nms, api.geas_pick), C.head)
                    for _, nm in ipairs(t.nms) do
                        local f = function() api.geas_pick({nm}, not nm.picked) end
                        local each = nm.picked and nm.items or nil           -- ticked: every item; otherwise 'X 1 of 5 +1 more'
                        rows[#rows + 1] = line({{'  '}, {check(nm.picked), f},
                            {('%-24s %s'):format(nm.name, each and nm.state == 'missing' and 'needs:' or nm.text), f}},
                            nm.state ~= 'missing' and C.on or nm.picked and C.warn or C.off)
                        for _, it in ipairs(each or {}) do
                            rows[#rows + 1] = line({{('          %-22s %d of %d %s'):format(it.name, it.have, it.need, it.more or '')}}, it.have >= it.need and C.on or C.dim)
                        end
                    end
                end
            end
        end
        return rows
    end

    ------------------------------------------------------------------
    -- Abyssea tab: zones, and a tick per monster that is popped with items, with what is still missing
    ------------------------------------------------------------------
    function R.abyssea()
        local rows = {}
        rows[#rows + 1] = line({{'ABYSSEA: pops that take items  '}, {'[Refresh]', function() end}}, C.head)
        rows[#rows + 1] = toggle_row('abyssea_pop', 'Pop the monsters ticked below', true)
        rows[#rows + 1] = line({{'      when you walk up to their ???. By hand: //ms pop'}}, C.dim)
        rows[#rows + 1] = toggle_row('other_bags', 'Use items from my other bags', true)
        for i, z in ipairs(api.abyssea_list()) do
            local open, button = opener('abyssea' .. i, false)
            rows[#rows + 1] = line(all_none({button, {('%-11s'):format((z.zone:gsub('^Abyssea %- ', ''))), button[2]},
                {('  %2d ready  %2d of %2d picked  '):format(z.ready, z.picked, z.n)}}, z.nms, api.abyssea_pick),
                z.ready > 0 and C.on or C.head)
            if open then
                for _, nm in ipairs(z.nms) do
                    local f = function() api.abyssea_pick({nm}, not nm.picked) end
                    rows[#rows + 1] = line({{'  '}, {check(nm.picked), f},
                        {('%-22s %-5s %s%s'):format(nm.name, nm.at, nm.text, nm.ki_held and ' *' or ''), f}},
                        nm.state == 'ready' and C.on or nm.picked and C.warn or C.off)
                    -- one item: the row itself names it, unless it is in another bag
                    for _, it in ipairs((#nm.items > 1 or nm.items[1].where) and nm.items or {}) do
                        rows[#rows + 1] = line({{('          %-4s %s%s'):format(it.held and 'have' or 'need', it.name, it.where and (' (in %s)'):format(it.where) or '')}}, it.held and C.on or C.dim)
                    end
                end
            end
        end
        rows[#rows + 1] = line({{'* = you already hold the key item it gives'}}, C.dim)
        return rows
    end

    ------------------------------------------------------------------
    -- Curio shop tab
    ------------------------------------------------------------------
    local function set_stacks(name, n)
        n = math.max(0, math.min(99, n))
        if n == 0 then api.stock[name] = nil else api.stock[name] = {enabled = true, stacks = n} end
        api.save_stock()
    end

    -- the catalog by menu category, sorted by name, built once
    local by_cat = {}
    local function category_items(cat)
        if not by_cat[cat] then
            local items = {}
            for id, e in pairs(api.curio_catalog) do
                if e.option == cat then
                    local it = api.res.items[id]
                    if it then items[#items + 1] = {name = it.en, price = e.price} end
                end
            end
            table.sort(items, function(a, b) return a.name < b.name end)
            by_cat[cat] = items
        end
        return by_cat[cat]
    end

    -- per = items per page, or nil to list the whole category (the pixel backend scrolls instead)
    function R.curio(per)
        local rows = {}
        local on = api.toggle_get('curio')
        local flip = function() api.toggle_set('curio', not on) end
        rows[#rows + 1] = line({{check(on), flip}, {'Curio shop: keep the items below stocked', flip},
            {on and '' or '   (off: nothing is bought)'}}, on and C.on or C.warn)

        local parts = {{'Menu category:  '}}
        for c = 1, 4 do
            parts[#parts + 1] = {(st.cat == c and '[*%d*]' or '[ %d ]'):format(c),
                                 function() st.cat = c; st.page = 1 end}
            parts[#parts + 1] = {' '}
        end
        rows[#rows + 1] = line(parts, C.head)

        local items = category_items(st.cat)
        local first, last = 1, #items
        if per then
            local pages = math.max(1, math.ceil(#items / per))
            st.page = math.max(1, math.min(pages, st.page))
            rows[#rows + 1] = line({{'[< prev]', function() st.page = st.page - 1 end},
                {('   page %d of %d, %d items   '):format(st.page, pages, #items)},
                {'[next >]', function() st.page = st.page + 1 end}}, C.head)
            first, last = (st.page - 1) * per + 1, math.min(#items, st.page * per)
        else
            rows[#rows + 1] = line({{('%d items. Scroll for more.'):format(#items)}}, C.dim)
        end

        for i = first, last do
            local it = items[i]
            local entry = api.stock[it.name]
            local n = entry and entry.stacks or 0
            local enabled = entry ~= nil and entry.enabled ~= false
            local function flip_item()
                if entry then entry.enabled = not enabled; api.save_stock() else set_stacks(it.name, 1) end
            end
            local label = it.name
            if #label > 30 then label = label:sub(1, 30) end
            rows[#rows + 1] = line({
                {check(enabled), flip_item, col = 0},
                {('%-31s'):format(label), flip_item, col = 4, n = label, fit = 30},
                {'[-]', function() set_stacks(it.name, n - 1) end, col = 35},
                {('%3d '):format(n), nil, rcol = 41, n = tostring(n)},
                {'[+]', function() set_stacks(it.name, n + 1) end, col = 42},
                {('  stacks   %6d gil'):format(it.price), nil, col = 46, n = ('stacks   %d gil'):format(it.price)},
            }, enabled and C.on or (n > 0 and C.off or C.dim))
        end
        return rows
    end

    return R
end

return M
