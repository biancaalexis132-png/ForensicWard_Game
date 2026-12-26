#!/usr/bin/env python3
"""Draws the tileable grime texture for the closed historic wing and Ward Zero
(PeriodFinish): the shared wall grain, tiled 4x4 so its scale matches the
upstairs walls, darkened by large soft damp blotches and a few drip streaks.
Deterministic (fixed seed). Writes assets/textures/period_finish/grime.png.

    python3 tools/textures/make_period_grime.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
GRAIN = ROOT / "assets/textures/environment_finish/grain.png"
OUT = ROOT / "assets/textures/period_finish/grime.png"
SIZE = 1024
rng = np.random.default_rng(1968)


def tileable_noise(cells: int) -> np.ndarray:
    """Smooth value noise that wraps at the edges, in 0..1."""
    grid = rng.random((cells, cells))
    coords = np.arange(SIZE) * cells / SIZE
    i0 = np.floor(coords).astype(int) % cells
    i1 = (i0 + 1) % cells
    t = coords - np.floor(coords)
    t = t * t * (3 - 2 * t)
    rows = grid[i0][:, i0] * (1 - t)[None, :] + grid[i0][:, i1] * t[None, :]
    rows1 = grid[i1][:, i0] * (1 - t)[None, :] + grid[i1][:, i1] * t[None, :]
    return rows * (1 - t)[:, None] + rows1 * t[:, None]


grain = np.asarray(Image.open(GRAIN).convert("RGB").resize((SIZE // 4, SIZE // 4)), dtype=np.float32) / 255.0
base = np.tile(grain, (4, 4, 1))
blotch = 0.55 * tileable_noise(4) + 0.3 * tileable_noise(9) + 0.15 * tileable_noise(23)
stain = np.clip((blotch - 0.45) * 2.2, 0.0, 1.0)
shade = 1.0 - 0.38 * stain
# A few drip streaks: thin vertical runs that fade downwards.
streaks = np.zeros((SIZE, SIZE), dtype=np.float32)
for _ in range(9):
    x = int(rng.integers(0, SIZE))
    top = int(rng.integers(0, SIZE))
    length = int(rng.integers(SIZE // 8, SIZE // 3))
    width = int(rng.integers(5, 12))
    for k in range(length):
        y = (top + k) % SIZE
        fade = 1.0 - k / length
        for w in range(-width, width + 1):
            streaks[y, (x + w) % SIZE] = max(streaks[y, (x + w) % SIZE], 0.22 * fade * (1 - abs(w) / (width + 1)))
blurred = Image.fromarray((streaks * 255).astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(4))
streaks = np.asarray(blurred, dtype=np.float32) / 255.0
shade *= 1.0 - streaks
# Damp leaves a slight yellow-green cast in the darker patches.
tint = np.stack([1.0 - 0.06 * stain, 1.0 - 0.02 * stain, 1.0 - 0.14 * stain], axis=-1)
image = np.clip(base * shade[..., None] * tint, 0.0, 1.0)
OUT.parent.mkdir(parents=True, exist_ok=True)
Image.fromarray((image * 255).astype(np.uint8), "RGB").save(OUT)
print("wrote", OUT.relative_to(ROOT))
