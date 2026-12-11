#!/usr/bin/env python3
"""Roadmap stage 5: check the data tables against the player's own packet recordings.

    python tools/replay.py [--res <Windower4/res>] [--quiet]

Reads every recordings/*.log (Mog Stocker or old `restock` record.log files, kept local and never committed) and
checks that what the game actually did matches the addon's tables:

  steps    each NPC job's recorded menu steps (npc_data.lua) appear in a recorded visit to that NPC's zone
  gems     each recorded phantom gem purchase: option = slot * 256 + 2 is in gem_data.lua, the merit points dropped
           by that gem's cost, and the key item that arrived is that gem's
  delve    each recorded Delve trade: menu 6003 shows the rock and the planchette, as delve_data.lua's anchors say,
           and the client answered with the planchette id
  orbs     each recorded Shami orb purchase: the stored balance of that orb's currency dropped by its cost
  curio    every item in a recorded Curio shop list has the slot, price and menu category curio_catalog.lua gives it

Packets are decoded from their raw bytes. The offsets used are checked against the field values Windower's own
packets library printed on the same line, for every packet where it printed them: a mismatch is a failure, so a
wrong offset cannot slip through. A packet logged twice (same bytes, same sequence number) counts once.

Each result is PASS, FAIL, or NOTE (nothing in the recordings to check it against, or a recording that could not
settle it). Exit status 1 if anything FAILs. Nothing here comes from the stand-in (tools/sim): only recordings.
"""
import argparse
import glob
import json
import os
import re
import shutil
import struct
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_RES = os.path.expanduser(
    '~/.var/app/net.windower.Lumoria/data/prefixes/prefix-1/pfx/drive_c/Windower4/res')
HEADER = re.compile(r'^(\d\d:\d\d:\d\d) (incoming|outgoing) 0x([0-9A-F]{3}) zone=(.*)$')
ZONES = []          # zone names, longest first (from Windower's zones.lua and the tables), set in main()


def zone_of(rest):
    """The zone name at the start of the text after `zone=`. Names have spaces, and the fields follow with a
    space too, so match known names, longest first."""
    for name in ZONES:
        if rest == name or rest.startswith(name + ' '):
            return name
    return rest.split(' ')[0]
HEX = re.compile(r'^[ \t]{4}([0-9A-Fa-f]+)\s*$')


def u16(b, o): return struct.unpack_from('<H', b, o)[0]
def u32(b, o): return struct.unpack_from('<I', b, o)[0]


class Packet:
    def __init__(self, file, time, direction, pid, zone, data, text):
        self.file, self.time, self.dir, self.id, self.zone, self.data, self.text = \
            file, time, direction, pid, zone, data, text

    def field(self, name):
        """A value Windower's packets library printed for this packet, if it is readable on the header line."""
        m = re.search(r'(?:^| )' + re.escape(name) + r'=(\d+)(?= |$)', self.text)
        return int(m.group(1)) if m else None


# ---------------------------------------------------------------- reading
def read_log(path):
    raw = open(path, 'rb').read().decode('latin-1').replace('\r\n', '\n')
    lines = raw.split('\n')
    out, last = [], {}
    for i, line in enumerate(lines):
        m = HEADER.match(line)
        if not m:
            continue
        data = None
        for nxt in lines[i + 1:i + 8]:          # `_raw=` holds binary bytes and can break the header line
            h = HEX.match(nxt)
            if h:
                data = bytes.fromhex(h.group(1)); break
            if HEADER.match(nxt):
                break
        if data is None:
            continue
        p = Packet(os.path.basename(path), m.group(1), m.group(2), int(m.group(3), 16), zone_of(m.group(4)), data, line)
        key = (p.dir, p.id)
        if last.get(key) == data:               # the same packet logged again (same sequence number): once
            continue
        last[key] = data
        out.append(p)
    return out


# ---------------------------------------------------------------- decoding (offsets checked in check_decoder)
def menu_034(p):
    return {'npc': u32(p.data, 4), 'params': [u32(p.data, 8 + 4 * k) for k in range(8)],
            'index': u16(p.data, 40), 'zone': u16(p.data, 42), 'menu': u16(p.data, 44)}


