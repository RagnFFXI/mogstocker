# Mog Stocker — auto-restocker for FFXI (Windower)

By RagnAsura.

Walk up to an NPC and the addon quietly does the shopping for you: Curio Moogle supplies, Odyssey and Omen key items, Wildskeeper entry items, phantom gems, Delve planchettes, and Unity NM objectives.

```
 you walk near an NPC ──► addon notices ──► "pokes" the NPC ──► answers the menu for you ──► done
        (5.5 yalms)        (every second)     (no window opens)    (recorded button presses)
```

---

## 1. At a glance

| Feature | NPC | What it keeps topped up | Status |
|---|---|---|---|
| Curio shop | Curio Vendor Moogle | Items on **your stock list** | ✅ Windurst + Bastok · ⚠️ San d'Oria assumed |
| Moglophone | Pilgrim Moogle (`???`), Rabao | 1 Moglophone (21-hour timer) | ✅ tested |
| Moglophone II | Pilgrim Moogle (`???`), Rabao | Up to 3 Moglophone II | ✅ tested |
| Mystical canteen | Incantrix, Reisenjima | The Omen item (21-hour timer, 3 stored) | ✅ tested |
| Wildskeeper Reives | Dimmian, Eastern Adoulin | All 6 entry key items | ✅ tested |
| Phantom gems | Trisvain · Raving Opossum · Mimble-Pimble | Gems **you pick** (merit points) | ✅ Mimble-Pimble, Trisvain · ⚠️ Raving Opossum assumed |
| Delve planchettes | Anomaly Expert, Eastern Adoulin | Colors **you pick** (trades a Yggrete rock) | ✅ tested |
| Sinister Reign | Malobra, Ra'Kaznar Inner Court | Macabre simulacrum | ✅ tested |
| Assault | Rytaal, Aht Urhgan Whitegate | Imperial Army I.D. tag (whenever you hold none) | ✅ tested |
| Nyzul Isle | Sorrowful Sage, Aht Urhgan Whitegate | Nyzul Isle Assault orders, for Nyzul Isle **or** Neo Nyzul Isle (both off until you pick one) | ✅ Neo Nyzul Isle tested · Nyzul Isle recorded, same path |
| Ambuscade primers | Records of Eminence (no NPC) | Keeps the primer objectives set while you hold no primer (you defeat the targets it names); both off until you switch them on | 🧪 built, untested |
| Seals and orbs | Shami, Port Jeuno | Deposits your seals and crests; buys the orbs **you pick** | ✅ tested |
| Silver Vouchers | Greyson, Lower Jeuno | Stores your Silver Vouchers, buys the 5 a month, trades in a spent Mars or Venus Orb, gets a new Venus Orb (all off until you switch them on) | ✅ spent orbs · 🧪 storing, buying vouchers and the Venus Orb not yet seen working |
| Geas Fete | Affi, Dremi, Shiftrix | Trades for the key items of the monsters you ticked; buys a Radialens (6.13) | ✅ works in the game at Affi and Shiftrix · 🧪 most single recipes not tried yet |
| Abyssea pops | `???` in the nine Abyssea zones | Trades the pop items for the monsters you ticked, or with `//ms pop` (6.14) | ✅ done by the addon in Misareaux, both ways, with one and with two items; the other zones and three items untested |
| Vagary pearl | Odyssean Passage, Leafallia | Trades a Befouled Water for the prototype sigil pearl when you hold none (`//ms toggle vagary_pearl on`). It leaves the passage's other turn-ins to you | 🧪 built from a recording, untested |
| Limbus `???` | Apollyon and Temenos | Clicks the `???` once a week for the Apollyon / Temenos Code | 🧪 built, untested |
| Unity NM objectives | Records of Eminence (no NPC) | Objectives for the Unity NMs in your zone (all 56 ids built in) | ✅ tested |
| Peculiar Foes | Records of Eminence (no NPC) | The monthly objective of whichever of its 15 zones you enter (all ids built in) | 🧪 built, untested |

✅ working · ⚠️ assumed to match a tested one · 🧪 built but untested · ⛔ needs a recording

---

## 2. Setup checklist

### Installing from GitHub

1. Open **https://github.com/RagnFFXI/mogstocker**, then **Code → Download ZIP**.
2. Unzip it. The folder is called **`mogstocker-main`**: **rename it to `mogstocker`**. The addon will not load
   under any other folder name.
3. Move it into `Windower4/addons/`, so that the addon file ends up at
   `Windower4/addons/mogstocker/mogstocker.lua` (not one folder deeper, in `mogstocker/mogstocker-main/`).
4. In game: `//lua load mogstocker`, then `//ms selftest`. It should end with *0 problem(s)*.

**Updating:** download the ZIP again and copy its contents over your `mogstocker` folder, replacing the files. The
ZIP holds none of your own files (your lists, switches, timers and logs: see "YOUR" in section 9), so they are kept.
Then `//lua reload mogstocker`.

**Reporting a problem:** run `//ms chatlog on`, do what went wrong again, then send
`addons/mogstocker/chat.log`, or open an issue on the GitHub page (**Issues** tab). Copy any red Windower error line
in full: it names the file and line.

The game-style window needs a DLL that is not in the download (see `plugin/README.md`); without it, `//ms ui` opens
the plain window instead, which does the same things.

### Checklist

- [ ] Put all files in `Windower4/addons/mogstocker/`, folders included (see section 9).
- [ ] Upgrading from the old `restock` folder? Copy `stock.lua`, `gems.lua`, `delves.lua`, `unm_ids.lua` and
      `data/settings.xml` from `addons/restock/` into `addons/mogstocker/`, then delete the old folder and run
      `//lua unload restock` so only one copy is loaded.
- [ ] In game: `//lua load mogstocker` (add `lua load mogstocker` to `init.txt` to load it automatically).
- [ ] `//ms check` → should say *All names resolve.*
- [ ] `//ms gem verify` → should say *Slots match the recordings.*
- [ ] `//ms delve verify` → should say *Matches the recorded trades.*
- [ ] `//ms ui` opens the window: switch on what you want fetched (see 6.12). Or use the commands: `//ms add ...`, `//ms gem add ...`, `//ms delve add ...`

Chat messages from the addon start with `[Mog Stocker]`. Short command: `//ms` (also `//mogstocker`; the old `//rs` and `//restock` still work).

---

### What it can spend

**Nothing is spent, traded or handed over until you switch it on.** The first time you load it, the addon shows this
list in chat and opens the window. `//ms setup` shows it again at any time.

