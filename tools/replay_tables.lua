-- Prints the addon's data tables as JSON, for tools/replay.py (which checks them against the recordings).
-- Run with LuaJIT from anywhere: luajit tools/replay_tables.lua <project root>
local root = assert(arg[1], 'usage: luajit replay_tables.lua <project root>')
package.path = root .. '/?.lua;' .. package.path

local function encode(v, out)
    local t = type(v)
    if t == 'nil' then out[#out + 1] = 'null'
    elseif t == 'boolean' then out[#out + 1] = tostring(v)
    elseif t == 'number' then out[#out + 1] = (v == math.floor(v)) and ('%d'):format(v) or tostring(v)
    elseif t == 'string' then
        out[#out + 1] = '"' .. v:gsub('[%c"\\]', function(c) return ('\\u%04x'):format(c:byte()) end) .. '"'
    elseif t == 'table' then
        local n = #v
        local is_array = n > 0
        if is_array then
            for k in pairs(v) do
                if type(k) ~= 'number' or k < 1 or k > n or k % 1 ~= 0 then is_array = false; break end
            end
        end
        if is_array then
            out[#out + 1] = '['
            for i = 1, n do
                if i > 1 then out[#out + 1] = ',' end
                encode(v[i], out)
            end
            out[#out + 1] = ']'
        else
            local keys = {}
            for k in pairs(v) do keys[#keys + 1] = k end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            out[#out + 1] = '{'
            for i, k in ipairs(keys) do
                if i > 1 then out[#out + 1] = ',' end
                encode(tostring(k), out)
                out[#out + 1] = ':'
                encode(v[k], out)
            end
            out[#out + 1] = '}'
        end
    else
        out[#out + 1] = 'null'      -- functions and the like: not data
    end
end

local npcs = require('npc_data')
for _, e in ipairs(npcs) do e.catalog = nil end    -- the catalog is printed once, below
local out = {}
encode({
    npcs = npcs,
    gems = require('gem_data'),
    delve = require('delve_data'),
    orbs = require('orb_data'),
    curio = require('curio_catalog'),
}, out)
io.write(table.concat(out), '\n')
