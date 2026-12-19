#!/usr/bin/env python3
"""Split Conor's first UI/art sheet (2026-12-19) into individual PNGs.

Finds items by transparent gaps (rows, then columns). Usage:
  tools/split_ui_sheet.py SHEET.png OUT_DIR
Names follow the sheet's order; smoke frames are padded to one shared canvas, centred.
"""
import os, sys
import numpy as np
from PIL import Image

NAMES = ["btn_dig", "btn_build", "btn_cancel", "btn_inventory", "btn_pause", "btn_speed_1x",
         "btn_speed_2x", "btn_speed_4x",
         "res_dirt", "res_stone", "res_water", "res_algae", "res_copper", "res_oxygen", "alert_cant_reach",
         "ladder", "floor_built",
         "smoke_1", "smoke_2", "smoke_3", "smoke_4", "smoke_5"]

def runs(v, mingap=6, minlen=20):
    out, s, gap, e = [], None, 0, 0
    for i, x in enumerate(v):
        if x:
            if s is None:
                s = i
            gap, e = 0, i
        elif s is not None:
            gap += 1
            if gap > mingap:
                if e - s >= minlen:
                    out.append((s, e + 1))
                s = None
    if s is not None and e - s >= minlen:
        out.append((s, e + 1))
    return out

def main(sheet, out_dir):
    im = Image.open(sheet).convert("RGBA")
    a = np.array(im)[:, :, 3] > 20
    boxes = []
    for y0, y1 in runs(a.any(axis=1)):
        for x0, x1 in runs(a[y0:y1].any(axis=0)):
            ys = np.where(a[y0:y1, x0:x1].any(axis=1))[0]
            boxes.append((x0, y0 + int(ys[0]), x1, y0 + int(ys[-1]) + 1))
    if len(boxes) != len(NAMES):
        sys.exit(f"expected {len(NAMES)} items, found {len(boxes)}")
    smoke = []
    for name, b in zip(NAMES, boxes):
        crop = im.crop(b)
        if name.startswith("smoke"):
            smoke.append((name, crop))
            continue
        sub = {"btn": "ui/buttons", "res": "ui/resources", "ale": "ui/alerts"}.get(name[:3], "buildings/basic")
        os.makedirs(os.path.join(out_dir, sub), exist_ok=True)
        crop.save(os.path.join(out_dir, sub, name + ".png"))
    side = max(max(c.width, c.height) for _, c in smoke)
    os.makedirs(os.path.join(out_dir, "effects/smoke"), exist_ok=True)
    for name, c in smoke:
        canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        canvas.alpha_composite(c, ((side - c.width) // 2, (side - c.height) // 2))
        canvas.save(os.path.join(out_dir, "effects/smoke", name + ".png"))
    print(f"wrote {len(boxes)} items to {out_dir}")

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
