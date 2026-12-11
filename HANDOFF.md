# Handoff: where Mog Stocker stands

Context that is not in the code, written for whoever picks this project up next (a new Claude Code session has
none of the earlier conversation). Read `CLAUDE.md` for the rules, `DEVELOPING.md` for the map, `README.md` for
behaviour.

## 1. The project in one paragraph
Mog Stocker is a Windower 4 addon for Final Fantasy XI (author RagnAsura). When the player stands near certain
NPCs it "pokes" them and replays recorded menu choices to fetch key items, supplies and objectives automatically
(Curio shop, Odyssey and Omen key items, Wildskeeper items, phantom gems, Delve planchettes, Shami seals and orbs,
Unity NM objectives, weekly Limbus codes). A clickable window (`//ms ui`) switches things on and off.
Nothing can be run outside the game, so every change ends with the player testing it in game.

## 2. How sure are we of each part

| State | What |
|---|---|
| **Tested in game, working** | Dimmian (all six Wildskeeper items), Pilgrim Moogle (Moglophone and Moglophone II), Incantrix, Curio shop at Port Windurst, phantom gems, Delve trading |
| **Loads in game; saving not yet confirmed there** | `mogstocker_store.lua` (save/load helper, roadmap stage 2): the addon loads with it in game; outside the game LuaJIT ran it against files written by the old code and got identical data back. Confirm a save (switch a toggle, reload) |
| **Built from a recording, not yet tested** | Malobra (Sinister Reign), Shami (deposit and orbs), Unity NM objectives, weekly Limbus `???` click, cooldown timers and reminders, per-approach re-check, merit check for gems, the window (both drawings), `//ms selftest` |
| **Written, never built or run** | The nui window: `mogstocker_nui.lua` and `plugin/` (needs a 32-bit DLL built with MinGW) |
| **Assumed, not seen** | Curio Moogle at Port San d'Oria; gem NPCs Trisvain and Raving Opossum behave like the tested ones |
| **Unknown** | See section 4 |

`tools/preflight.py` checks structure and limits; with LuaJIT installed (it is on the development machine) it also
compiles every file and runs `tools/store_test.lua`. The save/load helper is the only Lua executed outside the game.

## 3. Where the data came from (so it can be checked, not guessed)

| Table | Source |
|---|---|
| `npc_data.lua` menu steps | The player's `//ms record` logs. `auto` packets can carry real actions |
| `curio_catalog.lua` (193 items) | Port Bastok shop packets in `recordings/` (Windurst was a subset with identical slots and prices) |
| `gem_data.lua` (24 gems) | A table supplied by the player. Menu order is NOT key item id order (slots 1 and 2 are swapped). Anchors confirmed by two recorded purchases |
| `orb_data.lua` | Four recorded Shami purchases (options 1, 6, 10, 15); other options follow the same layout but are unrecorded |
| `delve_data.lua` | Two recorded trades (rock 8755 gives key item 2529, rock 8756 gives 2530) |
| `unm_data.lua` | Reference table plus 56 objective ids (817 to 924) |
| Shami balances, merits | Fields of the NPC's menu packet (0x034 parameters), read from recordings |

`recordings/` holds the raw logs (git-ignored on purpose). A replay check that reads them and asserts the tables
reproduce each recorded transaction is roadmap stage 5 in `DEVELOPING.md`.

## 4. Open questions and to-do

| Item | State |
|---|---|
| Phantom gems at slots 15 to 17 | Skipped until the menu page size is known. Ask the player whether a page step is needed |
| Curio submenus beyond the first four (keys etc.) | Not recorded |
| Curio category names | Unknown in game |
| Incantrix menu parameter 8 as a bitmask of canteens ready | Unconfirmed; `visits.log` collects samples |
| Limbus `???` reply text | Not recorded; only the weekly code item is checked |
| Segments and bayld | Not read; a shortage is a harmless failed attempt |
| Moglophone "thought collected but was not" | Mitigated (quiet period, wait for key item list); confirm in play |
| Auto-set RoE objectives for activities (Vagary, first-time Sortie rewards, Aman monthlies) | To do: reuse the Unity set/cancel mechanism plus an activity-to-objective table (ids learned by setting each by hand) |
| Auto-spawning Unity NMs | Parked, separate project |
| Geas Fete | Not started |
| nui DLL | Build (MSYS2 MinGW 32-bit, see `plugin/README.md`) and test; treat the third-party library as unaudited native code |
| Refactor | Roadmap stages 2 to 5 in `DEVELOPING.md` |

## 5. Working with the player
- Prefers visual, scannable explanations: tables, diagrams, short sections. Say plainly what was and was not tested.
- Direct analysis, no diplomatic filtering.
- Tests in game and pastes back `record.log`, screenshots and chat lines. Ask for the whole error line.
- Never guess a packet, option or id: new NPCs are learned from `//ms record` logs.

## 6. Good first tasks, in order
1. ~~Run the preflight with LuaJIT~~ (done, 0 failures).
2. ~~Roadmap stage 2: the persistence helper~~ (done; loads in game, confirm a save before stage 3).
3. Roadmap stage 5: the recordings replay check.
4. Roadmap stages 3 then 4, one at a time, with an in-game smoke test between each.
5. Build the nui DLL if the player wants the game-style window.
