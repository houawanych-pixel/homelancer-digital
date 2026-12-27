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

## Not done
Doorway flicker and the capital ship "ballooning" on arrival are still open. See `docs/MASTER_GAMEPLAY_UPDATE.md` for
the combat plan.
