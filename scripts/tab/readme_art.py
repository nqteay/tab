#!/usr/bin/env python3
"""Draws the README's pictures into docs/tab/ as SVG: black, minimal, in Tab's LED-pixel look.

    python3 scripts/tab/readme_art.py          writes every picture
    python3 scripts/tab/readme_art.py --check  fails if a committed picture differs from what this draws

The pixel font and icons are read from src/tab/NateayTheme.swift, so the README always matches the app. GitHub shows
README pictures with <img>, so they may use CSS animation but no scripts, links, web fonts or outside files. Nothing
blinks: the only motion is the selection sliding from window to window, and it stops for people who ask their system
for reduced motion. Python 3 standard library only.
"""
from __future__ import annotations

import math
import os
import re
import sys
from typing import Dict, List, Tuple
from xml.parsers import expat

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs", "tab")

# The app's palette (NateayTheme.swift).
VOID, PANEL, PILL, HAIR, EDGE = "#000000", "#0b0b0b", "#141414", "#1a1a1a", "#2a2a2a"
INK, DIM, FAINT = "#f4f4f4", "#9a9a9a", "#4a4a4a"
MONO = "ui-monospace,SFMono-Regular,'SF Mono',Menlo,Consolas,monospace"

THEME = open(os.path.join(ROOT, "src", "tab", "NateayTheme.swift"), encoding="utf-8").read()
GLYPHS: Dict[str, str] = dict(re.findall(r'"(.)": "([01/]+)"', THEME))
ICONS: Dict[str, List[str]] = {name: re.findall(r'"([01]{7})"', rows)
                               for name, rows in re.findall(r"case \.(\w+): return \[(.*?)\]", THEME)}
ICONS["tab"] = ["000000001", "000010001", "000001001", "111111101", "000001001", "000010001", "000000001"]  # ⇥


def n(value: float) -> str:
    return ("%.2f" % value).rstrip("0").rstrip(".")


# --- LED pixels -----------------------------------------------------------------------------------------------------

def text_rows(text: str) -> List[str]:
    rows = [""] * 7
    for i, ch in enumerate(text.upper()):
        glyph = GLYPHS.get(ch, GLYPHS[" "]).split("/")
        for r in range(7):
            rows[r] += glyph[r] + ("0" if i < len(text) - 1 else "")
    return rows


def pixels(rows: List[str], x: float, y: float, pitch: float, color: str, unlit: str = "", share: float = 0.78,
           opacity: float = 1.0) -> str:
    """Rounded square dots, like PixelGrid in the app: `share` of the pitch is the dot, the rest the gap."""
    dot, radius = pitch * share, pitch * share * 0.22
    path = {"1": [], "0": []}
    for r, row in enumerate(rows):
        for c, bit in enumerate(row):
            path[bit].append("M%s %sh%sv%sh-%sz" % (n(x + c * pitch), n(y + r * pitch), n(dot), n(dot), n(dot)))
    out = []
    if unlit:
        out.append('<path d="%s" fill="%s"/>' % ("".join(path["0"]), unlit))
    out.append('<path d="%s" fill="%s"%s stroke="%s" stroke-width="%s" stroke-linejoin="round"/>' % (
        "".join(path["1"]), color, "" if opacity == 1 else ' opacity="%s"' % n(opacity), color, n(radius)))
    return "".join(out)


def width(rows: List[str], pitch: float, share: float = 0.78) -> float:
    return max(len(r) for r in rows) * pitch - pitch * (1 - share)


def mono(x: float, y: float, text: str, size: float, color: str = DIM, anchor: str = "start", weight: int = 400,
         spacing: float = 0) -> str:
    return '<text x="%s" y="%s" font-family="%s" font-size="%s" fill="%s" text-anchor="%s" font-weight="%d"%s>%s</text>' % (
        n(x), n(y), MONO, n(size), color, anchor, weight, ' letter-spacing="%s"' % n(spacing) if spacing else "",
        text.replace("&", "&amp;").replace("<", "&lt;"))


# --- The night scene: a moon, ridges and a lake, dithered into nine greys ---------------------------------------------

