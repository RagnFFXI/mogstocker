-- mogstocker_store.lua: reads and writes the addon's saved lists (stock.lua, gems.lua, timers.lua, ...).
-- Each file is a Lua chunk that returns one table, so it loads with loadfile and can be edited by hand.
-- Pure Lua with no Windower calls, so tools/store_test.lua runs it outside the game.
--
--   local t = store.load(path)                 -- the saved table, or {} when the file is missing or broken
--   local t = store.load(path, function() ... end)  -- or the default this function builds
--   store.save(path, t, {inline_at = 2, header = '-- comment'})
--
-- Layout: tables nearer the top than `inline_at` (default 2) get one entry per line, deeper ones are written
-- on one line. Lists keep their order; other keys are sorted (numbers first), so the files diff cleanly.

local store = {}

local keywords = {}
for w in ('and break do else elseif end false for function if in local nil not or repeat return then true until while')
        :gmatch('%a+') do keywords[w] = true end

local function key_order(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end               -- 'number' before 'string'
    if ta ~= 'number' and ta ~= 'string' then return tostring(a) < tostring(b) end
    return a < b
end

local function is_list(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n == #t
end

local function scalar(v)
    local tv = type(v)
    if tv == 'string' then return ('%q'):format(v) end
    if tv == 'boolean' then return tostring(v) end
    if tv == 'number' then
        if v ~= v then return '0/0' end
        if v == math.huge then return '1/0' end
        if v == -math.huge then return '-1/0' end
        if v == math.floor(v) and v > -2^53 and v < 2^53 then return ('%.0f'):format(v) end  -- %d overflows past 2^31 on some builds
        return ('%.17g'):format(v)
    end
    error('mogstocker_store: cannot save a ' .. tv)
end

local function key(k, inline)
    if type(k) == 'string' then
        if inline and k:match('^[%a_][%w_]*$') and not keywords[k] then return k end
        return ('[%q]'):format(k)
    end
    return '[' .. scalar(k) .. ']'
end

local function write(out, v, depth, inline_at)
    if type(v) ~= 'table' then out[#out + 1] = scalar(v); return end
    local list, keys = is_list(v), {}
    if list then
        for i = 1, #v do keys[i] = i end
    else
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, key_order)
    end
    if depth >= inline_at then
        out[#out + 1] = '{'
        for i, k in ipairs(keys) do
            if i > 1 then out[#out + 1] = ', ' end
            if not list then out[#out + 1] = key(k, true) .. ' = ' end
            write(out, v[k], depth + 1, inline_at)
        end
        out[#out + 1] = '}'
    else
        out[#out + 1] = '{\n'
        local pad = ('    '):rep(depth + 1)
        for _, k in ipairs(keys) do
            out[#out + 1] = pad
            if not list then out[#out + 1] = key(k, false) .. ' = ' end
            write(out, v[k], depth + 1, inline_at)
            out[#out + 1] = ',\n'
        end
        out[#out + 1] = ('    '):rep(depth) .. '}'
    end
end

-- the file's text: optional header comment, then `return {...}`
function store.serialize(value, opts)
    opts = opts or {}
    local out = {}
    if opts.header then out[1] = opts.header .. '\n' end
    out[#out + 1] = 'return '
    write(out, value, 0, opts.inline_at or 2)
    out[#out + 1] = '\n'
    return table.concat(out)
end

-- returns true, or nil and the reason (the file is left alone if the table cannot be written)
function store.save(path, value, opts)
    local ok, text = pcall(store.serialize, value, opts)
    if not ok then return nil, text end
    local f, err = io.open(path, 'w')
    if not f then return nil, err end
    f:write(text)
    f:close()
    return true
end

-- the table the file returns; a missing or unreadable file gives the default (a table, or a function that builds one)
function store.load(path, default)
    local chunk = loadfile(path)
    if chunk then
        local ok, value = pcall(chunk)
        if ok and type(value) == 'table' then return value end
    end
    if type(default) == 'function' then return default() end
    return default or {}
end

return store
