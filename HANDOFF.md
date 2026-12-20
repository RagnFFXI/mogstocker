# Handoff: where Mog Stocker stands

Context that is not in the code, written for whoever picks this project up next (a new Claude Code session has
none of the earlier conversation). Read `CLAUDE.md` for the rules, `DEVELOPING.md` for the map, `README.md` for
behaviour.

## 0. Where we are (2026-12-20, version 0.11.1)

| | |
|---|---|
| **Waiting for a test in the game** | The game-style window: **0.11.0 works in the game** (the player, 2026-12-20: "looks great overall, very smooth scrolling"). He asked for the empty space at the top to go: nui's frame writes its title on the top edge and has no title bar, but the layout kept 36 px for one. 0.11.1 starts the tabs 14 px down, moves the window by the top edge or a gap in the two top rows, and lines the tabs up with the rows (they were at the frame's left edge). To see: the new top, dragging by a gap, the title not touching `[Close]`. Items from other bags (`other_bags`), first with Geas Fete at Affi (Fleetstalker: 5 Riftborn Boulder out of a large stack), then an Abyssea pop. The same next to a sorting addon (Steward): the player has someone else who may test this; the player does not normally run Steward |
| **Also built, not seen in the game** | The Vagary pearl trade; the Geas Fete rows of 0.8.3 and 0.8.4; trading with Dremi; Zi'Tah Tier II; buying and storing silver vouchers; getting a Venus Orb |
| **Recordings wanted** | One Vagary run (start before clicking the gate, set that boss's two weekly objectives by hand, stop once outside); a Mars Orb from Greyson; a Tribulens |
| **Next to build** | 1. More fixes to the game-style window if 0.11.1 needs them. 2. Vagary weekly objectives, after that recording. 3. `other_bags` for the Vagary pearl, Delve and spent orbs, after its test; Shami's deposits and Greyson's voucher storing get a switch of their own. Later: Ruspix's plate as an optional switch, for those who want it (the player, 2026-12-20) |
| **Ideas, not decided** | A.M.A.N. shops, Dynamis medals (section 4b); outside testers and a packaged release for new players |

Keep this table current: it is the first thing a new session reads.

## 1. The project in one paragraph
Mog Stocker is a Windower 4 addon for Final Fantasy XI (author RagnAsura). When the player stands near certain
NPCs it "pokes" them and replays recorded menu choices to fetch key items, supplies and objectives automatically
(Curio shop, Odyssey and Omen key items, Wildskeeper items, phantom gems, Delve planchettes, Shami seals and orbs,
Unity NM objectives, weekly Limbus codes). A clickable window (`//ms ui`) switches things on and off.
Outside the game, `tools/sim/` runs the addon against a scripted stand-in (see `DEVELOPING.md`), but only the game
shows how NPCs really reply, so every change still ends with the player testing it in game.

## 2. How sure are we of each part

| State | What |
|---|---|
| **Tested in game, working** | Sorrowful Sage, Nyzul Isle orders (added 2026-12-11 from `recordings/2026-12-11-whitegate-nyzul-isle-orders.log` and `...-neo-nyzul-isle-orders.log`: menu 278, option 817 Nyzul Isle / 833 Neo Nyzul Isle; the tag goes, key item 878 comes for either mode, so it asks only with no orders held and a tag held; switches `nyzul` / `neo_nyzul`, both off by default, only one on at a time); the addon fetched Neo Nyzul Isle orders on its own on 2026-12-11, player confirmed (the Nyzul Isle option, 817, is recorded but not yet run by the addon). Rytaal, Assault I.D. tag (added 2026-12-11 from a recording: menu 268, option 1, key item 787; the addon fetched one on its own at 16:30 and it arrived, player confirmed) |
| **Tested in game, working (the baseline, commit `2747424`)** | Shami (deposit and orb purchases), Malobra (Sinister Reign), `//ms selftest` (205 checks, 0 problems), saved lists load and a toggle is kept across a reload, Dimmian (all six Wildskeeper items), Pilgrim Moogle (Moglophone and Moglophone II), Incantrix, Curio shop at Port Windurst, phantom gems, Delve trading |
| **Refactored, identical in the stand-in, run in game (smoke test)** | Roadmap stage 2 (`mogstocker_store.lua`), stage 3 (`job_kinds`) and stage 4 steps 1 and 2 (`state`, the commands in `commands/*.lua`). The in-game results in the row above were from the baseline: until 2026-12-11 the game folder held it, not the refactored files. On 2026-12-11, with the refactored install (read from `chat.log`): loads with no error, `//ms selftest` 205 checks, 0 problems; `status`, `gem list`, `timer`, `toggle`, `record` / `record off`, `ui` all answer; Shami bought a Microcosmic Orb (`orb` kind, option 14, which had never been recorded; the orb arrived). Later on 2026-12-11, still on the code loaded before `8665166` was copied in (no reload yet): the Curio shop made purchases without issue (player), and Pilgrim Moogle gave Moglophone and Moglophone II (player; the old code is silent after a Moglophone II purchase). Still to see on the refactored code: Shami deposit, a gem visit, Malobra, Moglophone/canteen, Dimmian, Delve |
| **Moved, identical in the stand-in, loads in game** | Roadmap stage 4 step 3: Unity NMs in `mogstocker_unm.lua`. In game 2026-12-11 (Port Jeuno, from `chat.log`): loads, `//ms unm status` and `//ms unm here` answer; no Unity NM zone visited yet. A new stand-in scenario (`unity_nm`) covers setting, clearing after zoning, the 30-slot warning and `//ms unm learn`; the code from before and after the move gives the same transcript. Unity NMs seen working in game later on 2026-12-11, on the code from before `8665166` (`chat.log`: Beist and Camahueto set near a junction, then cleared after zoning). Open: in Tahrongi Canyon (23:21) nothing was set at the junction; to check after a reload with `//ms unm status` there |
| **Moved, identical in the stand-in, run in game** | Roadmap stage 4 step 4: the job code in `jobs/*.lua` (visit, timers, shop, shami, key_items, limbus). 26 scenarios give the same transcript before and after; every line that changed is wiring (file headers, name tables, `job_kinds.x =`) plus one call, `note_collected`, that wraps the timer block the `ki` kind ran inline. In game 2026-12-11 (from `chat.log`): loads, `//ms selftest` 205 checks, 0 problems, `//ms timer`; Shami bought a Cloudy Orb and a Sky Orb (option 2, never recorded before), both arrived |
| **Moved, identical in the stand-in, run in game** | Roadmap stage 4 step 5: the tick, the packet handlers and record mode in `mogstocker_events.lua`. 27 scenarios give the same transcript; only wiring lines changed. In game 2026-12-11 (from `chat.log` and `record.log`): loads, `//ms selftest` 205 checks, 0 problems; a gem visit at Trisvain (first time at that NPC; the player confirmed the gem arrived); `//ms record` captured a visit by hand in both directions |
| **New, tested in game** | `//ms chatlog on`: the addon's chat lines and the `//ms` commands typed, copied to `chat.log` with a timestamp (Windower's own error lines are not included). Worked on 2026-12-11 |
| **Built 2026-12-11 (`8665166`), stand-in only, not yet run in game** | Copied to the game folder 20:51 on 2026-12-11, but the addon was not reloaded, so that evening's in-game results (rows above) were on the earlier code. (1) A visit's follow-up (did the key item arrive, Shami's balances) now runs before the visit counts as finished, so the next visit cannot start halfway through it: this fixed the Shami deposit follow-up that undid the next orb visit; the 15 s "Timed out waiting" applies only until the menu arrives. (2) Unity NM objectives: after a zone change or login, nothing is set until the old zone's cleanup has run (29 of 30 slots no longer bounce). (3) Every key item visit says "Got X" or "X did not arrive" (`ki`, `ki_set`, `trade`). (4) No visit or Limbus click starts while `get_info().menu_open` or `chat_open` is true (fields from the ffxi skill's Windower reference; the Trust addon reads `menu_open` the same way) |
| **Built from game resources, not yet tested** | Ambuscade primers (2026-12-11): `roe_data.lua` + `jobs/roe.lua` keep Records of Eminence objective 3998 (Vol. 1, Mamool Ja) / 3999 (Vol. 2, birds) set while key item 3052 / 3053 is not held; ids and rewards from Windower's `res/roe_objectives.lua` and `key_items.lua`. Switches `primer1` / `primer2`, off by default. Uses the same 0x10C packet as the Unity NM objectives, which were seen working in game on 2026-12-11 (player). Stand-in scenario `ambuscade_primers` |
| **Tested in game, working** | Peculiar Foes (2026-12-15), section 4c: objectives set on entering a zone and cleared after leaving (`chat.log`, several zones up to 2026-12-19), a win noticed, a finished one refused. Stand-in scenario `peculiar_foes` |
| **Built 2026-12-15, stand-in only, not yet run in game** | Recovery: (1) a poke with no answer is repeated (2.5 s apart, three times, only beside the NPC; never a trade, which could hand items over twice). (2) `//ms reset` (`commands/reset.lua`): closes the last menu the addon answered (option 0 / 16384, from `record.log`) and releases the client (incoming 0x052, layout from Windower's packet fields, idea from superwarp). It has never been tried on a really stuck character. (3) Items that are equipped or in the bazaar are not traded. (4) A visit with no progress for a minute is dropped; before, an error part-way left the addon busy until a reload. (5) Each part of the once-a-second tick runs on its own, so an error in one does not stop the others. (6) A visit of over 30 s no longer counts as leaving and coming back. Scenarios `npc_answers_late`, `npc_silent_walk_away`, `stuck_then_reset`, `trade_item_in_bazaar`, `visit_breaks`, `one_part_breaks` |
| **Built 2026-12-15 (0.3.0), stand-in only, not yet run in game** | Safe defaults (`spending.lua`, `commands/setup.lua`): everything that costs something starts off for a new player, with a one-time welcome and `//ms setup`. A `toggles.lua` from before 0.3.0 (no `_spending_off` mark) keeps its old behaviour, written out as explicit switches; a missing or damaged one means spending stays off. Bayld prices are from BG Wiki. Scenarios `new_player_*`, `unreadable_switches_spend_nothing`, `upgrade_keeps_switches` |
| **Built from a recording, not yet tested** | Weekly Limbus `???` click, cooldown timers and reminders, per-approach re-check, merit check for gems, the window (both drawings) |
| **Built 2026-12-20 (0.11.0), stand-in only, not yet run in game** | The nui window. `libs/_mogstocker.dll` built on Linux with `g++-mingw-w64-i686` (GCC 13), no warnings; PE32, imports only KERNEL32 and msvcrt, NUI-TAG 1.2.10 with nui's canonical tree hash. `plugin/nui/` is byte for byte nui's tag v1.2.10 (upstream is at 1.3.1). What the native code does is in `plugin/README.md`. `tools/nui_test.lua` (stand-in DLL and mouse, run by the preflight) found two bugs, both fixed: the `[Page up]` / `[Page down]` buttons were not clickable, and `[Close]` drew the window again at once. The DLL is not committed (`*.dll` is git-ignored); it was copied to the laptop install |
| **Assumed, not seen** | Curio Moogle at Port San d'Oria; gem NPC Raving Opossum behaves like the tested ones (Trisvain confirmed in game 2026-12-11: phantom gem of rage arrived) |
| **Unknown** | See section 4 |

`tools/preflight.py` checks structure and limits; with LuaJIT installed (it is on the development machine) it also
compiles every file, runs `tools/store_test.lua`, and runs the whole addon through 17 scripted NPC visits in
`tools/sim/`, comparing every packet and chat line with `tools/sim/expected.txt`. The stand-in's resources and NPC
replies are invented scripts: never take an id, option or name from it.

## 3. Where the data came from (so it can be checked, not guessed)

| Table | Source |
|---|---|
| `npc_data.lua` menu steps | The player's `//ms record` logs. `auto` packets can carry real actions |
| `curio_catalog.lua` (193 items) | Port Bastok shop packets in `recordings/` (Windurst was a subset with identical slots and prices) |
| `gem_data.lua` (24 gems) | A table supplied by the player. Menu order is NOT key item id order (slots 1 and 2 are swapped). Anchors confirmed by two recorded purchases |
| `orb_data.lua` | Four recorded Shami purchases (options 1, 6, 10, 15), plus options 2 (Sky Orb) and 14 (Microcosmic Orb) seen working in game; other options follow the same layout but are unrecorded |
| `delve_data.lua` | Two recorded trades (rock 8755 gives key item 2529, rock 8756 gives 2530) |
| `unm_data.lua` | Reference table plus 56 objective ids (817 to 924) |
| Shami balances, merits | Fields of the NPC's menu packet (0x034 parameters), read from recordings |

`recordings/` holds the raw logs (git-ignored on purpose): `record_1.log`, `record_aba844.log`, `restock-record.log` (the
addon's earlier name; gems and Delve), `record-2026-12-11.log` (the game copy's whole log that day) and the three
Whitegate visits cut out of it. `tools/replay.py` (roadmap stage 5) checks the tables against them, and the preflight
runs it: 24 of 29 checks pass, 0 fail. The 5 notes are gaps in the recordings, not disagreements: no recorded
Incantrix collection (only a visit that closed the menu), no Dimmian visit at all, no key item update after the
Malobra and Neo Nyzul Isle visits, and Moon Orb (option 5) chosen once with nothing bought. All 193 Curio catalog
items appear in the recorded shop lists, with matching slot, price and category.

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
| Greyson: vouchers, spent orbs, Venus Orb | Built 2026-12-15 (0.4.2) from the player's recording; findings at the top of `jobs/greyson.lua`. Seen working in the game (chat.log 13:46 to 13:49): fresh orb refused and kept, stops at five bought, spent orb traded. **Still to see:** the addon buying a voucher (next month), storing carried vouchers, getting a Venus Orb (needs 10 stored) |
| Greyson: buying a Mars Orb | Needs a recording (6 vouchers; the Venus choice is recorded) |
| Peculiar Foes objectives (RoE Quests 4) | Works in the game (section 4c). Open: whether the completion flags clear with a version update (`foes.log`) |
| Geas Fete | Trades and Radialens built 2026-12-16 (0.6.0) from the player's recording with Affi (findings: top of `geas_data.lua` and `jobs/geas.lua`). Seen in the game the same day (chat.log 14:05): the addon traded 5 Beitetsu for Shockmaw's key item and bought a Radialens. Zi'Tah Tier II added (0.6.1) from a second recording. At Shiftrix (chat.log 2026-12-17 07:38) it bought a Radialens and picked Golden Kist (choice 2, not recorded by hand) from the list. An attempt the day before got no answer at all; since 0.6.4 such a trade is tried once more. Dremi refuses a trade for a key item already held (the player). Still to see: the addon trading with Dremi, Zi'Tah Tier II, and most single recipes. **Still needs `//ms record`:** only a Tribulens, anywhere. All three NPCs are done (0.6.3). **Rules agreed with the player:** trade in list order; Tribulens: always keep one; Radialens: buy only when none is active ("the main one people use"); switches off by default. While a Radialens is active, do not buy a Tribulens as well (our suggestion, not answered) |
| Abyssea trade pops | **Works in the game** (2026-12-17, Misareaux): Avalerion with `//ms pop` and by walking up, Karkatakam (two items) by walking up. Both `x` values match the table; the items leave the bag within a second. After a connection drop one took longer, so 0.8.1 watches for up to a minute. Not seen: a pop of three items, the other eight zones (`pops.log` shows whether `x` matches), and what a `???` does with a wrong item |
| Vagary: the pearl | Built 2026-12-17 (0.9.0, switch `vagary_pearl`, off) from a recording: one Befouled Water, no menu, key item 2641 at once. Not run by the addon yet. Not recorded: a trade while a pearl (2641, 2823 or 2824) is held |
| Vagary: weekly objectives | To do. Ids are in Windower's `res/roe_objectives.lua`: 3400 and 3401 Putraxia, 3402 and 3403 Rancibus, 3404 and 3405 Palloritus, 3406 and 3407 Perfidien, 3408 and 3409 Plouton; one-time ones 879 to 883. Both of a pair can be set, and one kill completes both (the player). Plan: set the pair for the gate used (BG Wiki: Deathborne = Palloritus, Duskbrood = Putraxia, Brash = Rancibus; Perfidien and Plouton by the pearl held, 2823 and 2824), cancel what is left on the way out. Needs a recording of one entry, to see the gate and the zone (Outer Ra'Kaznar [U1], [U2] or [U3]), and whether the weekly ones appear only after the one-time one |
| Items in other bags | Built 2026-12-18 (0.10.0, `jobs/bags.lua`, switch `other_bags`, off) for Geas Fete and Abyssea. Uses `windower.ffxi.get_item(bag, slot, count)`. 0.10.1 keeps sorting addons out of a trade (0x029 packets, `settled`, `protect` and `moving` in `jobs/bags.lua`; Steward read: its own moves are injected 0x029, its automatic sort is off at load and waits 4 quiet seconds). **Not run in the game yet**; to see: that blocking another addon's injected 0x029 works, that a part of a stack can be moved, and how fast it arrives. Next, once it works (agreed with the player): the Vagary pearl, Delve, spent orbs; Shami's deposits and Greyson's voucher storing take everything, so those get a switch of their own |
| nui DLL | Built 2026-12-20 (section 2). To see in the game: it starts (`//ms ui status` says `window: nui` and the hook is live), the frame is in the player's window style, text lines up, clicks land on the right row at the player's UI scale, drag/resize/wheel. Ryan also runs chronicle, another nui addon: the two share the hook. Open: whether to move `plugin/nui/` to nui 1.3.1 (needs the player's go-ahead, since it replaces that folder); how other players get the DLL (a GitHub release is the likely way; not done) |
| Refactor | Roadmap stages 1 to 5 are done |

## 4b. Expansion candidates (research 2026-12-11; leads, nothing confirmed)

From BG Wiki pages read 2026-12-11 (all last edited in 2026, none a stub). Wiki wording is a lead: every NPC,
menu option and key item still needs a recording before it is built, and the player should say which content they
actually run. Ranked by how well each fits what Mog Stocker already does (walk up to an NPC, answer its menu or trade,
check the result):

| # | Candidate | What would be automated (per the wiki) | Fit |
|---|---|---|---|
| - | Voidwatch: voidstones (**dropped**: the game can now be set to hand them out automatically, the player 2026-12-20) | Voidstone key item "upon request" from a Voidwatch Officer (e.g. Southern San d'Oria F-9, Bastok Markets D-11, Windurst Waters G-5); regenerates "1 every 20 hours" and "an unlimited amount can be accumulated on the Voidwatch Officer" | Same shape as Rytaal: fetch when short |
| 2 | Escha: tribulens, radialens (**Radialens built, works**), elvorseal | Key items bought for escha silt from Affi (Escha - Zi'Tah F-10), Dremi (Escha - Ru'Aun H-11), Shiftrix (Reisenjima F-12): tribulens from 1,000 silt (price rises in eight stages, resets after 30 min), radialens 10,000 silt (one Earth hour); the same NPCs give the Elvorseal for Domain Invasion (level 99) | Key item kind plus a silt check; elvorseal would be a new "status" condition |
| 3 | Ambuscade primers (**built 2026-12-11**, untested) | Primer Volume One / Two key items come from Records of Eminence objectives; one of each can be held, lost only on victory | Reuses the Unity NM objective code (0x10C, working in game 2026-12-11): keep the primer objective set while no primer is held |
| 4 | Sortie: Ruspix's plate (**later, as an optional switch** for those who want the plate topped up; the player 2026-12-20) | Ask Ruspix (Leafallia) to top up a dull Ra'Kaznarian plate from Ruspix's plate charge | Menu job with a condition (plate dull, charge stored) |
| 5 | A.M.A.N. sparks/accolade shops | Instant Warp / Reraise (10 sparks), skill tomes, etc. at Rolandienne, Isakoth, Fhelm Jobeizat, Eternal Flame; weekly cap 100,000 shared with accolades | A stock list like the Curio shop, paid in sparks |
| 6 | Dynamis - Divergence: Aurix | Trade 100 Rusted / Black. / Old I. Cards for a Beastmen's / Kindred's / Demon's Medal ("???" in Ru'Lude Gardens) | Trade job like Delve |
| 7 | Vagary: prototype sigil pearl (**built 2026-12-17**, not yet run by the addon) | Trade Befouled Water to the Odyssean Passage (Leafallia H-8); leader only | Trade job like Delve |
| - | Not recommended | Mog Garden daily harvests (many object clicks inside the garden: looks like a bot), the login campaign (monthly, one-off choices) | |

## 4c. Peculiar Foes (RoE Quests 4): built 2026-12-15, works in the game

Fifteen monthly objectives, one per zone. Ids, zones, positions and reward from Windower's own resources
(`res/roe_objectives.lua`, category 172 in `roe_categories.lua`). Each gives a Silver A.M.A.N. Voucher once a month.
FFXIclopedia: the objective must be active to spawn the NM (examine the peculiar footprints) and to be rewarded.

| Objective id | Peculiar Foes | Zone | Footprints |
|---|---|---|---|
| 3789 | I | Wajaom Woodlands | H-13 |
| 3790 | II | Mount Zhayolm | I-10 |
| 3791 | III | Caedarva Mire | I-6 |
| 3792 | IV | Beaucedine Glacier | K-6 |
| 3793 | V | Palborough Mines | G-10 |
| 3794 | VI | Aydeewa Subterrane | E-7 |
| 3795 | VII | Arrapago Reef | H-6 |
| 3796 | VIII | Reisenjima | near Ethereal Ingress #9 |
| 3797 | IX | Western Altepa Desert | I-6 |
| 3798 | X | Batallia Downs | J-7 |
| 3799 | XI | Qufim Island | G-8 |
| 3800 | XII | Kamihr Drifts | F-8 |
| 3801 | XIII | Rala Waterways | N-5 |
| 3802 | XIV | Newton Movalpolos | L-9 |
| 3803 | XV | Xarcabard | D-8 |

Built the same day: `foes_data.lua`, `jobs/foes.lua`, `commands/foes.lua` (switch `foes`, on by default; `//ms foes`).
Sets the objective (0x10C) on entering the zone and cancels it (0x10D) after leaving, only if the addon set it.

- **Once per version update, not per calendar month** (player; BG Wiki's monthly content guide says the same).
- **What is done this cycle** is kept in `foes_done.lua` (won: gone from 0x111 in its zone without a 0x10D; refused;
  or marked by the player) and shown by `//ms foes` and the window. It starts over when the game accepts one that was won.
- **The completion flags (0x112, Order 3, sent on zone-in) are not trusted**: the player's `chronicle` addon reads them as
  "ever completed". They only add a `?`. `foes.log` records every change of them next to wins and refusals: compare the
  line before a win with the next zone-in, and again after the next version update. If they clear with the update, use
  them instead of guessing.
- **First win in the game (2026-12-15, `foes.log`):** objective I set by the addon 13:07:45, all fifteen flags clear at
  13:08:39, flag I set at 13:10:06 and the win noticed at 13:10:08. So 0x112 also arrives on completion, not only on
  zone-in. Whether the flags clear with a version update is still to be seen.
- **The game refuses a finished one** (seen 2026-12-15 13:55, screenshot): "You are currently unable to undertake this objective."
- **Reload in the middle of a zone** (2026-12-15): 0x111 and 0x112 are now read again with `last_incoming` at load. In the
  first in-game test (Wajaom Woodlands, 0.3.0, `//ms selftest` 251 checks, 0 problems) the addon had not set the
  objective; this gap is the likely reason but not a proven one.

- **Disappearing objectives are left alone** until the next visit (won, or cancelled by the player).

Fighting and examining the footprints stay with the player.

Notes from other addons' source code (lens options, Geas Fete recipes, Abyssea spots, practices worth adopting) are in `RESEARCH.md`.

## 5. Working with the player
- Prefers visual, scannable explanations: tables, diagrams, short sections. Say plainly what was and was not tested.
- Direct analysis, no diplomatic filtering.
- Tests in game and pastes back `record.log`, screenshots and chat lines; with `//ms chatlog on`, read `chat.log` from the install instead. Ask for the whole error line.
- Never guess a packet, option or id: new NPCs are learned from `//ms record` logs.
- Plays on Pop!_OS, on a desktop and a laptop with separate installs. On the laptop FFXI runs through Lumoria, and the Windower addons live inside the Lumoria prefix. Ask which machine a log or test came from.

## 6. Good first tasks, in order
1. ~~Run the preflight with LuaJIT~~ (done, 0 failures).
2. ~~Roadmap stage 2: the persistence helper~~ (done; smoke-tested in game, see section 2).
3. ~~Roadmap stage 5: the recordings replay check~~ (done, `tools/replay.py`). To close its notes: record an Incantrix collection and a Dimmian visit.
4. ~~Roadmap stages 3 and 4~~ (done; each step smoke-tested in game, except stage 4 step 5 until it is run).
5. ~~Build the nui DLL~~ (built 2026-12-20, 0.11.0; waiting for the test in the game).
6. ~~Research recurring content for expansion ideas~~ (first pass done 2026-12-11, section 4b). Next: the player picks what they run; record it.
