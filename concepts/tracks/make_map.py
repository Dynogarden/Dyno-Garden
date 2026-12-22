"""Concept only: the raceway island for the race track draft. Lays out the
track network (network.json: every piece of track, its skill, its length and
where it goes), and shapes and paints the island (land.bin, land.png,
sea.png) for show_map.gd to draw with the game's own shaders.
Run: python concepts/tracks/make_map.py"""
import json, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter, distance_transform_edt
from scipy.spatial import cKDTree

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "model")
os.makedirs(HERE, exist_ok=True)
W, H = 75.0, 57.0            # half the map's size (its own units)
WIDE = 7.0                   # the track's width: five lanes, a dino in each
M = 1.1                      # meters of race per unit of track
rng = np.random.default_rng(7)

# ---- The network: four areas clockwise round the stadium. Each has a start,
# its own stretch of track, and a turntable at the end that points a race
# home to the stadium or on to the next area by one of two ways.
ZONES = ["meadow", "quarry", "cliffs", "lagoon"]
E = {}
def edge(id, name, kind, skill, frm, to, pts, about):
    E[id] = dict(name=name, kind=kind, skill=skill, frm=frm, to=to, ctrl=pts, about=about)

edge("meadow", "Log Meadow", "zone", "run", "meadow_in", "meadow_out",
     [(-16,36,1.2),(-26,37.5,1.2),(-35,31.5,1.2),(-43.5,28.5,1.2),(-47.5,21,1.2),(-46,14,1.2)], "Hop the logs through the bends.")
edge("meadow_home", "Home Straight", "home", "run", "meadow_out", "stadium",
     [(-46,14,1.2),(-40,7.5,1.2),(-28,3,1.1),(-10,0,1.0)], "Flat out to the line.")
edge("wall", "Climbing Wall", "link", "power", "meadow_out", "quarry_in",
     [(-46,14,1.2),(-56,8.5,1.2),(-60.5,1.5,1.2),(-60,-2.5,5.5),(-56,-9.5,5.5),(-46,-15,5.5)], "Straight up the rock. Strong dinos pull ahead here.")
edge("cave", "Crystal Cave", "link", "run", "meadow_out", "quarry_in",
     [(-46,14,1.2),(-47.5,7,1.4),(-47,-1,3.2),(-46,-8,5.2),(-46,-15,5.5)], "A twisty run in the dark, past glowing crystals.")
edge("quarry", "Boulder Quarry", "zone", "power", "quarry_in", "quarry_out",
     [(-46,-15,5.5),(-47,-22,5.5),(-41.5,-28.5,5.5),(-34,-32,5.5),(-26.5,-36.5,5.5),(-18,-34,5.5)], "Shove the boulders out of the way.")
edge("quarry_home", "Crate Crush", "home", "power", "quarry_out", "stadium",
     [(-18,-34,5.5),(-10,-30,5.4),(-5,-21,3.2),(0,-10,1.0)], "Smash through the crates, all downhill.")
edge("clouds", "Cloud Rings", "link", "fly", "quarry_out", "cliffs_in",
     [(-18,-34,5.5),(-10,-44,10),(3,-47.5,13),(14,-43.5,12),(19,-34,9)], "Out over the sea, ring to ring.")
edge("bridge", "Rope Bridge", "link", "run", "quarry_out", "cliffs_in",
     [(-18,-34,5.5),(-8,-35.5,6.2),(4,-34,7.6),(12,-33,8.8),(19,-34,9)], "Wobbly! Keep your feet on the planks.")
edge("cliffs", "Windy Cliffs", "zone", "fly", "cliffs_in", "cliffs_out",
     [(19,-34,9),(27,-38,12.5),(36,-35,13.5),(43.5,-30,12.5),(48,-23,12),(46,-15,9)], "Ride the gusts from ring to ring.")
edge("cliffs_home", "Stadium Glide", "home", "fly", "cliffs_out", "stadium",
     [(46,-15,9),(39,-7.5,9.5),(27,-3,6),(10,0,1.0)], "One long glide down to the line.")
edge("falls", "Waterfall Slide", "link", "swim", "cliffs_out", "lagoon_in",
     [(46,-15,9),(56,-11,8.8),(60.5,-4,8.4),(60.5,.5,0.1),(56,8.5,0),(46,14,0)], "Over the edge and down with a splash!")
