# Art assets: formats, footprints and presentation

_Source: Conor, 2026-12-19. Previews: project files `art-previews/` (not in repo)._

## Supplied so far
| Asset | File(s) | Format | Notes |
| --- | --- | --- | --- |
| Miner | `characters/miner/miner_towards_away.png`, `miner_west_east.png` | PNG, transparent | Towards, away, west, east |
| Builder | `characters/builder/builder_towards_away_east.png` | PNG, transparent | Towards, away, east; **west = east flipped in code** |
| Elevator (doors open) | `buildings/elevator/elevator_open.jpg` | JPG, **black background** | Needs transparent PNG (see below) |
| Bed | `buildings/bed/bed.jpg` | JPG, **black background** | |
| Planter (empty) | `buildings/planter/planter_empty.jpg` | JPG, **black background** | |
| Toilet (outhouse) | `buildings/toilet/toilet_vacant.png`, `toilet_occupied.png` | PNG, transparent | Vacant = door open; occupied = door shut. A Delver using it is hidden while the occupied image shows. |
| Oxygen generator | `buildings/oxygen_generator/oxygen_generator.png` | PNG, transparent | Consumes algae, produces oxygen into the central ledger |

Character sheets hold several views side by side; the import step splits them on transparent
columns (tested) and crops each view.

**Black-background JPGs:** the black can be removed automatically (flood fill from the edges,
tested for the previews), but outlines touching the background may be nibbled. Transparent PNGs
are preferred for final art.

## How sizes are specified
Conor gives each object's **height in tiles** (Delver = 1.5 tiles drawn) and its **footprint
width in tiles**. The importer scales art to that height, keeps proportions, and places it
bottom-centred on the visible floor surface (see terrain-tilesets.md, surface inset). Source
art can be any resolution, but should be tightly cropped with a transparent background.

## Proposed footprints (tiles, width × height) — provisional
| Building | Footprint | Basis |
| --- | --- | --- |
| Elevator | 3 × 4 | Conor: about right with 1.5-tile Delvers |
| Bed | 3 wide (art ~2.3 tiles wide, scaled so the mattress fits a 1.5-tile Delver lying down) | Sleeping Delver = away sprite rotated 90°, head on pillow, sitting slightly higher than the first preview so the body rests on the mattress (tunable "sleep offset" per bed). Conor may redraw with shorter legs. |
| Planter | 1 × 1 | Conor: should be small |
| Toilet | 2 × 3 | Conor: ~3 tiles high |
| Oxygen generator | 1 × 2 (TBC) | Conor: should be smaller |

Art is scaled to fit its footprint keeping proportions, bottom-centred on the floor.

## Delver size (O-050, decided: drawn 1.5 tiles tall)
Delvers occupy **1 tile** for movement and pathfinding (O-046). Drawn at exactly 1 tile tall,
they look small beside furniture; drawn ~1.5 tiles tall (overlapping upward into the tile
above, purely visual) they read much better at the 10-tiles-high view. Previews of both exist.

## Art requested for the first gameplay loop (Conor to make)
Icons: square transparent PNG, 256 × 256, simple bold silhouette, no text, same outline style.
- Buttons: dig (pickaxe), build (hammer), cancel / deconstruct, inventory (crate), pause, 1×, 2×, 4×.
- Resources: dirt, stone, water, algae, copper, oxygen.
- Alert: "can't reach" (warning symbol).
Game art (sized in tiles as above): ladder (1 × 1, must tile vertically), built floor tile
(1 × 1, may reuse the terrain edge style), smoke-cloud work effect (4–6 frames).

### Received 2026-12-19 (one sheet)
Source: `game/assets/source_sheets/ui_sheet_2026-12-19.png` (1152 × 864, transparent), split with
`tools/split_ui_sheet.py` into `ui/buttons/`, `ui/resources/`, `ui/alerts/`, `buildings/basic/`
(ladder, built floor) and `effects/smoke/` (5 frames on a shared centred canvas).
All items above are covered. Items are ~124 px, below the requested 256 px: fine for the first
loop; larger individual versions can replace them later without code changes. Ladder stacks
vertically acceptably (checked).
