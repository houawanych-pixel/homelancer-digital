# Interior style guide (from the owner's reference pictures, Dec 22 2026)

The owner sent six reference pictures (five corridors, one bridge) and said: "You need data so you can make things
look better." The pictures themselves are other artists' work, so they stay out of this public repo (local copies:
art/refs/interiors/, git-ignored). What goes in the game is the *method* they share, built with our own shapes and
the owner's own textures.

## What all the good corridors do

1. **Ribs, not flat walls.** A structural frame (pillar up the wall, across the ceiling, down the other side) repeats
   every 3 to 5 m. Between ribs the wall is set back. This is the single biggest difference from a flat wall with a
   picture on it: depth, and a rhythm you can see down the hall.
2. **Walls are not vertical boxes.** The rib leans or steps: a wide foot at the floor, an angled knee, a chamfer where
   the wall meets the ceiling. The hall's section is an octagon or a keystone, not a rectangle.
3. **The lower wall is equipment.** A sloped locker / bunk / machinery block sits in each bay at floor level, so the
   floor edge is never a bare line where wall meets floor.
4. **Light is built into the structure.** Ceiling light panels between ribs (one or two rows), thin accent strips set
   into the pillars. No loose lamps, no glowing boxes on the floor.
5. **Two colours and one accent.** One base (white, cream, pale grey or gunmetal), one dark for frames and gaps, and
   ONE accent colour used small (blue strips, orange trim, yellow hazard tape). Never several accents at once.
6. **The floor has a lane.** A centre walkway (grating, carpet, darker plates) with a border each side, running the
   length of the hall, so the floor reads as designed.
7. **The far end is a focal point.** A framed door or bulkhead closes the view; the ribs lead the eye to it.
8. **Detail is clustered.** Small labels, vents, handles and bolts sit in groups on the ribs and lockers; the big
   panels between stay calm.

## The bridge picture adds

- A wide window band with a console shelf wrapped under it; the room's shape follows the window.
- Big octagonal side bays; a ribbed ceiling that fans toward the window.
- Screens are few and small; most surfaces are panel and structure (matches the owner's note: "a couple screens,
  and that's it").

## Rules for our builds

- Corridors: build ONE bay (rib + set-back wall + lower equipment block + ceiling light + floor lane) as a custom
  profile, repeat it down the hall. One mesh repeated is also cheap on memory.
- Mech halls: the same idea at mech size (ribs as tall buttresses, lights between).
- Pick the palette per faction before building (see the question to the owner in the build log).
