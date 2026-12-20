#!/usr/bin/env python3
"""Mog Stocker preflight: static checks to run before a change is delivered or loaded in the game.

    python tools/preflight.py              (from the addon folder, or anywhere: it finds the folder itself)
    python tools/preflight.py --update-sim (after a deliberate change of behaviour: accept the new transcript)

It needs only Python 3 for the static checks, which catch the things that have actually gone wrong and
that Lua only reports when the addon is loaded or the line runs. With LuaJIT installed it also compiles
every file, runs tools/store_test.lua, and runs the addon through the game stand-in in tools/sim/:

  structure  every file's blocks, braces and brackets balance (strings and comments aware)
  limits     Lua allows 60 outer variables per function and 200 locals per chunk (we hit the first)
  names      a name used before its `local` is declared silently becomes a nil global; a name that is
             never defined at all is usually a typo
  requires   every require('x') has an x.lua beside it (Windower's own libraries are known)
  data       the gem table, NPC table, Unity table and Curio catalog are internally consistent
  window     every field the window code reads from the addon is handed over by the addon
  docs       every command in the code is mentioned in the README
  sim        the addon, run through scripted NPC visits, sends the same packets and chat lines as
             tools/sim/expected.txt (a difference is a change of behaviour: deliberate or not?)

Exit code 0 = no failures (warnings are advice), 1 = at least one failure.
"""
import difflib
import glob
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

UPVALUE_LIMIT, UPVALUE_WARN = 60, 45
LOCAL_LIMIT, LOCAL_WARN = 200, 150

LUA_WORDS = set('''and break do else elseif end false for function if in local nil not or repeat return then
true until while'''.split())
GLOBALS = set('''windower os io string table math ipairs pairs pcall require tostring tonumber type loadfile
unpack select next coroutine package _addon print setmetatable getmetatable error assert rawget rawset bit
nui texts packets res config'''.split())
WINDOWER_LIBS = {'luau', 'packets', 'resources', 'config', 'texts', 'images', 'lists', 'sets', 'tables',
                 'strings', 'maths', 'queues', 'files', 'logger', '_mogstocker'}

failures, warnings = [], []


def fail(msg): failures.append(msg)
def warn(msg): warnings.append(msg)


def strip(src):
    """Blank out comments and string contents, keeping every character position and newline."""
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if src.startswith('--', i):
            j = src.find('\n', i)
            j = n if j < 0 else j
            out.append(' ' * (j - i)); i = j
        elif c in '\'"':
            q, j = c, i + 1
            while j < n and src[j] != q:
                j += 2 if src[j] == '\\' else 1
            seg = src[i:j + 1]
            out.append(''.join(ch if ch == '\n' else ' ' for ch in seg)); i = j + 1
        else:
            out.append(c); i += 1
    return ''.join(out)


def lua_files():
    found = []
    for base, dirs, files in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d not in ('nui', 'tools', '.git', 'libs')]   # nui is third-party C++
        for f in files:
            if f.endswith('.lua'):
                found.append(os.path.join(base, f))
    return sorted(found)


def rel(path): return os.path.relpath(path, ROOT)


# ---------------------------------------------------------------- structure
def block_tokens(s):
    return [(m.group(0), m.start()) for m in re.finditer(r'\b(function|if|for|while|do|repeat|end|until)\b', s)]


def check_structure(path, s):
    stack, loop_do = [], 0
    for t, pos in block_tokens(s):
        if t in ('function', 'if', 'repeat'): stack.append(t)
        elif t in ('for', 'while'): stack.append(t); loop_do += 1
        elif t == 'do':
            if loop_do: loop_do -= 1
            else: stack.append('do')
        else:
            if not stack:
                fail(f'{rel(path)}: an extra `{t}` near line {s.count(chr(10), 0, pos) + 1}')
                return
            stack.pop()
    if stack:
        fail(f'{rel(path)}: {len(stack)} block(s) are never closed')
    for a, b, what in (('{', '}', 'braces'), ('(', ')', 'parentheses'), ('[', ']', 'brackets')):
        if s.count(a) != s.count(b):
            fail(f'{rel(path)}: unbalanced {what} ({s.count(a)} open, {s.count(b)} closed)')


