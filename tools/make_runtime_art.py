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

def _luma(im):
    a = np.asarray(im, dtype=np.float32)
    return (a[..., 0] * 0.3 + a[..., 1] * 0.59 + a[..., 2] * 0.11) * (a[..., 3] / 255.0)


def align_frames(ims):
    """Line up the states and animation frames of one building (Conor 2026-12-20: animations
    must not bob). Each image is matched to the first one on its lower body (smoke and flames on
    top are ignored), then all are placed on one canvas and cropped to one shared box."""
    names = list(ims)
    ref = ims[names[0]]
    P = 80
    W = max(i.width for i in ims.values()) + 2 * P
    H = max(i.height for i in ims.values()) + 2 * P
    def canvas(im, dx, dy):
        c = Image.new("RGBA", (W, H))
        c.alpha_composite(im, (P + dx, H - P - im.height + dy))
        return c
    ref_c = canvas(ref, 0, 0)
    y0 = int(H - P - ref.height * 0.55)
    ref_l = _luma(ref_c)[y0:]
    q = 4
    ref_q = _luma(ref_c.resize((W // q, H // q)))[y0 // q:]
    out = {names[0]: ref_c}
    for n in names[1:]:
        im = ims[n]
        # Coarse search on quarter-size arrays (shift with numpy), then refine at full size.
        base = _luma(canvas(im, 0, 0).resize((W // q, H // q)))
        best = (1e30, 0, 0)
        for dy in range(-16, 17):
            for dx in range(-16, 17):
                c = np.roll(np.roll(base, dy, axis=0), dx, axis=1)[y0 // q:]
                sc = np.abs(c - ref_q).sum()
                if sc < best[0]:
                    best = (sc, dx * q, dy * q)
        _, bx, by = best
        best = (1e30, bx, by)
        full = _luma(canvas(im, 0, 0))
        for dy in range(by - 3, by + 4):
            for dx in range(bx - 3, bx + 4):
                sc = np.abs(np.roll(np.roll(full, dy, axis=0), dx, axis=1)[y0:] - ref_l).sum()
                if sc < best[0]:
                    best = (sc, dx, dy)
        out[n] = canvas(im, best[1], best[2])
    boxes = [c.getbbox() for c in out.values()]
    box = (min(x[0] for x in boxes), min(x[1] for x in boxes), max(x[2] for x in boxes), max(x[3] for x in boxes))
    return {k: c.crop(box) for k, c in out.items()}


def fit(im, box_w, box_h):
    s = min(box_w / im.width, box_h / im.height)
    return im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)

def split_grid(rel, names):
    """Split an icon sheet into items by transparent gaps (rows, then columns)."""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from split_ui_sheet import runs
    im = Image.open(os.path.join(SRC, rel)).convert("RGBA")
    a = np.array(im)[:, :, 3] > 20
    boxes = []
    for y0, y1 in runs(a.any(axis=1)):
        for x0, x1 in runs(a[y0:y1].any(axis=0)):
            boxes.append(bbox_crop(im.crop((x0, y0, x1, y1))))
    if len(boxes) != len(names):
        sys.exit(f"{rel}: expected {len(names)} items, found {len(boxes)}")
    return dict(zip(names, boxes))

def fit_height(im, h):
    return im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS)

ARCHETYPES = ["miner", "builder", "farmer", "scientist", "mechanic", "cook", "medic", "survivor",
              "explorer", "rancher", "electrician", "botanist"]

def main():
    with open(os.path.join(ROOT, "game", "data", "game_rules.json")) as f:
        rules = json.load(f)
    with open(os.path.join(ROOT, "game", "data", "buildings.json")) as f:
        buildings = json.load(f)
    # Terrain sheets: 4096x3072 (512 px tiles) -> 2048x1536 (256 px tiles)
    for mat in rules["materials"]:
        im = Image.open(os.path.join(SRC, "tilesets", mat, f"{mat}_sheet.png")).convert("RGBA")
        save(im.resize((8 * TILE, 6 * TILE), Image.LANCZOS), f"tiles/{mat}.png")
    # Characters: 1.5 tiles tall. West = east flipped, except the miner who has his own west view.
    h = int(1.5 * TILE)
    for kind in ARCHETYPES:
        if kind == "miner":
            t, a = split_views("characters/miner/miner_towards_away.png")
            w_, e = split_views("characters/miner/miner_west_east.png")
        else:
            t, a, e = split_views(f"characters/{kind}/{kind}_towards_away_east.png")
            w_ = e.transpose(Image.FLIP_LEFT_RIGHT)
        for name, im in (("towards", t), ("away", a), ("west", w_), ("east", e)):
            save(fit_height(im, h), f"characters/{kind}_{name}.png")
    # Buildings: fitted into their draw box (tiles). One scale for all states and frames of a
    # building so swapping images never resizes it.
    for key, b in buildings.items():
        if key.startswith("_"):
            continue
        ims = {}
        for state, rel in b["art"].items():
            if isinstance(rel, list):
                for i, r in enumerate(rel, start=1):
                    ims[f"{state}_{i}"] = load_art(r)
            else:
                ims[state] = load_art(rel)
        if len(ims) > 1:
            ims = align_frames(ims)  # every state/frame the same size, machine body in one place
        bw, bh = b["draw"][0] * TILE, b["draw"][1] * TILE
        s = min(min(bw / im.width, bh / im.height) for im in ims.values())
        for state, im in ims.items():
            out = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
            save(out, f"buildings/{key}_{state}.png")
    # Dug-out background (Conor 2026-12-20): tiled behind the terrain, 1024 px source -> 512.
    bg = Image.open(os.path.join(SRC, "backgrounds", "dug_out.jpg")).convert("RGB")
    save(bg.resize((2 * TILE, 2 * TILE), Image.LANCZOS), "backgrounds/dug_out.png")
    # Extras drawn by the world view
    save(fit(load_art("buildings/water_spring/water_spring.png"), TILE * 1.3, TILE * 0.9), "buildings/water_spring.png")
    for stage in ("planted", "growing", "ready"):
        save(fit_height(load_art(f"buildings/planter/mushroom_{stage}.png"), int(TILE * 0.9)), f"buildings/mushroom_{stage}.png")
    save(load_art("buildings/basic/ladder.png").resize((TILE * 96 // 124, TILE), Image.LANCZOS), "buildings/ladder.png")
    save(load_art("buildings/basic/floor_built.png").resize((TILE, TILE), Image.LANCZOS), "buildings/floor_built.png")
    # UI
    for sub in ("ui/buttons", "ui/resources", "ui/alerts", "effects/smoke"):
        for fn in sorted(os.listdir(os.path.join(SRC, sub))):
            if fn.endswith(".png"):
                save(Image.open(os.path.join(SRC, sub, fn)).convert("RGBA"), f"{sub.split('/')[-1]}/{fn}")
    icons = split_grid("source_sheets/ui_icons_2026-12-19.png",
                       ["res_coal", "res_power", "res_raw_mushroom", "res_meal", "res_ration",
                        "need_hunger", "need_toilet", "need_hygiene", "need_energy", "need_health"])
    icons.update(split_grid("source_sheets/ui_warnings_2026-12-19.png",
                            ["warn_oxygen", "warn_food", "warn_water", "warn_power", "warn_off", "btn_switch"]))
    for name, im in icons.items():
        folder = {"res": "resources", "nee": "needs", "war": "alerts", "btn": "buttons"}[name[:3]]
        save(fit(im, 160, 160), f"{folder}/{name}.png")
    panel = Image.open(os.path.join(SRC, "ui/panels/panel_frame.png")).convert("RGBA")
    save(bbox_crop(panel), "ui/panel_frame.png")
    print("runtime art written to", OUT)

if __name__ == "__main__":
    main()