| Switch | What it costs you | At the start |
|---|---|---|
| `moglophone2` | 3,000 Odyssey segments each, up to 3 | off |
| `wildskeeper` | 7,500 to 30,000 bayld per item, up to 6 items | off |
| `sinister` | 5,000 bayld | off |
| `delve` | a Yggrete rock per planchette | off |
| `deposit` | stores every seal and crest you carry with Shami | off |
| `voucher_buy` | 100,000 gil each, up to 5 a month (500,000 gil) | off |
| `vouchers` | stores every Silver Voucher you carry with Greyson | off |
| `venus_orb` | 10 stored Silver Vouchers each time you have no Venus Orb | off |
| `other_bags` | nothing by itself: it moves items from your satchel, sack and case into your inventory for the Geas Fete and Abyssea trades you switched on | off |
| `abyssea_pop` | the pop items of each Abyssea monster you ticked; it appears at once | off |
| `geas_trade` | the items for each Geas Fete monster you ticked | off |
| `radialens` | 10,000 silt each time you have none | off |
| `spent_orbs` | your spent Mars or Venus Orb, for a random item | off |
| `vagary_pearl` | a Befouled Water, when you hold no prototype sigil pearl | off |
| `nyzul`, `neo_nyzul` | your Imperial Army I.D. tag | off |
| `curio` | gil, for the items on your list | off |
| `gems` | merit points | on, but buys nothing until you pick a gem |
| `orbs` | stored seals | on, but buys nothing until you pick an orb |
| `moglophone`, `canteen`, `assault`, `limbus` | free | on |

Switch one on with `//ms toggle wildskeeper on`, or click it in the window. Upgrading from before 0.3.0? Your switches
stay exactly as they were. If the switches file is ever damaged, everything in the "off" rows goes back to off.

---

## 3. Cheat sheet

```
 WHAT COSTS WHAT     //ms setup     (what is free, what spends, what is on)
 THE WINDOW          //ms ui        (click to switch things on and off)
 ON / OFF            //ms on        //ms off
 WHY NOTHING?        //ms why       (explains what it sees near each NPC)
 TRY AGAIN NOW       //ms now       (clears wait timers and any pause)
 CONTINUE            //ms resume    (after a pause, e.g. a full bag)

 CURIO STOCK         //ms add Grape Daifuku 2     (keep 2 stacks)
                     //ms remove Grape Daifuku
                     //ms list
 PHANTOM GEMS        //ms gem add avatar      //ms gem list
 DELVE               //ms delve add celadon   //ms delve list
 UNITY NMs           //ms unm status     //ms unm mode zone
 TIMERS              //ms timer                    (Moglophone / canteen cooldowns)
 SHAMI ORBS         //ms orb add atropos    //ms orb seals
 RECORD AN NPC       //ms record  ...do it by hand...  //ms record off
```

---

## 4. How a visit works

```
 idle? ──► NPC in range? ──► something needed? ──► wait timer over? ──► GO
  │            │                   │                     │
  │            │                   │                     └─ same job is retried at most every 15 min
  │            │                   └─ you already hold it / you have enough → nothing happens
  │            └─ 5.5 yalms (Unity junctions: 30)
  └─ not fighting, not in a cutscene, not in the Mog House, not recording, not paused,
     no game menu open, not typing in chat
```

When it acts you get a message such as *"Requesting Moglophone from ???. Hold still for a moment."* Trades and requests stop auto-run, but they can't freeze your keyboard, so please stand still for a second or two.

Afterwards it says how it went, from your key item list: *"Got Macabre simulacrum."* (or *"Got Moglophone II (2 of 3)."*), or *"… did not arrive"* if nothing came within about 8 seconds. One visit finishes completely, result included, before the next one starts.

Jobs with nothing recorded wait an hour before trying again, so they never spam.

**Every approach is a fresh check.** The 15-minute wait only stops it asking again while you stand next to the NPC. Walk away and come back (or finish a fight beside it) and everything it provides is checked again straight away, so a phantom gem used up in a fight is replaced at your next visit.

---

## 5. NPC reference

| NPC | Zone | Notes |
|---|---|---|
| Curio Vendor Moogle | Port Windurst · Port Bastok · Port San d'Oria | 193 known items in 4 menu categories; what you are offered can depend on your progress |
| Pilgrim Moogle | Rabao | Shows as **`???`** until examined; addon matches both names |
| Incantrix | Reisenjima | |
| Malobra | Ra'Kaznar Inner Court | |
| Rytaal | Aht Urhgan Whitegate | Keeps up to 4 tags and restocks quickly, so no timer |
| Sorrowful Sage | Aht Urhgan Whitegate | Takes an I.D. tag for Nyzul Isle orders; the mode is picked in his menu |
| Shami | Port Jeuno (H-8) | 4 of the 15 orb choices were recorded and 2 more seen working (Sky, Microcosmic); the rest follow the same order |
| Affi | Escha - Zi'Tah (F-10) | Geas Fete key items and the Radialens |
| Dremi | Escha - Ru'Aun (H-11) | Geas Fete key items and the Radialens |
| Shiftrix | Reisenjima (F-12) | Geas Fete key items and the Radialens |
| Greyson | Lower Jeuno (G-11) | Vouchers you buy go straight into his store |
| Dimmian | Eastern Adoulin | One menu pick restocks every missing Wildskeeper item |
| Trisvain | Northern San d'Oria | Phantom gems |
| Raving Opossum | Port Bastok | Phantom gems |
| Mimble-Pimble | Port Windurst | Phantom gems |
| Anomaly Expert | Eastern Adoulin | Delve planchettes |

The 6 Wildskeeper items: Brier-proof net, Compass of transference, Magma mitigation set, Resurrection retardant axe, Insulator tablet, Anti-glaciation gear.

---

## 6. Feature guides

### 6.1 Curio shop (your stock list)

You choose items and how many **stacks** to keep. The addon counts what you hold (inventory only by default), buys the shortfall, and gets it from the right menu category by itself.

```
 //ms add Silent Oil 1        keep 1 stack
 //ms add Grape Daifuku 2     keep 2 stacks
 //ms list                    shows your list
 //ms remove Silent Oil
```

Rules, in order:
1. **Shortfall** = (stacks × stack size) − what you hold.
2. **Gil caps the order** (items are handled alphabetically); anything left out is listed as skipped.
3. **Inventory space check.** If the order needs more free slots than you have, the **whole order is cancelled and the addon pauses**. Make room, then `//ms resume`.
4. Items not sold at the Curio Moogle are skipped with "(not sold here)".
5. **Which submenus are covered.** The Curio Moogle's menu has more submenus than the four the addon knows (menu choices 1 to 4: the everyday supplies such as medicine, ammo and food). The rest, such as keys, are items you buy rarely or once, so they are not in the catalog yet; an item from one of those shows as "not sold here" until that submenu is recorded. All Curio Moogles are expected to stock the same items.