# ---------------------------------------------------------------- limits
def top_level_locals(s):
    names = set()
    for m in re.finditer(r'^local\s+function\s+([A-Za-z_]\w*)', s, re.M): names.add(m.group(1))
    for m in re.finditer(r'^local\s+([A-Za-z_][\w, ]*?)\s*(?:=|$)', s, re.M):
        if m.group(1).startswith('function'): continue
        for n in re.split(r'\s*,\s*', m.group(1).strip()):
            if re.fullmatch(r'[A-Za-z_]\w*', n): names.add(n)
    return names


def outermost_functions(s):
    stack, spans, loop_do = [], [], 0
    for t, pos in block_tokens(s):
        if t == 'function': stack.append(('function', pos))
        elif t in ('if', 'repeat'): stack.append((t, pos))
        elif t in ('for', 'while'): stack.append((t, pos)); loop_do += 1
        elif t == 'do':
            if loop_do: loop_do -= 1
            else: stack.append(('do', pos))
        else:
            if not stack: return spans
            kind, start = stack.pop()
            if kind == 'function' and not any(k == 'function' for k, _ in stack):
                spans.append((start, pos + len(t)))
    return spans


def check_limits(path, s):
    tl = top_level_locals(s)
    if len(tl) > LOCAL_LIMIT: fail(f'{rel(path)}: {len(tl)} top-level locals (limit {LOCAL_LIMIT})')
    elif len(tl) > LOCAL_WARN: warn(f'{rel(path)}: {len(tl)} top-level locals (limit {LOCAL_LIMIT}); time to split a module')
    worst = []
    for start, end in outermost_functions(s):
        body = s[start:end]
        used = {m.group(1) for m in re.finditer(r'(?<![\w.:])([A-Za-z_]\w*)', body) if m.group(1) in tl}
        worst.append((len(used), s.count('\n', 0, start) + 1))
    worst.sort(reverse=True)
    for count, line in worst[:3]:
        if count > UPVALUE_LIMIT:
            fail(f'{rel(path)}: the function at line {line} refers to about {count} outer variables (limit {UPVALUE_LIMIT})')
        elif count > UPVALUE_WARN:
            warn(f'{rel(path)}: the function at line {line} refers to about {count} outer variables (limit {UPVALUE_LIMIT})')
    return len(tl), (worst[0][0] if worst else 0)


# ---------------------------------------------------------------- names
def check_names(path, s):
    lines = s.split('\n')
    declared = set()
    indented_locals = set()
    for m in re.finditer(r'\blocal\s+function\s+([A-Za-z_]\w*)', s): declared.add(m.group(1))
    for m in re.finditer(r'\blocal\s+([A-Za-z_][\w\s,]*?)\s*(?:=|\n)', s):
        for n in re.split(r'\s*,\s*', m.group(1).strip()):
            if re.fullmatch(r'[A-Za-z_]\w*', n): declared.add(n)
    for m in re.finditer(r'^[ \t]+local\s+([A-Za-z_][\w\s,]*?)\s*(?:=|\n)', s, re.M):
        for n in re.split(r'\s*,\s*', m.group(1).strip()):
            indented_locals.add(n)
    for m in re.finditer(r'\bfunction\s*[\w.:]*\s*\(([^)]*)\)', s):
        for n in re.split(r'\s*,\s*', m.group(1).strip()):
            if re.fullmatch(r'[A-Za-z_]\w*', n): declared.add(n)
    for m in re.finditer(r'\bfor\s+([A-Za-z_][\w\s,]*?)\s*(?:\bin\b|=)', s):
        for n in re.split(r'\s*,\s*', m.group(1).strip()):
            if re.fullmatch(r'[A-Za-z_]\w*', n): declared.add(n)
    assigned = {m.group(1) for m in re.finditer(r'^\s*([A-Za-z_]\w*)\s*=[^=]', s, re.M)}
    assigned |= {m.group(1) for m in re.finditer(r'^\s*function\s+([A-Za-z_]\w*)', s, re.M)}
    first_decl = {}
    for ln, l in enumerate(lines, 1):
        m = re.match(r'^local\s+function\s+([A-Za-z_]\w*)', l)
        if m: first_decl.setdefault(m.group(1), ln); continue
        m = re.match(r'^local\s+([A-Za-z_][\w\s,]*?)\s*(?:=|$)', l)
        if m:
            for n in re.split(r'\s*,\s*', m.group(1).strip()):
                if re.fullmatch(r'[A-Za-z_]\w*', n): first_decl.setdefault(n, ln)
    undefined, early = {}, {}
    for ln, l in enumerate(lines, 1):
        for m in re.finditer(r'(?<![\w.:])([A-Za-z_]\w*)', l):
            n = m.group(1)
            if n in LUA_WORDS or n in GLOBALS: continue
            followed_by_eq = re.match(r'\s*=(?!=)', l[m.end():]) is not None
            if followed_by_eq: continue                       # a table key or an assignment
            if n not in declared and n not in assigned:
                undefined.setdefault(n, []).append(ln)
            elif n in first_decl and ln < first_decl[n] and n not in indented_locals:
                early.setdefault(n, []).append(ln)
    for n, ls in sorted(undefined.items()):
        fail(f'{rel(path)}: `{n}` is never defined (lines {ls[:4]})')
    for n, ls in sorted(early.items()):
        fail(f'{rel(path)}: `{n}` is used on line {ls[0]} before its local is declared on line {first_decl[n]}'
             ' (it would be a nil global when that line runs)')


