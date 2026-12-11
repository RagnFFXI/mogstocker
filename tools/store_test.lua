-- Checks mogstocker_store.lua outside the game. Run by tools/preflight.py when LuaJIT is installed:
--   luajit tools/store_test.lua <addon folder> <scratch folder>
local root, tmp = arg[1], arg[2]
package.path = root .. '/?.lua;' .. package.path
local store = require('mogstocker_store')

local failed = 0
local function check(what, got, want)
    if got ~= want then
        failed = failed + 1
        io.write(('FAIL %s\n  got:  %s\n  want: %s\n'):format(what, tostring(got), tostring(want)))
    end
end

local function same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= 'table' then return a == b or (a ~= a and b ~= b) end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

-- the layouts the addon's files have always had
check('list', store.serialize({'Avatar phantom gem', "Shadow Lord's phantom gem"}),
    'return {\n    "Avatar phantom gem",\n    "Shadow Lord\'s phantom gem",\n}\n')
check('empty', store.serialize({}), 'return {\n}\n')
check('stock', store.serialize({['Bead Pouch'] = {enabled = true, stacks = 2}}, {inline_at = 1}),
    'return {\n    ["Bead Pouch"] = {enabled = true, stacks = 2},\n}\n')
check('ids', store.serialize({Bia = 817, ['Emperor Arthro'] = 825}),
    'return {\n    ["Bia"] = 817,\n    ["Emperor Arthro"] = 825,\n}\n')
check('nested', store.serialize({Ragn = {mog = {taken = {1733800000, 2}, backoff = 0}}}, {header = '-- hi'}),
    '-- hi\nreturn {\n    ["Ragn"] = {\n        ["mog"] = {backoff = 0, taken = {1733800000, 2}},\n    },\n}\n')
check('number keys', store.serialize({x = {[825] = 'B', [817] = 'A'}}),
    'return {\n    ["x"] = {\n        [817] = "A",\n        [825] = "B",\n    },\n}\n')
check('mixed keys', store.serialize({a = 1, [2] = 2}), 'return {\n    [2] = 2,\n    ["a"] = 1,\n}\n')
check('keyword key', store.serialize({{['end'] = 1}}, {inline_at = 1}), 'return {\n    {["end"] = 1},\n}\n')
check('big number', store.serialize({4294967296}), 'return {\n    4294967296,\n}\n')

-- what is saved comes back the same
local value = {['a\nb"c'] = {1.5, -3, true, false}, n = {[1] = 'x', [3] = 'y'}, inf = {1/0, -1/0}, deep = {{{{}}}}}
local path = tmp .. '/store_test.lua'
check('save', store.save(path, value), true)
check('round trip', same(store.load(path), value), true)

-- missing, broken or odd files give the default
check('missing file', #store.load(tmp .. '/no_such_file.lua'), 0)
local f = io.open(path, 'w'); f:write('return {'); f:close()
check('broken file', #store.load(path), 0)
f = io.open(path, 'w'); f:write('return 7'); f:close()
check('not a table', #store.load(path), 0)
check('default function', store.load(path, function() return {'Celadon'} end)[1], 'Celadon')
check('default table', store.load(path, {'x'})[1], 'x')

-- a value that cannot be written leaves the old file alone
f = io.open(path, 'w'); f:write('return {"kept"}\n'); f:close()
check('refuses a function', store.save(path, {print}), nil)
check('file kept', store.load(path)[1], 'kept')
os.remove(path)

if failed > 0 then os.exit(1) end
print('store_test: all checks passed')
