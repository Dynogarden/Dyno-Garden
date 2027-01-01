"""The accent color and nails: which bits of a dino show them (Tune.PALETTE has the colors).

Works on finished models (models/<dino>.glb): adds one more hidden layer of paint, the UVs, which
dinos have no other use for. x = how much of the accent color shows (0 to 1: it fades in), y = 1
on horns and nails. Legs, arms, the tail and a frill have a soft band of a richer color where the accent color starts
(Look.rich): there y = MARK, and x runs from the band's outer edge (0) to the tip (1). Nothing else in the file changes. make_models.py's export does this by
itself, for every dino and rival; to redo them all without rebuilding (after changing a number here):

    python godot/tools/accents.py

then `godot --headless --path godot --import` and make_crowd.py. Needs numpy (Blender has it).

Where the accent shows: the tail's end, and the tail ball where it joins (the rest of the ball is the
wings' color); the legs, from the ground up (flippers and arms from their ends); and whatever stands
up off the head and back, from the tips in: the triceratops's frill, the flyno's crest, the run dino's spikes, the swim dino's ears."""
import json, os, struct, sys
import numpy as np

BASE = {"thistle": "flyno", "edelweiss": "flyno", "burr": "run_dino", "teasel": "run_dino", "nettle": "swim_dino", "sundew": "swim_dino", "holly": "triceratops"}
DINOS = ("blob", "triceratops", "flyno", "run_dino", "swim_dino")
SPIKY = ("run_dino", "flyno")   # (things on their heads that hats go over: tag)
LIGHT = ("triceratops", "blob", "swim_dino", "run_dino", "flyno")   # (its many shapes would make it a big download: Glb.round_off)
TAIL = 0.92           # the tail fades into its ball over this share of its length
FOOT = {"flyno": 0.42, "run_dino": 0.50, "": 0.36}   # a leg's color fades slowly out to this high up (m)
BALL = (0.05, 0.75)   # the tail ball fades from the accent color to the wings', from where it joins (0) to its far side (1)
HAND = (0.0, 0.95)    # along an arm or flipper: where it starts, and where it's all accent
FRILL = (0.0, 0.36)   # in from the frill's rim (m): all accent to here, slowly gone by here
SHOULDERS = 0.78      # no shoulder comes up higher than this (m)
MIDDLE = 1.02         # how high the middle of the frill is (TRIKE["rim"])
EARS = (1.04, 1.42)   # up the swim dino's ears (m)
TIPS = (-0.15, 0.9)   # up a spike or crest feather
WING = 0.86           # the inner feathers of a flyno's wings
WING_TIPS = (0.50, 0.77)   # …and as it leans toward Fly, their tips: from this far out (m)
WING_TIPS_GROWN = (0.58, 0.88)   # …the same on Edelweiss, who was built with them grown
RINGS = (0.30, 0.47, 0.63, 0.78)   # …toward Run, rings round its tail: how far along it…
RING_LONG = 0.90      # (m: today's tail, from where it joins to its tip)
RING, RING_END = (0.052, 0.030), (0.90, 0.96)   # …how wide (a soft edge, from there to there), and its very end
BIB = (0.44, 0.52)    # …toward Power, the pale patch on its chest goes, from this high up (m): it peeked out between the feathers of its mane

# The soft band, and the fade after it: where the band starts, its middle, and where it's all accent color. (TAIL, FOOT and
# HAND above still paint what second evolutions grow there: fins, webbing, armor. The shader draws those colors nearer the tips.)
BAND_LEG = {"run_dino": (0.27, 0.165, 0.03), "": (0.24, 0.165, 0.03)}   # how high up a leg (m)
BAND_TAIL = (0.53, 0.68, 0.97)    # along the tail
BAND_HAND = (0.30, 0.52, 0.95)    # along an arm or flipper
BAND_FRILL = (0.235, 0.150, 0.0)  # in from the frill's rim (m)
EVEN = 0.04           # the frill's band has its corners rounded over about this far (m)
KEYS = ("swim", "fly", "run", "power")
BUDS = {"Evo_power_Knobs": "Body", "Evo_power_Bumps": "Body", "Evo_power_TailBumps": "Tail"}   # what swells up out of the skin, and where (Glb.bud)
MARK = 0.1            # y where there's a band
# These three are toon_dino.gdshader's: keep them in step.
BAND, FADE, SMALL = 0.35, 0.43, 0.38   # x at the band's middle (it's as wide on both sides); where the accent starts after it; and where it starts on parts with no band