# ---------------------------------------------------------------- requires
def check_requires(path, raw):
    for m in re.finditer(r"require\(\s*'([\w./]+)'\s*\)", raw):
        mod = m.group(1)
        if mod in WINDOWER_LIBS: continue
        if not os.path.exists(os.path.join(ROOT, mod.replace('.', '/') + '.lua')):
            fail(f"{rel(path)}: require('{mod}') but there is no {mod}.lua")


# ---------------------------------------------------------------- data tables
def read(name):
    p = os.path.join(ROOT, name)
    return open(p, encoding='utf-8').read() if os.path.exists(p) else ''


def check_data():
    gem = read('gem_data.lua')
    rows = re.findall(r'\[(\d+)\]\s*=\s*\{ki = (\d+), cost = (\d+), oi = (\d+)\}', gem)
    if len(rows) != 24: fail(f'gem_data.lua: expected 24 gems, found {len(rows)}')
    for slot, ki, cost, oi in rows:
        if int(oi) != int(slot) * 256 + 2: fail(f'gem_data.lua: slot {slot} option {oi} is not slot*256+2')
    if len({r[1] for r in rows}) != len(rows): fail('gem_data.lua: a key item id appears twice')
    if sorted(int(r[0]) for r in rows) != list(range(len(rows))): fail('gem_data.lua: slots are not 0..N-1')

    unm = read('unm_data.lua')
    nms = re.findall(r"^\s+nm\((\d+),\s+(\d+),\s+(['\"])(.+?)\3,.*?,\s*(\d+)\),$", unm, re.M)
    if len(nms) != 56: fail(f'unm_data.lua: expected 56 Unity NMs with objective ids, found {len(nms)}')
    if len({n[4] for n in nms}) != len(nms): fail('unm_data.lua: an objective id appears twice')

    foes = re.findall(r"\{id = (\d+), number = '(\w+)', zone = '(.+?)', at = '.+?'\}", read('foes_data.lua'))
    if any(not 3072 <= int(f[0]) <= 4095 for f in foes): fail('foes_data.lua: an objective id outside 3072 to 4095 (jobs/foes.lua reads only those flags)')
    if len(foes) != 15: fail(f'foes_data.lua: expected 15 Peculiar Foes, found {len(foes)}')
    for i, what in ((0, 'objective id'), (2, 'zone')):
        if len({f[i] for f in foes}) != len(foes): fail(f'foes_data.lua: a {what} appears twice')

    geas = read('geas_data.lua')
    pops = re.findall(r'\{ki = (\d+), name = ', geas)
    aby = re.findall(r"\{name = (?:'|\")(.*?)(?:'|\"), at = ", read('abyssea_data.lua'))
    if len(aby) != 103 or len(set(aby)) != 103: fail(f'abyssea_data.lua: expected 103 different monsters, found {len(set(aby))} in {len(aby)} rows')
    if len(pops) != 84 or len(set(pops)) != 84: fail(f'geas_data.lua: expected 84 different key items, found {len(set(pops))} in {len(pops)} rows')

    spend = set(re.findall(r"^    (\w+)\s*= \{cost = ", read('spending.lua'), re.M))
    switches = set(re.findall(r"toggle = '(\w+)'", read('npc_data.lua'))) | {'abyssea_pop', 'other_bags'}
    if not spend: fail('spending.lua: no entries')
    for t in sorted(spend - switches): fail(f"spending.lua: '{t}' is not a switch in npc_data.lua")
    free = {'moglophone', 'canteen', 'assault', 'limbus'}         # known to cost nothing
    for t in sorted(switches - spend - free):
        fail(f"npc_data.lua: switch '{t}' is neither in spending.lua nor known to be free (tools/preflight.py)")

    cat = read('curio_catalog.lua')
    items = re.findall(r'\[(\d+)\] = \{option = (\d+), slot = (\d+), price = (\d+)\}', cat)
    if not items: fail('curio_catalog.lua: no items')
    if any(int(i[1]) not in (1, 2, 3, 4) for i in items): fail('curio_catalog.lua: an option outside 1 to 4')
    if len({i[0] for i in items}) != len(items): fail('curio_catalog.lua: an item appears twice')

    npc = read('npc_data.lua')
    rows_src = read('mogstocker_rows.lua')
    ui_toggles = set(re.findall(r"toggle_row\('(\w+)'", rows_src)) | set(re.findall(r"list_rows\(rows, '(\w+)'", rows_src))
    ui_toggles |= {'curio', 'limbus'}                             # these have their own rows
    if "api.toggle_set('foes'" in rows_src: ui_toggles.add('foes')
    npc_toggles = set(re.findall(r"toggle = '(\w+)'", npc)) | set(re.findall(r"toggle = '(\w+)'", read('roe_data.lua'))) | {'foes', 'abyssea_pop', 'other_bags'}
    for t in sorted(npc_toggles - ui_toggles): warn(f"npc_data.lua: switch '{t}' has no row in the window")
    for t in sorted(ui_toggles - npc_toggles): warn(f"window: row '{t}' is not used by any job in npc_data.lua")
    kinds = set(re.findall(r"kind = '(\w+)'", npc))
    # the kinds are the `job_kinds.<name> = {` entries the files in jobs/ add
    jobs_dir = os.path.join(ROOT, 'jobs')
    handled = set()
    for f in sorted(os.listdir(jobs_dir)):
        if f.endswith('.lua'):
            handled |= set(re.findall(r'^\s*job_kinds\.(\w+)\s*=\s*\{', read(os.path.join('jobs', f)), re.M))
    if not handled:
        fail('jobs/*.lua: no `job_kinds.<name> = {` entries'); return
    for k in sorted(kinds - handled): fail(f"npc_data.lua: job kind '{k}' is not handled in jobs/*.lua")


