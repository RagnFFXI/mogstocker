-- Checks the plain window (mogstocker_ui.lua) outside the game: the mouse wheel, the page buttons, the scroll bar and the
-- tabs. Run by tools/preflight.py when LuaJIT is installed:   luajit tools/ui_test.lua <addon folder>
-- Windower's mouse event kinds: 0 move, 1 and 2 left button down and up, 10 the wheel (as Steward, XivParty, Rhombus use it).
package.path = arg[1] .. '/?.lua;' .. package.path
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1; io.write('FAIL ' .. what .. '\n') end
end

local CW, ROW_H, mouse = 7, 18, nil
package.preload['texts'] = function()
    return {new = function()
        local t = {x = 0, y = 0, s = '', shown = false}
        function t:text(s) self.s = s end
        function t:pos(x, y) self.x, self.y = x, y end
        function t:color() end
        function t:show() self.shown = true end
        function t:hide() self.shown = false end
        function t:destroy() end
        function t:extents() return #self.s * CW + 6, ROW_H end
        function t:hover(mx, my) return self.shown and mx >= self.x and mx < self.x + #self.s * CW + 6 and my >= self.y and my < self.y + ROW_H end
        _G.drawn = _G.drawn or {}; drawn[#drawn + 1] = t
        return t
    end}
end
windower = {register_event = function(name, fn) if name == 'mouse' then mouse = fn end end}

local ui = require('mogstocker_ui')
local nms = {}
for i = 1, 60 do nms[i] = {name = 'Monster ' .. i, at = 'A-1', picked = false, state = 'missing', text = 'needs an item', items = {{name = 'An item', held = false}}} end
nms[3].items = {{name = 'First item', held = true}, {name = 'Second item', held = false, where = 'sack'}}
local settings = {ui_x = 100, ui_y = 50, ui_rows = 18, ui_cols = 66, save = function() end, enabled = true,
                  unm_mode = 'junction', unm_cleanup = true}
local function none() return {}, {} end
ui.init({settings = settings, norm = string.lower, say = function(s) check('said: ' .. s, false) end,
    toggle_get = function() return false end, toggle_set = none, spending = require('spending'),
    is_paused = function() return false end, delve_colors = {'A'}, delves = {}, gem_names = none, gems = {}, orb_list = {},
    orbs = {}, primer_label = function(i) return 'Ambuscade Primer Vol. ' .. i end, foes_list = none, geas_pick = none,
    geas_list = function()
        local each = {{name = 'First shell', need = 3, have = 3}, {name = 'Second shell', need = 2, have = 1}}
        local function nm(name, on) return {ki = 1, name = name, picked = on, state = 'missing', text = 'Second shell: 1 of 2 +1 more', items = each} end
        return {{zone = 'Test zone', npc = 'Nobody', at = 'A-1', n = 2, picked = 1, shared = {},
                 tiers = {{name = 'Tier I', picked = 1, nms = {nm('Ticked', true), nm('Unticked', false)}}}}}
    end,
    abyssea_list = function() return {{zone = 'Abyssea - Test', id = 1, n = 60, picked = 0, ready = 0, nms = nms}} end,
    abyssea_pick = function(list, on) for _, nm in ipairs(list) do nm.picked = on end end})

local function row(i) return drawn[i].s end
local function find(text) for i, t in ipairs(drawn) do local c = t.shown and t.s:find(text, 1, true); if c then return i, c end end end
local function click(i, col)
    mouse(1, 100 + 3 + (col - 1) * CW + 3, 50 + (i - 1) * ROW_H + 5, 0, false)
    mouse(2, 0, 0, 0, false)
end
local function press(text) local i, c = find(text); check('on screen: ' .. text, i ~= nil); if i then click(i, c + 1) end end
local function first() return tonumber((row(2):match('Rows (%d+)'))) end

local ok, err = pcall(ui.show)
if not ok then                                   -- the first tab needs more of the addon than this stand-in has
    check('show: ' .. tostring(err), false)
end
for _, tab in ipairs({'Main', 'Curio', 'Geas Fete', 'Abyssea'}) do check('tab ' .. tab, row(1):find(tab, 1, true)) end
check('the close button fits', row(1):find('[Close]', 1, true))
press('Geas Fete'); press('[+]')
local _, short = find('Unticked'); check('an unticked monster keeps the short text', short and find('+1 more'))
check('a ticked monster lists every item', find('First shell') and find('3 of 3') and find('1 of 2'))
do
    local n = 0
    for _, t in ipairs(drawn) do if t.shown and t.s:find('Second shell  ', 1, true) then n = n + 1 end end
    check('only the ticked monster lists its items', n == 1)
end
press('Abyssea')
press('[+]')
check('an item in another bag says where', find('(in sack)'))
check('every item of a pop that takes several is shown', find('have First item') and find('need Second item'))
check('the list is longer than the window', first() == 1)
mouse(10, 130, 120, -120, false); check('wheel down scrolls', first() == 4)
mouse(10, 130, 120, 120, false); check('wheel up scrolls back', first() == 1)
mouse(10, 5, 5, -120, false); check('the wheel outside the window does nothing', first() == 1)
press('[Page down]'); check('page down', first() == 18)
press('[Page up]'); check('page up', first() == 1)
for _ = 1, 20 do press('[Page down]') end
check('the last row can be reached', find('Monster 60 ') ~= nil)
for _ = 1, 20 do press('[Page up]') end
click(3 + 17, 66); check('the bar\'s down arrow', first() == 4)
click(3, 64); check('the bar\'s up arrow, a little to the left', first() == 1)
press('[ ] Monster 2'); check('a click ticks the monster', nms[2].picked == true)
for i, t in ipairs(drawn) do if t.shown then check('row ' .. i .. ' fits', #t.s == 66) end end
if failed > 0 then os.exit(1) end
