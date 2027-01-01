"""How a flyno's chest mane (and a plain flyno's fluffy chest, "Ruff") shares its spot with clothes. Works on the finished model (accents.py calls it as
flyno.glb is written), fitting each mane against the clothes themselves:
- "band": under a scarf, a bowtie or a cape's collar it's pressed down only where the band goes, and fluffs up around it.
- "kerchief": the same under a bandana, with its big corner in front.
- "tuck": in a sweater and the like, its lower rows go inside and its top row folds out over the collar.
evolved.gd's _tuck picks one. (Asleep, bands let go again and the rest goes inside.) Needs Blender's python (mathutils)."""
import os
import sys

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

MANES = {None: "Ruff", "swim": "Brolly", "fly": "Cloud", "run": "Bands", "power": "Mane"}
OVER = {None: -0.045, "swim": -0.06, "fly": 0.04, "run": 0.0, "power": -0.06}   # rows that grow from higher up its neck than this (m) go over a collar
NECK = np.array([0.0, 0.785, 0.62]) / np.hypot(0.785, 0.62)       # up its neck
BANDS = {"band": ("scarf", "hero_cape__neck"), "kerchief": ("bandana",)}
TOPS = ("sweater", "puffer_vest", "puffer_vest__neck", "raincoat", "raincoat__neck", "island_shirt", "island_shirt__neck", "champion_jacket")   # clothes with a collar
UNDER = TOPS + ("overalls", "raincoat__back")
STEEP = 1.3      # how fast it fluffs up again beside a band (m up per m away)
ROOM = 0.008     # …and how much lower than the cloth it stays (m)
LAPEL = {None: (0.050, 0.66, 0.45), "swim": (0.056, 0.60, 0.28), "fly": (0.045, 0.62, 0.55), "run": (0.050, 0.74, 0.28), "power": (0.050, 0.70, 0.45)}   # the row over a collar: moved this far up its neck (m), how much of its length and of its fluff is left
CLEAR = 0.014    # …how clear of the cloth it lies (m)
MIDDLE = 0.07     # a plain chest: the tuft in the very middle fills the gap between the two above it, on top of the cloth all along and moved up this much more (m)
FOLD = (-0.04, 0.22)   # …and where along it it folds out over the edge (0 where it grows, hugging its neck)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1), 1e-9)[..., None]


def faces_out(P, tri):
    n = np.cross(P[tri[:, 1]] - P[tri[:, 0]], P[tri[:, 2]] - P[tri[:, 0]])
    out = np.zeros_like(P)
    for k in range(3):
        np.add.at(out, tri[:, k], n)
    return unit(out)


def finer(P, tri, size=0.022):
    """Points all over a cloth, no further apart than about this."""
    a, b, c = (P[tri[:, k]] for k in range(3))
    out, longest = [P], np.maximum(np.maximum(np.linalg.norm(a - b, axis=1), np.linalg.norm(b - c, axis=1)), np.linalg.norm(c - a, axis=1))
    n = np.clip(np.ceil(longest / size), 1, 8).astype(int)
    for k in range(2, 9):
        q = n == k
        for i in range(k + 1):
            for j in range(k + 1 - i):
                u, v = i / k, j / k
                out.append(a[q] * u + b[q] * v + c[q] * (1 - u - v))
    return np.concatenate(out)


class Skin:
    """The neck and body of one kind."""
    def __init__(self, stand, tri, top):
        keep = (stand[tri] @ NECK).max(1) < top   # (not its head)
        tri = tri[keep]
        self.P, self.tri, self.N = stand, tri, faces_out(stand, tri)
        self.tree = BVHTree.FromPolygons([Vector(p) for p in stand], tri.tolist())

    def under(self, P):
        """For each point: the skin under it, which way is out there, and how high it is."""
        q, n = np.zeros((len(P), 3)), np.zeros((len(P), 3))
        for i, p in enumerate(P):
            at, _n, f, _d = self.tree.find_nearest(Vector(p))
            t = self.tri[f]
            a, b, c = self.P[t]
            v0, v1, v2 = b - a, c - a, np.array(at) - a
            d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
            det = max(d00 * d11 - d01 * d01, 1e-14)
            v, w = (d11 * d20 - d01 * d21) / det, (d00 * d21 - d01 * d20) / det
            by = np.array([1 - v - w, v, w])
            q[i], n[i] = at, by @ self.N[t]
        n = unit(n)
        return q, n, ((P - q) * n).sum(1)


def nearby(q, S, H, pick, steep, start=0.012):
    """pick (min or max) over a cloth's points S (on the skin, H high) of their height, easing off with how far away they are."""
    out = []
    S, H = thin(S, 0.012, H, pick)
    for i in range(0, len(q), 256):
        a = q[i:i + 256]
        d = np.sqrt(np.maximum((a ** 2).sum(1)[:, None] + (S ** 2).sum(1)[None] - 2 * a @ S.T, 0.0))
        d = np.maximum(d - start, 0.0) * steep
        out.append((H[None] + d).min(1) if pick is min else (H[None] - d).max(1))
    return np.concatenate(out)