# ---------------------------------------------------------------- window <-> addon
def check_window():
    main = read('mogstocker.lua')
    i = main.find('local ui_api = {')
    if i < 0:
        fail('mogstocker.lua: no ui_api table'); return
    j = main.find('\nfor _, backend in ipairs', i)
    provided = set(re.findall(r'\b(\w+)\s*=(?!=)', main[i:j]))
    for f in ('mogstocker_rows.lua', 'mogstocker_ui.lua', 'mogstocker_nui.lua'):
        for field in sorted(set(re.findall(r'\bapi\.(\w+)', read(f)))):
            if field not in provided: fail(f'{f}: reads api.{field} but mogstocker.lua does not provide it')


# ---------------------------------------------------------------- docs
def check_docs():
    readme = read('README.md')
    main = read('mogstocker.lua') + ''.join(read(os.path.join('commands', f))
                                            for f in sorted(os.listdir(os.path.join(ROOT, 'commands'))) if f.endswith('.lua'))
    skip = {'toggles'}                                            # an alias
    for cmd in sorted(set(re.findall(r"cmd == '(\w+)'", main)) - skip):
        if f'//ms {cmd}' not in readme and f'`{cmd}`' not in readme:
            warn(f'README.md: the command `{cmd}` is not documented')


# ---------------------------------------------------------------- git
def check_not_ignored(files):
    """A code file that .gitignore matches is silently left out of every commit (jobs/timers.lua once was, by
    a pattern meant for the saved timers.lua)."""
    git = shutil.which('git')
    if not git or not os.path.isdir(os.path.join(ROOT, '.git')):
        return
    r = subprocess.run([git, '-C', ROOT, 'check-ignore', '--'] + [rel(f) for f in files], capture_output=True, text=True)
    for line in r.stdout.splitlines():
        fail(f'{line}: ignored by .gitignore, so it would never be committed')


