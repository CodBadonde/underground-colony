#!/usr/bin/env python3
"""Cut Conor's art out of a black background and save a transparent PNG next to it.

    python3 tools/remove_black_bg.py game/assets/buildings/grill/grill_sheet.jpg [more files...]

Writes <name>.png beside each input (the original stays untouched).

Method:
1. Hard background: flood fill from the image edges through near-black pixels.
2. Soft edge: continue the flood through dim, greyish pixels (smoke, glow, dark fringes).
   Those get alpha from their brightness and their colour "un-multiplied" from black, so
   smoke stays see-through instead of becoming grey blobs.
3. Everything the flood never reached is the object and stays fully opaque, including dark
   outlines and shadows inside it.
"""
import os
import sys
from collections import deque

import numpy as np
from PIL import Image

HARD = 28      # max channel below this = background black
SOFT = 48      # only very dark fringes get partial alpha (smoke stays solid; looks fine on the dark back wall)
SOFT_SAT = 0.35


def flood(seed_mask, passable):
    h, w = passable.shape
    seen = seed_mask.copy()
    q = deque(zip(*np.nonzero(seed_mask)))
    while q:
        y, x = q.popleft()
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= ny < h and 0 <= nx < w and passable[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True
                q.append((ny, nx))
    return seen


def cut(path):
    rgb = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    mx = rgb.max(axis=2)
    mn = rgb.min(axis=2)
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1), 0)
    dark = mx < HARD
    border = np.zeros_like(dark)
    border[0, :] = border[-1, :] = border[:, 0] = border[:, -1] = True
    hard_bg = flood(dark & border, dark)
    soft = flood(hard_bg, (mx < SOFT) & (sat < SOFT_SAT)) & ~hard_bg

    alpha = np.ones(mx.shape, np.float32)
    alpha[hard_bg] = 0.0
    a_soft = np.clip((mx - HARD) / (SOFT - HARD), 0.0, 1.0)
    alpha[soft] = a_soft[soft]
    out = rgb.copy()
    # un-multiply soft pixels from black so their colour stays right when made see-through
    m = soft & (alpha > 0.02)
    out[m] = np.clip(rgb[m] / alpha[m, None], 0, 255)
    rgba = np.dstack([out, alpha * 255]).astype(np.uint8)
    dst = os.path.splitext(path)[0] + ".png"
    Image.fromarray(rgba, "RGBA").save(dst)
    return dst


if __name__ == "__main__":
    for p in sys.argv[1:]:
        print(cut(p))
