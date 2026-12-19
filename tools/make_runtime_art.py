#!/usr/bin/env python3
"""Build downscaled runtime art in game/art/ from Conor's source art in game/assets/.

Source art stays untouched (game/assets/ has a .gdignore so Godot never imports or exports it).
Re-run after adding or changing source art:  python3 tools/make_runtime_art.py
Sizes: 1 tile = 256 px at runtime. Building draw boxes come from game/data/buildings.json.
"""
import json, os, sys
from collections import deque
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "game", "assets")
OUT = os.path.join(ROOT, "game", "art")
TILE = 256

def save(im, rel):
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path)

def bbox_crop(im):
    a = np.array(im.getchannel("A")) > 20
    ys, xs = np.where(a)
    return im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))

def key_black(path):
    """Remove a black background by flood fill from the image edges."""
    rgb = np.array(Image.open(path).convert("RGB"))
    h, w, _ = rgb.shape
    dark = rgb.max(axis=2) < 28
    bg = np.zeros((h, w), bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if dark[y, x] and not bg[y, x]:
                bg[y, x] = True; q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if dark[y, x] and not bg[y, x]:
                bg[y, x] = True; q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and dark[ny, nx] and not bg[ny, nx]:
                bg[ny, nx] = True; q.append((ny, nx))
    alpha = np.where(bg, 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([rgb, alpha]), "RGBA")

def load_art(rel):
    path = os.path.join(SRC, rel)
    if rel.lower().endswith(".jpg"):
        return bbox_crop(key_black(path))
    return bbox_crop(Image.open(path).convert("RGBA"))

def split_views(rel):
    im = Image.open(os.path.join(SRC, rel)).convert("RGBA")
    a = np.array(im.getchannel("A")) > 128
    col = a.any(axis=0)
    parts, start = [], None
    for x, v in enumerate(list(col) + [False]):
        if v and start is None:
            start = x
        elif not v and start is not None:
            if x - start > 50:
                parts.append(bbox_crop(im.crop((start, 0, x, im.height))))
            start = None
    return parts

def fit(im, box_w, box_h):
    s = min(box_w / im.width, box_h / im.height)
    return im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)

def main():
    # Terrain sheets: 4096x3072 (512 px tiles) -> 2048x1536 (256 px tiles)
    for mat in ("mud", "copper", "algae"):
        im = Image.open(os.path.join(SRC, "tilesets", mat, f"{mat}_sheet.png")).convert("RGBA")
        save(im.resize((8 * TILE, 6 * TILE), Image.LANCZOS), f"tiles/{mat}.png")
    # Characters: 1.5 tiles tall
    h = int(1.5 * TILE)
    t, a = split_views("characters/miner/miner_towards_away.png")
    w_, e = split_views("characters/miner/miner_west_east.png")
    for name, im in (("towards", t), ("away", a), ("west", w_), ("east", e)):
        save(fit(im, 10 * TILE, h), f"characters/miner_{name}.png")
    t, a, e = split_views("characters/builder/builder_towards_away_east.png")
    for name, im in (("towards", t), ("away", a), ("east", e)):
        save(fit(im, 10 * TILE, h), f"characters/builder_{name}.png")
    save(fit(e, 10 * TILE, h).transpose(Image.FLIP_LEFT_RIGHT), "characters/builder_west.png")
    # Buildings: fitted into their draw box (tiles) from buildings.json
    with open(os.path.join(ROOT, "game", "data", "buildings.json")) as f:
        buildings = json.load(f)
    for key, b in buildings.items():
        # One scale for all states so swapping states (e.g. toilet door) doesn't resize the art.
        ims = {state: load_art(rel) for state, rel in b["art"].items()}
        bw, bh = b["draw"][0] * TILE, b["draw"][1] * TILE
        s = min(min(bw / im.width, bh / im.height) for im in ims.values())
        for state, im in ims.items():
            out = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
            save(out, f"buildings/{key}_{state}.png")
    # Basic pieces, UI, effects
    save(load_art("buildings/basic/ladder.png").resize((TILE * 96 // 124, TILE), Image.LANCZOS), "buildings/ladder.png")
    save(load_art("buildings/basic/floor_built.png").resize((TILE, TILE), Image.LANCZOS), "buildings/floor_built.png")
    for sub in ("ui/buttons", "ui/resources", "ui/alerts", "effects/smoke"):
        for fn in sorted(os.listdir(os.path.join(SRC, sub))):
            if fn.endswith(".png"):
                save(Image.open(os.path.join(SRC, sub, fn)).convert("RGBA"), f"{sub.split('/')[-1]}/{fn}")
    print("runtime art written to", OUT)

if __name__ == "__main__":
    main()