# ---------------------------------------------------------------- real syntax check, if a Lua is installed
def check_syntax(files):
    """Compile every file with a real Lua if one is on the PATH (LuaJIT is what Windower embeds)."""
    for exe, args in (('luajit', ['-bl']), ('luac', ['-p']), ('luac5.1', ['-p'])):
        path = shutil.which(exe)
        if not path:
            continue
        for f in files:
            cmd = [path] + args + [f]
            r = subprocess.run(cmd, capture_output=True, text=True)
            if r.returncode != 0:
                fail(f'{rel(f)}: {exe} says: {(r.stderr or r.stdout).strip().splitlines()[0]}')
        return exe
    warn('no Lua compiler found (luajit or luac): syntax is NOT machine-checked. Installing LuaJIT closes this gap')
    return None


def check_store():
    """Run tools/store_test.lua: the save/load helper is plain Lua, so LuaJIT can execute it here."""
    path = shutil.which('luajit')
    if not path:
        warn('LuaJIT not found: tools/store_test.lua (the save/load helper) was NOT run')
        return False
    with tempfile.TemporaryDirectory() as tmp:
        r = subprocess.run([path, os.path.join(ROOT, 'tools', 'store_test.lua'), ROOT, tmp],
                           capture_output=True, text=True)
    if r.returncode != 0:
        for line in (r.stdout + r.stderr).strip().splitlines() or ['(no output)']:
            fail(f'store_test.lua: {line}')
    return True


def check_ui():
    """Run tools/ui_test.lua: the plain window with a stand-in for Windower's text library and mouse."""
    path = shutil.which('luajit')
    if not path: return
    r = subprocess.run([path, os.path.join(ROOT, 'tools', 'ui_test.lua'), ROOT], capture_output=True, text=True)
    if r.returncode != 0:
        for line in (r.stdout + r.stderr).strip().splitlines() or ['(no output)']:
            fail(f'ui_test.lua: {line}')


def check_nui():
    """Run tools/nui_test.lua: the game-style window with a stand-in for the nui DLL and the mouse."""
    path = shutil.which('luajit')
    if not path: return
    r = subprocess.run([path, os.path.join(ROOT, 'tools', 'nui_test.lua'), ROOT], capture_output=True, text=True)
    if r.returncode != 0:
        for line in (r.stdout + r.stderr).strip().splitlines() or ['(no output)']:
            fail(f'nui_test.lua: {line}')


def check_sim(update):
    """Run the addon through tools/sim/ and compare the transcript with tools/sim/expected.txt."""
    path = shutil.which('luajit')
    if not path:
        warn('LuaJIT not found: the game stand-in (tools/sim/) was NOT run')
        return None
    expected_path = os.path.join(ROOT, 'tools', 'sim', 'expected.txt')
    with tempfile.TemporaryDirectory() as tmp:
        env = dict(os.environ, TZ='UTC')
        r = subprocess.run([path, os.path.join(ROOT, 'tools', 'sim', 'run.lua'), ROOT,
                            os.path.join(ROOT, 'mogstocker.lua'), tmp], capture_output=True, text=True, env=env)
    got = r.stdout
    if r.returncode != 0 or not got.startswith('===='):
        fail('tools/sim/run.lua did not run: ' + (r.stderr or got).strip().splitlines()[0] if (r.stderr or got).strip()
             else 'tools/sim/run.lua printed nothing')
        return None
    scenarios = got.count('\n==== ') + 1
    if 'LUA ERROR' in got:
        for line in got.splitlines():
            if 'LUA ERROR' in line and 'simulated failure' not in line: fail('sim: ' + line.strip())
    if update:
        open(expected_path, 'w', encoding='utf-8').write(got)
        print(f'tools/sim/expected.txt updated ({scenarios} scenarios)')
        return scenarios
    want = open(expected_path, encoding='utf-8').read() if os.path.exists(expected_path) else ''
    if got != want:
        import difflib
        diff = [l for l in difflib.unified_diff(want.splitlines(), got.splitlines(), 'expected', 'now', n=0, lineterm='')
                if not l.startswith(('---', '+++'))]
        fail(f'sim: the addon behaves differently from tools/sim/expected.txt ({len(diff)} diff lines). If the '
             'change is deliberate, check it and run `python tools/preflight.py --update-sim`')
        for l in diff[:25]: fail('sim:   ' + l)
    return scenarios