GREYS = ["#000000", "#0a0a0a", "#111111", "#191919", "#242424", "#383838", "#8d8d8d", "#d6d6d6", "#f4f4f4"]
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def noise(x: int, y: int) -> float:
    v = math.sin(x * 127.1 + y * 311.7) * 43758.5453
    return v - math.floor(v)


def ridge(x: float, base: float, height: float, seed: float) -> float:
    return base - height * (0.5 + 0.28 * math.sin(x * 0.045 + seed) + 0.16 * math.sin(x * 0.11 + seed * 2.3)
                            + 0.10 * math.sin(x * 0.27 + seed * 4.1) + 0.06 * math.sin(x * 0.63 + seed * 1.7))


def scene(cols: int, rows: int, moon: Tuple[float, float, float], lake: int, peaks: float = 14,
          words: Tuple[int, int] = (0, 0)) -> List[List[int]]:
    """`words` is the corner (columns, rows) that holds text: no stars there, they'd look like stray dots."""
    mx, my, mr = moon
    grid = [[0] * cols for _ in range(rows)]
    far = [ridge(x, lake, peaks, 1.3) for x in range(cols)]
    mid = [ridge(x, lake, peaks * 0.62, 4.2) for x in range(cols)]
    near = [ridge(x, lake, peaks * 0.3, 8.8) for x in range(cols)]
    for y in range(lake):
        for x in range(cols):
            t = BAYER[y % 4][x % 4] / 16
            glow = 1.9 * (y / lake) ** 2 + 1.6 * max(0, 1 - math.hypot(x - mx, (y - my) * 1.05) / (mr * 3.2)) ** 1.6
            level = min(4, int(glow) + (1 if glow - int(glow) > t else 0))
            if level == 0 and y < lake * 0.62 and noise(x, y) > 0.994 and not (x < words[0] and y < words[1]):
                level = 5 if noise(y, x) > 0.5 else 4
            d = math.hypot(x - mx, y - my)
            if d < mr:
                crater = any(math.hypot(x - mx - cx, y - my - cy) < cr for cx, cy, cr in
                             ((-0.35 * mr, -0.2 * mr, 0.22 * mr), (0.25 * mr, 0.3 * mr, 0.28 * mr), (0.1 * mr, -0.5 * mr, 0.14 * mr)))
                level = 7 if crater else 8
            elif d < mr + 0.7:
                level = 6
            if y > far[x]:
                lit = (far[max(0, x - 1)] - far[min(cols - 1, x + 1)]) * (1 if x < mx else -1) > 0
                level = 4 if lit and t < 0.55 - (y - far[x]) * 0.05 else 3
            if y > mid[x]:
                level = 3 if t < 0.35 - (y - mid[x]) * 0.06 else 2
            if y > near[x]:
                level = 1
            grid[y][x] = level
    for y in range(lake, rows):
        depth = y - lake
        for x in range(cols):
            sy = lake - 1 - int(depth * 1.6)
            level = (1 if sy > mid[x] else 2) if sy > far[x] else 0
            away = abs(x - mx + 1.6 * math.sin(y * 1.3)) / (mr * 0.34 + depth * 0.2)
            if depth % 2 == 0 and away < 1 and noise(x // 4, y * 7) < 0.86 - away * 0.3:
                level = 8 if away < 0.4 else (7 if away < 0.72 else 6)
            elif noise(x // 5, y * 3) > 0.86 and depth % 2 == 0:
                level = max(level, 2)
            grid[y][x] = level
    return grid


def paint(grid: List[List[int]], size: float, x0: float = 0, y0: float = 0) -> str:
    """One path per grey, runs of equal cells merged, so the file stays small."""
    paths: Dict[int, List[str]] = {}
    for y, row in enumerate(grid):
        x = 0
        while x < len(row):
            level, start = row[x], x
            while x < len(row) and row[x] == level:
                x += 1
            if level:
                paths.setdefault(level, []).append("M%s %sh%sv%sh-%sz" % (
                    n(x0 + start * size), n(y0 + y * size), n((x - start) * size), n(size), n((x - start) * size)))
    return '<g shape-rendering="crispEdges">%s</g>' % "".join(
        '<path d="%s" fill="%s"/>' % ("".join(d), GREYS[level]) for level, d in sorted(paths.items()))


# --- Glass, windows and the switcher ----------------------------------------------------------------------------------

DEFS = ('<linearGradient id="rim" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".34"/>'
        '<stop offset=".45" stop-color="#fff" stop-opacity=".07"/><stop offset="1" stop-color="#fff" stop-opacity=".2"/></linearGradient>'
        '<linearGradient id="sheen" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".07"/>'
        '<stop offset=".3" stop-color="#fff" stop-opacity="0"/></linearGradient>'
        '<filter id="frost" x="-5%" y="-5%" width="110%" height="110%"><feGaussianBlur stdDeviation="9"/></filter>'
        '<radialGradient id="glow"><stop offset="0" stop-color="#fff" stop-opacity=".2"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>'
        '<filter id="drop" x="-20%" y="-20%" width="140%" height="160%"><feGaussianBlur stdDeviation="26"/></filter>')


def glass(ident: str, x: float, y: float, w: float, h: float, r: float, tint: float, frost: bool = True,
          backdrop: str = '<use href="#scene"/>', shown: float = 1.0) -> str:
    rect = '<rect x="%s" y="%s" width="%s" height="%s" rx="%s"' % (n(x), n(y), n(w), n(h), n(r))
    out = ['<g>', '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="#000" opacity="%s" filter="url(#drop)"/>' % (
        n(x + 6), n(y + 22), n(w - 12), n(h - 8), n(r), n(0.75 * shown)),
        '<clipPath id="%s">%s/></clipPath>' % (ident, rect)]
    if frost and shown > 0:
        out.append('<g clip-path="url(#%s)" opacity="%s"><g filter="url(#frost)">%s</g></g>' % (ident, n(shown), backdrop))
    if tint > 0:
        out.append('%s fill="#000" opacity="%s"/>' % (rect, n(tint)))
    out.append('%s fill="url(#sheen)" opacity="%s"/>' % (rect, n(max(0.35, shown))))
    out.append('%s fill="none" stroke="url(#rim)" stroke-width="1.6" opacity="%s"/></g>' % (rect, n(max(0.5, shown))))
    return "".join(out)


def window(kind: str, x: float, y: float, w: float, h: float) -> str:
    """A little drawn window; what's in it says what it is."""
    out = ['<rect x="%s" y="%s" width="%s" height="%s" rx="7" fill="#0d0d0d" stroke="#232323"/>' % (n(x), n(y), n(w), n(h))]
    pad, ix, iy, iw, ih = 10, x + 10, y + 10, w - 20, h - 20
    if kind == "chart":
        for g in range(1, 4):
            out.append('<rect x="%s" y="%s" width="%s" height="1" fill="#1c1c1c"/>' % (n(ix), n(iy + ih * g / 4), n(iw)))
        closes = [0.30, 0.42, 0.36, 0.50, 0.44, 0.58, 0.66, 0.55, 0.70, 0.78, 0.69, 0.88]
        step = iw / len(closes)
        prev = 0.24
        for i, close in enumerate(closes):
            top, bottom = max(prev, close), min(prev, close)
            cx, up = ix + i * step + step / 2, close >= prev
            color = INK if i == len(closes) - 1 else ("#c4c4c4" if up else "#4d4d4d")
            out.append('<rect x="%s" y="%s" width="1.4" height="%s" fill="%s"/>' % (
                n(cx - 0.7), n(iy + ih * (1 - top - 0.06)), n(ih * (top - bottom + 0.12)), color))
            out.append('<rect x="%s" y="%s" width="%s" height="%s" rx="1" fill="%s"/>' % (
                n(cx - step * 0.3), n(iy + ih * (1 - top)), n(step * 0.6), n(max(2.5, ih * (top - bottom))), color))
            prev = close
    elif kind == "code":
        for i, (indent, length, shade) in enumerate([(0, .5, 1), (1, .62, 0), (2, .4, 0), (2, .55, 2), (1, .3, 0), (0, .18, 0), (0, .44, 1), (1, .7, 0)]):
            ly = iy + i * ih / 8 + 2
            out.append('<rect x="%s" y="%s" width="%s" height="%s" rx="1.5" fill="%s"/>' % (
                n(ix + indent * 10), n(ly), n((iw - indent * 10) * length), n(ih / 8 * 0.42), ["#3a3a3a", "#7c7c7c", INK][shade]))
    elif kind == "terminal":
        out.append(pixels(text_rows(">"), ix, iy + 1, 1.6, INK))
        out.append('<rect x="%s" y="%s" width="%s" height="5" rx="1.5" fill="#8a8a8a"/>' % (n(ix + 14), n(iy + 4), n(iw * 0.42)))
        for i, length in enumerate([0.72, 0.5, 0.64]):
            out.append('<rect x="%s" y="%s" width="%s" height="4" rx="1.5" fill="#333"/>' % (n(ix), n(iy + 24 + i * 13), n(iw * length)))
        out.append(pixels(text_rows(">"), ix, iy + ih - 13, 1.6, INK))
        out.append('<rect x="%s" y="%s" width="7" height="11" fill="%s"/>' % (n(ix + 14), n(iy + ih - 12), INK))
    elif kind == "web":
        out.append('<rect x="%s" y="%s" width="%s" height="9" rx="4.5" fill="#1d1d1d"/>' % (n(ix + iw * 0.18), n(iy), n(iw * 0.64)))
        out.append('<rect x="%s" y="%s" width="%s" height="%s" rx="4" fill="#1f1f1f"/>' % (n(ix), n(iy + 18), n(iw), n(ih * 0.42)))
        out.append('<circle cx="%s" cy="%s" r="%s" fill="#5a5a5a"/>' % (n(ix + iw * 0.72), n(iy + 18 + ih * 0.2), n(ih * 0.11)))
        for i, length in enumerate([0.9, 0.66]):
            out.append('<rect x="%s" y="%s" width="%s" height="4.5" rx="2" fill="#333"/>' % (n(ix), n(iy + 26 + ih * 0.42 + i * 11), n(iw * length)))
    elif kind == "music":
        bars = 22
        for i in range(bars):
            size = 0.18 + 0.72 * abs(math.sin(i * 0.61) * math.cos(i * 0.23 + 0.4))
            bw = iw / bars * 0.5
            out.append('<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="%s"/>' % (
                n(ix + i * iw / bars), n(iy + ih * (0.5 - size / 2)), n(bw), n(ih * size), n(bw / 2), INK if i < bars * 0.4 else "#454545"))
    return "".join(out)


def switcher(ident: str, x: float, y: float, w: float, h: float, tint: float, frost: bool = True, shown: float = 1.0,
             animate: bool = True, kinds: Tuple[str, ...] = ("chart", "web", "code", "terminal", "music"),
             strip: bool = True, selected: int = 0, backdrop: str = '<use href="#scene"/>', named: bool = True) -> str:
    """The switcher: glass, previews, the white selection, and the slim strip of apps without windows."""
    names = {"chart": "Chart", "code": "Code", "terminal": "Terminal", "web": "Web", "music": "Music"}
    icons = {"chart": "chart", "code": "controls", "terminal": "terminal", "web": "appearance", "music": "music"}
    pad, gap = w * 0.028, w * 0.016
    strip_h = h * 0.2 if strip else 0
    tiles = len(kinds)
    tw = (w - pad * 2 - gap * (tiles - 1)) / tiles
    th = h - pad * 2 - strip_h
    out = [glass(ident, x, y, w, h, pad + 12, tint, frost, backdrop, shown)]
    for i, kind in enumerate(kinds):
        tx, ty = x + pad + i * (tw + gap), y + pad
        scale = tw / 150
        out.append(pixels(ICONS[icons[kind]], tx + 9 * scale, ty + 11 * scale, 1.75 * scale, DIM))
        if named:
            label = mono(tx + 28 * scale, ty + 21 * scale, names[kind], 12.5 * scale, INK)
            out.append(label.replace("<text ", '<text stroke="#000" stroke-opacity=".5" stroke-width="%s" paint-order="stroke" ' % n(3 * scale), 1))
        out.append(window(kind, tx + 8 * scale, ty + 32 * scale, tw - 16 * scale, th - 40 * scale))
    sel = 'x="%s" y="%s" width="%s" height="%s" rx="%s" fill="#fff" fill-opacity=".1" stroke="%s" stroke-width="%s"' % (
        n(x + pad + selected * (tw + gap)), n(y + pad), n(tw), n(th), n(11 * tw / 150), INK, n(2.6 * tw / 150))
    out.append('<rect class="sel" %s/>' % sel if animate else "<rect %s/>" % sel)
    if animate:
        step, hold = tw + gap, 100 / tiles
        frames = []
        for i in range(tiles):
            frames.append("%s%%,%s%%{transform:translateX(%spx)}" % (n(i * hold), n(i * hold + hold * 0.74), n(i * step)))
        frames.append("100%{transform:translateX(0)}")
        out.append("<style>.sel{animation:hop %ds cubic-bezier(.3,.9,.3,1) infinite}@keyframes hop{%s}"
                   "@media (prefers-reduced-motion:reduce){.sel{animation:none}}</style>" % (tiles * 2, "".join(frames)))
    if strip:
        sy = y + h - strip_h - pad * 0.35
        out.append('<rect x="%s" y="%s" width="%s" height="1" fill="#fff" opacity=".16"/>' % (n(x + pad), n(sy), n(w - pad * 2)))
        apps = ["general", "appearance", "controls", "exceptions"]
        size = strip_h * 0.52
        total = len(apps) * size + (len(apps) - 1) * size * 0.45
        for i, app in enumerate(apps):
            ax = x + w / 2 - total / 2 + i * size * 1.45
            ay = sy + (y + h - sy - size) / 2
            out.append('<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="#121212" stroke="#2c2c2c"/>' % (n(ax), n(ay), n(size), n(size), n(size * 0.24)))
            out.append(pixels(ICONS[app], ax + size * 0.23, ay + size * 0.23, size * 0.085, "#c8c8c8"))
    return "".join(out)


# --- Pictures ---------------------------------------------------------------------------------------------------------

def svg(w: int, h: int, body: str, title: str) -> str:
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" role="img" aria-label="%s"><title>%s</title>%s</svg>\n'
            % (w, h, title, title, body))


def frame(w: int, h: int, inner: str, defs: str = "", radius: int = 22) -> str:
    return ('<defs><clipPath id="page"><rect width="%d" height="%d" rx="%d"/></clipPath>%s</defs>'
            '<g clip-path="url(#page)"><rect width="%d" height="%d" fill="%s"/>%s</g>'
            '<rect x=".75" y=".75" width="%s" height="%s" rx="%s" fill="none" stroke="%s" stroke-width="1.5"/>' % (
                w, h, radius, defs, w, h, VOID, inner, n(w - 1.5), n(h - 1.5), n(radius - 0.75), HAIR))


def key(x: float, y: float, size: float, symbol: str, glow: bool = False) -> str:
    """A keycap, drawn: ⌥ or ⇥ as plain strokes, no font needed."""
    s = size / 64
    marks = {
        "opt": "M14 19h14l12 26h12M42 19h10",
        "tab": "M14 32h30M33 21l11 11-11 11M52 19v26",
    }
    out = []
    if glow:
        out.append('<circle cx="%s" cy="%s" r="%s" fill="url(#glow)"/>' % (n(x + size / 2), n(y + size / 2), n(size * 1.15)))
    out.append('<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="#0c0c0c" stroke="#3a3a3a" stroke-width="%s"/>' % (
        n(x), n(y), n(size), n(size), n(size * 0.24), n(1.4 * s)))
    out.append('<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="none" stroke="#fff" stroke-opacity=".07"/>' % (
        n(x + 3 * s), n(y + 3 * s), n(size - 6 * s), n(size - 10 * s), n(size * 0.2)))
    out.append('<path transform="translate(%s %s) scale(%s)" d="%s" fill="none" stroke="%s" stroke-width="4.4" '
               'stroke-linecap="round" stroke-linejoin="round"/>' % (n(x), n(y), n(s), marks[symbol], INK))
    return "".join(out)


def hero_scene() -> str:
    w, h, cell = 1200, 640, 8
    grid = scene(w // cell, h // cell, (121, 32, 12), 52, words=(66, 38))
    body = ['<g id="scene">%s</g>' % paint(grid, cell)]
    word = text_rows("TAB")
    body.append(pixels(word, 64, 60, 9, INK, share=0.8))
    body.append(pixels(ICONS["tab"], 64 + width(word, 9, 0.8) + 26, 60, 9, INK, share=0.8))
    body.append(mono(65, 170, "every window, one keystroke", 25, INK))
    body.append(mono(65, 202, "a black-and-white AltTab, in Liquid Glass", 18, "#8a8a8a"))
    body.append(key(64, 228, 50, "opt"))
    body.append(key(126, 228, 50, "tab", glow=True))
    body.append(switcher("g", 170, 312, 860, 286, 0.35))
    return svg(w, h, frame(w, h, "".join(body), DEFS), "Tab: every window, one keystroke. A black-and-white AltTab, in Liquid Glass.")


def glass_strip() -> str:
    w, h, cell, sw, sh = 1200, 452, 7, 364, 301
    grid = scene(sw // cell, sh // cell, (42, 11, 8), 33, 9)
    looks = [("0%", "black glass", 1.0, True, 1.0), ("65%", "apple's glass", 0.35, True, 1.0), ("100%", "see-through", 0.0, False, 0.0)]
    gap = (w - 3 * sw) // 4
    body = ['<clipPath id="card"><rect width="%d" height="%d" rx="16"/></clipPath><g id="scene" clip-path="url(#card)"><rect width="%d" height="%d" fill="%s"/>%s</g>' % (
        sw, sh, sw, sh, VOID, paint(grid, cell))]
    body[0] = "<defs>%s</defs>" % body[0]
    for i, (percent, name, tint, frost, shown) in enumerate(looks):
        x, y = gap + i * (sw + gap), 30
        here = '<use href="#scene" x="%d" y="%d"/>' % (x, y)
        body.append(here + '<rect x="%s" y="%s" width="%s" height="%s" rx="16" fill="none" stroke="%s"/>' % (n(x + 0.5), n(y + 0.5), n(sw - 1), n(sh - 1), HAIR))
        body.append(switcher("g%d" % i, x + 26, y + 98, sw - 52, 178, tint, frost, shown, animate=False,
                             kinds=("chart", "web", "code"), backdrop=here, named=False))
        rows = text_rows(percent)
        body.append(pixels(rows, x + sw / 2 - width(rows, 4.6) / 2, 358, 4.6, INK))
        body.append(mono(x + sw / 2, 420, name, 17, DIM, "middle"))
    return svg(w, h, frame(w, h, "".join(body), DEFS),
               "Glass transparency: 0% is solid black glass, 65% is Apple's glass with a dark tint, 100% is fully see-through.")


def settings() -> str:
    w, h = 1200, 700
    x, y, sw, sh, side = 120, 48, 960, 604, 220
    out = ['<rect x="%d" y="%d" width="%d" height="%d" rx="16" fill="#000" stroke="%s"/>' % (x, y, sw, sh, EDGE),
           '<path d="M%d %dh%da16 16 0 0 1 16 16v%da16 16 0 0 1 -16 16h-%dz" fill="#000"/>' % (x + side, y, sw - side - 16, sh - 32, sw - side - 16),
           '<path d="M%d %dh%dv%dh-%da16 16 0 0 1 -16 -16v-%da16 16 0 0 1 16 -16z" fill="%s"/>' % (x + 16, y, side - 16, sh, side - 16, sh - 32, PANEL)]
    for i, c in enumerate(("#3a3a3a", "#3a3a3a", "#3a3a3a")):
        out.append('<circle cx="%d" cy="%d" r="6" fill="%s"/>' % (x + 24 + i * 20, y + 22, c))
    out.append('<rect x="%d" y="%d" width="38" height="38" rx="10" fill="#000" stroke="%s"/>' % (x + 20, y + 46, EDGE))
    out.append(pixels(ICONS["tab"], x + 27.4, y + 56, 2.6, INK))
    out.append(pixels(text_rows("TAB"), x + 70, y + 46, 2.8, INK, unlit="#141414"))
    out.append(mono(x + 70, y + 80, "open source", 11, FAINT))
    out.append('<rect x="%d" y="%d" width="%d" height="32" rx="16" fill="#161616" stroke="%s"/>' % (x + 18, y + 104, side - 36, EDGE))
    out.append(mono(x + 36, y + 125, "$ search", 13, DIM))
    for i, (icon, name) in enumerate((("appearance", "Appearance"), ("controls", "Controls"), ("general", "General"), ("exceptions", "Exceptions"))):
        ry = y + 158 + i * 38
        if i == 0:
            out.append('<rect x="%d" y="%d" width="%d" height="32" rx="8" fill="%s"/>' % (x + 12, ry, side - 24, PILL))
            out.append('<rect x="%d" y="%d" width="3" height="16" rx="1.5" fill="%s"/>' % (x + 6, ry + 8, INK))
        out.append(pixels(ICONS[icon], x + 26, ry + 8, 2.4, INK if i == 0 else DIM))
        out.append(mono(x + 54, ry + 21, name, 14, INK if i == 0 else DIM, weight=600 if i == 0 else 400))
    cx, cw = x + side + 30, sw - side - 60
    out.append(pixels(text_rows("APPEARANCE"), cx, y + 30, 4, INK, unlit="#0d0d0d"))
    for i, (name, kind) in enumerate((("Thumbnails", "thumb"), ("App Icons", "icons"), ("Titles", "titles"))):
        card_w = (cw - 32) / 3
        ax, ay = cx + i * (card_w + 16), y + 92
        out.append('<rect x="%s" y="%s" width="%s" height="130" rx="10" fill="#070707" stroke="%s" stroke-width="%s"/>' % (
            n(ax), n(ay), n(card_w), INK if i == 0 else HAIR, n(1.8 if i == 0 else 1)))
        if kind == "thumb":
            out.append(window("chart", ax + 22, ay + 22, card_w / 2 - 28, 62) + window("code", ax + card_w / 2 + 6, ay + 22, card_w / 2 - 28, 62))
            out.append('<rect x="%s" y="%s" width="%s" height="70" rx="9" fill="#fff" fill-opacity=".07" stroke="%s" stroke-width="1.6"/>' % (
                n(ax + 18), n(ay + 18), n(card_w / 2 - 20), INK))
            for k, app in enumerate(("general", "terminal", "music")):
                out.append(pixels(ICONS[app], ax + card_w / 2 - 40 + k * 30, ay + 100, 2, DIM))
        elif kind == "icons":
            for k, app in enumerate(("chart", "terminal", "appearance", "music")):
                kx, ky, ks = ax + 24 + k * (card_w - 48 - 36) / 3, ay + 46, 36
                out.append('<rect x="%s" y="%s" width="%d" height="%d" rx="9" fill="#000" stroke="%s" stroke-width="%s"/>' % (
                    n(kx), n(ky), ks, ks, INK if k == 1 else EDGE, n(1.8 if k == 1 else 1)))
                out.append(pixels(ICONS[app], kx + 9, ky + 9, 2.6, INK if k == 1 else DIM))
        else:
            for k, title in enumerate(("chart", "terminal", "web", "music")):
                ty = ay + 22 + k * 23
                if k == 1:
                    out.append('<rect x="%s" y="%s" width="%s" height="20" rx="5" fill="%s"/>' % (n(ax + 16), n(ty), n(card_w - 32), INK))
                out.append(mono(ax + 26, ty + 14.5, "> " + title, 12, VOID if k == 1 else DIM))
        out.append(mono(ax + card_w / 2, ay + 150, name, 12.5, INK if i == 0 else DIM, "middle", 600 if i == 0 else 400))
    rows = [("Size", "seg", ["SMALL", "MEDIUM", "LARGE", "AUTO"], 0), ("Theme", "seg", ["LIGHT", "DARK", "SYSTEM"], 2),
            ("Glass transparency", "slider", None, 65), ("Preview selected window", "toggle", None, 1)]
    top = y + 268
    out.append('<rect x="%s" y="%s" width="%s" height="%s" rx="12" fill="#060606" stroke="%s"/>' % (n(cx), n(top), n(cw), 64 * len(rows), HAIR))
    for i, (label, kind, options, value) in enumerate(rows):
        ry = top + i * 64
        if i:
            out.append('<rect x="%s" y="%s" width="%s" height="1" fill="%s"/>' % (n(cx + 14), n(ry), n(cw - 28), HAIR))
        out.append(mono(cx + 22, ry + (30 if label == "Glass transparency" else 37), label, 14, INK, weight=500))
        right = cx + cw - 22
        if kind == "seg":
            seg = 92
            left = right - seg * len(options)
            out.append('<rect x="%s" y="%s" width="%s" height="28" rx="9" fill="#000" stroke="%s"/>' % (n(left), n(ry + 18), seg * len(options), EDGE))
            out.append('<rect x="%s" y="%s" width="%s" height="24" rx="7" fill="%s"/>' % (n(left + seg * value + 2), n(ry + 20), seg - 4, INK))
            for k, name in enumerate(options):
                out.append(mono(left + seg * k + seg / 2, ry + 36, name, 11, VOID if k == value else DIM, "middle", 600 if k == value else 400, 1.1))
        elif kind == "slider":
            out.append(mono(cx + 22, ry + 48, "0% black glass · 100% see-through", 11, FAINT))
            out.append(mono(right, ry + 37, "65%", 13, DIM, "end"))
            left, length = right - 330, 260
            out.append('<rect x="%s" y="%s" width="%s" height="5" rx="2.5" fill="%s"/>' % (n(left), n(ry + 29.5), length, EDGE))
            out.append('<rect x="%s" y="%s" width="%s" height="5" rx="2.5" fill="%s"/>' % (n(left), n(ry + 29.5), n(length * value / 100), INK))
            out.append('<rect x="%s" y="%s" width="20" height="14" rx="7" fill="%s"/>' % (n(left + length * value / 100 - 10), n(ry + 25), INK))
        else:
            out.append('<rect x="%s" y="%s" width="38" height="22" rx="11" fill="%s"/><circle cx="%s" cy="%s" r="8" fill="#000"/>' % (
                n(right - 38), n(ry + 21), INK, n(right - 11), n(ry + 32)))
    status = "OPEN SOURCE · NO UPDATES · NO TELEMETRY"
    out.append('<circle cx="%s" cy="%s" r="4" fill="%s"/>' % (n(cx + 4), n(y + sh - 22), INK))
    out.append(pixels(text_rows(status), cx + 18, y + sh - 28, 1.9, FAINT))
    return svg(w, h, frame(w, h, "".join(out)), "Tab's Settings window: black and white, with an LED pixel font and a Glass transparency slider.")


def footer() -> str:
    w, h = 1200, 120
    words = text_rows("OPEN SOURCE · NO UPDATES · NO TELEMETRY")
    p = 3.6
    tw = width(words, p)
    x = (w - tw) / 2 + 14  # the dot and its gap take 28
    body = ['<circle cx="%s" cy="60" r="6" fill="%s"/>' % (n(x - 22), INK), pixels(words, x, 60 - 7 * p / 2 + 0.6, p, "#8a8a8a", unlit="#0c0c0c")]
    return svg(w, h, frame(w, h, "".join(body), radius=18), "Open source, no updates, no telemetry.")


PICTURES = {"hero-scene.svg": hero_scene, "glass.svg": glass_strip, "settings.svg": settings, "footer.svg": footer}


def well_formed(data: str) -> None:
    """Raises if `data` isn't valid XML. Entity declarations are refused, so nothing can expand or load a file."""
    def refuse(*_args: object) -> None:
        raise ValueError("entity declarations are not allowed")
    parser = expat.ParserCreate()
    parser.EntityDeclHandler = refuse
    parser.Parse(data.encode(), True)


def main() -> int:
    os.makedirs(OUT, exist_ok=True)
    stale = []
    for name, draw in PICTURES.items():
        data = draw()
        well_formed(data)
        outside = re.search(r"<script|<image|<foreignObject|@import|(?:href|src)=\"(?!#)|url\((?!#)", data)
        if outside:
            sys.exit("%s would load something from outside: %s" % (name, outside.group(0)))
        path = os.path.join(OUT, name)
        if "--check" in sys.argv:
            if not os.path.exists(path) or open(path, encoding="utf-8").read() != data:
                stale.append(name)
            continue
        with open(path, "w", encoding="utf-8") as f:
            f.write(data)
        print("%-16s %4d KB" % (name, len(data.encode()) // 1024))
    if stale:
        sys.exit("out of date: %s (run scripts/tab/readme_art.py)" % ", ".join(stale))
    return 0


if __name__ == "__main__":
    sys.exit(main())
