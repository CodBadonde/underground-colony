# Movement, digging, building and Delver presentation

_Source: Conor, 2026-12-19 (project thread). Decisions G-022 to G-029 in `docs/decisions/README.md`._
_Reference point when stuck: Oxygen Not Included, simplified and optimised for mobile._

## Grid
- The whole game runs on one tile grid. Terrain, digging, buildings, ladders and reach all use it.
- Supplied terrain tiles are 512 × 512; they are scaled to the game's grid size (first test:
  ~10 tiles visible vertically in landscape, D-003).

## Movement
- Delvers walk on floors only (a solid or built tile beneath them).
- They can jump a gap of **one** missing tile. Wider gaps block them.
- Ladders are built by Delvers and can be climbed up and down.
- Pathfinding: walk, one-tile gap jumps, ladders. Nothing else.

## Reach (where a Delver can work from where it stands)
- Up to 2 tiles left or right, 2 up and 2 down from the Delver's tile. E.g. standing on tile 1
  with a gap at tile 2, the Delver can build on tile 3.
- Read literally this is a **5 × 5** area centred on the Delver (−2 … +2 in each direction);
  to be confirmed by Conor (he described it as "effectively 4 × 4, not 100% sure").

## Digging
- A dig tool (spade / pickaxe button) toggles dig mode on and off.
- In dig mode, tapping a tile adds it to the dig queue (tap again to remove — assumption).
- Idle Delvers are assigned to dig and go to the closest reachable queued tile.
- Several Delvers can dig the same tile at once to dig it faster.

## Buildings
- Placed on the grid inside dug-out (empty) space. Every tile of the footprint must be free.
- Every footprint column needs a floor tile directly beneath: a 1-wide building needs 1
  floor tile under it, a 3-wide building needs 3. Floor = existing ground tile or a built floor tile.
- Building art is supplied as large, high-quality images; it is scaled down to fit its tile
  footprint (footprint per building defined in the building database).

## Delver presentation
- Each Delver is a **single sprite image** (pill-shaped body with head), no animated parts.
- Supplied facings: east, west (running), away (working at a machine), towards (idle).
- Movement feel is done **in code**: bounce, lean, slight squash and stretch.
- Working is shown by one shared animated smoke-cloud effect around the Delver, the same for
  every activity (mining, machines, building, etc.).

## Shift rest
- Rest is the last **1 minute** of the 4-minute Shift at 1× (a quarter of the cycle), during
  which Delvers sleep and the Shift Summary is shown (resolves O-005).

## Still to confirm
- Reach: 5 × 5 centred on the Delver?
- Delver height on the grid: 1 tile or 2 tiles tall (Oxygen Not Included uses 2)?
- Can Delvers drop down a ledge (and how far) without a ladder?