def check_replay(update):
    """Roadmap stage 5: tools/replay.py checks the data tables against the player's recordings (recordings/, kept
    local). Every FAIL fails here; so does any verdict that differs from tools/replay_expected.txt, because a check
    with no key item proof can only turn from PASS into NOTE when a table is broken."""
    logs = glob.glob(os.path.join(ROOT, 'recordings', '*.log'))
    if not logs or not shutil.which('luajit'):
        return None
    r = subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'replay.py'), '--verdicts'],
                       capture_output=True, text=True)
    got = r.stdout
    if not got.strip() or (r.returncode not in (0, 1)):
        fail('tools/replay.py did not run: ' + (r.stderr.strip().splitlines() or ['no output'])[-1]); return None
    for line in got.splitlines():
        if line.startswith('FAIL'):
            fail('replay: ' + line)
    expected_path = os.path.join(ROOT, 'tools', 'replay_expected.txt')
    if update:
        open(expected_path, 'w').write(got)
    elif not os.path.exists(expected_path):
        fail('tools/replay_expected.txt is missing: check `python tools/replay.py`, then run the preflight with '
             '--update-replay')
    else:
        want = open(expected_path).read()
        if want != got:
            diff = list(difflib.unified_diff(want.splitlines(), got.splitlines(), lineterm='', n=0))
            diff = [l for l in diff if l[:1] in '+-' and l[:3] not in ('+++', '---')]
            fail(f'replay: {len(diff)} verdict line(s) differ from tools/replay_expected.txt. If the recordings or the '
                 'tables changed on purpose, check `python tools/replay.py` and run with --update-replay')
            for l in diff[:20]: fail('replay:   ' + l)
    return len(logs), sum(1 for l in got.splitlines() if l.startswith('PASS')), len(got.splitlines())


def module_view(s):
    """A module file shaped `return function(ms) ... end` (commands/*.lua) is checked as if its body were the top
    level: the limits and names below count the locals it takes from `ms` as its own. Line numbers stay the same."""
    lines = s.split('\n')
    code = [i for i, l in enumerate(lines) if l.strip()]
    if not code or lines[code[0]].strip() != 'return function(ms)' or lines[code[-1]].strip() != 'end':
        return s
    lines[code[0]], lines[code[-1]] = 'local ms', ''
    for i in range(code[0] + 1, code[-1]):
        if lines[i].startswith('    '): lines[i] = lines[i][4:]
    return '\n'.join(lines)


# ---------------------------------------------------------------- run
def main():
    files = lua_files()
    totals = {}
    for path in files:
        raw = open(path, encoding='utf-8').read()
        s = strip(raw)
        check_structure(path, s)
        view = module_view(s)
        n_locals, worst = check_limits(path, view)
        totals[rel(path)] = (n_locals, worst)
        check_names(path, view)
        check_requires(path, raw)
    check_data()
    check_window()
    check_docs()
    check_not_ignored(files)
    compiler = check_syntax(files)
    store_ran = check_store()
    check_ui()
    check_nui()
    sim_ran = check_sim('--update-sim' in sys.argv)
    replay_ran = check_replay('--update-replay' in sys.argv)

    print('Mog Stocker preflight')
    print('=====================')
    print(f'{len(files)} Lua files checked' + (f', compiled with {compiler}' if compiler else ''))
    if store_ran: print('save/load helper executed by tools/store_test.lua')
    if sim_ran: print(f'addon run through {sim_ran} scripted NPC visits (tools/sim/), compared with expected.txt')
    if replay_ran:
        print(f'data tables checked against {replay_ran[0]} recording(s): {replay_ran[1]} of {replay_ran[2]} checks pass, '
              'verdicts compared with tools/replay_expected.txt')
    else:
        print('data tables NOT checked against recordings (no recordings/*.log here; the folder is kept local)')
    for name, (n_locals, worst) in totals.items():
        print(f'  {name:26s} top-level locals {n_locals:3d}/{LOCAL_LIMIT}   largest function uses ~{worst:2d}/{UPVALUE_LIMIT} outer variables')
    for w in warnings: print('WARN ', w)
    for f in failures: print('FAIL ', f)
    print('-' * 21)
    print(f'{len(failures)} failure(s), {len(warnings)} warning(s)')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
