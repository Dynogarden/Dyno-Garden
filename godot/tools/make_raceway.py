"""Raceway island, where races are run (scripts/raceway.gd). Lays out the track
network (network.json: every piece of track, its skill, its length and where it
goes) and shapes and paints the island: land.glb (the ground in chunks, and a
ribbon per piece of track), land.webp, and shore.png and ripples.png for the sea. Then run bake_raceway.gd,
which builds what stands on it. The shapes here are in the map's own units; what
the game reads is in meters (M a unit).
Run: python godot/tools/make_raceway.py"""
import json, os, struct
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter, distance_transform_edt
from scipy.spatial import cKDTree

HERE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "models", "raceway")
os.makedirs(HERE, exist_ok=True)
W, H = 75.0, 57.0            # half the map's size (its own units)
WIDE = 7.0                   # the track's width: five lanes, a dino in each
M = 1.1                      # meters per unit
rng = np.random.default_rng(7)

# ---- The network: four areas clockwise round the stadium. Each has a start,
# its own stretch of track, and a turntable at the end that points a race
# home to the stadium or on to the next area by one of two ways.
# Roads leaving the same turntable must part quickly, or one's scenery stands in
# the other's lanes: keep them 60 degrees or more apart there.
ZONES = ["meadow", "quarry", "cliffs", "lagoon"]
E = {}
def edge(id, name, kind, skill, frm, to, pts, about):
    E[id] = dict(name=name, kind=kind, skill=skill, frm=frm, to=to, ctrl=pts, about=about)

edge("meadow", "Log Meadow", "zone", "run", "meadow_in", "meadow_out",
     [(-16,36,1.2),(-26,37.5,1.2),(-35.5,33,1.2),(-43.3,29.3,1.2),(-46.6,23,1.2),(-46,16,1.2)], "Hop the logs through the bends.")
edge("meadow_home", "Home Straight", "home", "run", "meadow_out", "stadium",
     [(-46,16,1.2),(-38.5,11.5,1.2),(-27,4,1.1),(-13,.4,1.0),(-6.2,0,1.0)], "Flat out to the line.")
edge("wall", "Climbing Wall", "link", "power", "meadow_out", "quarry_in",
     [(-46,16,1.2),(-55.5,11.5,1.2),(-60.5,3,1.2),(-60.3,-1.5,5.5),(-57,-12.5,5.5),(-46.5,-18,5.5)], "Straight up the rock. Strong dinos pull ahead here.")
edge("cave", "Crystal Cave", "link", "run", "meadow_out", "quarry_in",
     [(-46,16,1.2),(-47.5,9,1.3),(-46.6,-1,3.4),(-47.4,-11,5.4),(-46.5,-18,5.5)], "A twisty run in the dark, past glowing crystals.")
edge("quarry", "Boulder Quarry", "zone", "power", "quarry_in", "quarry_out",
     [(-46.5,-18,5.5),(-45.3,-25,5.5),(-40.5,-30.3,5.5),(-33.5,-33.2,5.5),(-26.5,-36.5,5.5),(-18,-34,5.5)], "Push your ball along between the rocks.")
edge("quarry_home", "Goal Rush", "home", "power", "quarry_out", "stadium",
     [(-18,-34,5.5),(-12.5,-28.5,5.4),(-5,-22.5,3.4),(-.6,-16,1.4),(0,-11,1.0),(0,-6.2,1.0)], "Push the ball all the way down to the goal!")
edge("clouds", "Cloud Rings", "link", "fly", "quarry_out", "cliffs_in",
     [(-18,-34,5.5),(-11.5,-43.5,10),(2,-48,13),(14,-43.5,12),(19,-34,9)], "Out over the sea, ring to ring.")
edge("bridge", "Rope Bridge", "link", "run", "quarry_out", "cliffs_in",
     [(-18,-34,5.5),(-8,-35.8,5.6),(4,-34.6,7.4),(12,-33.2,8.8),(19,-34,9)], "Wobbly! Keep your feet on the planks.")
edge("cliffs", "Windy Cliffs", "zone", "fly", "cliffs_in", "cliffs_out",
     [(19,-34,9),(27,-38,12.5),(36,-35,13.5),(43.5,-30,12.5),(48,-23,12),(46,-15,9)], "Ride the gusts from ring to ring.")
