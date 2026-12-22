"""Makes the game's big chunky lettering, fonts/title.ttf (titles, wheel
names, pill buttons, numbers), from the strokes drawn below: each letter is
a few lines on a 10 x 14 grid with rounded corners, inked with a round pen.

    python godot/tools/make_title_font.py

Want a different font? Put any .ttf in godot/fonts/title.ttf instead (and
don't run this again): everything that uses the lettering follows along.
Want this one softer? Raise ROUND (corners) or PEN (thicker). Lowercase
letters use the capitals; anything not drawn here falls back to the hand font.
Needs: pip install fonttools numpy
"""
import pathlib

import numpy as np
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

PEN = 3.1       # how thick the pen is (the letters are 14 tall)
ROUND = 4.2     # how round the corners are
GAP = 2.5       # space between letters
SPACE = 6.5     # width of a space
UNITS = 1000    # font units per em
CAP = 660       # how tall the capitals come out, in font units

O = [[5, 0, 10, 0, 10, 14, 0, 14, 0, 0, 5, 0]]
S5 = [[10, 0, 0, 0, 0, 7, 10, 7, 10, 14, 0, 14]]
G = {
    "A": [[0, 14, 0, 0, 10, 0, 10, 14], [0, 8.6, 10, 8.6]],
    "B": [[0, 0, 9, 0, 9, 6.8, 0, 6.8], [8, 6.8, 10, 6.8, 10, 14, 0, 14, 0, 0]],
    "C": [[10, 0, 0, 0, 0, 14, 10, 14]],
    "D": [[0, 0, 10, 0, 10, 14, 0, 14, 0, 0]],
    "E": [[9.5, 0, 0, 0, 0, 14, 9.5, 14], [0, 7, 8, 7]],
    "F": [[9.5, 0, 0, 0, 0, 14], [0, 7, 8, 7]],
    "G": [[10, 0, 0, 0, 0, 14, 10, 14, 10, 7, 5.6, 7]],
    "H": [[0, 0, 0, 14], [10, 0, 10, 14], [0, 7, 10, 7]],
    "I": [[0, 0, 0, 14]],
    "J": [[9, 0, 9, 14, 0, 14, 0, 9.6]],
    "K": [[0, 0, 0, 14], [9.6, 0, 3.6, 7, 10, 14], [0, 7, 3.6, 7]],
    "L": [[0, 0, 0, 14, 9, 14]],
    "M": [[0, 14, 0, 0, 13, 0, 13, 14], [6.5, 0, 6.5, 14]],
    "N": [[0, 14, 0, 0, 10, 14, 10, 0]],
    "O": O,
    "P": [[0, 14, 0, 0, 10, 0, 10, 8.6, 0, 8.6]],
    "Q": [O[0], [6.4, 9.6, 10.6, 15]],
    "R": [[0, 14, 0, 0, 10, 0, 10, 8.4, 0, 8.4], [5, 8.4, 10, 14]],
    "S": S5,
    "T": [[0, 0, 11, 0], [5.5, 0, 5.5, 14]],
    "U": [[0, 0, 0, 14, 10, 14, 10, 0]],
    "V": [[0, 0, 5.4, 14, 10.8, 0]],
    "W": [[0, 0, 0, 14, 13, 14, 13, 0], [6.5, 14, 6.5, 3]],
    "X": [[0, 0, 10, 14], [10, 0, 0, 14]],
    "Y": [[0, 0, 0, 7.4, 10, 7.4, 10, 0], [5, 7.4, 5, 14]],
    "Z": [[0, 0, 10, 0, 0, 14, 10, 14]],
    "0": O, "1": [[0, 0, 3, 0, 3, 14]], "2": [[0, 0, 10, 0, 10, 7, 0, 7, 0, 14, 10, 14]],
    "3": [[0, 0, 10, 0, 10, 14, 0, 14], [2.4, 7, 10, 7]], "4": [[0, 0, 0, 9.4, 10, 9.4], [8, 4.6, 8, 14]],
    "5": S5, "6": [[10, 0, 0, 0, 0, 14, 10, 14, 10, 7, 0, 7]], "7": [[0, 0, 10, 0, 10, 4, 5, 14]],
    "8": [O[0], [0, 7, 10, 7]], "9": [[10, 7, 0, 7, 0, 0, 10, 0, 10, 14, 0, 14]],
    "/": [[0, 15, 6, -1]], "-": [[0, 7, 5, 7]], "–": [[0, 7, 7, 7]], "—": [[0, 7, 10, 7]],
    "+": [[0, 7, 8, 7], [4, 3, 4, 11]], "×": [[0, 4, 6.4, 10.4], [6.4, 4, 0, 10.4]], "=": [[0, 5, 7, 5], [0, 9.6, 7, 9.6]],
    "!": [[0, 0, 0, 8.6], [0, 13.6, 0, 14]], "?": [[0, 0, 9, 0, 9, 6.6, 4.4, 6.6, 4.4, 9], [4.4, 13.6, 4.4, 14]],
    ".": [[0, 13.6, 0, 14]], ",": [[0.6, 13.4, 0, 16]], ":": [[0, 5, 0, 5.4], [0, 11.6, 0, 12]],
    "·": [[0, 7, 0, 7.4]], "…": [[0, 13.6, 0, 14], [5, 13.6, 5, 14], [10, 13.6, 10, 14]],
    "'": [[0, 0, 0, 3]], "’": [[0, 0, 0, 3]], '"': [[0, 0, 0, 3], [4.4, 0, 4.4, 3]],
    "(": [[3, -1, 0, 3, 0, 11, 3, 15]], ")": [[0, -1, 3, 3, 3, 11, 0, 15]],
    "%": [[0, 14, 10, 0], [0.4, 1.8, 0.4, 2.2], [9.6, 11.8, 9.6, 12.2]],
    "&": [[10.5, 14, 1.6, 4, 1.6, 0, 7, 0, 7, 4, 0, 8.4, 0, 14, 7, 14, 10.4, 8.6]],
}
NAMES = {" ": "space"}


