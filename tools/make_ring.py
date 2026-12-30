#!/usr/bin/env python3
"""Draw the two textures of the floating ring (modules/FloatRing.lua): media/ring/track.tga and media/ring/arc.tga.

    python3 tools/make_ring.py        # from the repo root; needs Pillow

Both are white with the shape in the alpha, so that the addon gives them their color. The track is the whole circle. The arc
is one sixteenth of it, at the top, a little longer at both ends so that two beside each other show no seam; the addon turns
sixteen of them into place, since the client can turn a texture and cannot draw an arc.
"""
import os
from PIL import Image, ImageDraw

SIZE, TIMES = 128, 8          # each side, and how much larger it is drawn before it is made smooth
CENTER = SIZE * TIMES / 2
TRACK = (63.0, 52.5)          # outer and inner radius, on a side of 128
ARC = (61.5, 54.0)            # a hair of the track shows on both sides of an arc
SLOTS, OVERLAP = 16, 1.0      # arcs in the circle, and the degrees each has too much at each end


def box(radius):
    r = radius * TIMES
    return [CENTER - r, CENTER - r, CENTER + r, CENTER + r]


def band(radii, start, end):
    mask = Image.new("L", (SIZE * TIMES, SIZE * TIMES), 0)
    draw = ImageDraw.Draw(mask)
    draw.pieslice(box(radii[0]), start, end, fill=255)
    draw.ellipse(box(radii[1]), fill=0)
    return mask.resize((SIZE, SIZE), Image.LANCZOS)


def save(name, mask):
    image = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    image.putalpha(mask)
    path = os.path.join("media", "ring", name)
    image.save(path)
    print(path, image.size)


half = 360 / SLOTS / 2 + OVERLAP
save("track.tga", band(TRACK, 0, 360))
save("arc.tga", band(ARC, -90 - half, -90 + half))