edge("cliffs_home", "Stadium Glide", "home", "fly", "cliffs_out", "stadium",
     [(46,-15,9),(39,-7.5,9.5),(27,-3,6),(13,-.4,2.6),(6.2,0,1.0)], "One long glide down to the line.")
edge("falls", "Waterfall Slide", "link", "swim", "cliffs_out", "lagoon_in",
     [(46,-15,9),(56,-11,8.8),(60.5,-4,8.4),(60.5,.5,0.1),(56,8.5,0),(46,14,0)], "Over the edge and down with a splash!")
edge("canyon", "Canyon Swoop", "link", "fly", "cliffs_out", "lagoon_in",
     [(46,-15,9),(47.5,-7,9),(46,0,5),(45,7,2.2),(46,14,0)], "Fold the wings and dive between the walls.")
edge("lagoon", "Lily Lagoon", "zone", "swim", "lagoon_in", "lagoon_out",
     [(46,14,0),(47.5,21,0),(42.5,28,0),(34,31.5,0),(25,37,0),(16,35,0)], "Stroke on the beat, round the lily pads.")
edge("lagoon_home", "Stadium Canal", "home", "swim", "lagoon_out", "stadium",
     [(16,35,0),(13,28,0),(7,22.8,0),(1.3,17.6,0),(0,12.2,0),(0,9.6,1.0),(0,6.2,1.0)], "Up the canal and out at the line.")
edge("sea", "Open Sea", "link", "swim", "lagoon_out", "meadow_in",
     [(16,35,0),(11.5,44.5,0),(-1,49.5,0),(-12,46.5,0),(-14.6,41,1.1),(-16,36,1.2)], "Big waves, buoy to buoy.")
edge("shore", "Sandy Shore", "link", "run", "lagoon_out", "meadow_in",
     [(16,35,0),(10.4,35,0.1),(8,35,0.4),(0,34,0.9),(-8,35,1.1),(-16,36,1.2)], "Soft sand: heavy going, so pace yourself.")

def smooth(ctrl, step=0.4):
    """A smooth line through the points (centripetal, so no loops), evenly spaced."""
    p = np.array(ctrl, float)
    p = np.vstack([2*p[0]-p[1], p, 2*p[-1]-p[-2]])
    out = []
    for i in range(1, len(p)-2):
        a, b, c, d = p[i-1:i+3]
        t0 = 0; t1 = t0+np.linalg.norm((b-a)[:2])**.5; t2 = t1+np.linalg.norm((c-b)[:2])**.5; t3 = t2+np.linalg.norm((d-c)[:2])**.5
        t = np.linspace(t1, t2, 60, endpoint=False)[:, None]
        A1 = (t1-t)/(t1-t0)*a+(t-t0)/(t1-t0)*b; A2 = (t2-t)/(t2-t1)*b+(t-t1)/(t2-t1)*c; A3 = (t3-t)/(t3-t2)*c+(t-t2)/(t3-t2)*d
        B1 = (t2-t)/(t2-t0)*A1+(t-t0)/(t2-t0)*A2; B2 = (t3-t)/(t3-t1)*A2+(t-t1)/(t3-t1)*A3
        q = (t2-t)/(t2-t1)*B1+(t-t1)/(t2-t1)*B2
        q[:, 2] = np.clip(q[:, 2], min(b[2], c[2]), max(b[2], c[2]))
        out.append(q)
    q = np.vstack(out+[p[-2][None]])
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q[:, :2], axis=0), axis=1))])
    n = int(s[-1]/step)+1
    u = np.linspace(0, s[-1], n)
    return np.stack([np.interp(u, s, q[:, k]) for k in range(3)], 1), s[-1]

def tightest(p):
    d = np.gradient(p[:, :2], axis=0); a = np.unwrap(np.arctan2(d[:, 1], d[:, 0])); return .4/np.abs(np.gradient(a))[6:-6].max()
for e in E.values():
    e["pts"], L = smooth(e.pop("ctrl"))
    e["m"] = int(round(L*M))