def choice_05b(p):
    return {'target': u32(p.data, 4), 'option': u16(p.data, 8), 'unk1': u16(p.data, 10),
            'index': u16(p.data, 12), 'auto': p.data[14] != 0, 'zone': u16(p.data, 16), 'menu': u16(p.data, 18)}


def target_01a(p):
    return u32(p.data, 4)


def shop_03c(p):
    items = []
    for k in range((len(p.data) - 8) // 12):
        o = 8 + 12 * k
        item = u16(p.data, o + 4)
        if item == 0:
            break
        items.append({'n': k + 1, 'price': u32(p.data, o), 'item': item, 'slot': u16(p.data, o + 6)})
    return items


def ki_table(p):
    return p.data[0x84] if len(p.data) > 0x84 else None


def ki_bits(p):
    t = ki_table(p)
    return {t * 512 + (i - 4) * 8 + b for i in range(4, 0x44) for b in range(8) if p.data[i] >> b & 1}


# ---------------------------------------------------------------- results
class Results:
    def __init__(self):
        self.rows = []

    def add(self, area, status, what, detail=''):
        self.rows.append((area, status, what, detail))

    def count(self, status): return sum(1 for r in self.rows if r[1] == status)


def check_decoder(packets, res):
    """The byte offsets above against the values Windower's packets library printed, wherever it printed them."""
    pairs = {0x034: [('NPC', lambda p: menu_034(p)['npc']), ('Menu ID', lambda p: menu_034(p)['menu']),
                     ('Zone', lambda p: menu_034(p)['zone'])],
             0x05B: [('Option Index', lambda p: choice_05b(p)['option']), ('Menu ID', lambda p: choice_05b(p)['menu']),
                     ('Target', lambda p: choice_05b(p)['target']), ('_unknown1', lambda p: choice_05b(p)['unk1'])],
             0x01A: [('Target', target_01a)],
             0x036: [('Target', target_01a)]}         # the trade's target is at the same offset (checked here)
    checked = bad = 0
    for p in packets:
        for name, get in pairs.get(p.id, []):
            want = p.field(name)
            if want is None:
                continue
            checked += 1
            if get(p) != want:
                bad += 1
                res.add('decoder', 'FAIL', f'0x{p.id:03X} {name}', f'{p.file} {p.time}: bytes say {get(p)}, Windower printed {want}')
        if p.id == 0x03C:
            for it in shop_03c(p):
                for name, key in (('Item', 'item'), ('Price', 'price'), ('Shop Slot', 'slot')):
                    want = p.field(f'{name} {it["n"]}')
                    if want is None:
                        continue
                    checked += 1
                    if it[key] != want:
                        bad += 1
                        res.add('decoder', 'FAIL', f'0x03C {name} {it["n"]}', f'{p.file} {p.time}: bytes say {it[key]}, Windower printed {want}')
    if not bad:
        res.add('decoder', 'PASS', 'byte offsets', f'{checked} values agree with what Windower printed')


# ---------------------------------------------------------------- visits
def visits(packets):
    """An NPC menu (0x034) with the choices sent to it, any shop lists that followed, and the key items gained."""
    out, cur = [], None
    ki_now = {}                     # table -> set of key items held, from the latest 0x055 in this file
    file = None
    traded_to = None                # the NPC the last outgoing trade (0x036) went to, until the next menu or poke
    for p in packets:
        if p.file != file:
            file, cur, ki_now, traded_to = p.file, None, {}, None
        if p.id == 0x055 and p.dir == 'incoming':
            t, now = ki_table(p), ki_bits(p)
            if t is not None:
                if cur is not None and t in cur['ki_before'] and 'ki_after_seen' not in cur:
                    cur['gained'] |= now - cur['ki_before'][t]
                    cur['ki_after_seen'] = True
                ki_now[t] = now
            continue
        if p.id == 0x034 and p.dir == 'incoming':
            m = menu_034(p)
            cur = dict(m, file=p.file, time=p.time, where=p.zone, choices=[], shops=[], gained=set(),
                       ki_before={t: set(s) for t, s in ki_now.items()}, trade=(traded_to == m['npc']))
            traded_to = None
            out.append(cur)
        elif p.id == 0x05B and p.dir == 'outgoing' and cur is not None:
            c = choice_05b(p)
            if c['target'] == cur['npc'] and c['menu'] == cur['menu']:
                cur['choices'].append((c['option'], c['unk1'], c['auto']))
        elif p.id == 0x03C and p.dir == 'incoming' and cur is not None:
            cur['shops'].append((cur['choices'][-1][0] if cur['choices'] else None, shop_03c(p)))
        elif p.id in (0x01A, 0x036) and p.dir == 'outgoing':
            cur = None
            traded_to = target_01a(p) if p.id == 0x036 else None     # same offset for both (check_decoder)
    # the same visit in two overlapping logs (record_1.log is part of a later log): keep one, the one that saw
    # key items arrive if either did
    best = {}
    for v in out:
        sig = (v['time'], v['npc'], v['menu'], tuple(v['params']), tuple(v['choices']))
        if sig not in best or (v['gained'] and not best[sig]['gained']):
            best[sig] = v
    return sorted(best.values(), key=lambda v: (v['file'], v['time']))


def show(choices):
    return '[' + ', '.join(f'{o}{"a" if a else ""}' + (f'/{u}' if u else '') for o, u, a in choices) + ']'


# ---------------------------------------------------------------- checks
def job_ki_ids(j, name_ids):
    names = [j['name']] if j.get('kind') == 'ki' else (j.get('names') or []) if j.get('kind') == 'ki_set' else []
    return set().union(*[name_ids.get(n.lower(), set()) for n in names]) if names else set()


def check_steps(tables, vs, res, name_ids):
    """Judge each job on its evidence: the recorded visits in which its key item arrived, or, for a deposit, the
    menu that answered a trade. PASS if one of them made exactly these choices (or these are its non-automated
    ones); FAIL if none did. With no evidence, any visit here that made these choices is a PASS, and otherwise a
    NOTE: a menu closed or a cooldown proves nothing."""
    for e in tables['npcs']:
        for j in e.get('jobs', []):
            steps = j.get('steps')
            if not steps or any(not isinstance(s.get('option'), int) for s in steps):
                continue
            want = [(s['option'], s.get('unk1', 0) or 0, bool(s.get('auto'))) for s in steps]
            label = f'{e["name"]}: {j.get("label") or j.get("name") or j["kind"]}'
            near = [v for v in vs if v['where'] in e['zones'] and (not j.get('menu_id') or v['menu'] == j['menu_id'])]
            if not near:
                res.add('steps', 'NOTE', label, f'no recorded visit in {" / ".join(e["zones"])}'
                        + (f' with menu {j["menu_id"]}' if j.get('menu_id') else ''))
                continue

            def matches(v):
                if v['choices'] == want:
                    return 'exact'
                if not any(w[2] for w in want) and [c for c in v['choices'] if not c[2]] == want:
                    return 'its non-automated choices'
                return None

            ids = job_ki_ids(j, name_ids)
            # another job at this NPC giving the same key item (the two Nyzul Isle modes): a visit that made that
            # job's choices is its evidence, not this one's
            siblings = [[(s['option'], s.get('unk1', 0) or 0, bool(s.get('auto'))) for s in o['steps']]
                        for o in e.get('jobs', []) if o is not j and o.get('steps')
                        and job_ki_ids(o, name_ids) & ids]
            evidence = [v for v in near if v['gained'] & ids and v['choices'] not in siblings]
            why = 'the key item arrived'
            if j.get('kind') == 'seal_deposit':
                evidence, why = [v for v in near if v['trade']], 'it answered the trade'
            pool = evidence or near
            hit = next((v for v in pool if matches(v)), None)
            if hit:
                how = matches(hit)
                res.add('steps', 'PASS', label, f'{show(want)} = {"" if how == "exact" else how + " of "}{hit["file"]} '
                        f'{hit["time"]} (menu {hit["menu"]}{", " + why if evidence else ""})')
            elif evidence:
                v = evidence[0]
                res.add('steps', 'FAIL', label, f'table says {show(want)}, but the visit in which {why} '
                        f'({v["file"]} {v["time"]}, menu {v["menu"]}) chose {show(v["choices"])}')
            else:
                seen = sorted({show(v['choices']) for v in near if v['choices']})[:4]
                res.add('steps', 'NOTE', label, f'{show(want)} not among the recorded visits here: '
                        f'{", ".join(seen) or "no choices"} (none brought the key item)')


def check_gems(tables, vs, res, ki_names):
    gems = {int(k): g for k, g in tables['gems']['gems'].items()}
    by_oi = {g['oi']: (slot, g) for slot, g in gems.items()}
    zones = {z for e in tables['npcs'] if any(j.get('kind') == 'gems' for j in e.get('jobs', [])) for z in e['zones']}
    bought = {}
    gem_visits = [v for v in vs if v['where'] in zones]
    for i, v in enumerate(gem_visits):
        for opt, _, auto in v['choices']:
            if auto or opt < 258 or (opt - 2) % 256:
                continue
            what = f'option {opt} ({v["file"]} {v["time"]})'
            if opt not in by_oi:
                res.add('gems', 'FAIL', what, f'no gem in gem_data.lua has oi = {opt}'); continue
            slot, g = by_oi[opt]
            bought[slot] = True
            notes = [f'slot {slot}, key item {g["ki"]} {ki_names.get(g["ki"], "")}'.rstrip()]
            status = 'PASS'
            nxt = next((w for w in gem_visits[i + 1:] if w['npc'] == v['npc'] and w['file'] == v['file']), None)
            if nxt is not None:
                drop = v['params'][2] - nxt['params'][2]
                if drop == g['cost']:
                    notes.append(f'merit points {v["params"][2]} -> {nxt["params"][2]} = cost {g["cost"]}')
                elif drop == 0:
                    notes.append('merit points unchanged (not bought?)'); status = 'NOTE'
                else:
                    notes.append(f'merit points dropped {drop}, table cost {g["cost"]}'); status = 'FAIL'
            if v['gained']:
                if g['ki'] in v['gained']:
                    notes.append('that key item arrived')
                else:
                    notes.append(f'key items that arrived: {sorted(v["gained"])}'); status = 'FAIL'
            res.add('gems', status, what, '; '.join(notes))
    for name, slot in sorted(tables['gems'].get('anchors', {}).items()):
        g = gems.get(int(slot))
        resname = ki_names.get(g['ki']) if g else None
        if g and resname is not None and resname.lower() != name.lower():
            res.add('gems', 'FAIL', f'anchor {name}', f'slot {slot} holds key item {g["ki"]}, which Windower calls "{resname}"')
        elif not bought.get(int(slot)):
            res.add('gems', 'NOTE', f'anchor {name}', f'slot {slot}: no recorded purchase')


def check_delve(tables, vs, res):
    anchors = {int(k): v for k, v in tables['delve']['anchors'].items()}
    seen = set()
    for v in vs:
        if v['menu'] != 6003:
            continue
        rock, ki = v['params'][0], v['params'][1]
        what = f'rock {rock} ({v["file"]} {v["time"]})'
        problems = []
        if rock in anchors and anchors[rock] != ki:
            problems.append(f'delve_data.lua says {anchors[rock]}, the menu says {ki}')
        answers = [o for o, _, a in v['choices'] if not a]
        if answers and answers[0] != ki:
            problems.append(f'the client answered {answers[0]}, not the planchette id {ki}')
        if problems:
            res.add('delve', 'FAIL', what, '; '.join(problems))
        else:
            seen.add(rock)
            res.add('delve', 'PASS' if rock in anchors else 'NOTE', what,
                    f'planchette {ki}' + ('' if rock in anchors else ' (not one of the anchors)')
                    + (f', answered {answers[0]}' if answers else ''))
    for rock in sorted(set(anchors) - seen):
        res.add('delve', 'NOTE', f'anchor rock {rock}', 'no recorded trade')


def check_orbs(tables, vs, res):
    menu = tables['orbs']['menu_id']
    by_opt = {o['option']: o for o in tables['orbs']['orbs']}
    shami = [v for v in vs if v['menu'] == menu]

    def bal(v):
        p = v['params']
        return [p[0] & 0xFFFF, p[0] >> 16, p[1] & 0xFFFF, p[1] >> 16, p[2] & 0xFFFF]

    for i, v in enumerate(shami):
        for opt, _, auto in v['choices']:
            if auto or opt == 0:
                continue
            what = f'option {opt} ({v["file"]} {v["time"]})'
            o = by_opt.get(opt)
            if not o:
                res.add('orbs', 'FAIL', what, 'no orb in orb_data.lua has this option'); continue
            nxt = next((w for w in shami[i + 1:] if w['file'] == v['file'] and w['npc'] == v['npc']), None)
            if nxt is None:
                res.add('orbs', 'NOTE', what, f'{o["name"]}: no later menu to read the balance from'); continue
            a, b = bal(v), bal(nxt)
            drop = [x - y for x, y in zip(a, b)]
            want = [0] * 5
            want[o['store'] - 1] = o['cost']
            if drop == want:
                res.add('orbs', 'PASS', what, f'{o["name"]}: store {o["store"]} {a[o["store"] - 1]} -> {b[o["store"] - 1]} = cost {o["cost"]}')
            elif not any(drop):
                res.add('orbs', 'NOTE', what, f'{o["name"]}: balances unchanged, so nothing was bought (an orb already held?)')
            else:
                res.add('orbs', 'FAIL', what, f'{o["name"]}: balances changed by {drop}, table says {want}')


def check_curio(tables, vs, res):
    cat = {int(k): c for k, c in tables['curio'].items()}
    per_opt, good = {}, {}
    for v in vs:
        for opt, items in v['shops']:
            for it in items:
                c = cat.get(it['item'])
                key = opt
                ok, bad = per_opt.setdefault(key, [0, []])
                if c is None:
                    bad.append(f'item {it["item"]} not in the catalog')
                    continue
                diffs = []
                if c['slot'] != it['slot'] % 256: diffs.append(f'slot {it["slot"] % 256} vs {c["slot"]}')
                if c['price'] != it['price']: diffs.append(f'price {it["price"]} vs {c["price"]}')
                if opt is not None and c['option'] != opt: diffs.append(f'category {opt} vs {c["option"]}')
                if diffs:
                    bad.append(f'item {it["item"]}: ' + ', '.join(diffs))
                else:
                    good.setdefault(key, set()).add(it['item'])
    if not per_opt:
        res.add('curio', 'NOTE', 'shop lists', 'no recorded shop list'); return
    for opt in sorted(per_opt, key=lambda x: (x is None, x)):
        ok, bad = per_opt[opt]
        name = f'category {opt}' if opt is not None else 'list with no category choice'
        if bad:
            res.add('curio', 'FAIL', name, f'{len(bad)} item(s) differ: ' + '; '.join(sorted(set(bad))[:5]))
        else:
            total = sum(1 for c in cat.values() if c['option'] == opt)
            res.add('curio', 'PASS', name, f'{len(good.get(opt, ()))} of the catalog\'s {total} items recorded; all match '
                    'slot, price and category')


def names_to_ids(ki_names):
    out = {}
    for kid, n in ki_names.items():
        out.setdefault(n.lower(), set()).add(kid)
    return out


def check_kis(tables, vs, res, ki_names):
    """Each key item job: did a matching recorded visit bring that key item? (needs a key item update in the log)"""
    name_ids = names_to_ids(ki_names)
    for e in tables['npcs']:
        for j in e.get('jobs', []):
            if j.get('kind') not in ('ki', 'ki_set') or not j.get('steps'):
                continue
            ids = job_ki_ids(j, name_ids)
            want = [(s['option'], s.get('unk1', 0) or 0, bool(s.get('auto'))) for s in j['steps']
                    if isinstance(s.get('option'), int)]
            match = [v for v in vs if v['where'] in e['zones'] and
                     (v['choices'] == want or [c for c in v['choices'] if not c[2]] == want)]
            label = f'{e["name"]}: {j.get("label") or j.get("name")}'
            got = [v for v in match if v['gained'] & ids]
            if got:
                kis = sorted(got[0]['gained'] & ids)
                res.add('key items', 'PASS', label, f'{", ".join(ki_names.get(k, str(k)) + f" ({k})" for k in kis)} '
                        f'arrived in {got[0]["file"]} {got[0]["time"]}')
            elif match:
                res.add('key items', 'NOTE', label, 'no key item update both before and after the recorded visit'
                        if not any(v['gained'] for v in match) else f'other key items arrived: {sorted(match[0]["gained"])}')


# ---------------------------------------------------------------- run
def load_tables():
    lj = shutil.which('luajit')
    if not lj:
        sys.exit('replay.py needs luajit to read the data tables')
    r = subprocess.run([lj, os.path.join(ROOT, 'tools', 'replay_tables.lua'), ROOT], capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit('tools/replay_tables.lua failed: ' + r.stderr.strip())
    return json.loads(r.stdout)


def load_zone_names(res_dir, tables):
    names = {z for e in tables['npcs'] for z in e.get('zones', [])}
    path = os.path.join(res_dir, 'zones.lua')
    if os.path.exists(path):
        text = open(path, encoding='utf-8', errors='replace').read()
        names |= set(re.findall(r'\{id=\d+,en="((?:[^"\\]|\\.)*)"', text))
    return sorted(names, key=len, reverse=True)


def load_ki_names(res_dir):
    path = os.path.join(res_dir, 'key_items.lua')
    if not os.path.exists(path):
        return {}
    text = open(path, encoding='utf-8', errors='replace').read()
    return {int(m.group(1)): m.group(2) for m in re.finditer(r'\[(\d+)\]\s*=\s*\{id=\d+,en="((?:[^"\\]|\\.)*)"', text)}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('--res', default=DEFAULT_RES, help="Windower4/res folder (key item names; optional)")
    ap.add_argument('--quiet', action='store_true', help='print only FAILs and the summary')
    ap.add_argument('--verdicts', action='store_true',
                    help='print one "STATUS | area | what" line per check, sorted (what the preflight compares with '
                         'tools/replay_expected.txt)')
    args = ap.parse_args()

    logs = sorted(glob.glob(os.path.join(ROOT, 'recordings', '*.log')))
    if not logs:
        print('No recordings/*.log: nothing to check (the folder is kept local; see DEVELOPING.md).')
        return 0
    tables = load_tables()
    ki_names = load_ki_names(args.res)
    ZONES[:] = load_zone_names(args.res, tables)
    packets = [p for path in logs for p in read_log(path)]
    vs = visits(packets)
    res = Results()
    check_decoder(packets, res)
    check_steps(tables, vs, res, names_to_ids(ki_names))
    check_kis(tables, vs, res, ki_names)
    check_gems(tables, vs, res, ki_names)
    check_delve(tables, vs, res)
    check_orbs(tables, vs, res)
    check_curio(tables, vs, res)

    if args.verdicts:
        for area, status, what, _ in sorted(res.rows, key=lambda r: (r[0], r[2])):
            print(f'{status} | {area} | {what}')
        return 1 if res.count('FAIL') else 0
    width = max(len(r[2]) for r in res.rows)
    for area, status, what, detail in res.rows:
        if args.quiet and status != 'FAIL':
            continue
        print(f'{status:4}  {area:9}  {what:{width}}  {detail}')
    print(f'replay: {len(logs)} recording(s), {len(packets)} packets, {len(vs)} NPC menus; '
          f'{res.count("PASS")} pass, {res.count("FAIL")} fail, {res.count("NOTE")} note(s)'
          + ('' if ki_names else ' (no Windower res folder: key item names not checked)'))
    return 1 if res.count('FAIL') else 0


if __name__ == '__main__':
    sys.exit(main())