### 6.2 Odyssey key items

At the Pilgrim Moogle it takes the free **Moglophone** if you hold none. **Moglophone II** costs 3,000 segments each, so it is off until you run `//ms toggle moglophone2 on`; then it keeps 3. When a purchase works and you are still short, it immediately buys the next one. Out of segments? The attempt just fails and tries again in 15 minutes.

### 6.3 Phantom gems

```
 //ms gem add stellar       add by any part of the name
 //ms gem list              shows held / missing, in priority order
 //ms gem remove stellar
 //ms gem known             all 24 gems: menu slot and merit cost
 //ms gem verify            safety check on the gem table
```

- Gems are bought in the order of your list, one per visit, at any of the three gem NPCs.
- **The 24 gems** the three NPCs sell come from a table in `gem_data.lua`: each gem's menu slot, key item and merit cost (10, 15 or 20). The menu is **not** in key item id order (Stellar Fulcrum comes before Celestial Nexus), so slots are taken from the table as given. Wyrm God and Orb of Radiance gems are not sold here.
- **Merit check:** when the NPC's menu opens, the addon reads your merit points from it and will not try a gem you cannot afford. It says so (*Not enough merit points for X (have N, need M)*) and moves on.
- **Safety check:** gem buying stays **off** unless the two recorded purchases (Avatar = slot 14, Feared One = slot 18) sit at those slots in the table. `//ms gem verify` also checks the table itself.
- Gems at slots 15, 16 and 17 are skipped for now, because where the menu's page break falls (somewhere from slot 15 to 18) is not confirmed yet. Every other gem works.

### 6.4 Delve planchettes

```
 //ms delve add celadon     colors: Alizarin Zaffre Celadon Russet Phlox Aster
 //ms delve list            held / missing and how many rocks you carry
 //ms delve remove celadon
 //ms delve verify          shows the rock and key item found for every color
```

Off until you run `//ms toggle delve on`. Within range of the Anomaly Expert it trades **one Yggrete rock** for each listed color whose planchette you lack. You get an echo first. Trading stays off unless the rocks and planchettes it finds match the two recorded trades.

### 6.5 Unity NM objectives (Records of Eminence)

Objectives can be set from anywhere in the game; the zone and the junction only decide **when** the addon acts.

```
 you walk up to an Ethereal Junction  ──►  the Unity NMs of THIS zone are set
 (within 30 yalms, default mode)            (for example Emperor Arthro in Jugner Forest)
                      │
 you zone out         ▼
 ──────────────►  those objectives are cancelled again, so the 30 slots stay free
```

```
 //ms unm learn Emperor Arthro     only if an id is ever wrong: set that objective by hand once
 //ms unm status                   mode, objectives, nearby junctions and NPCs
 //ms unm here                     Unity NMs in your current zone
 //ms unm find arthro              search by NM or zone (shows the objective id)
 //ms unm set Emperor Arthro       set one now        //ms unm unset ...  cancel one
 //ms unm mode junction            junction (default) | zone | off
 //ms unm cleanup on               after you zone, cancel what the addon set (default)
 //ms unm cleanup all              ...or any Unity NM objective outside this zone
 //ms unm cleanup off
 //ms unm check                    confirms every zone name resolves
```

- **All 56 objective ids are built in**, so every Unity NM in the zone you are in is handled. `unm learn` is only for overriding an id.
- **junction mode:** acts when you are within 30 yalms of an *Ethereal Junction*. **zone mode:** acts anywhere in the zone.
- It never goes past **30 objectives**; if full it tells you instead.
- **Cleanup** runs a few seconds after you zone, and once after you log in. By default it only cancels objectives the addon itself set (remembered in `unm_active.lua`, so a reload or relog does not lose track). `cleanup all` also cancels any other Unity NM objective that does not belong to your current zone, including ones you set by hand.
- `//ms unm here` also shows each NM's **Unity Warp** square, the staging area a 100-accolade warp drops you in. The fight itself still starts at a junction.
- Accolades are only spent when you actually spawn the NM at a junction.

### 6.6 Cooldown timers (Moglophone and Mystical canteen)

Both come back **21 hours** after you collect them, and you can hold only one of each.

```
 Pilgrim Moogle   holds 1 Moglophone      ──  1 timer
 Incantrix        holds up to 3 canteens  ──  each one has its own 21-hour timer,
                                              starting when you take it
```

- **It waits:** while the timer runs the addon does not ask the NPC, so it never makes a pointless trip.
- **It learns by watching:** whenever your held count goes up (the addon did it, or you did it by hand), it records the time per character in `timers.lua`.
- **It reminds you:** when a timer finishes you get *"Moglophone is ready to collect from Pilgrim Moogle (Rabao)"*, either at that moment if you are online, or shortly after you log in. You are only reminded if you currently hold none, and only for items it has seen you collect at least once.
- **Check or fix it:**

```
 //ms timer                       how many are ready, and when the next one returns
 //ms timer set canteen 3.5 10    two canteens in use: ready in 3.5 h and 10 h
 //ms timer set moglophone 6      ready in 6 hours
 //ms timer clear canteen         mark as ready
```

- **Incantrix's menu may report the count.** Her menu data held 7 with all three canteens ready and 3 at an earlier visit, which looks like a bit mask of the canteens ready. `//ms timer` shows the last reading as *unconfirmed*; it is not used to decide anything yet.
- **Collections are only noticed from a settled key item list.** For 20 seconds after the addon loads, you log in or you zone, no collection is inferred, because the list can still be filling in then. After a request it waits up to 8 seconds for the key item to appear before deciding it did not arrive.
- **Otherwise an estimate:** it does not read the time or the count from the NPC. If a request comes back empty it assumes you are still on cooldown, waits an hour and tells you. `//ms timer set` corrects it if you know the real time left.
- **For me to improve this:** each visit to these two NPCs appends the NPC's menu data and your held count to `visits.log`. Sharing that file (at a few different states: nothing taken, one taken, three taken) would show whether the NPC reports its stored count or time left directly.

### 6.7 Shami: seals and orbs

Shami stores your Beastmen's Seals, Kindred's Seals and the three kinds of crest, and sells battlefield orbs for them.