# ---- The land's shape ----
def ss(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def noise(X, Z, scale, seed):
    r = np.random.default_rng(seed); v = 0
    for k in range(5):
        a, f, ph = r.uniform(0, 6.28), scale*r.uniform(.6, 1.6), r.uniform(0, 6.28, 2)
        v = v+np.sin((X*np.cos(a)+Z*np.sin(a))*f+ph[0])*np.cos((Z*np.cos(a)-X*np.sin(a))*f*.8+ph[1])
    return v/5

CELL = 0.4
nx, nz = int(2*W/CELL)+1, int(2*H/CELL)+1
X, Z = np.meshgrid(np.linspace(-W, W, nx), np.linspace(-H, H, nz))
n1, n2 = noise(X, Z, .16, 1), noise(X, Z, .45, 2)
r = (np.abs(X/68.5)**2.7+np.abs((Z+.5)/46)**2.7)**(1/2.6)+n1*.05+n2*.015     # 1 at the coast
up = ss(-3, -7, Z+n1*3+n2*1.0)                                              # the high ground at the back
high = 5.5+3.5*ss(5, 10, X+n2*1.5)
low = np.where(X < 0, 1.2, 1.0)
h = low*(1-up)+high*up+n2*.12
beach = ss(1.0, .80, r)*(1-up)+ss(1.0, .965, r)*up                          # sand slopes in, cliffs stand straight
h = -3+(h+3)*beach
R = np.hypot(X, Z)                                                          # the stadium's bowl
b = ss(20, 15.5, R+n1*1.5); h = h*(1-b)+1.0*b
rav = ss(4.6, 2.6, np.abs(X-3.5-n1*2))*ss(-19, -23, Z); h = h*(1-rav)+(-1.6)*rav
lag = E["lagoon"]["pts"]; canal = E["lagoon_home"]["pts"]; canal = canal[canal[:, 2] < .05]
d_l = cKDTree(lag[:, :2]).query(np.c_[X.ravel(), Z.ravel()])[0].reshape(X.shape)
wet = ss(9.5, 6.4, d_l+n2*2); h = h*(1-wet)+np.minimum(h, -1.3)*wet
d_c = cKDTree(canal[:, :2]).query(np.c_[X.ravel(), Z.ravel()])[0].reshape(X.shape)
wet = ss(5.8, 4.4, d_c); h = h*(1-wet)+np.minimum(h, -1.3)*wet
ground = [k for k in E if E[k]["skill"] in ("run", "power")]
# The canyon: walls either side of the swoop.
p = E["canyon"]["pts"][18:-8]
d, i = cKDTree(p[:, :2]).query(np.c_[X.ravel(), Z.ravel()]); d = d.reshape(X.shape); y = p[i, 2].reshape(X.shape)
m = ss(4.3, 3.3, d); h = h*(1-m)+np.minimum(h, y-2.2)*m
wall = ss(4.2, 5.0, d)*ss(7.4, 6.2, d)*(np.abs(Z+0) < 9); clear = ss(5.0, 6.0, cKDTree(np.vstack([E["falls"]["pts"], E["cliffs_home"]["pts"]])[:, :2]).query(np.c_[X.ravel(), Z.ravel()])[0].reshape(X.shape))
h = h+wall*clear*np.maximum(0, y+2.4+n2-h)
# A sandbar round the lagoon, with a few gaps for the sea to come in.
away = ((X-24)*1.0+(Z-16)*1.2) > 14
bar = ss(7.6, 8.8, d_l+n2)*ss(12.6, 10.8, d_l+n2)*away*ss(-.42, -.25, n1)*ss(12, 16, Z+X*.1)*ss(24, 28, X)
d_f = cKDTree(E["falls"]["pts"][:, :2]).query(np.c_[X.ravel(), Z.ravel()])[0].reshape(X.shape); bar = bar*ss(5.5, 7, d_f)
h = h*(1-bar)+np.maximum(h, .75)*bar
# Under the waterfall it's all water, down to the lagoon.
p = E["falls"]["pts"]; p = p[p[:, 2] < .05]
wet = ss(6.4, 4.6, cKDTree(p[:, :2]).query(np.c_[X.ravel(), Z.ravel()])[0].reshape(X.shape)); h = h*(1-wet)+np.minimum(h, -1.3)*wet
# Under the roads, all of them at once: flat ground where dinos run, deep water
# where they swim, and between two roads close together something of both, more
# of the nearer one's. (One after the other, the last one buried the rest.)
most, sums, depth = np.zeros_like(h), np.full_like(h, 1e-9), np.zeros_like(h)
def gap(k): return (E[k]["pts"][:, 0] > -3) & (E[k]["pts"][:, 0] < 10) if k == "bridge" else np.zeros(len(E[k]["pts"]), bool)   # (the bridge hangs over it)
for k in ground+["falls", "lagoon", "lagoon_home", "sea"]:
    p = E[k]["pts"]; y = p[:, 2]-(0.25 if k == "falls" else 0.06)
    if E[k]["skill"] == "swim":                              # (a beach that drops off fast, so nobody swims through sand)
        dry = p[:, 2] > .05; s_ = np.arange(len(p))*.4
        off = np.min(np.abs(s_[:, None]-s_[dry][None]), 1) if dry.any() else np.full(len(p), 9.0)
        y = np.where(dry, y, -.1-1.2*np.clip(off/1.6, 0, 1))
    use = ~gap(k)
    d, i = cKDTree(p[use][:, :2]).query(np.c_[X.ravel(), Z.ravel()]); d, y = d.reshape(X.shape), y[use][i].reshape(X.shape)
    m = ss(6.6, 4.3, d); w = m/(d+.3)**5; most = np.maximum(most, m); sums += w; depth += w*y
h = h*(1-most)+depth/sums*most
for k in ("bridge", "cliffs_home", "cliffs", "clouds"):      # (nothing pokes up through the planks, or into who flies over)
    p = E[k]["pts"]; d, i = cKDTree(p[:, :2]).query(np.c_[X.ravel(), Z.ravel()]); d, y = d.reshape(X.shape), (p[:, 2]-np.where(gap(k), .4, .06))[i].reshape(X.shape)
    m = ss(6.0, 4.6, d); h = h*(1-m)+np.minimum(h, y)*m
h = gaussian_filter(h, .6)

gz, gx = np.gradient(h, CELL)
N = np.stack([-gx, np.ones_like(h), -gz], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
# ---- The land's paint ----
PX = 16                                                  # pixels per unit
tw, th = int(2*W*PX), int(2*H*PX)
def big(a): return np.asarray(Image.fromarray(a.astype(np.float32)).resize((tw, th), Image.BICUBIC))
hb, slope = big(h), big(gaussian_filter(1-N[..., 1], .5))
xb, zb = np.meshgrid(np.linspace(-W, W, tw), np.linspace(-H, H, th))
n3, n4 = noise(xb, zb, .5, 5), noise(xb, zb, 1.4, 6)
col = np.zeros((th, tw, 3), np.float32)
def paint(c, m):
    c = np.array([int(c[i:i+2], 16) for i in (1, 3, 5)], np.float32)
    col[:] = col*(1-m[..., None])+c*m[..., None]
def hard(a, b, x): return np.clip((x-a)/(b-a), 0, 1)
one = np.ones((th, tw), np.float32)
paint("#a7e06a", one)
paint("#96d45c", hard(.10, .16, n3)*.8); paint("#bdeb80", hard(.24, .28, noise(xb, zb, .7, 9)))
q = hard(-4, -5, zb+n3*3)*hard(-6, -8, xb+n4*2)                 # the quarry's warm dust
paint("#edc48f", q); paint("#e2b077", q*hard(.12, .17, n3))
c = hard(-4, -5, zb+n3*3)*hard(8, 9, xb+n4); paint("#c4ecab", c*.8)   # paler grass up on the cliffs
sand = hard(.95, .82, hb+n4*.12)*hard(-6, -4, zb); paint("#ffe9b8", sand)
sh = hard(27, 29, zb+n4)*hard(18, 16, np.abs(xb)); paint("#ffe9b8", sh)
rock = hard(.13, .2, slope); paint("#ecdcbc", rock)
band = hard(.0, .25, np.sin(hb*3.1+n3*2.2)); paint("#d6bf98", rock*band*.8)
rq = rock*hard(-2, -6, xb); paint("#e8b98c", rq); paint("#cf9a6c", rq*band*.8)
paint("#8fd3dc", hard(.0, -.35, hb))
paint("#f1c58d", hard(12.2, 12.0, np.hypot(xb, zb)))
img = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8))
img.save(os.path.join(HERE, "land.webp"), quality=90, method=6)