def ease(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def even(x):
    """What ease() turned into x (0 to 1), before it did."""
    return 0.5 - np.sin(np.arcsin(np.clip(1.0 - 2.0 * x, -1.0, 1.0)) / 3.0)


def band(at, where):
    """x for a part with a band. where: one of the BAND_s."""
    outer, middle, tip = where
    way = np.sign(tip - outer)
    return np.interp(np.asarray(at) * way, [outer * way, middle * way, tip * way], [0.0, BAND, 1.0])


def shown(much):
    """x that makes a part with no band show just this much of the accent color."""
    return ease(np.where(much > 0.0, SMALL + (1.0 - SMALL) * even(much), 0.0), 0.0, 1.0)


def frill_band(W, show):
    """The frill's band, in one soft curve: every point takes the middle of what's around it, three times over."""
    _, first, same = np.unique(np.round(W, 4), axis=0, return_index=True, return_inverse=True)
    P, t, same = W[first], even(show)[first], same.reshape(-1)
    up = np.where(P[:, 1] > 0.72)[0]
    Q, many = P[up], []
    for i in range(0, len(Q), 400):
        many.append(np.exp(-((Q[i:i + 400, None] - Q[None]) ** 2).sum(2) / (2 * EVEN ** 2)))
    many = np.concatenate(many)
    many /= many.sum(1)[:, None]
    for _ in range(3):
        t[up] = many @ t[up]
    return band((1.0 - t[same]) * FRILL[1], BAND_FRILL)


class Glb:
    def __init__(self, path):
        raw = open(path, "rb").read()
        n = struct.unpack("<I", raw[12:16])[0]
        self.j = json.loads(raw[20:20 + n])
        at = 20 + n
        self.bin = bytearray(raw[at + 8:at + 8 + struct.unpack("<I", raw[at:at + 4])[0]])

    def read(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        kind = {5126: "<f4", 5123: "<u2", 5121: "u1", 5125: "<u4"}[a["componentType"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        out = np.frombuffer(bytes(self.bin), kind, a["count"] * wide, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, wide)
        return out / {"<u2": 65535.0, "u1": 255.0}[kind] if a.get("normalized") else out

    def moved(self, node, shape):
        """A part's points with one of its shapes all the way on (as they are, if it hasn't got it)."""
        m = self.j["meshes"][node["mesh"]]
        p = m["primitives"][0]
        P = self.read(p["attributes"]["POSITION"]).astype(float)
        names = m.get("extras", {}).get("targetNames", [])
        if shape not in names:
            return P
        a = self.j["accessors"][p["targets"][names.index(shape)]["POSITION"]]
        if "bufferView" in a:
            P = P + self.read(p["targets"][names.index(shape)]["POSITION"])
        if "sparse" in a:   # (only the points that move are written down)
            some, n = a["sparse"], a["sparse"]["count"]
            def part(what, kind, wide):
                at = self.j["bufferViews"][some[what]["bufferView"]].get("byteOffset", 0) + some[what].get("byteOffset", 0)
                return np.frombuffer(bytes(self.bin), kind, n * wide, at)
            P[part("indices", {5121: "u1", 5123: "<u2", 5125: "<u4"}[some["indices"]["componentType"]], 1)] += part("values", "<f4", 3).reshape(-1, 3)
        return P

    def add(self, uv):
        while len(self.bin) % 4:
            self.bin.append(0)
        data = uv.astype("<f4").tobytes()
        self.j["bufferViews"].append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data), "target": 34962})
        self.bin += data
        self.j["accessors"].append({"bufferView": len(self.j["bufferViews"]) - 1, "componentType": 5126, "count": len(uv), "type": "VEC2"})
        return len(self.j["accessors"]) - 1

    def put(self, prim, uv):
        old = prim["attributes"].get("TEXCOORD_0")
        if old is None:
            prim["attributes"]["TEXCOORD_0"] = self.add(uv)
        else:   # (painted before: over the old paint)
            a = self.j["accessors"][old]
            at = self.j["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
            data = uv.astype("<f4").tobytes()
            self.bin[at:at + len(data)] = data

    def round_off(self):
        """Rounds every point to a ninth of a millimeter, and its shapes' slants to match: nobody can
        see the digits after that, and without them the file packs down to about half as much to download."""
        def to(i, step, near=0.0):
            a = self.j["accessors"][i]
            if a["componentType"] != 5126:
                return
            some = a.get("sparse")   # (only the points that move are written down)
            if some:
                v, off, n = self.j["bufferViews"][some["values"]["bufferView"]], some["values"].get("byteOffset", 0), some["count"]
            elif "bufferView" in a:
                v, off, n = self.j["bufferViews"][a["bufferView"]], a.get("byteOffset", 0), a["count"]
            else:
                return
            at = v.get("byteOffset", 0) + off
            q = np.round(np.frombuffer(bytes(self.bin[at:at + n * 12]), "<f4").reshape(-1, 3).astype(float) / step) * step
            q[np.abs(q).max(axis=1) <= near] = 0.0
            data = (q + 0.0).astype("<f4").tobytes()
            self.bin[at:at + len(data)] = data
            if "min" in a:
                low, high = q.min(0), q.max(0)
                if some:   # (the rest stay put)
                    low, high = np.minimum(low, 0.0), np.maximum(high, 0.0)
                a["min"], a["max"] = low.tolist(), high.tolist()
        for m in self.j["meshes"]:
            for p in m["primitives"]:
                to(p["attributes"]["POSITION"], 2.0 ** -13)
                for t in p.get("targets", ()):
                    for what, i in t.items():
                        to(i, 2.0 ** -13 if what == "POSITION" else 2.0 ** -7, 2.0 ** -13 if what == "POSITION" else 2.0 ** -6)

    def normals(self, i, new=None):
        """The slants written in an accessor (0 where nothing is); new: writes these instead. Gives the accessor they're in."""
        a = self.j["accessors"][i]
        n, some = a["count"], a.get("sparse")
        if new is None:
            out = self.read(i).astype(float).copy() if "bufferView" in a else np.zeros((n, 3))
            if some:
                def part(what, kind, wide):
                    return np.frombuffer(bytes(self.bin), kind, some["count"] * wide, self.j["bufferViews"][some[what]["bufferView"]].get("byteOffset", 0) + some[what].get("byteOffset", 0))
                out[part("indices", {5121: "u1", 5123: "<u2", 5125: "<u4"}[some["indices"]["componentType"]], 1)] += part("values", "<f4", 3).reshape(-1, 3)
            return out
        while len(self.bin) % 4:
            self.bin.append(0)
        data = new.astype("<f4").tobytes()
        self.j["bufferViews"].append({"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)})
        self.bin += data
        self.j["accessors"].append({"bufferView": len(self.j["bufferViews"]) - 1, "componentType": 5126, "count": n, "type": "VEC3"})
        return len(self.j["accessors"]) - 1

    def straighten(self, node):
        """A part a second evolution grows is tucked away small and crumpled inside the dino until it shows, and the
        way it faces was worked out from that: curled up asleep it came out scratchy, with black cracks. This works
        it out from the part all grown instead."""
        kind = node["name"].split("_")[1]
        m = self.j["meshes"][node["mesh"]]
        names = m.get("extras", {}).get("targetNames", [])
        if "lean_" + kind not in names:
            return
        for p in m["primitives"]:
            tri = self.read(p["indices"]).reshape(-1, 3).astype(int)
            P = self.read(p["attributes"]["POSITION"]).astype(float)
            by = {k: self.normals(t["POSITION"]) for k, t in zip(names, p["targets"])}

            def faces(Q):
                n = np.cross(Q[tri[:, 1]] - Q[tri[:, 0]], Q[tri[:, 2]] - Q[tri[:, 0]])
                out = np.zeros_like(Q)
                for k in range(3):
                    np.add.at(out, tri[:, k], n)
                return out / np.maximum(np.linalg.norm(out, axis=1), 1e-12)[:, None]
            grown = P + by["lean_" + kind]
            out = faces(grown)
            p["attributes"]["NORMAL"] = self.normals(p["attributes"]["NORMAL"], out)
            still = None
            for k, t in zip(names, p["targets"]):
                if "NORMAL" not in t:
                    continue
                more = {"curl": "_curl", "swing_a": "_swing"}.get(k)
                if more or k == "swing_b":
                    t["NORMAL"] = self.normals(t["NORMAL"], faces(grown + by[k] + by.get("lean_" + kind + str(more), 0.0)) - out)
                else:   # (as it grows it faces the same way)
                    still = self.normals(t["NORMAL"], np.zeros_like(P)) if still is None else still
                    t["NORMAL"] = still

    def over(self, i, new):
        """Writes these over what an accessor has, where they fit (only the points it moves are written down in most). Gives the accessor they're in."""
        a = self.j["accessors"][i]
        some = a.get("sparse")
        new = np.round(new * 2.0 ** 13) / 2.0 ** 13
        if some and "bufferView" not in a:
            v = self.j["bufferViews"][some["indices"]["bufferView"]]
            at = np.frombuffer(bytes(self.bin), {5121: "u1", 5123: "<u2", 5125: "<u4"}[some["indices"]["componentType"]], some["count"], v.get("byteOffset", 0) + some["indices"].get("byteOffset", 0)).astype(int)
            rest = np.ones(len(new), bool)
            rest[at] = False
            if np.abs(new[rest]).max(initial=0.0) > 0.0:
                return self.normals(i, new)
            v, off, data = self.j["bufferViews"][some["values"]["bufferView"]], some["values"].get("byteOffset", 0), new[at]
        elif "bufferView" in a and not some:
            v, off, data = self.j["bufferViews"][a["bufferView"]], a.get("byteOffset", 0), new
        else:
            return self.normals(i, new)
        data = data.astype("<f4").tobytes()
        self.bin[v.get("byteOffset", 0) + off:v.get("byteOffset", 0) + off + len(data)] = data
        if "min" in a:
            a["min"], a["max"] = new.min(0).tolist(), new.max(0).tolist()
        return i

    def shrink_spikes(self, node, kinds=KEYS):
        """A run dino's spikes (and a flyno's crest) make way for its second evolution: each one shrinks into the spot it stands on, still a little
        spike all the way. (Only sunk into the skin, they broke up into flat flecks of color halfway.)"""
        m = self.j["meshes"][node["mesh"]]
        names = m.get("extras", {}).get("targetNames", [])
        for p in m["primitives"]:
            P, N = self.read(p["attributes"]["POSITION"]).astype(float), self.read(p["attributes"]["NORMAL"]).astype(float)
            who = pieces(P, self.read(p["indices"]).reshape(-1, 3).astype(int))
            to = {k: self.normals(t["POSITION"]) for k, t in zip(names, p["targets"])}
            faces = {k: self.normals(t["NORMAL"]) for k, t in zip(names, p["targets"]) if "NORMAL" in t}
            skin = np.where(who == 0)[0]
            for k in range(1, who.max() + 1):
                mine = np.where(who == k)[0]
                far = np.array([((P[skin] - q) ** 2).sum(1).min() for q in P[mine]])
                foot = P[mine][far <= np.quantile(far, 0.4)].mean(0)
                root = skin[np.argsort(((P[skin] - foot) ** 2).sum(1))[:8]]
                on = lambda v: v[root].mean(0)
                for kind in kinds:
                    n = on(N + faces["lean_" + kind])
                    to["lean_" + kind][mine] = on(P + to["lean_" + kind]) - n / np.linalg.norm(n) * 0.03 + (P[mine] - foot) * 0.02 - P[mine]
                    faces["lean_" + kind][mine] = 0.0
                    for end, own in (("_curl", "curl"), ("_swing", "swing_a")):   # (…and goes wherever that spot does)
                        if "lean_" + kind + end in to:
                            to["lean_" + kind + end][mine] = on(to[own] + to["lean_" + kind + end]) - to[own][mine]
                            faces["lean_" + kind + end][mine] = 0.0
            for k, t in zip(names, p["targets"]):
                if k.startswith("lean_"):
                    t["POSITION"] = self.over(t["POSITION"], to[k])
                    if k in faces:
                        t["NORMAL"] = self.over(t["NORMAL"], faces[k])

    def bud(self, node, on):
        """Knobs and bumps start as tiny buds right at the skin and swell from there, always round. (Rising up from deep under
        it, they were flat spots halfway.) on: the part they stand on."""
        kind = node["name"].split("_")[1]
        m = self.j["meshes"][node["mesh"]]
        names = m["extras"]["targetNames"]
        q = self.j["meshes"][on["mesh"]]["primitives"][0]
        S, N = self.read(q["attributes"]["POSITION"]).astype(float), self.read(q["attributes"]["NORMAL"]).astype(float)
        skin = pieces(S, self.read(q["indices"]).reshape(-1, 3).astype(int)) == 0
        S, N = S[skin], N[skin]
        for p in m["primitives"]:
            P = self.read(p["attributes"]["POSITION"]).astype(float)
            to = {k: self.normals(t["POSITION"]) for k, t in zip(names, p["targets"])}
            full = P + to["lean_" + kind]
            who = pieces(full, self.read(p["indices"]).reshape(-1, 3).astype(int))
            for k in range(who.max() + 1):
                mine = np.where(who == k)[0]
                c = P[mine].mean(0)
                i = ((S - c) ** 2).sum(1).argmin()
                up = S[i] - N[i] * 0.012 - c
                P[mine] += up
                to["lean_" + kind][mine] -= up
                F = full[mine] - full[mine].mean(0)
                for own, end in (("curl", "_curl"), ("swing_a", "_swing")):   # (as it curls up, that step turns too)
                    if own in to and "lean_" + kind + end in to:
                        T = full[mine] + to[own][mine] + to["lean_" + kind + end][mine]
                        U, _s, V = np.linalg.svd(F.T @ (T - T.mean(0)))
                        turned = V.T @ np.diag([1.0, 1.0, np.sign(np.linalg.det(V.T @ U.T))]) @ U.T @ up - up
                        to[own][mine] += turned
                        to["lean_" + kind + end][mine] -= turned
            a = p["attributes"]
            a["POSITION"] = self.normals(a["POSITION"], P)
            self.j["accessors"][a["POSITION"]].update(min=P.min(0).tolist(), max=P.max(0).tolist())
            for k, t in zip(names, p["targets"]):
                t["POSITION"] = self.over(t["POSITION"], to[k])

    def write(self, path):
        while len(self.bin) % 4:
            self.bin.append(0)
        self.j["buffers"][0]["byteLength"] = len(self.bin)
        js = json.dumps(self.j, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(self.bin)))
            f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(self.bin), b"BIN\0") + self.bin)


def places(nodes):
    """Each node's place in the world (dinos' parts are moved, never turned)."""
    at = {}

    def go(i, p):
        at[i] = p + np.array(nodes[i].get("translation", (0, 0, 0)), float)
        for c in nodes[i].get("children", ()):
            go(c, at[i])
    kids = {c for n in nodes for c in n.get("children", ())}
    for i in range(len(nodes)):
        if i not in kids:
            go(i, np.zeros(3))
    return at


def pieces(P, tri):
    """Which separate piece of the mesh each point belongs to (the biggest is 0)."""
    _, same = np.unique(np.round(P, 4), axis=0, return_inverse=True)
    same = same.reshape(-1)
    who = np.arange(same.max() + 1)
    t = same[tri]
    while True:   # (every point takes the lowest number next to it, until nothing changes)
        low = who[t].min(axis=1)
        new = who.copy()
        for k in range(3):
            np.minimum.at(new, t[:, k], low)
        new = new[new]
        if (new == who).all():
            break
        who = new
    who = who[same]
    names, count = np.unique(who, return_counts=True)
    order = {n: i for i, n in enumerate(names[np.argsort(-count)])}
    return np.array([order[w] for w in who])


def tips(P, tri):
    """How far up each spike or feather that's been added to a part a point is (0 on the part itself)."""
    who = pieces(P, tri)
    out = np.zeros(len(P))
    skin = P[who == 0]
    for k in range(1, who.max() + 1):
        mine = np.where(who == k)[0]
        far = np.array([np.sqrt(((skin - p) ** 2).sum(1).min()) for p in P[mine]])
        out[mine] = ease(far / max(far.max(), 1e-6), *TIPS)
    return out


def frill_tips(W, all=None):
    """The frill's edge, front and back: how near a point is to its rim. The rim comes from the
    model itself, evened out round the head, so on a spiky frill the points get the color
    and not the dips between them. all: everything the frill is made of, if it has scales on."""
    if all is not None:
        return frill_tips(np.concatenate([W, all]))[:len(W)]
    x, y = W[:, 0], W[:, 1] - MIDDLE
    r, deg = np.hypot(x, y), np.degrees(np.arctan2(y, x)) % 360
    on = (deg < 228) | (deg > 312)   # (not the neck and body below)
    a = (deg + 90) % 360             # (from straight down, so the frill is all in one go)
    far, back = [], []
    for i in range(38, 323):
        near = on & (np.abs(a - i) < 14)
        if abs(i - 180) > 70:        # (down at the sides: the frill, not the cheeks in front of it)
            near &= W[:, 2] < 0.08
        near = np.where(near)[0]
        top = near[np.argsort(-r[near])[:12]]
        far.append(r[top[0]])
        back.append(W[top, 2].mean())
    ok = np.where(np.array(far) > 0.42)[0]   # (closer in than that it's the neck: go straight across)
    far, back = (np.interp(np.arange(len(v)), ok, np.array(v)[ok]) for v in (far, back))
    even = lambda v: np.array([np.mean(v[max(0, i - 10):i + 11]) for i in range(len(v))])
    far, back, turn = even(far), even(back), np.radians(np.arange(38, 323) - 90)
    rim = np.stack([far * np.cos(turn), far * np.sin(turn) + MIDDLE, back], 1)
    gap = np.sqrt(((W[:, None, :] - rim[None]) ** 2).sum(2))
    k, gap = gap.argmin(1), gap.min(1)
    past = (r > far[k]) & (np.abs(W[:, 2] - back[k]) < 0.12)   # (points sticking out past it, not the cheeks of one swept far back)
    return np.where(past, 1.0, 1.0 - ease(gap, *FRILL)) * on


def tag(g, prim, also=0.0):
    """Numbers the spikes on a dino's head, for hats to go over (UV2.x; shaders/under_hat.gdshaderinc). 0 is
    the dino itself. (A swim dino's two fins are part of its skin: they stick up through a hat like ears.)
    also: UV2.y, what else a flyno's second evolutions change (toon_dino.gdshader's rings and bib_off)."""
    P = g.read(prim["attributes"]["POSITION"]).astype(float)
    who = pieces(P, g.read(prim["indices"]).reshape(-1, 3).astype(int)).astype(float)
    uv = np.stack([who, np.zeros(len(P)) + also], 1)
    if "TEXCOORD_1" in prim["attributes"]:
        a = g.j["accessors"][prim["attributes"]["TEXCOORD_1"]]
        at = g.j["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
        data = uv.astype("<f4").tobytes()
        g.bin[at:at + len(data)] = data
    else:
        prim["attributes"]["TEXCOORD_1"] = g.add(uv)
    return who


def add(path, kind="", again=False):
    """Paints a model. kind: whose shape it is, if its file name doesn't say. again: only the paint, over
    the old (what its second evolutions grow has been straightened already). False: not a dino."""
    name = os.path.splitext(os.path.basename(path))[0]
    kind = kind or BASE.get(name, name)
    if kind not in DINOS:
        return False
    g = Glb(path)
    nodes = g.j["nodes"]
    at = places(nodes)
    ball = next((i for i, n in enumerate(nodes) if n["name"] == "TailBall"), None)
    scales = [g.read(p["attributes"]["POSITION"]).astype(float) + at[i] for i, n in enumerate(nodes) if n["name"] in ("Body", "Studs") for p in g.j["meshes"][n["mesh"]]["primitives"]]
    for i, n in enumerate(nodes):
        part = n["name"]
        if part.startswith("Evo_") and name == "flyno":   # (flyno_evolutions.py has painted those)
            continue
        if "mesh" not in n or not (part in ("Body", "Tail", "TailBall", "Studs") or part.startswith(("Leg", "Horn", "Evo_swim_Web")) or part.startswith("Wing") and name in ("flyno", "edelweiss")):
            continue
        for prim in g.j["meshes"][n["mesh"]]["primitives"]:
            P = g.read(prim["attributes"]["POSITION"]).astype(float)
            tri = g.read(prim["indices"]).reshape(-1, 3).astype(int)
            col = g.read(prim["attributes"]["COLOR_0"]).astype(float)
            W = P + at[i]
            show, nail = np.zeros(len(P)), np.zeros(len(P))
            if kind == "blob" and part == "Body":   # (only what its second evolutions bring: blob_evolutions.py has painted that)
                continue
            if part.startswith("Wing"):   # (the flyno's: a blush on the small feathers that lie on each side)
                show[:] = np.where(pieces(P, tri) > 0, WING, -ease(np.linalg.norm(P, axis=1), *WING_TIPS) if name == "flyno" else ease(np.linalg.norm(P, axis=1), *WING_TIPS_GROWN))
            elif part.startswith("Evo_swim_Web"):   # (the webbing between its toes is all accent color)
                show[:] = 1.0
            elif part == "TailBall":
                tail = next(j for j, m in enumerate(nodes) if m["name"] == "Tail")
                T = g.read(g.j["meshes"][nodes[tail]["mesh"]]["primitives"][0]["attributes"]["POSITION"]).astype(float) + at[tail]
                T = T[np.argsort(((T - at[i]) ** 2).sum(1))[:60]].mean(0) - at[i]   # (the end of the tail, from the ball's middle)
                along = P @ (-T / np.linalg.norm(T))
                show = shown(1.0 - ease((along - along.min()) / np.ptp(along), *BALL))
                if kind == "blob" and "TEXCOORD_0" in prim["attributes"]:   # (…and the end of Fly's kite)
                    nail = np.minimum(g.read(prim["attributes"]["TEXCOORD_0"])[:, 1].astype(float), 0.0)
            elif part.startswith("Horn"):
                nail[:] = 1.0
            elif part == "Tail":
                end = at[ball] - at[i]
                along = (P @ end) / (end @ end)
                x = band(along, BAND_TAIL)
                own = pieces(P, tri) == 0   # (not the spikes along it: those only fade)
                show = np.where(own, x, np.maximum(tips(P, tri), shown(ease(x, FADE, 1.0))))
                nail = own * MARK
                if name == "flyno":
                    t = along * np.linalg.norm(end) / RING_LONG
                    tag(g, prim, np.max([ease(-np.abs(t - r), -RING[0], -RING[1]) for r in RINGS] + [ease(t, *RING_END)], 0))
            elif part.startswith("Leg"):
                if kind == "swim_dino" or (kind == "run_dino" and part[3] == "F"):
                    far = np.linalg.norm(P, axis=1)
                    show = band(far / far.max(), BAND_HAND)
                elif name != "thistle":   # (his lower legs are dark)
                    show = band(W[:, 1], BAND_LEG.get(kind, BAND_LEG[""]))
                nail = np.where(col[:, 2 if name == "thistle" else 0] > 0.5, 1.0, 0.0 if name == "thistle" else MARK)
            elif kind == "triceratops":
                show = frill_tips(W, np.concatenate(scales) if len(scales) > 1 else None)
                if part == "Body":   # (broad shoulders that come up to the frill stay plain: they face up, the frill's underside down)
                    up = g.read(prim["attributes"]["NORMAL"])[:, 1].astype(float)
                    show = frill_band(W, show * np.where(W[:, 1] < SHOULDERS, 1.0 - ease(up, -0.15, 0.1), 1.0))
                    nail[:] = MARK
                else:   # (scales that only grow as it leans toward Power: colored as they'll be, all grown)
                    grown = [g.moved(m, "lean_power") + at[i] for i, m in enumerate(nodes) if m["name"] in ("Body", "Studs")]
                    show = frill_tips(g.moved(n, "lean_power") + at[i], np.concatenate(grown))
            elif kind == "swim_dino":
                show = ease(W[:, 1], *EARS)
                if "TEXCOORD_0" in prim["attributes"]:   # (…and what its second evolutions bring: swim_evolutions.py has painted that)
                    old = np.minimum(g.read(prim["attributes"]["TEXCOORD_0"]).astype(float), 0.0)
                    show, nail = np.where(show > 0.0, show, old[:, 0]), old[:, 1]
            elif kind in ("flyno", "run_dino"):
                show = tips(P, tri)
                if "TEXCOORD_0" in prim["attributes"]:   # (…and what a run dino's second evolutions bring: run_evolutions.py)
                    old = np.minimum(g.read(prim["attributes"]["TEXCOORD_0"]).astype(float), 0.0)
                    show, nail = np.where(show > 0.0, show, old[:, 0]), old[:, 1]
            g.put(prim, np.stack([show, nail], 1))
            if part == "Body" and kind in SPIKY:
                tag(g, prim, ease(W[:, 1], *BIB) * (W[:, 2] > 0.0) if name == "flyno" else 0.0)
    for n in nodes:
        if n["name"].startswith("Evo_") and "mesh" in n and not again:
            g.straighten(n)
            if n["name"] in BUDS:
                g.bud(n, next(m for m in nodes if m["name"] == BUDS[n["name"]]))
        if kind == "run_dino" and n["name"] in ("Body", "Tail") and "lean_run" in g.j["meshes"][n["mesh"]].get("extras", {}).get("targetNames", []):
            g.shrink_spikes(n)
        if name == "flyno" and n["name"] == "Body" and "lean_run" in g.j["meshes"][n["mesh"]].get("extras", {}).get("targetNames", []) and not again:
            g.shrink_spikes(n, ("swim", "run", "power"))   # (Fly keeps it)
    if name == "flyno" and not again:   # (how its chest manes tuck into clothes, fitted to the clothes just built)
        import tuck_manes
        tuck_manes.learn(os.path.dirname(path))
        tuck_manes.add(g, at, pieces)
    if name in LIGHT:
        g.round_off()
    g.write(path)
    return True


if __name__ == "__main__":
    here = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models")
    for k in list(DINOS) + list(BASE):
        add(os.path.join(here, k + ".glb"), again=True)
        print("painted", k)
