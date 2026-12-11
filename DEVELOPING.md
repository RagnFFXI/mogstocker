# Developing Mog Stocker

Notes for whoever changes the code next (including future me). The addon is now large enough that a small
change can break something far away, so this page says where things live, which limits bite, and what to
run before and after a change.

## 1. The map

| File | What it is | Change it when |
|---|---|---|
| `mogstocker.lua` | The addon: settings, saved lists, the scan loop, packet handling, jobs, commands | Behaviour changes |
| `npc_data.lua` | Every NPC: name, zone, jobs, recorded menu steps, switch names | A new NPC, or a new recording |
| `gem_data.lua`, `orb_data.lua`, `delve_data.lua`, `unm_data.lua`, `curio_catalog.lua` | Game tables, each with the recording or source it came from | The game data was learned or corrected |
| `mogstocker_store.lua` | Reads and writes the saved lists (`stock.lua`, `timers.lua`, ...). Pure Lua, tested outside the game by `tools/store_test.lua` | How saved files are read or written |
| `mogstocker_rows.lua` | What the window shows (rows), independent of drawing | A new window row |
| `mogstocker_ui.lua` | Window drawn with Windower `texts` (the fallback) | Drawing, mouse, drag, resize |
| `mogstocker_nui.lua` + `plugin/` | Window drawn with the nui library (needs a built DLL) | Same, for the game-style look |
| `tools/preflight.py` | Static checks, run before every change is used; with LuaJIT it also compiles every file and runs `tools/store_test.lua` | A new kind of mistake needs catching |
| `README.md` | The user guide, also published as a page | Any visible change |

## 2. How one pass through the code goes

```
 prerender (every frame)
   └─ once a second: tick()
        └─ for each NPC entry in this zone
             ├─ find_npc()  → in range?  → "approach" (re-check everything if we have just come back)
             └─ for each job from expand_jobs(entry)       (dynamic lists become one job per item)
                  ├─ switch on? retry wait over? job_needed()?
                  └─ begin() ─ poke or trade ─────────────┐
 incoming 0x034 (the NPC's menu) ◄────────────────────────┘
   └─ hijack: close surprise menus, read merits / balances, then run_steps()
        └─ send the recorded menu choices, wait, verify the result (timers, orbs, deposits)
```

## 3. Hard limits and rules (each one has already cost us a bug)

| Rule | Why |
|---|---|
| A function may refer to at most **60 outer variables** | The single command handler passed it and the addon would not load. Commands are in small groups for this reason |
| A chunk may have at most **200 locals** | The main file is at ~137. Past ~150, split a module |
| A `local function` must be **defined above the first function that calls it** | Otherwise the name is a nil global and the line fails only when it runs (this happened with `orb_jobs`). For genuine cycles use a forward declaration: `local f` above, `f = function() ... end` below |
| Never write to a global by accident | Use `local`; the preflight flags names that are never defined |
| The window is optional | It loads inside `pcall`; a window bug must not stop the automation |
| Only replay what was **recorded** | Menu steps and options come from `record.log` or a supplied table, never from a guess. Automated (`auto`) packets can carry real actions |
| Saved lists live in plain Lua files | Settings XML cannot hold names with spaces or apostrophes |
| Keep the README in step | A command or switch with no documentation is flagged by the preflight |

## 4. Before and after a change

1. `python tools/preflight.py` must report **0 failures**. It checks structure, the two limits above, names used
   before they are declared or never defined, `require`s, the data tables, the window's data hand-off, and README coverage.
2. Load the addon. If Windower reports a syntax error, send the whole line: it gives the file and line.
3. In game: `//ms selftest` (every name, id and zone in the tables exists in the game's own data), then `//ms ui`
   and click each tab, then `//ms status`.
4. New NPC or recording? Do the transaction once with `//ms record`, compare the log with the steps in `npc_data.lua`.

With a Lua compiler installed (LuaJIT is what Windower embeds) the preflight also compiles every file, which
catches syntax errors that the other checks cannot. `CLAUDE.md` holds the same rules in the short form Claude Code reads.

What none of this can do: run the addon. The preflight finds the mistakes that have actually happened; the self-test and a
quick click-through find the rest. Do the click-through after every change that touches the window.

## 5. Adding things

| To add | Touch these places |
|---|---|
| An NPC that only needs recorded menu choices | `npc_data.lua` (entry, job with `steps`, `toggle`) → `mogstocker_rows.lua` (a `toggle_row`) → README table |
| A new kind of job | `job_needed`, `begin`, the end of `run_steps`, `expand_jobs` if its list is chosen by the player, `unrecorded_jobs`, a window row, README (roadmap stage 3 shrinks this list) |
| A command | A branch in one of the groups in `command_groups` → README command table |
| A saved list | Three lines next to the others in `mogstocker.lua` (`_path`, `store.load`, `save_` calling `store.save`) → window row → command |
| A game table | A `*_data.lua` file with a header saying where the numbers came from → a check in `preflight.py` |

## 6. Roadmap: what would make the code simpler

| Stage | What | Gain | Risk (no Lua to run here) |
|---|---|---|---|
| 1 (done) | Preflight tool, in-game self-test, this page, command groups | Catches the mistakes that have happened | None |
| 2 (done, tested in game) | `mogstocker_store.lua` replaces nine near-identical load/save blocks | About 120 fewer lines in the main file, one place to fix, and the only code executed outside the game | Low: same file format (keys inside a line are now sorted; the data read back is identical) |
| 3 | A table of job kinds (`needed`, `begin`, `after`) instead of `if kind == ...` chains | A new job kind becomes one entry, not five edits | Medium: touches the core loop |
| 4 | Split `mogstocker.lua` into modules (`core`, `scan`, `packets`, `commands/`, `jobs/`) sharing one context table | Small files, no limit worries | Medium-high: many cross-references; needs an in-game smoke test per step |
| 5 | A replay check: read `record.log` files and assert the data tables reproduce each recorded transaction | The data is checked against the recordings it came from | Low: Python only |

Do them in order, one at a time, with the preflight green and an in-game smoke test between stages.