# ---- The sea: two little pictures its shader reads (raceway_sea.gdshader) ----
# shore.png: how far the land is, (meters + 1) / 11.
s = 6; sw, sh_ = int(2*W*s), int(2*H*s)
hs = np.asarray(Image.fromarray(h.astype(np.float32)).resize((sw, sh_), Image.BICUBIC))
d = np.where(hs < 0, distance_transform_edt(hs < 0), -distance_transform_edt(hs >= 0))/s
Image.fromarray((np.clip((d+1)/11, 0, 1)*255+.5).astype(np.uint8)).save(os.path.join(HERE, "shore.png"), optimize=True)
# ripples.png: a tile of bent dashes like the gardens' (water_toon.gdshaderinc
# "streaks"). Red: how far inside a dash (0.5 is its edge), green: when it shows.
TILE, CELLS = 512, 16; px = TILE//CELLS; dice = np.random.default_rng(4)
tile = np.zeros((TILE, TILE, 3), np.float32); g = (np.arange(px)+.5)/px-.5; fx, fy = np.meshgrid(g, g)
for r_ in range(CELLS):
    shift, row = int(dice.integers(0, TILE)), np.zeros((px, TILE, 3), np.float32)
    for c_ in range(CELLS):
        a, b = dice.random(2); x = fx+(b-.5)*.3; y = fy+.12*np.sin(x*5+a*6)+(a-.5)*.25
        if b >= .35: row[:, c_*px:(c_+1)*px, 0] = np.clip(.5+(1-np.hypot(x/(.26+.18*a), y/.11))*.5, 0, 1)
        row[:, c_*px:(c_+1)*px, 1] = a
    tile[r_*px:(r_+1)*px] = np.roll(row, shift, 1)