```
 you walk up to Shami ──► seals / crests in your bag, and `deposit` switched on? ──► deposits them (up to 8 stacks per trade)
                     └──► a listed orb missing and affordable? ──► buys it
```

```
 //ms orb add atropos     keep an Atropos Orb (any part of the name)
 //ms orb list            your list: held / missing, plus the stored balances
 //ms orb remove atropos
 //ms orb known           all 15 orbs with their menu choice and cost
 //ms orb seals           the stored balances last read from Shami
 //ms orb verify          checks the seal and orb names resolve
```

- **Deposits are automatic** and cover every seal and crest in your inventory. If you carry more than 8 stacks, it goes again until they are all in.
- **Stored balances are read from Shami's menu** each visit, so the addon knows what you can afford. It will not try an orb you cannot pay for, and says so.
- **Orbs are one at a time** (Rare/Ex): an orb you already hold is skipped.
- **Costs:** Cloudy 20, Sky 30, Star 40, Comet 50, Moon 60 Beastmen's Seals · Atropos, Clotho, Lachesis 30 and Themis 99 Kindred's Seals · Phobos 30 and Deimos 50 Kindred's Crests · Zelos 30 and Bia 50 High Kindred's Crests · Microcosmic 10 and Macrocosmic 20 Sacred Kindred's Crests.
- **What was actually recorded:** four purchases (Cloudy, Atropos, Phobos and Macrocosmic), each of which lowered exactly the expected balance. The other orbs follow the same menu order but are not confirmed yet.

#### Greyson: Silver Vouchers and spent orbs

```
 you walk up to Greyson ──► `vouchers` on, Silver Vouchers in your bag? ──► hands them all over
                       ├──► `spent_orbs` on, Mars or Venus Orb in your bag? ──► offers it once
                       ├──► `voucher_buy` on, fewer than 5 bought this month? ──► buys them, one at a time
                       └──► `venus_orb` on, no Venus Orb held, 10 vouchers stored? ──► gets a Venus Orb
```

- **All four start off.** Switch on what you want: `//ms toggle voucher_buy on`, `vouchers`, `spent_orbs`, `venus_orb`, or in the window.
- **Buying** reads how many you bought this month from his menu, checks your gil after each one, and stops at 5 or when
  you have less than 100,000 gil. After the fifth it does not ask again until the month changes in Japan.
- **Spent orbs:** the game data does not show whether an orb is spent, so the addon offers it once each time you enter the
  zone. He refuses a fresh one and you keep it.
- **One of each orb at a time,** spent or fresh, in any bag. So a new Venus Orb is bought only after he has taken the spent one; a
  Mars Orb you hold does not matter.
- **Mars Orbs** (6 vouchers) are not bought yet: that menu choice needs a recording.

### 6.8 Limbus `???` NPCs (Apollyon and Temenos)

Each `???` gives you a **code item once a real-life week** (Apollyon Code or Temenos Code), and you can hold only one at a time.

```
 you walk within 6 yalms of a "???" ──► already holding the code?        ──► skip
                                     └─► received one in the last 7 days? ──► skip
                                     └─► otherwise: click it once
                                              │
                                              ├─ code arrives ──► remembered for a week
                                              └─ nothing comes ──► probably clicked already this week; retry in 1 hour
```

- It checks for the item before clicking, and records per character and per zone when the code was last received (`limbus.lua`).
- It clicks as you pass and does not stop you. If a menu opens in reply, it is closed with option 0; anything else the NPC does is left to the game.
- `//ms click` shows, for each zone, when the code was last received and when the next click is due. `//ms click on|off` turns it on or off.
- If the item name does not resolve in the game's data, it says so and limits itself by time only (one click a week).
- **Only the click itself was recorded**, not the NPC's reply. If something unexpected happens, `//ms record` a click by hand (record mode now keeps NPC event packets).

### 6.9 Assault: I.D. tags and Nyzul Isle orders (Aht Urhgan Whitegate)

- **Rytaal** hands out the Imperial Army I.D. tag. The addon fetches one whenever you hold none (switch `assault`). He keeps up to four, so there is no timer.
- **Sorrowful Sage** exchanges a tag for the **Nyzul Isle Assault orders**. Pick the mode with one of two switches, **Nyzul Isle** (`nyzul`) or **Neo Nyzul Isle** (`neo_nyzul`). Both start **off**, and only one can be on: turning one on turns the other off.
- Both modes give the same key item, so the addon cannot tell which mode orders you already hold are for. It asks the Sage only when you hold **no orders** and **do** hold a tag. To switch modes while holding orders, get the new ones by hand once.
- After the Sage takes your tag, Rytaal gives you a new one the next time you pass him.

```
 //ms toggle nyzul on        Nyzul Isle orders (turns Neo Nyzul Isle off)
 //ms toggle neo_nyzul on    Neo Nyzul Isle orders (turns Nyzul Isle off)
 //ms toggle nyzul off
```

### 6.10 Ambuscade primers (Records of Eminence)

Ambuscade needs a primer key item (Volume One or Two) on every party member, and a primer comes from a Records of
Eminence objective: defeat experience-yielding monsters of one kind (Vol. 1, objective 3998; Vol. 2, objective 3999).
The target can change with a version update, so the window names the current one, for example *(Target: Mamool Ja)*. You can hold one of each, and a primer is used up when you win an Ambuscade.

- Switch on **Ambuscade Primer Vol. 1** (`primer1`) and/or **Vol. 2** (`primer2`); both start **off**.
- While a switch is on and you hold no primer of that volume, the addon sets its objective (anywhere, any zone). You
  still have to defeat the monsters; the primer arrives when the objective completes.
- If the game does not accept the objective after three tries (for example before Ambuscade is unlocked with
  Gorpa-Masorpa in Mhaura), it says so once and tries only every 30 minutes.
- Each objective takes one of your 30 Records of Eminence slots; with all 30 in use it waits and says so.

```
 //ms toggle primer1 on       keep the Vol. 1 objective set
 //ms toggle primer2 on       keep the Vol. 2 objective set
```

### 6.11 Peculiar Foes (Records of Eminence)

Fifteen NMs, one per zone, under *Other > RoE Quests 4*. The objective has to be set before the footprints will spawn
the NM, and each win gives a Silver A.M.A.N. Voucher. Each can be done **once per version update**.

```
 you enter one of the 15 zones ──► the objective is set ──► you examine the footprints and win
                                          │
                                          └─ you leave without winning ──► the objective is cleared
```

