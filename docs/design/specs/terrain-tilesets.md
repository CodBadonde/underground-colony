# Terrain tile sets

_Source: Conor, 2026-12-19. Generated with Snowpire Tilez (snowpire.com/tilez)._

## Sheet format (verified)
- One PNG per material, **4096 × 3072**, RGBA with transparent background.
- **8 columns × 6 rows of 512 × 512 tiles** = 48 slots; 47 tiles used, last slot (row 6,
  column 8) empty.
- Standard 47-tile "blob" set: every valid combination of the 8 neighbours (a corner only
  counts when both edges beside it connect).
- All three supplied sheets use the **same layout**, checked with `tools/tilesheet_masks.py`
  (reads the alpha channel, so it does not rely on trusting the order).

## Neighbour mask per slot
Bits in order **N NE E SE S SW W NW**; `1` = connects to the same material on that side.
Row by row, left to right:

```
r1: 00000000 10000000 00100000 10100000 11100000 00001000 10001000 00101000
r2: 10101000 11101000 00111000 10111000 11111000 00000010 10000010 00100010
r3: 10100010 11100010 00001010 10001010 00101010 10101010 11101010 00111010
r4: 10111010 11111010 00001110 10001110 00101110 10101110 11101110 00111110
r5: 10111110 11111110 10000011 10100011 11100011 10001011 10101011 11101011
r6: 10111011 11111011 10001111 10101111 11101111 10111111 11111111 (empty)
```
Slot r6c7 (`11111111`) is the fully surrounded interior tile.

In Godot this maps to a TileSet terrain in **"Match Corners and Sides"** mode: each slot's
peering bits are set from its mask. The mask table means this can be done by a script
rather than by hand for every material.

## Joining rule (G-037)
A tile's neighbour mask counts **any solid tile** as connected, whatever its material.
Rounded edges appear only against empty space; borders between materials are straight.
In Godot: all materials belong to one terrain set and are configured to connect to each other
(or a custom autotile pass computes the mask from "is solid"). Back wall: flat dark colour for now.

## Visible surface inset (important for placing things)
Exposed edges of a tile are drawn inset: on a tile with open space above it, the visible floor
surface starts **103 px down from the top of the 512 px tile (~20%)**; measured on copper. The
same applies on the other exposed sides. Anything standing on a floor (Delvers, buildings,
ladders) must be drawn with its base on that visible surface, i.e. shifted down by 20% of a
tile, or it appears to float. This is a rendering offset only; the grid is unchanged.

## Materials supplied so far
| Material | Folder | Yields when dug (placeholder, from Conor) |
| --- | --- | --- |
| Algae | `game/assets/tilesets/algae/` | Some dirt, a little algae |
| Mud | `game/assets/tilesets/mud/` | Some dirt, a little water |
| Copper | `game/assets/tilesets/copper/` | Some stone, a little copper |

Algae is not in the design document's resource catalogue yet (closest: Plant Matter /
Fibre); see O-049.

## Runtime size
At ~10 tiles visible vertically in landscape on the S25 Ultra, a tile is ~144 px on screen,
so 512 px source tiles are far more than needed at minimum zoom. The import should use a
downscaled copy (e.g. 256 px tiles, 2048 × 1536 sheet) with mipmaps; the stage 0 tile test
decides the final size. Source sheets in the repo stay at full resolution.