Image.fromarray((tile*255+.5).astype(np.uint8)).save(os.path.join(HERE, "ripples.png"), optimize=True)
rng.bit_generator.advance(996)   # (the throws the painted sea before this one used, so every tree stays where it was)

# ---- What stands where ----
ends = np.vstack([E[z]["pts"][-1:, :2] for z in ZONES]); allp = np.vstack([e["pts"][:, :2] for e in E.values()]+[ends+4*np.array([np.cos(a), np.sin(a)]) for a in np.linspace(0, 6, 12)]); tree = cKDTree(allp)
def ground_y(x, z): return float(h[int(round((z+H)/CELL)), int(round((x+W)/CELL))])
def flat(x, z): return N[int(round((z+H)/CELL)), int(round((x+W)/CELL)), 1]
props, taken = [], []
def scatter(names, n, ok, room, size, off=3.6):
    for _ in range(n*30):
        if n <= 0: break
        x, z = rng.uniform(-62, 62), rng.uniform(-44, 44)
        if not ok(x, z) or tree.query([x, z])[0] < off or np.hypot(x, z) < 19 or flat(x, z) < .93 or ground_y(x, z) < .35: continue
        if any(np.hypot(x-a, z-c) < room+q for a, c, q in taken): continue
        taken.append((x, z, room)); n -= 1
        props.append([str(rng.choice(names)), round(x, 2), round(ground_y(x, z), 2), round(z, 2), round(rng.uniform(0, 6.28), 2), round(size*rng.uniform(.85, 1.2), 2)])
west, back = (lambda x, z: x < 0), (lambda z: z < -5)
scatter(["apple_tree"], 16, lambda x, z: z > 3 and x < 16 and z < 32, 1.7, 1.0, 5.6)
scatter(["raspberry_bush", "blueberry_bush"], 14, lambda x, z: z > 2 and x < 40 and z < 33, 1.1, 1.1, 5.0)
scatter(["pine_tree", "little_pine"], 20, lambda x, z: -26 < z < -8 and 9 < x < 42, 1.3, 1.0, 5.6)
scatter(["pine_tree"], 5, lambda x, z: z < -8 and x < -10, 1.3, .9, 5.6)
scatter(["palm"], 13, lambda x, z: z > 12 and (x > 20 or z > 27), 1.5, 1.0, 5.2)

# The cave's doors, as far in as it takes to be clear of the roads beside it.
DOOR = 9.4/M
s_ = np.arange(len(E["cave"]["pts"]))*.4; beside = np.min([cKDTree(E[k]["pts"][:, :2]).query(E["cave"]["pts"][:, :2])[0] for k in ("wall", "meadow_home", "quarry", "meadow")], 0)
CAVE = [float(s_[beside > DOOR][0]/s_[-1]), float(s_[beside > DOOR][-1]/s_[-1])]

