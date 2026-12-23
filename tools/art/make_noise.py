"""Draws assets/shaders/noise.png: the soft noise behind the washes, hatching and paper.

The ink shaders used to work this out for every pixel; looking it up is far quicker.
Run from the project folder (needs numpy and Pillow): python3 tools/art/make_noise.py
"""

import numpy as np
from PIL import Image

CELLS = 64  # The pattern repeats after this many cells (NOISE_CELLS in the shaders).
STEPS = 4  # Pixels per cell.

values = np.random.default_rng(7).random((CELLS, CELLS))
at = (np.arange(CELLS * STEPS) + 0.5) / STEPS
cell = at.astype(int)
ease = at - cell
ease = ease * ease * (3.0 - 2.0 * ease)
after = (cell + 1) % CELLS


def row(y: np.ndarray) -> np.ndarray:
    left = values[np.ix_(y, cell)]
    right = values[np.ix_(y, after)]
    return left + (right - left) * ease


top = row(cell)
bottom = row(after)
noise = top + (bottom - top) * ease[:, None]
Image.fromarray((noise * 255.0 + 0.5).astype(np.uint8)).save("assets/shaders/noise.png")
