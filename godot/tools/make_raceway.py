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
# The Waterfall Slide: a ribbon of its own (raceway_falls.gdshader).
p = E["falls"]["line"]; p = p[:np.nonzero(p[:, 1] < .12)[0][0]+3]
t = np.gradient(p, axis=0); f = t[:, [0, 2]]/np.maximum(np.linalg.norm(t[:, [0, 2]], axis=1, keepdims=True), 1e-6)
side = np.stack([-f[:, 1], 0*f[:, 0], f[:, 0]], 1); nrm = np.cross(side, t); nrm /= np.linalg.norm(nrm, axis=1, keepdims=True); nrm *= np.sign(nrm[:, 1:2]+1e-9)
half = (WIDE/2+.35)*M; n = len(p); a = np.arange(n-1); tri = [np.stack([A, A+1, B, B, A+1, B+1], 1).ravel() for A, B in ((a, a+n), (a+n, a+2*n))]
meshes.append(("Track_falls_0", np.vstack([p+side*o+np.array([0, .05, 0]) for o in (-half, 0, half)]), np.vstack([nrm]*3), np.vstack([np.stack([np.full(n, o), np.arange(n)*STEP], 1) for o in (-half, 0, half)]), np.concatenate(tri)))

# ---- The roads: every one that's run on, drawn as one shape ----
# Where roads meet each other, a turntable or the stadium's floor, the corners
# between them are rounded off (ROUND), a kerb runs only round the outside of it
# all, and one road's color melts into the next one's. All in meters.
ROUND = 3.2                                                  # how round the corners between two roads are
KERB = .35*M                                                 # the kerb, just outside the lanes
HALF = WIDE/2*M+KERB
DISC = 5.2                                                   # the turntables (raceway.gd WIDE)
runs = []                                                    # {"id", "p": its line, "s": meters along, "kind": which color, "ends": how it starts and stops}
def leg(id, p, s, first, last): runs.append({"id": id, "p": p, "s": s, "kind": "shore" if id in ("shore", "sea", "lagoon_home") else E[id]["skill"], "ends": (first, last)})
def land_at(P):
    x, z = (P[:, 0]/M+W)/CELL, (P[:, 1]/M+H)/CELL; i, j = x.astype(int), z.astype(int); x, z = x-i, z-j
    return ((h[j, i]*(1-x)+h[j, i+1]*x)*(1-z)+(h[j+1, i]*(1-x)+h[j+1, i+1]*x)*z)*M
def upto(p, a, b):
    """The part of a line from a to b meters along it, ending exactly there."""
    s = np.arange(len(p))*STEP; u = np.concatenate([[a], s[(s > a+.1) & (s < b-.1)], [b]]); return np.stack([np.interp(u, s, p[:, c]) for c in range(3)], 1), u
for k in ground+["sea", "lagoon_home"]:
    p = E[k]["line"]; s_ = np.arange(len(p))*STEP
    if E[k]["to"] == "stadium":                              # (on under the edge of the stadium's round floor)
        f = p[-1]-p[-6]; f[1] = 0; f /= np.linalg.norm(f); p = np.vstack([p, p[-1]+f*np.arange(1, 6)[:, None]*STEP]); s_ = np.arange(len(p))*STEP
    if k in ("sea", "lagoon_home"): u = np.nonzero(p[:, 1] > .12)[0][0]+2; leg(k, p[u:], s_[u:], "brush", "")   # (up the beach at its end)
    elif k == "bridge":                                      # (in under its first and last planks: bake_raceway.gd _bridge)
        u = np.linspace(0, s_[-1], 2000); f = np.stack([np.interp(u, s_, p[:, c]) for c in range(3)], 1); gap = u[f[:, 1]-land_at(f[:, [0, 2]]) > .6]
        leg(k, *upto(p, 0, gap[0]-1.5), "", "flat"); leg(k, *upto(p, gap[-1]+2.35, s_[-7]), "flat", "brush")
    elif k == "shore": u = int((FLOAT-.4)/STEP); leg(k, p[u:], s_[u:], "flat", "")   # (from the edge of the float it leaves)
    elif k == "wall": a, b = out[k]["does"][1][1:]; q, u = upto(p, 0, a); f = q[-2]-q[-4]; f[1] = 0; f /= np.linalg.norm(f); on = np.arange(1, 5)[:, None]*STEP; leg(k, np.vstack([q, q[-1]+f*on]), np.concatenate([u, a+on[:, 0]]), "", "flat"); leg(k, *upto(p, b-.1, s_[-1]), "flat", "")   # (in under the foot of the wall, and on from its top)
    else: leg(k, p, s_, "", "")