edge("canyon", "Canyon Swoop", "link", "fly", "cliffs_out", "lagoon_in",
     [(46,-15,9),(47.5,-7,9),(46,0,5),(45,7,2.2),(46,14,0)], "Fold the wings and dive between the walls.")
edge("lagoon", "Lily Lagoon", "zone", "swim", "lagoon_in", "lagoon_out",
     [(46,14,0),(47.5,21,0),(42.5,28,0),(34,31.5,0),(25,37,0),(16,35,0)], "Stroke on the beat, round the lily pads.")
edge("lagoon_home", "Stadium Canal", "home", "swim", "lagoon_out", "stadium",
     [(16,35,0),(9,30,0),(5,21,0),(0,12.5,0),(0,9,1.0)], "Up the canal and out at the line.")
edge("sea", "Open Sea", "link", "swim", "lagoon_out", "meadow_in",
     [(16,35,0),(10,45.5,0),(-1,49.5,0),(-12,46,0),(-16,36,1.2)], "Big waves, buoy to buoy.")
edge("shore", "Sandy Shore", "link", "run", "lagoon_out", "meadow_in",
     [(16,35,0),(8,35,0.35),(0,34,0.9),(-8,35,1.1),(-16,36,1.2)], "Soft sand: heavy going, so pace yourself.")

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
lag = E["lagoon"]["pts"]; canal = np.vstack([E["lagoon_home"]["pts"][:-9]])
d_l = cKDTree(lag[:, :2]).query(np.c_[X.ravel(), Z.ravel()])[0].reshape(X.shape)
wet = ss(9.5, 6.4, d_l+n2*2); h = h*(1-wet)+np.minimum(h, -1.3)*wet
d_c = cKDTree(canal[:, :2]).query(np.c_[X.ravel(), Z.ravel()])[0].reshape(X.shape)
wet = ss(5.8, 4.4, d_c); h = h*(1-wet)+np.minimum(h, -1.3)*wet
ground = [k for k in E if E[k]["skill"] in ("run", "power")]
for k in ground+["falls"]:
    p = E[k]["pts"]
    if k == "falls": p = p[p[:, 2] > .05]
    if k == "bridge":
        p = p[(p[:, 0] < -3) | (p[:, 0] > 10)]
    d, i = cKDTree(p[:, :2]).query(np.c_[X.ravel(), Z.ravel()])
    d, y = d.reshape(X.shape), p[i, 2].reshape(X.shape)-(0.25 if k == "falls" else 0)
    m = ss(6.6, 4.3, d); h = h*(1-m)+y*m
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
h = gaussian_filter(h, .6)

gz, gx = np.gradient(h, CELL)
N = np.stack([-gx, np.ones_like(h), -gz], -1); N /= np.linalg.norm(N, axis=-1, keepdims=True)
with open(os.path.join(HERE, "land.bin"), "wb") as f:
    np.array([nx, nz], np.int32).tofile(f)
    h.astype(np.float32).tofile(f); N.astype(np.float32).tofile(f)

# ---- The land's paint ----
PX = 26                                                  # pixels per unit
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
def P(p): return [((x+W)*PX, (z+H)*PX) for x, z in p[:, :2]]
def away_from(p):                                         # how far every pixel is from a line
    m = Image.new("L", (tw, th), 255); ImageDraw.Draw(m).line(P(p), fill=0, width=1)
    return distance_transform_edt(np.asarray(m) > 0)/PX
LANE = {"run": ("#e9bd86", "#fffaf0"), "power": ("#d98f63", "#fff1dd")}
far = {k: away_from(E[k]["pts"]) for k in ground}; f_p = E["falls"]["pts"]; f_p = f_p[f_p[:, 2] > .05]; f_d = away_from(f_p)
for w, k2 in ((WIDE+.7, 1), (WIDE, 0)):
    for k in ground:
        c = ("#f3cf92", "#fffdf4")[k2] if k == "shore" else LANE[E[k]["skill"]][k2]
        paint(c, hard(w/2+.04, w/2-.04, far[k]))
    paint(("#59c8ee", "#ffffff")[k2], hard(w/2+.04, w/2-.04, f_d))
img = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)); dr = ImageDraw.Draw(img)
def P(p): return [((x+W)*PX, (z+H)*PX) for x, z in p[:, :2]]
def line(p, w, c, joint=True):
    q = P(p); dr.line(q, fill=c, width=max(1, int(w*PX)))