- On from the start. It sets the objective only; spawning and fighting the NM is up to you.
- **What is left this update:** click `[+] list` on the Peculiar Foes row of the window, or type `//ms foes`. Still to do
  comes first. The addon ticks one off when you win it, or when the game refuses to set it. A `?` means the game has you
  down as having done it before, perhaps this update and perhaps an earlier one.
- **List wrong?** Click an entry in the window, or use `//ms foes done XI` / `//ms foes todo XI`. The list starts over by
  itself after a version update, the first time the game accepts one you had already won (or `//ms foes todo all`).
- It only clears objectives it set itself, not ones you set by hand (remembered in `foes_active.lua`).
- The objective takes one of your 30 Records of Eminence slots; with all 30 in use it waits and says so.

```
 //ms foes                    what is still to do, with zone and map square
 //ms foes done XI            tick one off by hand    //ms foes todo XI   put it back
 //ms toggle foes off         leave these objectives alone
```

### 6.12 The window (`//ms ui`)

A clickable window with two tabs. Everything in it edits the same lists and switches the commands do, so you can mix both.

```
 ┌──────────────────────────────────────────────────────────────────┐
 │ MOG STOCKER   [*Automation*] [ Curio shop ]   [Close]            │
 │ Click a row to switch it on or off.                              │
 │ FREE: done automatically when you are near                       │
 │ [x] Moglophone: Pilgrim Moogle, Rabao (every 21 h)               │
 │ [x] Mystical canteen: Incantrix, Reisenjima (3 stored)           │
 │ COSTS SOMETHING: only what you switch on                         │
 │ [ ] Wildskeeper items, Dimmian (up to 30,000 bayld each)         │
 │ [ ] Delve planchettes (trades a rock)   (6 chosen)  [+] choose   │
 │ [x] Phantom gems (merit points)         (0 chosen)  [+] choose   │
 │ ...                                                              │
 └──────────────────────────────────────────────────────────────────┘
```

**Automation tab**
- One row per automatic job: click it to switch it on or off. **What is free starts on; what costs something starts off** and says what it costs (see *What it can spend* in section 2). Only one of the two Nyzul Isle rows can be on at a time. The two Ambuscade primer rows also start off.
- **Delve, phantom gems and Shami orbs** have a master switch and a list you open with `[+] choose`. Delve starts with all six colors chosen; the gem and orb lists start empty, because they spend merit points and seals.
- **Unity NM objectives:** choose `junction`, `zone` or `off`, and whether to cancel them after you zone.
- **Peculiar Foes:** one switch, on by default, and `[+] list` shows which are still to do.

**Geas Fete and Abyssea tabs:** see 6.13 and 6.14.