# ---- For the game: each piece of track as a line of points in meters, one
# every STEP along it (climbs and drops count too), and what you do where.
STEP = 0.4
FLOAT = 6.2                                                  # the lagoon's turntable is a float this big (raceway.gd too)
# What's on each piece, as shares of its length: logs to jump, hoops to fly
# through.
START = 9.0                                                  # the start arches stand this far in (clear of where the ways join)
THINGS = {"meadow": {"logs": [.36, .54, .72, .88]}, "meadow_home": {"logs": [.28, .56]}, "cave": {"logs": [.5]}, "shore": {"logs": [.35, .7]}, "bridge": {"logs": [.25, .88]},
          "clouds": {"rings": [.22, .4, .58, .76]}, "cliffs": {"rings": [.32, .48, .64, .8]}, "cliffs_home": {"rings": [.2, .42, .64]}, "canyon": {"rings": [.3, .55, .78]},
          "wall": {"logs": [.68, .84]}}
out = {}
for k, e in E.items():
    p = e["pts"][:, [0, 2, 1]]*M                             # x, y (up), z
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    n = int(round(L[-1]/STEP))+1; u = np.linspace(0, L[-1], n)
    p = np.stack([np.interp(u, L, p[:, q]) for q in range(3)], 1)
    e["line"] = p; y = p[:, 1]
    if k == "wall":                                          # a ball to push to a goal, the climb, logs to jump
        steep = np.nonzero(np.abs(np.gradient(y, u)) > .6)[0]; a, b = u[steep[0]], u[steep[-1]]
        does = [["shove", 0, a], ["climb", a, b], ["run", b, L[-1]]]
    elif k in ("lagoon_home", "sea"):                        # out of the water at the end
        a = u[np.nonzero(y > .1)[0][0]]; does = [["dash", 0, FLOAT], ["swim", FLOAT, a], ["dash", a, L[-1]]]
    elif k in ("lagoon", "falls"):                           # up on the turntable at its end, or off it at its start
        does = [["swim", 0, L[-1]-FLOAT], ["dash", L[-1]-FLOAT, L[-1]]] if k == "lagoon" else [["dash", 0, 5.4], ["swim", 5.4, L[-1]]]
    else:
        does = [[{"quarry": "shove", "quarry_home": "shove"}.get(k, e["skill"]), 0, L[-1]]]
    out[k] = {"name": e["name"], "kind": e["kind"], "skill": e["skill"], "from": e["frm"], "to": e["to"], "about": e["about"],
              "m": round(float(L[-1]), 2), **({"tunnel": [round(f*float(L[-1]), 2) for f in CAVE]} if k == "cave" else {}), **{q: [round(f*float(L[-1]), 2) for f in v] for q, v in THINGS.get(k, {}).items()}, "does": [[d, round(float(a), 2), round(float(b), 2)] for d, a, b in does], "pts": np.round(p, 2).tolist()}
G = 5                                                        # the ground's height every G cells (for the camera)
json.dump({"step": STEP, "start": START, "zones": ZONES, "wide": round(WIDE*M, 2), "edges": out,
           "props": [[q[0], round(q[1]*M, 2), round(q[2]*M, 2), round(q[3]*M, 2), q[4], round(q[5]*M, 2)] for q in props],
           "ground": {"cell": round(CELL*G*M, 3), "x": round(-W*M, 2), "z": round(-H*M, 2), "nx": h[::G, ::G].shape[1], "y": np.round(h[::G, ::G]*M, 1).ravel().tolist()}},
          open(os.path.join(HERE, "network.json"), "w"), separators=(",", ":"))

# ---- land.glb ----
meshes = []                                                  # name, points, normals, uvs, triangles
V = np.stack([X*M, h*M, Z*M], -1).reshape(-1, 3); VN = N.reshape(-1, 3); UV = np.stack([(X+W)/(2*W), (Z+H)/(2*H)], -1).reshape(-1, 2)
CH = 48                                                      # cells to a chunk
for i0 in range(0, nz-1, CH):
    for j0 in range(0, nx-1, CH):
        i, j = np.meshgrid(np.arange(i0, min(i0+CH, nz-1)), np.arange(j0, min(j0+CH, nx-1)), indexing="ij"); a = (i*nx+j).ravel()
        a = a[np.max([V[a, 1], V[a+1, 1], V[a+nx, 1], V[a+nx+1, 1]], 0) > -.7]     # (not what's deep under water)
        if len(a) == 0: continue
        t = np.stack([a, a+nx, a+1, a+1, a+nx, a+nx+1], 1).ravel(); u, inv = np.unique(t, return_inverse=True)
        meshes.append((f"Land_{i0//CH}_{j0//CH}", V[u], VN[u], UV[u], inv))