rounds = [(E[z]["line"][-1], DISC) for z in ("meadow", "quarry")]+[(np.array([0, M, 0]), 7.05)]
for q in runs:
    p = q["p"]; n = 8*(len(p)-1)+1; u = np.linspace(0, len(p)-1, n); q["fine"] = np.stack([np.interp(u, np.arange(len(p)), p[:, c]) for c in range(3)], 1)
    q["tree"] = cKDTree(q["fine"][:, [0, 2]])
    a, b = p[0]-p[2], p[-1]-p[-3]; q["out"] = [(e, w[[0, 2]], (d/np.hypot(d[0], d[2]))[[0, 2]]) for e, w, d in ((q["ends"][0], p[0], a), (q["ends"][1], p[-1], b)) if e]
def near(P):
    """How far each spot is from each road's middle, and how high that road is there."""
    d, y = [], []
    for q in runs:
        a, i = q["tree"].query(P); d.append(a); y.append(q["fine"][i, 1])
    return np.array(d), np.array(y)
def edge_of(P, d):
    """How far each spot is outside each road (minus: inside it)."""
    o = d-HALF
    for i, q in enumerate(runs):
        for e, w, f in q["out"]: o[i] = np.maximum(o[i], (P-w)@f)
    return o
def outside(P, d=None):                                      # …and outside all of them, turntables and the stadium too
    d = near(P)[0] if d is None else d
    return np.min(np.vstack([edge_of(P, d)]+[np.hypot(P[:, 0]-c[0], P[:, 1]-c[2])-r_ for c, r_ in rounds]), 0)
G_ = .25; gx_, gz_ = np.arange(-W*M, W*M, G_), np.arange(-H*M, H*M, G_); GX, GZ = np.meshgrid(gx_, gz_); GP = np.c_[GX.ravel(), GZ.ravel()]
def cuts(F, level, wanted=None):
    """Where F crosses a level, as short pieces (marching squares)."""
    F = F-level; F = np.where(F == 0, 1e-9, F); a, b, c, d = F[:-1, :-1], F[:-1, 1:], F[1:, 1:], F[1:, :-1]
    some = (np.minimum(np.minimum(a, b), np.minimum(c, d)) < 0) & (np.maximum(np.maximum(a, b), np.maximum(c, d)) > 0); segs = []
    for i, j in zip(*np.nonzero(some)):
        v = [F[i, j], F[i, j+1], F[i+1, j+1], F[i+1, j]]; q = [(gx_[j], gz_[i]), (gx_[j+1], gz_[i]), (gx_[j+1], gz_[i+1]), (gx_[j], gz_[i+1])]; hit = []
        for m in range(4):
            u, w = v[m], v[(m+1) % 4]
            if u*w < 0: t = u/(u-w); hit.append((q[m][0]+(q[(m+1) % 4][0]-q[m][0])*t, q[m][1]+(q[(m+1) % 4][1]-q[m][1])*t))
        for m in range(0, len(hit)-1, 2): segs.append((hit[m], hit[m+1]))
    return segs
D0 = outside(GP).reshape(GX.shape)
rim = np.array(cuts(D0, ROUND)); rim = np.concatenate([rim[:, 0]*(1-t)+rim[:, 1]*t for t in (0, .25, .5, .75)]); rim = cKDTree(rim)
def rounded(P, d=None): return np.where((o := outside(P, d)) < ROUND, ROUND-rim.query(P)[0], o)   # the same with its corners rounded
def tips(P):
    """Ends that stop on open ground wear out into it, round and a little wavy."""
    o = np.full(len(P), -99.0)
    for q in runs:
        for e, w, f in q["out"]:
            if e != "brush": continue
            v = P-w; a, x = v@f, v@np.array([-f[1], f[0]]); here_ = (np.abs(x) < HALF+1) & (a > -4) & (a < 4)
            tip = .2+.3*np.sin(x*1.9+w[0])+.14*np.sin(x*4.3+w[1]*2)-.13*x*x
            o = np.where(here_, np.maximum(o, a-tip), o)
    return o
