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
- Pathfinding: walk, one-tile gap jumps, ladders (step on and off them). Nothing else.
- **No falling and no dropping off ledges.** Delvers never fall, so there is no fall damage and no
  way to strand a Delver by movement.
- Delvers are **1 tile tall** (provisional; Conor may revisit). Tiles are intended to be larger
  than Oxygen Not Included's, so worlds have far fewer tiles.

## Unreachable jobs
- If a Delver is assigned a job (dig tile, build site, workstation) it cannot reach, show one
  simple, eye-catching notification, e.g. "Can't reach: <job>", that takes the player to the place.
- No complex warning or alert system beyond this.

## Reach (where a Delver can work from where it stands)
- Up to 2 tiles left or right, 2 up and 2 down from the Delver's tile. E.g. standing on tile 1
  with a gap at tile 2, the Delver can build on tile 3.
- This is a **5 × 5** area centred on the Delver (−2 … +2 in each direction). Confirmed by Conor.

## Digging
- A dig tool (spade / pickaxe button) toggles dig mode on and off.
- In dig mode, tapping a tile adds it to the dig queue (tap again to remove — assumption).
- Idle Delvers are assigned to dig and go to the closest reachable queued tile.
- Several Delvers can dig the same tile at once to dig it faster.
- **Dig safety (G-033):** a Delver never digs the tile it is standing on; it digs from a
  neighbouring standable tile within reach. A queued tile that any Delver is standing on is
  not finished while occupied (work pauses until the tile is clear), and pathfinding does not
  choose a tile that is being dug as a place to stand. Fallback if floor still disappears under
  a Delver: move them instantly to the nearest standable reachable tile, with no fall and no
  damage; if none exists, show the simple "Can't reach" notification.

## Buildings
- Placed on the grid inside dug-out (empty) space. Every tile of the footprint must be free.
- Every footprint column needs a floor tile directly beneath: a 1-wide building needs 1
  floor tile under it, a 3-wide building needs 3. Floor = existing ground tile or a built floor tile.
- Building art is supplied as large, high-quality images; it is scaled down to fit its tile
  footprint (footprint per building defined in the building database).

## Build safety (G-034)
- A solid tile (floor, wall, building footprint) is never completed on a tile a Delver occupies.
  Construction there waits until the tile is clear, and paths avoid tiles under construction
  as places to stand.
- Fallback, same as dig safety: if a Delver is ever inside a solid tile, move them instantly to
  the nearest standable tile; no damage.

## Basic materials (G-035)
- Ladders and basic floor tiles are made from basic dug materials (stone or dirt) and are cheap.
- Digging any common tile yields basic material into the central ledger, so the colony can
  almost always dig and build its way out of a dead end.

## Delver presentation
- Each Delver is a **single sprite image** (pill-shaped body with head), no animated parts.
- Supplied facings: east, west (running), away (working at a machine), towards (idle).
- Movement feel is done **in code**: bounce, lean, slight squash and stretch.
- Working is shown by one shared animated smoke-cloud effect around the Delver, the same for
  every activity (mining, machines, building, etc.).

## Sleeping without a bed (G-036, resolves O-006)
- At Shift end each Delver paths to the nearest available bed. If there is no free bed or no
  route to one, the Delver sleeps immediately where they stand.
- Visual: the "away" (working) sprite rotated to lie on its side, done in code; no new art.
- Penalty: to be chosen (O-047). Recommendation: only partial rest recovery, so the Delver
  starts the next Shift tired, using the existing rest need rather than a new comfort metric.
- The Shift Summary lists who slept without a bed and why (no bed / no route).

## Shift rest
- Rest is the last **1 minute** of the 4-minute Shift at 1× (a quarter of the cycle), during
  which Delvers sleep and the Shift Summary is shown (resolves O-005).

## Still to confirm
- Delver height of 1 tile (provisional).
