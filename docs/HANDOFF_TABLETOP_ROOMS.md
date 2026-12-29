# Handoff: ship interiors from the tabletop's rooms (owner, Dec 27 2026)

Read this before any interior work. It replaces every earlier interior method in this repo.

## The owner's rules
1. **The tabletop builder makes the rooms. The digital game only uses them.** No rooms of our own: no traced decks,
   no generated box rooms (`tools/shipgen/shipgen.py`, `from_setmap.py` and the v13.585-v13.595 decks are the old way).
2. **The mech stays in the hangar and the launch lock.** The pilot does the rest of the ship on foot (the tabletop's
   doors are people size). Titanfall is the reference for pilot and mech.
3. One floor live at a time; a lift or stairs loads the next floor. No enemies on other floors.
4. No stair-step walls. No long skinny halls. Rooms share walls.
5. Test end to end, from the mission board, phone-sized, before he sees anything. If it fails, say what blocks it.
6. One piece per commit and version. Never touch main, never force-push. Originals are never overwritten.

## Where the rooms are
Repo `houawanych-pixel/hova-matrix`, folder `homelancer-tabletop` (v0.54 or newer):
- `walk/rooms/S01..S30.gltf` + `.bin` + `tex/*.webp`: one finished 3D piece per Imperium ship room card (29), with
  furniture and baked light. About 12 MB of meshes and 2 MB of textures: this must be a content pack, not core.
- `rooms/modules.json`: every room card as data (144 rooms; 29 have a `model`). Floor outline, doors (middle of an
  edge, two squares wide), furniture, lights, a `walkable` grid ("." floor, "#" furniture, " " wall), pilot / mech
  flags, objective spot.
- `walk/frigate.js` (made by `tools/walk/ship.js`): the Frigate as placed cards per floor, with doors, locks and links.
- `walk/walk.js`: their own first-person walk of the Frigate. It is the working example of the rules.

## Facts checked on Dec 27
- A piece is in card squares for x and z (24 x 16, the card's top-left at x 0, z -16..0) and about metres for y
  (walls 5.2). Their scale is 1.5 m a square.
- Godot 4.3 imports the pieces as they are (webp textures included). S04 and S17 were drawn at scale 2.27.
- Our pilot is 3.8 m tall with a 1.6 m pad; the boarding engine (`scripts/boarding.gd`) is mech scale: walls are 4 m
  boxes on piece edges, grid 40 m, doors open at 110 m. A two-square door must clear the pilot, so the square has to
  be about 4 m or the wall thickness has to become a per-ship value.

## Order of work
1. Frigate floor 1: pieces placed like the cards, the engine's own walls hidden for these rooms, collision from the
   module's walkable grid, doors where the cards join. Walk test on foot from the mission board.
2. Floors 2 and 3, stairs and lifts, key cards, the three missions.
3. The other Imperium ships as the tabletop writes them, then stations and facilities when the tabletop has them.

## Done (v13.597)
The Imperium Capital Ship runs on the tabletop's pieces, all five floors, all three missions: see v13.597 in `docs/V1.2_BUILD.md`.
The next Imperium ship is one command (`tools/shipgen/from_tabletop.py`), any missing pieces (`tools/shipgen/tabletop_pieces.gd`) and one play test (`HL_PLAYSHIP`).

## Done (v13.647): everything on the plan of Dec 27 and 28
For each of the eight factions: the capital ship, the destroyer and the cruiser (Imperium: the frigate too), one space station, two set facilities, one random facility and one random ship.
- Set ones: `tools/shipgen/from_tabletop.py <tabletop> ship/<f>-<class> | station/<f> | facility/<f>-a|b ...`; their layouts are in the tabletop's `tools/rooms/digital_maps.js`.
- Random ones: `scripts/card_shuffle.gd` (dealt in the game), rooms from `assets/holodeck/card_library.json` (`tools/shipgen/card_library.py`).
- Play tests: `HL_PLAYID=<ship id> | station_<f> | facility_<f>_a|b|r | <f>_random` with `HL_PLAYSHIP=rescue|capture|sabotage|visit|alarm|tour`; `HL_FLYONLY=1` flies out only, `HL_BEHIND=1` puts the ship behind the station.

## The random ones (owner, Dec 28 2026), built last, as asked: after every faction has its three ships, station and two set facilities
- Facilities: three per faction. Two SET ones, the same every time. One RANDOM: the layout is shuffled each time the mission is taken, using ONLY that faction's own rooms.
- Random ship: one per faction, shuffled each time the mission is taken, rooms from that faction's three ships (capital, destroyer, cruiser). What stays put: the launch lock and hangar where you board, the objective rooms (reactor, bridge, cells), and stairs and lifts that line up between floors.
- Both: random connectors from the hall tiles (straight hall, T section, crossway, dead end), no more than two hall tiles in a row.
- Every shuffle is checked before it is used: a clear route from the start to every key card, through every locked door, to the objective and back out. If it fails, shuffle again.
- Aurora's terminal: one in a room near the entrance, its spot in the level data. Aurora does not know the map when you walk in. At the terminal she plugs in, the map opens, and from then on she can guide you. The check also confirms the terminal can be reached before the first locked door.

- v13.648 (owner): the random ship is any of the faction's three from outside, and which facility is inside is drawn at every visit: you never know before you go in.

- v13.650: the Cybermorph ships are the same cards, 3.5 times the size (`scripts/giant_deck.gd`, `Data.GIANT_*`): the mech walks it all. Their set maps: `ship/cybermorph-capital|destroyer|cruiser`; the unknown one: `cybermorph_random`.
- v13.651: Coronae, Cybermorph raids, the chase through warp and the cruise disruptor: `scripts/hunters.gd`; test: `tools/playtest/run.sh x hunters`.

## Not done
Doorway flicker and the capital ship "ballooning" on arrival are still open. See `docs/MASTER_GAMEPLAY_UPDATE.md` for
the combat plan.
