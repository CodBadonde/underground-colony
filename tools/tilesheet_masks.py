#!/usr/bin/env python3
"""Print the neighbour mask of every tile in a 47-blob terrain sheet (8 x 6 grid of 512 px tiles).

Bits, in order: N NE E SE S SW W NW ('1' = connects to a same-material neighbour on that side/corner).
Detected from the alpha channel at edge midpoints and corners, so it checks a sheet's layout
without trusting file order. Usage: tools/tilesheet_masks.py path/to/sheet.png [tile_size]
"""
import sys
from PIL import Image

def masks(path, tile=512):
    a = Image.open(path).getchannel("A")
    cols, rows = a.width // tile, a.height // tile
    def solid(x, y):
        return a.getpixel((x, y)) > 128
    out = []
    for r in range(rows):
        for c in range(cols):
            x0, y0, e, t = c * tile, r * tile, 3, tile
            if not solid(x0 + t // 2, y0 + t // 2):
                out.append(None)
                continue
            pts = [(t // 2, e), (t - 1 - e, e), (t - 1 - e, t // 2), (t - 1 - e, t - 1 - e),
                   (t // 2, t - 1 - e), (e, t - 1 - e), (e, t // 2), (e, e)]
            out.append("".join("1" if solid(x0 + dx, y0 + dy) else "0" for dx, dy in pts))
    return cols, out

if __name__ == "__main__":
    cols, out = masks(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 512)
    for i in range(0, len(out), cols):
        print(" ".join(m or "--------" for m in out[i:i + cols]))
