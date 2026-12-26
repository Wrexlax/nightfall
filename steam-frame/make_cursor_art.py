#!/usr/bin/env python3
"""Draws the VR cursor's pictures (src/assets/cursors/*.png) from KDE's Breeze
cursors (steam-frame/cursors-breeze/*.svg; see the README there for where they
come from and their licence, LGPL v3 or later).

Run from the repository root, with cairosvg and Pillow installed:
    python3 steam-frame/make_cursor_art.py

Each picture has two parts, a white fill and a solid black outline, so that
PcCursorShapes can put the picked colour in the fill and turn the outline
white on a dark one. For that the soft shadow is left out, the outline is made
solid, and the coloured parts become fill or outline. Every shape is 256 x 256
except the arrow, 176 x 256 (it is shown 44 x 64). The point of each shape, as
a fraction of its picture, is printed; it goes in PcCursorShapes.HOT_SPOTS,
and the turning part of Wait and Busy in PcCursorShapes.SPINNERS.
"""
import io
import re

import cairosvg
from PIL import Image

SRC = "steam-frame/cursors-breeze/%s.svg"
OUT = "src/assets/cursors/%s.png"
SIDE = 64.0         # the square the app shows a shape in, in its own units
PX = 4              # pixels a unit in the files
FINE = 40           # pixels an SVG unit while drawing
GAP = 2.0           # clear space around a shape, so its outline isn't on the edge
SCALE = (SIDE - 2 * GAP) / 20.15  # an SVG unit in ours: the arrow as tall as fits

## Each shape's point in its SVG, from Breeze's own metadata.json files.
POINTS = {
    "arrow": (4, 4), "busy": (4, 4), "link": (16.5, 4), "text": (16.5, 15.5),
    "resize-we": (16.5, 15.5), "resize-ns": (16.5, 15.5),
    "resize-nwse": (16.5, 15.5), "resize-nesw": (16.5, 15.5),
    "move": (15.5, 15.5), "cross": (17.5, 17.5), "no": (16, 15), "wait": (16, 15),
    "grab": (16, 16), "grabbing": (16, 16), "zoom-in": (15.5, 15.5), "zoom-out": (15.5, 15.5),
    "copy": (4, 4), "alias": (4, 4), "help": (4, 4), "col-resize": (16.5, 15.5), "row-resize": (16.5, 15.5),
    "vertical-text": (16.5, 15.5), "cell": (15.5, 15.5), "scroll": (15.5, 15.5), "up": (15.5, 4.5), "pen": (3, 29),
}

## Shapes with the arrow in them: their tip near the corner, like the arrow's.
WITH_ARROW = ("busy", "copy", "alias", "help")


## The turning part of the two busy shapes: its middle and radius in the SVG.
## Breeze has 23 pictures of it, 30 ms and 15 degrees apart; the app turns the
## first one instead (PcCursorShapes.SPINNERS).
SPINNERS = {"wait": (16, 15, 9.6), "busy": (20.5, 22.5, 5.1)}


def two_parts(name, svg):
    svg = re.sub(r'<path[^>]*(filter="url|opacity="\.2"|id="hotspot")[^>]*/>', "", svg)  # shadow, mark
    svg = svg.replace(' opacity=".6"', "")                          # the outline, solid
    svg = re.sub(r'fill="url\(#linearGradient\d+\)"', 'fill="#fff"', svg)
    svg = svg.replace("#ed1515", "#000")                            # the bar of "not allowed"
    svg = re.sub("#11d116|#18c087|#3daee9", "#000", svg)            # the badges of copy, alias, help
    if name in SPINNERS:                # its two arms: outline, and between the two
        return svg.replace("#46a7ac", "#000").replace("#d4497f", "#999")
    return svg.replace("#46a7ac", "#fff").replace("#d4497f", "#fff")  # the dots in the middle


def draw(name, same_as=None):
    """same_as: a shape's scale to keep, so that the hand closes without changing size."""
    svg = two_parts(name, open(SRC % name, encoding="utf-8").read())
    big = Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(), output_width=32 * FINE,
                                                 output_height=32 * FINE))).convert("RGBA")
    left, top, right, bottom = [v / FINE for v in big.getchannel("A").point(lambda a: 255 if a > 4 else 0).getbbox()]
    wide = 44.0 if name == "arrow" else SIDE
    scale = min(SCALE, (wide - 2 * GAP) / (right - left), (SIDE - 2 * GAP) / (bottom - top))
    scale = same_as or scale
    if name == "arrow" or name in WITH_ARROW:       # their tip near the corner
        x0, y0 = left - GAP / scale, top - GAP / scale
    else:
        x0, y0 = (left + right - SIDE / scale) / 2, (top + bottom - SIDE / scale) / 2
    size = (round(wide * PX), round(SIDE * PX))
    step = FINE / scale / PX / 4        # drawn four times as fine, then averaged
    # The fill's share on its own, so that no picture has a gray rim.
    fill = big.getchannel("R")
    alpha = big.getchannel("A")
    parts = [p.transform((size[0] * 4, size[1] * 4), Image.AFFINE, (step, 0, x0 * FINE, 0, step, y0 * FINE),
                         Image.BILINEAR).resize(size, Image.BOX) for p in (fill, alpha)]
    Image.merge("RGBA", [parts[0]] * 3 + [parts[1]]).save(OUT % name, optimize=True)
    x, y = POINTS[name]
    print("%-12s %.4f %.4f" % (name, (x - x0) * scale / wide, (y - y0) * scale / SIDE))
    if name in SPINNERS:
        x, y, radius = SPINNERS[name]
        print("%-12s %.4f %.4f %.4f turns" % (name, (x - x0) * scale / SIDE, (y - y0) * scale / SIDE, radius * scale / SIDE))
    return scale


if __name__ == "__main__":
    scales = {}
    for shape in POINTS:
        scales[shape] = draw(shape, scales["grab"] if shape == "grabbing" else None)
