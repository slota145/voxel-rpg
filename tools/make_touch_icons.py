#!/usr/bin/env python3
"""Draws the touch buttons for fighting (assets/ui/touch_*.png) in the style of the jump button.

Usage: python3 tools/make_touch_icons.py   (needs Pillow). The images are committed, so this only runs
when the icons change.
"""
import math
import os

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui")
SS = 4  # supersampling
BG = (30, 40, 70, 120)
BG_PRESSED = (92, 158, 69, 200)
RING = (255, 255, 255, 150)
WHITE = (255, 255, 255, 235)


def sword(d, s, cx, cy, angle, length, width):
    """A sword icon: blade, guard and grip, rotated by angle (degrees, 0 = blade up)."""
    a = math.radians(angle)
    ux, uy = math.sin(a), -math.cos(a)  # along the blade
    px, py = -uy, ux  # across

    def pt(u, p):
        return ((cx + ux * u + px * p) * s, (cy + uy * u + py * p) * s)

    blade = [pt(-0.05 * length, -width), pt(0.82 * length, -width), pt(length, 0), pt(0.82 * length, width), pt(-0.05 * length, width)]
    d.polygon(blade, fill=WHITE)
    guard = [pt(-0.08 * length, -width * 3.2), pt(-0.02 * length, -width * 3.2), pt(-0.02 * length, width * 3.2), pt(-0.08 * length, width * 3.2)]
    d.polygon(guard, fill=WHITE)
    grip = [pt(-0.32 * length, -width * 0.8), pt(-0.08 * length, -width * 0.8), pt(-0.08 * length, width * 0.8), pt(-0.32 * length, width * 0.8)]
    d.polygon(grip, fill=WHITE)
    r = width * 1.3
    c = pt(-0.36 * length, 0)
    d.ellipse([c[0] - r * s, c[1] - r * s, c[0] + r * s, c[1] + r * s], fill=WHITE)


def attack(d, s, c):
    sword(d, s, c, c + 4, 40, 62, 6)


def heavy(d, s, c):
    sword(d, s, c - 15, c + 8, 35, 58, 6)
    sword(d, s, c + 15, c + 8, -35, 58, 6)


def dodge(d, s, c):
    # a curved arrow: most of a circle with an arrow head
    r = 30
    box = [(c - r) * s, (c - r) * s, (c + r) * s, (c + r) * s]
    d.arc(box, 200, 500, fill=WHITE, width=11 * s)
    a = math.radians(500 - 360)
    tip = (c + r * math.cos(a), c + r * math.sin(a))
    tx, ty = -math.sin(a), math.cos(a)  # direction of travel
    nx, ny = math.cos(a), math.sin(a)
    head = [
        ((tip[0] + tx * 16) * s, (tip[1] + ty * 16) * s),
        ((tip[0] + nx * 15 - tx * 4) * s, (tip[1] + ny * 15 - ty * 4) * s),
        ((tip[0] - nx * 15 - tx * 4) * s, (tip[1] - ny * 15 - ty * 4) * s),
    ]
    d.polygon(head, fill=WHITE)


def block(d, s, c):
    w, top, bottom = 30, c - 34, c + 38
    shield = [(c - w, top), (c + w, top), (c + w, c + 2), (c, bottom), (c - w, c + 2)]
    d.polygon([(x * s, y * s) for x, y in shield], fill=WHITE)
    inner = [(c - w + 9, top + 9), (c + w - 9, top + 9), (c + w - 9, c), (c, bottom - 12), (c - w + 9, c)]
    d.polygon([(x * s, y * s) for x, y in inner], fill=(0, 0, 0, 0))
    d.rectangle([(c - 3) * s, (top + 9) * s, (c + 3) * s, (bottom - 14) * s], fill=WHITE)


def make(name, draw_icon, size):
    for suffix, bg in (("", BG), ("_pressed", BG_PRESSED)):
        img = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        m = 0
        d.ellipse([m, m, size * SS - m, size * SS - m], fill=bg)
        d.ellipse([m, m, size * SS - m, size * SS - m], outline=RING, width=round(size / 160 * 8) * SS)
        icon = Image.new("RGBA", img.size, (0, 0, 0, 0))
        di = ImageDraw.Draw(icon)
        scale = size / 160.0
        # icons are drawn for a 160 px button and scaled
        sub = Image.new("RGBA", (160 * SS, 160 * SS), (0, 0, 0, 0))
        draw_icon(ImageDraw.Draw(sub), SS, 80)
        sub = sub.resize(img.size, Image.LANCZOS) if scale != 1.0 else sub
        img.alpha_composite(sub)
        img = img.resize((size, size), Image.LANCZOS)
        img.save(os.path.join(OUT, "touch_%s%s.png" % (name, suffix)))


make("attack", attack, 200)
make("heavy", heavy, 140)
make("dodge", dodge, 140)
make("block", block, 140)