for q, k in enumerate(ground+["falls", "sea", "lagoon_home"]):
    runs = [E[k]["line"]]
    if k in ("sea", "lagoon_home"):                          # (up the beach at its end)
        p = runs[0]; runs = [p[p[:, 1] > .12]]
    if k == "bridge":
        p = runs[0]; runs = [p[p[:, 0] < -2.6*M], p[p[:, 0] > 9.6*M]]
    if k == "shore":                                         # (from the edge of the float it leaves)
        runs = [runs[0][int((FLOAT-.4)/STEP):]]
    if k == "falls":
        p = runs[0]; runs = [p[:np.nonzero(p[:, 1] < .12)[0][0]+3]]
    if k == "wall":                                          # (the planks stand where it climbs)
        p = runs[0]; a, b = out[k]["does"][1][1:]; s_ = np.arange(len(p))*STEP; runs = [p[s_ <= a+.3], p[s_ >= b-.1]]
    for r_i, p in enumerate(runs):
        t = np.gradient(p, axis=0); f = t[:, [0, 2]]/np.maximum(np.linalg.norm(t[:, [0, 2]], axis=1, keepdims=True), 1e-6)
        side = np.stack([-f[:, 1], 0*f[:, 0], f[:, 0]], 1); nrm = np.cross(side, t); nrm /= np.linalg.norm(nrm, axis=1, keepdims=True); nrm *= np.sign(nrm[:, 1:2]+1e-9)
        half = (WIDE/2+.35)*M; along = np.arange(len(p))*STEP; P3, N3, U3 = [], [], []
        for o in (-half, 0, half):
            P3.append(p+side*o+np.array([0, .02+q*.004, 0])); N3.append(nrm); U3.append(np.stack([np.full(len(p), o), along], 1))
        n = len(p); a = np.arange(n-1); tri = []
        for c in (0, 1):
            A, B = a+c*n, a+(c+1)*n; tri.append(np.stack([A, A+1, B, B, A+1, B+1], 1).ravel())
        meshes.append((f"Track_{k if k not in ('sea', 'lagoon_home') else 'shore'}_{q}{r_i}", np.vstack(P3), np.vstack(N3), np.vstack(U3), np.concatenate(tri)))
buf = bytearray(); views, acc, gm, nodes = [], [], [], []
def add(a, comp, typ, target, mm=False):
    while len(buf) % 4: buf.append(0)
    views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": a.nbytes, "target": target}); buf.extend(a.tobytes())
    d = {"bufferView": len(views)-1, "componentType": comp, "count": len(a), "type": typ}
    if mm: d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
    acc.append(d); return len(acc)-1
for name, v, n, uv, t in meshes:
    f = np.cross(v[t[1::3]]-v[t[0::3]], v[t[2::3]]-v[t[0::3]]); up = np.sum(f*n[t[0::3]], 1) < 0   # (every triangle faces the way its normals do)
    t = t.reshape(-1, 3).copy(); t[up] = t[up][:, ::-1]
    gm.append({"name": name, "primitives": [{"attributes": {"POSITION": add(v.astype("<f4"), 5126, "VEC3", 34962, True), "NORMAL": add(n.astype("<f4"), 5126, "VEC3", 34962), "TEXCOORD_0": add(uv.astype("<f4"), 5126, "VEC2", 34962)},
                                             "indices": add(t.ravel().astype("<u4"), 5125, "SCALAR", 34963)}]}); nodes.append({"name": name, "mesh": len(gm)-1})
while len(buf) % 4: buf.append(0)
js = json.dumps({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": gm, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(buf)}]}, separators=(",", ":")).encode()
js += b" "*(-len(js) % 4)
with open(os.path.join(HERE, "land.glb"), "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 28+len(js)+len(buf))+struct.pack("<II", len(js), 0x4E4F534A)+js+struct.pack("<II", len(buf), 0x004E4942)+buf)
print(len(meshes), "meshes,", sum(len(m[4])//3 for m in meshes)//1000, "k triangles")
for k, e in out.items(): print(f"{k:13s}{e['name']:18s}{e['skill']:6s}{e['m']:6.1f} m  {e['does']}")