kinds = np.array([{"run": 0, "power": 1, "shore": 2}[q["kind"]] for q in runs])
def paint_at(P, d=None, y=None):
    """Color (how much power, how much shore) and height, melting from road to road."""
    if d is None: d, y = near(P)
    w = (d+2.0)**-4*np.clip(1-(edge_of(P, d)-1)/3, 0, 1)+1e-12*(d+1)**-4; w /= w.sum(0)
    return w[kinds == 1].sum(0), w[kinds == 2].sum(0), (w*y).sum(0)
parts = []                                                   # (name, points, uvs, colors, triangles)
def lay(name, P, y, uv, col_, tri): parts.append((name, np.stack([P[:, 0], y, P[:, 1]], 1), uv, col_, tri))
# The lanes: a ribbon for each road, finer where it meets something. Its last
# color says how much of it is open road (dashes and brush strokes fade out in the joins).
for r_i, q in enumerate(runs):
    p = q["p"]; t = np.gradient(p, axis=0)[:, [0, 2]]; t /= np.linalg.norm(t, axis=1, keepdims=True); side = np.stack([-t[:, 1], t[:, 0]], 1); n = len(p)
    if q["ends"][0] == "brush": q["cut"] = (9, n)
    elif q["ends"][1] == "brush": q["cut"] = (0, n-9)
    else: q["cut"] = (0, n)
    X9 = np.linspace(-HALF, HALF, 9); P = (p[:, None, [0, 2]]+side[:, None]*X9[None, :, None]).reshape(-1, 2); d, y = near(P)
    o = np.delete(edge_of(P, d), [i for i, w in enumerate(runs) if w["id"] == q["id"]], 0).min(0); o = np.minimum(o, np.min([np.hypot(P[:, 0]-c[0], P[:, 1]-c[2])-r_ for c, r_ in rounds], 0))
    free = np.clip(o.reshape(n, 9).min(1)/2.6, 0, 1); free = np.minimum(free, np.clip(1+rounded(P, d).reshape(n, 9)[:, [0, 8]].min(1)/.5, 0, 1))   # (and where a tight bend is rounded off)
    free = gaussian_filter(free, 1.0, mode="nearest"); free[free > .985] = 1
    for w, f in [(w, f) for e, w, f in q["out"] if e == "brush"]: free = np.minimum(free, np.clip((-((p[:, [0, 2]]-w)@f)-2.6)/2.4, 0, 1))
    free = free*free*(3-2*free); pw, sh2, yy = paint_at(P, d, y); own = np.repeat(p[:, 1], 9); f9 = np.repeat(free, 9); yy = np.where(f9 >= 1, own, np.maximum(yy, own)); tight = free < 1
    if q["id"] == "wall": tight |= np.min([np.abs(q["s"]-w) for w in out["wall"]["does"][1][1:]], 0) < 4; g = land_at(P); yy = np.where(np.repeat(tight, 9) & (g < yy+.6), np.maximum(yy, g+.01), yy)   # (over the ground swelling at the wall's foot)
    C4 = np.stack([pw, sh2, np.zeros_like(pw), f9], 1); uv = np.stack([np.tile(X9, n), np.repeat(q["s"], 9)], 1); tri = []
    for i in range(q["cut"][0], q["cut"][1]-1):
        cols = [0, 4, 8] if not (tight[i] or tight[i+1]) else list(range(9))
        for a, b in zip(cols, cols[1:]): A, B = i*9+a, i*9+b; tri += [A, A+9, B, B, A+9, B+9]
    lay("Road", P, yy+.02, uv, C4, np.array(tri))
# The rounded corners and the brushed ends: whatever the ribbons leave open.
F0 = rounded(GP).reshape(GX.shape); T0 = tips(GP).reshape(GX.shape); F1 = np.maximum(F0, T0)
def covered(q, P=GP):                                             # (how far each spot is outside a ribbon; 9: past where it's cut off)
    d, i = cKDTree(q["p"][:, [0, 2]]).query(P); a, b = q["cut"]
    return np.where(((i <= a) & (a > 0)) | ((i >= b-1) & (b < len(q["p"]))), 9, d-HALF)
