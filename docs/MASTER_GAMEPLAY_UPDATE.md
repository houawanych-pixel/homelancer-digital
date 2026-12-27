# Homelancer: master gameplay and combat update (owner, Dec 27 2026)

The owner's note "HOMELANCER — MASTER GAMEPLAY AND COMBAT DESIGN UPDATE" is the direction from here on. This file
records what the game already has, where the game disagrees with the note, and the order of work. Numbers in the note
are not final (its section 23): every new value goes in `scripts/data.gd` as a named constant.

The review below was done by searching the scripts on Dec 27 (v13.594). It is a first pass, not a full audit: each
item is checked again when its job starts.

## 1. What the note asks for, against the game today

| Note | In the game today | Gap |
|---|---|---|
| Laser / anti-shield / anti-hull weapons (4) | `Data.WEAPONS`: one damage number per gun, same against shield and hull | No shield / hull split. New: two multipliers per weapon |
| Shields come back by themselves (5) | Yes (enemy and player shields recharge after a pause) | Speed and "in combat" rule need balancing |
| Hull costs credits to repair (6) | Station REPAIR exists (one-tap restock and repair) | Check the price is felt; no free hull repair anywhere |
| Wings break off at 50% and 25%, weapons on them lost (7) | Built: left and right wing have their own health (`GS.wing_l`, `GS.wing_r`), a destroyed wing hides and takes its guns, repair costs credits. Freighters break in sections too | Rule differs: today a wing dies from hits on that wing; the note ties it to hull at 50% and 25%. Enemy ships need the same |
| Regular missiles, bought, used up (8) | Yes, but `MISSILE_LOAD` is 100 | Load is far too high for "every shot costs" |
| Super missile = 50% of max hull on bare hull (9) | Heavy / super missiles exist, `HEAVY_LOAD` 50 | Damage rule and load differ |
| Mines: group damage, stop one missile each, cover an escape (10) | Mines exist (`MINE_LOAD` 20+), they damage ships | Missile interception not found: new |
| Boosters, max 3 (11) | Burst thrust and boost exist, on cooldowns | Not a counted item you buy: new |
| Nukes, max 2, rare, shields first (12) | Nukes exist, `NUKE_MAX` 50 (owner asked for fifty on v11.33) | **Conflict**: 50 vs 2. See section 2 |
| Every fight costs money (13) | Ammo and repair are bought at stations | With today's loads ammo never runs out, so cost is not felt |
| Capital ship: approach, shields, board, objective, leave (14) | Built: boarding with rescue, sabotage, capture, escape | Interiors being rebuilt (below) |
| Pilot and mech, Titanfall style (15) | Built: eject, enter, pilot-only rooms, mech bounds | Rooms must show clearly who fits: people doors vs mech doors |
| Stop tracing the hull outline (16) | Traced decks scrapped on v13.585 | Done |
| Room cards joined like LEGO (17-19) | `tools/shipgen/from_setmap.py` (v13.595) builds a ship from the board game's set maps | First ship in test; stations and facilities next |
| Top-down, isometric, first person from one layout (20) | One layout feeds the 3D deck and the deck map | Set camera / chase camera switch not built |
| Faction looks on the same rooms (21) | Per-faction wall panel sets exist | Apply to the card rooms |
| Three factions, capture both leaders (2) | Lives in the tabletop (hova-matrix repo) | Not reviewed here yet |

## 2. Conflicts to settle with the owner

1. **Nukes: 50 or 2?** The note says two and rare. On v11.33 he asked for fifty. The newer note wins unless he says otherwise.
2. **Ammo loads.** 100 missiles, 50 heavies and 20+ mines make ammo free in practice. The note needs small loads. Proposed start: 12 missiles, 2 super missiles, 6 mines, 3 boosters, 2 nukes (all constants, to be play tested).
3. **Old save games** carry the big loads. They are clamped to the new maximums on load.
4. **Wing loss on ships with no wings** (round ships, capital ships): use left section / right section / core, as the note says.

## 3. Order of work (the note's section 22, one job = one version)

Interiors first, because that work is open now:
1. Capital ship from room cards, walkable by mech and pilot, one floor live (v13.595, in test).
2. Same builder for one station and one facility. Then the rest.
3. Set camera / chase camera switch on board.
4. Pilot opens the door for the mech (twice a ship).

Then the combat prototype on ONE fighter (the Cadet):
5. Shield / hull damage multipliers on weapons; three weapon families in the shop.
6. Ship sections: core, left wing, right wing; guns belong to a section; the wing comes off at 50% and 25%, and the model shows it.
7. Small ammo loads, prices, and a repair bill that hurts.
8. Super missile rule (half the hull on a bare hull).
9. Mines stop missiles, one for one.
10. Boosters as a counted item (3).
11. Nukes capped and shield-gated.
12. One full boarding mission with the generator objective, played start to end on a phone-sized screen.

Only after that: roll the rules out to every ship, then the three-faction leader war.

## 4. Rules that do not change
Working systems are kept. Originals are never overwritten. One piece per commit and version. Tested end to end before
the owner sees it.