p = f_p
for o in (-2.7, -1.8, -.9, -.2, .7, 1.6, 2.5):
    t = np.gradient(p[:, :2], axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True); q2 = p[:, :2]+np.c_[-t[:, 1], t[:, 0]]*o
    for i in range(int((o+1)*7) % 9, len(q2)-6, 13): line(q2[i:i+6], .16, "#d8f6ff")
for k in ground:                                          # the dashes between the lanes
    p = E[k]["pts"]; t = np.gradient(p[:, :2], axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True)
    for o in (-1.5, -.5, .5, 1.5):                       # (between the five lanes)
        q2 = p[:, :2]+np.c_[-t[:, 1], t[:, 0]]*o*WIDE/5
        for i in range(3, len(p)-6, 11): line(q2[i:i+6], .14, "#fffaf0")
dr.ellipse([(W-12.5)*PX, (H-12.5)*PX, (W+12.5)*PX, (H+12.5)*PX], fill="#fffaf0")
dr.ellipse([(W-12.1)*PX, (H-12.1)*PX, (W+12.1)*PX, (H+12.1)*PX], fill="#f1c58d")
dr.ellipse([(W-6.6)*PX, (H-6.6)*PX, (W+6.6)*PX, (H+6.6)*PX], fill="#fffaf0")
for i in range(48):                                       # the finish: a checkered ring
    for j in range(2):
        a0, a1 = i*7.5, (i+1)*7.5; r0 = 6.4-j*.8
        dr.pieslice([(W-r0)*PX, (H-r0)*PX, (W+r0)*PX, (H+r0)*PX], a0, a1, fill="#17121f" if (i+j) % 2 else "#ffffff")
dr.ellipse([(W-4.8)*PX, (H-4.8)*PX, (W+4.8)*PX, (H+4.8)*PX], fill="#a7e06a")
img.save(os.path.join(HERE, "land.png"))

# ---- The sea's paint: foam at the shore, pale shallows, deeper blue ----
s = 14; sw, sh_ = int(2*W*s), int(2*H*s)
hs = np.asarray(Image.fromarray(h.astype(np.float32)).resize((sw, sh_), Image.BICUBIC))
d = distance_transform_edt(hs < 0)/s
xs, zs = np.meshgrid(np.linspace(-W, W, sw), np.linspace(-H, H, sh_)); nn = noise(xs, zs, .8, 11)
col = np.zeros((sh_, sw, 3), np.float32); one = np.ones((sh_, sw), np.float32)
paint("#35b4dc", one); paint("#4cc6e4", hard(9, 7.6, d+nn*2)); paint("#72dcea", hard(4.6, 4, d+nn*1.4)); paint("#a5eef0", hard(1.9, 1.6, d+nn*.6))
paint("#ffffff", hard(.62, .5, d+nn*.25)); paint("#ffffff", hard(.16, .08, np.abs(d+nn*.5-1.5))*.85)
edge_fade = np.minimum(np.minimum(xs+W, W-xs), np.minimum(zs+H, H-zs)); paint("#35b4dc", hard(5, 0, edge_fade))
img = Image.fromarray(np.clip(col, 0, 255).astype(np.uint8)); dr = ImageDraw.Draw(img)
for _ in range(420):                                      # little wave strokes
    x, z = rng.uniform(-W+3, W-3), rng.uniform(-H+3, H-3); i, j = int((z+H)*s), int((x+W)*s)
    if d[i, j] > 2.4:
        l = rng.uniform(.7, 1.8); dr.arc([(x-l+W)*s, (z-.5+H)*s, (x+l+W)*s, (z+.7+H)*s], 200, 340, fill="#c9f4fb", width=2)
img.save(os.path.join(HERE, "sea.png"))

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
json.dump({"m_per_unit": M, "zones": ZONES, "props": props,
           "edges": {k: {**{q: v for q, v in e.items() if q != "pts"}, "pts": np.round(e["pts"][:, [0, 2, 1]], 3).tolist()} for k, e in E.items()}},
          open(os.path.join(HERE, "network.json"), "w"))
for k, e in E.items(): print(f"{k:13s}{e['name']:18s}{e['skill']:6s}{e['m']:4d} m  tightest bend {tightest(e['pts']):.1f}")