bare = np.min([covered(q) for q in runs], 0).reshape(GX.shape)
want = (F1 < G_*1.5) & ((bare > -.6) | (T0 > -6)) & ~np.any([np.hypot(GX-c[0], GZ-c[2]) < r_-1.2 for c, r_ in rounds], 0)
used, pts2, tri = {}, [], []
def vert(x, z):
    k = (round(x, 4), round(z, 4))
    if k not in used: used[k] = len(pts2); pts2.append((x, z))
    return used[k]
for i, j in zip(*np.nonzero(want[:-1, :-1] | want[1:, 1:] | want[:-1, 1:] | want[1:, :-1])):
    v = [F1[i, j], F1[i, j+1], F1[i+1, j+1], F1[i+1, j]]; q = [(gx_[j], gz_[i]), (gx_[j+1], gz_[i]), (gx_[j+1], gz_[i+1]), (gx_[j], gz_[i+1])]; poly = []
    if min(v) >= 0 or max(bare[i, j], bare[i, j+1], bare[i+1, j], bare[i+1, j+1]) < -.7 : continue
    for m in range(4):
        a, b = v[m], v[(m+1) % 4]
        if a < 0: poly.append(q[m])
        if a*b < 0: t = a/(a-b); poly.append((q[m][0]+(q[(m+1) % 4][0]-q[m][0])*t, q[m][1]+(q[(m+1) % 4][1]-q[m][1])*t))
    ids = [vert(*c) for c in poly]
    for m in range(1, len(ids)-1): tri += [ids[0], ids[m], ids[m+1]]
P = np.array(pts2); under = np.min([covered(q, P) for q in runs], 0); pw, sh2, yy = paint_at(P); yy = np.maximum(yy+.014, land_at(P)+.02)-.12*np.clip(-under/.6, 0, 1)   # (dipping in under the ribbons)
lay("Road", P, yy, np.zeros((len(P), 2)), np.stack([pw, sh2, 0*pw, 0*pw], 1), np.array(tri))
# The kerb: once round the outside, but not over a turntable, the stadium or an open end.
segs = cuts(F0, 0.0); ends_ = {}
for a, b in segs:
    for u, v in ((a, b), (b, a)): ends_.setdefault((round(u[0], 3), round(u[1], 3)), []).append((round(v[0], 3), round(v[1], 3)))
seen, chains = set(), []
for first in sorted(ends_, key=lambda k: len(ends_[k])):
    if first in seen: continue
    line_, at = [first], first; seen.add(first)
    while (nxt := [q for q in ends_[at] if q not in seen]): at = nxt[0]; seen.add(at); line_.append(at)
    chains.append((np.array(line_), len(line_) > 3 and first in ends_[at]))
for line_, loop in chains:
    if len(line_) < 12: continue
    if loop: line_ = np.vstack([line_, line_[:1]])
    s_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line_, axis=0), axis=1))]); n = int(s_[-1]/.325)+1; u = np.linspace(0, s_[-1], n); c = np.stack([np.interp(u, s_, line_[:, i]) for i in (0, 1)], 1)
    c = np.stack([gaussian_filter(c[:-1, i], 1.2, mode="wrap") if loop else gaussian_filter(c[:, i], 1.2, mode="nearest") for i in (0, 1)], 1); c = np.vstack([c, c[:1]]) if loop else c
    keep = np.all([np.hypot(c[:, 0]-m[0], c[:, 1]-m[2]) > r_-.3 for m, r_ in rounds], 0)
    for q in runs:
        for e, w, f in q["out"]:
            v = c-w; a = v@f; x = np.abs(v@np.array([-f[1], f[0]])); keep &= ~((x < HALF-.12) & (a > -.35) & (a < .6)) & ~((x < HALF+.6) & (a > (-2.4 if e == "brush" else .05)) & (a < 1.2))
    stop = np.nonzero(np.diff(np.concatenate([[0], keep.astype(int), [0]])))[0].reshape(-1, 2)
    if loop and len(stop) > 1 and keep[0] and keep[-1]: a, b = stop[-1], stop[0]; stop = stop[1:-1]; pieces = [np.vstack([c[a[0]:-1], c[b[0]:b[1]]])]
    else: pieces = []
    for p in pieces+[c[a:b] for a, b in stop]:
        if len(p) < 5: continue
        s_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); s_ *= max(1, round(s_[-1]/2.6))*2.6/s_[-1]
        e = .05; g = np.stack([rounded(p+[e, 0])-rounded(p-[e, 0]), rounded(p+[0, e])-rounded(p-[0, e])], 1); g = np.stack([gaussian_filter(g[:, i], 1.5, mode="nearest") for i in (0, 1)], 1); g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)
        both = np.vstack([p, p-g*KERB]); d, y = near(both); pw, sh2, yy = paint_at(both, d, y); yy = np.maximum(yy+.034, land_at(both)+.035)
        n = len(p); block = np.floor((s_+1.3)/2.6)*2.6; mid = p[np.clip(np.searchsorted(s_, block), 0, n-1)]; own = kinds[np.argmin(near(mid)[0], 0)]; own = np.tile(own, 2)
        i = np.arange(n-1); tri = np.stack([i, i+1, i+n, i+n, i+1, i+n+1], 1).ravel()
        lay("Kerb", both, yy, np.stack([np.repeat([1.0, 0.0], n), np.tile(s_, 2)], 1), np.stack([own == 1, own == 2, 0*own, 0*own+1], 1).astype(float), tri)