def thin(P, size, H=None, pick=None):
    """One point for each little cube of space (with H: and the lowest or highest H in it)."""
    _, first, same = np.unique(np.floor(P / size).astype(int), axis=0, return_index=True, return_inverse=True)
    if H is None:
        return P[first]
    out = np.full(len(first), np.inf if pick is min else -np.inf)
    (np.minimum if pick is min else np.maximum).at(out, same.reshape(-1), H)
    return P[first], out


def pressed(h, room):
    """No higher than the room there is, and still in the order it was."""
    room = np.maximum(room, 0.004)
    return np.where(h > 0.0, room * (1.0 - np.exp(-np.maximum(h, 0.0) / room)), np.maximum(h, -0.02))


def add(g, at, pieces):
    nodes = {n["name"]: (i, n) for i, n in enumerate(g.j["nodes"]) if "mesh" in n}
    prim = lambda n: g.j["meshes"][n["mesh"]]["primitives"][0]
    tris = lambda name: g.read(prim(nodes[name][1])["indices"]).reshape(-1, 3).astype(int)
    stand = lambda name, kind: g.moved(nodes[name][1], "lean_" + kind if kind else "") + at[nodes[name][0]]
    for kind, mane in MANES.items():
        name = "Evo_%s_%s" % (kind, mane) if kind else mane
        body, M, tri = stand("Body", kind), stand(name, kind), tris(name)
        c0 = np.array([0.0, 0.845, 0.235]) + HEADS[kind]
        skin = Skin(body, tris("Body"), c0 @ NECK + 0.16)
        up = (M - c0) @ NECK
        who = pieces(M, tri)
        root = np.array([up[who == k].max() for k in range(who.max() + 1)])[who]
        span = root - np.array([up[who == k].min() for k in range(who.max() + 1)])[who]
        q, n, h = skin.under(M)

        def cloth(names):
            S = np.concatenate([finer(stand("Acc_" + a, kind), tris("Acc_" + a)) for a in names])
            S = thin(S, 0.008)
            sq, _n, sh = skin.under(S)
            return sq, sh
        to = {}
        for key, names in BANDS.items():
            S, H = cloth(names)
            hh = pressed(h, nearby(q, S, H, min, STEEP) - ROOM)
            to[key] = q + n * hh[:, None]
        S, H = cloth(UNDER)
        inside = pressed(0.005 + 0.10 * np.maximum(h, 0.0), nearby(q, S, H, min, STEEP) - ROOM)
        T = q + n * inside[:, None]
        over = root > OVER[kind]
        S, H = cloth(TOPS)
        moved, long, thick = LAPEL[kind]
        down = (root - up)[over]
        fold = np.clip((down / np.maximum(span[over], 1e-6) - FOLD[0]) / (FOLD[1] - FOLD[0]), 0.0, 1.0)
        fold = fold * fold * (3.0 - 2.0 * fold)
        fills = (np.array([abs(M[who == k][:, 0].mean()) < 0.02 for k in range(who.max() + 1)])[who] & (kind is None))[over]
        fold[fills] = 1.0
        P = M[over] + NECK * (moved + MIDDLE * fills + down * (1.0 - long))[:, None]
        oq, on, _h = skin.under(P)
        high = np.maximum(nearby(oq, S, H, max, STEEP) + CLEAR, 0.0) * fold + np.maximum(h[over], -0.01) * thick
        T[over] = oq + on * high[:, None]
        to["tuck"] = T
        m = g.j["meshes"][nodes[name][1]["mesh"]]
        p, names = m["primitives"][0], m["extras"]["targetNames"]
        out = faces_out(M, tri)

        def put(key, by, turn):
            t = {"POSITION": g.normals(p["targets"][0]["POSITION"], by), "NORMAL": g.normals(p["targets"][0]["NORMAL"], turn)}
            g.j["accessors"][t["POSITION"]].update(min=by.min(0).tolist(), max=by.max(0).tolist())
            if key in names:
                p["targets"][names.index(key)] = t
            else:
                names.append(key)
                p["targets"].append(t)
                if "weights" in m:
                    m["weights"].append(0.0)
        for key, T in to.items():
            put(key, T - M, faces_out(T, tri) - out)


HEADS = {}


def learn(folder):
    import json
    far = json.load(open(os.path.join(folder, "flyno_evolutions.json")))
    HEADS[None] = np.zeros(3)
    for k in filter(None, MANES):
        HEADS[k] = np.array(far[k]["head"]) * 0.6 - np.array([0.0, 0.4 * far[k]["lift"], 0.0])


if __name__ == "__main__":   # over a finished model: blender -b --python tuck_manes.py -- IN.glb OUT.glb
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import accents
    a, b = sys.argv[sys.argv.index("--") + 1:]
    learn(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models"))
    model = accents.Glb(a)
    add(model, accents.places(model.j["nodes"]), accents.pieces)
    model.round_off()
    model.write(b)
    print("TUCKED", b)
