# Developing Mog Stocker

Notes for whoever changes the code next (including future me). The addon is now large enough that a small
change can break something far away, so this page says where things live, which limits bite, and what to
run before and after a change.

## 1. The map

| File | What it is | Change it when |
|---|---|---|
| `mogstocker.lua` | The addon: settings, saved lists, helpers, the list kinds' job lists (gems, Delve, orbs), `job_kinds` (empty, with the list of fields); loads `jobs/`, the Unity NM file and the events file, builds `ms` for the command files and `ui_api` for the window | Behaviour changes |
| `mogstocker_events.lua` | The game events: the once-a-second tick that drives every job, incoming packets (the NPC's menu and shop list during a visit, Records of Eminence, key item updates), outgoing ones (`//ms unm learn`), and record mode (`record.log`). Loaded last, since it calls everything else | How the addon reacts to a packet |
| `jobs/*.lua` | The job code, same `return function(ms) ... end` shape, loaded in this order: `visit` (packets to an NPC, replaying steps, the once-a-second check, `begin`), `timers` (Moglophone/canteen timers and reminders), `shop` (Curio flow and the `shop` kind), `shami` (seals, orbs, `seal_deposit` and `orb` kinds), `greyson` (`voucher_store`, `voucher_buy`, `spent_orb` and `voucher_orb` kinds; what was recorded is at its top; owns `vouchers.lua`; scenarios `greyson*`), `key_items` (`ki`, `ki_set`, `trade` and the list kinds), `limbus` (the weekly click); then, after the Unity NM file because it uses its `set_objective`, `roe` (Records of Eminence objectives from `roe_data.lua` kept set while their reward is not held: the Ambuscade primers) and `foes` (Peculiar Foes from `foes_data.lua`: set on entering a zone, cleared after leaving; owns `foes_active.lua`, `foes_done.lua` and `foes.log`; scenarios `peculiar_foes`, `foes_done_list`), and `geas` (Geas Fete picks, what is held or missing, the trades and the Radialens: `geas_pop` and `radialens` kinds, from `geas_data.lua`; owns `geas.lua`; scenarios `geas_*`), and `bags` (what the sack, satchel and case hold, and moving what a trade is short of; used by `geas` and `abyssea`; scenarios `bags_*`), `abyssea` (picks, what is held, and the pop, from `abyssea_data.lua`; has its own tick, since a `???` is told apart by position; owns `abyssea.lua` and `pops.log`; scenarios `abyssea_*`). Each kind file adds `job_kinds.<name> = {...}` | How a visit or a kind works |
| `commands/*.lua` | The `//ms` commands in eleven groups (`basic`, `gems_delve`, `unity`, `reset`, `setup`, `foes`, `geas`, `abyssea`, `timers_orbs`, `switches`, `diagnose`). Each is `return function(ms) ... end`: it takes what it needs from `ms` under the same names, and returns the group's handler | A command changes |
| `npc_data.lua` | Every NPC: name, zone, jobs, recorded menu steps, switch names | A new NPC, or a new recording |
| `gem_data.lua`, `orb_data.lua`, `delve_data.lua`, `unm_data.lua`, `foes_data.lua`, `geas_data.lua`, `abyssea_data.lua`, `curio_catalog.lua` | Game tables, each with the recording or source it came from | The game data was learned or corrected |
| `spending.lua` | What each switch can cost. Every switch listed starts off. **A new job that spends, trades or hands over anything must be listed here**; the preflight fails on a switch that is neither here nor known to be free | A job that costs something is added |
| `mogstocker_unm.lua` | Unity NMs: keeps the zone's Records of Eminence objectives set, cancels them after you zone, learns ids (`//ms unm learn`). Owns `unm_ids.lua` and `unm_active.lua`. `return function(ms) ... end` like the command files; it gets a small table of names from `mogstocker.lua` and returns `tick`, `learned`, `unm_id_of`, `unms_in`, `describe_unms`, `set_objective`, `nearby_junction` | Unity NM behaviour (scenario `unity_nm`) |
| `mogstocker_store.lua` | Reads and writes the saved lists (`stock.lua`, `timers.lua`, ...). Pure Lua, tested outside the game by `tools/store_test.lua` | How saved files are read or written |
| `mogstocker_rows.lua` | What the window shows (rows), independent of drawing | A new window row |
| `mogstocker_ui.lua` | Window drawn with Windower `texts` (the fallback) | Drawing, mouse, drag, resize |
| `mogstocker_nui.lua` + `plugin/` | Window drawn with the nui library (needs a built DLL) | Same, for the game-style look |
| `tools/preflight.py` | Static checks, run before every change is used; with LuaJIT it also compiles every file, runs `tools/store_test.lua` and the game stand-in. Fails if `.gitignore` matches a Lua file (saved-data patterns start with `/` for that reason) |
| `tools/replay.py` (+ `replay_tables.lua`, `replay_expected.txt`) | Roadmap stage 5: checks the data tables against the player's own recordings in `recordings/` (kept local, never committed). Run by the preflight when that folder has logs | A new recording, or a table changed on purpose (`--update-replay`) |
| `tools/sim/` | A stand-in for Windower and the game: runs the real addon through scripted NPC visits and compares every packet and chat line with `expected.txt` | A new kind of job or NPC wants a scenario; a deliberate behaviour change (`--update-sim`) | A new kind of mistake needs catching |
| `RESEARCH.md` | What other addons' source code shows: leads and practices, not confirmed data | Another addon is read |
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
| A chunk may have at most **200 locals** | The main file is at ~138. Past ~150, split a module |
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

With LuaJIT the preflight also runs the addon itself through `tools/sim/`: scripted visits to every kind of NPC (one
scenario each for key items, timers, Moglophone II copies, a wrong menu, gems, Delve, Shami deposits and orbs, the Curio
shop, Limbus, and a set of commands). It compares the transcript, every packet sent and chat line written, with
`tools/sim/expected.txt`. A difference fails the preflight and shows the lines. If the change of behaviour is meant,
read the difference, then accept it with `python tools/preflight.py --update-sim` and commit the new `expected.txt`.

The stand-in checks the code; `tools/replay.py` checks the data. It reads every `recordings/*.log` (the player's own
`record.log` files, kept local on purpose), decodes the packets from their raw bytes, and checks each table against
what the game did:

| Check | Passes when |
|---|---|
| decoder | Every byte offset it uses gives the value Windower's packets library printed on the same line |
| steps | A job's menu steps are what was chosen in the visit where its key item arrived (or, for a deposit, the menu that answered the trade). With no such visit, any visit in that zone that made those choices |
| key items | That visit's key item update shows the job's key item arriving (named from Windower's `key_items.lua`) |
| gems | A purchase's option is a gem's `oi`, the merit points dropped by its cost, and its key item arrived; anchors name the gem Windower has at that slot |
| delve | Menu 6003 shows the anchors' rock and planchette, and the client answered with the planchette id |
| orbs | The stored balance of the orb's currency dropped by exactly its cost |
| curio | Every item in a recorded shop list has the catalog's slot, price and category |

A check with no recording to judge it by is a NOTE, not a failure. The preflight fails on any FAIL, and also on any
verdict that differs from `tools/replay_expected.txt`: where the recordings hold no key item proof (Malobra, Neo Nyzul
Isle), a broken table can only turn a PASS into a NOTE. After adding a recording or changing a table on purpose, read
`python tools/replay.py`, then accept with `python tools/preflight.py --update-replay`. Without a `recordings/` folder
(a fresh clone) the replay is skipped, and the preflight says so.

What the stand-in cannot do: say how the game replies. The NPC replies are scripts modelled on the recordings, and the
resources (item and key item ids and names) are invented, so it proves the addon reacts the same way to the same
replies, nothing more. It is the safety net for refactoring; the in-game test is still the test. It also never draws
the window: do the click-through after every change that touches it.

## 5. Adding things

| To add | Touch these places |
|---|---|
| An NPC that only needs recorded menu choices | `npc_data.lua` (entry, job with `steps`, `toggle`) → `mogstocker_rows.lua` (a `toggle_row`) → README table |
| A new kind of job | One `job_kinds.<name> = {...}` in the right file in `jobs/` (the comment above `local job_kinds = {}` in `mogstocker.lua` lists the fields: `needed`, `open`, `menu`, `after`, `expand`, `recorded`, `start`) → a window row → a scenario in `tools/sim/scenarios.lua` → README. `//ms check` and `//ms selftest` still name kinds; add the new one there if it has names to check |
| A command | A branch in the right file in `commands/`; a name it needs from the addon goes in its `local ... = ms....` lines and in `local ms = {` in `mogstocker.lua` (only values that are never replaced; changing flags go in `state`) → a line in the `commands_all` scenario in `tools/sim/scenarios.lua` → README command table |
| A saved list | Three lines next to the others in `mogstocker.lua` (`_path`, `store.load`, `save_` calling `store.save`) → window row → command |
| A game table | A `*_data.lua` file with a header saying where the numbers came from → a check in `preflight.py` |

## 6. Roadmap: what would make the code simpler

| Stage | What | Gain | Risk |
|---|---|---|---|
| 1 (done) | Preflight tool, in-game self-test, this page, command groups | Catches the mistakes that have happened | None |
| 2 (done; smoke-tested in game) | `mogstocker_store.lua` replaces nine near-identical load/save blocks | About 120 fewer lines in the main file, one place to fix, and the only code executed outside the game | Low: same file format (keys inside a line are now sorted; the data read back is identical) |
| 3 (done; smoke-tested in game, one Shami orb visit) | `job_kinds`: one table entry per kind instead of `if kind == ...` chains in five functions and the menu handler. Checked by `tools/sim/`: identical transcripts before and after | A new job kind becomes one entry | Medium: touches the core loop |
| 4 (done; steps 1-4 smoke-tested in game) | Split `mogstocker.lua` into modules sharing one context table (`ms`). Done: step 1, the flags that change in `state`; step 2, the commands in `commands/` (main file 2,024 → 1,467 lines); step 3, Unity NMs in `mogstocker_unm.lua` (→ 1,343 lines; the stand-in gained a `unity_nm` scenario first, since nothing ran that code before); step 4, the job code in `jobs/` (→ 731 lines; first seven scenarios so that 25 of 28 deliberate breakages of the job code are caught, up from 10). step 5, the tick, packet handlers and record mode in `mogstocker_events.lua` (→ 602 lines; first a `record_mode` scenario and injected packets in the stand-in, so 15 of 15 deliberate breakages are caught, up from 9). Each step identical in the stand-in | Small files, no limit worries | Medium-high: many cross-references; an in-game smoke test per step |
| 5 (done) | `tools/replay.py`: reads the recordings and checks the data tables against them (menu steps, gem options, merit costs and key items, Delve anchors, orb costs and stores, the Curio catalog) | The data is checked against the recordings it came from | Low: Python only |

Do them in order, one at a time, with the preflight green and an in-game smoke test between stages.

**Mouse events:** Windower reports the wheel as event 10. The window listened for 7 until 0.7.0, so the wheel never worked.
`tools/ui_test.lua` (run by the preflight) drives the plain window with a stand-in mouse: wheel, page buttons, bar, tabs, ticks.
`tools/nui_test.lua` does the same for the game-style window, with a stand-in for the nui DLL that checks every layer command
against nui's grammar (fields, colours, whole numbers), and for text that runs past the body. It found two bugs in 0.11.0:
the page buttons could not be clicked, and `[Close]` drew the window again at once. Mouse positions arrive in the game's UI
pixels (Windower's `texts.lua` places text against `ui_x_res`) and nui draws in screen pixels, so the window multiplies by
`x_res / ui_x_res`; the test runs at a scale of 1.5 for that reason. The game-style window keeps `ui_x` and `ui_y` in screen pixels.
