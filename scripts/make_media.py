#!/usr/bin/env python3
"""Generate the wheel textures in ConsumableWheel/media/ (white RGB, shape in alpha).

Run again after changing a shape: python3 scripts/make_media.py
"""
import math
import struct
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "ConsumableWheel" / "media"
SIZE = 256


def write_tga(name, alpha):
    """alpha(x, y) -> 0..1, with x, y in -1..1 and y up."""
    pixels = bytearray()
    for row in range(SIZE):
        y = 1 - (row + 0.5) * 2 / SIZE
        for col in range(SIZE):
            x = (col + 0.5) * 2 / SIZE - 1
            a = max(0.0, min(1.0, alpha(x, y)))
            pixels += bytes((255, 255, 255, round(a * 255)))
    # Uncompressed 32-bit true colour, top-left origin.
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    (OUT / name).write_bytes(header + pixels)


def smooth(edge0, edge1, v):
    t = max(0.0, min(1.0, (v - edge0) / (edge1 - edge0)))
    return t * t * (3 - 2 * t)


def half_mask(x, y):
    # Upper half visible, with a soft edge one pixel wide.
    return smooth(-1 / SIZE, 1 / SIZE, y)


def slice_glow(x, y):
    # Ring light: fades in past the hub, peaks near the buttons, fades out at the rim.
    r = math.hypot(x, y)
    return smooth(0.12, 0.45, r) * (1 - smooth(0.8, 1.0, r))


def ring(x, y):
    # Thin circle for the hub.
    r = math.hypot(x, y)
    return 1 - smooth(0.0, 0.06, abs(r - 0.88))


OUT.mkdir(parents=True, exist_ok=True)
write_tga("HalfMask.tga", half_mask)
write_tga("SliceGlow.tga", slice_glow)
write_tga("Ring.tga", ring)
print("wrote", ", ".join(p.name for p in sorted(OUT.glob("*.tga"))))