**Curio shop tab**
- The master switch at the top is **off by default**: turn it on when you want shopping.
- Pick one of the four menu categories, then **scroll** through its items with the mouse wheel or the bar on the right. Click an item to start keeping it stocked, and use `[-]` and `[+]` to set how many **stacks** to hold (each stack is the item's full stack size). Taking an item down to 0 removes it.
- Each row shows the item's price. The same list is what `//ms add` and `//ms list` use.

**Moving, scrolling and resizing**

```
 drag here to MOVE the window ─►  MOG STOCKER [Main] [Curio] [Geas Fete] [Abyssea]  [Close]
                                  Rows 1-18 of 41  [Page up] [Page down]  or use the wheel
                                  [x] Moglophone ...                                ^   click: up
                                  [x] Mystical canteen ...                          #   drag the # to scroll
                                  ...                                               :   click the track to page
                                  Drag the corner to resize:               [<=>] ◄──  v   click: down
                                                                          drag this to RESIZE
```

- **Move:** drag the title bar (the top row, away from the buttons). The position is saved.
- **Scroll:** the mouse wheel over the window, `[Page up]` and `[Page down]` under the tabs, or the bar down the right edge: arrows step, the track pages, and the `#` thumb can be dragged.
- **Resize:** drag the `[<=>]` grip in the bottom-right corner. It changes how many rows and characters the window shows (6 to 40 rows, 66 to 130 characters) and is saved too.
- **Tabs:** Main (the switches), Curio (the shop list), Geas Fete (6.13) and Abyssea (6.14).
- `//ms ui` opens or closes it, and `//ms ui pos 300 200` sets the position by number.
- Clicks on the window do not reach the game.
- The window is optional: if it fails to load, the automation still runs, and `//ms ui` says why.

**Every window row has a command**

The window and the commands change the same switches and lists, and the window redraws after any command, so you can use either.

| In the window | Same thing from chat |
|---|---|
| Top row: automation on / off | `//ms on`, `//ms off` |
| `[Resume]` (shown when paused) | `//ms resume` |
| A key item row (Moglophone, canteen, Sinister Reign, Wildskeeper, Assault, Nyzul Isle, Neo Nyzul Isle, Ambuscade primers, Peculiar Foes, Shami deposit, Limbus, Curio shop) | `//ms toggle <name> on\|off`, with `//ms toggle` listing the names |
| Delve colors | `//ms delve add <color>`, `//ms delve remove <color>` |
| Phantom gems | `//ms gem add <name>`, `//ms gem remove <name>` |
| Shami orbs | `//ms orb add <name>`, `//ms orb remove <name>` |
| Unity NM `junction` / `zone` / `off`, and the cleanup tick | `//ms unm mode <mode>`, `//ms unm cleanup on\|all\|off` |
| Abyssea: a monster's tick, `[all]`, `[none]` | `//ms abyssea add <name, zone or all>`, `//ms abyssea remove …` |
| Geas Fete: a monster's tick, `[all]`, `[none]` | `//ms geas add <name, zone or all>`, `//ms geas remove …` |
| Curio shop: item rows with `[-]` `[+]` | `//ms add <item> <stacks>`, `//ms remove <item>` |
| The Curio shop's own switch (off by default) | `//ms toggle curio on` |

**Two looks, one window**

```
 plain window (default)                        game-style window (needs one build step)
 ┌─ drawn with Windower's text objects          ┌─ drawn by the nui library with the game's own
 │  monospace rows, text scroll bar             │  window frame, in the style you chose in the
 │  works with nothing extra                    │  game, and the game's own font, with a smooth
 └─ stutters a little less after the fixes      └─ scroll bar; drag and resize cost almost nothing
```

- Both show the same rows and do the same things; only the drawing differs.
- `//ms ui` uses the game-style window if `libs\_mogstocker.dll` is built and loads, and the plain one otherwise.
- **To build the DLL** see `plugin/README.md`: install a 32-bit MinGW (MSYS2 on Windows, `g++-mingw-w64-i686` on
  Linux), run `plugin\build.bat` or `sh plugin/build.sh`, put the result in `libs\`, reload the addon.
- Click a tab, a `[ ]` tick, a `[+]` or any word of a row to use it; drag the top edge, or any gap in the two rows at
  the top, to move the window, and the three steps in the bottom-right corner to resize it; the wheel, the bar, or `[Page up]` / `[Page down]` to scroll.
- `//ms ui status` says which window is in use and why; `//ms ui backend texts` forces the plain one.
- The game-style window is sized in pixels (`ui_w`, `ui_h`); the plain one in rows and characters.

### 6.13 Geas Fete

84 monsters in Escha - Zi'Tah, Escha - Ru'Aun and Reisenjima are popped with a key item that Affi, Dremi or Shiftrix gives
for traded items. Tick the ones you farm in the Geas Fete tab (one by one, a tier, or a whole zone) and it shows, for each:

- **key item held**, **ready to trade** (the items are in your inventory), or what is still missing. A monster you ticked lists
  every item with how many you have; the others name the first missing one, as `Ayapec's Shell 4 of 5` (you have 4, it takes 5), and how many more kinds;
- for Tier I, the zone's shared items: any one set gives any of its twelve monsters, and you choose which;
- whether you hold a lens. Everyone in the party needs one to pop a monster.

| Lens | Price | Lasts |
|---|---|---|
| Tribulens | from 1,000 silt, rising with each one you buy and falling again after 30 minutes | one pop |
| Radialens | 10,000 silt | one hour of pops; lost when you leave the zone or log out |

**Automatic trades** (`//ms toggle geas_trade on`, off by default): walk up to the NPC and the addon trades for the monsters
you ticked, from the top of the list down. It skips key items you already hold, hands over exactly what one takes, and
checks that the key item arrived. If the NPC does not answer, it tries once more; after that, that monster is left alone for 15 minutes or until you zone.

- **It uses up the items.** For Tier I that is the first shared set it finds in your inventory, in the order the tab lists
  them, so move a Holy Sword or ingots you want to keep to another bag.
- **Radialens** (`//ms toggle radialens on`, off by default): each of the three sells you one whenever you have none, for 10,000 silt
  each time. Zoning ends it, so every return to them buys another.

| | Affi | Dremi | Shiftrix |
|---|---|---|---|
| Tier I (you choose the monster) | ✅ recorded for the first and last of twelve; the others follow the same order | ✅ recorded for four of twelve; the others follow the same order | ✅ done by the addon in the game (Golden Kist) |
| Zi'Tah Tier II (shared between three) | ✅ recorded for Ionos, Sensual Sandy and Umdhlebi; the others follow the same order | | |
| Everything else (key item at once) | ✅ seen for Pazuzu and Shockmaw | not recorded; same kind of trade | not recorded; same kind of trade |
| Radialens | ✅ bought by the addon in the game | ✅ recorded | ✅ bought by the addon in the game |
| Tribulens | by hand | by hand | by hand |

"By hand" means the NPC's menu has not been recorded; the window marks those tiers. The recipes come from BG Wiki and four
other addons that were compared with each other (see `geas_data.lua`).

### 6.14 Abyssea pops

103 monsters in the nine Abyssea zones are popped by trading one to three items to a `???`. The Abyssea tab lists them by
zone with their map square, shows which you can pop with the items in your inventory, and lets you tick the ones you want.
Under a monster that takes several items, each item has its own line: `have` or `need`.
A `*` means you already hold the key item that monster gives.

- **By hand:** stand at the `???` and type `//ms pop` (or put it on a macro). It works out which monster the `???` belongs to
  from its position, checks that you have the items, and trades them. `//ms pop <name>` is for a `???` it does not recognize.
- **By itself:** `//ms toggle abyssea_pop on` (off by default). It then pops a ticked monster when you walk up to its `???`
  with the items. Once per visit: it does not pop there again until you have walked 20 yalms away. It waits while you
  are weakened, fighting, in a menu or typing.
- **The monster appears at once**, so be ready before you walk up.
- It says "Popped" once the monster is there or the items have left your inventory. If neither happens within a minute it
  says it could not confirm the pop. Every pop is written to `pops.log`.
- Monsters popped with key items are left out on purpose: that is already one click at the `???`.

### 6.15 Items in your other bags

The game only trades from your main inventory. With **Use items from my other bags** on (`//ms toggle other_bags on`, off by
default; also in the Geas Fete and Abyssea tabs) the addon first moves what a trade is short of out of your **sack, satchel
or case**, and only that much: 4 shells in your inventory and 12 in your sack means 1 is moved.

- The two tabs always show where items are, also with the switch off: `Riftborn Boulder 0 of 5 (+258)` means 258 in those bags,
  and a ticked monster names the bag. With the switch on such a monster counts as ready.
- It needs a free inventory slot for each stack it moves. Without room it says so and moves nothing.
- If the items have not arrived after a few seconds, nothing is traded.
- Safe, storage and locker only open in a Mog House, and wardrobes hold gear: none of them is used.
- **With addons that sort your bags (Steward and the like):** for Geas Fete and Abyssea, whether the switch is on or off, no trade
  starts until nothing else has moved an item for 3 seconds, and during a trade another addon cannot put that trade's items
  away (it can again as soon as the trade is over). What you move by hand is never blocked.
- It is for Geas Fete and Abyssea only. Everything else still trades from your inventory.

---

## 7. Every command

| Command | What it does |
|---|---|
| `//ms on` / `off` | Turn automation on or off (saved) |
| `//ms resume` | Un-pause after a "make room" pause |
| `//ms now` | Clear retry timers and any pause |
| `//ms setup` | What is free, what costs something, and which of it is on |
| `//ms reset` | Stuck in a conversation? Cancels the visit and frees your character |
| `//ms status` | Zone, status, enabled / paused / recording |
| `//ms why` | For each NPC in this zone: found? distance? job needed? wait left? |
| `//ms check` | Confirms key item, item and gem names resolve |
| `//ms selftest` | Checks every name, id, zone and recorded step in the tables against the game's own data. Run it after an update |
| `//ms ki <text>` | Lists held key items matching the text, with ids |
| `//ms record` / `record off` | Start / stop logging packets (pauses automation) |
| `//ms chatlog on` / `off` | Also write every Mog Stocker chat line, and each `//ms` command typed, to `chat.log` (saved; no argument: show whether it is on) |
| `//ms stock add <item> <stacks>` | Curio stock list (also `//ms add`) |
| `//ms stock remove <item>` | (also `//ms remove`) |
| `//ms stock list` | (also `//ms list`) |
| `//ms gem add / remove <text>` | Phantom gem list |
| `//ms gem list / known / verify` | Show list · all gems and slots · safety check |
| `//ms delve add / remove <color>` | Delve color list |
| `//ms delve list / verify` | Show list · safety check |
| `//ms unm here / find / status / check` | Unity NM info |
| `//ms unm set / unset <name>` | Set or cancel one objective now |
| `//ms unm learn <name>` | Override an NM's objective id by setting it by hand once |
| `//ms unm mode off\|junction\|zone` | When objectives are set |
| `//ms unm cleanup on\|all\|off` | After you zone: cancel what it set · any Unity NM objective outside the zone · nothing |
| `//ms foes` | Peculiar Foes still to do this version update: zone, map square, set or not |
| `//ms pop` | Abyssea: trade the items for the monster whose `???` you are at |
| `//ms abyssea` | Abyssea: what you can pop with the items you carry, and the monsters you picked |
| `//ms abyssea add / remove <name>` | Pick or drop monsters: part of a name, a zone, or `all` |
| `//ms geas` | Geas Fete: the monsters you picked, and what each key item still needs |
| `//ms geas add / remove <name>` | Pick or drop monsters: part of a name, a zone, or `all` |
| `//ms foes done / todo <number>` | Correct that list by hand (`all` works too) |
| `//ms orb add / remove <name>` | Shami orb list |
| `//ms orb list / known / seals / verify` | Show list and balances · all orbs · stored balances · name check |
| `//ms click on\|off` | Turn the Limbus `???` clicking on or off (the window's Limbus row; no argument: show what it clicks) |
| `//ms toggle` / `toggle <name> on\|off` | List every on/off switch the window has, or set one by name (`nyzul` and `neo_nyzul` turn each other off) |
| `//ms ui` | Open or close the clickable window (`ui on`, `ui off`, `ui pos <x> <y>`) |
| `//ms ui status` / `ui backend auto\|texts` | Which window is in use and why · choose the game-style or the plain window |
| `//ms timer` | Moglophone and canteen timers: how many are ready, when the next returns |
| `//ms timer set <moglophone\|canteen> <hours> …` | Correct a timer (one number per charge in use) |
| `//ms timer clear <moglophone\|canteen>` | Mark it as ready |

---

## 8. Settings

Saved in `addons/mogstocker/data/settings.xml` (change a few with the commands above; edit the rest by hand while the game is closed).

| Setting | Default | Meaning |
|---|---|---|
| `enabled` | true | Master switch (`//ms on/off`) |
| `range` | 5.5 | Yalms from an NPC before it acts |
| `retry` | 900 | Seconds before the same job is retried |
| `step_delay` | 0.7 | Seconds between menu button presses |
| `bags` | inventory | Bags counted toward your stock (0 inventory, 5 satchel, 6 sack, 7 case) |
| `unm_mode` | junction | `off` · `junction` · `zone` |
| `unm_range` | 30 | Yalms from an Ethereal Junction |
| `unm_cleanup` | true | Cancel objectives the addon set when you leave |
| `unm_cleanup_all` | false | Also cancel Unity NM objectives you set by hand for other zones |
| `ui_x`, `ui_y` | 200, 150 | Where the window sits on screen (drag it, or `//ms ui pos`) |
| `ui_rows`, `ui_cols` | 18, 66 | The plain window's size: rows of text and characters per row (drag the corner grip) |
| `ui_w`, `ui_h` | 520, 460 | The game-style window's size in pixels (drag the corner) |
| `ui_backend` | auto | `auto` uses the game-style window when its DLL is built; `texts` always uses the plain one |
| `chat_log` | false | Copy the addon's chat lines to `chat.log` (`//ms chatlog on/off`) |

---

## 9. Files

```
 addons/mogstocker/
 ├─ mogstocker.lua       the addon
 ├─ commands/            the //ms commands, in nine files (the addon needs this folder)
 ├─ npc_data.lua         which NPCs, zones, and menu steps
 ├─ DEVELOPING.md        notes for changing the code (limits, checks, how to add things)
 ├─ tools/preflight.py   static checks to run before a change is used
 ├─ tools/store_test.lua tests for the save/load helper (run by the preflight)
 ├─ tools/sim/           a stand-in for the game that runs the addon through scripted visits (run by the preflight)
 ├─ tools/replay.py      checks the data tables against your own recordings in recordings/ (run by the preflight)
 ├─ mogstocker_unm.lua   Unity NM objectives
 ├─ mogstocker_events.lua the game events: the once-a-second tick, packets, record mode
 ├─ jobs/                the NPC visits and each kind of job, in eight files (the addon needs this folder)
 ├─ mogstocker_store.lua reads and writes the YOUR files below
 ├─ mogstocker_rows.lua  what the window shows (shared by both looks)
 ├─ mogstocker_ui.lua    the plain window (Windower text objects)
 ├─ mogstocker_nui.lua   the game-style window (nui)
 ├─ plugin/              the native part: nui's source, the glue and the build scripts
 ├─ libs/_mogstocker.dll the built DLL (you build this; see plugin/README.md)
 ├─ curio_catalog.lua    193 Curio items: category, slot, price
 ├─ gem_data.lua         phantom gem menu layout
 ├─ delve_data.lua       Delve rock/planchette recordings
 ├─ orb_data.lua         Shami's orbs, costs and menu layout
 ├─ unm_data.lua         the 56 Unity NMs, with their objective ids
 ├─ spending.lua         what each switch can cost; those start switched off
 ├─ LICENSE              BSD 3-Clause
 ├─ roe_data.lua         Records of Eminence objectives kept set (the Ambuscade primers)
 ├─ abyssea_data.lua     the 103 Abyssea monsters popped with items: zone, map square and items
 ├─ geas_data.lua        the 84 Geas Fete monsters: key item and what is traded for it
 ├─ foes_data.lua        the 15 Peculiar Foes: objective id, zone, map square
 │
 ├─ stock.lua            YOUR Curio list        (created by //ms add)
 ├─ gems.lua             YOUR gem list          (created by //ms gem add)
 ├─ delves.lua           YOUR Delve colors      (created by //ms delve add)
 ├─ unm_ids.lua          YOUR objective-id overrides (optional; created by //ms unm learn)
 ├─ timers.lua           YOUR cooldown history  (created automatically)
 ├─ unm_active.lua       objectives the addon set, per character (created automatically)
 ├─ foes_active.lua      Peculiar Foes objectives the addon set, per character (created automatically)
 ├─ foes_done.lua        Peculiar Foes done this version update, per character (created automatically)
 ├─ pops.log             every Abyssea pop, with the position of its ???
 ├─ foes.log             wins, refusals and the game's completion flags (to learn what the flags mean)
 ├─ vouchers.lua         Silver Vouchers bought this month and stored, per character (created automatically)
 ├─ abyssea.lua          YOUR Abyssea monsters (created by the window or //ms abyssea add)
 ├─ geas.lua             YOUR Geas Fete monsters (created by the window or //ms geas add)
 ├─ orbs.lua             YOUR Shami orb list    (created by //ms orb add)
 ├─ limbus.lua           weekly Limbus code clicks, per character (created automatically)
 ├─ toggles.lua          YOUR on/off switches   (created by the window)
 ├─ record.log           packet log             (created by //ms record)
 ├─ chat.log             copy of the addon's chat lines (created by //ms chatlog on)
 ├─ visits.log           NPC menu data for timed key items (created automatically)
 └─ data/settings.xml    settings
```

The "YOUR" files are plain text. Back them up to keep your setup across a reinstall.

---

## 10. Recording a new NPC

This is how every NPC was added. Takes about a minute.

```
 1. //ms record                 automation pauses
 2. do the thing by hand        talk to the NPC, buy / exchange what you want, once
 3. //ms record off
 4. share addons/mogstocker/record.log
```

The log holds the exact menu choices and packets, which get turned into replay steps. If you also want the change in the key item list or shop contents, do the whole transaction while recording.

---

## 11. Messages you may see

| Message | Meaning | What to do |
|---|---|---|
| *X has nothing recorded yet for: …* | Steps for that NPC are missing | Record it (section 10) |
| *X is untested here: …* | Assumed to match a tested NPC | Just use it; record if it misbehaves |
| *No recorded menu steps for …* | Same, shown when it tried | Record it |
| *Order cancelled: needs N free slot(s), only M free* | Bag too full for the Curio order | Make room, `//ms resume` |
| *Gem slot numbers do not match the recordings* | Safety check failed | `//ms gem verify`, report the output |
| *Delve rocks and planchettes do not match…* | Safety check failed | `//ms delve verify`, report the output |
| *… is slot N, whose menu page is not confirmed yet* | Gem near a page boundary | Skipped on purpose |
| *All 30 Records of Eminence slots are in use* | No room to set an objective | Cancel some objectives |
| *Timed out waiting for …* | The NPC never opened its menu (15 s) | `//ms why`, try again |
| *Got X.* / *Got X (n of m).* | The key item arrived | Nothing |
| *X did not arrive. If this keeps happening, //ms record…* | The visit ran but the key item never showed up (about 8 s) | Once is fine (the NPC may be out of stock, or you lack the currency); if it repeats, record a visit by hand |
| *Not enough stored X for Y (have N, need M)* | Shami holds too few seals for that orb | Deposit more, or wait |
| *Deposit done.* / *The deposit does not seem to have gone through.* | Result of a Shami deposit | If it failed, `//ms record` a deposit |
| *The purchase did not go as recorded* | Greyson did not take exactly 100,000 gil | It stops buying; `//ms record` one purchase and share the log |
| *Got menu N from X but expected M* | The NPC opened an unexpected menu twice in a row | `//ms record` it and share the log |
| *Noted: X collected. That charge is back in 21 hours.* | A timed key item was collected | Nothing, it is tracked |
| *X is ready to collect from …* | A timer finished and you hold none | Go and collect it |
| *X was not received, so it is probably still on cooldown* | The NPC gave nothing | Waits an hour; `//ms timer set` if you know the time |
| *Unity NMs in <zone>: …* | You entered a zone with Unity NMs | Info only |

---

## 12. Troubleshooting

| Symptom | Try | Usual cause |
|---|---|---|
| Nothing happens | `//ms why` | Recording left on, paused, wrong NPC name, or too far away |
| "NOT FOUND" for an NPC | Read the nearby names it lists | The NPC has a different name (like `???`) |
| **Cannot move or talk after a visit** | `//ms reset` | The NPC's menu did not close. Cancels the visit, closes the conversation, and waits a minute before the next one |
| "No answer from … yet; asking again" | nothing | Lag. It asks up to three more times while you stand there |
| "… is equipped or in your bazaar" | take it out of the bazaar | Only free items are traded |
| Worked once, won't repeat | `//ms now` | The 15-minute wait timer |
| Gem not bought | `//ms gem verify`, `//ms gem list` | Safety check, a page-boundary slot (15-17), or not enough merits (it says so) |
| Nothing with Delve | `//ms delve verify`, `//ms delve list` | No rock in inventory, or you already hold that planchette |
| Objectives not set | `//ms unm status` | Not near a junction (in junction mode), mode is off, or 30 slots full |
| Says ready but nothing is received | `//ms timer` | The estimate is off; `//ms timer set <name> <hours>` |
| Log lines appear twice | `//lua list` | Addon loaded twice; `//lua unload mogstocker` then load once |
| Curio item skipped | read the "Skipped:" line | Not sold there, no price, or not enough gil |

---

## 13. Not done yet

- **Shami:** only four of the 15 orb choices were recorded; the others follow the same order but are unconfirmed. **Geas Fete:** some menus still need a recording (the table in 6.13).
- **Limbus `???` NPCs:** the NPC's reply to a click is not recorded; the addon only checks that the code item arrived.
- **To do:** set Records of Eminence objectives automatically for activities, such as Vagary, first-time Sortie rewards and the Aman monthlies. It reuses what the Unity NM feature already does (set and cancel an objective, learn its id by setting it once by hand), plus a table of which objectives go with which activity and when to set them.
- **Segments and bayld** are not read yet; a shortage means a harmless failed attempt. (Merit points for gems and the stored seals at Shami are read.)
- **Gem page size** is unconfirmed; gems at slots 15–17 are skipped.
- **Timer estimates:** the NPC's real remaining time and stored count are not read yet (see 6.6).
- Curio submenus beyond the first four (keys and similar) are not in the catalog.
- The window is a first version: it is untested in game, and some rows (such as sorting or searching the Curio items) are still plain.
- **The game-style window:** the DLL has been built (0.11.0) and the window passes a stand-in test outside the game (`tools/nui_test.lua`), but it has not been run in the game yet.

---

## License

Mog Stocker is copyright (c) 2026, RagnAsura, under the BSD 3-Clause License: use it, change it and share it, as long as
the copyright notice stays with it. It comes with no warranty. See [LICENSE](LICENSE). The nui library in `plugin/nui/`
is by jintawk, under its own BSD 3-Clause License (`plugin/nui/LICENSE`).
