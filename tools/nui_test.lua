-- Checks the game-style window (mogstocker_nui.lua) outside the game, with a stand-in for the nui DLL
-- (libs/_mogstocker.dll) and Windower's mouse. Run by tools/preflight.py when LuaJIT is installed:
--   luajit tools/nui_test.lua <addon folder>
-- The stand-in checks every layer command against nui's own grammar (docs/layer-commands.md of nui 1.2.10:
-- tab-separated fields, RRGGBBAA colours, whole numbers), keeps the layers and their offsets and clips, and
-- the test clicks, drags, scrolls and resizes the window by the measured positions of its text.
-- It does not draw: whether the window looks right is still for the game to show.
package.path = arg[1] .. '/?.lua;' .. package.path
local failed = 0
local function check(what, ok)
    if not ok then failed = failed + 1; io.write('FAIL ' .. what .. '\n') end
end

-- advance widths: 6 pixels, digits 7 (any table works; this one makes a cell differ from a letter)
local moji = {}
for i = 1, 96 do moji[i] = 6 end
for b = 0x30, 0x39 do moji[b - 0x1F] = 7 end
local function text_w(s) local w = 0; for i = 1, #s do w = w + moji[s:byte(i) - 0x1F] end; return w end

local layers, pos, calls = {}, {}, {start = 0, stop = 0}
local FIELDS = {W = {6, 7}, T = {5, 5}, R = {6, 6}}
local function is_num(s) return s ~= nil and s:match('^%-?%d+$') ~= nil end
local function parse(id, text)
    local cmds = {}
    local n = 0
    for line in (text .. '\n'):gmatch('(.-)\n') do
        n = n + 1
        if line ~= '' and line:sub(1, 1) ~= '#' then
            local f = {}
            for field in (line .. '\t'):gmatch('(.-)\t') do f[#f + 1] = field end
            local want = FIELDS[f[1]]
            local where = ('layer %d line %d (%s)'):format(id, n, line:gsub('\t', ' | '))
            check(where .. ': known command', want ~= nil)
            if want then
                check(where .. ': field count', #f >= want[1] and #f <= want[2])
                if f[1] == 'W' then
                    for i = 2, 5 do check(where .. ': whole number', is_num(f[i])) end
                elseif f[1] == 'T' then
                    check(where .. ': whole numbers', is_num(f[2]) and is_num(f[3]))
                    check(where .. ': colour', f[4] and f[4]:match('^%x%x%x%x%x%x%x%x$'))
                    check(where .. ': text is plain ASCII', f[5] and not f[5]:find('[%z\1-\31\127-\255]'))
                elseif f[1] == 'R' then
                    for i = 2, 5 do check(where .. ': whole number', is_num(f[i])) end
                    check(where .. ': colour', f[6] and f[6]:match('^%x%x%x%x%x%x%x%x$'))
                end
                cmds[#cmds + 1] = f
            end
        end
    end
    return cmds
end

package.preload['_mogstocker'] = function()
    return {
        start = function() calls.start = calls.start + 1; return true, 'started' end,
        stop = function() calls.stop = calls.stop + 1; return 'stopped' end,
        screen = function(w, h) calls.screen = {w, h} end,
        wtread = function() return 3, 'config' end,
        wintype = function(n) calls.wintype = n end,
        metrics = function() return {moji = moji, from_game = true} end,
        status = function() return {running = true, describe = 'live (stand-in)'} end,
        layer = function(id, z, text)
            check('layer id 1 to 16', type(id) == 'number' and id >= 1 and id <= 16)
            if z == nil then layers[id], pos[id] = nil, nil; return 0 end
            check('layer text is a string', type(text) == 'string')
            layers[id] = {z = z, cmds = parse(id, text)}
            return #layers[id].cmds
        end,
        layer_pos = function(id, ox, oy, x0, y0, x1, y1)
            if not layers[id] then return nil, 'layer_pos: no such layer' end
            for _, v in ipairs({ox, oy, x0 or 0, y0 or 0, x1 or 0, y1 or 0}) do
                check('layer_pos in range', v >= -32768 and v <= 32768)
            end
            pos[id] = {ox = ox, oy = oy, clip = x0 and {x0, y0, x1, y1}}
            return true
        end,
    }
end

local handlers = {}
local SCALE = 1.5                          -- the window is 1.5 times the game's UI resolution
windower = {
    addon_path = arg[1] .. '/',
    register_event = function(name, fn) handlers[name] = fn end,
    get_windower_settings = function() return {x_res = 1920, y_res = 1080, ui_x_res = 1280, ui_y_res = 720} end,
}

local nui_ui = require('mogstocker_nui')
check('the stand-in DLL loads: ' .. tostring(nui_ui.reason), nui_ui.available)

local nms = {}
for i = 1, 60 do nms[i] = {name = 'Monster ' .. i, at = 'A-1', picked = false, state = 'missing', text = 'needs an item', items = {{name = 'An item', held = false}}} end
local saved = 0
local settings = {ui_x = 100, ui_y = 50, ui_w = 520, ui_h = 460, save = function() saved = saved + 1 end, enabled = true,
                  unm_mode = 'junction', unm_cleanup = true}
local function none() return {}, {} end
local said = {}
local res = {items = setmetatable({}, {__index = function(_, id) return {en = 'Stand-in item ' .. id} end})}  -- invented names
nui_ui.init({settings = settings, norm = string.lower, res = res, curio_catalog = require('curio_catalog'),
    stock = {}, save_stock = function() end, say = function(s) said[#said + 1] = s end,
    toggle_get = function() return false end, toggle_set = none, spending = require('spending'),
    is_paused = function() return false end, delve_colors = {'A'}, delves = {}, gem_names = none, gems = {}, orb_list = {},
    orbs = {}, primer_label = function(i) return 'Ambuscade Primer Vol. ' .. i end, foes_list = none, geas_pick = none,
    geas_list = function() return {} end,
    abyssea_list = function() return {{zone = 'Abyssea - Test', id = 1, n = 60, picked = 0, ready = 0, nms = nms}} end,
    abyssea_pick = function(list, on) for _, nm in ipairs(list) do nm.picked = on end end})

local ok, err = pcall(nui_ui.show)
check('show: ' .. tostring(err), ok)
check('started once', calls.start == 1)
check('drawn at the screen resolution', calls.screen and calls.screen[1] == 1920 and calls.screen[2] == 1080)
check('the player\'s window style', calls.wintype == 3)
for id = 1, 4 do check('layer ' .. id .. ' drawn and placed', layers[id] and pos[id]) end
for _, s in ipairs(said) do check('said: ' .. s, false) end

-- find a text in a layer: its position in screen pixels, after the layer's offset
local function find(id, text)
    local l, p = layers[id], pos[id]
    if not l or not p then return nil end
    for _, f in ipairs(l.cmds) do
        if f[1] == 'T' then
            local c = f[5]:find(text, 1, true)
            if c then
                local x = tonumber(f[2]) + text_w(f[5]:sub(1, c - 1)) + p.ox
                local y = tonumber(f[3]) + p.oy
                if not p.clip or (y - p.oy >= p.clip[2] and y - p.oy < p.clip[4]) then return x, y end
            end
        end
    end
end
local function mouse(kind, sx, sy, delta) return handlers.mouse(kind, sx / SCALE, sy / SCALE, delta or 0, false) end
local function click_at(sx, sy) mouse(1, sx, sy); mouse(2, sx, sy) end
local function press(id, text)
    local x, y = find(id, text)
    check('on screen: ' .. text, x ~= nil)
    if x then click_at(x + 3, y + 6) end
end
local function scroll() return pos[3] and pos[3].clip and pos[3].clip[2] end

-- every body text starts inside the body and is not cut off at its right edge (at the default width)
local function fits(tab)
    local body_w = 520 - 2 * 12 - 14 - 4
    for _, f in ipairs(layers[3] and layers[3].cmds or {}) do
        local x0 = tonumber(f[2])
        check(tab .. ': starts inside the body: ' .. f[5], x0 >= 0 and x0 < body_w)
        check(tab .. ': fits the body width: ' .. f[5], x0 + text_w(f[5]) <= body_w)
    end
end

check('the frame is a window', layers[1].cmds[1][1] == 'W' and layers[1].cmds[1][6] == 'Mog Stocker')
check('the Main tab is chosen', find(2, '[*Main*]'))
fits('Main')
press(2, '[ Curio ]')
check('the Curio tab', find(2, '[*Curio*]'))
fits('Curio')
press(2, '[ Geas Fete ]')
fits('Geas Fete')
press(2, '[ Abyssea ]')
check('a click on a tab switches to it', find(2, '[*Abyssea*]'))
press(3, '[+]')
check('the zone opens', find(3, 'Monster 1 '))
check('the body is clipped to the window', pos[3].clip and pos[3].clip[4] - pos[3].clip[2] == 460 - (14 + 40 + 6) - 28)
check('the list is longer than the window', layers[4].cmds[1][1] == 'R' and #layers[4].cmds > 6)

fits('Abyssea')

local wx, wy = settings.ui_x, settings.ui_y                 -- the window's corner (the nui window keeps it in screen pixels)
mouse(10, wx + 50, wy + 200, -120); check('wheel down scrolls three rows', scroll() == 60)
mouse(10, wx + 50, wy + 200, 120);  check('wheel up scrolls back', scroll() == 0)
mouse(10, wx - 30, wy + 200, -120); check('the wheel outside the window does nothing', scroll() == 0)
press(2, '[Page down]'); check('page down', scroll() > 0)
press(2, '[Page up]'); check('page up', scroll() == 0)
for _ = 1, 30 do press(2, '[Page down]') end
check('the last row can be reached', find(3, 'Monster 60 ') ~= nil)
for _ = 1, 30 do press(2, '[Page up]') end
check('back at the top', scroll() == 0)

press(3, 'Monster 2 ')
check('a click on the name ticks the monster', nms[2].picked == true)
local _, name_y = find(3, 'Monster 2 ')
local _, tick_y = find(3, '[x] ')
check('the tick is shown on its row', tick_y ~= nil and tick_y == name_y)
press(3, '[x] ')
check('a click on the tick clears it', nms[2].picked == false)

check('the tabs start just under the top edge', select(2, find(2, '[ Main ]')) == settings.ui_y + 14 + 2
      or select(2, find(2, '[*Main*]')) == settings.ui_y + 14 + 2)
check('the tabs line up with the rows below', select(1, find(2, '[')) == settings.ui_x + 12)
-- a gap in the tab row moves the window, and gives it back
do
    local tx, ty = find(2, '[Close]')
    mouse(1, tx - 6, ty + 6); mouse(0, tx + 14, ty + 16); mouse(2, tx + 14, ty + 16)
    check('a gap by the tabs moves the window', settings.ui_x == 120 and settings.ui_y == 60)
    tx, ty = find(2, '[Close]')
    mouse(1, tx - 6, ty + 6); mouse(0, tx - 26, ty - 4); mouse(2, tx - 26, ty - 4)
    check('and back', settings.ui_x == 100 and settings.ui_y == 50)
end
-- drag the top edge by (90, 60) screen pixels
local before = saved
mouse(1, wx + 200, wy + 10); mouse(0, wx + 290, wy + 70); mouse(2, wx + 290, wy + 70)
check('dragging the title moves the window', settings.ui_x == 100 + 90 and settings.ui_y == 50 + 60)
check('the layers move with it', pos[1].ox == settings.ui_x and pos[1].oy == settings.ui_y)
check('the new place is saved', saved == before + 1)
-- the corner grip, where the window is now
local gx, gy = settings.ui_x, settings.ui_y
mouse(1, gx + 520 - 5, gy + 460 - 5); mouse(0, gx + 640, gy + 560); mouse(2, gx + 640, gy + 560)
check('dragging the corner resizes', settings.ui_w == 644 and settings.ui_h == 564)
check('the frame is redrawn at the new size', layers[1].cmds[1][4] == '644' and layers[1].cmds[1][5] == '564')

-- a click outside the window is the game's
check('a click outside is not swallowed', mouse(1, 5, 5) ~= true)
mouse(2, 5, 5)

press(2, '[Close]')
check('close removes every layer', not layers[1] and not layers[2] and not layers[3] and not layers[4])
check('a closed window ignores the mouse', mouse(1, gx + 50, gy + 10) ~= true)
handlers.unload()
check('nui is stopped on unload', calls.stop == 1)
if failed > 0 then os.exit(1) end
