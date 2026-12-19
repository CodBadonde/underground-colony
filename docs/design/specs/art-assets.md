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

## Base-loop art, batch 2 (received 2026-12-19)

Files in `game/assets/`. "My reading" = what Account A took each image to be; Conor to correct.

| File | My reading | Notes |
| --- | --- | --- |
| `tilesets/coal/coal_sheet.png` | Coal 47-piece terrain set | Same layout as mud/copper/algae (alpha masks identical). |
| `buildings/water_spring/water_spring.png` | Water spring | Drawn as a rock mound object, not a square tile: place it as an object on a spring cell. |
| `buildings/water_pump/water_pump_manual.png` | Water pump, hand-worked (flywheel and crank) | The basic pump a Delver works. Left inlet pipe sticks out past the frame: crop or allow overhang (#14). |
| `buildings/water_pump/water_pump_powered.png` | Powered water pump (electric motor) | Later upgrade (design: Industrial Water Pump). |
| `buildings/water_tank/water_tank.png` | Water storage tank | |
| `buildings/oxygen_tank/oxygen_tank.png` | Oxygen storage tank | |
| `buildings/water_oxygen_generator/water_oxygen_generator.jpg` | Water + power oxygen generator | JPG on black: needs cutting out. |
| `buildings/coal_generator/coal_generator_running.png` | Coal generator, running (fire lit) | Off state still wanted. |
| `buildings/battery/battery_bank.jpg` | Battery bank | JPG on black. A small single battery could reuse it scaled or come later. |
| `buildings/planter/mushroom_stages.jpg` | Mushroom growth: planted, growing, ready | JPG on black. Drawn over the empty planter. |
| `buildings/wash_station/wash_station.png` | Wash station | |
| `buildings/food_storage/food_storage.png` | Food storage chest | |
| `source_sheets/ui_icons_2026-12-19.png` | Icons, row 1: coal, power, raw mushroom, cooked meal, ration. Row 2: hunger, toilet, washing, sleep, health | To split with `tools/split_ui_sheet.py`. |
| `source_sheets/ui_warnings_2026-12-19.png` | Warnings: no oxygen, no food, no water, no power, machine off, on/off switch | To split. |

**Still missing from the list:** hand-crank generator (idle, two crank positions), grill (off, cooking),
OFF/working states for the machines (pumps, generators, water-oxygen generator), coal generator off,
transparent versions of the elevator, bed and planter (and ideally of the three JPGs above).

## Batch 3 (received 2026-12-19)

- **Grill:** `buildings/grill/grill_cooking_sheet.jpg` (4 cooking frames). Cut out and split into
  `grill_cooking_1..4.png`. No "off" frame yet.
- **Hand-crank generator:** `buildings/hand_crank_generator/hand_crank_sheet.png` (4 crank positions),
  split into `hand_crank_1..4.png`. Frame 1 doubles as idle.
- **Coal generator:** `buildings/coal_generator/coal_generator_sheet.png`, split into `coal_generator_off.png` and `coal_generator_running_1..3.png`.
- **Elevator doors:** `buildings/elevator/elevator_frame_1..4.jpg`, open → closed → locked.
- **Characters** (front, back, east side; west = east flipped), as `characters/<archetype>/<archetype>_towards_away_east.png`:
  farmer, scientist (lab coat, goggles), mechanic (goggles, coveralls), cook, medic, explorer, rancher
  (cowboy hat, lasso), electrician (blue hair, cables), botanist. With miner and builder that is 11 of
  the 12 design archetypes; **Survivor** arrived later the same day (`characters/survivor/`), so all 12 are in. Archetype names are Account A's reading.

### Background removal
`tools/remove_black_bg.py` cuts art out of black backgrounds and writes a transparent `.png` next to each
`.jpg` (originals kept). Done for: elevator (open + 4 frames), bed, planter, mushroom stages (also split into
`mushroom_planted/growing/ready.png`), water-oxygen generator, battery bank, grill. Smoke on the grill stays
solid grey (it sits against the dark back wall, so it reads fine). When the loop is built, point
`tools/make_runtime_art.py` at these PNGs instead of keying the JPGs.

## UI panels and controls (received 2026-12-19)

- `ui/panels/panel_frame.png` — riveted metal and wood frame with a parchment centre and a name plate at
  the top. Conor's idea: the **Shift Summary** screen. Use it as a 9-slice panel (corners fixed, edges
  stretch) so it fits any screen size.
- `source_sheets/ui_controls_2026-12-19.png` — sheet of sliders (horizontal and vertical), toggle switches
  (including ON/OFF), push buttons, coloured lamps, dials, plates and +/- buttons. Conor's idea:
  **settings menu** and machine controls (e.g. the machine on/off switch, G-053). Split only the pieces a
  screen needs, when it is built.

## Batch 4 (received 2026-12-19)

- **Research bench:** `buildings/research_bench/research_bench_light_on.jpg` / `_light_off.jpg`, cut out to `.png`.
  Light on = being worked, light off = idle.
- **Terrain sets** (47-piece, same layout as mud; alpha masks identical). Names confirmed by Conor 2026-12-19 (pink-flecked one unsure):

| Folder | Looks like | Taken as (design E1) |
| --- | --- | --- |
| `tilesets/iron/` | rock with rust-red veins | Iron ore |
| `tilesets/silver/` | grey rock with white sparkly veins | **Silver** ore (Conor; not in design E1 yet) |
| `tilesets/fossil/` | pale rock with fossils (shells, bones) | **Fossil rock, yields lime** (Conor; design's Limestone role) |
| `tilesets/sand/` | plain pale sand | Sand (not in design E1; glass/filters later) |
| `tilesets/rare_mineral/` | rock with pink/peach flecks and pale veins | Rare mineral (deep regions); Conor unsure, kept as this for now |

Still wanted for terrain: plain **stone**, **bedrock** (undiggable), and **sulphur** (later).
