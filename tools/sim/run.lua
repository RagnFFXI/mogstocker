-- Runs the addon through the scripted scenarios in tools/sim/scenarios.lua and prints a transcript.
--   luajit tools/sim/run.lua <addon folder> <addon file> <scratch folder>             every scenario
--   luajit tools/sim/run.lua <addon folder> <addon file> <scratch folder> <scenario>  one scenario
-- Each scenario runs in its own process, so nothing carries over between them. tools/preflight.py
-- compares the transcripts with tools/sim/expected/.
local root, addon, tmp, only = arg[1], arg[2], arg[3], arg[4]
local here = root .. '/tools/sim/'
local scenarios = dofile(here .. 'scenarios.lua')

if not only then
    local lua = arg[-1]
    for _, s in ipairs(scenarios) do
        local p = io.popen(('%q %q %q %q %q %q 2>&1'):format(lua, here .. 'run.lua', root, addon, tmp, s.name))
        io.write(p:read('*a'))
        p:close()
    end
    return
end

local sc
for _, s in ipairs(scenarios) do if s.name == only then sc = s end end
assert(sc, 'no scenario called ' .. only)

package.path = here .. '?.lua;' .. package.path
local sim = require('sim')
local dir = tmp .. '/' .. only
os.execute(('rm -rf %q && mkdir -p %q'):format(dir, dir))
sim.root = root
sim.build_resources(root, {no_gems = (only == 'gems_unrecorded'),
                           no_ki = (only == 'unknown_key_item') and 'Macabre simulacrum' or nil})
sim.install(dir)
sim.files = function(files)
    for name, text in pairs(files) do
        local f = assert(io.open(dir .. '/' .. name, 'w'))
        f:write(text, '\n')
        f:close()
    end
end
-- Scenarios run as a player from before 0.3.0, whose spending switches are on, unless they say sim.fresh = true
-- (a first install, with no saved files).
sim.start = function()
    local f = io.open(dir .. '/toggles.lua')
    if f then f:close() elseif not sim.fresh then sim.files({['toggles.lua'] = 'return {}'}) end
    sim.load_addon(addon)
end

sc.run(sim)

io.write(('==== %s\n'):format(only), sim.transcript())
local saved = {'stock.lua', 'gems.lua', 'delves.lua', 'unm_ids.lua', 'unm_active.lua', 'foes_active.lua', 'foes_done.lua', 'foes.log', 'pops.log', 'vouchers.lua', 'geas.lua', 'abyssea.lua', 'timers.lua', 'limbus.lua',
               'toggles.lua', 'orbs.lua', 'visits.log', 'chat.log',
               'record.log'}
for _, name in ipairs(saved) do
    local f = io.open(dir .. '/' .. name)
    if f then
        io.write(('---- %s\n'):format(name), f:read('*a'))
        f:close()
    end
end