# (joined up into a few pieces by where they are, so only what's in view is drawn)
for name in ("Road", "Kerb"):
    bins = {}
    for _, v, uv, c4, t in (q for q in parts if q[0] == name):
        t = t.reshape(-1, 3); m = v[t].mean(1); where = (m[:, 0] > -8).astype(int)+2*(m[:, 2] > 2).astype(int)
        for b in np.unique(where): u, inv = np.unique(t[where == b], return_inverse=True); bins.setdefault(b, []).append((v[u], uv[u], c4[u], inv.ravel()))
    for b, q in bins.items():
        at = np.cumsum([0]+[len(w[0]) for w in q]); v, t = np.vstack([w[0] for w in q]), np.concatenate([w[3]+a for w, a in zip(q, at)])
        f = np.cross(v[t[1::3]]-v[t[0::3]], v[t[2::3]]-v[t[0::3]]); f *= np.sign(f[:, 1:2]+1e-9); nn = np.zeros_like(v)
        for m in range(3): np.add.at(nn, t[m::3], f)
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9); nn[nn[:, 1] < .2] = [0, 1, 0]
        meshes.append((f"{name}_{b}", v, nn, np.vstack([w[1] for w in q]), t, np.vstack([w[2] for w in q])))

buf = bytearray(); views, acc, gm, nodes = [], [], [], []
def add(a, comp, typ, target, mm=False):
    while len(buf) % 4: buf.append(0)
    views.append({"buffer": 0, "byteOffset": len(buf), "byteLength": a.nbytes, "target": target}); buf.extend(a.tobytes())
    d = {"bufferView": len(views)-1, "componentType": comp, "count": len(a), "type": typ}
    if mm: d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
    acc.append(d); return len(acc)-1
for name, v, n, uv, t, *c4 in meshes:
    f = np.cross(v[t[1::3]]-v[t[0::3]], v[t[2::3]]-v[t[0::3]]); up = np.sum(f*n[t[0::3]], 1) < 0   # (every triangle faces the way its normals do)
    t = t.reshape(-1, 3).copy(); t[up] = t[up][:, ::-1]
    gm.append({"name": name, "primitives": [{"attributes": {"POSITION": add(v.astype("<f4"), 5126, "VEC3", 34962, True), "NORMAL": add(n.astype("<f4"), 5126, "VEC3", 34962), "TEXCOORD_0": add(uv.astype("<f4"), 5126, "VEC2", 34962), **({"COLOR_0": add(c4[0].astype("<f4"), 5126, "VEC4", 34962)} if c4 else {})},
                                             "indices": add(t.ravel().astype("<u4"), 5125, "SCALAR", 34963)}]}); nodes.append({"name": name, "mesh": len(gm)-1})
while len(buf) % 4: buf.append(0)
js = json.dumps({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": gm, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(buf)}]}, separators=(",", ":")).encode()
js += b" "*(-len(js) % 4)
with open(os.path.join(HERE, "land.glb"), "wb") as f:
    f.write(struct.pack("<III", 0x46546C67, 2, 28+len(js)+len(buf))+struct.pack("<II", len(js), 0x4E4F534A)+js+struct.pack("<II", len(buf), 0x004E4942)+buf)
print(len(meshes), "meshes,", sum(len(m[4])//3 for m in meshes)//1000, "k triangles")
for k, e in out.items(): print(f"{k:13s}{e['name']:18s}{e['skill']:6s}{e['m']:6.1f} m  {e['does']}")
