# What other addons do: notes from their source code

Read 2026-12-15 from the code itself, not from forum posts or descriptions. These are **leads**: a menu option or id
here still needs one recording (`//ms record`) before Mog Stocker uses it. Learn the approach and write our own code;
anything copied would have to carry its author's licence notice.

| Source | Version read | Why it matters |
|---|---|---|
| `Windower/Lua`, `addons/temps` (Mojo) | `681f998` | Buys Escha temporary items and the lenses from Affi, Dremi, Shiftrix |
| `SvenBent/SirPopAlot` (DaneBlood) | `230140c` | Trades pop items for Abyssea, ZNM and Geas Fete |
| `AkadenTK/superwarp` (Akaden) | `7e31528` | The most careful handling of NPC menus, retries and stuck menus |
| `Icydeath/ffxi-addons`, `TradeNPC` | `815721e` | How a multi-item trade is built |
| `Steward` (Daviant), `sparks` (Langly) | player's own copies | Second sources for the tables below |

## Escha lenses (to-do: Radialens and Tribulens)

Menu 9701 at all three NPCs (zones 288, 289, 291). `temps` and `sparks` have the same options; one may have been taken
from the other, so this is not two independent confirmations.

| Key item | Id | Menu option |
|---|---|---|
| Tribulens | 2894 | 4 |
| Radialens | 3031 | 2308 |
| Mollifier | 3032 | 2564 |

`temps` sends the option with Automated Message = true, so the menu stays open, then closes it. It also reads the menu's
own parameters before buying: parameter 2 = silt held, parameter 3 = a bit mask of lenses held (bit 0 Tribulens, bit 9
Radialens, bit 10 Mollifier). Mog Stocker already keeps the menu parameters, so it could check silt first, as it does
merit points for gems.

**Confirmed by our own recording (Affi, 2026-12-16):** option 2308 for the Radialens, parameter 2 = silt (10,000 less
afterwards), and bit 9 of parameter 3 set by the purchase. Bit 0 was set with a Tribulens held. Option 4 is still unrecorded.

## Geas Fete pops (to-do: grisly trinkets)

`SirPopAlot` lists one recipe per pop key item. Of the recipes that could be compared automatically with `Steward`
(single item, count above one), 14 of 14 agree. Tier I takes any of several items; the NPC's menu then asks which pop.

| NPC | Tier II | Tier III |
|---|---|---|
| Affi | not compared | 5 Riftborn Boulder / Beitetsu / Pluton -> 2917 / 2918 / 2919 |
| Dremi | 5 of one NM material -> 2939 to 2944 | 1 crest, root or pelt -> 2945 to 2947 |
| Shiftrix | 2 of one coffer -> 3003 to 3007; 1 -> 3008 | 1 hide, scale or shell -> 3009 to 3011 |

Both addons skip a trade when the key item it gives is already held.

## Abyssea pops (built in 0.8.0, see `jobs/abyssea.lua`)

`SirPopAlot` finds the right `???` by zone and rounded-down x position, since every one is named "???". 102 spots in nine
zones, 124 different items; every item name exists in the game's resources, and 36 spots name the key item to check first.
`EmpyPopTracker` (official) covers 55 of the same items by id. Positions are not verified in game.
Unlike the Delve rocks, these trades **spawn a monster**, so this should run on a command, not on walking past.

**Scope, set by the player (2026-12-17):** only the pops that take items from the inventory. Pops that use key items are one
click at the `???` already, so they stay by hand.

**How the spawns divide** (BG Wiki, and `EmpyPopTracker` for names and squares): items traded to a `???`; key items at a `???`;
timed; and resting with a demilune abyssite. Only the first kind is ours. Items drop from ordinary monsters, from other
monsters popped this way, or come from gold Sturdy Pyxides. Beating a popped monster can give the key item for the next one.

Checked 2026-12-17: of the 102 spots, 84 take one item and 18 take two or three different ones, one of each. BG Wiki's Tahrongi
page lists the same 12 trades, item for item. Later that day the other eight zones were compared too: all 102 agree, and the
wikis add one more, Toppling Tuber (Giant Agaricus, La Theine).
`SirPopAlot` refuses to pop when the key item the monster gives is already held; for us a warning would do, since people also
pop for other drops. Its x positions are not verified, and whether a `???` refuses wrong items without taking them is not recorded.

## Approach: what we could adopt

| Practice | Who | Mog Stocker today |
|---|---|---|
| Re-send the poke if no menu comes (every 1.75 s, limited tries) | superwarp | **Adopted 2026-12-15:** every 2.5 s, three more times, only beside the NPC; never for a trade |
| A `reset` command that frees a character stuck in a menu (0x052 to the client, then an option 0 close to the NPC) | superwarp | **Adopted 2026-12-15:** `//ms reset` |
| Wait for the server's answer to a step, with a timeout, instead of a fixed delay | superwarp | Fixed 0.7 s between steps |
| Trade only items with status 0 (not equipped, not in the bazaar) | TradeNPC | **Adopted 2026-12-15**, also for Shami's seal deposit |
| Skip a trade whose key item is already held | Steward, SirPopAlot | Already does this |
| Suppress the menu and answer from a table | most of them | Already does this |
| Cooldown timers, unrecorded-NPC reminders, scripted test runs | none of those read | Mog Stocker only |

Nothing was found for Greyson or Peculiar Foes in any of these.
