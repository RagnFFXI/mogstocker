# Mog Stocker: instructions for Claude Code

A Windower 4 addon for Final Fantasy XI (Lua 5.1 / LuaJIT). It restocks key items and supplies by talking to NPCs
through recorded menu packets. Author: RagnAsura. Read `HANDOFF.md` first (what is verified, what is open), then `DEVELOPING.md` for the map and `README.md` for behaviour.

## Always
- Run `python tools/preflight.py` after every change. It must report **0 failures**.
- If a Lua compiler (`luajit` or `luac`) is installed, the preflight uses it for a real syntax check. With LuaJIT it also
  runs the addon through `tools/sim/` and compares every packet and chat line with `tools/sim/expected.txt`. Only
  accept a new transcript (`--update-sim`) for a change of behaviour you meant, after reading the difference.
- When `recordings/` has logs, the preflight also runs `tools/replay.py`, which checks the data tables against them.
  Accept new verdicts (`--update-replay`) only after reading `python tools/replay.py`.
- Never take an id, option or name from `tools/sim/`: its resources and NPC replies are invented.
- Keep `README.md` in step with any visible change: new commands, switches and files are flagged if undocumented.
- Update `DEVELOPING.md` when the structure changes.

## Hard limits (each has caused a real bug)
- One function may refer to at most **60 outer variables**; a chunk may have at most **200 locals**.
- A `local function` must be defined **above** the first function that calls it, or use a forward declaration.
- No accidental globals. The window code must stay optional (loaded in `pcall`).

## Never
- **Never guess a packet, menu option, key item id or item name.** Every menu step, option and id comes from a
  recording (`record.log`), a table the project supplied, or the game's own resources. If it is not known, say so and ask
  for a recording (`//ms record`).
- Never edit anything under `plugin/nui/`: it is the third-party nui library, copied unchanged (BSD licence).
- **Never let anything that spends, trades or hands over items start switched on.** Add its switch to `spending.lua` with
  the cost.
- Never send an untested change to the game as if it were tested. Say what was and was not run.

## Where things are
`mogstocker.lua` (the addon), `commands/*.lua` (the `//ms` commands; each takes what it needs from `ms`), `mogstocker_unm.lua` (Unity NMs), `jobs/*.lua` (NPC visits and the job kinds), `mogstocker_events.lua` (the tick, packets, record mode), `npc_data.lua` (NPCs and recorded steps), `*_data.lua` and `curio_catalog.lua` (game
tables), `mogstocker_rows.lua` (what the window shows), `mogstocker_ui.lua` and `mogstocker_nui.lua` (two ways to draw it),
`tools/preflight.py` (checks), `tools/sim/` (the game stand-in).

## Testing in the game (the player does this)
`//lua reload mogstocker`, then `//ms selftest`, `//ms ui`, `//ms status`. Anything Windower prints on load: send the whole line.