def smooth(q):
    """The stroke as points, its corners rounded."""
    p = [np.array(q[i:i + 2], float) for i in range(0, len(q), 2)]
    out = [p[0]]
    for i in range(1, len(p) - 1):
        a, b, c = p[i - 1], p[i], p[i + 1]
        la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b)
        r = min(ROUND, la * 0.5, lc * 0.5)
        s, e = b + (a - b) / la * r, b + (c - b) / lc * r
        for t in np.linspace(0, 1, 14):
            out.append((1 - t) ** 2 * s + 2 * t * (1 - t) * b + t * t * e)
    out.append(p[-1])
    return np.array(out)


def outline(strokes):
    """The edge of everything within half a pen of the strokes (marching
    squares over the distance to them): closed loops, holes the other way."""
    step, half = 0.1, PEN / 2
    lines = [smooth(q) for q in strokes]
    every = np.concatenate(lines)
    x = np.arange(every[:, 0].min() - PEN, every[:, 0].max() + PEN, step)
    y = np.arange(every[:, 1].min() - PEN, every[:, 1].max() + PEN, step)
    P = np.stack(np.meshgrid(x, y), -1)
    d = np.full(P.shape[:2], 1e9)
    for l in lines:
        for a, b in zip(l[:-1], l[1:]):
            v = b - a
            t = np.clip(((P - a) @ v) / max(v @ v, 1e-9), 0, 1)
            d = np.minimum(d, np.linalg.norm(P - a - t[..., None] * v, axis=-1))
    f = half - d + 1e-7      # above 0 = ink
    ink = f > 0

    def cut(j0, i0, j1, i1):
        t = f[j0, i0] / (f[j0, i0] - f[j1, i1])
        return (x[i0] + (x[i1] - x[i0]) * t, y[j0] + (y[j1] - y[j0]) * t)

    nxt = {}
    pos = {}
    for j, i in zip(*np.nonzero((ink[:-1, :-1].astype(int) + ink[1:, :-1] + ink[:-1, 1:] + ink[1:, 1:]) % 4)):
        c = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]    # round the cell
        cross = []
        for k in range(4):
            a, b = c[k], c[(k + 1) % 4]
            if ink[a] != ink[b]:
                key = (min(a, b), max(a, b))
                pos[key] = cut(*a, *b)
                cross.append((key, bool(ink[a])))    # True: going from ink to paper
        for k, (key, leaving) in enumerate(cross):
            if leaving:
                nxt[key] = cross[(k + 1) % len(cross)][0]
    loops = []
    while nxt:
        k = start = next(iter(nxt))
        loop = []
        while True:
            loop.append(pos[k])
            k = nxt.pop(k)
            if k == start:
                break
        loops.append(np.array(loop))
    return loops


def thin(p, tol=0.012):
    """Drops points that hardly bend the line."""
    def rdp(a):
        if len(a) < 3:
            return a
        v = a[-1] - a[0]
        n = np.linalg.norm(v)
        w = a - a[0]
        d = np.abs(w[:, 0] * v[1] - w[:, 1] * v[0]) / n if n > 1e-9 else np.linalg.norm(w, axis=1)
        k = int(d.argmax())
        return a[[0, -1]] if d[k] < tol else np.concatenate([rdp(a[:k + 1])[:-1], rdp(a[k:])])
    far = int(np.linalg.norm(p - p[0], axis=1).argmax())
    return np.concatenate([rdp(p[:far + 1])[:-1], rdp(np.concatenate([p[far:], p[:1]]))[:-1]])


def main():
    k = CAP / (14 + PEN)
    glyphs, widths, cmap, order = {}, {}, {}, [".notdef", "space"]
    for n in order:
        glyphs[n] = TTGlyphPen(None).glyph()
        widths[n] = (round(SPACE * k), 0)
    cmap[32] = cmap[0xA0] = "space"
    for ch, strokes in G.items():
        name = "u%04X" % ord(ch)
        order.append(name)
        pen = TTGlyphPen(None)
        right = max(max(q[::2]) for q in strokes)
        for loop in outline(strokes):
            pts = [(round((px + PEN / 2 + GAP / 2) * k), round((14 + PEN / 2 - py) * k)) for px, py in thin(loop)]
            area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(pts, pts[1:] + pts[:1]))
            pen.moveTo(pts[0])
            for q in pts[1:]:
                pen.lineTo(q)
            pen.closePath()
        glyphs[name] = pen.glyph()
        glyphs[name].recalcBounds(None)
        widths[name] = (round((right + PEN + GAP) * k), glyphs[name].xMin)
        cmap[ord(ch)] = name
        if ch.isalpha():
            cmap[ord(ch.lower())] = name
    fb = FontBuilder(UNITS, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(widths)
    # Baseline to the capitals' tops sits in the middle of the line.
    fb.setupHorizontalHeader(ascent=830, descent=-170)
    fb.setupNameTable({"familyName": "Funky Dino Title", "styleName": "Regular"})
    fb.setupOS2(sTypoAscender=830, sTypoDescender=-170, sTypoLineGap=0, usWinAscent=830, usWinDescent=170)
    fb.setupPost()
    out = pathlib.Path(__file__).resolve().parent.parent / "fonts" / "title.ttf"
    fb.save(out)
    print(out, out.stat().st_size // 1024, "KB,", len(order), "letters")


if __name__ == "__main__":
    main()
